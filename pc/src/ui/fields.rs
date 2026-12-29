//! One control for every sort of setting. Nothing here knows what it is changing; the settings describe themselves.
use super::parts::*;
use crate::anim;
use crate::desk::DESKTOPS;
use crate::home;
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
const OURS: [&str; 9] = ["rounded", "system", "serif", "mono", "jetbrains", "oswald", "russo", "pixel", "segments"];
/// A text that is written into the config as it is.
fn quoted(text: &str) -> String {
    serde_json::to_string(text).unwrap_or_default()
}

#[component]
pub fn Fields(entries: Vec<Entry>) -> Element {
    rsx! {
        for entry in entries {
            Field { key: "{entry.path()}", entry }
        }
    }
}
#[component]
pub fn Group(#[props(into)] title: String, #[props(default)] open: bool, #[props(default)] symbol: Option<String>, children: Element) -> Element {
    let title = say(use_context::<Studio>(), &title);
    // The insides are only made once they are looked at.
    let mut shown = use_signal(|| open);
    rsx! {
        section { class: if shown() { "group open" } else { "group" },
            button { class: "group-title", aria_expanded: shown(), onclick: move |_| shown.toggle(),
                if let Some(name) = symbol { Symbol { name } }
                span { "{title}" }
                Symbol { name: "chevron-down" }
            }
            if shown() { div { class: "group-body", {children} } }
        }
    }
}

#[component]
pub fn Field(entry: Entry) -> Element {
    let studio = use_context::<Studio>();
    let path = entry.path();
    let set = {
        let path = path.clone();
        EventHandler::new(move |value: String| studio.set(&path, &value))
    };
    let unset = entry.optional && entry.value.write() == "same";
    let leaf = entry.leaf().to_string();
    let wide = matches!(leaf.as_str(), "code" | "css" | "art" | "facts");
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
                "file" => rsx! { FileField { file: text, put } },
                "symbol" => rsx! { SymbolField { symbol: text, put } },
                "keys" => rsx! { KeyField { keys: text, put } },
                "code" | "css" => rsx! { TextBox { long: true, value: text, placeholder: if leaf == "css" { "box-shadow: 0 0 40px hotpink;" } else { "<b>hello</b>" }, put } },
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
            }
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
    let layout = studio.layout.read();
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
            if step.action == Action::message {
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

/// A button's own look and its own animations.
#[component]
pub fn ButtonFields(path: String, look: ButtonLook) -> Element {
    rsx! {
        Fields { entries: under(&path, &ButtonLook { animate: vec![], ..look.clone() }) }
        Group { title: "its animations", symbol: "clapperboard", Plays { path: "{path}.animate", plays: look.animate } }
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
    let layout = studio.layout.read();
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
