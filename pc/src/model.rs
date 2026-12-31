//! What the user has built. The names of the fields are the names in the config file, and the ones the
//! iPhone app has too are spelled the same, so a setup can be shared between the two.
#![allow(non_snake_case, non_camel_case_types)]
use crate::setting::{Color, Id};
use crate::{choices, settings};
use std::collections::BTreeMap;

const WHITE: Color = Color::hex(0xffffff, 1.0);
const INK: Color = Color::hex(0xfaf8f6, 1.0);
const PEACH: Color = Color::hex(0xf2b59a, 1.0);
/// The curve everybody copies from the Hyprland wiki.
const BEZIER: &str = "0.05, 0.9, 0.1, 1.05";

choices! {
    /// When an animation runs.
    pub enum Cue {
        shows = "when it shows up", always = "all the time", playing = "while music plays", hover = "under the mouse", tap = "when clicked",
        song = "when a new song starts", plays = "when music starts", pauses = "when music stops", line = "with every line of the lyrics", leaves = "when its page goes away",
    }
    /// How an animation gets from one moment to the next.
    pub enum Ease {
        smooth = "quick, then gentle", soft = "gentle at both ends", snappy = "snappy", bouncy = "a little too far", springy = "like a spring", hurry = "slow, then fast", even = "steady", jumps = "in jumps", own = "my own curve",
    }
    pub enum Origin { middle = "its middle", top = "its top", bottom = "its bottom", left = "its left", right = "its right", topLeft = "its top left corner", bottomRight = "its bottom right corner" }
    pub enum LineMove { lines = "line by line", flow = "all the time, slowly", still = "not at all" }
    pub enum TabStyle { both = "symbols and words", symbols = "only symbols", words = "only words" }
    pub enum Where { both = "everywhere", widget = "on widgets", empty = "on empty places" }
    /// What a widget or a button is made of.
    pub enum Finish { regular = "liquid glass", clear = "clear glass", solid = "solid colour", none = "nothing" }
    pub enum ButtonShape { circle = "circle", rounded = "rounded", square = "square" }
    pub enum BackKind { color = "one colour", gradient = "gradient", aurora = "moving aurora", cover = "the song's cover", file = "my picture or video", scene = "a drawn place", pattern = "a pattern" }
    pub enum Scene { blocks = "panel blocks in winter", courtyard = "a courtyard with a rocket", kitchen = "a kitchen at night", busStop = "a bus stop in the steppe", stairwell = "a stairwell", carpet = "a carpet on the wall", space = "space, as promised", poster = "a poster" }
    /// What a widget has on its top edge.
    pub enum FrameTop { none = "nothing", name = "its name, in the border", bar = "a title bar" }
    /// How the pieces of a panel sit together.
    pub enum Islands { none = "one whole bar", pieces = "every piece on its own", groups = "split where it stretches" }
    pub enum SoundStyle { bars = "bars", mirror = "bars, up and down", blocks = "blocks", dots = "dots", wave = "a wave", ring = "a ring" }
    pub enum TouchKind { none = "nothing", paw = "cat paw", note = "music note", heart = "heart", star = "star", ripple = "ripple", own = "my own text or emoji" }
    pub enum CursorKind { normal = "the usual one", cat = "cat", paw = "cat paw", note = "music note", heart = "heart", dot = "dot", own = "my own text or emoji", file = "my own picture" }
    pub enum WidgetKind {
        text = "text", search = "search bar", songs = "song list", player = "mini player", cover = "cover", title = "song title", lyrics = "lyrics",
        controls = "play buttons", button = "one button", seek = "progress", volume = "volume", shelf = "library bar", picture = "picture or video",
        clock = "clock", cat = "cat", panel = "panel or dock", code = "your own code", bars = "sound bars", fetch = "fetch", shape = "empty box", calendar = "calendar", gauge = "gauge", terminal = "terminal", output = "output of a command",
    }
    pub enum Library { search = "search results", liked = "liked songs", recent = "recently played", queue = "up next" }
    pub enum Letters { normal = "as they are", lowercase = "lowercase", uppercase = "UPPERCASE" }
    pub enum Align { leading = "left", center = "middle", trailing = "right" }
    pub enum Shown { always = "always", playing = "while music plays", paused = "while nothing plays", called = "when a button or key asks" }
    /// The side of the window a widget is stuck to, like a panel or a dock.
    pub enum Edge { none = "nothing", top = "the top", bottom = "the bottom", left = "the left", right = "the right" }
    /// How the pages hang together.
    pub enum Flow { sideways = "pages, side by side", upDown = "pages, up and down", canvas = "one endless canvas" }
    pub enum TileKind {
        free = "off, I place them", stack = "one stack", main = "one big, the rest beside it", columns = "columns", grid = "grid",
        spiral = "spiral", strip = "endless strip", single = "one at a time",
        centre = "big one in the middle", rows = "rows", whirl = "spiral that turns", deck = "one big, the rest a pile of cards", tabs = "tabs", zoom = "chosen one on top of a grid",
    }
    pub enum Curve { smooth = "smooth", snappy = "snappy", bouncy = "bouncy", even = "steady", still = "none", own = "my own curve" }
    pub enum Turn { slide = "slide", fade = "fade", shrink = "shrink", cube = "cube", tilt = "tilt", none = "at once", blur = "blur", flip = "flip over", grow = "grow", drop = "fall away", door = "like a door", cards = "like a pile of cards" }
    pub enum Action {
        play = "play or pause", next = "next song", back = "previous song", forward = "skip ahead", rewind = "skip back", louder = "louder", quieter = "quieter",
        mute = "mute", shuffle = "shuffle", repeat = "repeat", like = "like this song", surprise = "play a random liked song", sleep = "stop the music after a while",
        find = "type in the search bar", more = "search more", search = "show search results", liked = "show liked songs", recent = "show recently played", queue = "show up next", emptyQueue = "empty up next",
        page = "go to a page", nextPage = "next page", previousPage = "previous page", home = "go home", overview = "overview", drawer = "open or close a drawer",
        nextWidget = "next widget", previousWidget = "previous widget", zoomIn = "zoom in", zoomOut = "zoom out",
        tiling = "next tiling", rice = "put on a rice", scheme = "change the colours", paint = "colours from the song's cover", moves = "change the animations", theme = "change the theme", desktop = "change the desktop", setup = "switch to a saved setup", widget = "show or hide a widget", undo = "undo",
        launcher = "open the launcher", menu = "open a menu of mine", lock = "lock the screen", mode = "switch to other shortcuts", sound = "make a sound", wallpaper = "put the background on the desktop",
        mood = "switch a look for a moment", wait = "wait (seconds)", message = "show a message", set = "change any setting", swap = "switch a setting back and forth", picture = "next background picture", run = "run a command", customise = "customise", fullscreen = "full screen", onTop = "keep the window on top", minimise = "minimise", close = "close the app",
    }
    /// Things the mouse does.
    pub enum Touch {
        doubleTap = "double click", tap = "click", hold = "hold", middle = "middle click", wheelUp = "wheel up", wheelDown = "wheel down",
        swipeLeft = "flick left", swipeRight = "flick right", swipeUp = "flick up", swipeDown = "flick down",
        topLeft = "mouse in the top left corner", topRight = "mouse in the top right corner", bottomLeft = "mouse in the bottom left corner", bottomRight = "mouse in the bottom right corner",
    }
    pub enum Moment {
        starts = "a new song starts", opens = "the app opens", plays = "music plays", pauses = "music stops", youtube = "a YouTube song starts",
        soundcloud = "a SoundCloud song starts", clock = "the clock says", focus = "you come back to the window", away = "you leave the window", page = "you go to a page", liked = "you like a song",
    }
    /// Which of the results are shown.
    pub enum Only { everything = "everything", youtube = "YouTube Music", soundcloud = "SoundCloud", artists = "SoundCloud, from artists", fans = "SoundCloud, from anybody else" }
    /// Whose uploads SoundCloud is searched for.
    pub enum Uploads { everyone = "everyone", artists = "artists only", fans = "everybody else only" }
    /// What a setting can follow.
    pub enum Follow {
        loud = "how loud the music is", bass = "the bass", song = "how far the song is", chance = "chance, new with every song", sway = "nothing, it goes there and back by itself",
        day = "the time of day, midnight to midnight", light = "daylight, most at noon", hour = "how far the hour is", year = "how far the year is", volume = "the volume",
        mouseX = "the mouse, left to right", mouseY = "the mouse, top to bottom", battery = "the battery", cpu = "the processor", memory = "the memory",
    }
    /// How long a mood lasts.
    pub enum While {
        playing = "music plays", paused = "no music plays", hours = "it is between two times", weekend = "it is the weekend", page = "you are on the page called", song = "the song or artist has",
        youtube = "the song is from YouTube", soundcloud = "the song is from SoundCloud", liked = "you like the song", light = "the song's cover is light", away = "you are in another window",
        narrow = "the window is narrower than", battery = "the battery is below (%)", called = "a button or key switched it on",
    }
    pub enum ModuleKind {
        button = "button", song = "song title", artist = "artist", cover = "cover", lyric = "line being sung", played = "time played", left = "time left", progress = "progress line",
        volume = "volume", pages = "page switcher", clock = "clock", date = "date", text = "text", window = "window buttons", bars = "sound bars", gap = "empty space that stretches",
        line = "a line between", tiling = "name of the tiling", widgets = "widgets on this page", upNext = "next song", output = "output of a command", gauge = "gauge",
    }
    pub enum Tap { from = "play it and the rest of the list", only = "play only this song", add = "add it to up next" }
    pub enum Frame { own = "insomniac's own bar", system = "the bar Windows draws", none = "no bar at all" }
    pub enum Side { right = "on the right", left = "on the left", hidden = "hidden" }
    pub enum BarButtons { symbols = "symbols", dots = "dots", squares = "squares", lines = "thin lines", words = "[-] [+] [x]" }
    /// How corners are cut.
    pub enum Corner { round = "round", squircle = "softer than round", bevel = "cut off", scoop = "scooped out", notch = "stepped" }
    pub enum Outline {
        none = "as it is", slant = "leaning /", slantBack = "leaning \\", arrow = "arrow >", arrowBack = "arrow <", chevron = "arrow with a tail", tab = "tab", bowl = "tab, upside down", hexagon = "hexagon", ticket = "ticket", torn = "torn paper", circle = "circle", diamond = "diamond",
    }
    pub enum LineStyle {
        solid = "one line", dashed = "dashes", dotted = "dots", double = "two lines", brackets = "only at the corners", neon = "neon", groove = "carved in", ridge = "standing out", inset = "pressed in, like old windows", outset = "raised, like old windows",
    }
    pub enum Sides { all = "every side", top = "the top", bottom = "the bottom", left = "the left", right = "the right", topBottom = "top and bottom", leftRight = "left and right" }
    pub enum Pattern {
        none = "nothing", dots = "dots", grid = "grid", lines = "lines", stripes = "stripes", checker = "squares", crosses = "crosses", zigzag = "zigzag", waves = "waves", scales = "scales", bricks = "bricks", triangles = "triangles", tiles = "stairwell tiles", noise = "noise",
    }
    pub enum Blend { normal = "normally", multiply = "darkens", screen = "lightens", overlay = "stronger contrast", dodge = "glows", difference = "inverted", hue = "only its colour", luminosity = "only its light" }
    pub enum TextLine { none = "none", under = "below", wavy = "wavy", dotted = "dotted", dashed = "dashed", double = "double", over = "above", through = "through it" }
    /// What happens to words that do not fit.
    pub enum Long { cut = "are cut off", scroll = "scroll past", wrap = "go on in the next line", fade = "fade out" }
    pub enum BarStyle { line = "a line", wave = "a wave", blocks = "blocks", dashes = "dashes", dots = "dots", steps = "rising steps", letters = "letters, like in a terminal" }
    pub enum PagesShow { numbers = "numbers", dots = "dots", names = "their names", roman = "I II III", kanji = "一 二 三", lines = "lines", own = "my own symbols" }
    pub enum RowStyle { list = "a list", cards = "cards", covers = "only covers" }
    /// How the song that plays is marked.
    pub enum Mark { none = "only its colour", bar = "a line beside it", arrow = "an arrow", dot = "a dot", under = "a line below", frame = "a frame", dance = "dancing bars" }
    pub enum ClockStyle { digits = "digits", stacked = "hours above minutes", hands = "hands", words = "in words", binary = "binary", rings = "rings" }
    pub enum GaugeOf { cpu = "processor", memory = "memory", disk = "disk", battery = "battery", song = "how far the song is", volume = "volume", day = "how far the day is", year = "how far the year is" }
    pub enum GaugeStyle { ring = "ring", arc = "speedometer", line = "line", column = "column", graph = "graph", blocks = "blocks", number = "only the number", pie = "pie" }
    pub enum TermVideo { right = "on the right", left = "on the left", above = "above", below = "below", over = "over the terminal" }
    pub enum TermCursor { block = "a block", bar = "a line", underline = "an underline" }
    /// What boxes and lists are drawn with.
    pub enum TermBox { round = "round corners", thin = "thin lines", thick = "thick lines", double = "double lines", ascii = "+--+ like in the old days", none = "no lines" }
    pub enum TermInk { own = "the picture's own colours", accent = "one colour", text = "the text's colour" }
    pub enum TermArt { first = "of the first song", all = "of every song", none = "no pictures" }
    pub enum Fit { cover = "fills the window", contain = "all of it is seen", stretch = "stretched", tile = "repeated", own = "in its own size" }
    pub enum Swap { fade = "fade", wipe = "wipe", grow = "growing circle", slide = "slide", blur = "blur", shrink = "shrink", none = "at once" }
    pub enum Falls { nothing = "nothing", petals = "petals", leaves = "leaves", embers = "embers going up", bubbles = "bubbles", fireflies = "fireflies", dust = "dust in the light", confetti = "confetti", own = "my own text or emoji" }
    pub enum Trail { none = "nothing", line = "a line", dots = "dots", sparks = "sparks", ghosts = "copies of it" }
    pub enum HeadSide { top = "on top", bottom = "below", left = "on the left", right = "on the right" }
    pub enum HeadButtons { line = "a small line", none = "nothing", dots = "dots", squares = "squares", symbols = "symbols" }
    pub enum DotStyle { dots = "dots", numbers = "numbers", names = "names", lines = "lines" }
    /// What there is to see while the app starts.
    pub enum BootShow { none = "nothing", log = "a list of what starts", logo = "a drawing in letters", bar = "a name and a line that fills", typed = "words being typed", page = "one of my pages", scene = "only a background" }
    pub enum LockShow { clock = "the time", page = "one of my pages", bounce = "words that bounce around", cover = "the cover and the song", nothing = "only the background" }
    pub enum LockOpens { touch = "any key or click", hold = "holding the mouse", slide = "pushing it up", word = "a word I type" }
    pub enum PopShow { line = "a line", column = "a column", blocks = "blocks", ring = "a ring", number = "a number", letters = "letters, like in a terminal" }
    pub enum MenuShape { list = "a list", row = "a row", grid = "a grid", ring = "a ring" }
    /// When a sound is made.
    pub enum Heard {
        click = "a click", key = "a key while typing", hover = "the mouse comes over a button", page = "another page", message = "a message", menu = "a menu or the launcher opens",
        opens = "the app opens", locks = "it locks", unlocks = "it unlocks", song = "a new song starts", plays = "music starts", pauses = "music stops", liked = "you like a song", asked = "only when a button or key asks",
    }
    pub enum Tone { tick = "tick", blip = "blip", drop = "drop of water", bell = "bell", wood = "wood", typewriter = "typewriter", hiss = "hiss", chord = "chord", rise = "going up", fall = "going down", old = "old computer", file = "my own file" }
    pub enum Ends { round = "round", butt = "cut off", square = "square" }
    pub enum SwitchLook { pill = "round, with a knob", square = "square, with a knob", line = "a line with a knob", lamp = "a lamp", check = "[x]", words = "on and off" }
    pub enum SliderLook { usual = "the usual one", thin = "a thin line", thick = "thick, without a knob", block = "a line with a block", notch = "marks along it" }
    /// How the colours are made out of a picture.
    pub enum Maker { calm = "calm", vivid = "strong", pastel = "pastel", grey = "almost grey", opposite = "with the opposite colour", neighbours = "only colours next to it", rainbow = "all around the circle", ink = "one colour and black" }
    pub enum ExportKind {
        own = "my own text", css = "CSS", json = "JSON", kitty = "kitty", alacritty = "alacritty", windowsTerminal = "Windows Terminal", vscode = "VS Code", foot = "foot", ghostty = "ghostty", xresources = "Xresources",
        rofi = "rofi", waybar = "waybar, eww and YASB", hyprland = "Hyprland", polybar = "polybar", rainmeter = "Rainmeter", komorebi = "komorebi", vim = "Vim and Neovim", base16 = "base16",
    }
    pub enum Behind { none = "clear", blur = "blurred", mica = "tinted by the wallpaper" }
}

