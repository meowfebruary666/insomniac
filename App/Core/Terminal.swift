// The terminal's settings. They are called the same as in the computer app, so a setup works in both.
import Foundation

struct Terminal: Codable, Equatable {
    var alone = false
    var starts = "hello"
    var around = 10.0
    var video = TermVideo.right
    var folder = ""
    var prompt = ""
    var greeting = ""
    var myWords = "np = now\nq = queue"
    var scrollback = 5000.0
    var font = "iosevka"
    var size = 15.0
    var bold = 700.0
    var thick = 400.0
    var high = 1.0
    var spacing = 0.0
    var space = 12.0
    var ink: RGBA?
    var paper: RGBA?
    var chosen: RGBA?
    var accent: RGBA?
    var glow = 0.0
    var glowColor: RGBA?
    var cursor = TermCursor.block
    var cursorBlink = true
    var cursorColor: RGBA?
    var color0: RGBA?
    var color1: RGBA?
    var color2: RGBA?
    var color3: RGBA?
    var color4: RGBA?
    var color5: RGBA?
    var color6: RGBA?
    var color7: RGBA?
    var color8: RGBA?
    var color9: RGBA?
    var color10: RGBA?
    var color11: RGBA?
    var color12: RGBA?
    var color13: RGBA?
    var color14: RGBA?
    var color15: RGBA?
    var frame = TermBox.round
    var banner = true
    var row = "{n} {title} {artist} {time} {from}"
    var listArt = TermArt.first
    var artWide = 30.0
    var artRamp = " .:-=+*#%@"
    var artInk = TermInk.own
    var barFull = "█"
    var barEmpty = "░"
    var barWide = 32.0
    var soundLetters = "▁▂▃▄▅▆▇█"
    var toyColor: RGBA?
    var toyColor2: RGBA?
    var toySize = 14.0
    var toySpeed = 1.0
    var toyText = "アイウエオカキクケコサシスセソ0123456789"
    var toyAscii = true
    var toyMusic = false
    /// The row of keys over the keyboard: words and symbols, separated by spaces.
    var keys = "esc tab ctrl ← ↑ ↓ → | / - ~ paste"
    var keySize = 15.0
    var keyColor: RGBA?, keyFill: RGBA?
}
enum TermVideo: String, Choice {
    case right, left, above, below, over
    static let said = ["right": "on the right", "left": "on the left", "above": "above", "below": "below", "over": "over the terminal"]
}
enum TermCursor: String, Choice {
    case block, bar, underline
    static let said = ["block": "a block", "bar": "a line", "underline": "an underline"]
}
enum TermBox: String, Choice {
    case round, thin, thick, double, ascii, none
    static let said = ["round": "round corners", "thin": "thin lines", "thick": "thick lines", "double": "double lines", "ascii": "+--+ like in the old days", "none": "no lines"]
}
enum TermInk: String, Choice {
    case own, accent, text
    static let said = ["own": "the picture's own colours", "accent": "one colour", "text": "the text's colour"]
}
enum TermArt: String, Choice {
    case first, all, none
    static let said = ["first": "of the first song", "all": "of every song", "none": "no pictures"]
}
