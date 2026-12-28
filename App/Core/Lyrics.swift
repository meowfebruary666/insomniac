import Foundation

struct Lyrics: Equatable {
    struct Line: Equatable { let at: Double; let text: String }
    var synced: [Line] = []
    var plain = ""
    var missing: String?

    /// The line being sung at this moment.
    func line(at time: Double) -> Int? { synced.lastIndex { $0.at <= time + 0.2 } }

    static func parse(_ lrc: String) -> [Line] {
        lrc.split(whereSeparator: \.isNewline).flatMap { row -> [Line] in
            var rest = row[...]
            var times: [Double] = []
            // One line can carry several times when it is sung more than once.
            while rest.first == "[", let end = rest.firstIndex(of: "]") {
                let parts = rest[rest.index(after: rest.startIndex)..<end].split(separator: ":")
                if parts.count == 2, let minutes = Double(parts[0]), let seconds = Double(parts[1]) { times.append(minutes * 60 + seconds) }
                rest = rest[rest.index(after: end)...]
            }
            let text = rest.trimmingCharacters(in: .whitespaces)
            return times.map { Line(at: $0, text: text) }
        }
        .sorted { $0.at < $1.at }
    }

    /// Only asked for when a lyrics widget is on screen, so song names are not sent out for nothing.
    static func fetch(_ track: Track) async -> Lyrics {
        var parts = URLComponents(string: "https://lrclib.net/api/search")!
        parts.queryItems = [.init(name: "track_name", value: track.title), .init(name: "artist_name", value: track.artist)]
        guard let (data, status) = try? await Search.get(parts.url!), status == 200, let json = try? JSON(data: data) else {
            return Lyrics(missing: "the lyrics service did not answer")
        }
        return pick(json, for: track)
    }
    static func pick(_ json: JSON, for track: Track) -> Lyrics {
        func off(_ hit: JSON) -> Double { abs((hit["duration"].number ?? .infinity) - track.duration) }
        let hits = json.array.sorted { off($0) < off($1) }
        if !track.preview, let hit = hits.first(where: { $0["syncedLyrics"].string?.isEmpty == false && off($0) < 4 }) {
            return Lyrics(synced: parse(hit["syncedLyrics"].string!))
        }
        if let plain = hits.lazy.compactMap({ $0["plainLyrics"].string }).first(where: { !$0.isEmpty }) { return Lyrics(plain: plain) }
        return Lyrics(missing: "no lyrics for this song")
    }
}
