//! Ricing: colour schemes that recolour everything, and whole looks put on with one click.
use crate::desk::{DESKTOPS, Size};
use crate::model::*;
use crate::setting::{self, Change, Color, Value};
use std::sync::LazyLock;

pub type Colors = [Color; 16];
pub struct Scheme {
    pub name: &'static str,
    pub colors: Colors,
}
/// From https://github.com/tinted-theming/schemes, and at the end some of insomniac's own.
pub static SCHEMES: LazyLock<Vec<Scheme>> = LazyLock::new(|| {
    const OWN: &str = "\
panelki\t12151c 1b202a 262d3a 566072 98a1af d8d6cf e8e4da f6f1e4 c05f45 e09a4a f2c46d 7d9a78 6f9ca3 7f9cc0 9a88a8 7a5c48
podyezd\t1d2c28 294039 38564c 7d978d b4c1b3 ece6d3 f4efe0 fffaf0 c0583f d08a45 dfbb62 8fb37a 8cc4b5 7fa3b8 a98da5 7d5a3c
kovyor\t240a0d 38110f 531c1c 9a5a50 cfa88b f1dfc3 f8ebd5 fff6e6 d3473c dd8038 e6b65e 8aa565 65a39d 6d8fc4 b0688a 7a4630
elektronika\t050a09 0c1513 14211e 3f625a 74a99d 9af0d8 b9ffe9 e4fff7 ff6a4d ffae4d f3e37a 6dffb0 52f2d0 5cc8ff a49bff c98a5a
kosmos\t0b0f2c 151a42 212860 6068a4 a3a8cf f2e6d0 f8efdd fff8ea ec5a4d f2945a f5c86a 8accab 70d0d2 829df5 bf8ee8 a06c5a
plakat\tefe3c8 e4d4b2 d2be94 85765a 564c3d 1d1a17 120f0d 000000 c8281e c2501a a8700f 55702f 2f6e6c 2f4f7f 6b3f63 7a4a2a
";
    let read = |line: &'static str| {
        let (name, colors) = line.split_once('\t')?;
        let colors: Vec<Color> = colors.split(' ').filter_map(|c| Color::parse(&format!("#{c}"))).collect();
        Some(Scheme { name, colors: colors.try_into().ok()? })
    };
    OWN.lines().chain(include_str!("../assets/schemes.txt").lines()).filter_map(read).collect()
});
pub fn scheme(name: &str) -> Option<&'static Scheme> {
    SCHEMES.iter().find(|s| s.name == name)
}

impl Palette {
    pub fn colors(&self) -> Colors {
        let p = self;
        [p.back, p.raised, p.chosen, p.faded, p.soft, p.text, p.light, p.bright, p.red, p.orange, p.yellow, p.green, p.teal, p.blue, p.purple, p.brown]
    }
    pub fn named(name: &str, c: &Colors) -> Self {
        Self { name: name.into(), back: c[0], raised: c[1], chosen: c[2], faded: c[3], soft: c[4], text: c[5], light: c[6], bright: c[7], red: c[8], orange: c[9], yellow: c[10], green: c[11], teal: c[12], blue: c[13], purple: c[14], brown: c[15], ..Self::default() }
    }
}
/// What a colour is called in a rice, like `@yellow`.
pub const NAMES: [&str; 16] = ["back", "raised", "chosen", "faded", "soft", "text", "light", "bright", "red", "orange", "yellow", "green", "teal", "blue", "purple", "brown"];

/// Every colour anywhere in the setup that came from the old palette becomes the new one, and keeps how solid it was.
pub fn recolour(layout: &mut Layout, from: &Colors, to: &Colors) {
    let changes: Vec<(String, Color)> = setting::entries(&*layout)
        .into_iter()
        .filter(|e| e.section != "palette")
        .filter_map(|e| {
            let Value::Color(Some(now)) = e.value else { return None };
            let at = from.iter().position(|c| c.solid() == now.solid())?;
            (from[at] != to[at]).then(|| (e.path(), to[at].with(now.a)))
        })
        .collect();
    for (path, color) in changes {
        _ = setting::change(layout, &path, &Change::Set(&color.to_string()));
    }
}
/// Puts a scheme on the whole app, the editor and menus included.
pub fn paint(layout: &mut Layout, name: &str, new: &Colors) {
    let old = layout.palette.colors();
    let slot = (8..16).find(|n| old[*n].solid() == layout.theme.accent.solid());
    recolour(layout, &old, new);
    let how = layout.palette.clone();
    layout.palette = Palette { maker: how.maker, strength: how.strength, darkness: how.darkness, turned: how.turned, ..Palette::named(name, new) };
    let (theme, back, chrome) = (&mut layout.theme, &mut layout.back, &mut layout.chrome);
    // Something close to the background would not be seen on it.
    let clear = |c: Color| (c.luminance() - new[0].luminance()).abs() > 0.12;
    theme.accent = slot.map(|n| new[n]).filter(|c| clear(*c)).or([13, 14, 12, 8, 9, 5].map(|n| new[n]).into_iter().find(|c| clear(*c))).unwrap_or(new[5]);
    (theme.text, theme.icon, theme.button, theme.glass) = (new[5], new[5], new[2].with(theme.button.a.max(0.6)), new[1].with(theme.glass.a.max(0.72)));
    theme.accentFromCover = false;
    (back.color, back.color2, back.color3) = (new[0], new[2], theme.accent);
    for page in layout.pages.iter_mut().filter_map(|p| p.back.as_mut()) {
        (page.color, page.color2, page.color3) = (new[0], new[2], theme.accent);
    }
    for (part, fill, solid) in [(&mut chrome.editor, 0, 0.98), (&mut chrome.menu, 0, 0.98), (&mut chrome.message, 1, 0.95)] {
        (part.fill, part.text, part.accent) = (Some(new[fill].with(solid)), Some(new[5]), None);
    }
}
/// The older themes have no scheme, so what a scheme painted goes back to how it was.
pub fn unpaint(layout: &mut Layout) {
    let old = layout.palette.colors();
    let mine = |c: Option<Color>| c.filter(|c| !old.iter().any(|o| o.solid() == c.solid()));
    for part in [&mut layout.chrome.editor, &mut layout.chrome.menu, &mut layout.chrome.message] {
        (part.fill, part.text) = (mine(part.fill), mine(part.text));
    }
    layout.palette = Palette::default();
}

