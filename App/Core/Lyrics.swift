import Foundation

struct Lyrics: Equatable {
    struct Line: Equatable { let at: Double; let text: String }
    var synced: [Line] = []
    var plain = ""
    var missing: Notice?

    /// The line being sung at this moment.
    func line(at time: Double) -> Int? { synced.lastIndex { $0.at <= time + 0.2 } }

    /// The same for any list of lines, also ones whose timing is a guess.
    static func line(in lines: [Line], at time: Double) -> Int? { lines.lastIndex { $0.at <= time + 0.2 } }
    /// How much of a line has been sung.
    static func part(_ at: Int, of lines: [Line], time: Double, length: Double) -> Double {
        guard lines.indices.contains(at) else { return 0 }
        let start = lines[at].at, next = at + 1 < lines.count ? lines[at + 1].at : max(start + 4, length)
        // Nobody sings right through a long break.
        let sung = min(next - start, 1 + Double(lines[at].text.count) * 0.12)
        return min(1, max(0, (time - start) / max(0.2, sung)))
    }
    /// When every line is probably sung: longer ones take longer, and an empty line is a breath.
    static func guess(_ plain: String, length: Double) -> [Line] {
        let lines = plain.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !($0.hasPrefix("[") && $0.hasSuffix("]")) }
        func weight(_ line: String) -> Double { line.isEmpty ? 1.2 : 1 + Double(line.count) / 22 }
        let all = max(1, lines.reduce(0) { $0 + weight($1) })
        let start = min(14, length * 0.06), room = max(0, length * 0.95 - start)
        var at = start, out: [Line] = []
        for line in lines {
            if !line.isEmpty { out.append(Line(at: at, text: line)) }
            at += weight(line) / all * room
        }
        return out
    }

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
            return Lyrics(missing: .lyricsDown)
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
        return Lyrics(missing: .noLyrics)
    }
}