settings! {
    /// What can be done to the frame of anything: widgets, bars, their pieces, rows, buttons, menus, messages, the editor.
    /// Nothing set means it follows whatever is said for all of its sort.
    pub struct Trim {
        corner: Option<Corner> = None, "corners are";
        topLeft: Option<f64> = None, "corner, top left" in 0.0..200.0;
        topRight: Option<f64> = None, "corner, top right" in 0.0..200.0;
        bottomRight: Option<f64> = None, "corner, bottom right" in 0.0..200.0;
        bottomLeft: Option<f64> = None, "corner, bottom left" in 0.0..200.0;
        shape: Option<Outline> = None, "cut into the shape of";
        fill2: Option<Color> = None, "second colour, for a gradient";
        fillAngle: Option<f64> = None, "gradient angle" in 0.0..360.0;
        pattern: Option<Pattern> = None, "pattern";
        patternColor: Option<Color> = None, "pattern colour";
        patternSize: Option<f64> = None, "pattern size" in 2.0..200.0;
        line: Option<LineStyle> = None, "border is";
        sides: Option<Sides> = None, "border on";
        outer: Option<Color> = None, "second border, outside";
        outerWidth: Option<f64> = None, "its width" in 0.0..20.0;
        outerGap: Option<f64> = None, "gap between the two" in -20.0..40.0;
        inner: Option<Color> = None, "third border, inside";
        innerWidth: Option<f64> = None, "its width" in 0.0..20.0;
        shadowX: Option<f64> = None, "shadow, left or right" in -80.0..80.0;
        shadowY: Option<f64> = None, "shadow, up or down" in -80.0..80.0;
        shadowSpread: Option<f64> = None, "shadow is bigger" in -40.0..60.0;
        shadowSharp: Option<bool> = None, "shadow with a hard edge";
        shadowIn: Option<Color> = None, "shadow inside";
        shadowInSize: Option<f64> = None, "its size" in 0.0..120.0;
        glow: Option<Color> = None, "glow";
        glowSize: Option<f64> = None, "glow size" in 0.0..120.0;
        frost: Option<f64> = None, "blur what is behind" in 0.0..80.0;
        behindColor: Option<f64> = None, "colours behind it" in 0.0..4.0;
        behindBright: Option<f64> = None, "light behind it" in 0.0..3.0;
        bright: Option<f64> = None, "brightness" in 0.0..3.0;
        contrast: Option<f64> = None, "contrast" in 0.0..3.0;
        colorful: Option<f64> = None, "colourful" in 0.0..3.0;
        hue: Option<f64> = None, "shift the colours" in 0.0..360.0;
        sepia: Option<f64> = None, "like an old photo" in 0.0..1.0;
        blur: Option<f64> = None, "blur it" in 0.0..30.0;
        blend: Option<Blend> = None, "mixes with what is behind";
        padTop: Option<f64> = None, "space inside, top" in 0.0..120.0;
        padRight: Option<f64> = None, "space inside, right" in 0.0..120.0;
        padBottom: Option<f64> = None, "space inside, bottom" in 0.0..120.0;
        padLeft: Option<f64> = None, "space inside, left" in 0.0..120.0;
        moveX: Option<f64> = None, "push left or right" in -200.0..200.0;
        moveY: Option<f64> = None, "push up or down" in -200.0..200.0;
        tiltX: Option<f64> = None, "tilt back" in -80.0..80.0;
        tiltY: Option<f64> = None, "tilt sideways" in -80.0..80.0;
        skew: Option<f64> = None, "slant" in -60.0..60.0;
    }
    /// How something looks for a moment: under the mouse, pressed, or switched on.
    pub struct State {
        fill: Option<Color> = None, "colour";
        text: Option<Color> = None, "text and symbols";
        border: Option<Color> = None, "border";
        borderWidth: f64 = 2.0, "border width" in 0.0..12.0;
        glow: Option<Color> = None, "glow";
        glowSize: f64 = 18.0, "glow size" in 0.0..100.0;
        corners: Option<f64> = None, "corners" in 0.0..200.0;
        size: Option<f64> = None, "size" in 0.3..2.5;
        lift: Option<f64> = None, "up or down" in -60.0..60.0;
        turn: Option<f64> = None, "turn" in -180.0..180.0;
        solid: Option<f64> = None, "how solid" in 0.0..1.0;
    }
    /// The title bar of a widget.
    pub struct Head {
        says: Option<String> = None, "it says ({widget} is its name)";
        height: Option<f64> = None, "height" in 10.0..80.0;
        side: Option<HeadSide> = None, "it is";
        align: Option<Align> = None, "words sit";
        font: Option<String> = None, "font";
        size: Option<f64> = None, "text size" in 6.0..40.0;
        letters: Option<Letters> = None, "letters";
        buttons: Option<HeadButtons> = None, "decoration";
        buttonsLeft: Option<bool> = None, "decoration on the left";
        color1: Option<Color> = None, "decoration, first colour";
        color2: Option<Color> = None, "decoration, second colour";
        color3: Option<Color> = None, "decoration, third colour";
        fill2: Option<Color> = None, "second colour, for a gradient";
        line: Option<Color> = None, "line under it";
        lineWidth: Option<f64> = None, "line width" in 0.0..10.0;
        gap: Option<f64> = None, "gap to the widget" in 0.0..40.0;
        css: Option<String> = None, "your own CSS";
    }
    /// Said once for all of them. A widget's own settings count before what is said for its kind, and that before this.
    pub struct Shared {
        trim: Trim = Trim::default();
        hover: State = State::default();
        head: Head = Head::default();
        text: TextLook = TextLook::default();
        button: ButtonLook = ButtonLook::default();
        bar: BarLook = BarLook::default();
    }
    /// Every widget of one kind, like a window rule.
    pub struct KindLook {
        look: Look = Look::default();
        options: Options = Options::default();
    }
    pub struct Shot {
        file: Option<String> = None, "file";
    }
    pub struct Theme {
        name: String = "night".into(), "name";
        text: Color = INK, "text";
        accent: Color = PEACH, "accent";
        accentFromCover: bool = false, "accent from the song's cover";
        titleFont: String = "rounded".into(), "title font";
        bodyFont: String = "system".into(), "text font";
        material: Finish = Finish::regular, "widgets are made of";
        glass: Color = WHITE.with(0.05), "widget colour";
        frost: f64 = 14.0, "glass blur" in 0.0..60.0;
        lens: f64 = 26.0, "how much glass bends" in 0.0..90.0;
        shine: f64 = 0.35, "glass shine" in 0.0..1.0;
        radius: f64 = 24.0, "corners" in 0.0..80.0;
        buttonMaterial: Finish = Finish::regular, "buttons are made of";
        buttonShape: ButtonShape = ButtonShape::circle, "button shape";
        button: Color = WHITE.with(0.12), "button colour";
        icon: Color = INK, "symbol colour";
        border: Option<Color> = None, "border";
        /// With a second colour the border becomes a gradient, which can travel around the widget.
        border2: Option<Color> = None, "second border colour";
        borderWidth: f64 = 1.5, "border width" in 0.0..12.0;
        borderSpin: f64 = 0.0, "border spin (seconds)" in 0.0..30.0;
        shadow: Option<Color> = None, "shadow";
        shadowSize: f64 = 16.0, "shadow size" in 0.0..80.0;
        borderHover: Option<Color> = None, "border under the mouse";
        behindText: Finish = Finish::none, "behind loose words";
        others: f64 = 1.0, "the other widgets, how solid" in 0.1..1.0;
        othersColor: f64 = 1.0, "the other widgets, how colourful" in 0.0..1.0;
        othersLight: f64 = 1.0, "the other widgets, how bright" in 0.1..1.0;
        othersBlur: f64 = 0.0, "the other widgets, blurred" in 0.0..20.0;
        othersSize: f64 = 1.0, "the other widgets, size" in 0.7..1.0;
        frameTop: FrameTop = FrameTop::none, "on top of widgets";
        frameFill: Option<Color> = None, "title bar colour";
        frameText: Option<Color> = None, "title bar text";
    }
    /// Sixteen colours, the way terminals have them. Changing one changes it everywhere it is used.
    pub struct Palette {
        name: String = "insomniac".into(), "name";
        back: Color = Color::hex(0x0b0a0c, 1.0), "background";
        raised: Color = Color::hex(0x1d1b1f, 1.0), "raised";
        chosen: Color = Color::hex(0x38312f, 1.0), "chosen";
        faded: Color = Color::hex(0x6d655f, 1.0), "faded";
        soft: Color = Color::hex(0xb3a9a1, 1.0), "soft text";
        text: Color = INK, "text";
        light: Color = Color::hex(0xf5efe9, 1.0), "light";
        bright: Color = Color::hex(0xfffdfb, 1.0), "brightest";
        red: Color = Color::hex(0xe8796f, 1.0), "red";
        orange: Color = PEACH, "orange";
        yellow: Color = Color::hex(0xf2c879, 1.0), "yellow";
        green: Color = Color::hex(0x9ccf8e, 1.0), "green";
        teal: Color = Color::hex(0x8ccfc4, 1.0), "teal";
        blue: Color = Color::hex(0x8fb4f0, 1.0), "blue";
        purple: Color = Color::hex(0xc3a2f0, 1.0), "purple";
        brown: Color = Color::hex(0x9a7560, 1.0), "brown";
        maker: Maker = Maker::calm, "colours out of a picture are";
        strength: f64 = 1.0, "how strong they are" in 0.0..2.0;
        darkness: f64 = 1.0, "how dark the background is" in 0.0..2.0;
        turned: f64 = 0.0, "turned around the circle" in -180.0..180.0;
    }
    /// Weather and old screens, over everything.
    pub struct Effects {
        snow: f64 = 0.0, "snow" in 0.0..1.0;
        rain: f64 = 0.0, "rain" in 0.0..1.0;
        weatherColor: Color = WHITE, "snow and rain";
        grain: f64 = 0.0, "film grain" in 0.0..1.0;
        scanlines: f64 = 0.0, "screen lines" in 0.0..1.0;
        vignette: f64 = 0.0, "darker corners" in 0.0..1.0;
        flicker: f64 = 0.0, "flickering lamp" in 0.0..1.0;
        falls: Falls = Falls::nothing, "falling through the window";
        fallsText: String = "🍂".into(), "text or emoji";
        fallsColor: Color = PEACH, "its colour";
        fallsMany: f64 = 40.0, "how many" in 1.0..300.0;
        fallsSize: f64 = 14.0, "how big" in 2.0..80.0;
        fallsSpeed: f64 = 1.0, "how fast" in 0.1..5.0;
        fallsWind: f64 = 0.3, "wind" in -3.0..3.0;
        fallsFront: bool = false, "in front of the widgets";
        warm: f64 = 0.0, "night light" in 0.0..1.0;
        bright: f64 = 1.0, "brightness of everything" in 0.3..1.6;
        contrast: f64 = 1.0, "contrast of everything" in 0.3..2.0;
        colorful: f64 = 1.0, "colours of everything" in 0.0..3.0;
        hue: f64 = 0.0, "shift every colour" in 0.0..360.0;
        sepia: f64 = 0.0, "everything like an old photo" in 0.0..1.0;
        invert: f64 = 0.0, "everything inverted" in 0.0..1.0;
        split: f64 = 0.0, "red and blue drift apart" in 0.0..8.0;
        duo: f64 = 0.0, "only two colours" in 0.0..1.0;
        duoDark: Color = Color::hex(0x1b1024, 1.0), "dark one";
        duoLight: Color = Color::hex(0xffd9b8, 1.0), "light one";
        levels: f64 = 0.0, "fewer shades (0 is all of them)" in 0.0..12.0;
        scanSize: f64 = 3.0, "screen lines, size" in 2.0..20.0;
        curve: f64 = 0.0, "curved like a tube" in 0.0..1.0;
        css: String = String::new(), "your own CSS";
    }
    pub struct Backdrop {
        kind: BackKind = BackKind::color, "show";
        color: Color = Color::hex(0x000000, 1.0), "colour";
        color2: Color = Color::hex(0x3a2a63, 1.0), "second colour";
        color3: Color = Color::hex(0xb0587a, 1.0), "third colour";
        fromCover: bool = false, "colours from the song's cover";
        angle: f64 = 90.0, "angle" in 0.0..360.0;
        speed: f64 = 1.0, "aurora speed" in 0.0..5.0;
        file: Option<String> = None, "file";
        dim: f64 = 0.0, "darker" in 0.0..1.0;
        blur: f64 = 0.0, "blur" in 0.0..80.0;
        scene: Scene = Scene::blocks, "place";
        /// Every number is another place of the same sort.
        seed: f64 = 1.0, "which one" in 0.0..200.0;
        lights: f64 = 0.25, "how many are still awake" in 0.0..1.0;
        fit: Fit = Fit::cover, "the picture";
        zoom: f64 = 1.0, "zoom" in 0.1..4.0;
        placeX: f64 = 0.5, "picture, left to right" in 0.0..1.0;
        placeY: f64 = 0.5, "picture, top to bottom" in 0.0..1.0;
        flip: bool = false, "mirrored";
        bright: f64 = 1.0, "brightness" in 0.0..2.0;
        contrast: f64 = 1.0, "contrast" in 0.0..3.0;
        colorful: f64 = 1.0, "colourful" in 0.0..3.0;
        hue: f64 = 0.0, "shift the colours" in 0.0..360.0;
        /// Like gruvbox-factory and lutgen: the picture in the colours of the scheme.
        repaint: f64 = 0.0, "painted in your colours" in 0.0..1.0;
        tint: Option<Color> = None, "colour over it";
        tintHow: Blend = Blend::normal, "that colour";
        pattern: Pattern = Pattern::none, "pattern over it";
        patternColor: Color = Color::hex(0xffffff, 0.1), "pattern colour";
        patternSize: f64 = 24.0, "pattern size" in 2.0..200.0;
        patternAngle: f64 = 0.0, "pattern angle" in 0.0..90.0;
        parallax: f64 = 0.0, "moves with the mouse" in 0.0..80.0;
        drift: f64 = 0.0, "slowly zooms in and out" in 0.0..1.0;
        pulse: f64 = 0.0, "beats while music plays" in 0.0..1.0;
        pictures: Vec<Shot> = vec![];
        every: f64 = 10.0, "next picture after (minutes, 0 is never)" in 0.0..120.0;
        mixed: bool = false, "pictures in any order";
        swap: Swap = Swap::fade, "pictures change";
        swapSeconds: f64 = 1.2, "changing takes (seconds)" in 0.0..10.0;
    }
    /// Pops up where you click.
    pub struct TouchEffect {
        kind: TouchKind = TouchKind::none, "pops up where you click";
        color: Color = PEACH, "colour";
        size: f64 = 34.0, "size" in 8.0..160.0;
        text: String = "🐈".into(), "text or emoji";
    }
    pub struct Cursor {
        kind: CursorKind = CursorKind::normal, "cursor";
        color: Color = PEACH, "colour";
        size: f64 = 36.0, "size" in 12.0..120.0;
        text: String = "🐈".into(), "text or emoji";
        file: Option<String> = None, "file";
        /// Like oneko, the cat that has chased Linux cursors since 1989.
        pet: bool = false, "a cat runs after the mouse";
        petSize: f64 = 56.0, "cat size" in 20.0..200.0;
        petSpeed: f64 = 1.0, "cat speed" in 0.2..4.0;
        petFur: Color = Color::hex(0xe9a15b, 1.0), "cat fur";
        trail: Trail = Trail::none, "behind the mouse";
        trailColor: Color = PEACH, "trail colour";
        trailSize: f64 = 6.0, "trail size" in 1.0..60.0;
        trailLong: f64 = 0.4, "trail lasts (seconds)" in 0.05..4.0;
    }
    pub struct WindowLook {
        frame: Frame = Frame::own, "top of the window";
        height: f64 = 38.0, "bar height" in 20.0..90.0;
        fill: Option<Color> = None, "bar colour";
        title: String = "insomniac".into(), "title";
        titleAlign: Align = Align::center, "title sits";
        titleColor: Option<Color> = None, "title colour";
        titleFont: Option<String> = None, "title font";
        titleSize: f64 = 13.0, "title size" in 8.0..40.0;
        buttons: Side = Side::right, "window buttons";
        style: BarButtons = BarButtons::symbols, "window buttons are";
        minimiseColor: Color = Color::hex(0xf5bf4f, 1.0), "minimise";
        maximiseColor: Color = Color::hex(0x62c554, 1.0), "maximise";
        closeColor: Color = Color::hex(0xec6a5e, 1.0), "close";
        solid: f64 = 1.0, "background is solid" in 0.0..1.0;
        behind: Behind = Behind::none, "the desktop behind it is";
        corners: f64 = 12.0, "window corners" in 0.0..60.0;
        border: Option<Color> = None, "window border";
        borderWidth: f64 = 1.0, "window border width" in 0.0..10.0;
        onTop: bool = false, "always on top";
        buttonSize: f64 = 1.0, "window buttons bigger" in 0.5..2.5;
        buttonGap: f64 = 4.0, "space between them" in 0.0..30.0;
        border2: Option<Color> = None, "second window border colour";
        borderSpin: f64 = 0.0, "window border spin (seconds)" in 0.0..30.0;
        margin: f64 = 0.0, "space around everything" in 0.0..80.0;
        bottom: bool = false, "the bar is at the bottom";
        css: String = String::new(), "your own CSS for the bar";
        trim: Trim = Trim::default();
        /// With any of these, the bar is made of them instead of a title and buttons.
        modules: Vec<Module> = vec![];
    }
    /// One moment of an animation. Nothing changed means the way the thing looks anyway.
    pub struct Pose {
        at: f64 = 0.0, "at this part of it (%)" in 0.0..100.0;
        x: f64 = 0.0, "left or right" in -600.0..600.0;
        y: f64 = 0.0, "up or down" in -600.0..600.0;
        size: f64 = 1.0, "size" in 0.0..4.0;
        wide: f64 = 1.0, "wider" in 0.0..3.0;
        tall: f64 = 1.0, "taller" in 0.0..3.0;
        turn: f64 = 0.0, "turn" in -720.0..720.0;
        tiltX: f64 = 0.0, "tilt back" in -360.0..360.0;
        tiltY: f64 = 0.0, "tilt sideways" in -360.0..360.0;
        skew: f64 = 0.0, "slant" in -60.0..60.0;
        show: f64 = 1.0, "how solid" in 0.0..1.0;
        blur: f64 = 0.0, "blur" in 0.0..40.0;
        hue: f64 = 0.0, "shift the colours" in -360.0..360.0;
        bright: f64 = 1.0, "brightness" in 0.0..3.0;
        css: String = String::new(), "your own CSS";
    }
    pub struct Animation {
        name: String = "my animation".into(), "name";
        seconds: f64 = 0.8, "seconds" in 0.05..20.0;
        ease: Ease = Ease::soft, "goes";
        bezier: String = BEZIER.into(), "my own curve";
        origin: Origin = Origin::middle, "turns and grows around";
        poses: Vec<Pose> = vec![];
    }
    /// An animation at work: which one, when, and how it differs from how it was made.
    pub struct Play {
        when: Cue = Cue::shows, "when";
        play: String = "rise".into(), "animation";
        seconds: Option<f64> = None, "seconds" in 0.05..20.0;
        delay: f64 = 0.0, "wait before it (seconds)" in 0.0..10.0;
        /// Zero goes on forever.
        times: Option<f64> = None, "times (0 is forever)" in 0.0..20.0;
        ease: Option<Ease> = None, "goes";
        bezier: String = BEZIER.into(), "my own curve";
        back: bool = false, "every second time backwards";
        stay: bool = false, "stays how it ended";
    }
    /// How a part of the app itself looks. Anything left empty is as it always was.
    pub struct Surface {
        finish: Option<Finish> = None, "made of";
        fill: Option<Color> = None, "colour";
        text: Option<Color> = None, "text";
        accent: Option<Color> = None, "accent";
        font: Option<String> = None, "font";
        size: Option<f64> = None, "text size" in 8.0..48.0;
        corners: Option<f64> = None, "corners" in 0.0..80.0;
        padding: Option<f64> = None, "space inside" in 0.0..60.0;
        gap: Option<f64> = None, "space between its parts" in 0.0..60.0;
        blur: Option<f64> = None, "blur behind it" in 0.0..80.0;
        border: Option<Color> = None, "border";
        borderWidth: f64 = 1.5, "border width" in 0.0..12.0;
        shadow: Option<Color> = None, "shadow";
        shadowSize: f64 = 24.0, "shadow size" in 0.0..80.0;
        solid: f64 = 1.0, "how solid" in 0.1..1.0;
        turn: f64 = 0.0, "turn" in -45.0..45.0;
        css: String = String::new(), "your own CSS";
        trim: Trim = Trim::default();
    }
    pub struct TabLook {
        hidden: bool = false, "hide it";
        name: String = String::new(), "name";
        symbol: Option<String> = None, "symbol";
        place: Option<f64> = None, "place in the row" in 1.0..14.0;
    }
    pub struct MenuItem {
        name: String = "new".into(), "name";
        symbol: Option<String> = None, "symbol";
        place: Where = Where::both, "shown";
        steps: Vec<Step> = vec![];
    }
    pub struct Rename {
        name: String = String::new(), "instead of";
        to: String = String::new(), "say";
    }
    /// One piece of text: a song's title, its artist, the clock's date and so on. Nothing set follows the widget.
    pub struct TextLook {
        hidden: bool = false, "hide it";
        color: Option<Color> = None, "colour";
        font: Option<String> = None, "font";
        size: f64 = 1.0, "size" in 0.3..5.0;
        bold: f64 = 0.0, "bolder" in -1.0..1.0;
        italic: bool = false, "italic";
        underline: bool = false, "underline";
        spacing: f64 = 0.0, "letter spacing" in -3.0..20.0;
        letters: Letters = Letters::normal, "letters";
        glow: Option<Color> = None, "glow";
        glowSize: f64 = 1.0, "glow size" in 0.0..6.0;
        color2: Option<Color> = None, "second colour, for a gradient";
        angle: f64 = 90.0, "gradient angle" in 0.0..360.0;
        shine: f64 = 0.0, "the gradient moves (seconds)" in 0.0..30.0;
        outline: Option<Color> = None, "outline";
        outlineWidth: f64 = 1.0, "outline width" in 0.0..8.0;
        hollow: bool = false, "only the outline";
        shadow: Option<Color> = None, "shadow";
        shadowX: f64 = 2.0, "shadow, left or right" in -30.0..30.0;
        shadowY: f64 = 2.0, "shadow, up or down" in -30.0..30.0;
        shadowBlur: f64 = 0.0, "shadow blur" in 0.0..40.0;
        line: TextLine = TextLine::none, "line";
        lineColor: Option<Color> = None, "line colour";
        fill: Option<Color> = None, "colour behind the words";
        fillCorners: f64 = 6.0, "its corners" in 0.0..60.0;
        fillSpace: f64 = 6.0, "its space inside" in 0.0..40.0;
        solid: f64 = 1.0, "how solid" in 0.0..1.0;
        tall: f64 = 0.0, "line height (0 is the usual)" in 0.0..4.0;
        wide: f64 = 1.0, "wider" in 0.3..3.0;
        turn: f64 = 0.0, "turn" in -180.0..180.0;
        before: String = String::new(), "words before it";
        after: String = String::new(), "words after it";
        most: f64 = 0.0, "most letters (0 is any)" in 0.0..200.0;
        long: Long = Long::cut, "long words";
        scroll: f64 = 40.0, "scrolling speed" in 5.0..300.0;
        css: String = String::new(), "your own CSS";
        animate: Vec<Play> = vec![];
    }
    pub struct BarLook {
        style: BarStyle = BarStyle::line, "it is";
        fill: Option<Color> = None, "filled part";
        track: Option<Color> = None, "empty part";
        knob: Option<Color> = None, "knob";
        thickness: f64 = 5.0, "bar thickness" in 1.0..40.0;
        knobSize: f64 = 14.0, "knob size" in 0.0..50.0;
        fill2: Option<Color> = None, "second colour of the filled part";
        trackThickness: Option<f64> = None, "empty part, thickness" in 0.0..40.0;
        round: f64 = 1.0, "round ends" in 0.0..1.0;
        knobShape: ButtonShape = ButtonShape::circle, "knob shape";
        knobHover: bool = false, "knob only under the mouse";
        knobText: String = String::new(), "knob is a text or emoji";
        border: Option<Color> = None, "border of the knob";
        glow: Option<Color> = None, "glow";
        pieces: f64 = 24.0, "how many blocks or letters" in 4.0..120.0;
        gap: f64 = 0.3, "space between them" in 0.0..0.9;
        letters: String = "━╸─".into(), "filled, end and empty letter";
    }
    pub struct ButtonLook {
        hidden: bool = false, "hide it";
        /// A symbol's name, or any text or emoji.
        symbol: Option<String> = None, "symbol";
        color: Option<Color> = None, "symbol colour";
        fill: Option<Color> = None, "button colour";
        finish: Option<Finish> = None, "made of";
        shape: Option<ButtonShape> = None, "shape";
        size: f64 = 1.0, "size" in 0.3..4.0;
        border: Option<Color> = None, "border";
        borderWidth: f64 = 1.5, "border width" in 0.0..12.0;
        glow: Option<Color> = None, "glow";
        shadow: Option<Color> = None, "shadow";
        shadowSize: f64 = 12.0, "shadow size" in 0.0..80.0;
        words: String = String::new(), "words next to the symbol";
        symbolSize: f64 = 1.0, "symbol size" in 0.2..2.2;
        thick: f64 = 2.0, "symbol lines, thickness" in 0.5..5.0;
        solidSymbol: bool = false, "filled symbol";
        hint: Option<String> = None, "says under the mouse";
        css: String = String::new(), "your own CSS";
        animate: Vec<Play> = vec![];
        trim: Trim = Trim::default();
        hover: State = State::default();
        pressed: State = State::default();
        on: State = State::default();
    }
    /// The parts of the app that are not widgets.
    pub struct Chrome {
        plus: bool = true, "show the plus button";
        plusInBar: bool = true, "plus sits in the bar on top";
        plusX: f64 = 0.975, "plus, left to right" in 0.0..1.0;
        plusY: f64 = 0.035, "plus, top to bottom" in 0.0..1.0;
        plusLook: ButtonLook = ButtonLook::default();
        /// Nothing means it opens the editor.
        plusSteps: Vec<Step> = vec![];
        welcome: Surface = Surface::default();
        welcomeLook: ButtonLook = ButtonLook::default();
        welcomeX: f64 = 0.5, "left to right" in 0.0..1.0;
        welcomeY: f64 = 0.5, "top to bottom" in 0.0..1.0;
        starter: bool = true, "offer the full player";
        dots: bool = true, "show the page dots";
        quiet: bool = true, "a terminal hides the plus and the dots";
        dotOn: Option<Color> = None, "this page's dot";
        dotOff: Option<Color> = None, "other dots";
        dotSize: f64 = 7.0, "dot size" in 3.0..40.0;
        dotsY: f64 = 0.985, "dots, top to bottom" in 0.0..1.0;
        dotsX: f64 = 0.5, "dots, left to right" in 0.0..1.0;
        dotGap: f64 = 10.0, "space between dots" in 0.0..60.0;
        dotLong: f64 = 2.4, "this page's dot is longer" in 1.0..10.0;
        dotShape: ButtonShape = ButtonShape::circle, "dot shape";
        dotStyle: DotStyle = DotStyle::dots, "they are";
        dotsDown: bool = false, "below each other";
        dotBox: Surface = Surface::default();
        message: Surface = Surface::default();
        messageAtBottom: bool = true, "at the bottom";
        messageX: f64 = 0.5, "left to right" in 0.0..1.0;
        messageY: f64 = 36.0, "away from the edge" in 0.0..400.0;
        editor: Surface = Surface::default();
        editorWidth: f64 = 360.0, "width" in 280.0..800.0;
        editorHeight: f64 = 1.0, "height" in 0.25..1.0;
        editorLeft: bool = false, "on the left";
        editorFloats: bool = false, "floats, drag it by its title";
        editorX: f64 = 0.5, "floating, left to right" in 0.0..1.0;
        editorY: f64 = 0.4, "floating, top to bottom" in 0.0..1.0;
        editorTabs: TabStyle = TabStyle::both, "tabs show";
        editorField: Option<Color> = None, "boxes to type in";
        tabs: BTreeMap<String, TabLook> = BTreeMap::new();
        menu: Surface = Surface::default();
        menuUsual: bool = true, "show the usual entries";
        menuSymbols: bool = true, "show the symbols";
        menuTitle: String = String::new(), "title on top";
        menuWidth: f64 = 190.0, "menu width" in 80.0..600.0;
        menuHover: State = State::default();
        menuItems: Vec<MenuItem> = vec![];
        overview: Surface = Surface::default();
        overviewSize: f64 = 320.0, "size of each page" in 100.0..900.0;
        overviewNames: bool = true, "show their names";
        overviewLive: bool = false, "show the real widgets";
        overviewPage: Surface = Surface::default();
        drawer: Surface = Surface::default();
        map: Surface = Surface::default();
        pickColor: Option<Color> = None, "line around what you picked";
        handleFill: Option<Color> = None, "corner handles";
        handleSize: f64 = 12.0, "handle size" in 6.0..40.0;
        handleShape: ButtonShape = ButtonShape::circle, "handle shape";
        gridColor: Option<Color> = None, "grid colour";
        scrollbar: Option<Color> = None, "scrollbar colour";
        scrollbarSize: f64 = 8.0, "scrollbar width" in 0.0..30.0;
        renames: Vec<Rename> = vec![];
        words: BTreeMap<String, String> = BTreeMap::new();
    }
    /// Anything left empty follows the theme.
    pub struct Look {
        material: Option<Finish> = None, "made of";
        glass: Option<Color> = None, "widget colour";
        text: Option<Color> = None, "text";
        accent: Option<Color> = None, "accent";
        button: Option<Color> = None, "button colour";
        icon: Option<Color> = None, "symbol colour";
        font: Option<String> = None, "font";
        scale: f64 = 1.0, "everything bigger" in 0.3..4.0;
        bold: f64 = 0.0, "bolder" in -1.0..1.0;
        opacity: f64 = 1.0, "how solid" in 0.05..1.0;
        turn: f64 = 0.0, "turn" in -180.0..180.0;
        padding: f64 = 1.0, "space inside" in 0.0..4.0;
        radius: Option<f64> = None, "corners" in 0.0..200.0;
        border: Option<Color> = None, "border";
        border2: Option<Color> = None, "second border colour";
        borderWidth: Option<f64> = None, "border width" in 0.0..12.0;
        borderSpin: Option<f64> = None, "border spin (seconds)" in 0.0..30.0;
        shadow: Option<Color> = None, "shadow";
        shadowSize: Option<f64> = None, "shadow size" in 0.0..80.0;
        borderHover: Option<Color> = None, "border under the mouse";
        frameTop: Option<FrameTop> = None, "on top of it";
        frameFill: Option<Color> = None, "title bar colour";
        frameText: Option<Color> = None, "title bar text";
        css: String = String::new(), "your own CSS";
        animate: Vec<Play> = vec![];
        trim: Trim = Trim::default();
        hover: State = State::default();
        head: Head = Head::default();
    }
    /// One thing to do. Buttons, keys, the mouse and rules each hold a list of them.
    pub struct Step {
        action: Action = Action::play, "do";
        page: f64 = 0.0, "page" in 0.0..50.0;
        /// Seconds to skip, minutes until the music stops, or how much louder.
        amount: f64 = 15.0, "how much" in 1.0..180.0;
        /// A theme, a desktop, a saved setup or a message. An empty theme means the next one.
        name: String = String::new(), "which";
        target: Option<String> = None, "widget";
    }
    /// While the app starts, like plymouth or the lines of a kernel.
    pub struct Boot {
        show: BootShow = BootShow::none, "while it starts, show";
        seconds: f64 = 2.5, "for (seconds)" in 0.3..20.0;
        text: String = "[ ok ] woke up\n[ ok ] {system}\n[ ok ] {memory} of memory\n[ ok ] {liked} songs you like\n[ ok ] {colours}\n[ .. ] sleep: failed".into(), "its lines";
        name: String = "insomniac".into(), "its name";
        art: String = String::new(), "its drawing";
        page: String = String::new(), "the page";
        x: f64 = 0.5, "left to right" in 0.0..1.0;
        y: f64 = 0.5, "top to bottom" in 0.0..1.0;
        align: Align = Align::leading, "lines start at the";
        width: f64 = 320.0, "width" in 40.0..1600.0;
        skips: bool = true, "a click or key skips it";
        fades: f64 = 0.6, "fades out in (seconds)" in 0.0..5.0;
        back: Option<Backdrop> = None;
        look: TextLook = TextLook::default();
        barLook: BarLook = BarLook::default();
        surface: Surface = Surface::default();
    }
    /// Lock screen, login screen and screensaver. It keeps nobody out who knows the computer, it is there to look good.
    pub struct Lock {
        after: f64 = 0.0, "by itself after (minutes, 0 is never)" in 0.0..120.0;
        playing: bool = false, "also while music plays";
        opens: bool = false, "when the app opens, like a login screen";
        with: LockOpens = LockOpens::touch, "opens with";
        word: String = String::new(), "the word";
        hint: String = "press any key".into(), "it says";
        wrong: String = "no".into(), "when the word is wrong";
        full: bool = false, "fills the whole screen";
        show: LockShow = LockShow::clock, "shows";
        page: String = String::new(), "the page";
        big: String = "{time}".into(), "in big";
        small: String = "{date}".into(), "below that";
        song: bool = true, "and the song";
        x: f64 = 0.5, "left to right" in 0.0..1.0;
        y: f64 = 0.4, "top to bottom" in 0.0..1.0;
        bounce: f64 = 1.0, "bounces this fast" in 0.1..6.0;
        dim: f64 = 0.35, "darkens" in 0.0..1.0;
        blur: f64 = 24.0, "blurs" in 0.0..80.0;
        cursor: bool = false, "keep showing the mouse";
        back: Option<Backdrop> = None;
        bigLook: TextLook = TextLook { size: 5.0, ..TextLook::default() };
        smallLook: TextLook = TextLook::default();
        songLook: TextLook = TextLook::default();
        hintLook: TextLook = TextLook { solid: 0.6, ..TextLook::default() };
        surface: Surface = Surface::default();
        field: Surface = Surface::default();
    }
    /// One place to find anything, like rofi, fuzzel or Spotlight.
    pub struct Launcher {
        songs: bool = true, "finds songs";
        actions: bool = true, "finds things to do";
        pages: bool = true, "finds pages and widgets";
        looks: bool = true, "finds colours, themes and setups";
        settings: bool = true, "finds settings";
        commands: bool = true, "runs commands after a >";
        prompt: String = String::new(), "in front of what you type";
        empty: String = "a song, a page, a setting…".into(), "says when nothing is typed";
        symbols: bool = true, "show the symbols";
        kinds: bool = true, "say what each one is";
        rows: f64 = 9.0, "most to show" in 1.0..60.0;
        columns: f64 = 1.0, "next to each other" in 1.0..8.0;
        width: f64 = 620.0, "width" in 160.0..2400.0;
        x: f64 = 0.5, "left to right" in 0.0..1.0;
        y: f64 = 0.2, "top to bottom" in 0.0..1.0;
        below: bool = false, "type below the list";
        dim: f64 = 0.4, "darken behind it" in 0.0..1.0;
        blur: f64 = 0.0, "blur behind it" in 0.0..60.0;
        surface: Surface = Surface::default();
        field: Surface = Surface::default();
        row: Surface = Surface::default();
        chosen: State = State::default();
        kindLook: TextLook = TextLook { solid: 0.55, ..TextLook::default() };
    }
    /// What pops up when something changes, like wob, dunst or SwayOSD.
    pub struct Popups {
        volume: bool = false, "for the volume";
        song: bool = false, "for a new song";
        page: bool = false, "for another page";
        look: bool = false, "for other colours or a theme";
        keys: bool = true, "for keys that wait for more keys";
        show: PopShow = PopShow::line, "how full it is, as";
        symbol: bool = true, "show the symbol";
        words: bool = true, "show the words";
        cover: bool = true, "show the cover of the song";
        down: bool = false, "below each other";
        seconds: f64 = 1.6, "stays (seconds)" in 0.3..15.0;
        x: f64 = 0.5, "left to right" in 0.0..1.0;
        y: f64 = 0.88, "top to bottom" in 0.0..1.0;
        width: f64 = 260.0, "width" in 40.0..1600.0;
        symbolSize: f64 = 22.0, "symbol size" in 6.0..300.0;
        songText: String = "{song}\n{artist}".into(), "says for a song";
        pageText: String = "{page}".into(), "says for a page";
        lookText: String = "{colours}".into(), "says for a look";
        text: TextLook = TextLook::default();
        barLook: BarLook = BarLook::default();
        surface: Surface = Surface::default();
    }
    /// A menu the user made: a power menu, a wheel of songs, anything.
    pub struct OwnMenu {
        name: String = "my menu".into(), "name";
        shape: MenuShape = MenuShape::list, "it is";
        columns: f64 = 3.0, "columns" in 1.0..12.0;
        atMouse: bool = false, "opens at the mouse";
        x: f64 = 0.5, "left to right" in 0.0..1.0;
        y: f64 = 0.5, "top to bottom" in 0.0..1.0;
        size: f64 = 64.0, "size of each" in 16.0..400.0;
        gap: f64 = 8.0, "space between them" in 0.0..200.0;
        reach: f64 = 130.0, "ring, how wide" in 30.0..900.0;
        turned: f64 = 0.0, "ring, turned" in -180.0..180.0;
        middle: String = String::new(), "ring, in the middle";
        symbols: bool = true, "show the symbols";
        names: bool = true, "show the names";
        title: String = String::new(), "title";
        dim: f64 = 0.35, "darken behind it" in 0.0..1.0;
        blur: f64 = 0.0, "blur behind it" in 0.0..60.0;
        stays: bool = false, "stays open after a click";
        surface: Surface = Surface::default();
        each: Surface = Surface::default();
        hover: State = State::default();
        items: Vec<MenuItem> = vec![];
    }
    pub struct Sound {
        on: bool = true, "on";
        when: Heard = Heard::click, "with";
        tone: Tone = Tone::tick, "sounds like";
        soundFile: String = String::new(), "my file";
        name: String = String::new(), "name, for buttons and keys";
        pitch: f64 = 1.0, "higher or lower" in 0.1..6.0;
        long: f64 = 1.0, "longer or shorter" in 0.1..8.0;
        loud: f64 = 0.6, "how loud" in 0.0..1.0;
        varies: f64 = 0.05, "a little different every time" in 0.0..1.0;
    }
    pub struct Sounds {
        on: bool = true, "sounds";
        loud: f64 = 0.5, "all of them, how loud" in 0.0..1.0;
        list: Vec<Sound> = vec![];
    }
    /// The symbols everywhere, like an icon theme.
    pub struct Symbols {
        thick: f64 = 2.0, "lines, how thick" in 0.4..5.0;
        filled: bool = false, "filled";
        solid: f64 = 1.0, "how solid the filling is" in 0.0..1.0;
        ends: Ends = Ends::round, "lines end";
        size: f64 = 1.0, "size" in 0.4..2.0;
        swaps: Vec<Rename> = vec![];
    }
    /// Switches, sliders, boxes, what is marked, and the little hints.
    pub struct Controls {
        switches: SwitchLook = SwitchLook::pill, "switches are";
        switchOn: Option<Color> = None, "switch that is on";
        switchOff: Option<Color> = None, "switch that is off";
        switchKnob: Option<Color> = None, "its knob";
        sliders: SliderLook = SliderLook::usual, "sliders are";
        sliderFill: Option<Color> = None, "slider, filled";
        sliderTrack: Option<Color> = None, "slider, the rest";
        sliderKnob: Option<Color> = None, "slider, its knob";
        fieldCorners: f64 = 9.0, "corners of boxes" in 0.0..40.0;
        fieldBorder: Option<Color> = None, "line around boxes";
        fieldWidth: f64 = 1.0, "its width" in 0.0..8.0;
        caret: Option<Color> = None, "line where you type";
        marked: Option<Color> = None, "marked text";
        markedText: Option<Color> = None, "its letters";
        focus: Option<Color> = None, "line around what the keys are on";
        focusWidth: f64 = 2.0, "its width" in 0.0..12.0;
        focusGap: f64 = 2.0, "its distance" in -12.0..24.0;
        focusLine: LineStyle = LineStyle::solid, "it is";
        hints: bool = false, "hints of my own";
        hintAfter: f64 = 0.5, "hints come after (seconds)" in 0.0..5.0;
        hint: Surface = Surface::default();
    }
    /// The colours for another program, written again whenever they change. Like pywal and matugen.
    pub struct Export {
        on: bool = true, "on";
        kind: ExportKind = ExportKind::css, "written for";
        exportName: String = String::new(), "name of the file (empty is the usual one)";
        template: String = "accent is {accent}, background is {back}".into(), "its text";
        command: String = String::new(), "then run";
    }
    pub struct Bind {
        touch: Touch = Touch::doubleTap, "when";
        steps: Vec<Step> = vec![];
        /// Came with a ready-made desktop, and leaves with it.
        extra: bool = false;
    }
    /// A keyboard shortcut.
    pub struct Key {
        keys: String = String::new(), "keys";
        everywhere: bool = false, "also outside insomniac";
        /// Like the modes of i3 and sway: these keys only work after the mode was switched on.
        mode: String = String::new(), "only in the mode called";
        says: String = String::new(), "what it is called when keys are shown";
        steps: Vec<Step> = vec![];
        extra: bool = false;
    }
    /// When this happens, do that.
    pub struct Rule {
        on: bool = true, "on";
        when: Moment = Moment::starts, "when";
        hour: f64 = 22.0, "hour" in 0.0..23.0;
        minute: f64 = 0.0, "minute" in 0.0..59.0;
        /// Like a window rule: only for songs whose title or artist has this in it.
        about: String = String::new(), "only when the song or artist has";
        steps: Vec<Step> = vec![];
    }
    /// One setting that follows something, instead of staying as it is.
    pub struct Link {
        on: bool = true, "on";
        setting: String = String::new(), "this setting";
        follows: Follow = Follow::loud, "follows";
        from: f64 = 0.0, "at the least";
        to: f64 = 1.0, "at the most";
        color: Color = WHITE, "colour at the least";
        color2: Color = PEACH, "colour at the most";
        among: String = String::new(), "or one of these, with | between them";
        seconds: f64 = 6.0, "there and back takes (seconds)" in 0.2..600.0;
        calm: f64 = 0.15, "how gently (seconds)" in 0.0..20.0;
        low: f64 = 0.0, "starts at (%)" in 0.0..100.0;
        high: f64 = 100.0, "is there at (%)" in 0.0..100.0;
        bend: f64 = 1.0, "early or late" in 0.1..6.0;
        steps: f64 = 0.0, "in this many steps (0 is smoothly)" in 0.0..24.0;
    }
    pub struct Tweak {
        setting: String = String::new(), "this setting";
        becomes: String = String::new(), "becomes";
    }
    /// Other settings for as long as something is so. Everything goes back afterwards.
    pub struct Mood {
        on: bool = true, "on";
        name: String = "for a moment".into(), "name";
        when: While = While::playing, "while";
        not: bool = false, "the other way round, while it is not so";
        from: f64 = 22.0, "from (hour)" in 0.0..24.0;
        until: f64 = 7.0, "until (hour)" in 0.0..24.0;
        about: String = String::new(), "which";
        below: f64 = 700.0, "less than" in 0.0..3000.0;
        seconds: f64 = 0.8, "changing takes (seconds)" in 0.0..120.0;
        changes: Vec<Tweak> = vec![];
    }
    /// One piece of a panel.
    pub struct Module {
        kind: ModuleKind = ModuleKind::button, "piece";
        text: String = "text".into(), "text";
        width: f64 = 120.0, "width" in 20.0..800.0;
        format: String = String::new(), "written like";
        pagesShow: PagesShow = PagesShow::numbers, "pages are";
        pagesOwn: String = "● ○".into(), "my symbols: open, then the others";
        of: GaugeOf = GaugeOf::cpu, "shows";
        gauge: GaugeStyle = GaugeStyle::ring, "it is";
        every: f64 = 5.0, "run it again after (seconds)" in 1.0..3600.0;
        steps: Vec<Step> = vec![];
        rightSteps: Vec<Step> = vec![];
        upSteps: Vec<Step> = vec![];
        downSteps: Vec<Step> = vec![];
        surface: Surface = Surface::default();
        hover: State = State::default();
        look: TextLook = TextLook::default();
        button: ButtonLook = ButtonLook::default();
    }
    pub struct Terminal {
        alone: bool = false, "the whole app is this terminal";
        starts: String = "hello".into(), "it starts with";
        around: f64 = 10.0, "space around the terminal" in 0.0..200.0;
        video: TermVideo = TermVideo::right, "YouTube's picture, when only the terminal is there";
        shell: String = String::new(), "shell (empty is the best one here)";
        folder: String = String::new(), "opens in the folder";
        prompt: String = String::new(), "prompt";
        greeting: String = String::new(), "my own greeting";
        myWords: String = "np = now\nq = queue".into(), "my own words";
        shortcuts: bool = false, "insomniac's shortcuts work in here too";
        copies: bool = false, "marking something copies it";
        scrollback: f64 = 5000.0, "lines to remember" in 0.0..100000.0;
        font: String = "iosevka".into(), "font";
        size: f64 = 15.0, "size" in 6.0..60.0;
        bold: f64 = 700.0, "bold is this thick" in 100.0..900.0;
        thick: f64 = 400.0, "thickness" in 100.0..900.0;
        high: f64 = 1.0, "line height" in 0.8..3.0;
        spacing: f64 = 0.0, "space between letters" in -2.0..12.0;
        space: f64 = 12.0, "space inside" in 0.0..100.0;
        ink: Option<Color> = None, "text";
        paper: Option<Color> = None, "background";
        chosen: Option<Color> = None, "marked text";
        accent: Option<Color> = None, "frames and headings";
        glow: f64 = 0.0, "glow" in 0.0..40.0;
        glowColor: Option<Color> = None, "glow colour";
        cursor: TermCursor = TermCursor::block, "cursor is";
        cursorBlink: bool = true, "cursor blinks";
        cursorColor: Option<Color> = None, "cursor";
        color0: Option<Color> = None, "black";
        color1: Option<Color> = None, "red";
        color2: Option<Color> = None, "green";
        color3: Option<Color> = None, "yellow";
        color4: Option<Color> = None, "blue";
        color5: Option<Color> = None, "magenta";
        color6: Option<Color> = None, "cyan";
        color7: Option<Color> = None, "white";
        color8: Option<Color> = None, "grey";
        color9: Option<Color> = None, "light red";
        color10: Option<Color> = None, "light green";
        color11: Option<Color> = None, "light yellow";
        color12: Option<Color> = None, "light blue";
        color13: Option<Color> = None, "light magenta";
        color14: Option<Color> = None, "light cyan";
        color15: Option<Color> = None, "brightest white";
        frame: TermBox = TermBox::round, "boxes have";
        banner: bool = true, "headings in big letters";
        row: String = "{n} {title} {artist} {time} {from}".into(), "a song in a list";
        listArt: TermArt = TermArt::first, "covers in lists";
        artWide: f64 = 30.0, "covers, how many letters wide" in 6.0..160.0;
        artRamp: String = " .:-=+*#%@".into(), "pictures are made of, dark to light";
        artInk: TermInk = TermInk::own, "pictures have";
        barFull: String = "█".into(), "progress, played";
        barEmpty: String = "░".into(), "progress, to come";
        barWide: f64 = 32.0, "progress, how many letters" in 4.0..200.0;
        soundLetters: String = "▁▂▃▄▅▆▇█".into(), "sound bars are made of";
        toyColor: Option<Color> = None, "matrix, pipes and friends: colour";
        toyColor2: Option<Color> = None, "second colour";
        toySize: f64 = 14.0, "size" in 4.0..60.0;
        toySpeed: f64 = 1.0, "speed" in 0.1..5.0;
        toyText: String = "アイウエオカキクケコサシスセソ0123456789".into(), "falling letters";
        toyAscii: bool = true, "made of letters";
        toyMusic: bool = false, "stands still without music";
    }
    pub struct Options {
        text: String = "write something".into(), "text";
        align: Align = Align::leading, "text sits";
        file: Option<String> = None, "file";
        fill: bool = true, "fill the whole frame";
        oneLine: bool = false, "only the line being sung";
        lyricsMove: LineMove = LineMove::lines, "the lyrics move";
        lyricsSeconds: f64 = 0.6, "moving takes (seconds)" in 0.0..4.0;
        lyricsShift: f64 = 0.0, "lyrics sooner or later (seconds)" in -10.0..10.0;
        lyricsGuess: bool = true, "guess the timing when nobody knows it";
        lyricsFill: bool = false, "colour the line while it is sung";
        lyricsAt: f64 = 0.5, "the sung line sits at" in 0.0..1.0;
        lyricsGap: f64 = 6.0, "space between lines" in 0.0..60.0;
        lyricsBig: f64 = 1.04, "the sung line is bigger" in 0.5..2.5;
        lyricsShow: f64 = 0.38, "other lines, how solid" in 0.0..1.0;
        lyricsBlur: f64 = 0.0, "blur the other lines" in 0.0..12.0;
        lyricsTilt: f64 = 0.0, "lean back, like the film titles" in 0.0..70.0;
        lyricsFade: bool = true, "fade out at the ends";
        lines: Vec<Play> = vec![];
        list: Option<Library> = None, "shows";
        steps: Vec<Step> = vec![];
        modules: Vec<Module> = vec![];
        moduleGap: f64 = 10.0, "space between pieces" in 0.0..60.0;
        islands: Islands = Islands::none, "it is";
        islandGap: f64 = 12.0, "space inside the islands" in 0.0..40.0;
        island: Surface = Surface::default();
        between: String = String::new(), "between the pieces";
        betweenLook: TextLook = TextLook::default();
        long: f64 = 1.0, "how long" in 0.05..1.0;
        sits: Align = Align::center, "it sits";
        hides: bool = false, "hides until the mouse comes near";
        hidesTo: f64 = 4.0, "what stays to be seen" in 0.0..40.0;
        magnify: f64 = 1.0, "pieces grow under the mouse" in 1.0..2.5;
        soundStyle: SoundStyle = SoundStyle::bars, "sound looks like";
        soundCount: f64 = 28.0, "how many" in 3.0..64.0;
        soundGap: f64 = 0.35, "space between them" in 0.0..0.9;
        soundRound: f64 = 1.0, "round ends" in 0.0..1.0;
        soundHigh: f64 = 1.0, "how high" in 0.2..3.0;
        soundCalm: f64 = 0.6, "how gently they fall" in 0.0..0.97;
        soundColor: Option<Color> = None, "colour below";
        soundColor2: Option<Color> = None, "colour on top";
        soundListen: bool = true, "follow what the computer plays";
        art: String = crate::rice::CAT_ART.into(), "drawing";
        artColor: Option<Color> = None, "drawing's colour";
        facts: String = "insomniac {version}\n-----------------\nrice     {rice}\ncolours  {colours}\ntiling   {tiling}\nfont     {font}\nsong     {song}\nartist   {artist}\nliked    {liked} songs\nopen     {open}\nuptime   {uptime}\ncpu      {cpu}\nmemory   {memory}".into(), "what it says";
        factColor: Option<Color> = None, "colour of the first word";
        swatches: bool = true, "show the colours";
        rows: RowStyle = RowStyle::list, "songs are";
        columns: f64 = 3.0, "beside each other" in 1.0..12.0;
        rowBox: Surface = Surface::default();
        rowHover: State = State::default();
        rowOn: State = State::default();
        stripe: Option<Color> = None, "every second row";
        rowLine: Option<Color> = None, "line between rows";
        mark: Mark = Mark::none, "the song that plays has";
        markColor: Option<Color> = None, "its colour";
        numbers: bool = false, "numbers in front";
        artRight: bool = false, "covers on the right";
        artSize: f64 = 44.0, "cover size" in 12.0..240.0;
        heading: bool = true, "show the heading";
        rowSize: f64 = 1.0, "row size" in 0.5..3.0;
        rowGap: f64 = 2.0, "space between rows" in 0.0..40.0;
        rowCorners: f64 = 14.0, "row corners" in 0.0..40.0;
        highlight: Option<Color> = None, "chosen row or tab";
        artRadius: Option<f64> = None, "cover corners" in 0.0..200.0;
        showArt: bool = true, "show the cover";
        showFilter: bool = true, "show the source filter";
        showLabels: bool = true, "show the names";
        showBar: bool = true, "show the progress";
        showVolume: bool = true, "show the volume";
        spin: bool = false, "spins like a record";
        spinSeconds: f64 = 12.0, "one turn takes (seconds)" in 0.5..60.0;
        hole: f64 = 5.0, "hole in the middle" in 0.0..45.0;
        grooves: f64 = 0.0, "grooves" in 0.0..1.0;
        arm: bool = false, "arm of a record player";
        pileUp: f64 = 0.0, "covers of the next songs behind it" in 0.0..5.0;
        reflect: f64 = 0.0, "reflection below" in 0.0..1.0;
        beat: f64 = 0.0, "beats with the music" in 0.0..1.0;
        artEffect: Trim = Trim::default();
        day24: bool = true, "24 hours";
        seconds: bool = false, "seconds";
        date: bool = true, "date";
        clockStyle: ClockStyle = ClockStyle::digits, "clock is";
        timeFormat: String = String::new(), "time written like";
        dateFormat: String = String::new(), "date written like";
        handColor: Option<Color> = None, "hands or rings";
        secondColor: Option<Color> = None, "seconds";
        faceColor: Option<Color> = None, "clock face";
        ticks: f64 = 12.0, "marks around it" in 0.0..60.0;
        handWidth: f64 = 1.0, "hands, width" in 0.2..4.0;
        weekStarts: bool = true, "weeks start on Monday";
        weekNumbers: bool = false, "week numbers";
        gaugeOf: GaugeOf = GaugeOf::cpu, "shows";
        gauge: GaugeStyle = GaugeStyle::ring, "it is";
        gaugeWidth: f64 = 10.0, "line width" in 1.0..60.0;
        gaugeColor: Option<Color> = None, "filled part";
        gaugeColor2: Option<Color> = None, "second colour";
        gaugeTrack: Option<Color> = None, "empty part";
        gaugeText: String = "{name}\n{value}".into(), "it says";
        terminal: Terminal = Terminal::default();
        command: String = String::new(), "command";
        every: f64 = 5.0, "run it again after (seconds)" in 1.0..3600.0;
        fur: Color = Color::hex(0xe9a15b, 1.0), "fur";
        catLines: Color = Color::hex(0x1b1a1c, 1.0), "lines";
        code: String = "<h1 style=\"font:600 32px system-ui;color:white\">hello</h1>".into(), "code";
        bar: BarLook = BarLook::default();
        buttons: BTreeMap<String, ButtonLook> = BTreeMap::new();
        texts: BTreeMap<String, TextLook> = BTreeMap::new();
        words: BTreeMap<String, String> = BTreeMap::new();
    }
    /// Position and size are fractions of the window, so a layout fits any screen.
    pub struct Widget {
        id: Id = Id::default();
        kind: WidgetKind = WidgetKind::text, "kind";
        /// What buttons and keys call it.
        name: String = String::new(), "its name";
        x: f64 = 0.0, "left" in 0.0..1.0;
        y: f64 = 0.0, "top" in 0.0..1.0;
        w: f64 = 0.0, "width" in 0.0..1.0;
        h: f64 = 0.0, "height" in 0.0..1.0;
        pinned: bool = false, "on every page";
        edge: Edge = Edge::none, "stuck to";
        edgeGap: f64 = 8.0, "space around it" in 0.0..60.0;
        shown: Shown = Shown::always, "shown";
        floats: bool = false, "stays put while others tile";
        share: f64 = 1.0, "share of the space" in 0.1..5.0;
        /// In pixels. Zero stretches it.
        height: Option<f64> = None, "size in a tiling or at a side" in 0.0..900.0;
        extra: bool = false;
        binds: Vec<Bind> = vec![];
        look: Look = Look::default();
        options: Options = Options::default();
    }
    pub struct Tile {
        kind: TileKind = TileKind::free, "tiling";
        gap: f64 = 12.0, "space between" in 0.0..80.0;
        margin: f64 = 16.0, "space at the sides" in 0.0..300.0;
        top: f64 = 16.0, "space on top" in 0.0..300.0;
        bottom: f64 = 24.0, "space below" in 0.0..300.0;
        ratio: f64 = 0.6, "how much the big one gets" in 0.1..0.9;
        columns: f64 = 2.0, "columns" in 1.0..8.0;
        beside: bool = true, "big one on the left, not on top";
        masters: f64 = 1.0, "how many big ones" in 1.0..6.0;
        flipX: bool = false, "mirrored, left to right";
        flipY: bool = false, "upside down";
        smart: bool = false, "no gaps around a single widget";
        cards: f64 = 30.0, "how far cards stick out" in 4.0..120.0;
    }
    pub struct Page {
        id: Id = Id::default();
        name: String = "page".into(), "name";
        drawer: bool = false, "keep it in a drawer";
        /// Where it lies on the endless canvas, counted in windows. Next to the page before it unless moved.
        across: Option<f64> = None, "place on the canvas, across" in -20.0..20.0;
        down: f64 = 0.0, "place on the canvas, down" in -20.0..20.0;
        extra: bool = false;
        back: Option<Backdrop> = None;
        tile: Tile = Tile::default();
        widgets: Vec<Widget> = vec![];
    }
    pub struct Desk {
        flow: Flow = Flow::sideways, "pages are";
        settles: bool = false, "settle on the nearest page";
        farthest: f64 = 0.15, "farthest zoom" in 0.05..1.0;
        closest: f64 = 2.5, "closest zoom" in 1.0..8.0;
        map: bool = true, "show the map";
        mapStays: bool = false, "keep it there after moving";
        mapX: f64 = 0.08, "map, left to right" in 0.0..1.0;
        mapY: f64 = 0.9, "map, top to bottom" in 0.0..1.0;
        mapSize: f64 = 130.0, "map size" in 50.0..500.0;
        mapWidgets: Option<Color> = None, "widgets on the map";
        mapView: Option<Color> = None, "what you see, on the map";
        tidied: bool = false;
        room: bool = true, "widgets make room for bars";
        drawerDim: f64 = 0.45, "darken behind drawers" in 0.0..1.0;
        snap: f64 = 8.0, "snap to every" in 1.0..80.0;
        grid: f64 = 24.0, "grid dots every" in 8.0..120.0;
        video: f64 = 280.0, "floating video size" in 200.0..900.0;
        videoX: f64 = 0.98, "floating video, left to right" in 0.0..1.0;
        videoY: f64 = 0.96, "floating video, top to bottom" in 0.0..1.0;
    }
    pub struct Motion {
        curve: Curve = Curve::smooth, "movement";
        bezier: String = BEZIER.into(), "my own curve";
        moveSeconds: Option<f64> = None, "movement takes (seconds)" in 0.0..4.0;
        speed: f64 = 1.0, "speed" in 0.2..4.0;
        pages: Turn = Turn::slide, "pages turn";
        press: f64 = 0.92, "buttons sink to" in 0.5..1.0;
        hover: f64 = 1.05, "buttons grow under the mouse" in 1.0..1.6;
        /// Wobbly windows, for dragging widgets around.
        wobble: f64 = 0.0, "wobbly widgets" in 0.0..3.0;
        stagger: f64 = 0.0, "one after another (seconds)" in 0.0..1.0;
        off: bool = false, "switch the animations below off";
        often: f64 = 15.0, "settings that follow something move (times a second)" in 2.0..60.0;
        widgets: Vec<Play> = vec![];
        buttons: Vec<Play> = vec![];
        rows: Vec<Play> = vec![];
        page: Vec<Play> = vec![];
        editor: Vec<Play> = vec![];
        menu: Vec<Play> = vec![];
        message: Vec<Play> = vec![];
        welcome: Vec<Play> = vec![];
        overview: Vec<Play> = vec![];
        drawer: Vec<Play> = vec![];
        text: Vec<Play> = vec![];
        cover: Vec<Play> = vec![];
        dots: Vec<Play> = vec![];
        launcher: Vec<Play> = vec![];
        lock: Vec<Play> = vec![];
        popup: Vec<Play> = vec![];
        ownMenu: Vec<Play> = vec![];
        boot: Vec<Play> = vec![];
    }
    pub struct Habits {
        tap: Tap = Tap::from, "clicking a song";
        youtube: bool = true, "search YouTube Music";
        soundcloud: bool = true, "search SoundCloud";
        uploads: Uploads = Uploads::everyone, "songs on SoundCloud from";
        otherUploads: bool = true, "try the artist's other uploads";
        anyUpload: bool = true, "then anybody's upload of the same recording";
        patience: f64 = 10.0, "wait for a song to start (seconds)" in 3.0..60.0;
        skipBroken: bool = true, "skip songs that do not play";
        goOn: bool = true, "go on to the next song";
        restartAfter: f64 = 3.0, "previous restarts after (seconds)" in 0.0..60.0;
        remember: f64 = 50.0, "recent songs to remember" in 1.0..500.0;
        messages: bool = true, "show messages";
        messageSeconds: f64 = 4.0, "messages stay (seconds)" in 1.0..30.0;
    }
    pub struct Layout {
        palette: Palette = Palette::default();
        theme: Theme = Theme::default();
        all: Shared = Shared::default();
        kinds: BTreeMap<String, KindLook> = BTreeMap::new();
        effects: Effects = Effects::default();
        back: Backdrop = Backdrop::default();
        window: WindowLook = WindowLook::default();
        cursor: Cursor = Cursor::default();
        touch: TouchEffect = TouchEffect::default();
        chrome: Chrome = Chrome::default();
        controls: Controls = Controls::default();
        symbols: Symbols = Symbols::default();
        boot: Boot = Boot::default();
        lock: Lock = Lock::default();
        launcher: Launcher = Launcher::default();
        popups: Popups = Popups::default();
        menus: Vec<OwnMenu> = vec![];
        sounds: Sounds = Sounds::default();
        exports: Vec<Export> = vec![];
        desk: Desk = Desk::default();
        motion: Motion = Motion::default();
        animations: Vec<Animation> = vec![];
        habits: Habits = Habits::default();
        keys: Vec<Key> = vec![];
        binds: Vec<Bind> = vec![];
        rules: Vec<Rule> = vec![];
        links: Vec<Link> = vec![];
        moods: Vec<Mood> = vec![];
        pages: Vec<Page> = vec![];
    }
}

