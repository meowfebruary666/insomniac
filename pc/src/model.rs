//! What the user has built. The names of the fields are the names in the config file, and the ones the
//! iPhone app has too are spelled the same, so a setup can be shared between the two.
#![allow(non_snake_case, non_camel_case_types)]
use crate::setting::{Color, Id};
use crate::{choices, settings};
use std::collections::BTreeMap;

const WHITE: Color = Color::hex(0xffffff, 1.0);
const INK: Color = Color::hex(0xfaf8f6, 1.0);
const PEACH: Color = Color::hex(0xf2b59a, 1.0);

choices! {
    /// What a widget or a button is made of.
    pub enum Finish { regular = "liquid glass", clear = "clear glass", solid = "solid colour", none = "nothing" }
    pub enum ButtonShape { circle = "circle", rounded = "rounded", square = "square" }
    pub enum BackKind { color = "one colour", gradient = "gradient", aurora = "moving aurora", cover = "the song's cover", file = "my picture or video" }
    pub enum TouchKind { none = "nothing", paw = "cat paw", note = "music note", heart = "heart", star = "star", ripple = "ripple", own = "my own text or emoji" }
    pub enum CursorKind { normal = "the usual one", cat = "cat", paw = "cat paw", note = "music note", heart = "heart", dot = "dot", own = "my own text or emoji", file = "my own picture" }
    pub enum WidgetKind {
        text = "text", search = "search bar", songs = "song list", player = "mini player", cover = "cover", title = "song title", lyrics = "lyrics",
        controls = "play buttons", button = "one button", seek = "progress", volume = "volume", shelf = "library bar", picture = "picture or video",
        clock = "clock", cat = "cat", panel = "panel or dock", code = "your own code",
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
    }
    pub enum Curve { smooth = "smooth", snappy = "snappy", bouncy = "bouncy", even = "steady", still = "none" }
    pub enum Turn { slide = "slide", fade = "fade", shrink = "shrink", cube = "cube", tilt = "tilt" }
    pub enum Action {
        play = "play or pause", next = "next song", back = "previous song", forward = "skip ahead", rewind = "skip back", louder = "louder", quieter = "quieter",
        mute = "mute", shuffle = "shuffle", repeat = "repeat", like = "like this song", surprise = "play a random liked song", sleep = "stop the music after a while",
        find = "type in the search bar", search = "show search results", liked = "show liked songs", recent = "show recently played", queue = "show up next", emptyQueue = "empty up next",
        page = "go to a page", nextPage = "next page", previousPage = "previous page", home = "go home", overview = "overview", drawer = "open or close a drawer",
        nextWidget = "next widget", previousWidget = "previous widget", zoomIn = "zoom in", zoomOut = "zoom out",
        tiling = "next tiling", theme = "change the theme", desktop = "change the desktop", setup = "switch to a saved setup", widget = "show or hide a widget", undo = "undo",
        message = "show a message", customise = "customise", fullscreen = "full screen", onTop = "keep the window on top", minimise = "minimise", close = "close the app",
    }
    /// Things the mouse does.
    pub enum Touch {
        doubleTap = "double click", tap = "click", hold = "hold", middle = "middle click", wheelUp = "wheel up", wheelDown = "wheel down",
        swipeLeft = "flick left", swipeRight = "flick right", swipeUp = "flick up", swipeDown = "flick down",
        topLeft = "mouse in the top left corner", topRight = "mouse in the top right corner", bottomLeft = "mouse in the bottom left corner", bottomRight = "mouse in the bottom right corner",
    }
    pub enum Moment {
        starts = "a new song starts", opens = "the app opens", plays = "music plays", pauses = "music stops", youtube = "a YouTube song starts",
        soundcloud = "a SoundCloud song starts", clock = "the clock says", focus = "you come back to the window", away = "you leave the window",
    }
    pub enum ModuleKind {
        button = "button", song = "song title", artist = "artist", cover = "cover", lyric = "line being sung", played = "time played", left = "time left", progress = "progress line",
        volume = "volume", pages = "page switcher", clock = "clock", date = "date", text = "text", window = "window buttons", gap = "empty space that stretches",
    }
    pub enum Tap { from = "play it and the rest of the list", only = "play only this song", add = "add it to up next" }
    pub enum Frame { own = "insomniac's own bar", system = "the bar Windows draws", none = "no bar at all" }
    pub enum Side { right = "on the right", left = "on the left", hidden = "hidden" }
    pub enum BarButtons { symbols = "symbols", dots = "dots" }
    pub enum Behind { none = "clear", blur = "blurred", mica = "tinted by the wallpaper" }
}

