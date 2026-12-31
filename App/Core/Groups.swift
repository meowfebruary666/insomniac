// How the settings of each part are grouped in the editor. Whatever is in no group ends up under "more", so nothing can go missing.
import Foundation

enum Groups {
    typealias Group = (title: String, keys: [String])
    static let trim: [Group] = [
        ("outline", ["shape", "corner", "topLeft", "topRight", "bottomRight", "bottomLeft"]),
        ("inside it", ["fill2", "fillAngle", "pattern", "patternColor", "patternSize", "padTop", "padRight", "padBottom", "padLeft"]),
        ("borders", ["line", "sides", "outer", "outerWidth", "outerGap", "inner", "innerWidth"]),
        ("shadow and glow", ["shadowX", "shadowY", "shadowSharp", "shadowIn", "shadowInSize", "glow", "glowSize"]),
        ("moved and bent", ["moveX", "moveY", "tiltX", "tiltY", "skew"]),
        ("colours", ["bright", "contrast", "colorful", "hue", "sepia", "blur", "blend"]),
    ]
    static let look: [Group] = [
        ("colours", ["text", "accent", "button", "icon"]),
        ("behind it", ["material", "glass", "radius", "border", "border2", "borderWidth", "borderSpin", "shadow", "shadowSize"]),
        ("size and place", ["font", "scale", "bold", "padding", "opacity", "turn"]),
        ("even more", ["trim", "head", "playing"]),
    ]
    static let text: [Group] = [
        ("words", ["hidden", "color", "font", "size", "bold", "italic", "letters", "spacing", "tall", "wide", "turn", "solid"]),
        ("gradient, outline and glow", ["color2", "angle", "shine", "outline", "outlineWidth", "hollow", "glow", "glowSize", "shadow", "shadowX", "shadowY", "shadowBlur"]),
        ("line and box", ["line", "lineColor", "underline", "fill", "fillCorners", "fillSpace"]),
        ("what it says", ["before", "after", "most", "long", "scroll"]),
    ]
    static let button: [Group] = [
        ("symbol", ["hidden", "symbol", "color", "symbolSize", "thick", "solidSymbol", "words"]),
        ("button", ["finish", "fill", "shape", "size", "wide", "border", "borderWidth", "glow", "shadow", "shadowSize"]),
        ("even more", ["trim", "pressed", "on"]),
    ]
    static let bar: [Group] = [
        ("bar", ["style", "fill", "fill2", "track", "thickness", "trackThickness", "round", "glow", "pieces", "gap", "letters"]),
        ("knob", ["knob", "knobSize", "knobShape", "knobText", "border"]),
    ]
    static let terminal: [Group] = [
        ("terminal", ["alone", "starts", "around", "video", "space"]),
        ("prompt and my own words", ["folder", "prompt", "greeting", "myWords", "scrollback"]),
        ("letters", ["font", "size", "bold", "thick", "high", "spacing"]),
        ("colours and glow", ["ink", "paper", "chosen", "accent", "glow", "glowColor"]),
        ("cursor", ["cursor", "cursorBlink", "cursorColor"]),
        ("keys over the keyboard", ["keys", "keySize", "keyColor", "keyFill"]),
        ("the 16 colours programs use", (0..<16).map { "color\($0)" }),
        ("song lists", ["frame", "banner", "row", "listArt"]),
        ("covers out of letters", ["artWide", "artRamp", "artInk"]),
        ("progress and sound", ["barFull", "barEmpty", "barWide", "soundLetters"]),
        ("matrix, pipes and friends", ["toyColor", "toyColor2", "toySize", "toySpeed", "toyText", "toyAscii", "toyMusic"]),
    ]
    static let theme: [Group] = [
        ("text", ["text", "titleFont", "bodyFont"]),
        ("accent", ["accent", "accentFromCover"]),
        ("widgets", ["material", "glass", "radius", "border", "border2", "borderWidth", "borderSpin", "shadow", "shadowSize"]),
        ("buttons", ["buttonMaterial", "buttonShape", "button", "icon"]),
    ]
    static let effects: [Group] = [
        ("falling through the screen", ["falls", "fallsText", "fallsColor", "fallsMany", "fallsSize", "fallsSpeed", "fallsWind", "fallsFront", "snow", "rain", "weatherColor"]),
        ("old screens", ["scanlines", "scanSize", "grain", "vignette", "flicker", "warm"]),
        ("colours of everything", ["bright", "contrast", "colorful", "hue", "sepia", "invert", "duo", "duoDark", "duoLight"]),
    ]
    static let boot: [Group] = [
        ("what it shows", ["show", "seconds", "name", "art", "skips", "fades"]),
        ("place and look", ["x", "y", "width", "align", "look", "barLook", "surface"]),
    ]
    static let lock: [Group] = [
        ("when", ["after", "playing", "opens"]),
        ("how it opens", ["with", "word", "hint", "wrong"]),
        ("what it shows", ["show", "big", "small", "song", "x", "y", "bounce", "dim", "blur"]),
        ("looks", ["bigLook", "smallLook", "songLook", "hintLook", "surface", "field"]),
    ]
    static let launcher: [Group] = [
        ("what it finds", ["songs", "actions", "pages", "looks", "settings"]),
        ("what it says", ["prompt", "empty", "symbols", "kinds"]),
        ("size and place", ["rows", "width", "x", "y", "below", "dim", "blur"]),
        ("looks", ["surface", "field", "row", "kindLook"]),
    ]
    static let popups: [Group] = [
        ("shown", ["volume", "song", "page", "look"]),
        ("what they say", ["show", "words", "songText", "pageText", "lookText", "symbol", "symbolSize", "cover"]),
        ("size and place", ["width", "x", "y", "down", "seconds"]),
        ("looks", ["text", "barLook", "surface"]),
    ]
    static func menu(_ shape: MenuShape) -> [Group] {
        [("menu", ["name", "title", "shape"] + (shape == .grid ? ["columns"] : shape == .ring ? ["reach", "turned", "middle"] : []) + ["size", "gap", "symbols", "names"]),
         ("place", (["atMouse", "x", "y", "dim", "blur", "stays"])),
         ("looks", ["surface", "each"])]
    }
    static let maker = ["maker", "strength", "darkness", "turned"]
    static let app: [Group] = [
        ("page dots", ["dots", "dotStyle", "dotOn", "dotOff", "dotSize", "dotLong", "dotGap", "dotsX", "dotsY", "dotsDown", "dotBox"]),
        ("messages", ["messageText", "messageFill", "messageFinish", "messageSize", "messageCorners", "messageAtBottom", "messageX", "messageY", "messageBox"]),
        ("this editor", ["editorText", "editorAccent", "editorFill", "editorRow", "editorFont", "editorSize", "editorCorners", "editorOpens", "editorTabs"]),
        ("while you arrange", ["gridColor", "pickColor", "pickLine", "handleFill", "handleSize", "haptics"]),
        ("overview", ["overviewSize", "overviewCorners", "overviewNames", "overviewFill"]),
        ("screen", ["wholeScreen", "statusBar"]),
    ]
    /// Parts of the app settings with rows of their own in the editor.
    static let appElsewhere = ["plus", "quiet", "plusX", "plusY", "plusLook", "welcomeX", "welcomeY", "welcomeLook", "welcomeText", "starter", "tabs", "words"]

