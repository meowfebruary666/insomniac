// What a desktop has around its windows: a start-up screen, a lock screen, a launcher, pop-ups, menus and sounds.
// The names are those of the computer app, so a setup works in both. No views in here.
import Foundation

enum BootShow: String, Choice {
    case none, log, logo, bar, typed, page, scene
    static let said = ["none": "nothing", "log": "a list of what starts", "logo": "a drawing in letters", "bar": "a name and a line that fills", "typed": "words being typed", "page": "one of my pages", "scene": "only a background"]
}
enum LockShow: String, Choice {
    case clock, page, bounce, cover, nothing
    static let said = ["clock": "the time", "page": "one of my pages", "bounce": "words that bounce around", "cover": "the cover and the song", "nothing": "only the background"]
}
enum LockOpens: String, Choice {
    case touch, hold, slide, word
    static let said = ["touch": "a tap", "hold": "holding it", "slide": "pushing it up", "word": "a word I type"]
}
enum PopShow: String, Choice {
    case line, column, blocks, ring, number, letters
    static let said = ["line": "a line", "column": "a column", "ring": "a ring", "number": "a number", "letters": "letters, like in a terminal"]
}
enum MenuShape: String, Choice {
    case list, row, grid, ring
    static let said = ["list": "a list", "row": "a row", "grid": "a grid", "ring": "a ring"]
}
enum Heard: String, Choice {
    case click, key, page, message, menu, opens, locks, unlocks, song, plays, pauses, liked, asked
    static let said = ["click": "a tap on a button", "key": "a key while typing", "page": "another page", "message": "a message", "menu": "a menu or the launcher opens", "opens": "the app opens", "locks": "it locks", "unlocks": "it unlocks",
                       "song": "a new song starts", "plays": "music starts", "pauses": "music stops", "liked": "you like a song", "asked": "only when a button or gesture asks"]
}
enum Maker: String, Choice {
    case calm, vivid, pastel, grey, opposite, neighbours, rainbow, ink
    static let said = ["vivid": "strong", "grey": "almost grey", "opposite": "with the opposite colour", "neighbours": "only colours next to it", "rainbow": "all around the circle", "ink": "one colour and black"]
}

/// While the app opens.
struct Boot: Codable, Equatable {
    var show = BootShow.none
    var seconds = 2.5
    var text = "[ ok ] woke up\n[ ok ] iOS {ios}\n[ ok ] {memory} of memory\n[ ok ] {liked} songs you like\n[ ok ] {colours}\n[ .. ] sleep: failed"
    var name = "insomniac"
    var art = ""
    var page = ""
    var x = 0.5, y = 0.5
    var align = Options.Align.leading
    var width = 280.0
    var skips = true
    var fades = 0.6
    var back: Backdrop?
    var look = TextLook()
    var barLook = BarLook()
    var surface = Surface()
}
/// Lock screen and screensaver. It keeps nobody out, it is there to look good: holding two fingers always opens it.
struct Lock: Codable, Equatable {
    var after = 0.0
    var playing = false
    var opens = false
    var with = LockOpens.touch
    var word = ""
    var hint = "tap to open"
    var wrong = "no"
    var show = LockShow.clock
    var page = ""
    var big = "{time}"
    var small = "{date}"
    var song = true
    var x = 0.5, y = 0.32
    var bounce = 1.0
    var dim = 0.35, blur = 24.0
    var back: Backdrop?
    var bigLook = TextLook(size: 4)
    var smallLook = TextLook()
    var songLook = TextLook()
    var hintLook = TextLook(solid: 0.6)
    var surface = Surface()
    var field = Surface()

