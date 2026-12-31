import Foundation

/// Everything the app itself says. Each line can be reworded; the parts in braces are filled in.
enum Notice: String, CaseIterable, Identifiable {
    case welcome, starter, needList, searching, searchMore, searchFirst, nothingFound, sourceDown, offline
    case noLiked, noRecent, noQueue, added, songFailed, skipping, otherVersion, anyVersion, pressAgain
    case noLyrics, lyricsLoading, lyricsDown, storageFull, badFile, badFont
    case whyRefused, whyStuck, whyBroken, sleepSet, sleepOff, noTheme, noSetup, noMood, noMenu, noDrawer, ruleLoop, recovered
    var id: Self { self }

    var normal: String {
        switch self {
        case .welcome: "this is yours, add anything"
        case .starter: "or start with a full player"
        case .needList: "add a song list to see what is found"
        case .searching: "searching"
        case .searchMore: "search more"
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
        case .otherVersion: "{from} won't play {song} here, playing the artist's upload on {source}"
        case .anyVersion: "{from} won't play {song} here, playing the upload by {who} on {source}"
        case .pressAgain: "press play once more to start the sound"
        case .noLyrics: "no lyrics for this song"
        case .lyricsLoading: "looking for lyrics"
        case .lyricsDown: "the lyrics service did not answer"
        case .storageFull: "storage is full, this was not saved"
        case .badFile: "that file could not be opened"
        case .badFont: "that font could not be read"
        case .whyRefused: "is not allowed to play here"
        case .whyStuck: "did not start"
        case .whyBroken: "could not be loaded"
        case .sleepSet: "the music stops in {minutes} minutes"
        case .sleepOff: "sleep timer off"
        case .noTheme: "there is no theme called {name}"
        case .noSetup: "there is no saved setup called {name}"
        case .noMood: "there is no look for a moment called {name}"
        case .noMenu: "there is no menu called {name}"
        case .noDrawer: "make a page a drawer first, under pages"
        case .ruleLoop: "a rule kept starting itself, so it was switched off"
        case .recovered: "that setup kept crashing, so the last one that worked is back"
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