    /// The backgrounds' settings that do something for this kind.
    static func back(_ kind: Backdrop.Kind) -> [Group] {
        let own: [String] = switch kind {
        case .color: ["color", "fromCover"]
        case .gradient: ["color", "color2", "color3", "angle", "fromCover"]
        case .aurora: ["color", "color2", "color3", "speed", "fromCover"]
        case .cover: []
        case .file: []
        case .scene: ["scene", "seed", "lights", "color", "color2", "color3", "fromCover"]
        case .pattern: ["pattern", "patternColor", "patternSize", "patternAngle", "color", "color2", "fromCover"]
        }
        var out: [Group] = [("what it shows", ["kind"] + own), ("seen through", ["dim", "blur", "tint", "tintHow", "bright", "contrast", "colorful", "hue"])]
        if kind != .color { out.append(("place and movement", ["zoom", "placeX", "placeY", "flip", "parallax", "drift", "pulse"])) }
        if kind != .pattern { out.append(("pattern over it", ["pattern", "patternColor", "patternSize", "patternAngle"])) }
        return out
    }

    /// What a link to a whole part is called.
    static func name(_ key: String) -> String {
        ["bigLook": "the big words", "smallLook": "the small words", "songLook": "the song", "hintLook": "what it says below", "field": "the box you type in", "row": "every line in it", "kindLook": "what each one is", "barLook": "its line", "each": "every entry",
         "trim": "outline, borders, pattern, tilt", "head": "title bar", "playing": "while music plays", "pressed": "while it is pressed", "on": "while it is on", "dotBox": "box around them", "messageBox": "box around them",
         "island": "ground of the pieces", "betweenLook": "what is between them", "rowBox": "box around every row", "rowOn": "the song that plays", "surface": "box around it", "look": "look", "button": "button"][key] ?? key
    }
}