    /// Whether what was typed is the word. No word at all opens with anything.
    func opens(with typed: String) -> Bool {
        func plain(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        return plain(word).isEmpty || plain(typed) == plain(word)
    }
}
/// One place to find anything, like rofi, fuzzel or Spotlight.
struct Launcher: Codable, Equatable {
    var songs = true, actions = true, pages = true, looks = true, settings = true
    var prompt = ""
    var empty = "a song, a page, a setting…"
    var symbols = true, kinds = true
    var rows = 7.0
    var width = 620.0
    var x = 0.5, y = 0.1
    var below = false
    var dim = 0.4, blur = 0.0
    var surface = Surface()
    var field = Surface()
    var row = Surface()
    var kindLook = TextLook(solid: 0.55)
}
/// What pops up when something changes, like wob, dunst or SwayOSD.
struct Popups: Codable, Equatable {
    var volume = false, song = false, page = false, look = false
    var show = PopShow.line
    var symbol = true, words = true, cover = true, down = false
    var seconds = 1.6
    var x = 0.5, y = 0.88
    var width = 260.0
    var symbolSize = 22.0
    var songText = "{song}\n{artist}"
    var pageText = "{page}"
    var lookText = "{colours}"
    var text = TextLook()
    var barLook = BarLook()
    var surface = Surface()
}
struct MenuItem: Codable, Equatable, Identifiable {
    var id = UUID()
    var name = "new"
    var symbol: String?
    var steps: [Step] = []
}
/// A menu the user made: a power menu, a wheel of songs, anything.
struct OwnMenu: Codable, Equatable, Identifiable {
    var id = UUID()
    var name = "my menu"
    var shape = MenuShape.list
    var columns = 3.0
    var atMouse = false
    var x = 0.5, y = 0.5
    var size = 64.0, gap = 8.0
    var reach = 120.0, turned = 0.0
    var middle = ""
    var symbols = true, names = true
    var title = ""
    var dim = 0.35, blur = 0.0
    var stays = false
    var surface = Surface()
    var each = Surface()
    var items: [MenuItem] = []

    /// Where an entry of a ring goes, from the middle. The first one is on top.
    func spot(_ at: Int) -> (x: Double, y: Double) {
        let turn = (Double(at) / Double(max(1, items.count)) * 360 + turned - 90) * Double.pi / 180
        return (cos(turn) * reach, sin(turn) * reach)
    }
}
struct Sound: Codable, Equatable, Identifiable {
    var id = UUID()
    var on = true
    var when = Heard.click
    var tone = Tone.tick
    var soundFile = ""
    var name = ""
    var pitch = 1.0, long = 1.0, loud = 0.6, varies = 0.05
}
struct Sounds: Codable, Equatable {
    var on = true
    var loud = 0.5
    var list: [Sound] = []

    static let sets: [(name: String, list: [Sound])] = [
        ("soft", [Sound(when: .click, tone: .wood, loud: 0.4), Sound(when: .page, tone: .hiss, long: 0.6, loud: 0.3), Sound(when: .message, tone: .drop, loud: 0.5)]),
        ("typewriter", [Sound(when: .click, tone: .typewriter), Sound(when: .key, tone: .typewriter, varies: 0.25), Sound(when: .message, tone: .bell, pitch: 1.8, loud: 0.4)]),
        ("old computer", [Sound(when: .click, tone: .tick), Sound(when: .key, tone: .tick, pitch: 0.7), Sound(when: .opens, tone: .old), Sound(when: .message, tone: .old, pitch: 1.5), Sound(when: .locks, tone: .fall), Sound(when: .unlocks, tone: .rise)]),
        ("glass", [Sound(when: .click, tone: .bell, pitch: 2.4, long: 0.3, loud: 0.25), Sound(when: .opens, tone: .chord), Sound(when: .liked, tone: .chord, pitch: 1.5), Sound(when: .menu, tone: .blip, loud: 0.3)]),
        ("silence", []),
    ]
}
struct Rename: Codable, Equatable, Identifiable {
    var id = UUID()
    var name = ""
    var to = ""
}
/// The symbols on every button, like an icon theme.
struct Symbols: Codable, Equatable {
    var thick = 2.0
    var filled = false
    var size = 1.0
    var swaps: [Rename] = []

    func shown(_ name: String) -> String {
        swaps.first { !$0.name.isEmpty && !$0.to.isEmpty && ($0.name == name || $0.name + ".fill" == name) }?.to ?? name
    }
}

// MARK: - Made from nothing

/// Every sound is worked out here, so there are no files and nobody else's recordings.
enum Tone: String, Choice {
    case tick, blip, drop, bell, wood, typewriter, hiss, chord, rise, fall, old, file
    static let said = ["drop": "drop of water", "rise": "going up", "fall": "going down", "old": "old computer", "file": "my own file"]

