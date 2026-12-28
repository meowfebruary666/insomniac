import Foundation

/// Everything the app itself says. Each line can be reworded; the parts in braces are filled in.
enum Notice: String, CaseIterable, Identifiable {
    case welcome, starter, needList, searching, searchFirst, nothingFound, sourceDown, offline
    case noLiked, noRecent, noQueue, added, songFailed, skipping, otherVersion, pressAgain
    case noLyrics, lyricsLoading, lyricsDown, storageFull, badFile, badFont
    var id: Self { self }

    var normal: String {
        switch self {
        case .welcome: "this is yours, add anything"
        case .starter: "or start with a full player"
        case .needList: "add a song list to see what is found"
        case .searching: "searching"
        case .searchFirst: "search for a song to start"
        case .nothingFound: "nothing found for \"{search}\""
        case .sourceDown: "{source} did not answer, search again to retry"
        case .offline: "search did not work, check your internet connection"
        case .noLiked: "songs you like show up here"
        case .noRecent: "songs you play show up here"
        case .noQueue: "nothing up next"
        case .added: "{song} added to up next"
        case .songFailed: "{song} {why}"
        case .skipping: "{song} {why}, playing the next song"
        case .otherVersion: "{song} is blocked by its label, playing the artist's upload on {source}"
        case .pressAgain: "press play once more to start the sound"
        case .noLyrics: "no lyrics for this song"
        case .lyricsLoading: "looking for lyrics"
        case .lyricsDown: "the lyrics service did not answer"
        case .storageFull: "storage is full, this was not saved"
        case .badFile: "that file could not be opened"
        case .badFont: "that font could not be read"
        }
    }
    func text(_ own: [String: String], _ parts: [String: String] = [:]) -> String {
        let line = own[rawValue].flatMap { $0.isEmpty ? nil : $0 } ?? normal
        // One pass, so a song called "{why}" stays as it is.
        var out = "", rest = line[...]
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            out += rest[..<open]
            let key = String(rest[rest.index(after: open)..<close])
            out += parts[key] ?? "{\(key)}"
            rest = rest[rest.index(after: close)...]
        }
        return out + rest
    }
}