extension WidgetKind {
    /// Which of the options do something in this widget.
    var settings: [Groups.Group] {
        switch self {
        case .lyrics:
            [("moving", ["oneLine", "lyricsMove", "lyricsSeconds", "lyricsShift", "lyricsGuess", "lyricsFill"]),
             ("the lines", ["align", "lyricsAt", "lyricsGap", "lyricsBig", "lyricsShow", "lyricsBlur", "lyricsTilt", "lyricsFade"])]
        case .songs:
            [("songs", ["list", "rows", "columns", "heading", "showFilter", "numbers", "showArt", "artRight", "artRadius"]),
             ("rows", ["rowSize", "rowGap", "rowCorners", "stripe", "rowLine", "rowBox"]),
             ("the song that plays", ["highlight", "mark", "markColor", "rowOn"])]
        case .player: [("cover", ["showArt", "artRadius"])]
        case .shelf: [("tabs", ["highlight"])]
        case .cover: [("record", ["spin", "spinSeconds", "hole", "grooves", "arm"]), ("around it", ["pileUp", "reflect", "beat"])]
        case .title: [("words", ["align"])]
        case .text: [("words", ["text", "align"])]
        case .picture: [("picture", ["fill"])]
        case .panel:
            [("panel", ["islands", "island", "moduleGap", "between", "betweenLook", "long", "sits"]),
             ("in its pieces", ["day24", "artRadius", "soundStyle"])]
        case .clock:
            [("clock", ["clockStyle", "day24", "seconds", "date", "align", "timeFormat", "dateFormat"]),
             ("clock face", ["handColor", "secondColor", "faceColor", "ticks", "handWidth"])]
        case .cat: [("cat", ["fur", "catLines"])]
        case .bars: [("bars", ["soundStyle", "soundCount", "soundGap", "soundRound", "soundHigh", "soundSpeed", "soundColor", "soundColor2"])]
        case .fetch: [("what it says", ["facts", "art", "swatches"])]
        case .calendar: [("calendar", ["weekStarts", "weekNumbers"])]
        case .gauge: [("gauge", ["gaugeOf", "gauge", "gaugeWidth", "gaugeColor", "gaugeColor2", "gaugeTrack", "gaugeText"])]
        case .search, .controls, .button, .seek, .volume, .shape, .code, .terminal: []
        }
    }
}

extension Layout {
    /// Gives an animation another name wherever it is used.
    func renamed(clip old: String, to new: String) -> Layout {
        guard old != new, let data = try? JSONEncoder().encode(self), let tree = try? JSONSerialization.jsonObject(with: data) else { return self }
        func walk(_ node: Any) -> Any {
            if let list = node as? [Any] { return list.map(walk) }
            guard var all = node as? [String: Any] else { return node }
            if all["play"] as? String == old, all["when"] != nil { all["play"] = new }
            return all.mapValues(walk)
        }
        guard let made = try? JSONSerialization.data(withJSONObject: walk(tree)), var layout = try? JSONDecoder().decode(Layout.self, from: made) else { return self }
        for at in layout.animations.indices where layout.animations[at].name == old { layout.animations[at].name = new }
        return layout
    }
    /// A name no other animation has.
    func free(clip name: String) -> String {
        let taken = Set(animations.map(\.name) + Clips.all.map(\.clip.name)), name = name.isEmpty ? "my animation" : name
        guard taken.contains(name) else { return name }
        return (2...).lazy.map { "\(name) \($0)" }.first { !taken.contains($0) }!
    }
}
