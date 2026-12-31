//! One control for every sort of setting. Nothing here knows what it is changing; the settings describe themselves.
use super::parts::*;
use crate::anim;
use crate::desk::DESKTOPS;
use crate::home;
use crate::live;
use crate::model::*;
use crate::model::Action;
use crate::notice::Notice;
use crate::rice::{RICES, SCHEMES};
use crate::setting::{Change, Choices, Color, Entry, Setting, Value, Walk, short};
use crate::studio::{Studio, tidy_keys};
use dioxus::prelude::*;

/// The settings of one part of the setup, by where they are.
pub fn under(path: &str, part: &impl Setting) -> Vec<Entry> {
    let mut walk = Walk::at(path);
    part.walk(&mut walk);
    walk.out
}
/// Fonts that are always there. Most of them know Cyrillic too.
const OURS: [&str; 10] = ["rounded", "system", "serif", "mono", "iosevka", "jetbrains", "oswald", "russo", "pixel", "segments"];
/// A text that is written into the config as it is.
fn quoted(text: &str) -> String {
    serde_json::to_string(text).unwrap_or_default()
}

/// Long sets of settings are cut into chapters. A set is known by one setting only it has; what is in no chapter stays on top.
type Chapter = (&'static str, &'static str, &'static [&'static str]);
const CHAPTERS: [(&str, &[Chapter]); 18] = [
    // Lock
    ("bounce", &[
        ("words and place", "type", &["show", "page", "big", "small", "song", "x", "y", "bounce"]),
        ("how it opens", "lock-open", &["with", "word", "hint", "wrong", "cursor"]),
        ("behind it", "image", &["dim", "blur"]),
    ]),
    // Launcher
    ("prompt", &[
        ("what it finds", "search", &["songs", "actions", "pages", "looks", "settings", "commands"]),
        ("size and place", "move", &["rows", "columns", "width", "x", "y", "below", "dim", "blur"]),
    ]),
    // Popups
    ("songText", &[
        ("what they say", "type", &["words", "songText", "pageText", "lookText", "symbol", "symbolSize", "cover"]),
        ("size and place", "move", &["width", "x", "y", "down", "seconds"]),
    ]),
    // OwnMenu
    ("reach", &[
        ("ring", "circle-dot", &["reach", "turned", "middle"]),
        ("place and what is behind", "move", &["atMouse", "x", "y", "dim", "blur", "stays"]),
    ]),
    // Controls
    ("sliderKnob", &[
        ("switches", "toggle-right", &["switches", "switchOn", "switchOff", "switchKnob"]),
        ("sliders", "sliders-horizontal", &["sliders", "sliderFill", "sliderTrack", "sliderKnob"]),
        ("boxes to type in", "text-cursor", &["fieldCorners", "fieldBorder", "fieldWidth", "caret"]),
        ("marked text", "type", &["marked", "markedText"]),
        ("line around what the keys are on", "keyboard", &["focus", "focusWidth", "focusGap", "focusLine"]),
        ("hints under the mouse", "message-circle", &["hints", "hintAfter"]),
    ]),
    // Terminal
    ("artRamp", &[
        ("shell, prompt and my own words", "square-terminal", &["shell", "folder", "prompt", "greeting", "myWords", "shortcuts", "copies", "scrollback"]),
        ("letters", "type", &["font", "size", "bold", "thick", "high", "spacing"]),
        ("colours and glow", "palette", &["ink", "paper", "chosen", "accent", "glow", "glowColor"]),
        ("cursor", "text-cursor", &["cursor", "cursorBlink", "cursorColor"]),
        ("the 16 colours programs use", "swatch-book", &["color0", "color1", "color2", "color3", "color4", "color5", "color6", "color7", "color8", "color9", "color10", "color11", "color12", "color13", "color14", "color15"]),
        ("song lists", "list-music", &["frame", "banner", "row", "listArt"]),
        ("covers out of letters", "image", &["artWide", "artRamp", "artInk"]),
        ("progress and sound", "audio-lines", &["barFull", "barEmpty", "barWide", "soundLetters"]),
        ("matrix, pipes and friends", "sparkles", &["toyColor", "toyColor2", "toySize", "toySpeed", "toyText", "toyAscii", "toyMusic"]),
    ]),
    // Trim, the frame of anything
    ("topLeft", &[
        ("corners and shape", "square-dashed", &["corner", "topLeft", "topRight", "bottomRight", "bottomLeft", "shape"]),
        ("more borders", "frame", &["line", "sides", "outer", "outerWidth", "outerGap", "inner", "innerWidth"]),
        ("more shadow and glow", "sun", &["shadowX", "shadowY", "shadowSpread", "shadowSharp", "shadowIn", "shadowInSize", "glow", "glowSize"]),
        ("gradient and pattern", "blend", &["fill2", "fillAngle", "pattern", "patternColor", "patternSize"]),
        ("blur and colour filters", "sliders-horizontal", &["frost", "behindColor", "behindBright", "bright", "contrast", "colorful", "hue", "sepia", "blur", "blend"]),
        ("space, place and tilt", "move", &["padTop", "padRight", "padBottom", "padLeft", "moveX", "moveY", "tiltX", "tiltY", "skew"]),
    ]),
    // TextLook
    ("hollow", &[
        ("gradient, outline and glow", "sparkles", &["color2", "angle", "shine", "outline", "outlineWidth", "hollow", "glow", "glowSize"]),
        ("shadow, line and box behind it", "underline", &["shadow", "shadowX", "shadowY", "shadowBlur", "underline", "line", "lineColor", "fill", "fillCorners", "fillSpace"]),
        ("letters, shape and long words", "case-sensitive", &["spacing", "letters", "tall", "wide", "turn", "before", "after", "most", "long", "scroll", "solid", "css"]),
    ]),
    // ButtonLook
    ("solidSymbol", &[
        ("symbol and words", "circle-dot", &["symbolSize", "thick", "solidSymbol", "words", "hint"]),
        ("border, glow and shadow", "sun", &["border", "borderWidth", "glow", "shadow", "shadowSize", "css"]),
    ]),
    // BarLook
    ("knobShape", &[
        ("knob", "circle-dot", &["knob", "knobSize", "knobShape", "knobHover", "knobText", "border"]),
        ("line, blocks and letters", "sliders-horizontal", &["fill2", "trackThickness", "round", "glow", "pieces", "gap", "letters"]),
    ]),
    // Theme
    ("othersLight", &[
        ("glass", "droplets", &["frost", "lens", "shine", "behindText"]),
        ("buttons", "circle-dot", &["buttonMaterial", "buttonShape", "button", "icon"]),
        ("border and shadow", "frame", &["border", "border2", "borderWidth", "borderSpin", "borderHover", "shadow", "shadowSize"]),
        ("title bars", "app-window", &["frameTop", "frameFill", "frameText"]),
        ("the widgets the mouse is not on", "mouse-pointer-2", &["others", "othersColor", "othersLight", "othersBlur", "othersSize"]),
    ]),
    // Look of a widget
    ("frameFill", &[
        ("border and shadow", "frame", &["border", "border2", "borderWidth", "borderSpin", "borderHover", "shadow", "shadowSize"]),
        ("size, turn and your own CSS", "code", &["scale", "bold", "turn", "padding", "css"]),
    ]),
    // Backdrop
    ("parallax", &[
        ("how the picture lies", "crop", &["fit", "zoom", "placeX", "placeY", "flip"]),
        ("light and colours", "sun", &["dim", "blur", "bright", "contrast", "colorful", "hue", "repaint", "tint", "tintHow"]),
        ("pattern", "blend", &["patternColor", "patternSize", "patternAngle"]),
        ("movement", "clapperboard", &["parallax", "drift", "pulse"]),
        ("changing pictures", "images", &["every", "mixed", "swap", "swapSeconds"]),
    ]),
    // Effects
    ("fallsWind", &[
        ("weather, petals and leaves", "snowflake", &["snow", "rain", "weatherColor", "falls", "fallsText", "fallsColor", "fallsMany", "fallsSize", "fallsSpeed", "fallsWind", "fallsFront"]),
        ("old screens", "tv", &["scanlines", "scanSize", "curve", "split", "flicker", "grain", "vignette"]),
        ("light and colours of the whole app", "sun", &["warm", "bright", "contrast", "colorful", "hue", "sepia", "invert", "duo", "duoDark", "duoLight", "levels"]),
        ("your own CSS", "code", &["css"]),
    ]),
    // WindowLook
    ("titleAlign", &[
        ("title", "type", &["title", "titleAlign", "titleColor", "titleFont", "titleSize"]),
        ("window buttons", "circle-dot", &["buttons", "style", "minimiseColor", "maximiseColor", "closeColor", "buttonSize", "buttonGap"]),
        ("border and see-through", "frame", &["corners", "border", "border2", "borderWidth", "borderSpin", "margin", "solid", "behind"]),
        ("your own CSS", "code", &["css"]),
    ]),
    // Cursor
    ("petFur", &[
        ("behind the mouse", "sparkles", &["trail", "trailColor", "trailSize", "trailLong"]),
        ("the cat that runs after it", "cat", &["pet", "petSize", "petSpeed", "petFur"]),
    ]),
    // Surface
    ("finish", &[
        ("border and shadow", "frame", &["border", "borderWidth", "shadow", "shadowSize"]),
        ("solid, turned and your own CSS", "code", &["blur", "solid", "turn", "css"]),
    ]),
    // Head
    ("buttonsLeft", &[("decoration", "circle-dot", &["buttons", "buttonsLeft", "color1", "color2", "color3"]), ("words", "type", &["says", "align", "font", "size", "letters"])]),
];
/// Sets inside of sets, and what they are about.
const PARTS: [(&str, &str, &str); 34] = [
    ("bigLook", "the big words", "type"), ("smallLook", "the small words", "type"), ("songLook", "the song", "music"), ("hintLook", "what it says below", "type"), ("field", "the box you type in", "text-cursor"),
    ("row", "every line in it", "rows-3"), ("chosen", "the chosen line", "mouse-pointer-2"), ("kindLook", "what each one is", "type"), ("barLook", "its line", "sliders-horizontal"), ("each", "every entry", "square"), ("hint", "the hint's box", "message-circle"),
    ("hover", "under the mouse", "mouse-pointer-2"), ("pressed", "while it is pressed", "mouse-pointer-click"), ("on", "while it is on", "toggle-right"), ("head", "title bar", "app-window"),
    ("text", "every text", "type"), ("button", "every button", "circle-dot"), ("bar", "every progress and volume line", "sliders-horizontal"), ("surface", "its own box", "square"),
    ("island", "the islands", "square"), ("betweenLook", "how that looks", "type"), ("rowBox", "every row or tab", "rows-3"), ("rowHover", "row under the mouse", "mouse-pointer-2"), ("rowOn", "row that is chosen or plays", "play"),
    ("artEffect", "effects on the cover", "image"), ("menuHover", "entry under the mouse", "mouse-pointer-2"), ("overviewPage", "every page in it", "app-window"), ("look", "look", "palette"), ("options", "options", "sliders-horizontal"),
    ("plusLook", "the button", "plus"), ("welcomeLook", "its big plus", "plus"), ("dotBox", "the box around them", "square"), ("trim", "frame", "frame"), ("back", "background", "image"),
];