settings! {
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
    }
    pub struct BarLook {
        fill: Option<Color> = None, "filled part";
        track: Option<Color> = None, "empty part";
        knob: Option<Color> = None, "knob";
        thickness: f64 = 5.0, "bar thickness" in 1.0..40.0;
        knobSize: f64 = 14.0, "knob size" in 0.0..50.0;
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
    }
    /// The parts of the app that are not widgets.
    pub struct Chrome {
        plus: bool = true, "show the plus button";
        plusInBar: bool = true, "plus sits in the bar on top";
        plusX: f64 = 0.975, "plus, left to right" in 0.0..1.0;
        plusY: f64 = 0.035, "plus, top to bottom" in 0.0..1.0;
        plusLook: ButtonLook = ButtonLook::default();
        dots: bool = true, "show the page dots";
        dotOn: Option<Color> = None, "this page's dot";
        dotOff: Option<Color> = None, "other dots";
        dotSize: f64 = 7.0, "dot size" in 3.0..40.0;
        dotsY: f64 = 0.985, "dots, top to bottom" in 0.0..1.0;
        messageText: Option<Color> = None, "message text";
        messageFill: Option<Color> = None, "message colour";
        messageFinish: Finish = Finish::regular, "messages are made of";
        messageAtBottom: bool = true, "messages at the bottom";
        messageSize: f64 = 15.0, "message size" in 9.0..40.0;
        messageCorners: f64 = 22.0, "message corners" in 0.0..60.0;
        editorText: Option<Color> = None, "editor text";
        editorAccent: Option<Color> = None, "editor accent";
        editorFill: Option<Color> = None, "editor colour";
        editorFont: String = "rounded".into(), "editor font";
        editorWidth: f64 = 360.0, "editor width" in 280.0..800.0;
        editorLeft: bool = false, "editor on the left";
        gridColor: Option<Color> = None, "grid colour";
        scrollbar: Option<Color> = None, "scrollbar colour";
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
        css: String = String::new(), "your own CSS";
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
        steps: Vec<Step> = vec![];
        extra: bool = false;
    }
    /// When this happens, do that.
    pub struct Rule {
        on: bool = true, "on";
        when: Moment = Moment::starts, "when";
        hour: f64 = 22.0, "hour" in 0.0..23.0;
        minute: f64 = 0.0, "minute" in 0.0..59.0;
        steps: Vec<Step> = vec![];
    }
    /// One piece of a panel.
    pub struct Module {
        kind: ModuleKind = ModuleKind::button, "piece";
        text: String = "text".into(), "text";
        width: f64 = 120.0, "width" in 20.0..800.0;
        steps: Vec<Step> = vec![];
        look: TextLook = TextLook::default();
        button: ButtonLook = ButtonLook::default();
    }
    pub struct Options {
        text: String = "write something".into(), "text";
        align: Align = Align::leading, "text sits";
        file: Option<String> = None, "file";
        fill: bool = true, "fill the whole frame";
        oneLine: bool = false, "only the line being sung";
        list: Option<Library> = None, "shows";
        steps: Vec<Step> = vec![];
        modules: Vec<Module> = vec![];
        moduleGap: f64 = 10.0, "space between pieces" in 0.0..60.0;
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
        day24: bool = true, "24 hours";
        seconds: bool = false, "seconds";
        date: bool = true, "date";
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
        mapFill: Option<Color> = None, "map colour";
        mapWidgets: Option<Color> = None, "widgets on the map";
        mapView: Option<Color> = None, "what you see, on the map";
        tidied: bool = false;
        drawerDim: f64 = 0.45, "darken behind drawers" in 0.0..1.0;
        snap: f64 = 8.0, "snap to every" in 1.0..80.0;
        grid: f64 = 24.0, "grid dots every" in 8.0..120.0;
        video: f64 = 280.0, "floating video size" in 200.0..900.0;
        videoX: f64 = 0.98, "floating video, left to right" in 0.0..1.0;
        videoY: f64 = 0.96, "floating video, top to bottom" in 0.0..1.0;
    }
    pub struct Motion {
        curve: Curve = Curve::smooth, "movement";
        speed: f64 = 1.0, "speed" in 0.2..4.0;
        pages: Turn = Turn::slide, "pages turn";
        press: f64 = 0.92, "buttons sink to" in 0.5..1.0;
        hover: f64 = 1.05, "buttons grow under the mouse" in 1.0..1.6;
        /// Wobbly windows, for dragging widgets around.
        wobble: f64 = 0.0, "wobbly widgets" in 0.0..3.0;
    }
    pub struct Habits {
        tap: Tap = Tap::from, "clicking a song";
        youtube: bool = true, "search YouTube Music";
        soundcloud: bool = true, "search SoundCloud";
        otherUploads: bool = true, "try the artist's other uploads";
        skipBroken: bool = true, "skip songs that do not play";
        goOn: bool = true, "go on to the next song";
        restartAfter: f64 = 3.0, "previous restarts after (seconds)" in 0.0..60.0;
        remember: f64 = 50.0, "recent songs to remember" in 1.0..500.0;
        messages: bool = true, "show messages";
        messageSeconds: f64 = 4.0, "messages stay (seconds)" in 1.0..30.0;
    }
    pub struct Layout {
        theme: Theme = Theme::default();
        back: Backdrop = Backdrop::default();
        window: WindowLook = WindowLook::default();
        cursor: Cursor = Cursor::default();
        touch: TouchEffect = TouchEffect::default();
        chrome: Chrome = Chrome::default();
        desk: Desk = Desk::default();
        motion: Motion = Motion::default();
        habits: Habits = Habits::default();
        keys: Vec<Key> = vec![];
        binds: Vec<Bind> = vec![];
        rules: Vec<Rule> = vec![];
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
        if matches!(self, search | songs | player | shelf | panel) { None } else { Some(Finish::none) }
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
            WidgetKind::songs => vec![HEART, piece("add", "add to up next", "list-plus"), piece("remove", "remove", "x")],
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
            songs => &["list", "showArt", "showFilter", "rowSize", "rowGap", "rowCorners", "artRadius", "highlight"],
            player => &["showArt", "artRadius", "showBar", "showVolume"],
            cover => &["spin"],
            title => &["align"],
            lyrics => &["oneLine", "align"],
            shelf => &["showLabels", "highlight", "rowCorners"],
            text => &["text", "align"],
            picture => &["file", "fill"],
            clock => &["align", "day24", "seconds", "date"],
            cat => &["fur", "catLines"],
            panel => &["moduleGap"],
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
            desktop => "monitor",
            setup => "bookmark",
            widget => "eye",
            undo => "undo-2",
            message => "message-circle",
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
            forward | rewind | sleep | louder | quieter => &["amount"],
            theme | desktop | setup | message => &["name"],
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
impl Backdrop {
    /// The same background in the colours of a cover.
    pub fn painted(&self, cover: Option<Color>) -> Self {
        match cover {
            Some(cover) if self.fromCover => Self { color: cover.shade(0.14), color2: cover.shade(0.45), color3: cover.shade(0.85), ..self.clone() },
            _ => self.clone(),
        }
    }
}