    static let rate = 44_100.0
    private struct Part {
        var from = 440.0, to = 440.0, start = 0.0, seconds = 0.1, loud = 0.5
        var shape = 0
    }
    /// Shapes: 0 is a sine, 1 a triangle, 2 a square, 3 low noise, 4 high noise.
    private var parts: [Part] {
        switch self {
        case .tick: [Part(seconds: 0.025, loud: 0.7, shape: 4)]
        case .blip: [Part(from: 780, to: 1040, seconds: 0.09)]
        case .drop: [Part(from: 420, to: 1500, seconds: 0.13, loud: 0.6)]
        case .bell: [(1.0, 0.5, 1.3), (2.76, 0.22, 0.9), (5.4, 0.1, 0.5)].map { Part(from: 660 * $0.0, to: 660 * $0.0, seconds: $0.2, loud: $0.1) }
        case .wood: [Part(from: 260, to: 190, seconds: 0.07, loud: 0.8, shape: 1), Part(seconds: 0.02, loud: 0.3, shape: 3)]
        case .typewriter: [Part(seconds: 0.035, loud: 0.9, shape: 4), Part(from: 150, to: 90, seconds: 0.06)]
        case .hiss: [Part(seconds: 0.35, loud: 0.5, shape: 3)]
        case .chord: [262.0, 330, 392, 523].enumerated().map { Part(from: $0.element, to: $0.element, start: Double($0.offset) * 0.035, seconds: 0.7, loud: 0.22, shape: 1) }
        case .rise: [Part(from: 330, to: 880, seconds: 0.24, loud: 0.45)]
        case .fall: [Part(from: 880, to: 300, seconds: 0.26, loud: 0.45)]
        case .old: [440.0, 660, 550].enumerated().map { Part(from: $0.element, to: $0.element, start: Double($0.offset) * 0.07, seconds: 0.07, loud: 0.16, shape: 2) }
        case .file: []
        }
    }
    func samples(pitch: Double, long: Double) -> [Double] {
        let pitch = min(8, max(0.1, pitch)), long = min(8, max(0.1, long)), parts = self.parts
        let seconds = parts.map { $0.start + $0.seconds * long }.max() ?? 0
        var out = [Double](repeating: 0, count: Int(seconds * Self.rate) + (parts.isEmpty ? 0 : 400))
        var seed: UInt64 = 7
        for part in parts {
            let length = part.seconds * long, count = Int(length * Self.rate), first = Int(part.start * Self.rate)
            var turn = 0.0, before = 0.0
            for n in 0..<count {
                let at = Double(n) / Double(count), hertz = part.from * pow(part.to / part.from, at) * pitch
                turn = (turn + hertz / Self.rate).truncatingRemainder(dividingBy: 1)
                seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                let rough = Double(seed >> 33) / Double(1 << 30) - 1
                let value: Double
                switch part.shape {
                case 0: value = sin(turn * 2 * .pi)
                case 1: value = 4 * abs(turn - 0.5) - 1
                case 2: value = turn < 0.5 ? 1 : -1
                case 3: before += (rough - before) * min(1, 0.25 * pitch); value = before * 1.6
                default: value = rough - before; before = rough
                }
                // In at once, out like something struck.
                let swell = min(1, Double(n) / min(180, Double(count) * 0.08)) * pow(0.001, at)
                out[first + n] += value * part.loud * swell
            }
        }
        return out.map { min(1, max(-1, $0)) }
    }
    /// The same as a sound file.
    func wave(pitch: Double, long: Double) -> Data {
        let samples = samples(pitch: pitch, long: long)
        var data = Data()
        func put(_ number: Int, _ bytes: Int) { for n in 0..<bytes { data.append(UInt8((number >> (8 * n)) & 255)) } }
        data.append(contentsOf: Array("RIFF".utf8)); put(36 + samples.count * 2, 4)
        data.append(contentsOf: Array("WAVEfmt ".utf8)); put(16, 4); put(1, 2); put(1, 2); put(Int(Self.rate), 4); put(Int(Self.rate) * 2, 4); put(2, 2); put(16, 2)
        data.append(contentsOf: Array("data".utf8)); put(samples.count * 2, 4)
        for sample in samples { put(Int(sample * 32_000) & 0xffff, 2) }
        return data
    }
}

// MARK: - Finding

enum Finding {
    /// How well a name fits what was typed: less is better, nothing is not at all.
    static func fits(_ name: String, _ words: [String]) -> Int? {
        let name = name.lowercased()
        var worst = 0
        for (n, word) in words.enumerated() {
            guard let found = name.range(of: word) else { return nil }
            let first = found.lowerBound == name.startIndex, edge = first || !(name[name.index(before: found.lowerBound)].isLetter || name[name.index(before: found.lowerBound)].isNumber)
            worst += n == 0 && first ? 0 : edge ? 1 : 3
        }
        return worst * 1000 + min(900, name.count)
    }
}
