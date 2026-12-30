// Search on YouTube Music and SoundCloud, through the same private addresses their own websites use.
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Reads loosely shaped JSON without a type for every level.
struct JSON {
    let value: Any?
    init(_ value: Any?) { self.value = value }
    init(data: Data) throws { value = try JSONSerialization.jsonObject(with: data) }
    subscript(key: String) -> JSON { JSON((value as? [String: Any])?[key]) }
    var array: [JSON] { (value as? [Any] ?? []).map { JSON($0) } }
    var string: String? { value as? String }
    var number: Double? { (value as? NSNumber)?.doubleValue }
}

struct SearchFailure: Error { let why: String }

enum Search {
    struct Result { var tracks: [Track]; var failed: [Source] }

    /// One source failing must not hide the other's results.
    static func both(_ query: String, youtube: Bool = true, soundcloud: Bool = true) async -> Result {
        async let first = attempt { youtube ? try await youTube(query) : [] }
        async let second = attempt { soundcloud ? try await soundCloud(query) : [] }
        let (yt, sc) = await (first, second)
        return Result(tracks: interleave(yt ?? [], sc ?? []), failed: (yt == nil ? [.youtube] : []) + (sc == nil ? [.soundcloud] : []))
    }
    private static func attempt(_ work: () async throws -> [Track]) async -> [Track]? { try? await work() }

    static func interleave(_ a: [Track], _ b: [Track]) -> [Track] {
        var seen = Set<String>()
        let mixed = (0..<max(a.count, b.count)).flatMap { i in [a, b].compactMap { $0.indices.contains(i) ? $0[i] : nil } }
            .filter { seen.insert($0.id).inserted }
        return mixed.filter { !$0.preview } + mixed.filter(\.preview)
    }

