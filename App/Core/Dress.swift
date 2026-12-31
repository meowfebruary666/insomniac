// How things are dressed: frames, patterns, title bars, colour schemes, weather. No views in here.
import Foundation

/// Something the editor can show in words.
protocol Worded { var name: String { get } }
/// One of a few, by the name it has in the config, with nicer words for people.
protocol Choice: Codable, CaseIterable, Identifiable, Hashable, RawRepresentable, Worded where RawValue == String {
    static var said: [String: String] { get }
}
extension Choice {
    var id: Self { self }
    var name: String { Self.said[rawValue] ?? rawValue }
}
extension Finish: Worded {}
extension Backdrop.Kind: Worded {}
extension TouchEffect.Kind: Worded {}
extension Flow: Worded {}
extension Tile.Kind: Worded {}
extension Motion.Curve: Worded {}
extension Motion.Turn: Worded {}
extension Habits.Tap: Worded {}
extension Bind.Touch: Worded {}
extension Rule.Moment: Worded {}
extension Module.Kind: Worded {}
extension ButtonAction: Worded {}
extension Widget.Shown: Worded {}
extension Library: Worded {}
extension WidgetKind: Worded {}

/// How corners are cut.
enum Corner: String, Choice {
    case round, bevel, scoop, notch
    static let said = ["bevel": "cut off", "scoop": "scooped out", "notch": "stepped"]
}
enum Outline: String, Choice {
    case none, slant, slantBack, arrow, arrowBack, chevron, tab, bowl, hexagon, ticket, torn, circle, diamond
    static let said = ["none": "as it is", "slant": "leaning /", "slantBack": "leaning \\", "arrow": "arrow >", "arrowBack": "arrow <", "chevron": "arrow with a tail", "bowl": "tab, upside down", "torn": "torn paper"]
}
enum LineStyle: String, Choice {
    case solid, dashed, dotted, double, brackets, neon, groove, ridge, inset, outset
    static let said = ["solid": "one line", "dashed": "dashes", "dotted": "dots", "double": "two lines", "brackets": "only at the corners", "groove": "carved in", "ridge": "standing out", "inset": "pressed in, like old windows", "outset": "raised, like old windows"]
}
enum Sides: String, Choice {
    case all, top, bottom, left, right, topBottom, leftRight
    static let said = ["all": "every side", "top": "the top", "bottom": "the bottom", "left": "the left", "right": "the right", "topBottom": "top and bottom", "leftRight": "left and right"]
}
enum Pattern: String, Choice {
    case none, dots, grid, lines, stripes, checker, crosses, zigzag, waves, scales, bricks, triangles, tiles, noise
    static let said = ["none": "nothing", "checker": "squares", "tiles": "stairwell tiles"]
}
enum Mix: String, Choice {
    case normal, multiply, screen, overlay, dodge, difference, hue, luminosity
    static let said = ["normal": "normally", "multiply": "darkens", "screen": "lightens", "overlay": "stronger contrast", "dodge": "glows", "difference": "inverted", "hue": "only its colour", "luminosity": "only its light"]
}

/// What can be done to the frame of anything. Nothing set means it follows whatever is said for all of its sort.
struct Trim: Codable, Equatable {
    var corner: Corner?
    var topLeft: Double?, topRight: Double?, bottomRight: Double?, bottomLeft: Double?
    var shape: Outline?
    /// Makes a gradient together with the first colour.
    var fill2: RGBA?
    var fillAngle: Double?
    var pattern: Pattern?
    var patternColor: RGBA?
    var patternSize: Double?
    var line: LineStyle?
    var sides: Sides?
    var outer: RGBA?
    var outerWidth: Double?, outerGap: Double?
    var inner: RGBA?
    var innerWidth: Double?
    var shadowX: Double?, shadowY: Double?
    /// A second copy of the shape instead of a soft shadow.
    var shadowSharp: Bool?
    var shadowIn: RGBA?
    var shadowInSize: Double?
    var glow: RGBA?
    var glowSize: Double?
    var bright: Double?, contrast: Double?, colorful: Double?, hue: Double?, sepia: Double?, blur: Double?
    var blend: Mix?
    var padTop: Double?, padRight: Double?, padBottom: Double?, padLeft: Double?
    var moveX: Double?, moveY: Double?, tiltX: Double?, tiltY: Double?, skew: Double?

