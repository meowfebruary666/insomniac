// What the user has built: theme, background, touch effect, pages and widgets. No views in here.
import Foundation

struct RGBA: Codable, Hashable {
    var r, g, b: Double
    var a = 1.0

    init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) { (self.r, self.g, self.b, self.a) = (r, g, b, a) }
    init(_ hex: UInt32, _ a: Double = 1) {
        self.init(Double(hex >> 16 & 255) / 255, Double(hex >> 8 & 255) / 255, Double(hex & 255) / 255, a)
    }

    var luminance: Double {
        func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }
    /// Black or white, whichever reads better on this colour.
    var ink: RGBA { luminance > 0.179 ? RGBA(0x141315) : RGBA(0xffffff) }
}

/// What a widget or a button is made of.
enum Finish: String, Codable, CaseIterable, Identifiable {
    case regular, clear, solid, none
    var id: Self { self }
    var name: String { ["regular": "liquid glass", "clear": "clear glass", "solid": "solid colour", "none": "nothing"][rawValue]! }
}

enum ButtonShape: String, Codable, CaseIterable, Identifiable {
    case circle, rounded, square
    var id: Self { self }
}

struct Theme: Codable, Equatable {
    var name = "night"
    var text = RGBA(0xfaf8f6)
    var accent = RGBA(0xf2b59a)
    var accentFromCover = false
    var glass = RGBA(0xffffff, 0.04)
    var material = Finish.regular
    var button = RGBA(0xffffff, 0.12)
    var icon = RGBA(0xfaf8f6)
    var buttonMaterial = Finish.regular
    var buttonShape = ButtonShape.circle
    var titleFont = "rounded"
    var bodyFont = "system"
    var radius = 26.0
    var border: RGBA?
    /// With a second colour the border becomes a gradient, which can travel around the widget.
    var border2: RGBA?
    var borderWidth = 1.5
    var borderSpin = 0.0
    var shadow: RGBA?
    var shadowSize = 16.0
}

struct Backdrop: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case color, gradient, aurora, cover, file
        var id: Self { self }
        var name: String {
            ["color": "one colour", "gradient": "gradient", "aurora": "moving aurora", "cover": "the song's cover", "file": "my photo or video"][rawValue]!
        }
    }
    var kind = Kind.color
    var color = RGBA(0x000000)
    var color2 = RGBA(0x3a2a63)
    var color3 = RGBA(0xb0587a)
    var angle = 90.0
    var file: String?
    var dim = 0.0
    var blur = 0.0
    /// Mixes its three colours from the cover of the song that is on.
    var fromCover = false
}

extension Backdrop {
    /// The same background in the colours of a cover.
    func painted(with cover: RGBA?) -> Backdrop {
        guard fromCover, let cover else { return self }
        func shade(_ part: Double) -> RGBA { RGBA(cover.r * part, cover.g * part, cover.b * part) }
        var copy = self
        (copy.color, copy.color2, copy.color3) = (shade(0.14), shade(0.45), shade(0.85))
        return copy
    }
}

/// A phone has no cursor, so the desktop app's cat cursor becomes something that pops up under the finger.
struct TouchEffect: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case none, paw, note, heart, star, ripple, own
        var id: Self { self }
        var name: String { ["none": "nothing", "paw": "cat paw", "note": "music note", "own": "my own text or emoji"][rawValue] ?? rawValue }
    }
    var kind = Kind.none
    var color = RGBA(0xf2b59a)
    var size = 34.0
    var text = "🐈"
}

enum WidgetKind: String, Codable, CaseIterable, Identifiable {
    case search, songs, player, cover, title, lyrics, controls, button, seek, volume, shelf
    case text, picture, clock, cat, panel, code
    var id: Self { self }

