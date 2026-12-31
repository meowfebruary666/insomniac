import Foundation

enum Source: String, Codable, CaseIterable, Identifiable {
    case youtube = "yt", soundcloud = "sc"
    var id: Self { self }
    var name: String { self == .youtube ? "YouTube Music" : "SoundCloud" }
}

struct Track: Codable, Hashable, Identifiable {
    var id: String
    var source: Source
    var ref: String
    var title: String
    var artist: String
    var duration: Double
    var art: String
    var thumb: String
    var url: String
    /// SoundCloud only gives other apps 30 seconds of this one.
    var preview = false
    /// Who put it up, when that is somebody other than the artist. Libraries saved by older versions have none.
    var by: String?
    /// The artist, and whose upload it is.
    var byline: String { by.flatMap { $0 == artist ? nil : "\(artist) · \($0)" } ?? artist }
}

enum RepeatMode: String { case off, all, one }

struct PlayQueue {
    /// The same song twice in a queue is two entries.
    struct Entry: Identifiable, Equatable {
        let id = UUID()
        let track: Track
    }
    private(set) var entries: [Entry] = []
    private var ordered: [Entry] = []
    private(set) var index = -1
    private(set) var shuffled = false
    var repeating = RepeatMode.off

    var current: Entry? { entries.indices.contains(index) ? entries[index] : nil }
    var upcoming: [Entry] { index + 1 < entries.count ? Array(entries[(index + 1)...]) : [] }
    var hasNext: Bool { index + 1 < entries.count || (repeating == .all && !entries.isEmpty) }

    mutating func play(_ tracks: [Track], at start: Int) {
        guard tracks.indices.contains(start) else { return }
        ordered = tracks.map { Entry(track: $0) }
        entries = ordered
        index = start
        if shuffled {
            entries.insert(entries.remove(at: start), at: 0)
            index = 0
            shuffleRest()
        }
    }
    /// True when nothing was queued before, so this one should start now.
    mutating func add(_ track: Track) -> Bool {
        let entry = Entry(track: track)
        entries.append(entry)
        ordered.append(entry)
        guard index < 0 else { return false }
        index = 0
        return true
    }
    mutating func remove(_ id: UUID) {
        guard let at = entries.firstIndex(where: { $0.id == id }), at != index else { return }
        entries.remove(at: at)
        if at < index { index -= 1 }
        ordered.removeAll { $0.id == id }
    }
    mutating func jump(to id: UUID) {
        if let at = entries.firstIndex(where: { $0.id == id }) { index = at }
    }
    mutating func step(_ by: Int) -> Bool {
        var to = index + by
        if to >= entries.count, repeating == .all { to = 0 }
        guard entries.indices.contains(to) else { return false }
        index = to
        return true
    }
    mutating func toggleShuffle() {
        shuffled.toggle()
        guard let current else { return }
        if shuffled { return shuffleRest() }
        entries = ordered
        index = entries.firstIndex(of: current) ?? 0
    }
    mutating func cycleRepeat() {
        repeating = repeating == .off ? .all : repeating == .all ? .one : .off
    }
    private mutating func shuffleRest() {
        guard index + 1 < entries.count else { return }
        entries[(index + 1)...].shuffle()
    }
}