    var isPlain: Bool { self == Trim() }
    /// Takes whatever this one leaves open from another.
    func over(_ o: Trim) -> Trim {
        var t = self
        t.corner = corner ?? o.corner
        (t.topLeft, t.topRight, t.bottomRight, t.bottomLeft) = (topLeft ?? o.topLeft, topRight ?? o.topRight, bottomRight ?? o.bottomRight, bottomLeft ?? o.bottomLeft)
        t.shape = shape ?? o.shape
        t.fill2 = fill2 ?? o.fill2
        t.fillAngle = fillAngle ?? o.fillAngle
        t.pattern = pattern ?? o.pattern
        t.patternColor = patternColor ?? o.patternColor
        t.patternSize = patternSize ?? o.patternSize
        t.line = line ?? o.line
        t.sides = sides ?? o.sides
        t.outer = outer ?? o.outer
        (t.outerWidth, t.outerGap) = (outerWidth ?? o.outerWidth, outerGap ?? o.outerGap)
        t.inner = inner ?? o.inner
        t.innerWidth = innerWidth ?? o.innerWidth
        (t.shadowX, t.shadowY) = (shadowX ?? o.shadowX, shadowY ?? o.shadowY)
        t.shadowSharp = shadowSharp ?? o.shadowSharp
        t.shadowIn = shadowIn ?? o.shadowIn
        t.shadowInSize = shadowInSize ?? o.shadowInSize
        t.glow = glow ?? o.glow
        t.glowSize = glowSize ?? o.glowSize
        (t.bright, t.contrast, t.colorful) = (bright ?? o.bright, contrast ?? o.contrast, colorful ?? o.colorful)
        (t.hue, t.sepia, t.blur) = (hue ?? o.hue, sepia ?? o.sepia, blur ?? o.blur)
        t.blend = blend ?? o.blend
        (t.padTop, t.padRight, t.padBottom, t.padLeft) = (padTop ?? o.padTop, padRight ?? o.padRight, padBottom ?? o.padBottom, padLeft ?? o.padLeft)
        (t.moveX, t.moveY, t.tiltX, t.tiltY, t.skew) = (moveX ?? o.moveX, moveY ?? o.moveY, tiltX ?? o.tiltX, tiltY ?? o.tiltY, skew ?? o.skew)
        return t
    }
}

/// How something looks for a moment: pressed, switched on, or while music plays.
struct Feel: Codable, Equatable {
    var fill: RGBA?
    var text: RGBA?
    var border: RGBA?
    var borderWidth: Double?
    var glow: RGBA?
    var glowSize: Double?
    var corners: Double?
    var size: Double?
    var lift: Double?
    var turn: Double?
    var solid: Double?

    var isPlain: Bool { self == Feel() }
    func over(_ o: Feel) -> Feel {
        Feel(fill: fill ?? o.fill, text: text ?? o.text, border: border ?? o.border, borderWidth: borderWidth ?? o.borderWidth, glow: glow ?? o.glow, glowSize: glowSize ?? o.glowSize,
             corners: corners ?? o.corners, size: size ?? o.size, lift: lift ?? o.lift, turn: turn ?? o.turn, solid: solid ?? o.solid)
    }
}

/// The title bar of a widget.
struct Head: Codable, Equatable {
    enum Kind: String, Choice {
        case none, name, bar
        static let said = ["none": "nothing", "name": "its name, in the border", "bar": "a title bar"]
    }
    enum Buttons: String, Choice {
        case none, line, dots, squares, symbols
        static let said = ["none": "nothing", "line": "a small line"]
    }
    var kind: Kind?
    /// {widget}, {song} and {artist} are filled in.
    var says: String?
    var height: Double?
    var below: Bool?
    var align: Options.Align?
    var font: String?
    var size: Double?
    var letters: TextLook.Letters?
    var fill: RGBA?
    var fill2: RGBA?
    var text: RGBA?
    var buttons: Buttons?
    var buttonsRight: Bool?
    var color1: RGBA?, color2: RGBA?, color3: RGBA?
    var line: RGBA?
    var lineWidth: Double?

    func over(_ o: Head) -> Head {
        var h = self
        h.kind = kind ?? o.kind
        h.says = says ?? o.says
        h.height = height ?? o.height
        h.below = below ?? o.below
        h.align = align ?? o.align
        h.font = font ?? o.font
        h.size = size ?? o.size
        h.letters = letters ?? o.letters
        (h.fill, h.fill2, h.text) = (fill ?? o.fill, fill2 ?? o.fill2, text ?? o.text)
        h.buttons = buttons ?? o.buttons
        h.buttonsRight = buttonsRight ?? o.buttonsRight
        (h.color1, h.color2, h.color3) = (color1 ?? o.color1, color2 ?? o.color2, color3 ?? o.color3)
        h.line = line ?? o.line
        h.lineWidth = lineWidth ?? o.lineWidth
        return h
    }
}