    var isMusic: Bool { ![.text, .picture, .clock, .cat, .panel, .code].contains(self) }
    var name: String {
        switch self {
        case .search: "search bar"
        case .songs: "song list"
        case .player: "mini player"
        case .title: "song title"
        case .controls: "play buttons"
        case .button: "one button"
        case .seek: "progress"
        case .shelf: "library bar"
        case .picture: "picture or video"
        case .code: "your own code"
        case .panel: "panel or dock"
        default: rawValue
        }
    }
    var icon: String {
        switch self {
        case .search: "magnifyingglass"
        case .songs: "music.note.list"
        case .player: "play.rectangle"
        case .cover: "opticaldisc"
        case .title: "textformat"
        case .lyrics: "quote.bubble"
        case .controls: "playpause"
        case .button: "button.programmable"
        case .seek: "slider.horizontal.below.rectangle"
        case .volume: "speaker.wave.2"
        case .shelf: "square.grid.2x2"
        case .text: "character.cursor.ibeam"
        case .picture: "photo"
        case .clock: "clock"
        case .cat: "cat"
        case .panel: "menubar.rectangle"
        case .code: "chevron.left.forwardslash.chevron.right"
        }
    }
    /// Size in points when first added.
    var size: CGSize {
        switch self {
        case .search: CGSize(width: 344, height: 52)
        case .songs: CGSize(width: 344, height: 360)
        case .player: CGSize(width: 344, height: 72)
        case .cover: CGSize(width: 280, height: 280)
        case .title: CGSize(width: 320, height: 72)
        case .lyrics: CGSize(width: 344, height: 200)
        case .controls: CGSize(width: 344, height: 80)
        case .button: CGSize(width: 64, height: 64)
        case .seek: CGSize(width: 344, height: 56)
        case .volume: CGSize(width: 280, height: 48)
        case .shelf: CGSize(width: 344, height: 56)
        case .text: CGSize(width: 240, height: 64)
        case .picture: CGSize(width: 200, height: 200)
        case .clock: CGSize(width: 240, height: 120)
        case .cat: CGSize(width: 144, height: 144)
        case .panel: CGSize(width: 344, height: 52)
        case .code: CGSize(width: 280, height: 200)
        }
    }
    /// Bars keep their height in a tiling, everything else stretches.
    var tileHeight: Double? { [.search, .shelf, .player, .title, .seek, .volume, .controls, .button, .panel].contains(self) ? Double(size.height) : nil }
    var smallest: CGSize {
        switch self {
        case .search, .seek, .volume, .shelf: CGSize(width: 120, height: 40)
        case .songs, .lyrics: CGSize(width: 160, height: 80)
        case .player: CGSize(width: 200, height: 56)
        case .controls: CGSize(width: 96, height: 40)
        default: CGSize(width: 40, height: 32)
        }
    }
    /// Bars and lists sit on glass; pictures, words and single buttons float on the background.
    var material: Finish? { [.search, .songs, .player, .shelf, .panel].contains(self) ? nil : Finish.none }

    struct Piece: Identifiable {
        let id, name, symbol: String
        /// The second face of a button that has two. It shares the first one's colours.
        var faceOnly = false
    }
    static let transport = [
        Piece(id: "shuffle", name: "shuffle", symbol: "shuffle"),
        Piece(id: "back", name: "previous", symbol: "backward.fill"),
        Piece(id: "play", name: "play", symbol: "play.fill"),
        Piece(id: "pause", name: "pause", symbol: "pause.fill", faceOnly: true),
        Piece(id: "next", name: "next", symbol: "forward.fill"),
        Piece(id: "repeat", name: "repeat", symbol: "repeat"),
    ]
    static let heart = Piece(id: "like", name: "like", symbol: "heart")
    /// The buttons in this widget that can each get their own symbol, colours and size.
    var pieces: [Piece] {
        switch self {
        case .controls: Self.transport
        case .player: [Self.heart] + Self.transport.filter { !["shuffle", "repeat"].contains($0.id) }
        case .songs: [Self.heart]
        case .shelf: Library.allCases.map { Piece(id: $0.rawValue, name: $0.name, symbol: $0.icon) }
        case .button: [Piece(id: "button", name: "button", symbol: "play.fill")]
        default: []
        }
    }
    /// The pieces of text that can each get their own colour, font, size and more.
    var texts: [(id: String, name: String)] {
        switch self {
        case .search: [("typed", "typed text"), ("placeholder", "hint")]
        case .songs: [("heading", "heading"), ("filter", "source filter"), ("title", "song titles"), ("artist", "artists"), ("time", "song lengths"), ("note", "messages")]
        case .player, .title: [("title", "title"), ("artist", "artist")]
        case .lyrics: [("now", "line being sung"), ("rest", "other lines")]
        case .seek: [("now", "time played"), ("left", "song length")]
        case .shelf: [("on", "chosen tab"), ("off", "other tabs")]
        case .text: [("text", "text")]
        case .clock: [("time", "time"), ("date", "date")]
        default: []
        }
    }
    var hasBar: Bool { [.seek, .volume, .player].contains(self) }
    /// The words in this widget that can be rewritten.
    var words: [(id: String, normal: String)] {
        switch self {
        case .search: [("placeholder", "search songs")]
        case .songs: Library.allCases.map { ($0.rawValue, $0.name) }
        case .shelf: Library.allCases.map { ($0.rawValue, $0.short) }
        case .title: [("empty", "nothing playing"), ("emptyArtist", "pick a song")]
        case .player, .panel: [("empty", "nothing playing")]
        case .lyrics: [("empty", "lyrics show up here")]
        default: []
        }
    }
}