/// Any settings, sorted by themselves: the usual ones first, then chapters, then what lies inside.
#[component]
pub fn Fields(entries: Vec<Entry>) -> Element {
    let paths: Vec<Vec<String>> = entries.iter().map(|e| e.path().split('.').map(String::from).collect()).collect();
    let Some(first) = paths.first() else { return rsx! {} };
    let base = (0..first.len() - 1).take_while(|at| paths.iter().all(|p| p.len() > at + 1 && p[*at] == first[*at])).count();
    let here = first[..base].join(".");
    let (mut plain, mut inside, mut plays): (Vec<Entry>, Vec<(String, Vec<Entry>)>, Vec<Play>) = Default::default();
    for (entry, path) in entries.into_iter().zip(paths) {
        let rest = &path[base..];
        if rest[0] == "animate" {
            let Some(at) = rest.get(1).and_then(|n| n.parse::<usize>().ok()) else { continue };
            if plays.len() < at { plays.resize(at, Play::default()) }
            _ = plays[at - 1].change(&[entry.leaf()], &Change::Set(&entry.value.write()));
        } else if rest.len() == 1 {
            plain.push(entry);
        } else if rest.iter().any(|part| part.parse::<usize>().is_ok()) {
            // Lists have their own editors.
        } else if let Some(found) = inside.iter_mut().find(|i| i.0 == rest[0]) {
            found.1.push(entry);
        } else {
            inside.push((rest[0].clone(), vec![entry]));
        }
    }
    let known = CHAPTERS.iter().find(|c| plain.iter().any(|e| e.leaf() == c.0));
    let moves = known.is_some_and(|c| matches!(c.0, "hollow" | "solidSymbol"));
    let chapters: Vec<(&str, &str, Vec<Entry>)> = known.map(|c| c.1).unwrap_or_default().iter().map(|c| (c.0, c.1, c.2.iter().filter_map(|key| plain.iter().find(|e| e.leaf() == *key).cloned()).collect::<Vec<_>>())).filter(|c| !c.2.is_empty()).collect();
    let taken: Vec<&str> = known.map(|c| c.1).unwrap_or_default().iter().flat_map(|c| c.2.iter().copied()).collect();
    plain.retain(|e| !taken.contains(&e.leaf()));
    rsx! {
        for entry in plain {
            Field { key: "{entry.path()}", entry }
        }
        for (title , symbol , entries) in chapters {
            Group { key: "{here}.{title}", title, symbol, small: true, for entry in entries { Field { key: "{entry.path()}", entry } } }
        }
        for (name , entries) in inside {
            if name == "trim" {
                Fields { key: "{here}.trim", entries }
            } else {
                Group { key: "{here}.{name}", small: true, title: PARTS.iter().find(|p| p.0 == name).map_or(name.clone(), |p| p.1.into()), symbol: PARTS.iter().find(|p| p.0 == name).map(|p| p.2.to_string()), Fields { entries } }
            }
        }
        if moves { Group { key: "{here}.animate", title: "its animations", symbol: "clapperboard", small: true, Plays { path: "{here}.animate", plays } } }
    }
}
#[component]
pub fn Group(#[props(into)] title: String, #[props(default)] open: bool, #[props(default, into)] symbol: Option<String>, #[props(default)] small: bool, children: Element) -> Element {
    let title = say(use_context::<Studio>(), &title);
    // The insides are only made once they are looked at.
    let mut shown = use_signal(|| open);
    rsx! {
        section { class: format!("group{}{}", if shown() { " open" } else { "" }, if small { " small" } else { "" }),
            button { class: "group-title", aria_expanded: shown(), onclick: move |_| shown.toggle(),
                if let Some(name) = symbol { Symbol { name } }
                span { "{title}" }
                Symbol { name: "chevron-down" }
            }
            if shown() { div { class: "group-body", {children} } }
        }
    }
}

