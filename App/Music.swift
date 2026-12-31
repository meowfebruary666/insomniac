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
    private(set) var time = 0.0 { didSet { heard = .now } }
    private(set) var duration = 0.0 { didSet { if abs(duration - oldValue) > 1 { timeLines() } } }
    private(set) var liked: [Track] = []
    private(set) var recent: [Track] = []
    private(set) var found: [Track] = []
    private(set) var note = ""
    private(set) var searching = false
    private(set) var lyrics: Lyrics? { didSet { timeLines() } }
    /// The lyrics with a time for every line. Guessed when nobody wrote the times down.
    private(set) var lines: [Lyrics.Line] = []
    /// Which of them is being sung. Only changes when it does, so animations can wait for it.
    private(set) var line: Int?
    private(set) var standIn: Track?
    private(set) var message: String?
    var shelf = Library.recent
    var only = Only.everything
    /// Where the search goes on.
    private(set) var rest = Search.Rest()
    /// The user's own wording for app messages.
    var wording: [String: String] = [:]
    var habits = Habits()
    /// When the sleep timer stops the music.
    private(set) var sleepsAt: Date?

    /// When the player last said how far it is.
    @ObservationIgnored private var heard = Date.now
    @ObservationIgnored let engine = Engine()
    /// Uploads that worked for songs their label blocks, so the next play starts right away.
    @ObservationIgnored private var known: [String: Track] = [:]
    @ObservationIgnored private var others: [Track]?
    @ObservationIgnored private var failures = 0
    @ObservationIgnored private var searchRun = 0
    @ObservationIgnored private var lyricsFor: UUID?
    @ObservationIgnored private var watchdog: Task<Void, Never>?
    @ObservationIgnored private var hush: Task<Void, Never>?
    @ObservationIgnored private var sleeper: Task<Void, Never>?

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
    /// Where the song is right now. The player only says so a few times a second.
    func moment(_ date: Date = .now) -> Double { playing ? min(max(duration, time), time + min(1, max(0, date.timeIntervalSince(heard)))) : time }
    private func timeLines() {
        guard let lyrics else { (lines, line) = ([], nil); return }
        lines = lyrics.synced.isEmpty ? (lyrics.plain.isEmpty || duration <= 0 ? [] : Lyrics.guess(lyrics.plain, length: duration)) : lyrics.synced
        line = Lyrics.line(in: lines, at: time)
    }

    func words(_ notice: Notice, _ parts: [String: String] = [:]) -> String { notice.text(wording, parts) }
    func say(_ notice: Notice, _ parts: [String: String] = [:]) { say(words(notice, parts)) }
    func say(_ text: String) {
        guard habits.messages, !text.isEmpty else { return }
        message = text
        let seconds = min(60, max(1, habits.messageSeconds))
        hush?.cancel()
        hush = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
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
        case .search: return plain(found.filter(only.fits))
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
        rest = Search.Rest()
        note = ""
        let result = await Search.both(query, youtube: habits.youtube, soundcloud: habits.soundcloud)
        guard mine == searchRun else { return }
        searching = false
        found = result.tracks.filter(habits.uploads.fits)
        rest = result.rest
        for source in Source.allCases {
            if let first = found.first(where: { $0.source == source }) { engine.warm(first) }
        }
        if !result.failed.isEmpty, result.failed.count == [habits.youtube, habits.soundcloud].filter({ $0 }).count { note = words(.offline) }
        else if let failed = result.failed.first { note = words(.sourceDown, ["source": failed.name]) }
        else if found.isEmpty { note = words(.nothingFound, ["search": query]) }
    }

    /// The next songs of the same search. Says how many were new.
    @discardableResult func searchMore() async -> Int {
        guard !rest.isEmpty, !searching else { return 0 }
        let mine = searchRun
        searching = true
        let result = await Search.more(rest)
        guard mine == searchRun else { return 0 }
        searching = false
        if let failed = result.failed.first { say(.sourceDown, ["source": failed.name]) }
        rest = result.rest
        let known = Set(found.map(\.id)), new = result.tracks.filter { habits.uploads.fits($0) && !known.contains($0.id) }
        found += new
        return new.count
    }

    // MARK: Playing

    func play(_ row: Row, in library: Library) {
        failures = 0
        if let entry = row.entry { queue.jump(to: entry) } else {
            guard habits.tap != .add else { return add(row.track) }
            let rows = habits.tap == .only ? [row] : rows(in: library)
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
        if time > habits.restartAfter || queue.index <= 0 { seek(0) } else if queue.step(-1) { start() }
    }
    func seek(_ seconds: Double) {
        guard track != nil else { return }
        time = seconds
        engine.seek(seconds)
    }
    func toggleShuffle() { queue.toggleShuffle() }
    func cycleRepeat() { queue.cycleRepeat() }

    func surprise() {
        let songs = liked.isEmpty ? recent : liked
        guard !songs.isEmpty else { return say(.noLiked) }
        failures = 0
        queue.play(songs, at: .random(in: songs.indices))
        start()
    }
    func emptyQueue() { queue.upcoming.map(\.id).forEach { queue.remove($0) } }
    /// Asking again switches it off.
    func sleep(after minutes: Double) {
        sleeper?.cancel()
        guard sleepsAt == nil, minutes > 0 else {
            sleepsAt = nil
            return say(.sleepOff)
        }
        sleepsAt = .now + minutes * 60
        say(.sleepSet, ["minutes": String(Int(minutes))])
        sleeper = Task { [weak self] in
            try? await Task.sleep(for: .seconds(minutes * 60))
            guard !Task.isCancelled, let self else { return }
            sleepsAt = nil
            engine.pause()
        }
    }

    private func start() {
        guard let track else { return }
        (time, duration, state, lyrics) = (0, track.duration, .loading, nil)
        recent = [track] + recent.filter { $0.id != track.id }.prefix(max(0, habits.remember - 1))
        save()
        (standIn, others) = (known[track.id], nil)
        sound(standIn ?? track)
    }
    private func sound(_ track: Track) {
        engine.load(track)
        // A player that never starts must say so instead of sitting at 0:00.
        watchdog?.cancel()
        let patience = min(60, max(3, habits.patience))
        watchdog = Task { [weak self] in
            try? await Task.sleep(for: .seconds(patience))
            // SoundCloud sometimes says it plays while nothing moves.
            if !Task.isCancelled, let self, state == .loading || state == .playing && time == 0 {
                engine.reset()
                handle(.failed, why: .whyStuck)
            }
        }
    }
    private func handle(_ event: Engine.Event, why: Notice = .whyBroken) {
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
            let at = Lyrics.line(in: lines, at: now)
            if at != line { line = at }
        case .ended:
            if queue.repeating == .one || habits.goOn && queue.step(1) { start() } else { (state, time) = (.paused, 0) }
        case .refused: Task { await tryOther(track, why: .whyRefused) }
        case .failed:
            // One upload's problem is not the song's. Try the others before giving up.
            if standIn != nil || others == nil && (habits.otherUploads || habits.anyUpload) {
                Task { await tryOther(track, why: why) }
                return
            }
            failures += 1
            engine.pause()
            // Three in a row means the source is down, not the song.
            if habits.skipBroken, failures < 3, queue.upcoming.first != nil, queue.step(1) {
                start()
                say(.skipping, ["song": track.title, "why": words(why)])
            } else {
                state = .paused
                say(.songFailed, ["song": track.title, "why": words(why)])
            }
        }
    }

    private func tryOther(_ track: Track, why: Notice) async {
        let entry = queue.current?.id
        known[track.id] = nil
        watchdog?.cancel()
        state = .loading
        if others == nil {
            let found = habits.otherUploads || habits.anyUpload ? await Search.otherVersions(of: track, own: habits.otherUploads, any: habits.anyUpload) : []
            // Another song may have been picked meanwhile.
            guard queue.current?.id == entry else { return }
            others = found.filter { $0.id != standIn?.id }
        }
        guard let next = others?.first else {
            standIn = nil
            return handle(.failed, why: why)
        }
        others?.removeFirst()
        standIn = next
        (time, duration) = (0, next.duration)
        say(Search.isSame(next, as: track) ? .otherVersion : .anyVersion, ["song": track.title, "from": track.source.name, "who": next.artist, "source": next.source == .youtube ? "YouTube" : next.source.name])
        sound(next)
    }

    func wantLyrics() async {
        guard let entry = queue.current, lyricsFor != entry.id || lyrics == nil else { return }
        lyricsFor = entry.id
        let result = await Lyrics.fetch(entry.track)
        if queue.current?.id == entry.id { lyrics = result }
    }
}