enum Library: String, Codable, CaseIterable, Identifiable {
    case search, liked, recent, queue
    var id: Self { self }
    var name: String { ["search": "search results", "liked": "liked songs", "recent": "recently played", "queue": "up next"][rawValue]! }
    var short: String { ["search": "search", "liked": "liked", "recent": "recent", "queue": "up next"][rawValue]! }
    var icon: String { ["search": "magnifyingglass", "liked": "heart.fill", "recent": "clock.arrow.circlepath", "queue": "list.bullet"][rawValue]! }
}

/// One piece of text: a song's title, its artist, the clock's date and so on. Nil follows the widget.
struct TextLook: Codable, Equatable {
    enum Letters: String, Codable, CaseIterable, Identifiable {
        case normal, lowercase, uppercase
        var id: Self { self }
    }
    var hidden = false
    var color: RGBA?
    var font: String?
    var size = 1.0
    var bold = 0.0
    var italic = false
    var underline = false
    var spacing = 0.0
    var letters = Letters.normal
    var glow: RGBA?
}

/// The progress, volume and mini player bars.
struct BarLook: Codable, Equatable {
    var fill: RGBA?
    var track: RGBA?
    var knob: RGBA?
    var thickness = 5.0
    var knobSize = 16.0
}

/// The parts of the app that are not widgets.
struct Chrome: Codable, Equatable {
    var plus = true
    /// Fractions of the canvas, like a widget.
    var plusX = 0.93, plusY = 0.035
    var plusLook = ButtonLook()
    var dots = true
    var dotOn: RGBA?
    var dotOff: RGBA?
    var dotSize = 7.0
    var dotsY = 0.985
    var messageText: RGBA?
    var messageFill: RGBA?
    var messageFinish = Finish.regular
    var messageAtBottom = false
    var messageSize = 15.0
    var messageCorners = 22.0
    /// The editor you change all this with.
    var editorText: RGBA?
    var editorAccent: RGBA?
    var editorFill: RGBA?
    var editorFont = "rounded"
    var gridColor: RGBA?
    var statusBar = true
    /// Reworded app messages, by Notice.
    var words: [String: String] = [:]
    var haptics = true
    var wholeScreen = false
}

struct ButtonLook: Codable, Equatable {
    var hidden = false
    var finish: Finish?
    var shape: ButtonShape?
    var border: RGBA?
    var borderWidth = 1.5
    /// An SF Symbol name, or any text or emoji.
    var symbol: String?
    var color: RGBA?
    var fill: RGBA?
    var size = 1.0
}

/// Anything left nil follows the theme.
struct Look: Codable, Equatable {
    var material: Finish?
    var glass: RGBA?
    var text: RGBA?
    var accent: RGBA?
    var button: RGBA?
    var icon: RGBA?
    var font: String?
    var radius: Double?
    var scale = 1.0
    var bold = 0.0
    var opacity = 1.0
    var turn = 0.0
    var padding = 1.0
    var border: RGBA?
    var border2: RGBA?
    var borderWidth: Double?
    var borderSpin: Double?
    var shadow: RGBA?
    var shadowSize: Double?
}

struct Options: Codable, Equatable {
    enum Align: String, Codable, CaseIterable, Identifiable {
        case leading, center, trailing
        var id: Self { self }
    }
    var text = "write something"
    var align = Align.leading
    var file: String?
    var fill = true
    var oneLine = false
    var list: Library?
    var steps = [Step()]
    var modules: [Module] = []
    var moduleGap = 10.0
    var buttons: [String: ButtonLook] = [:]
    var words: [String: String] = [:]
    var texts: [String: TextLook] = [:]
    var bar = BarLook()
    var rowSize = 1.0
    var rowGap = 4.0
    var rowCorners = 14.0
    var artRadius: Double?
    var showArt = true
    var showFilter = true
    var highlight: RGBA?
    var spin = false
    var catLines = RGBA(0x1b1a1c)
    var day24 = true
    var seconds = false
    var date = true
    var fur = RGBA(0xe9a15b)
    var code = "<h1 style=\"font:600 32px ui-rounded;color:white\">hello</h1>"
}