/// How a part of the app that is not a widget looks. Anything left empty is as it always was.
struct Surface: Codable, Equatable {
    var finish: Finish?
    var fill: RGBA?
    var corners: Double?
    var padding: Double?
    var border: RGBA?
    var borderWidth = 1.5
    var shadow: RGBA?
    var shadowSize = 16.0
    var solid = 1.0
    var trim = Trim()

    var isPlain: Bool { self == Surface() }
}

/// Said once for every widget, or for every widget of one sort. A widget's own settings count first, then its sort, then all, then the theme.
struct Sort: Codable, Equatable {
    var look = Look()
    var text = TextLook()
    var button = ButtonLook()
    var bar = BarLook()
}

/// Sixteen colours, the way terminals have them. Changing one changes it everywhere it is used.
struct Palette: Codable, Equatable {
    var name = "insomniac"
    var back = RGBA(0x0b0a0c), raised = RGBA(0x1d1b1f), chosen = RGBA(0x38312f), faded = RGBA(0x6d655f)
    var soft = RGBA(0xb3a9a1), text = RGBA(0xfaf8f6), light = RGBA(0xf5efe9), bright = RGBA(0xfffdfb)
    var red = RGBA(0xe8796f), orange = RGBA(0xf2b59a), yellow = RGBA(0xf2c879), green = RGBA(0x9ccf8e)
    var teal = RGBA(0x8ccfc4), blue = RGBA(0x8fb4f0), purple = RGBA(0xc3a2f0), brown = RGBA(0x9a7560)
    /// How colours are made out of a picture.
    var maker = Maker.calm
    var strength = 1.0, darkness = 1.0, turned = 0.0

    static let slots: [(name: String, path: WritableKeyPath<Palette, RGBA>)] = [
        ("background", \.back), ("raised", \.raised), ("chosen", \.chosen), ("faded", \.faded), ("soft text", \.soft), ("text", \.text), ("light", \.light), ("brightest", \.bright),
        ("red", \.red), ("orange", \.orange), ("yellow", \.yellow), ("green", \.green), ("teal", \.teal), ("blue", \.blue), ("purple", \.purple), ("brown", \.brown),
    ]
    var colors: [RGBA] { Self.slots.map { self[keyPath: $0.path] } }

    /// Sixteen hex colours in the order of base16 files, however they are separated.
    init?(name: String, text: String) {
        self.init()
        let found = text.split { !$0.isHexDigit && $0 != "#" }.map { $0.replacingOccurrences(of: "#", with: "") }.filter { $0.count == 6 }.compactMap { UInt32($0, radix: 16) }
        guard found.count == 16 else { return nil }
        self.name = name
        for (slot, color) in zip(Self.slots, found) { self[keyPath: slot.path] = RGBA(color) }
    }
    init() {}
}

enum Falls: String, Choice {
    case nothing, petals, leaves, embers, bubbles, fireflies, dust, confetti, own
    static let said = ["embers": "embers going up", "dust": "dust in the light", "own": "my own text or emoji"]
}
/// Weather and old screens, over everything but the video.
struct Effects: Codable, Equatable {
    var falls = Falls.nothing
    var fallsText = "🍂"
    var fallsColor = RGBA(0xf2b59a)
    var fallsMany = 40.0, fallsSize = 14.0, fallsSpeed = 1.0, fallsWind = 0.3
    var fallsFront = false
    var snow = 0.0, rain = 0.0
    var weatherColor = RGBA(0xffffff)
    var grain = 0.0, scanlines = 0.0, scanSize = 3.0, vignette = 0.0, flicker = 0.0, warm = 0.0
    var bright = 1.0, contrast = 1.0, colorful = 1.0, hue = 0.0, sepia = 0.0
    var invert = false
    /// Everything in shades between two colours.
    var duo = 0.0
    var duoDark = RGBA(0x1a1033), duoLight = RGBA(0xffc9a8)

    var filters: Bool { bright != 1 || contrast != 1 || colorful != 1 || hue != 0 || sepia != 0 || invert }
}