pub struct Piece {
    pub id: &'static str,
    pub name: &'static str,
    pub symbol: &'static str,
}
const fn piece(id: &'static str, name: &'static str, symbol: &'static str) -> Piece {
    Piece { id, name, symbol }
}
const HEART: Piece = piece("like", "like", "heart");

impl Library {
    pub fn short(self) -> &'static str {
        ["search", "liked", "recent", "up next"][self as usize]
    }
    pub fn icon(self) -> &'static str {
        ["search", "heart", "history", "list-music"][self as usize]
    }
}

impl WidgetKind {
    pub fn icon(self) -> &'static str {
        use WidgetKind::*;
        match self {
            search => "search",
            songs => "list-music",
            player => "square-play",
            cover => "disc-3",
            title => "type",
            lyrics => "message-square-quote",
            controls => "play",
            button => "circle-dot",
            seek => "sliders-horizontal",
            volume => "volume-2",
            shelf => "panel-left",
            text => "text-cursor",
            picture => "image",
            clock => "clock",
            cat => "cat",
            panel => "panel-bottom",
            code => "code",
            bars => "audio-lines",
            fetch => "cat",
            shape => "square",
            calendar => "calendar-days",
            gauge => "gauge",
            terminal => "square-terminal",
            output => "terminal",
        }
    }
    /// Size in pixels when first added.
    pub fn size(self) -> (f64, f64) {
        use WidgetKind::*;
        match self {
            search => (460.0, 52.0),
            songs => (460.0, 420.0),
            player => (720.0, 84.0),
            cover => (300.0, 300.0),
            title => (320.0, 76.0),
            lyrics => (360.0, 260.0),
            controls => (344.0, 80.0),
            button => (64.0, 64.0),
            seek => (400.0, 48.0),
            volume => (220.0, 48.0),
            shelf => (200.0, 230.0),
            text => (240.0, 64.0),
            picture => (240.0, 240.0),
            clock => (260.0, 130.0),
            cat => (160.0, 160.0),
            panel => (600.0, 56.0),
            code => (320.0, 220.0),
            bars => (360.0, 150.0),
            fetch => (520.0, 280.0),
            shape => (240.0, 180.0),
            calendar => (280.0, 270.0),
            gauge => (150.0, 150.0),
            terminal => (720.0, 460.0),
            output => (320.0, 180.0),
        }
    }
    pub fn smallest(self) -> (f64, f64) {
        use WidgetKind::*;
        match self {
            search | seek | volume => (120.0, 32.0),
            songs | lyrics => (160.0, 80.0),
            player => (240.0, 56.0),
            controls => (96.0, 40.0),
            shelf => (48.0, 40.0),
            _ => (32.0, 28.0),
        }
    }
    /// Bars keep their height in a tiling, everything else stretches.
    pub fn tile_height(self) -> Option<f64> {
        use WidgetKind::*;
        match self {
            shelf => Some(56.0),
            search | player | title | seek | volume | controls | button | panel => Some(self.size().1),
            _ => None,
        }
    }
    /// Bars and lists sit on glass; pictures, words and single buttons float on the background.
    pub fn material(self) -> Option<Finish> {
        use WidgetKind::*;
        if matches!(self, search | songs | player | shelf | panel | bars | fetch | shape | calendar | gauge | terminal | output) { None } else { Some(Finish::none) }
    }
    /// The buttons in this widget that can each get their own symbol, colours and size.
    pub fn pieces(self) -> Vec<Piece> {
        let transport = [
            piece("shuffle", "shuffle", "shuffle"),
            piece("back", "previous", "skip-back"),
            piece("play", "play", "play"),
            piece("pause", "pause", "pause"),
            piece("next", "next", "skip-forward"),
            piece("repeat", "repeat", "repeat"),
        ];
        match self {
            WidgetKind::controls => transport.into(),
            WidgetKind::player => std::iter::once(HEART).chain(transport).chain([piece("volume", "volume", "volume-2")]).collect(),
            WidgetKind::songs => vec![HEART, piece("add", "add to up next", "list-plus"), piece("remove", "remove", "x"), piece("more", "search more", "search-plus")],
            WidgetKind::shelf => Library::ALL.iter().map(|l| piece(l.id(), l.name(), l.icon())).collect(),
            WidgetKind::button => vec![piece("button", "button", "play")],
            WidgetKind::volume => vec![piece("volume", "volume", "volume-2")],
            WidgetKind::search => vec![piece("search", "magnifier", "search")],
            _ => vec![],
        }
    }
    /// The pieces of text that can each get their own colour, font, size and more.
    pub fn texts(self) -> &'static [(&'static str, &'static str)] {
        use WidgetKind::*;
        match self {
            search => &[("typed", "typed text")],
            songs => &[("heading", "heading"), ("filter", "source filter"), ("title", "song titles"), ("artist", "artists"), ("time", "song lengths"), ("note", "messages")],
            player => &[("title", "title"), ("artist", "artist"), ("now", "time played"), ("left", "song length")],
            title => &[("title", "title"), ("artist", "artist")],
            lyrics => &[("now", "line being sung"), ("rest", "other lines")],
            seek => &[("now", "time played"), ("left", "song length")],
            shelf => &[("on", "chosen tab"), ("off", "other tabs")],
            text => &[("text", "text")],
            clock => &[("time", "time"), ("date", "date")],
            fetch => &[("art", "drawing"), ("fact", "facts")],
            calendar => &[("month", "month"), ("week", "days of the week"), ("day", "days"), ("today", "today")],
            gauge => &[("value", "words in it")],
            output => &[("text", "text")],
            _ => &[],
        }
    }
    /// The words in this widget that can be rewritten.
    pub fn words(self) -> Vec<(&'static str, &'static str)> {
        use WidgetKind::*;
        match self {
            search => vec![("placeholder", "search songs")],
            songs => Library::NAMES.to_vec(),
            shelf => Library::ALL.iter().map(|l| (l.id(), l.short())).collect(),
            title | player => vec![("empty", "nothing playing"), ("emptyArtist", "pick a song")],
            panel => vec![("empty", "nothing playing")],
            lyrics => vec![("empty", "lyrics show up here")],
            _ => vec![],
        }
    }
    pub fn has_bar(self) -> bool {
        matches!(self, WidgetKind::seek | WidgetKind::volume | WidgetKind::player)
    }
    /// Which of the options do something in this widget. The editor shows only these.
    pub fn options(self) -> &'static [&'static str] {
        use WidgetKind::*;
        match self {
            songs => &["list", "showArt", "showFilter", "rows", "columns", "heading", "numbers", "artRight", "artSize", "rowSize", "rowGap", "rowCorners", "artRadius", "highlight", "stripe", "rowLine", "mark", "markColor"],
            player => &["showArt", "artRadius", "showBar", "showVolume"],
            cover => &["spin", "spinSeconds", "hole", "grooves", "arm", "pileUp", "reflect", "beat", "artRadius"],
            calendar => &["weekStarts", "weekNumbers", "highlight", "rowCorners"],
            gauge => &["gaugeOf", "gauge", "gaugeWidth", "gaugeColor", "gaugeColor2", "gaugeTrack", "gaugeText"],
            terminal => &["terminal"],
            output => &["command", "every", "align"],
            title => &["align"],
            lyrics => &["lyricsMove", "lyricsSeconds", "lyricsShift", "lyricsGuess", "oneLine", "align", "lyricsFill", "lyricsBig", "lyricsShow", "lyricsBlur", "lyricsGap", "lyricsAt", "lyricsTilt", "lyricsFade"],
            shelf => &["showLabels", "highlight", "rowCorners"],
            text => &["text", "align"],
            picture => &["file", "fill"],
            clock => &["clockStyle", "align", "day24", "seconds", "date", "timeFormat", "dateFormat", "handColor", "secondColor", "faceColor", "ticks", "handWidth"],
            cat => &["fur", "catLines"],
            panel => &["islands", "moduleGap", "islandGap", "between", "long", "sits", "hides", "hidesTo", "magnify"],
            bars => &["soundStyle", "soundListen", "soundCount", "soundGap", "soundRound", "soundHigh", "soundCalm", "soundColor", "soundColor2"],
            fetch => &["facts", "factColor", "swatches", "art", "artColor"],
            code => &["code"],
            _ => &[],
        }
    }
}