/// `becomes` hands the new value over instead of setting it, for settings that are only written down.
#[component]
pub fn Field(entry: Entry, #[props(default)] becomes: Option<EventHandler<String>>) -> Element {
    let studio = use_context::<Studio>();
    let path = entry.path();
    let set = match becomes {
        Some(becomes) => becomes,
        None => {
            let path = path.clone();
            EventHandler::new(move |value: String| studio.set(&path, &value))
        }
    };
    // Which link moves this setting, if one does.
    let own = path.clone();
    let linked = use_memo(use_reactive!(|own| studio.base.read().links.iter().position(|l| l.setting == own)));
    let mut open = use_signal(|| false);
    let can = becomes.is_none() && live::can_follow(&path) && !matches!(entry.value, Value::Text(_));
    let follow = { let entry = entry.clone(); move |_| {
        if linked.peek().is_none() {
            studio.edit("", |layout| layout.links.push(link_for(&entry, layout.theme.accent)));
            open.set(true);
        } else {
            open.toggle();
        }
    } };
    let unset = entry.optional && entry.value.write() == "same";
    let leaf = entry.leaf().to_string();
    let wide = matches!(leaf.as_str(), "code" | "css" | "art" | "facts" | "command" | "template") || leaf == "text" && path.starts_with("boot.");
    let inside = match entry.value.clone() {
        Value::Color(color) => rsx! { ColorField { color, set } },
        Value::Number(number) => rsx! { NumberField { number, range: entry.range, set } },
        Value::Flag(flag) => rsx! {
            button { class: if flag == Some(true) { "switch on" } else { "switch" }, role: "switch", aria_checked: flag == Some(true), aria_label: entry.label.clone(), onclick: move |_| set.call(if flag == Some(true) { "off" } else { "on" }.into()), i {} }
        },
        Value::Choice(now, choices) => rsx! { Choose { now, choices, optional: entry.optional, set } },
        Value::Text(text) => {
            let text = text.unwrap_or_default();
            let put = EventHandler::new(move |text: String| set.call(quoted(&text)));
            match leaf.as_str() {
                "font" | "titleFont" | "bodyFont" => rsx! { FontField { font: text, put } },
                "soundFile" => rsx! { button { class: "wide", onclick: move |_| pick_file(studio, "Sounds", &["mp3", "wav", "ogg", "opus", "m4a", "flac"], move |name| put.call(name)), if text.is_empty() { "choose…" } else { "{text}" } } },
                "page" => rsx! { PageField { page: text, put } },
                "file" => rsx! { FileField { file: text, put } },
                "symbol" => rsx! { SymbolField { symbol: text, put } },
                "keys" => rsx! { KeyField { keys: text, put } },
                "code" | "css" => rsx! { TextBox { long: true, value: text, placeholder: if leaf == "css" { "box-shadow: 0 0 40px hotpink;" } else { "<b>hello</b>" }, put } },
                "command" => rsx! { CommandField { command: text, put } },
                "template" => rsx! { TextBox { long: true, value: text, label: entry.label.clone(), put } },
                "text" if wide => rsx! { TextBox { long: true, value: text, label: entry.label.clone(), put } },
                "art" | "facts" => rsx! { TextBox { long: true, class: if leaf == "art" { "art-text" } else { "" }, value: text, label: entry.label.clone(), put } },
                _ => rsx! { TextBox { value: text, label: entry.label.clone(), put } },
            }
        }
    };
    rsx! {
        div { class: if wide { "field wide" } else { "field" }, title: path.clone(), role: "group", aria_label: entry.label.clone(),
            span { class: "label", {say(studio, &entry.label)} }
            div { class: "control", {inside}
                if entry.optional && !unset {
                    button { class: "plain reset", title: "Same as the rest", aria_label: "Same as the rest", onclick: move |_| set.call("same".into()), Symbol { name: "rotate-ccw" } }
                }
                if can {
                    button { class: if linked().is_some() { "plain follow on" } else { "plain follow" }, title: "Let this follow the music, the time or something else", aria_label: "Follow something", onclick: follow, Symbol { name: "audio-waveform" } }
                }
            }
        }
        if let Some(at) = linked().filter(|_| can && open()) {
            div { class: "item", OneLink { at, inline: true } }
        }
    }
}