// MARK: - Putting it together

extension Look {
    /// What is said here on top of what is said for all. Sizes multiply, so both still count.
    func over(_ o: Look) -> Look {
        var l = self
        l.material = material ?? o.material
        l.glass = glass ?? o.glass
        (l.text, l.accent, l.button, l.icon) = (text ?? o.text, accent ?? o.accent, button ?? o.button, icon ?? o.icon)
        l.font = font ?? o.font
        l.radius = radius ?? o.radius
        l.scale = scale * o.scale
        l.bold = bold + o.bold
        l.opacity = opacity * o.opacity
        l.turn = turn + o.turn
        l.padding = padding * o.padding
        // A widget with a border of its own does not get half of somebody else's gradient.
        l.border2 = border2 ?? (border == nil ? o.border2 : nil)
        l.border = border ?? o.border
        (l.borderWidth, l.borderSpin) = (borderWidth ?? o.borderWidth, borderSpin ?? o.borderSpin)
        (l.shadow, l.shadowSize) = (shadow ?? o.shadow, shadowSize ?? o.shadowSize)
        l.trim = trim.over(o.trim)
        l.head = head.over(o.head)
        l.playing = playing.over(o.playing)
        l.animate = animate + o.animate.filter { other in !animate.contains { $0.when == other.when } }
        return l
    }
}
extension TextLook {
    func over(_ o: TextLook) -> TextLook {
        guard o != TextLook() else { return self }
        guard self != TextLook() else { return o }
        var t = self
        let plain = TextLook()
        func pick<V: Equatable>(_ path: WritableKeyPath<TextLook, V>) { if self[keyPath: path] == plain[keyPath: path] { t[keyPath: path] = o[keyPath: path] } }
        pick(\.hidden); pick(\.color); pick(\.font); pick(\.italic); pick(\.underline); pick(\.spacing); pick(\.letters); pick(\.glow); pick(\.glowSize)
        pick(\.color2); pick(\.angle); pick(\.shine); pick(\.outline); pick(\.outlineWidth); pick(\.hollow)
        pick(\.shadow); pick(\.shadowX); pick(\.shadowY); pick(\.shadowBlur); pick(\.line); pick(\.lineColor)
        pick(\.fill); pick(\.fillCorners); pick(\.fillSpace); pick(\.solid); pick(\.tall); pick(\.wide); pick(\.turn)
        pick(\.before); pick(\.after); pick(\.most); pick(\.long); pick(\.scroll); pick(\.animate)
        t.size = size * o.size
        t.bold = bold + o.bold
        return t
    }
}
extension ButtonLook {
    func over(_ o: ButtonLook) -> ButtonLook {
        guard o != ButtonLook() else { return self }
        guard self != ButtonLook() else {
            var all = o
            // One symbol for every button would make them impossible to tell apart.
            (all.symbol, all.words, all.hidden) = (nil, "", false)
            return all
        }
        var b = self
        b.finish = finish ?? o.finish
        b.shape = shape ?? o.shape
        if border == nil { (b.border, b.borderWidth) = (o.border, o.borderWidth) }
        (b.color, b.fill, b.glow) = (color ?? o.color, fill ?? o.fill, glow ?? o.glow)
        if shadow == nil { (b.shadow, b.shadowSize) = (o.shadow, o.shadowSize) }
        b.size = size * o.size
        b.wide = wide * o.wide
        b.symbolSize = symbolSize * o.symbolSize
        b.thick = thick + o.thick
        b.solidSymbol = solidSymbol || o.solidSymbol
        b.trim = trim.over(o.trim)
        b.pressed = pressed.over(o.pressed)
        b.on = on.over(o.on)
        b.animate = animate + o.animate.filter { other in !animate.contains { $0.when == other.when } }
        return b
    }
}
extension BarLook {
    func over(_ o: BarLook) -> BarLook { self == BarLook() ? o : self }
}

extension Layout {
    /// What is said for every widget and for this sort, before the widget's own.
    func sort(_ kind: WidgetKind) -> Sort {
        guard let own = kinds[kind.rawValue] else { return all }
        return Sort(look: own.look.over(all.look), text: own.text.over(all.text), button: own.button.over(all.button), bar: own.bar.over(all.bar))
    }