impl Action {
    pub fn icon(self) -> &'static str {
        use Action::*;
        match self {
            play => "play",
            next => "skip-forward",
            back => "skip-back",
            forward => "rotate-cw",
            rewind => "rotate-ccw",
            louder => "volume-2",
            quieter => "volume-1",
            mute => "volume-x",
            shuffle => "shuffle",
            repeat => "repeat",
            like => "heart",
            surprise => "dices",
            sleep => "moon-star",
            find | search => "search",
            more => "search-plus",
            liked => "heart",
            recent => "history",
            queue => "list-music",
            emptyQueue => "list-x",
            page => "arrow-right",
            nextPage => "chevron-right",
            previousPage => "chevron-left",
            home => "house",
            overview => "layout-grid",
            drawer => "inbox",
            nextWidget => "square-arrow-right",
            previousWidget => "square-arrow-left",
            zoomIn => "zoom-in",
            zoomOut => "zoom-out",
            tiling => "layout-dashboard",
            theme => "palette",
            rice => "bowl-chopsticks",
            scheme => "swatch-book",
            paint => "pipette",
            moves => "clapperboard",
            desktop => "monitor",
            setup => "bookmark",
            widget => "eye",
            undo => "undo-2",
            launcher => "text-search",
            menu => "square-menu",
            lock => "lock",
            mode => "keyboard",
            sound => "bell",
            wallpaper => "wallpaper",
            mood => "wand-sparkles",
            wait => "hourglass",
            message => "message-circle",
            set => "sliders-horizontal",
            swap => "toggle-left",
            picture => "images",
            run => "terminal",
            customise => "paintbrush",
            fullscreen => "maximize",
            onTop => "pin",
            minimise => "minus",
            close => "x",
        }
    }
    /// Which parts of a step this one uses.
    pub fn needs(self) -> &'static [&'static str] {
        use Action::*;
        match self {
            page | drawer => &["page"],
            forward | rewind | sleep | louder | quieter | wait => &["amount"],
            theme | rice | scheme | moves | desktop | setup | message | mood | set | swap | run | menu | mode | sound => &["name"],
            widget => &["target"],
            _ => &[],
        }
    }
}

