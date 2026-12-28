import Foundation
import Observation

/// Songs, queue, library and lyrics.
@MainActor @Observable
final class Music {
    enum State { case loading, playing, paused }

    struct Row: Identifiable {
        let id: String
        let track: Track
        var entry: UUID?
    }

    private(set) var queue = PlayQueue()
    private(set) var state = State.paused
    private(set) var time = 0.0
    private(set) var duration = 0.0
    private(set) var liked: [Track] = []
    private(set) var recent: [Track] = []
    private(set) var found: [Track] = []
    private(set) var note = ""
    private(set) var searching = false
    private(set) var lyrics: Lyrics?
    private(set) var standIn: Track?
    private(set) var message: String?
    var shelf = Library.recent
    var only: Source?
    /// The user's own wording for app messages.
    var wording: [String: String] = [:]

    @ObservationIgnored let engine = Engine()
    /// Uploads that worked for songs their label blocks, so the next play starts right away.
    @ObservationIgnored private var known: [String: Track] = [:]
    @ObservationIgnored private var others: [Track]?
    @ObservationIgnored private var failures = 0
    @ObservationIgnored private var searchRun = 0
    @ObservationIgnored private var lyricsFor: UUID?
    @ObservationIgnored private var watchdog: Task<Void, Never>?
    @ObservationIgnored private var hush: Task<Void, Never>?

    private struct Shelf: Codable { var liked: [Track]; var recent: [Track] }
    private static let file = Files.home.appending(path: "library.json")

    init() {
        if let data = try? Data(contentsOf: Self.file), let saved = try? JSONDecoder().decode(Shelf.self, from: data) {
            (liked, recent) = (saved.liked, saved.recent)
        }
        engine.onEvent = { [weak self] in self?.handle($0) }
    }

    var track: Track? { queue.current?.track }
    /// Where the sound really comes from, which differs from the song's own source while a stand-in plays.
    var source: Source? { (standIn ?? track)?.source }
    var playing: Bool { state == .playing }