#[component]
fn ColorField(color: Option<Color>, set: EventHandler<String>) -> Element {
    let now = color.unwrap_or(Color::hex(0xffffff, 1.0));
    rsx! {
        label { class: if color.is_some() { "swatch" } else { "swatch unset" }, style: "--is: {now};",
            input { r#type: "color", value: now.solid(), oninput: move |e| if let Some(new) = Color::parse(&e.value()) { set.call(new.with(now.a).to_string()) } }
        }
        Slider { class: "alpha", low: 0.0, high: 1.0, step: "0.01", value: now.a, label: "How solid", moving: move |a| set.call(now.with(a).to_string()) }
        TextBox { class: "hex", value: if color.is_some() { now.to_string() } else { String::new() }, placeholder: "same", label: "Colour code",
            put: move |text: String| {
                let full = if text.starts_with('#') { text } else { format!("#{text}") };
                if let Some(new) = Color::parse(full.trim()) { set.call(new.to_string()) }
            }
        }
    }
}
#[component]
fn NumberField(number: Option<f64>, range: Option<(f64, f64)>, set: EventHandler<String>) -> Element {
    let (low, high) = range.unwrap_or((0.0, 100.0));
    let step = if high - low > 60.0 { "1" } else if high - low > 8.0 { "0.1" } else { "0.01" };
    let now = number.map(short).unwrap_or_default();
    rsx! {
        Slider { class: if number.is_none() { "unset" } else { "" }, low, high, step, value: number.unwrap_or(low), label: "Slider", moving: move |v| set.call(short(v)) }
        // Any number can be typed, also past the ends of the slider.
        TextBox { class: "number", placeholder: "same", label: "Number", value: now, put: move |text: String| if text.trim().parse::<f64>().is_ok() { set.call(text.trim().into()) } }
    }
}
#[component]
fn Choose(now: Option<&'static str>, choices: Choices, optional: bool, set: EventHandler<String>) -> Element {
    rsx! {
        select { onchange: move |e| set.call(e.value()),
            if optional { option { value: "same", selected: now.is_none(), "same as the rest" } }
            for (id , name) in choices.iter().copied() {
                option { key: "{id}", value: id, selected: now == Some(id), "{name}" }
            }
        }
    }
}
#[component]
fn FontField(font: String, put: EventHandler<String>) -> Element {
    let studio = use_context::<Studio>();
    let own = font.strip_prefix("file:").map(String::from);
    let fonts = FONTS.read();
    let known = fonts.is_empty() || (font.is_empty() || OURS.contains(&font.as_str())) || own.is_some() || fonts.contains(&font);
    rsx! {
        select {
            onchange: move |e| match e.value().as_str() {
                "+" => pick_file(studio, "Fonts", &["ttf", "otf", "woff2"], move |name| put.call(format!("file:{name}"))),
                name => put.call(name.into()),
            },
            if font.is_empty() { option { value: "", selected: true, "same as the rest" } }
            for name in OURS {
                option { value: name, selected: font == name, "{name}" }
            }
            if let Some(own) = own { option { value: font.clone(), selected: true, "{own}" } }
            if fonts.is_empty() && !font.is_empty() && !OURS.contains(&font.as_str()) && !font.starts_with("file:") { option { value: font.clone(), selected: true, "{font}" } }
            if !known { option { value: font.clone(), selected: true, "{font} (not on this computer)" } }
            option { value: "+", "my own font file…" }
            for name in fonts.iter() {
                option { key: "{name}", value: name.clone(), selected: font == *name, "{name}" }
            }
        }
    }
}
/// One of the user's pages, by its name.
#[component]
fn PageField(page: String, put: EventHandler<String>) -> Element {
    let studio = use_context::<Studio>();
    let names: Vec<String> = studio.base.read().pages.iter().map(|p| p.name.clone()).collect();
    rsx! {
        select { onchange: move |e| put.call(e.value()),
            if !names.contains(&page) { option { value: page.clone(), selected: true, "choose…" } }
            for name in names { option { key: "{name}", value: name.clone(), selected: name == page, "{name}" } }
        }
    }
}
#[component]
fn FileField(file: String, put: EventHandler<String>) -> Element {
    let studio = use_context::<Studio>();
    rsx! {
        button { class: "wide", onclick: move |_| pick_file(studio, "Pictures and videos", &["png", "jpg", "jpeg", "gif", "webp", "avif", "svg", "mp4", "m4v", "mov", "webm"], move |name| put.call(name)),
            if file.is_empty() { "choose…" } else { "{file}" }
        }
    }
}
pub fn pick_file(studio: Studio, title: &'static str, kinds: &'static [&'static str], done: impl FnOnce(String) + 'static) {
    dioxus::core::spawn_forever(async move {
        let Some(file) = rfd::AsyncFileDialog::new().add_filter(title, kinds).pick_file().await else { return };
        match home::keep(file.path()) {
            Some(name) => done(name),
            None => studio.music.say(Notice::badFile, &[]),
        }
    });
}
#[component]
fn SymbolField(symbol: String, put: EventHandler<String>) -> Element {
    let mut open = use_signal(|| false);
    let mut find = use_signal(String::new);
    let shown = use_memo(move || {
        let words = find.read().trim().to_lowercase();
        ICONS.iter().map(|i| i.0).filter(|name| words.split_whitespace().all(|w| name.contains(w))).take(140).collect::<Vec<_>>()
    });
    rsx! {
        button { class: "wide", onclick: move |_| open.toggle(),
            if symbol.is_empty() { "the usual one" } else { Symbol { name: symbol.clone() } "{symbol}" }
        }
        if open() {
            div { class: "symbol-picker",
                TextBox { value: "{find}", focus: true, placeholder: "find a symbol, or type an emoji", put: move |text| find.set(text) }
                if !find.read().trim().is_empty() {
                    button { class: "wide", onclick: move |_| { put.call(find.peek().trim().into()); open.set(false) }, "use \"{find.read().trim()}\" as it is" }
                }
                div { class: "symbol-grid",
                    for name in shown() {
                        button { key: "{name}", title: name, aria_label: name, class: if symbol == name { "on" }, onclick: move |_| { put.call(name.into()); open.set(false) }, Symbol { name } }
                    }
                }
            }
        }
    }
}
/// Press the keys instead of writing them.
#[component]
fn KeyField(keys: String, put: EventHandler<String>) -> Element {
    rsx! {
        input {
            class: "keys",
            r#type: "text",
            readonly: true,
            value: keys.replace('+', " + "),
            placeholder: "press keys",
            "data-capture": true,
            onkeydown: move |e| {
                use dioxus::html::input_data::keyboard_types::Key;
                e.prevent_default();
                let (mods, code) = (e.modifiers(), e.code().to_string());
                let key = match e.key() {
                    Key::Control | Key::Shift | Key::Alt | Key::Meta | Key::AltGraph => return,
                    Key::Character(text) if text == " " => "space".into(),
                    Key::Character(text) if text == "+" => "plus".into(),
                    // The key itself, whatever Shift or Alt turns it into.
                    Key::Character(text) => code.strip_prefix("Digit").or(code.strip_prefix("Key").filter(|_| mods.ctrl() || mods.alt())).map_or(text, String::from),
                    other => other.to_string().trim_start_matches("Arrow").into(),
                };
                let mods = [(mods.ctrl(), "ctrl"), (mods.alt(), "alt"), (mods.shift(), "shift"), (mods.meta(), "meta")];
                let all: Vec<&str> = mods.iter().filter(|m| m.0).map(|m| m.1).chain([key.as_str()]).collect();
                put.call(tidy_keys(&all.join("+")));
            },
        }
    }
}

// MARK: Lists

/// Up, down and away, for anything in a list.
#[component]
pub fn Order(path: String, at: usize, count: usize) -> Element {
    let studio = use_context::<Studio>();
    let go = |by: isize| {
        let path = path.clone();
        move |_| studio.change(&path, Change::Move(by))
    };
    let gone = path.clone();
    rsx! {
        span { class: "order",
            button { class: "plain", aria_label: "Up", disabled: at == 0, onclick: go(-1), Symbol { name: "chevron-up" } }
            button { class: "plain", aria_label: "Down", disabled: at + 1 >= count, onclick: go(1), Symbol { name: "chevron-down" } }
            button { class: "plain", aria_label: "Remove", onclick: move |_| studio.change(&gone, Change::Remove), Symbol { name: "x" } }
        }
    }
}
#[component]
pub fn More(path: String, #[props(into)] label: String) -> Element {
    let studio = use_context::<Studio>();
    rsx! { button { class: "wide add", onclick: move |_| studio.change(&path, Change::Add), Symbol { name: "plus" } {say(studio, &label)} } }
}

/// What a button, key, click or rule does: any number of things, one after the other.
#[component]
pub fn Steps(path: String, steps: Vec<Step>) -> Element {
    let count = steps.len();
    rsx! {
        div { class: "steps",
            for (at , step) in steps.into_iter().enumerate() {
                OneStep { key: "{at}", path: "{path}.{at + 1}", step, at, count }
            }
            More { path: path.clone(), label: if count == 0 { "do something" } else { "and then" } }
        }
    }
}
#[component]
fn OneStep(path: String, step: Step, at: usize, count: usize) -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.base.read();
    let needs = step.action.needs();
    let set = |key: &str| {
        let path = format!("{path}.{key}");
        EventHandler::new(move |value: String| studio.set(&path, &value))
    };
    let (action, page, name, target) = (set("action"), set("page"), set("name"), set("target"));
    let amount = under(&path, &step).into_iter().find(|e| e.leaf() == "amount");
    let next = std::iter::once((String::new(), "the next one".to_string()));
    // Everything that can be named, instead of having to know the names.
    let names: Vec<(String, String)> = match step.action {
        Action::rice => next.chain(RICES.iter().map(|r| (r.name.into(), r.name.into()))).collect(),
        Action::scheme => next.chain(SCHEMES.iter().map(|s| (s.name.into(), s.name.into()))).collect(),
        Action::moves => anim::SETS.iter().map(|s| (s.0.into(), s.0.into())).collect(),
        Action::theme => next.chain(Preset::all().iter().map(|p| (p.name.into(), p.name.into()))).collect(),
        Action::desktop => DESKTOPS.iter().map(|d| (d.id.into(), d.like.into())).collect(),
        Action::menu => layout.menus.iter().map(|m| (m.name.clone(), m.name.clone())).collect(),
        Action::mode => std::iter::once((String::new(), "the usual ones".to_string())).chain(layout.keys.iter().map(|k| k.mode.trim().to_string()).filter(|m| !m.is_empty()).collect::<std::collections::BTreeSet<_>>().into_iter().map(|m| (m.clone(), m))).collect(),
        Action::sound => layout.sounds.list.iter().filter(|s| !s.name.is_empty()).map(|s| (s.name.clone(), s.name.clone())).collect(),
        Action::mood => layout.moods.iter().map(|m| (m.name.clone(), m.name.clone())).collect(),
        Action::setup => studio.setups.read().iter().map(|n| (n.clone(), n.clone())).collect(),
        _ => vec![],
    };
    let widgets: Vec<String> = layout.pages.iter().flat_map(|p| &p.widgets).map(|w| w.label().into()).collect();
    rsx! {
        div { class: "step",
            div { class: "step-line",
                Symbol { name: step.action.icon() }
                Choose { now: Some(step.action.id()), choices: Action::NAMES, optional: false, set: action }
                Order { path: path.clone(), at, count }
            }
            if needs.contains(&"amount") { if let Some(entry) = amount { Field { entry } } }
            if needs.contains(&"page") {
                select { onchange: move |e| page.call(e.value()),
                    for (n , p) in layout.pages.iter().enumerate() {
                        option { value: n, selected: step.page as usize == n, "{n + 1}. {p.name}" }
                    }
                }
            }
            if step.action == Action::run {
                CommandField { command: step.name.clone(), put: move |text: String| name.call(quoted(&text)) }
            } else if matches!(step.action, Action::set | Action::swap) {
                SettingField { text: step.name.clone(), swaps: step.action == Action::swap, put: move |text: String| name.call(quoted(&text)) }
            } else if step.action == Action::message {
                TextBox { value: step.name.clone(), placeholder: "what it says", put: move |text: String| name.call(quoted(&text)) }
            } else if needs.contains(&"name") {
                select { onchange: move |e| name.call(quoted(&e.value())),
                    if !names.iter().any(|n| n.0 == step.name) { option { value: step.name.clone(), selected: true, "choose…" } }
                    for (id , label) in names {
                        option { value: id.clone(), selected: step.name == id, "{label}" }
                    }
                }
            }
            if needs.contains(&"target") {
                select { onchange: move |e| target.call(quoted(&e.value())),
                    if step.target.as_ref().is_none_or(|t| !widgets.contains(t)) { option { value: "", selected: true, "which widget…" } }
                    for label in widgets.iter() {
                        option { value: label.clone(), selected: step.target.as_ref() == Some(label), "{label}" }
                    }
                }
            }
        }
    }
}
#[component]
pub fn Binds(path: String, binds: Vec<Bind>, corners: bool) -> Element {
    let count = binds.len();
    rsx! {
        for (at , bind) in binds.into_iter().enumerate() {
            div { key: "{at}", class: "item",
                div { class: "step-line",
                    BindTouch { path: "{path}.{at + 1}.touch", touch: bind.touch, corners }
                    Order { path: "{path}.{at + 1}", at, count }
                }
                Steps { path: "{path}.{at + 1}.steps", steps: bind.steps }
            }
        }
        More { path, label: "something the mouse does" }
    }
}
#[component]
fn BindTouch(path: String, touch: Touch, corners: bool) -> Element {
    let studio = use_context::<Studio>();
    // A widget has no window corners.
    let choices = if corners { Touch::NAMES } else { &Touch::NAMES[..Touch::topLeft as usize] };
    rsx! { Choose { now: Some(touch.id()), choices, optional: false, set: move |v: String| studio.set(&path, &v) } }
}

/// A command of the user's own. It does nothing before it was allowed in a window of the system.
#[component]
pub fn CommandField(command: String, put: EventHandler<String>) -> Element {
    let allowed = crate::command::allowed(&command);
    let (yes, no) = (command.clone(), command.clone());
    rsx! {
        div { class: "command",
            TextBox { value: command.clone(), placeholder: if cfg!(windows) { "like: ver" } else { "like: uname -r" }, label: "Command", put }
            if command.trim().is_empty() {
                p { class: "hint", "Anything a terminal can run. It never runs before you allow it, also not in a setup from somebody else." }
            } else if allowed {
                button { class: "wide", onclick: move |_| crate::command::forbid(&no), Symbol { name: "shield-check" } "it may run, click to forbid it" }
            } else {
                button { class: "wide add", onclick: move |_| crate::command::ask(yes.clone()), Symbol { name: "shield" } "allow this command" }
            }
        }
    }
}
/// The sets a setting lies in, in words: " · every button · under the mouse".
pub fn inside_of(key: &str) -> String {
    let parts: Vec<&str> = key.split('.').collect();
    parts[..parts.len() - 1].iter().filter(|p| **p != "trim").map(|p| format!(" · {}", PARTS.iter().find(|q| q.0 == *p).map_or(*p, |q| q.1))).collect()
}
/// Any setting and what it becomes. Nobody has to know its name: a few letters find it.
#[component]
fn SettingField(text: String, swaps: bool, put: EventHandler<String>) -> Element {
    let studio = use_context::<Studio>();
    let looked = text.clone();
    let found = if text.contains('=') || text.trim().len() < 2 { vec![] } else {
        let layout = studio.base.read();
        let words: Vec<String> = looked.to_lowercase().split_whitespace().map(String::from).collect();
        crate::setting::entries(&*layout).into_iter().map(|e| (layout.title(&e.section), e)).filter(|(title, e)| { let all = format!("{title} {} {}", e.label, e.path()).to_lowercase(); words.iter().all(|w| all.contains(w.as_str())) }).take(12).collect::<Vec<_>>()
    };
    rsx! {
        TextBox { value: text, placeholder: "find a setting, like: corners", put }
        if !found.is_empty() {
            div { class: "find-setting",
                for (title , entry) in found {
                    button { key: "{entry.path()}", onclick: { let (path, value) = (entry.path(), entry.value.write()); move |_| put.call(format!("{path} = {value}")) }, "{entry.label}" small { "{title}{inside_of(&entry.key)}" } }
                }
            }
        }
        p { class: "hint", if swaps { "Write what it goes between: theme.radius = 0 | 24" } else { "What it becomes: theme.radius = 24" } }
    }
}

// MARK: Settings that follow something, and looks for a moment

/// A link that already does something to see.
fn link_for(entry: &Entry, accent: Color) -> Link {
    let (low, high) = entry.range.unwrap_or((0.0, 100.0));
    let mut link = Link { setting: entry.path(), ..Link::default() };
    match entry.value {
        Value::Number(now) => {
            link.from = now.unwrap_or(low);
            // Far enough to be seen, and not farther than the slider goes.
            let far = (high - low) * 0.3;
            link.to = if link.from + far <= high { link.from + far } else { link.from - far };
        }
        Value::Color(now) => (link.color, link.color2) = (now.unwrap_or(accent), if now == Some(accent) { accent.toward(Color::hex(0xffffff, 1.0), 0.6) } else { accent }),
        _ => {}
    }
    link
}
/// The setting with this name, as it is without anything moving it.
fn entry_of(studio: Studio, path: &str) -> Option<Entry> {
    let path = todays_name(path.trim());
    crate::setting::entries(&*studio.base.read()).into_iter().find(|e| e.path() == path)
}
fn place_of(studio: Studio, entry: &Entry) -> String {
    format!("{}{}", studio.base.read().title(&entry.section), inside_of(&entry.key))
}
/// Finds a setting by a few letters. Shows what is chosen until it is clicked.
#[component]
fn PickSetting(path: String, put: EventHandler<Entry>) -> Element {
    let studio = use_context::<Studio>();
    let mut words = use_signal(String::new);
    let chosen = use_memo(use_reactive!(|path| entry_of(studio, &path)));
    let mut open = use_signal(|| false);
    let found = use_memo(move || {
        let all: Vec<String> = words.read().to_lowercase().split_whitespace().map(String::from).collect();
        if all.iter().map(String::len).sum::<usize>() < 2 { return vec![] }
        let layout = studio.base.read();
        crate::setting::entries(&*layout).into_iter().filter(|e| live::can_follow(&e.path())).map(|e| (format!("{}{}", layout.title(&e.section), inside_of(&e.key)), e)).filter(|(title, e)| { let whole = format!("{title} {} {}", e.label, e.path()).to_lowercase(); all.iter().all(|w| whole.contains(w.as_str())) }).take(24).collect::<Vec<_>>()
    });
    rsx! {
        if let (Some(entry), false) = (chosen(), open()) {
            button { class: "wide chosen", title: entry.path(), onclick: move |_| open.set(true), {say(studio, &entry.label)} small { "{place_of(studio, &entry)}" } }
        } else {
            TextBox { value: "{words}", placeholder: "which setting? like: corners", put: move |text| words.set(text) }
            div { class: "find-setting",
                for (title , entry) in found() {
                    button { key: "{entry.path()}", onclick: { let entry = entry.clone(); move |_| { put.call(entry.clone()); open.set(false); words.set(String::new()) } }, "{entry.label}" small { "{title}" } }
                }
            }
        }
    }
}
/// Changes some of the settings of one thing in a list, and leaves out those that do nothing now.
fn some_of(path: &str, part: &impl Setting, shown: impl Fn(&str) -> bool) -> Vec<Entry> {
    under(path, part).into_iter().filter(|e| shown(e.leaf())).collect()
}
#[component]
pub fn OneLink(at: usize, #[props(default)] inline: bool) -> Element {
    let studio = use_context::<Studio>();
    let mut more = use_signal(|| false);
    let (count, link) = { let layout = studio.base.read(); (layout.links.len(), layout.links.get(at).cloned()) };
    let Some(link) = link else { return rsx! {} };
    let path = format!("links.{}", at + 1);
    let target = entry_of(studio, &link.setting);
    let (mut number, mut color, mut among) = (false, false, false);
    match target.as_ref().map(|t| &t.value) {
        Some(Value::Number(_)) => number = true,
        Some(Value::Color(_)) => color = true,
        Some(Value::Choice(..) | Value::Text(_)) => among = true,
        _ => {}
    }
    let mut first = some_of(&path, &link, |key| match key { "follows" => true, "seconds" => link.follows == Follow::sway, "from" | "to" => number, "color" | "color2" => color, "among" => among, _ => false });
    for entry in first.iter_mut().filter(|e| matches!(e.leaf(), "from" | "to")) { entry.range = target.as_ref().and_then(|t| t.range) }
    let rest = some_of(&path, &link, |key| matches!(key, "calm" | "low" | "high" | "bend" | "steps") || key == "among" && (number || color));
    rsx! {
        if !inline {
            PickSetting { path: link.setting.clone(), put: { let path = path.clone(); move |entry: Entry| studio.edit("", |layout| {
                let new = link_for(&entry, layout.theme.accent);
                let Some(link) = layout.links.get_mut(at) else { return };
                *link = Link { follows: link.follows, seconds: link.seconds, calm: link.calm, ..new };
                _ = &path;
            }) } }
        }
        for entry in first { Field { key: "{entry.path()}", entry } }
        button { class: "link small-link", onclick: move |_| more.toggle(), if more() { "less" } else { "how it gets there" } }
        if more() { for entry in rest { Field { key: "{entry.path()}", entry } } }
        div { class: "step-line",
            Field { entry: under(&path, &link).into_iter().find(|e| e.leaf() == "on").unwrap_or_else(|| under("links.1", &Link::default()).remove(0)) }
            Order { path, at, count }
        }
    }
}
/// Something to begin with, because an empty list says nothing.
const LINKS: [(&str, &str, Follow, &str, &str); 12] = [
    ("borders beat with the bass", "theme.borderWidth", Follow::bass, "1", "9"), ("corners breathe", "theme.radius", Follow::sway, "8", "44"), ("colours turn with the song", "effects.hue", Follow::song, "0", "360"),
    ("the background gets close when it is loud", "back.zoom", Follow::loud, "1", "1.25"), ("the picture wakes up with the bass", "back.bright", Follow::bass, "0.75", "1.35"), ("other colours for every song", "effects.hue", Follow::chance, "0", "360"),
    ("evenings are warm", "effects.warm", Follow::light, "0.6", "0"), ("another drawn place for every song", "back.seed", Follow::chance, "1", "200"), ("shadows follow the mouse", "all.trim.shadowX", Follow::mouseX, "24", "-24"),
    ("everything leans to the mouse", "all.trim.tiltY", Follow::mouseX, "-9", "9"), ("the picture gets blurry when it is quiet", "back.blur", Follow::loud, "18", "0"), ("old screen shakes with the bass", "effects.split", Follow::bass, "0", "5"),
];
#[component]
pub fn Links() -> Element {
    let studio = use_context::<Studio>();
    let count = studio.base.read().links.len();
    rsx! {
        p { class: "hint", "Any setting can move by itself: with the music, the time, the mouse and more. Every setting also has a small wave next to it that does this." }
        for at in 0..count { div { key: "{at}-{count}", class: "item", OneLink { at } } }
        More { path: "links", label: "let a setting follow something" }
        h4 { {say(studio, "ideas, click one to add it")} }
        div { class: "ideas",
            for (name , setting , follows , from , to) in LINKS {
                button { key: "{name}", onclick: move |_| studio.edit("", |layout| {
                    // A border or shadow without a colour cannot be seen moving.
                    if setting.ends_with("borderWidth") && layout.theme.border.is_none() { layout.theme.border = Some(layout.theme.accent) }
                    if setting.ends_with("shadowX") && layout.theme.shadow.is_none() { layout.theme.shadow = Some(Color::hex(0, 0.55)) }
                    let calm = match (setting, follows) { ("back.seed", _) => 0.0, (_, Follow::chance | Follow::loud) => 1.0, _ => 0.12 };
                    layout.links.push(Link { setting: setting.into(), follows, from: from.parse().unwrap_or(0.0), to: to.parse().unwrap_or(1.0), calm, ..Link::default() });
                }), {say(studio, name)} }
            }
        }
    }
}

#[component]
fn OneMood(at: usize) -> Element {
    let studio = use_context::<Studio>();
    let (count, mood, pages) = { let layout = studio.base.read(); (layout.moods.len(), layout.moods.get(at).cloned(), layout.pages.iter().map(|p| p.name.clone()).collect::<Vec<_>>()) };
    let Some(mood) = mood else { return rsx! {} };
    let path = format!("moods.{}", at + 1);
    let changes = mood.changes.len();
    let entries = some_of(&path, &Mood { changes: vec![], ..mood.clone() }, |key| match key {
        "from" | "until" => mood.when == While::hours,
        "about" => mood.when == While::song,
        "below" => matches!(mood.when, While::narrow | While::battery),
        _ => true,
    });
    rsx! {
        Fields { entries }
        if mood.when == While::page {
            div { class: "field", span { class: "label", "page" }
                div { class: "control", select { onchange: { let path = path.clone(); move |e: Event<FormData>| studio.set(&format!("{path}.about"), &quoted(&e.value())) },
                    if !pages.contains(&mood.about) { option { value: "", selected: true, "which page…" } }
                    for page in pages.iter() { option { value: page.clone(), selected: *page == mood.about, "{page}" } }
                } }
            }
        }
        if mood.when == While::called { p { class: "hint", "Give a button, key or rule the action “switch a look for a moment” and choose this one." } }
        h4 { {say(studio, "what is different then")} }
        for (n , tweak) in mood.changes.into_iter().enumerate() { OneTweak { key: "{n}-{changes}", path: "{path}.changes.{n + 1}", tweak, at: n, count: changes } }
        button { class: "wide add", onclick: move |_| studio.show_mood(at), Symbol { name: "wand-sparkles" } {say(studio, "show insomniac how it looks")} }
        More { path: "{path}.changes", label: "or choose a setting" }
        Order { path: path.clone(), at, count }
    }
}
#[component]
fn OneTweak(path: String, tweak: Tweak, at: usize, count: usize) -> Element {
    let studio = use_context::<Studio>();
    let target = entry_of(studio, &tweak.setting);
    let becomes = { let path = path.clone(); EventHandler::new(move |value: String| studio.set(&format!("{path}.becomes"), &quoted(&value))) };
    rsx! {
        div { class: "step",
            div { class: "step-line",
                PickSetting { path: tweak.setting.clone(), put: { let path = path.clone(); move |entry: Entry| studio.edit("", |layout| {
                    _ = layout.change(&format!("{path}.setting").split('.').collect::<Vec<_>>(), &Change::Set(&quoted(&entry.path())));
                    _ = layout.change(&format!("{path}.becomes").split('.').collect::<Vec<_>>(), &Change::Set(&quoted(&entry.value.write())));
                }) } }
                Order { path: path.clone(), at, count }
            }
            if let Some(mut entry) = target {
                for value in [live::read(&entry.value, &tweak.becomes).unwrap_or(entry.value.clone())] {
                    Field { entry: { entry.value = value; entry.label = "becomes".into(); entry.clone() }, becomes }
                }
            }
        }
    }
}
type Idea = (&'static str, While, f64, f64, &'static [(&'static str, &'static str)]);
const MOODS: [Idea; 7] = [
    ("night", While::hours, 22.0, 7.0, &[("effects.bright", "0.7"), ("effects.warm", "0.5"), ("theme.shadowSize", "0")]),
    ("asleep without music", While::paused, 0.0, 0.0, &[("effects.colorful", "0.25"), ("back.blur", "14"), ("back.dim", "0.4")]),
    ("snow in the evening", While::hours, 18.0, 23.0, &[("effects.snow", "0.6")]),
    ("weekend", While::weekend, 0.0, 0.0, &[("effects.hue", "40"), ("effects.colorful", "1.3")]),
    ("nobody is looking", While::away, 0.0, 0.0, &[("effects.bright", "0.6"), ("effects.colorful", "0.5")]),
    ("small window", While::narrow, 0.0, 0.0, &[("window.margin", "0"), ("theme.radius", "8"), ("desk.room", "on")]),
    ("cinema", While::called, 0.0, 0.0, &[("effects.vignette", "0.8"), ("effects.grain", "0.2"), ("theme.glass", "#00000033"), ("back.dim", "0.55")]),
];
#[component]
pub fn Moods() -> Element {
    let studio = use_context::<Studio>();
    let count = studio.base.read().moods.len();
    rsx! {
        p { class: "hint", "While something is so, any settings can be different. Afterwards everything goes back by itself." }
        for at in 0..count { div { key: "{at}-{count}", class: "item", OneMood { at } } }
        More { path: "moods", label: "new look for a moment" }
        h4 { {say(studio, "ideas, click one to add it")} }
        div { class: "ideas",
            for (name , when , from , until , changes) in MOODS {
                button { key: "{name}", onclick: move |_| studio.edit("", |layout| layout.moods.push(Mood { name: name.into(), when, from, until, changes: changes.iter().map(|c| Tweak { setting: c.0.into(), becomes: c.1.into() }).collect(), ..Mood::default() })), {say(studio, name)} }
            }
        }
    }
}

/// Which animation something does, and when.
#[component]
pub fn Plays(path: String, plays: Vec<Play>, #[props(default)] lines: bool) -> Element {
    let count = plays.len();
    rsx! {
        for (at , play) in plays.into_iter().enumerate() {
            OnePlay { key: "{at}-{count}", path: "{path}.{at + 1}", play, at, count, lines }
        }
        More { path, label: if count == 0 { "add an animation" } else { "another one" } }
    }
}
#[component]
fn OnePlay(path: String, play: Play, at: usize, count: usize, lines: bool) -> Element {
    let studio = use_context::<Studio>();
    let mut open = use_signal(|| false);
    let layout = studio.base.read();
    let set = |key: &str| {
        let path = format!("{path}.{key}");
        EventHandler::new(move |value: String| studio.set(&path, &value))
    };
    let (when, which) = (set("when"), set("play"));
    let demo = anim::shorthand(&layout.animations, &Play { when: Cue::always, delay: 0.0, times: Some(0.0), stay: false, ..play.clone() }, layout.motion.speed, 0.0);
    let known = anim::find(&layout.animations, &play.play).is_some();
    let more = under(&path, &play).into_iter().filter(|e| !["when", "play"].contains(&e.leaf())).collect::<Vec<_>>();
    rsx! {
        div { class: "item",
            div { class: "step-line",
                span { class: "demo", title: "Point here to see it", i { style: "--try: {demo};" } }
                select { onchange: move |e| which.call(quoted(&e.value())),
                    if !known { option { value: play.play.clone(), selected: true, "{play.play}?" } }
                    if !layout.animations.is_empty() {
                        optgroup { label: "yours",
                            for a in layout.animations.iter() { option { value: a.name.clone(), selected: a.name == play.play, "{a.name}" } }
                        }
                    }
                    for (sort , title) in anim::SORTS {
                        optgroup { key: "{sort}", label: title,
                            for r in anim::ALL.iter().filter(|r| r.sort == sort) {
                                option { value: r.made.name.clone(), selected: r.made.name == play.play && !layout.animations.iter().any(|a| a.name == play.play), "{r.made.name}" }
                            }
                        }
                    }
                }
                Order { path: path.clone(), at, count }
            }
            // The words of a song only have one moment: when they are sung.
            if !lines { Choose { now: Some(play.when.id()), choices: Cue::NAMES, optional: false, set: when } }
            button { class: "link small-link", onclick: move |_| open.toggle(), if open() { "less" } else { "speed, delay and more" } }
            if open() { Fields { entries: more } }
        }
    }
}

/// Closes when anything else is clicked.
#[component]
pub fn Veil(onclick: EventHandler<()>) -> Element {
    rsx! { div { class: "veil", onpointerdown: move |_| onclick.call(()), oncontextmenu: move |e| { e.prevent_default(); onclick.call(()) } } }
}