impl Step {
    pub fn new(action: Action) -> Self {
        Self { action, ..Self::default() }
    }
}
impl Widget {
    pub fn new(kind: WidgetKind) -> Self {
        let mut widget = Self { kind, ..Self::default() };
        widget.look.material = kind.material();
        widget
    }
    pub fn everywhere(&self) -> bool {
        self.pinned || self.edge != Edge::none
    }
    pub fn label(&self) -> &str {
        if self.name.is_empty() { self.kind.name() } else { &self.name }
    }
    pub fn tile_height(&self) -> Option<f64> {
        match self.height {
            None => self.kind.tile_height(),
            Some(height) => (height > 0.0).then_some(height),
        }
    }
    pub fn word(&self, id: &str) -> String {
        if let Some(own) = self.options.words.get(id).filter(|w| !w.is_empty()) {
            return own.clone();
        }
        self.kind.words().into_iter().find(|w| w.0 == id).map(|w| w.1.into()).unwrap_or_default()
    }
}
impl Page {
    pub fn named(name: &str) -> Self {
        Self { name: name.into(), ..Self::default() }
    }
}
impl Layout {
    /// What a new user starts with: a black screen, a plus, and the keys anyone would try.
    pub fn first() -> Self {
        let key = |keys: &str, action| Key { keys: keys.into(), steps: vec![Step::new(action)], ..Key::default() };
        let amount = |keys: &str, action, amount| Key { keys: keys.into(), steps: vec![Step { amount, ..Step::new(action) }], ..Key::default() };
        Self {
            pages: vec![Page::default()],
            keys: vec![
                key("space", Action::play),
                key("ctrl+f", Action::find),
                key("ctrl+k", Action::launcher),
                key("ctrl+e", Action::customise),
                key("ctrl+z", Action::undo),
                key("ctrl+right", Action::next),
                key("ctrl+left", Action::back),
                amount("ctrl+up", Action::louder, 5.0),
                amount("ctrl+down", Action::quieter, 5.0),
                key("pagedown", Action::nextPage),
                key("pageup", Action::previousPage),
                key("tab", Action::overview),
                key("f11", Action::fullscreen),
            ],
            ..Self::default()
        }
    }
    pub fn is_empty(&self) -> bool {
        self.pages.iter().all(|p| p.widgets.is_empty())
    }
    pub fn widget(&self, id: u64) -> Option<&Widget> {
        self.pages.iter().flat_map(|p| &p.widgets).find(|w| w.id.0 == id)
    }
    pub fn widget_mut(&mut self, id: u64) -> Option<&mut Widget> {
        self.pages.iter_mut().flat_map(|p| &mut p.widgets).find(|w| w.id.0 == id)
    }
    /// Page and place on it, both counted from zero.
    pub fn place(&self, id: u64) -> Option<(usize, usize)> {
        self.pages.iter().enumerate().find_map(|(at, p)| Some((at, p.widgets.iter().position(|w| w.id.0 == id)?)))
    }
    pub fn path(&self, id: u64) -> Option<String> {
        self.place(id).map(|(page, at)| format!("pages.{}.widgets.{}", page + 1, at + 1))
    }
    /// After loading a changed file, everything still in its old place stays the same thing.
    pub fn adopt(&mut self, old: &Self) {
        for (page, old) in self.pages.iter_mut().zip(&old.pages) {
            page.id = old.id;
            for (widget, old) in page.widgets.iter_mut().zip(&old.widgets).filter(|(a, b)| a.kind == b.kind) {
                widget.id = old.id;
            }
        }
    }
    /// A widget with everything that is said for its kind filled in.
    pub fn dressed(&self, widget: &Widget) -> Widget {
        use crate::setting::Setting;
        let Some(kind) = self.kinds.get(widget.kind.id()) else { return widget.clone() };
        // Loose words are loose until someone says otherwise.
        let usual = widget.kind.material();
        let (base, normal) = (Look { material: kind.look.material.or(usual), ..kind.look.clone() }, Look { material: usual, ..Look::default() });
        Widget { look: widget.look.over(&base, &normal), options: widget.options.over(&kind.options, &Options::default()), ..widget.clone() }
    }
    pub fn text(&self, all: bool) -> String {
        crate::setting::text(self, all, |section| self.title(section))
    }
    /// What a section of the config is about, in words.
    pub fn title(&self, section: &str) -> String {
        let parts: Vec<&str> = section.split('.').collect();
        let number = |at: usize| parts.get(at).and_then(|p| p.parse::<usize>().ok()).and_then(|n| n.checked_sub(1));
        let mut rest = &parts[..];
        let mut out = String::new();
        if parts[0] == "pages"
            && let Some(page) = number(1).and_then(|at| self.pages.get(at))
        {
            out = page.name.clone();
            rest = &parts[2..];
            if parts.get(2) == Some(&"widgets")
                && let Some(widget) = number(3).and_then(|at| page.widgets.get(at))
            {
                out += &format!(" · {}", widget.label());
                rest = &parts[4..];
            }
        }
        for part in rest.iter().filter(|p| **p != "options") {
            let word = match *part {
                "back" => "background",
                "chrome" => "app",
                "desk" => "desktop",
                "motion" => "animation",
                "habits" => "player",
                "touch" => "clicks",
                "binds" => "mouse",
                "links" => "setting that follows",
                "moods" => "look for a moment",
                "changes" => "change",
                "all" => "every widget",
                "kinds" => "every",
                "look" => "look",
                other => other,
            };
            if !out.is_empty() {
                out.push(' ');
            }
            out += word;
        }
        out
    }
}