/// Sixteen colours that go with one, the way pywal and matugen make them from a wallpaper.
pub fn from_color(color: Color, light: bool, how: &Palette) -> Colors {
    let (hue, much, _) = parts(color);
    let hue = hue + how.turned;
    let much = much.clamp(0.0, 1.0);
    let strong = how.strength.max(0.0);
    // How strong the background, the text and the bright colours are, and how far those lean towards the picture.
    let (back, bright_much, lean) = match how.maker {
        Maker::calm => (1.0, 0.32 + much * 0.38, 0.22),
        Maker::vivid => (1.5, 0.75 + much * 0.25, 0.1),
        Maker::pastel => (0.7, 0.45 + much * 0.2, 0.3),
        Maker::grey => (0.15, 0.08 + much * 0.14, 0.3),
        Maker::opposite => (1.0, 0.45 + much * 0.35, 0.0),
        Maker::neighbours => (1.1, 0.4 + much * 0.4, 0.86),
        Maker::rainbow => (0.8, 0.7 + much * 0.2, 0.0),
        Maker::ink => (0.0, 0.5 + much * 0.4, 1.0),
    };
    let ground = |lightness: f64, part: f64| {
        let lightness = if lightness < 0.5 { (lightness * how.darkness.max(0.0)).min(0.45) } else { lightness };
        from_parts(hue, (much * part * back * strong).min(1.0), if light { 1.0 - lightness } else { lightness })
    };
    let (dark, pale) = match how.maker { Maker::pastel => (0.5, 0.82), Maker::vivid => (0.42, 0.62), _ => (0.4, 0.7) };
    let bright = |own: f64| {
        // Leans towards the picture, and stays the colour it is called.
        let away = (hue - own + 540.0).rem_euclid(360.0) - 180.0;
        from_parts(own + away * lean, (bright_much * strong).min(1.0), if light { dark } else { pale })
    };
    let mut out = [ground(0.075, 0.42), ground(0.125, 0.4), ground(0.19, 0.38), ground(0.42, 0.26), ground(0.66, 0.22), ground(0.88, 0.3), ground(0.93, 0.3), ground(0.97, 0.3), bright(4.0), bright(26.0), bright(46.0), bright(110.0), bright(175.0), bright(215.0), bright(280.0), bright(20.0)];
    let first = |hue: f64| from_parts(hue, (much.max(0.25) * strong * if how.maker == Maker::grey { 0.3 } else { 1.0 }).min(1.0), if light { dark - 0.02 } else { pale });
    out[13] = first(hue);
    if how.maker == Maker::opposite { (out[9], out[14]) = (first(hue + 180.0), first(hue + 150.0)) }
    out[15] = from_parts(20.0, 0.25, 0.42);
    out
}
fn parts(c: Color) -> (f64, f64, f64) {
    let (most, least) = (c.r.max(c.g).max(c.b), c.r.min(c.g).min(c.b));
    let (range, light) = (most - least, (most + least) / 2.0);
    if range < 1e-6 {
        return (0.0, 0.0, light);
    }
    let hue = if most == c.r { ((c.g - c.b) / range).rem_euclid(6.0) } else if most == c.g { (c.b - c.r) / range + 2.0 } else { (c.r - c.g) / range + 4.0 };
    (hue * 60.0, range / (1.0 - (2.0 * light - 1.0).abs()), light)
}
fn from_parts(hue: f64, much: f64, light: f64) -> Color {
    let part = |n: f64| {
        let k = (n + hue / 30.0).rem_euclid(12.0);
        light - much * light.min(1.0 - light) * (k - 3.0).min(9.0 - k).clamp(-1.0, 1.0)
    };
    // Rounded to what can be written down, or it would not be found again.
    Color::parse(&Color::new(part(0.0), part(8.0), part(4.0), 1.0).solid()).unwrap_or_default()
}
/// Reads a base16 file, a list of sixteen colours, or a terminal's colour lines.
pub fn read_scheme(text: &str) -> Option<(String, Colors)> {
    let name = text.lines().find_map(|l| l.trim().strip_prefix("name:").or(l.trim().strip_prefix("scheme:"))).map(|n| n.trim().trim_matches(['"', '\'']).to_lowercase()).filter(|n| !n.is_empty()).unwrap_or("my own".into());
    let hex = |text: &str| Some(text.trim_matches(|c: char| !c.is_ascii_hexdigit())).filter(|t| t.len() == 6).and_then(|t| Color::parse(&format!("#{t}")));
    let named: Vec<Color> = (0..16)
        .filter_map(|n| {
            let key = format!("base{n:02x}");
            text.lines().find_map(|l| { let (k, v) = l.split_once(':').or(l.split_once('='))?; (k.trim().to_lowercase() == key).then(|| v.split('#').next_back().and_then(|v| hex(v.split_whitespace().next()?)).or_else(|| hex(v.split_whitespace().next()?)))? })
        })
        .collect();
    let all = if named.len() == 16 { named } else { text.split(|c: char| c.is_whitespace() || matches!(c, ',' | ';' | '"' | '\'')).filter_map(hex).collect() };
    Some((name, all.get(..16)?.try_into().ok()?))
}