    /// Changes a colour everywhere it is used, however see-through it is there.
    func recoloured(_ pairs: [(from: RGBA, to: RGBA)]) -> Layout {
        let pairs = pairs.filter { $0.from != $0.to }
        guard !pairs.isEmpty, let data = try? JSONEncoder().encode(self), let tree = try? JSONSerialization.jsonObject(with: data) else { return self }
        func walk(_ node: Any) -> Any {
            if let list = node as? [Any] { return list.map(walk) }
            guard let all = node as? [String: Any] else { return node }
            if all.count == 4, let r = all["r"] as? Double, let g = all["g"] as? Double, let b = all["b"] as? Double {
                guard let hit = pairs.first(where: { abs($0.from.r - r) + abs($0.from.g - g) + abs($0.from.b - b) < 0.006 }) else { return node }
                var new = all
                (new["r"], new["g"], new["b"]) = (hit.to.r, hit.to.g, hit.to.b)
                return new
            }
            return all.mapValues(walk)
        }
        guard let new = try? JSONSerialization.data(withJSONObject: walk(tree)), var layout = try? JSONDecoder().decode(Layout.self, from: new) else { return self }
        layout.palette.name = palette.name
        return layout
    }
    /// Puts on a colour scheme. Whatever the user painted in the old scheme's colours follows.
    mutating func wear(_ new: Palette) {
        let old = palette
        self = recoloured(zip(old.colors, new.colors).map { ($0, $1) })
        palette = new
        (palette.maker, palette.strength, palette.darkness, palette.turned) = (old.maker, old.strength, old.darkness, old.turned)
        theme.name = new.name
        theme.text = new.text
        theme.icon = new.text
        theme.accent = new.orange.distance(new.back) > 0.25 ? new.orange : new.blue
        theme.glass = RGBA(new.raised.r, new.raised.g, new.raised.b, theme.material == .solid ? 1 : 0.35)
        theme.button = RGBA(new.chosen.r, new.chosen.g, new.chosen.b, theme.buttonMaterial == .solid ? 1 : 0.5)
        if theme.border != nil { theme.border = theme.accent }
        if theme.border2 != nil { theme.border2 = new.purple }
        func paint(_ back: inout Backdrop) { (back.color, back.color2, back.color3) = (new.back, new.chosen, new.purple) }
        paint(&back)
        for at in pages.indices where pages[at].back != nil { paint(&pages[at].back!) }
    }
    mutating func change(_ slot: WritableKeyPath<Palette, RGBA>, to color: RGBA) {
        let old = palette[keyPath: slot]
        self = recoloured([(old, color)])
        palette[keyPath: slot] = color
    }
}
extension RGBA {
    func distance(_ o: RGBA) -> Double { (abs(r - o.r) + abs(g - o.g) + abs(b - o.b)) / 3 }
    func mixed(_ o: RGBA, _ part: Double) -> RGBA { RGBA(r + (o.r - r) * part, g + (o.g - g) * part, b + (o.b - b) * part) }
    func faint(_ part: Double) -> RGBA { RGBA(r, g, b, a * part) }
}