/// Settings that got another name. Setups from before, and from the iPhone, still say the old one.
const MOVED: [(&str, &str); 10] = [
    ("chrome.messageText", "chrome.message.text"), ("chrome.messageFill", "chrome.message.fill"), ("chrome.messageFinish", "chrome.message.finish"),
    ("chrome.messageSize", "chrome.message.size"), ("chrome.messageCorners", "chrome.message.corners"), ("chrome.editorText", "chrome.editor.text"),
    ("chrome.editorAccent", "chrome.editor.accent"), ("chrome.editorFill", "chrome.editor.fill"), ("chrome.editorFont", "chrome.editor.font"),
    ("desk.mapFill", "chrome.map.fill"),
];
/// The toys became programs of the terminal.
const TOYS: [(&str, &str); 9] = [("letters", "matrix"), ("pipes", "pipes"), ("bonsai", "bonsai"), ("stars", "stars"), ("fire", "fire"), ("life", "life"), ("fish", "fish"), ("donut", "donut"), ("maze", "maze")];
/// A line of an older setup as today's lines.
pub fn todays_lines(path: &str, value: &str) -> Option<Vec<(String, String)>> {
    if value == "toy" && path.ends_with(".kind") {
        let widget = path.trim_end_matches("kind");
        return Some(vec![(path.into(), "terminal".into()), (format!("{widget}options.terminal.starts"), "matrix".into())]);
    }
    let (widget, name) = path.split_once(".options.toy")?;
    if name.is_empty() {
        let program = TOYS.iter().find(|t| t.0 == value).map_or("matrix", |t| t.1);
        return Some(vec![(format!("{widget}.options.terminal.starts"), program.into())]);
    }
    Some(vec![(format!("{widget}.options.terminal.toy{name}"), value.into())])
}
pub fn todays_name(path: &str) -> &str {
    MOVED.iter().find(|m| m.0 == path).map_or(path, |m| m.1)
}