/// Position and size are fractions of the canvas, so a layout fits any iPhone.
struct Widget: Codable, Equatable, Identifiable {
    var id = UUID()
    var kind: WidgetKind
    var x = 0.0, y = 0.0, w = 0.0, h = 0.0
    /// Shown on every page instead of only its own.
    var pinned = false
    /// Stuck to a side of the screen on every page. Tiles make room for it.
    var edge = Edge.none
    var edgeGap = 8.0
    enum Shown: String, Codable, CaseIterable, Identifiable {
        case always, playing, paused, called
        var id: Self { self }
        var name: String { ["playing": "while music plays", "paused": "while nothing plays", "called": "when a button or gesture asks"][rawValue] ?? rawValue }
    }
    var shown = Shown.always
    /// Stays where it was put while the rest of the page tiles.
    var floats = false
    var share = 1.0
    /// Its height in a tiling. Zero stretches it.
    var height: Double?
    var binds: [Bind] = []
    /// Came with a ready-made desktop, and leaves with it.
    var extra = false
    var look = Look()
    var options = Options()

    var onEveryPage: Bool { pinned || edge != .none }
    var tileHeight: Double? {
        guard let height else { return kind.tileHeight }
        return height > 0 ? height : nil
    }

    func word(_ key: String) -> String {
        if let own = options.words[key], !own.isEmpty { return own }
        return kind.words.first { $0.id == key }?.normal ?? ""
    }

    /// Its place on the endless canvas, which has no sides to stay inside of.
    func freeRect(in canvas: CGSize) -> CGRect {
        CGRect(x: (x * canvas.width).rounded(), y: (y * canvas.height).rounded(),
               width: min(canvas.width * 4, max(kind.smallest.width, (w * canvas.width).rounded())),
               height: min(canvas.height * 4, max(kind.smallest.height, (h * canvas.height).rounded())))
    }
    func rect(in canvas: CGSize) -> CGRect {
        if edge != .none { return edgeRect(in: canvas) }
        let width = min(canvas.width, max(kind.smallest.width, (w * canvas.width).rounded()))
        let height = min(canvas.height, max(kind.smallest.height, (h * canvas.height).rounded()))
        return CGRect(x: min(max(0, (x * canvas.width).rounded()), canvas.width - width),
                      y: min(max(0, (y * canvas.height).rounded()), canvas.height - height), width: width, height: height)
    }
    private func edgeRect(in canvas: CGSize) -> CGRect {
        let gap = min(60, max(0, edgeGap))
        let wide = Double(canvas.width) - gap * 2, tall = Double(canvas.height) - gap * 2
        let across = min(wide, max(24, (w * canvas.width).rounded())), down = min(tall, max(24, (h * canvas.height).rounded()))
        switch edge {
        case .none, .top: return CGRect(x: gap, y: gap, width: wide, height: down)
        case .bottom: return CGRect(x: gap, y: Double(canvas.height) - gap - down, width: wide, height: down)
        case .left: return CGRect(x: gap, y: gap, width: across, height: tall)
        case .right: return CGRect(x: Double(canvas.width) - gap - across, y: gap, width: across, height: tall)
        }
    }
    mutating func set(_ rect: CGRect, in canvas: CGSize) {
        guard canvas.width > 0, canvas.height > 0 else { return }
        (x, y, w, h) = (rect.minX / canvas.width, rect.minY / canvas.height, rect.width / canvas.width, rect.height / canvas.height)
    }
}

struct Page: Codable, Equatable, Identifiable {
    var id = UUID()
    var name = "page"
    /// Its own background, instead of the shared one.
    var back: Backdrop?
    var tile = Tile()
    /// Kept out of the other pages. It slides over them when something asks for it.
    var drawer = false
    /// Where it lies on the endless canvas, counted in screens. Next to the page before it unless moved.
    var across: Double?
    var down = 0.0
    /// Came with a ready-made desktop, and leaves with it.
    var extra = false
    var widgets: [Widget] = []
}

struct Layout: Codable, Equatable {
    var theme = Theme()
    var back = Backdrop()
    var touch = TouchEffect()
    var pages = [Page()]
    var chrome = Chrome()
    var desk = Desk()
    var motion = Motion()
    var habits = Habits()
    var binds = [Bind(touch: .hold, steps: [Step(action: .customise)])]
    var rules: [Rule] = []