    func words(_ notice: Notice, _ parts: [String: String] = [:]) -> String { notice.text(wording, parts) }
    func say(_ notice: Notice, _ parts: [String: String] = [:]) {
        message = words(notice, parts)
        hush?.cancel()
        hush = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { self?.message = nil }
        }
    }
    private func save() {
        do { try JSONEncoder().encode(Shelf(liked: liked, recent: recent)).write(to: Self.file, options: .atomic) }
        catch { say(.storageFull) }
    }

    // MARK: Library

    func rows(in library: Library) -> [Row] {
        func plain(_ tracks: [Track]) -> [Row] { tracks.map { Row(id: $0.id, track: $0) } }
        switch library {
        case .search: return plain(only == nil ? found : found.filter { $0.source == only })
        case .liked: return plain(liked)
        case .recent: return plain(recent)
        case .queue: return queue.upcoming.map { Row(id: $0.id.uuidString, track: $0.track, entry: $0.id) }
        }
    }
    func isLiked(_ track: Track) -> Bool { liked.contains { $0.id == track.id } }
    func toggleLike(_ track: Track) {
        if isLiked(track) { liked.removeAll { $0.id == track.id } } else { liked.insert(track, at: 0) }
        save()
    }

    func search(_ text: String) async {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        searchRun += 1
        let mine = searchRun
        shelf = .search
        searching = true
        note = ""
        let result = await Search.both(query)
        guard mine == searchRun else { return }
        searching = false
        found = result.tracks
        for source in Source.allCases {
            if let first = found.first(where: { $0.source == source }) { engine.warm(first) }
        }
        if result.failed.count == Source.allCases.count { note = words(.offline) }
        else if let failed = result.failed.first { note = words(.sourceDown, ["source": failed.name]) }
        else if found.isEmpty { note = words(.nothingFound, ["search": query]) }
    }

    // MARK: Playing

    func play(_ row: Row, in library: Library) {
        failures = 0
        if let entry = row.entry { queue.jump(to: entry) } else {
            let rows = rows(in: library)
            queue.play(rows.map(\.track), at: rows.firstIndex { $0.id == row.id } ?? 0)
        }
        start()
    }
    func add(_ track: Track) {
        if queue.add(track) { start() } else { say(.added, ["song": track.title]) }
    }
    func remove(_ entry: UUID) { queue.remove(entry) }

    func toggle() {
        guard track != nil else {
            if !recent.isEmpty { queue.play(recent, at: 0); start() }
            return
        }
        if playing { engine.pause() } else { engine.play() }
    }
    func next() { if queue.step(1) { start() } }
    func back() {
        if time > 3 || queue.index <= 0 { seek(0) } else if queue.step(-1) { start() }
    }
    func seek(_ seconds: Double) {
        guard track != nil else { return }
        time = seconds
        engine.seek(seconds)
    }
    func toggleShuffle() { queue.toggleShuffle() }
    func cycleRepeat() { queue.cycleRepeat() }

    private func start() {
        guard let track else { return }
        (time, duration, state, lyrics) = (0, track.duration, .loading, nil)
        recent = [track] + recent.filter { $0.id != track.id }.prefix(49)
        save()
        (standIn, others) = (known[track.id], nil)
        sound(standIn ?? track)
    }
    private func sound(_ track: Track) {
        engine.load(track)
        // A player that never starts must say so instead of sitting at 0:00.
        watchdog?.cancel()
        watchdog = Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            if !Task.isCancelled, let self, state == .loading { handle(.failed("did not start")) }
        }
    }
    private func handle(_ event: Engine.Event) {
        guard let track else { return }
        switch event {
        case .playing:
            (state, failures) = (.playing, 0)
            if let standIn { known[track.id] = standIn }
        case .paused: state = .paused
        case .blocked:
            state = .paused
            say(.pressAgain)
        case .time(let now, let length):
            guard state != .loading else { return }
            time = now
            if let length, length > 0 { duration = length }
        case .ended:
            if queue.repeating == .one || queue.step(1) { start() } else { (state, time) = (.paused, 0) }
        case .refused: Task { await tryOther(track) }
        case .failed(let why):
            // A stand-in that breaks is one upload's problem. Try the next one.
            if standIn != nil {
                Task { await tryOther(track) }
                return
            }
            failures += 1
            // Three in a row means the source is down, not the song.
            if failures < 3, queue.upcoming.first != nil, queue.step(1) {
                start()
                say(.skipping, ["song": track.title, "why": why])
            } else {
                state = .paused
                say(.songFailed, ["song": track.title, "why": why])
            }
        }
    }

    private func tryOther(_ track: Track) async {
        let entry = queue.current?.id
        known[track.id] = nil
        watchdog?.cancel()
        state = .loading
        if others == nil {
            let found = await Search.otherVersions(of: track)
            // Another song may have been picked meanwhile.
            guard queue.current?.id == entry else { return }
            others = found.filter { $0.id != standIn?.id }
        }
        guard let next = others?.first else {
            standIn = nil
            return handle(.failed("is blocked by its label"))
        }
        others?.removeFirst()
        standIn = next
        (time, duration) = (0, next.duration)
        say(.otherVersion, ["song": track.title, "source": next.source == .youtube ? "YouTube" : next.source.name])
        sound(next)
    }

    func wantLyrics() async {
        guard let entry = queue.current, lyricsFor != entry.id || lyrics == nil else { return }
        lyricsFor = entry.id
        let result = await Lyrics.fetch(entry.track)
        if queue.current?.id == entry.id { lyrics = result }
    }

    func perform(_ action: ButtonAction, studio: Studio, page: Int) {
        switch action {
        case .play: toggle()
        case .next: next()
        case .back: back()
        case .shuffle: toggleShuffle()
        case .repeat: cycleRepeat()
        case .like: if let track { toggleLike(track) }
        case .page: studio.go(to: page)
        case .customise: studio.arranging = true
        case .search, .liked, .recent, .queue:
            shelf = Library(rawValue: action.rawValue)!
            studio.show(.songs)
        }
    }
}