// MARK: Rices

pub struct Rice {
    pub name: &'static str,
    pub about: &'static str,
    pub scheme: &'static str,
    /// How it moves and tiles.
    desk: &'static str,
    /// The same words as the config, with the scheme's colours by name.
    conf: &'static str,
    /// Side, thickness, corners, and what is on it.
    bars: &'static [(&'static str, f64, f64, &'static str)],
    /// What its fetch page draws.
    pub art: &'static str,
    pub soviet: bool,
}

const BLOCK_ART: &str = r"      _|_          |
 ____|___|________/|\_____
|[] [] [#] [] [] [#] [] []|
|[] [#] [] [] [] [] [#] []|
|[] [] [] [#] [#] [] [] []|
|[#] [] [] [] [] [] [] [#]|
|[] [] [#] [] [] [#] [] []|
|[] [] []  ____  [] [#] []|
|[] [#] [] |  |  [] [] [] |
|__________|__|___________|
  *    .   .    *     .   *";
pub const CAT_ART: &str = r"    /\_____/\
   /  o   o  \
  ( ==  ^  == )
   )         (
  (           )
 ( (  )   (  ) )
(__(__)___(__)__)";
const ROCKET_ART: &str = r"        /\
       /  \
      | () |      .
      |    |  *
      | () |
     /|    |\    .
    / |    | \
   /__|____|__\
      /_\/_\
       )  (    *
  .    (  )
        )(";
const ARCH_ART: &str = r"       /\
      /  \
     /    \
    /      \
   /   ,,   \
  /   |  |   \
 /_-''    ''-_\";
const TV_ART: &str = r"      \       /
       \     /
  ______\___/______
 |  ___________  o |
 | |           | o |
 | |  ~  ~  ~  | = |
 | |    ~  ~   | = |
 | |___________| = |
 |_________________|
    /           \";

macro_rules! rice {
    ($name:literal, $about:literal, $scheme:literal, $desk:literal, $soviet:literal, $art:expr, [$($bar:expr),*], $conf:literal) => {
        Rice { name: $name, about: $about, scheme: $scheme, desk: $desk, conf: $conf, bars: &[$($bar),*], art: $art, soviet: $soviet }
    };
}
pub const RICES: [Rice; 21] = [
    rice!("panelki", "Panel blocks at night, snow, and somebody still awake", "panelki", "pages", true, BLOCK_ART,
        [("top", 38.0, 4.0, "groups|pages gap bars 'спят усталые игрушки' bars gap clock customise")],
        "[theme]\nbehindText = solid\naccent = @yellow\nmaterial = solid\nglass = @back:0.78\nradius = 3\nframeTop = name\nframeText = @yellow\nborder = @faded:0.55\nborderWidth = 1\nborderHover = @yellow\nbuttonMaterial = none\nbuttonShape = square\ntitleFont = oswald\nbodyFont = jetbrains\n[back]\nkind = scene\nscene = blocks\ncolor = @back\ncolor2 = @faded\ncolor3 = @yellow\nlights = 0.24\nseed = 7\n[effects]\nsnow = 0.5\ngrain = 0.25\nvignette = 0.45\n[window]\ntitle = \"девятый этаж\"\ntitleFont = oswald\n[chrome.editor]\ncorners = 4\nfont = jetbrains\n[chrome.menu]\ncorners = 3\n[chrome.message]\ncorners = 3"),
    rice!("podyezd", "The stairwell: whitewash above, green oil paint below", "podyezd", "pages", true, TV_ART,
        [("bottom", 44.0, 2.0, "none|pages gap 'не хлопать дверью' gap bars clock customise")],
        "[theme]\nbehindText = solid\naccent = @yellow\nmaterial = solid\nglass = @raised:0.9\nradius = 2\nframeTop = bar\nframeFill = @chosen\nframeText = @light\nborder = @back\nborderWidth = 2\nbuttonMaterial = solid\nbuttonShape = rounded\nshadow = #00000080\nshadowSize = 10\ntitleFont = russo\nbodyFont = oswald\n[back]\nkind = scene\nscene = stairwell\ncolor = @back\ncolor2 = #4f8574\ncolor3 = #cfc9b6\nseed = 3\n[effects]\ngrain = 0.35\nvignette = 0.5\nflicker = 0.35\n[window]\ntitle = \"подъезд №3\"\ntitleFont = russo\nfill = @back\n[chrome.editor]\ncorners = 2\nfont = oswald\n[chrome.menu]\ncorners = 2\n[chrome.message]\ncorners = 2"),
    rice!("kovyor", "Grandma's carpet on the wall", "kovyor", "pages", true, CAT_ART,
        [("top", 42.0, 8.0, "none|pages gap lyric gap bars clock customise")],
        "[theme]\nbehindText = solid\naccent = @yellow\nmaterial = solid\nglass = @back:0.86\nradius = 8\nborder = @yellow\nborder2 = @red\nborderWidth = 3\nbuttonMaterial = solid\nshadow = #000000a0\nshadowSize = 20\ntitleFont = serif\nbodyFont = serif\n[back]\nkind = scene\nscene = carpet\ncolor = #7a1a1c\ncolor2 = #1f2747\ncolor3 = @text\nseed = 5\ndim = 0.18\n[effects]\nvignette = 0.4\n[window]\ntitle = \"у бабушки\"\ntitleFont = serif\n[chrome.editor]\nborder = @yellow\ncorners = 8\nfont = serif"),
    rice!("elektronika", "A green glowing display from an old clock radio", "elektronika", "one", true, TV_ART,
        [("top", 44.0, 6.0, "none|clock gap song artist gap played bars volume")],
        "[theme]\naccent = @teal\nmaterial = solid\nglass = @back:0.92\nradius = 6\nframeTop = name\nframeText = @soft\nborder = @teal:0.4\nborderWidth = 1\nborderHover = @teal\nbuttonMaterial = none\nbuttonShape = square\ntitleFont = segments\nbodyFont = jetbrains\n[back]\nkind = color\ncolor = #020504\n[effects]\nscanlines = 0.45\nvignette = 0.55\nflicker = 0.25\ncss = \".words, .symbol { filter: drop-shadow(0 0 5px color-mix(in srgb, var(--accent) 70%, transparent)); }\"\n[window]\ntitle = \"электроника 24-71\"\ntitleFont = russo\n[chrome.editor]\ncorners = 6\nfont = jetbrains"),
    rice!("kosmos", "The space age as it was promised", "kosmos", "pages", true, ROCKET_ART,
        [("top", 40.0, 20.0, "groups|pages gap lyric gap bars clock customise")],
        "[theme]\naccent = @red\nmaterial = regular\nglass = @back:0.45\nfrost = 10\nradius = 20\nborder = @text:0.3\nborderWidth = 1.5\nborderHover = @red\ntitleFont = russo\nbodyFont = oswald\n[back]\nkind = scene\nscene = space\ncolor = @back\ncolor2 = #7a3560\ncolor3 = @red\nseed = 12\n[effects]\ngrain = 0.2\n[window]\ntitle = \"поехали!\"\ntitleFont = russo\n[chrome.editor]\ncorners = 20"),
    rice!("plakat", "A poster: red, cream and black, all of it leaning forward", "plakat", "one", true, ROCKET_ART,
        [("left", 60.0, 0.0, "none|pages gap back play next gap bars customise")],
        "[theme]\nbehindText = solid\naccent = @red\nmaterial = solid\nglass = @back\nradius = 0\nframeTop = bar\nframeFill = @text\nframeText = @back\nborder = @text\nborderWidth = 4\nbuttonMaterial = solid\nbuttonShape = square\nshadow = #1d1a17ff\nshadowSize = 0\ntitleFont = oswald\nbodyFont = oswald\n[back]\nkind = scene\nscene = poster\ncolor = @back\ncolor2 = @red\ncolor3 = @text\nseed = 4\n[effects]\ngrain = 0.3\ncss = \".words { text-transform: uppercase; } .lyrics .words { font-weight: 800; }\"\n[window]\ntitle = \"СЛУШАЙ ГРОМЧЕ\"\ntitleFont = oswald\nfill = @red\ntitleColor = @back\ncorners = 0\n[chrome.editor]\ncorners = 0\nborder = @text\nborderWidth = 3\nfont = oswald\n[chrome.menu]\ncorners = 0\n[chrome.message]\ncorners = 0"),
    rice!("doomer", "Rain, an old tape and a walk home at four in the morning", "black metal", "tiles", true, BLOCK_ART,
        [("bottom", 40.0, 0.0, "none|pages gap lyric gap bars clock customise")],
        "[theme]\nbehindText = solid\naccent = #a9b8c4\nmaterial = solid\nglass = #0b0d10e0\nradius = 0\nborder = #a9b8c433\nborderWidth = 1\nborderHover = #d8453c\nothers = 0.8\nbuttonMaterial = none\nbuttonShape = square\ntitleFont = russo\nbodyFont = jetbrains\n[back]\nkind = scene\nscene = blocks\ncolor = #0d1116\ncolor2 = #46535e\ncolor3 = #e0a24a\nlights = 0.07\nseed = 23\n[effects]\nrain = 0.6\ngrain = 0.4\nscanlines = 0.35\nvignette = 0.6\nflicker = 0.2\n[window]\ntitle = \"04:07\"\ntitleFont = segments\nfill = #0b0d10\n[motion]\npages = fade\n[motion.widgets.1]\nplay = focus\n[chrome.editor]\ncorners = 0\nfont = jetbrains"),
    rice!("red orbit", "Solarized, stars and one red planet", "solarized dark", "strip", true, ROCKET_ART,
        [("top", 40.0, 6.0, "pieces|pages gap 'всё выше и выше' bars gap volume clock customise")],
        "[theme]\naccent = @red\nmaterial = solid\nglass = @back:0.88\nradius = 6\nborder = @red\nborder2 = @yellow\nborderWidth = 2\nborderHover = @teal\nbuttonMaterial = none\nbuttonShape = rounded\ntitleFont = russo\nbodyFont = jetbrains\n[back]\nkind = scene\nscene = space\ncolor = #001a22\ncolor2 = #0a4450\ncolor3 = @red\nseed = 41\n[effects]\nvignette = 0.4\ngrain = 0.15\n[window]\ntitle = \"СОЮЗ\"\ntitleFont = russo\n[motion.widgets.1]\nplay = rise\n[chrome.editor]\ncorners = 6\nfont = jetbrains"),
    rice!("morning shift", "A pale winter morning, everybody already at work", "solarized light", "pages", true, BLOCK_ART,
        [("top", 38.0, 3.0, "groups|pages gap 'доброе утро' gap bars clock customise")],
        "[theme]\ntext = #33383d\nicon = #33383d\nbehindText = solid\naccent = #b8452f\nmaterial = solid\nglass = #f1ece0ee\nradius = 3\nframeTop = bar\nframeFill = #5d8a86\nframeText = #f7f3e8\nborder = #33383d66\nborderWidth = 1\nbuttonMaterial = none\nbuttonShape = square\nshadow = #33383d55\nshadowSize = 14\ntitleFont = oswald\nbodyFont = oswald\n[back]\nkind = scene\nscene = blocks\ncolor = #8fa3ad\ncolor2 = #e3d9c8\ncolor3 = #ffe2a0\nlights = 0.12\nseed = 11\n[effects]\nsnow = 0.35\ngrain = 0.2\n[window]\ntitle = \"первая смена\"\ntitleFont = oswald\nfill = #5d8a86\ntitleColor = #f7f3e8\n[motion.widgets.1]\nplay = drop\n[chrome.editor]\ncorners = 3\nfont = oswald"),
    rice!("mocha", "Catppuccin on Hyprland: islands, gaps and a border that turns", "catppuccin mocha", "tiles", false, CAT_ART,
        [("top", 40.0, 14.0, "groups|overview pages gap song bars gap volume clock customise")],
        "[theme]\naccent = @purple\nmaterial = regular\nglass = @back:0.72\nfrost = 18\nlens = 0\nshine = 0\nradius = 14\nborder = @purple\nborder2 = @blue\nborderWidth = 2\nborderSpin = 9\nothers = 0.94\nbuttonShape = rounded\nbuttonMaterial = none\ntitleFont = rounded\nbodyFont = jetbrains\n[back]\nkind = aurora\ncolor = @back\ncolor2 = @chosen\ncolor3 = @purple\ndim = 0.35\n[motion]\nstagger = 0.05\n[motion.widgets.1]\nplay = pop\n[motion.menu.1]\nplay = pop\n[chrome.editor]\ncorners = 14\nfont = jetbrains"),
    rice!("gruvbox", "Gruvbox on dwm: square, warm, straight to the point", "gruvbox dark medium", "one", false, ARCH_ART,
        [("top", 30.0, 0.0, "none|pages lyric gap song artist gap cpu memory volume clock")],
        "[theme]\naccent = @orange\nmaterial = solid\nglass = @back\nradius = 0\nborder = @chosen\nborderWidth = 2\nborderHover = @orange\nbuttonMaterial = none\nbuttonShape = square\ntitleFont = jetbrains\nbodyFont = jetbrains\n[back]\nkind = color\ncolor = @raised\n[window]\nfill = @back\ncorners = 0\ntitleFont = jetbrains\n[motion]\npages = none\ncurve = still\n[chrome.editor]\ncorners = 0\nborder = @orange\nborderWidth = 2\nfont = jetbrains\n[chrome.menu]\ncorners = 0\nborder = @orange\n[chrome.message]\ncorners = 0"),
    rice!("nord", "Nord with a lot of air and a dock", "nord", "bar", false, ARCH_ART,
        [("top", 36.0, 18.0, "pieces|pages gap clock gap volume"), ("bottom", 60.0, 18.0, "none|search liked recent queue gap back play next gap song like")],
        "[theme]\naccent = @teal\nmaterial = solid\nglass = @raised:0.94\nradius = 12\nbuttonMaterial = none\nshadow = #00000066\nshadowSize = 22\ntitleFont = system\nbodyFont = system\n[back]\nkind = gradient\nangle = 160\ncolor = @back\ncolor2 = @faded\ncolor3 = #5e81ac\n[chrome.editor]\ncorners = 12"),
    rice!("tokyo night", "Neon borders that glow on the one you point at", "tokyo night dark", "tiles", false, CAT_ART,
        [("top", 38.0, 10.0, "pieces|overview pages gap lyric gap cpu memory volume clock")],
        "[theme]\naccent = @blue\nmaterial = solid\nglass = @back:0.9\nradius = 10\nborder = @blue:0.35\nborderWidth = 2\nborderHover = @red\nothers = 0.8\nbuttonMaterial = none\nshadow = #7aa2f755\nshadowSize = 26\ntitleFont = jetbrains\nbodyFont = jetbrains\n[back]\nkind = aurora\ncolor = #0b0c14\ncolor2 = @purple\ncolor3 = @blue\ndim = 0.45\n[effects]\nrain = 0.35\n[chrome.editor]\ncorners = 10\nfont = jetbrains"),
    rice!("rose pine", "Rosé Pine on niri: columns on a strip, soft and slow", "rose pine", "strip", false, CAT_ART,
        [("left", 52.0, 26.0, "none|pages gap back play next gap bars customise")],
        "[theme]\naccent = @purple\nmaterial = regular\nglass = @raised:0.7\nlens = 0\nshine = 0.1\nradius = 22\nborder = @teal:0.4\nborderWidth = 1.5\nborderHover = @teal\ntitleFont = serif\nbodyFont = system\n[back]\nkind = aurora\ncolor = @back\ncolor2 = @blue\ncolor3 = @orange\ndim = 0.3\nspeed = 0.4\n[motion]\ncurve = smooth\nstagger = 0.08\n[motion.widgets.1]\nplay = focus\n[chrome.editor]\ncorners = 22"),
    rice!("everforest", "Everforest: a quiet green room", "everforest", "pages", false, CAT_ART,
        [("bottom", 52.0, 16.0, "groups|pages gap lyric gap bars clock")],
        "[theme]\naccent = @green\nmaterial = solid\nglass = @back:0.93\nradius = 16\nborder = @chosen\nborderWidth = 1.5\nborderHover = @green\nbuttonMaterial = none\ntitleFont = rounded\nbodyFont = rounded\n[back]\nkind = gradient\nangle = 200\ncolor = @chosen\ncolor2 = @back\ncolor3 = #4d6150\n[effects]\nvignette = 0.35\ngrain = 0.15\n[chrome.editor]\ncorners = 16"),
    rice!("dracula", "Dracula, with bats' colours and big corners", "dracula", "tiles", false, CAT_ART,
        [("bottom", 54.0, 27.0, "groups|pages gap back play next bars gap clock volume")],
        "[theme]\naccent = @purple\nmaterial = solid\nglass = @back:0.94\nradius = 24\nborder = @purple\nborder2 = @red\nborderWidth = 2.5\nborderSpin = 5\nbuttonMaterial = none\ntitleFont = rounded\nbodyFont = jetbrains\n[back]\nkind = gradient\nangle = 140\ncolor = #191a21\ncolor2 = #44475a\ncolor3 = #6d4a8a\n[motion.widgets.1]\nplay = zoom\n[chrome.editor]\ncorners = 24"),
    rice!("just black", "Nothing but black, white and one thin line", "black metal", "one", false, ARCH_ART,
        [("top", 28.0, 0.0, "none|pages gap song gap clock")],
        "[theme]\naccent = @text\nicon = @text\nmaterial = solid\nglass = #000000\nradius = 0\nframeTop = name\nframeText = @soft\nborder = #2c2c2c\nborderWidth = 1\nborderHover = #ffffff\nothers = 0.62\nbuttonMaterial = none\nbuttonShape = square\ntitleFont = jetbrains\nbodyFont = jetbrains\n[back]\nkind = color\ncolor = #000000\n[window]\ncorners = 0\ntitle = \"~\"\ntitleFont = jetbrains\n[motion]\npages = none\n[chrome.editor]\ncorners = 0\nborder = #2c2c2c\nborderWidth = 1\nfont = jetbrains\n[chrome.menu]\ncorners = 0\n[chrome.message]\ncorners = 0"),
    rice!("old terminal", "Amber letters behind curved glass", "embers", "one", false, TV_ART,
        [("bottom", 30.0, 0.0, "none|text:'$ insomniac play' song gap played bars pages")],
        "[theme]\ntext = #ffb454\nicon = #ffb454\naccent = #ffcf87\nmaterial = none\nglass = #1a0f0200\nradius = 0\nframeTop = name\nframeText = #ffb454\nborder = #ffb45466\nborderWidth = 1\nborderHover = #ffb454\nbutton = #ffb45422\nbuttonMaterial = none\nbuttonShape = square\ntitleFont = jetbrains\nbodyFont = jetbrains\n[back]\nkind = gradient\nangle = 90\ncolor = #120a02\ncolor2 = #1c1004\ncolor3 = #0c0601\n[effects]\nscanlines = 0.7\nflicker = 0.5\nvignette = 0.8\ngrain = 0.2\ncss = \".words { text-shadow: 0 0 7px #ff9a2faa; }\"\n[window]\ncorners = 26\ntitle = \"tty1\"\ntitleFont = jetbrains\n[chrome.editor]\nfill = #140b02f2\ntext = #ffb454\ncorners = 0\nfont = jetbrains\n[chrome.menu]\nfill = #140b02f2\ntext = #ffb454\ncorners = 0"),
    rice!("ninety-five", "Grey boxes, blue bars and a pixel font", "windows 95", "pages", false, TV_ART,
        [("bottom", 40.0, 0.0, "none|customise pages back play next song gap volume clock")],
        "[theme]\nbehindText = solid\ntext = #000000\nicon = #000000\naccent = #000080\nmaterial = solid\nglass = #c0c0c0\nbutton = #c0c0c0\nradius = 0\nframeTop = bar\nframeFill = #000080\nframeText = #ffffff\nbuttonMaterial = solid\nbuttonShape = square\ntitleFont = pixel\nbodyFont = pixel\n[back]\nkind = color\ncolor = #008080\n[effects]\ncss = \".widget:not(.bare), .press.solid, #editor, .menu, .toast { box-shadow: inset 1px 1px #fff, inset -1px -1px #000, inset 2px 2px #dfdfdf, inset -2px -2px #808080 !important; } .press.solid:active { box-shadow: inset 1px 1px #000, inset -1px -1px #fff !important; }\"\n[window]\nfill = #000080\ntitleColor = #ffffff\ntitleFont = pixel\ntitleAlign = leading\ncorners = 0\ntitle = \"insomniac.exe\"\n[motion]\ncurve = still\npages = none\n[chrome.editor]\nfill = #c0c0c0\ntext = #000000\naccent = #000080\ncorners = 0\nfont = pixel\nfinish = solid\n[chrome.menu]\nfill = #c0c0c0\ntext = #000000\ncorners = 0\nfont = pixel\n[chrome.message]\nfill = #ffffe1\ntext = #000000\nfinish = solid\ncorners = 0\nfont = pixel"),
    rice!("vapor", "Pink, teal and a sun that never sets", "outrun dark", "pages", false, TV_ART,
        [("top", 40.0, 20.0, "groups|pages gap bars lyric bars gap clock customise")],
        "[theme]\nbehindText = regular\naccent = #ff6ad5\ntext = #ffe9ff\nicon = #8ff7ff\nmaterial = regular\nglass = #2a0f4a80\nradius = 12\nborder = #ff6ad5\nborder2 = #6af2ff\nborderWidth = 2\nborderSpin = 6\ntitleFont = pixel\nbodyFont = system\n[back]\nkind = scene\nscene = space\ncolor = #1a0b3d\ncolor2 = #c03fa0\ncolor3 = #ffb86a\nseed = 30\n[effects]\nscanlines = 0.25\n[motion]\nstagger = 0.05\n[motion.widgets.1]\nplay = glitch\n[chrome.editor]\nfill = #1a0b3df0\ntext = #ffe9ff\naccent = #ff6ad5"),
    rice!("material", "Colours taken from the song's cover, everything round", "", "bar", false, CAT_ART,
        [("top", 40.0, 20.0, "pieces|pages gap song gap clock"), ("bottom", 66.0, 33.0, "none|cover gap back play next progress gap like volume")],
        "[theme]\naccent = @blue\nmaterial = solid\nglass = @raised\nbutton = @chosen\nradius = 28\nbuttonMaterial = solid\nbuttonShape = rounded\nborder = same\ntitleFont = rounded\nbodyFont = rounded\n[back]\nkind = gradient\nangle = 150\ncolor = @back\ncolor2 = @raised\ncolor3 = @chosen\n[rules.1]\nwhen = starts\nsteps.1.action = paint\n[motion]\ncurve = bouncy\n[motion.widgets.1]\nplay = pop\n[motion.buttons.1]\nwhen = tap\nplay = squish\n[chrome.editor]\ncorners = 28"),
];

pub fn wear(layout: &mut Layout, rice: &Rice, canvas: Size, cover: Option<Color>) {
    if let Some(desk) = DESKTOPS.iter().find(|d| d.id == rice.desk) {
        desk.apply(layout, canvas);
    }
    // The last look goes completely, or a bit of every one tried would be left. Widgets, words, keys and own animations stay.
    let fresh = Layout::default();
    layout.all = fresh.all;
    layout.pages[0].widgets.retain(|w| !(w.extra && w.kind == WidgetKind::panel));
    (layout.theme, layout.back, layout.effects, layout.window) = (fresh.theme, fresh.back, fresh.effects, WindowLook { behind: layout.window.behind, onTop: layout.window.onTop, ..fresh.window });
    let curve = layout.motion.curve;
    layout.motion = Motion { curve, pages: layout.motion.pages, speed: layout.motion.speed, ..fresh.motion };
    let (chrome, new) = (&mut layout.chrome, fresh.chrome);
    (chrome.editor, chrome.menu, chrome.message, chrome.overview, chrome.drawer, chrome.map, chrome.dotBox, chrome.welcome) = (new.editor, new.menu, new.message, new.overview, new.drawer, new.map, new.dotBox, new.welcome);
    layout.rules.retain(|r| r.steps.iter().any(|s| s.action != Action::paint) || r.steps.is_empty());
    let from_cover;
    let colors = match scheme(rice.scheme) {
        Some(scheme) => &scheme.colors,
        None => {
            from_cover = from_color(cover.unwrap_or(Color::hex(0xb9a6ff, 1.0)), false, &Palette::default());
            &from_cover
        }
    };
    layout.palette = Palette::default();
    paint(layout, if rice.scheme.is_empty() { "from the cover" } else { rice.scheme }, colors);
    layout.theme.name = rice.name.into();
    let mut conf = String::new();
    for line in rice.conf.lines() {
        // The user's own rules come first.
        let line = if line == "[rules.1]" { format!("[rules.{}]", layout.rules.len() + 1) } else { line.into() };
        conf += &match line.split_once("= @") {
            Some((key, name)) => {
                let (name, solid) = name.split_once(':').map_or((name, 1.0), |(n, a)| (n, a.parse().unwrap_or(1.0)));
                format!("{key}= {}\n", colors[NAMES.iter().position(|n| *n == name).unwrap_or(5)].with(solid))
            }
            None => line + "\n",
        };
    }
    setting::apply(&conf, layout);
    let glass = layout.theme.glass;
    let fill = if glass.a < 0.3 { layout.back.color } else { glass.with(glass.a.max(0.86)) };
    for (side, thick, corners, pieces) in rice.bars {
        let (islands, pieces) = pieces.split_once('|').unwrap_or(("none", pieces));
        let mut bar = Widget::new(WidgetKind::panel);
        (bar.edge, bar.extra, bar.height, bar.look.radius) = (Edge::from_id(side).unwrap_or(Edge::top), true, Some(*thick), Some(*corners));
        bar.options.islands = Islands::from_id(islands).unwrap_or_default();
        (bar.edgeGap, bar.options.moduleGap) = (if *corners == 0.0 { 0.0 } else { 10.0 }, if *thick < 34.0 { 14.0 } else { 10.0 });
        bar.look.material = Some(if islands == "none" { Finish::solid } else { Finish::none });
        bar.look.glass = Some(fill);
        bar.options.modules = modules(pieces, colors);
        layout.pages[0].widgets.push(bar);
    }
    fetch_page(layout, rice);
    // Names on the frames need a little air above them.
    if layout.theme.frameTop == FrameTop::name {
        for tile in layout.pages.iter_mut().map(|p| &mut p.tile) {
            (tile.gap, tile.top) = (tile.gap.max(15.0), tile.top.max(12.0));
        }
    }
    // What a bar already has is not needed twice.
    let has = |what: &str| rice.bars.iter().any(|b| b.3.split_once('|').unwrap_or(("", b.3)).1.split(' ').any(|w| w == what));
    if layout.chrome.plus && layout.chrome.dots && (has("pages") || has("customise")) {
        (layout.chrome.dots, layout.chrome.plus, layout.desk.tidied) = (!has("pages"), !has("customise"), true);
    }
}
/// `pages gap 'some words' play` as the pieces of a bar.
fn modules(text: &str, colors: &Colors) -> Vec<Module> {
    let mut out: Vec<Module> = vec![];
    let mut rest = text.trim();
    while !rest.is_empty() {
        let quoted = rest.strip_prefix("text:").unwrap_or(rest).strip_prefix('\'').and_then(|r| r.split_once('\''));
        if let Some((words, after)) = quoted {
            out.push(Module { kind: ModuleKind::text, text: words.into(), ..Module::default() });
            rest = after.trim();
            continue;
        }
        let (word, after) = rest.split_once(' ').unwrap_or((rest, ""));
        rest = after.trim();
        let stat = |text: &str, color: usize| Module { kind: ModuleKind::text, text: text.into(), look: TextLook { color: Some(colors[color]), ..TextLook::default() }, ..Module::default() };
        out.push(match (word, ModuleKind::from_id(word), Action::from_id(word)) {
            ("cpu", ..) => stat("cpu {cpu}", 9),
            ("memory", ..) => stat("mem {memory}", 12),
            (_, Some(kind), _) => Module { kind, width: if kind == ModuleKind::bars { 90.0 } else { 120.0 }, ..Module::default() },
            (_, _, Some(action)) => Module { steps: vec![Step::new(action)], ..Module::default() },
            _ => continue,
        });
    }
    out
}
/// No rice is finished without a page that shows it off.
fn fetch_page(layout: &mut Layout, rice: &Rice) {
    let widget = |kind, x, y, w, h| {
        let mut widget = Widget { extra: true, x, y, w, h, ..Widget::new(kind) };
        widget.look.material = None;
        widget
    };
    let mut fetch = widget(WidgetKind::fetch, 0.04, 0.05, 0.53, 0.52);
    fetch.options.art = rice.art.into();
    let mut bars = widget(WidgetKind::bars, 0.04, 0.6, 0.53, 0.35);
    bars.look.material = None;
    let (clock, mut cover, title) = (widget(WidgetKind::clock, 0.59, 0.05, 0.37, 0.24), widget(WidgetKind::cover, 0.59, 0.32, 0.37, 0.45), widget(WidgetKind::title, 0.59, 0.8, 0.37, 0.15));
    cover.options.spin = false;
    let kind = layout.pages[0].tile.kind;
    // A strip or one big window at a time would hide most of it.
    let tile = if kind == TileKind::free { Tile::default() } else { Tile { kind: TileKind::grid, ..layout.pages[0].tile.clone() } };
    layout.pages.push(Page { extra: true, tile, widgets: vec![fetch, bars, clock, cover, title], ..Page::named("fetch") });
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::anim;
    use crate::desk::starter;

    const SCREEN: Size = Size { w: 1180.0, h: 720.0 };

    #[test]
    fn every_scheme_can_be_read_and_put_on() {
        assert_eq!(SCHEMES.len(), 66);
        for s in SCHEMES.iter() {
            let mut layout = Layout { pages: starter(SCREEN), ..Layout::first() };
            layout.pages[0].widgets[0].look.text = Some(layout.palette.red.with(0.5));
            paint(&mut layout, s.name, &s.colors);
            assert_eq!(layout.pages[0].widgets[0].look.text.map(|c| c.solid()), Some(s.colors[8].solid()), "{}", s.name);
            assert!((layout.theme.text.luminance() - layout.back.color.luminance()).abs() > 0.1, "{} cannot be read", s.name);
        }
    }
    #[test]
    fn every_rice_understands_its_own_words() {
        for rice in &RICES {
            let mut layout = Layout { pages: starter(SCREEN), ..Layout::first() };
            layout.pages[0].widgets[1].name = "mine".into();
            let before = layout.pages.clone();
            for _ in 0..2 {
                wear(&mut layout, rice, SCREEN, None);
            }
            let conf = rice.conf.replace("[rules.1]", &format!("[rules.{}]", layout.rules.len() + 1));
            for line in conf.lines().filter(|l| l.contains("= @")) {
                let name = line.split_once("= @").unwrap().1.split(':').next().unwrap();
                assert!(NAMES.contains(&name), "{}: {name}", rice.name);
            }
            let plain: String = conf.lines().map(|l| if l.contains("= @") { l.split_once("= @").unwrap().0.to_string() + "= #112233\n" } else { l.to_string() + "\n" }).collect();
            assert_eq!(setting::apply(&plain, &mut layout.clone()), [], "{}", rice.name);
            assert_eq!(layout.pages.iter().filter(|p| !p.drawer).count(), before.len() + 1, "{}", rice.name);
            for (page, old) in layout.pages.iter().zip(&before) {
                assert_eq!(page.widgets.iter().filter(|w| !w.extra).count(), old.widgets.len());
            }
            let panels: Vec<&Widget> = layout.pages.iter().flat_map(|p| &p.widgets).filter(|w| w.kind == WidgetKind::panel).collect();
            assert_eq!(panels.len(), rice.bars.len(), "{}", rice.name);
            for (panel, bar) in panels.iter().zip(rice.bars) {
                let words = bar.3.split_once('|').unwrap().1;
                let quoted = words.matches('\'').count() / 2;
                let bare: usize = words.split('\'').step_by(2).map(|part| part.split_whitespace().filter(|w| *w != "text:").count()).sum();
                assert_eq!(panel.options.modules.len(), quoted + bare, "{} {}", rice.name, bar.3);
            }
            assert!(rice.scheme.is_empty() || scheme(rice.scheme).is_some(), "{}", rice.name);
            assert!(DESKTOPS.iter().any(|d| d.id == rice.desk));
            for play in layout.motion.widgets.iter().chain(&layout.motion.menu).chain(&layout.motion.buttons) {
                assert!(anim::find(&[], &play.play).is_some());
            }
        }
    }
    #[test]
    fn schemes_can_be_pasted_and_made_from_a_colour() {
        let nord = "scheme: \"Nord\"\nbase00: \"2E3440\" # dark\n".to_string() + &(1..16).map(|n| format!("  base{n:02X}: \"#{:06x}\"\n", n * 0x010203)).collect::<String>();
        let (name, colors) = read_scheme(&nord).unwrap();
        assert_eq!((name.as_str(), colors[0].solid(), colors[15].solid()), ("nord", "#2e3440".into(), "#0f1e2d".into()));
        assert!(read_scheme(&"#aabbcc ".repeat(16)).is_some() && read_scheme("#aabbcc").is_none());
        for light in [false, true] {
            for maker in Maker::ALL.iter().copied() {
                let made = from_color(Color::hex(0xd0402a, 1.0), light, &Palette { maker, ..Palette::default() });
                assert!((made[5].luminance() - made[0].luminance()).abs() > 0.4, "{maker:?}");
                assert_eq!(made.map(|c| Color::parse(&c.to_string()).unwrap()), made);
            }
        }
    }
}