enum Schemes {
    static let all: [Palette] = text.split(separator: "\n").compactMap { line in
        let parts = line.split(separator: "|")
        return parts.count == 2 ? Palette(name: String(parts[0]), text: String(parts[1])) : nil
    }
    // From tinted-theming, MIT licence. The licence is in pc/assets/schemes-LICENSE.txt.
    private static let text = """
    panelki|12151c 1b202a 262d3a 566072 98a1af d8d6cf e8e4da f6f1e4 c05f45 e09a4a f2c46d 7d9a78 6f9ca3 7f9cc0 9a88a8 7a5c48
    podyezd|1d2c28 294039 38564c 7d978d b4c1b3 ece6d3 f4efe0 fffaf0 c0583f d08a45 dfbb62 8fb37a 8cc4b5 7fa3b8 a98da5 7d5a3c
    kovyor|240a0d 38110f 531c1c 9a5a50 cfa88b f1dfc3 f8ebd5 fff6e6 d3473c dd8038 e6b65e 8aa565 65a39d 6d8fc4 b0688a 7a4630
    elektronika|050a09 0c1513 14211e 3f625a 74a99d 9af0d8 b9ffe9 e4fff7 ff6a4d ffae4d f3e37a 6dffb0 52f2d0 5cc8ff a49bff c98a5a
    kosmos|0b0f2c 151a42 212860 6068a4 a3a8cf f2e6d0 f8efdd fff8ea ec5a4d f2945a f5c86a 8accab 70d0d2 829df5 bf8ee8 a06c5a
    plakat|efe3c8 e4d4b2 d2be94 85765a 564c3d 1d1a17 120f0d 000000 c8281e c2501a a8700f 55702f 2f6e6c 2f4f7f 6b3f63 7a4a2a
    apprentice|262626 303030 3a3a3a 444444 6c6c6c bcbcbc dfdfdf ffffff af5f5f ff8700 87875f 5f875f 5f8787 5f87af 5f5f87 af5f5f
    ayu dark|0b0e14 131721 202229 3e4b59 bfbdb6 e6e1cf ece8db f2f0e7 f07178 ff8f40 ffb454 aad94c 95e6cb 59c2ff d2a6ff e6b450
    ayu light|f8f9fa edeff1 d2d4d8 a0a6ac 8a9199 5c6166 4e5257 404447 f07171 fa8d3e f2ae49 6cbf49 4cbf99 399ee6 a37acc e6ba7e
    ayu mirage|1f2430 242936 323844 4a5059 707a8c cccac2 d9d7ce f3f4f5 f28779 ffad66 ffd173 d5ff80 95e6cb 73d0ff d4bfff f27983
    black metal|000000 121212 222222 333333 999999 c1c1c1 999999 c1c1c1 5f8787 aaaaaa a06666 dd9999 aaaaaa 888888 999999 444444
    carbonfox|161616 252525 353535 484848 7b7c7e f2f4f8 b6b8bb e4e4e5 ee5396 3ddbd9 08bdba 25be6a 33b1ff 78a9ff be95ff ff7eb6
    catppuccin frappe|303446 292c3c 414559 51576d 626880 c6d0f5 f2d5cf babbf1 e78284 ef9f76 e5c890 a6d189 81c8be 8caaee ca9ee6 eebebe
    catppuccin latte|eff1f5 e6e9ef ccd0da bcc0cc acb0be 4c4f69 dc8a78 7287fd d20f39 fe640b df8e1d 40a02b 179299 1e66f5 8839ef dd7878
    catppuccin macchiato|24273a 1e2030 363a4f 494d64 5b6078 cad3f5 f4dbd6 b7bdf8 ed8796 f5a97f eed49f a6da95 8bd5ca 8aadf4 c6a0f6 f0c6c6
    catppuccin mocha|1e1e2e 181825 313244 45475a 585b70 cdd6f4 f5e0dc b4befe f38ba8 fab387 f9e2af a6e3a1 94e2d5 89b4fa cba6f7 f2cdcd
    dawnfox|faf4ed ebe0df ebdfe4 5f5695 a8a3b3 575279 625c87 e6ebf3 b4637a d7827e ea9d34 618774 56949f 286983 907aa9 d685af
    dracula|282a36 21222c 44475a 6272a4 9ea8c7 f8f8f2 f8f8f2 ffffff ff5555 ffb86c f1fa8c 50fa7b 8be9fd bd93f9 ff79c6 993333
    embers|16130f 2c2620 433b32 5a5047 8a8075 a39a90 beb6ae dbd6d1 826d57 828257 6d8257 57826d 576d82 6d5782 82576d 825757
    everforest|2d353b 343f44 475258 859289 9da9a0 d3c6aa e6e2cc fdf6e3 e67e80 e69875 dbbc7f a7c080 83c092 7fbbb3 d699b6 9da9a0
    everforest dark hard|272e33 2e383c 414b50 859289 9da9a0 d3c6aa edeada fffbef e67e80 e69875 dbbc7f a7c080 83c092 7fbbb3 d699b6 9da9a0
    everforest dark soft|333c43 3a464c 4d5960 859289 9da9a0 d3c6aa ddd8be f3ead3 e67e80 e69875 dbbc7f a7c080 83c092 7fbbb3 d699b6 9da9a0
    flexoki dark|100f0f 1c1b1a 282726 575653 878580 cecdc3 e6e4d9 fffcf0 d14d41 da702c d0a215 879a39 3aa99f 4385be 8b7ec8 ce5d97
    github|ffffff f6f8fa d1d9e0 818b98 59636e 454c54 25292e 1f2328 cf222e 953800 9a6700 116329 1b7c83 0969da 8250df a40e26
    github dark|0d1117 151b23 2f3742 656c76 9198a1 d1d7e0 f0f6fc ffffff ff7b72 ffa657 d29922 3fb950 39c5cf 58a6ff be8fff ffa198
    gotham|0c1014 11151c 091f2e 0a3749 245361 599cab 99d1ce d3ebe9 c23127 d26937 edb443 33859e 2aa889 195466 888ca6 4e5166
    grayscale dark|101010 252525 464646 525252 ababab b9b9b9 e3e3e3 f7f7f7 7c7c7c 999999 a0a0a0 8e8e8e 868686 686868 747474 5e5e5e
    grayscale light|f7f7f7 e3e3e3 b9b9b9 ababab 525252 464646 252525 101010 7c7c7c 999999 a0a0a0 8e8e8e 868686 686868 747474 5e5e5e
    gruvbox dark hard|1d2021 3c3836 504945 665c54 bdae93 d5c4a1 ebdbb2 fbf1c7 fb4934 fe8019 fabd2f b8bb26 8ec07c 83a598 d3869b d65d0e
    gruvbox dark medium|282828 3c3836 504945 665c54 bdae93 d5c4a1 ebdbb2 fbf1c7 fb4934 fe8019 fabd2f b8bb26 8ec07c 83a598 d3869b d65d0e
    gruvbox light medium|fbf1c7 ebdbb2 d5c4a1 bdae93 665c54 504945 3c3836 282828 9d0006 af3a03 b57614 79740e 427b58 076678 8f3f71 d65d0e
    gruvbox material dark medium|292828 32302f 504945 665c54 bdae93 ddc7a1 ebdbb2 fbf1c7 ea6962 e78a4e d8a657 a9b665 89b482 7daea3 d3869b bd6f3e
    horizon dark|1c1e26 232530 2e303e 6f6f70 9da0a2 cbced0 dcdfe4 e3e6ee e93c58 e58d7d efb993 efaf8e 24a8b4 df5273 b072d1 e4a382
    kanagawa|1f1f28 16161d 223249 54546d 727169 dcd7ba c8c093 717c7c c34043 ffa066 c0a36e 76946a 6a9589 7e9cd8 957fb8 d27e99
    kanagawa dragon|181616 282727 393836 625e5a 737c73 c5c9c5 c8c093 c5c9c5 c4746e b6927b c4b28a 8a9a7b 8ea4a2 8ba4b0 a292a3 b98d7b
    material darker|212121 303030 353535 4a4a4a b2ccd6 eeffff eeffff ffffff f07178 f78c6c ffcb6b c3e88d 89ddff 82aaff c792ea ff5370
    monokai|272822 383830 49483e 75715e a59f85 f8f8f2 f5f4f1 f9f8f5 f92672 fd971f f4bf75 a6e22e a1efe4 66d9ef ae81ff cc6633
    moonlight|212337 403c64 596399 748cd6 a1abe0 a3ace1 b4a4f4 ef43fa ff5370 f67f81 ffc777 2df4c0 04d1f9 40ffff b994f1 ecb2f0
    mountain|0f0f0f 191919 262626 393939 4c4c4c cacaca e7e7e7 f0f0f0 ac8a8c ceb188 aca98a 8aac8b 8aabac 8f8aac ac8aac ac8a8c
    nightfox|192330 212e3f 29394f 575860 71839b cdcecf aeafb0 e4e4e5 c94f6d f4a261 dbc074 81b29a 63cdcf 719cd6 9d79d6 d67ad2
    nord|2e3440 3b4252 434c5e 4c566a d8dee9 e5e9f0 eceff4 8fbcbb bf616a d08770 ebcb8b a3be8c 88c0d0 81a1c1 b48ead 5e81ac
    nord light|e5e9f0 c2d0e7 b8c5db aebacf 60728c 2e3440 3b4252 29838d 99324b ac4426 9a7500 4f894c 398eac 3b6ea8 97365b 5272af
    ocean|2b303b 343d46 4f5b66 65737e a7adba c0c5ce dfe1e8 eff1f5 bf616a d08770 ebcb8b a3be8c 96b5b4 8fa1b3 b48ead ab7967
    one light|fafafa f0f0f1 e5e5e6 a0a1a7 696c77 383a42 202227 090a0b ca1243 d75f00 c18401 50a14f 0184bc 4078f2 a626a4 986801
    onedark|282c34 353b45 3e4451 545862 565c64 abb2bf b6bdca c8ccd4 e06c75 d19a66 e5c07b 98c379 56b6c2 61afef c678dd be5046
    outrun dark|00002a 20204a 30305a 50507a b0b0da d0d0fa e0e0ff f5f5ff ff4242 fc8d28 f3e877 59f176 0ef0f0 66b0ff f10596 f003ef
    oxocarbon dark|161616 262626 393939 525252 dde1e6 f2f4f8 ffffff 08bdba ee5396 ff7eb6 ff6f00 42be65 3ddbd9 33b1ff be95ff 82cfff
    oxocarbon light|f2f4f8 dde1e6 bec6cf a1acba 68788d 525f70 3d4652 272d35 ff7eb6 ee5396 ff6f00 42be65 673ab7 0f62fe be95ff 803800
    primer dark|010409 21262d 30363d 484f58 8b949e b1bac4 c9d1d9 f0f6fc ff7b72 f0883e d29922 3fb950 a5d6ff 58a6ff f778ba bd561d
    rose pine|191724 1f1d2e 26233a 6e6a86 908caa e0def4 e0def4 524f67 eb6f92 f6c177 ebbcba 31748f 9ccfd8 c4a7e7 f6c177 524f67
    rose pine dawn|faf4ed fffaf3 f2e9de 9893a5 797593 575279 575279 cecacd b4637a ea9d34 d7827e 286983 56949f 907aa9 ea9d34 cecacd
    rose pine moon|232136 2a273f 393552 6e6a86 908caa e0def4 e0def4 56526e eb6f92 f6c177 ea9a97 3e8fb0 9ccfd8 c4a7e7 f6c177 56526e
    sandcastle|282c34 2c323b 3e4451 665c54 928374 a89984 d5c4a1 fdf4c1 83a598 a07e3b a07e3b 528b8b 83a598 83a598 d75f5f a87322
    selenized dark|103c48 184956 2d5b69 72898f 72898f adbcbc cad8d9 cad8d9 fa5750 ed8649 dbb32d 75b938 41c7b9 4695f7 af88eb f275be
    solarized dark|002b36 073642 586e75 657b83 839496 93a1a1 eee8d5 fdf6e3 dc322f cb4b16 b58900 859900 2aa198 268bd2 6c71c4 d33682
    solarized light|fdf6e3 eee8d5 93a1a1 839496 657b83 586e75 073642 002b36 dc322f cb4b16 b58900 859900 2aa198 268bd2 6c71c4 d33682
    spacemacs|1f2022 282828 444155 585858 b8b8b8 a3a3a3 e8e8e8 f8f8f8 f2241f ffa500 b1951d 67b11d 2d9574 4f97d7 a31db1 b03060
    tokyo night dark|1a1b26 16161e 2f3549 444b6a 787c99 a9b1d6 cbccd1 d5d6db c0caf5 a9b1d6 0db9d7 9ece6a b4f9f8 2ac3de bb9af7 f7768e
    tokyo night light|d5d6db cbccd1 dfe0e5 9699a3 4c505e 343b59 1a1b26 1a1b26 343b58 965027 166775 485e30 3e6968 34548a 5a4a78 8c4351
    tokyo night storm|24283b 16161e 343a52 444b6a 787c99 a9b1d6 cbccd1 d5d6db c0caf5 a9b1d6 0db9d7 9ece6a b4f9f8 2ac3de bb9af7 f7768e
    tokyodark|11121d 212234 212234 353945 4a5057 a0a8cd abb2bf bcc2dc ee6d85 f6955b d7a65f 95c561 9fbbf3 7199ee a485dd 773440
    tomorrow night|1d1f21 282a2e 373b41 969896 b4b7b4 c5c8c6 e0e0e0 ffffff cc6666 de935f f0c674 b5bd68 8abeb7 81a2be b294bb a3685a
    unikitty light|ffffff e1e1e2 c4c3c5 a7a5a8 89878b 6c696e 4f4b51 322d34 d8137f d65407 dc8a0e 17ad98 149bda 775dff aa17e6 e013d0
    vesper|101010 232323 222222 333333 999999 b7b7b7 c1c1c1 d5d5d5 de6e6e dab083 ffc799 5f8787 60a592 8eaaaa d69094 876c4f
    windows 95|000000 1c1c1c 383838 545454 7e7e7e a8a8a8 d2d2d2 fcfcfc fc5454 a85400 fcfc54 54fc54 54fcfc 5454fc fc54fc 00a800
    zenburn|383838 404040 606060 6f6f6f 808080 dcdccc c0c0c0 ffffff dca3a3 dfaf8f e0cf9f 5f7f5f 93e0e3 7cb8bb dc8cc3 000000
    """
}