pub struct Preset {
    pub name: &'static str,
    pub theme: Theme,
    pub back: Backdrop,
}
impl Preset {
    pub fn all() -> Vec<Self> {
        let make = |name: &'static str, text: u32, accent: u32, glass: Color, colors: [u32; 3], kind, font: &str| {
            let ink = Color::hex(text, 1.0);
            let [color, color2, color3] = colors.map(|c| Color::hex(c, 1.0));
            Self {
                name,
                theme: Theme { name: name.into(), text: ink, accent: Color::hex(accent, 1.0), glass, button: ink.with(0.12), icon: ink, titleFont: font.into(), ..Theme::default() },
                back: Backdrop { kind, color, color2, color3, ..Backdrop::default() },
            }
        };
        vec![
            make("night", 0xfaf8f6, 0xf2b59a, WHITE.with(0.05), [0x000000, 0x1f1f22, 0x3a2a24], BackKind::color, "rounded"),
            make("dusk", 0xffffff, 0xffc27a, Color::hex(0x1a1033, 0.2), [0x1b1440, 0x7a3b78, 0xf08a5d], BackKind::aurora, "rounded"),
            make("tide", 0xf2fbff, 0x7fe3e0, Color::hex(0x062330, 0.2), [0x04202f, 0x0c6e8a, 0x35b6a4], BackKind::aurora, "rounded"),
            make("cherry", 0x3b1526, 0xd02f6b, WHITE.with(0.3), [0xffe3ec, 0xffa9c5, 0xffd9b8], BackKind::aurora, "rounded"),
            make("moss", 0xf3f7ea, 0xc8e36d, Color::hex(0x10200f, 0.2), [0x0f1f14, 0x3c6b3a, 0xa7b84f], BackKind::aurora, "serif"),
            make("paper", 0x26221e, 0xa8472c, WHITE.with(0.3), [0xece6da, 0xd9cdb8, 0xf7f2e7], BackKind::gradient, "serif"),
            make("terminal", 0xd8e0d4, 0x8fd46a, Color::hex(0x10140f, 0.85), [0x0b0e0b, 0x141a13, 0x1c261a], BackKind::color, "mono"),
        ]
    }
}
impl Only {
    pub fn fits(self, track: &crate::search::Track) -> bool {
        use crate::search::Source;
        match self {
            Only::everything => true,
            Only::youtube => track.source == Source::YouTube,
            Only::soundcloud => track.source == Source::SoundCloud,
            Only::artists => track.source == Source::SoundCloud && track.by.is_empty(),
            Only::fans => !track.by.is_empty(),
        }
    }
}
impl Uploads {
    pub fn fits(self, track: &crate::search::Track) -> bool {
        track.source == crate::search::Source::YouTube || match self { Uploads::everyone => true, Uploads::artists => track.by.is_empty(), Uploads::fans => !track.by.is_empty() }
    }
}
impl Backdrop {
    /// The same background in the colours of a cover.
    pub fn painted(&self, cover: Option<Color>) -> Self {
        match cover {
            Some(cover) if self.fromCover => Self { color: cover.shade(0.14), color2: cover.shade(0.45), color3: cover.shade(0.85), ..self.clone() },
            _ => self.clone(),
        }
    }
}