    static func get(_ url: URL, json body: [String: Any]? = nil, headers: [String: String] = [:]) async throws -> (Data, Int) {
        var request = URLRequest(url: url, timeoutInterval: 10)
        // Both sites send phones a different page without the parts read below.
        request.setValue("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0 Safari/537.36", forHTTPHeaderField: "User-Agent")
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        if let body {
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }

    // MARK: The same song elsewhere

    /// Labels keep many songs out of other apps. These are other uploads of the same recording, which may be allowed: the artist's own first, then anybody's.
    static func otherVersions(of track: Track, own: Bool, any: Bool) async -> [Track] {
        let query = "\(track.artist) \(track.title)"
        async let first = attempt { try await soundCloud(query) }
        async let second = attempt { try await youTube(query, only: videos) }
        let (sc, yt) = await (first ?? [], second ?? [])
        return rank([sc, yt], for: track, own: own, any: any)
    }
    static func rank(_ found: [[Track]], for track: Track, own: Bool, any: Bool) -> [Track] {
        func pick(_ wanted: (Track) -> Bool) -> [Track] {
            found.flatMap { $0.filter(wanted).sorted { abs($0.duration - track.duration) < abs($1.duration - track.duration) }.prefix(2) }
        }
        return (own ? pick { isSame($0, as: track) } : []) + (any ? pick { !isSame($0, as: track) && isCopy($0, of: track) } : [])
    }
    /// Somebody else's upload of the very same recording: it names the artist and the song, says nothing else, and is as long.
    static func isCopy(_ other: Track, of track: Track) -> Bool {
        guard other.id != track.id, !other.preview, abs(other.duration - track.duration) <= 4 else { return false }
        let wanted = words(withoutBrackets(track.title)), artist = words(track.artist.components(separatedBy: CharacterSet(charactersIn: ",&")).first ?? "")
        let title = words(other.title)
        guard !wanted.isEmpty, !artist.isEmpty, wanted.union(artist).isSubset(of: title) else { return false }
        return title.isSubset(of: words(track.title).union(words(track.artist)).union(plain))
    }
    /// Words that say nothing about how a song sounds.
    private static let plain: Set<String> = ["official", "video", "audio", "music", "lyrics", "lyric", "hd", "hq", "4k", "original", "full", "song", "track", "with", "by", "the", "remastered"]
    private static func withoutBrackets(_ text: String) -> String { text.replacingOccurrences(of: #"[(\[].*?[)\]]"#, with: " ", options: .regularExpression) }

    static func isSame(_ other: Track, as track: Track) -> Bool {
        guard other.id != track.id, !other.preview, abs(other.duration - track.duration) <= 15 else { return false }
        let wanted = words(withoutBrackets(track.title))
        let artist = words(track.artist.components(separatedBy: CharacterSet(charactersIn: ",&")).first ?? "")
        let title = words(other.title)
        guard !wanted.isEmpty, wanted.isSubset(of: title), !artist.isEmpty, artist.isSubset(of: words(other.artist)) else { return false }
        // A remix, cover or sped-up copy is a different song, unless that is what was asked for.
        return title.intersection(changed).isSubset(of: words(track.title))
    }
    private static let changed: Set<String> = [
        "remix", "cover", "live", "karaoke", "instrumental", "slowed", "sped", "speed", "nightcore", "reverb", "8d", "acoustic", "mashup",
        "bootleg", "edit", "flip", "loop", "reaction", "tutorial", "piano", "tribute", "vip", "rework", "mix", "acapella", "bass", "boosted", "concert", "session", "scenes", "remake", "version",
    ]
    private static func words(_ text: String) -> Set<String> {
        let plain = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
            .replacingOccurrences(of: "['’.]", with: "", options: .regularExpression)
        return Set(plain.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty })
    }

    // MARK: YouTube Music

    private static let songs = "EgWKAQIIAWoKEAkQBRAKEAMQBA==", videos = "EgWKAQIQAWoKEAkQChAFEAMQBA=="

    private static func youTube(_ query: String, only kind: String = songs) async throws -> [Track] {
        let (data, status) = try await get(
            URL(string: "https://music.youtube.com/youtubei/v1/search?prettyPrint=false")!,
            json: [
                "context": ["client": ["clientName": "WEB_REMIX", "clientVersion": "1.20261201.01.00", "hl": "en", "gl": "US"]],
                "query": query,
                "params": kind,
            ],
            headers: ["Origin": "https://music.youtube.com"])
        guard status == 200 else { throw SearchFailure(why: "YouTube Music answered \(status)") }
        return parseYouTube(try JSON(data: data))
    }

    static func parseYouTube(_ json: JSON) -> [Track] {
        var rows: [JSON] = []
        func find(_ node: Any?) {
            if let list = node as? [Any] { return list.forEach(find) }
            guard let object = node as? [String: Any] else { return }
            if let row = object["musicResponsiveListItemRenderer"] { rows.append(JSON(row)) }
            object.values.forEach(find)
        }
        find(json.value)
        return rows.compactMap { row in
            let columns = row["flexColumns"].array.map { column in
                column["musicResponsiveListItemFlexColumnRenderer"]["text"]["runs"].array.compactMap { $0["text"].string }.joined()
            }
            guard let id = row["playlistItemData"]["videoId"].string, let title = columns.first, !title.isEmpty else { return nil }
            let parts = (columns.count > 1 ? columns[1] : "").components(separatedBy: " • ")
            let time = parts.last { $0.range(of: #"^\d+(:\d\d)+$"#, options: .regularExpression) != nil }
            let thumb = row["thumbnail"]["musicThumbnailRenderer"]["thumbnail"]["thumbnails"].array.last?["url"].string ?? ""
            return Track(
                id: "yt:\(id)", source: .youtube, ref: id, title: title,
                artist: parts[0].isEmpty ? "Unknown artist" : parts[0],
                duration: time.map(seconds) ?? 0,
                art: thumb.replacingOccurrences(of: #"=w\d+-h\d+"#, with: "=w544-h544", options: .regularExpression),
                thumb: thumb, url: "https://music.youtube.com/watch?v=\(id)")
        }
    }
    static func seconds(_ text: String) -> Double {
        text.split(separator: ":").reduce(0) { $0 * 60 + (Double($1) ?? 0) }
    }

    // MARK: SoundCloud

    private actor Key {
        static let shared = Key()
        private var id: String?
        func current() async throws -> String {
            if let id { return id }
            let (data, _) = try await Search.get(URL(string: "https://soundcloud.com/")!)
            guard let found = Search.clientID(in: String(decoding: data, as: UTF8.self)) else { throw SearchFailure(why: "no SoundCloud key") }
            id = found
            return found
        }
        func forget() { id = nil }
    }
    static func clientID(in page: String) -> String? {
        let before = #""apiClient","data":{"id":""#
        guard let start = page.range(of: before)?.upperBound else { return nil }
        let id = page[start...].prefix { $0.isLetter || $0.isNumber }
        return id.count == 32 ? String(id) : nil
    }

    private static func soundCloud(_ query: String) async throws -> [Track] {
        // The key expires, so a refused request gets one retry with a fresh one.
        for _ in 0..<2 {
            var parts = URLComponents(string: "https://api-v2.soundcloud.com/search/tracks")!
            parts.queryItems = [.init(name: "q", value: query), .init(name: "limit", value: "20"), .init(name: "client_id", value: try await Key.shared.current())]
            let (data, status) = try await get(parts.url!)
            if status == 200 { return parseSoundCloud(try JSON(data: data)) }
            await Key.shared.forget()
            guard status == 401 || status == 403 else { throw SearchFailure(why: "SoundCloud answered \(status)") }
        }
        throw SearchFailure(why: "SoundCloud refused the request")
    }

    static func parseSoundCloud(_ json: JSON) -> [Track] {
        let tracks = json["collection"].array.compactMap { item -> Track? in
            guard let number = item["id"].number, let title = item["title"].string,
                  let url = item["permalink_url"].string, url.hasPrefix("https://soundcloud.com/"),
                  item["policy"].string != "BLOCK", item["embeddable_by"].string == "all" else { return nil }
            func text(_ json: JSON) -> String? { json.string.flatMap { $0.isEmpty ? nil : $0 } }
            let avatar = text(item["user"]["avatar_url"]).flatMap { $0.contains("default_avatar") ? nil : $0 }
            let cover = text(item["artwork_url"]) ?? avatar ?? ""
            let ref = String(Int(number))
            return Track(
                id: "sc:\(ref)", source: .soundcloud, ref: ref, title: title,
                artist: text(item["publisher_metadata"]["artist"]) ?? text(item["user"]["username"]) ?? "Unknown artist",
                duration: ((item["duration"].number ?? 0) / 1000).rounded(),
                art: cover.replacingOccurrences(of: "-large.", with: "-t500x500."), thumb: cover, url: url,
                preview: item["policy"].string == "SNIP")
        }
        return tracks.filter { !$0.preview } + tracks.filter(\.preview)
    }
}