    var isEmpty: Bool { pages.allSatisfy(\.widgets.isEmpty) }
    var widgets: [Widget] { pages.flatMap(\.widgets) }
    /// Names of the user's own files this layout needs.
    var files: Set<String> {
        var names = Set(widgets.compactMap(\.options.file))
        for file in ([back] + pages.compactMap(\.back)).compactMap(\.file) { names.insert(file) }
        let fonts = [theme.titleFont, theme.bodyFont, chrome.editorFont] + widgets.compactMap(\.look.font)
            + widgets.flatMap { $0.options.texts.values.compactMap(\.font) }
        for font in fonts where font.hasPrefix("file:") {
            names.insert(String(font.dropFirst(5)))
        }
        return names
    }
}

// MARK: - Ready-made looks

struct Preset: Identifiable {
    let name: String
    let theme: Theme
    let back: Backdrop
    var id: String { name }

    private init(_ name: String, text: UInt32, accent: UInt32, glass: RGBA, colors: (UInt32, UInt32, UInt32), kind: Backdrop.Kind = .aurora, font: String = "rounded") {
        self.name = name
        let ink = RGBA(text)
        theme = Theme(name: name, text: ink, accent: RGBA(accent), glass: glass, button: RGBA(ink.r, ink.g, ink.b, 0.12), icon: ink, titleFont: font)
        back = Backdrop(kind: kind, color: RGBA(colors.0), color2: RGBA(colors.1), color3: RGBA(colors.2))
    }

    static let all = [
        Preset("night", text: 0xfaf8f6, accent: 0xf2b59a, glass: RGBA(0xffffff, 0.04), colors: (0x000000, 0x1f1f22, 0x3a2a24), kind: .color),
        Preset("dusk", text: 0xffffff, accent: 0xffc27a, glass: RGBA(0x1a1033, 0.15), colors: (0x1b1440, 0x7a3b78, 0xf08a5d)),
        Preset("tide", text: 0xf2fbff, accent: 0x7fe3e0, glass: RGBA(0x062330, 0.15), colors: (0x04202f, 0x0c6e8a, 0x35b6a4)),
        Preset("cherry", text: 0x3b1526, accent: 0xd02f6b, glass: RGBA(0xffffff, 0.2), colors: (0xffe3ec, 0xffa9c5, 0xffd9b8)),
        Preset("moss", text: 0xf3f7ea, accent: 0xc8e36d, glass: RGBA(0x10200f, 0.15), colors: (0x0f1f14, 0x3c6b3a, 0xa7b84f), font: "serif"),
        Preset("paper", text: 0x26221e, accent: 0xa8472c, glass: RGBA(0xffffff, 0.2), colors: (0xece6da, 0xd9cdb8, 0xf7f2e7), kind: .gradient, font: "serif"),
    ]
}

extension Layout {
    /// Everything a player needs, on two pages: one to find songs, one for the song that is on.
    static func starter(in canvas: CGSize) -> [Page] {
        let gap = 16.0
        let wide = Double(canvas.width) - gap * 2, tall = Double(canvas.height)
        func make(_ kind: WidgetKind, _ y: Double, _ height: Double, inset: Double = 0, _ change: (inout Widget) -> Void = { _ in }) -> Widget {
            var widget = Widget(kind: kind)
            widget.look.material = kind.material
            widget.set(CGRect(x: gap + inset, y: y, width: wide - inset * 2, height: height), in: canvas)
            change(&widget)
            return widget
        }
        let top = 56.0
        let bar = 72.0
        let bottom = tall - 28
        let listTop = top + 52 + 12 + 56 + 12
        let find = Page(name: "find", widgets: [
            make(.search, top, 52), make(.shelf, top + 64, 56),
            make(.songs, listTop, bottom - bar - 12 - listTop), make(.player, bottom - bar, bar),
        ])

        let art = min(wide, tall * 0.42)
        var y = top
        var widgets = [make(.cover, y, art, inset: (wide - art) / 2)]
        y += art + 20
        widgets.append(make(.title, y, 68) { $0.options.align = .center })
        y += 68 + 8
        widgets.append(make(.seek, y, 56))
        y += 56 + 8
        widgets.append(make(.controls, y, 80))
        y += 80 + 12
        if bottom - y >= 80 {
            widgets.append(make(.lyrics, y, bottom - y) { $0.options.oneLine = true; $0.options.align = .center })
        }
        return [find, Page(name: "playing", widgets: widgets)]
    }
}
