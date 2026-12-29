//! Small pieces the widgets and the editor are made of.
use super::{css, encode, font};
use crate::anim;
use crate::home;
use crate::model::*;
use crate::setting::Color;
use crate::studio::Studio;
use dioxus::prelude::*;
use std::collections::HashMap;
use std::sync::LazyLock;

pub static ICONS: LazyLock<Vec<(&str, &str)>> = LazyLock::new(|| include_str!("../../assets/icons.txt").lines().filter_map(|l| l.split_once('\t')).collect());
static BY_NAME: LazyLock<HashMap<&str, &str>> = LazyLock::new(|| {
    // The iPhone calls its symbols something else.
    const PHONE: [(&str, &str); 34] = [
        ("play.fill", "play"), ("pause.fill", "pause"), ("forward.fill", "skip-forward"), ("backward.fill", "skip-back"), ("heart.fill", "heart"), ("star.fill", "star"),
        ("magnifyingglass", "search"), ("music.note", "music"), ("music.note.list", "list-music"), ("list.bullet", "list"), ("clock.arrow.circlepath", "history"), ("goforward", "rotate-cw"),
        ("gobackward", "rotate-ccw"), ("dice.fill", "dices"), ("moon.zzz.fill", "moon-star"), ("moon.fill", "moon"), ("arrow.right", "arrow-right"), ("chevron.right", "chevron-right"),
        ("chevron.left", "chevron-left"), ("house.fill", "house"), ("square.grid.3x3.fill", "layout-grid"), ("square.grid.2x2", "layout-grid"), ("tray.fill", "inbox"), ("paintpalette.fill", "palette"),
        ("bookmark.fill", "bookmark"), ("paintbrush.fill", "paintbrush"), ("speaker.wave.2", "volume-2"), ("speaker.wave.2.fill", "volume-2"), ("sun.max.fill", "sun"), ("bolt.fill", "zap"),
        ("flame.fill", "flame"), ("pawprint.fill", "paw-print"), ("headphones", "headphones"), ("sparkles", "sparkles"),
    ];
    let mut all: HashMap<&str, &str> = ICONS.iter().copied().collect();
    for (phone, own) in PHONE {
        if let Some(icon) = all.get(own).copied() {
            all.insert(phone, icon);
        }
    }
    all
});
pub fn icon(name: &str) -> Option<&'static str> {
    BY_NAME.get(name).copied()
}

/// A symbol by name, or any text or emoji.
#[component]
pub fn Symbol(#[props(into)] name: String) -> Element {
    match icon(&name) {
        Some(inside) => rsx! { svg { class: "symbol", view_box: "0 0 24 24", dangerous_inner_html: inside } },
        None => rsx! { span { class: "symbol text", "{name}" } },
    }
}

/// What a finish looks like, as a class.
pub fn made_of(finish: Finish) -> &'static str {
    ["glass", "glass clear", "solid", "bare"][finish as usize]
}

/// How a part of the app itself looks: what to add to its class and its style.
pub fn surface(look: &Surface) -> (&'static str, String) {
    let mut out = String::new();
    let mut class = "";
    if let Some(fill) = look.fill { out += &format!("--glass: {0}; background: {0};", css(fill)) }
    match look.finish {
        Some(Finish::none) => out += "background: none; -webkit-backdrop-filter: none; backdrop-filter: none; box-shadow: none;",
        Some(Finish::solid) => out += &format!("background: {}; -webkit-backdrop-filter: none; backdrop-filter: none;", css(look.fill.unwrap_or(Color::hex(0x1b1a1e, 1.0)).with(1.0))),
        Some(kind) => {
            class = "glass";
            let blur = if kind == Finish::clear { 5 } else { 22 };
            out += &format!("background: var(--glass); -webkit-backdrop-filter: blur({blur}px) saturate(1.5); backdrop-filter: blur({blur}px) saturate(1.5);");
        }
        None => {}
    }
    if let Some(blur) = look.blur { out += &format!("-webkit-backdrop-filter: blur({blur}px) saturate(1.4); backdrop-filter: blur({blur}px) saturate(1.4);") }
    if let Some(color) = look.text { out += &format!("--text: {0}; --icon: {0}; --ed-text: {0}; color: {0};", css(color)) }
    if let Some(color) = look.accent { out += &format!("--accent: {0}; --on-accent: {1}; --ed-accent: {0}; --ed-on: {1};", css(color), css(color.ink())) }
    if let Some(name) = &look.font { out += &format!("--font: {0}; --title-font: {0}; font-family: {0};", font(name)) }
    if let Some(size) = look.size { out += &format!("font-size: {size}px;") }
    if let Some(corners) = look.corners { out += &format!("--radius: {corners}px; border-radius: {corners}px;") }
    if let Some(padding) = look.padding { out += &format!("--inside: {padding}px;") }
    if let Some(gap) = look.gap { out += &format!("--gap: {gap}px;") }
    if look.border.is_some() || look.shadow.is_some() {
        let shadow = look.shadow.map(|c| format!("0 {}px {}px {}", look.shadowSize / 3.0, look.shadowSize * 1.5, css(c)));
        let border = look.border.map(|c| format!("inset 0 0 0 {}px {}", look.borderWidth, css(c)));
        out += &format!("box-shadow: {};", shadow.into_iter().chain(border).collect::<Vec<_>>().join(", "));
    }
    if look.solid != 1.0 { out += &format!("opacity: {};", look.solid) }
    if look.turn != 0.0 { out += &format!("rotate: {}deg;", look.turn) }
    out += &look.css;
    (class, out)
}

/// The user's own word for something the app says in its menus and its editor.
pub fn say(studio: Studio, text: &str) -> String {
    studio.layout.read().chrome.renames.iter().find(|r| r.name == text).map_or(text, |r| r.to.as_str()).to_string()
}

/// A round, rounded or square button. Every one can have its own symbol, colours, border and size.
#[component]
pub fn Press(look: ButtonLook, #[props(into)] symbol: String, #[props(into)] label: String, size: f64, #[props(default)] on: bool, #[props(default)] main: bool, onclick: EventHandler<()>) -> Element {
    let studio = use_context::<Studio>();
    if look.hidden {
        return rsx! {};
    }
    let theme = studio.layout.read().theme.clone();
    let mut style = format!("--size: calc({}px * var(--scale));", size * look.size.clamp(0.1, 6.0));
    let finish = look.finish.unwrap_or(theme.buttonMaterial);
    let shape = look.shape.unwrap_or(theme.buttonShape);
    let round = match shape { ButtonShape::circle => "50%", ButtonShape::rounded => "30%", ButtonShape::square => "4px" };
    style += &format!("--round: {round};");
    if let Some(fill) = look.fill {
        style += &format!("--fill: {}; --ink: {};", css(fill), css(fill.ink()));
    }
    if let Some(color) = look.color {
        style += &format!("--ink: {};", css(color));
    }
    if let Some(border) = look.border {
        style += &format!("border: {}px solid {};", look.borderWidth, css(border));
    }
    if let Some(glow) = look.glow {
        style += &format!("box-shadow: 0 0 calc(var(--size) * .5) {};", css(glow));
    }
    {
        let layout = studio.layout.read();
        style += &anim::style(&layout, &look.animate, &layout.motion.buttons, 0);
    }
    style += &look.css;
    let class = format!("press moves {}{}{}{}", made_of(finish), if on { " on" } else { "" }, if main { " main" } else { "" }, if look.words.is_empty() { "" } else { " worded" });
    rsx! {
        button { class, style, aria_label: label.clone(), title: label, onclick: move |_| onclick.call(()),
            Symbol { name: look.symbol.clone().filter(|s| !s.is_empty()).unwrap_or(symbol) }
            if !look.words.is_empty() { span { class: "press-words", "{look.words}" } }
        }
    }
}

pub fn text_style(look: &TextLook) -> String {
    let mut out = String::new();
    if let Some(color) = look.color { out += &format!("color: {};", css(color)) }
    if let Some(name) = &look.font { out += &format!("font-family: {};", font(name)) }
    if look.size != 1.0 { out += &format!("--size: {};", look.size) }
    if look.bold != 0.0 { out += &format!("--more: {};", look.bold) }
    if look.italic { out += "font-style: italic;" }
    if look.underline { out += "text-decoration: underline;" }
    if look.spacing != 0.0 { out += &format!("letter-spacing: {}px;", look.spacing) }
    if look.letters != Letters::normal { out += &format!("text-transform: {};", look.letters.id()) }
    if let Some(glow) = look.glow { out += &format!("text-shadow: 0 0 8px {0}, 0 0 18px {0};", css(glow)) }
    out
}
/// One piece of text in a widget, with the user's own look for it.
#[component]
pub fn Words(widget: Widget, part: &'static str, #[props(into)] text: String, #[props(into, default)] class: String) -> Element {
    let look = widget.options.texts.get(part).cloned().unwrap_or_default();
    if look.hidden {
        return rsx! {};
    }
    rsx! { span { class: "words {class}", style: text_style(&look), "{text}" } }
}

/// A text box that is never written to while someone types in it. The app is always a moment behind the
/// keys, so writing the text back would swallow letters.
#[component]
pub fn TextBox(
    #[props(into)] value: String,
    #[props(into, default)] class: String,
    #[props(into, default)] style: String,
    #[props(into, default)] placeholder: String,
    #[props(into, default)] label: String,
    #[props(default)] focus: bool,
    #[props(default)] long: bool,
    put: EventHandler<String>,
    #[props(default)] enter: EventHandler<()>,
) -> Element {
    let mut typed = use_hook(|| CopyValue::new(value.clone()));
    let mut round = use_hook(|| CopyValue::new(0));
    let mut start = use_hook(|| CopyValue::new(value.clone()));
    let mut typing = use_signal(|| false);
    if !typing() && *typed.peek() != value {
        typed.set(value.clone());
        start.set(value);
        round += 1;
    }
    let oninput = move |e: FormEvent| {
        typed.set(e.value());
        put.call(e.value());
    };
    let first = start.peek().clone();
    let label = if label.is_empty() { placeholder.clone() } else { label };
    rsx! {
        for round in [*round.peek()] {
            if long {
                textarea { key: "{round}", class: class.clone(), spellcheck: false, placeholder: placeholder.clone(), aria_label: label.clone(), initial_value: first.clone(), oninput, onfocus: move |_| typing.set(true), onblur: move |_| typing.set(false) }
            } else {
                input {
                    key: "{round}",
                    r#type: "text",
                    class: class.clone(),
                    style: style.clone(),
                    spellcheck: false,
                    autocomplete: "off",
                    autofocus: focus,
                    placeholder: placeholder.clone(),
                    aria_label: label.clone(),
                    initial_value: first.clone(),
                    oninput,
                    onfocus: move |_| typing.set(true),
                    onblur: move |_| typing.set(false),
                    onkeydown: move |e| if e.key() == dioxus::html::input_data::keyboard_types::Key::Enter { enter.call(()) },
                }
            }
        }
    }
}
/// The same for sliders: while one is held it moves by itself, and jerks if it is told where it was.
#[component]
pub fn Slider(
    value: f64,
    low: f64,
    high: f64,
    #[props(into, default = "any".to_string())] step: String,
    #[props(into, default)] class: String,
    #[props(into, default)] style: String,
    #[props(into)] label: String,
    moving: EventHandler<f64>,
    #[props(default)] moved: EventHandler<f64>,
) -> Element {
    let mut held = use_signal(|| None::<f64>);
    rsx! {
        input {
            class,
            style,
            r#type: "range",
            min: low,
            max: high,
            step,
            value: "{held().unwrap_or(value)}",
            aria_label: label.clone(),
            title: label,
            onpointerdown: move |_| held.set(Some(value)),
            oninput: move |e| _ = e.value().parse().map(|v| moving.call(v)),
            onchange: move |e| {
                held.set(None);
                _ = e.value().parse().map(|v| moved.call(v));
            },
            onpointerup: move |_| held.set(None),
        }
    }
}

/// Progress or volume.
#[component]
pub fn Bar(look: BarLook, at: f64, most: f64, #[props(into)] label: String, moving: EventHandler<f64>, moved: EventHandler<f64>) -> Element {
    let part = if most > 0.0 { (at / most * 100.0).clamp(0.0, 100.0) } else { 0.0 };
    let mut style = format!("--at: {part}%; --thick: {}px; --knob: {}px;", look.thickness, look.knobSize);
    if let Some(color) = look.fill { style += &format!("--bar: {};", css(color)) }
    if let Some(color) = look.track { style += &format!("--track: {};", css(color)) }
    if let Some(color) = look.knob { style += &format!("--knob-color: {};", css(color)) }
    rsx! { Slider { class: "bar", style, value: at, low: 0.0, high: most.max(0.001), label, moving, moved } }
}

#[component]
pub fn Art(address: String) -> Element {
    // One that cannot be loaded is the same as none.
    let mut broken = use_signal(String::new);
    rsx! {
        div { class: "art",
            if address.is_empty() || *broken.read() == address { Symbol { name: "music" } } else { img { src: address.clone(), alt: "", draggable: false, onerror: move |_| broken.set(address.clone()) } }
        }
    }
}

/// One background: a colour, a gradient, moving light, the cover or the user's own file.
#[component]
pub fn Scenery(back: Backdrop) -> Element {
    let studio = use_context::<Studio>();
    let art = studio.music.queue.read().current().map(|e| e.track.art.clone()).unwrap_or_default();
    let (a, b, c) = (css(back.color), css(back.color2), css(back.color3));
    let soft = if back.blur > 0.0 { format!("filter: blur({0}px); inset: -{0}px;", back.blur) } else { String::new() };
    let file = back.file.clone().unwrap_or_default();
    rsx! {
        div { class: "scenery", style: "background: {a};",
            match back.kind {
                BackKind::color => rsx! {},
                BackKind::gradient => rsx! { div { class: "whole", style: "background: linear-gradient({back.angle}deg, {a}, {b}, {c});" } },
                BackKind::aurora => {
                    let pace = if back.speed > 0.0 { 40.0 / back.speed } else { 0.0 };
                    let play = if back.speed > 0.0 { "running" } else { "paused" };
                    rsx! { div { class: "aurora whole", style: "--a: {a}; --b: {b}; --c: {c}; --pace: {pace}s; --play: {play}; {soft}", i {} i {} i {} } }
                }
                BackKind::cover if art.is_empty() => rsx! { div { class: "whole", style: "background: linear-gradient({back.angle}deg, {a}, {b}, {c});" } },
                BackKind::cover => rsx! { img { class: "whole", style: soft, src: art, alt: "" } },
                BackKind::scene => rsx! { Drawn { back: back.clone(), soft } },
                BackKind::file if file.is_empty() => rsx! {},
                BackKind::file if home::is_video(&file) => rsx! { video { class: "whole", style: soft, src: home::address(&file), autoplay: true, muted: true, r#loop: true } },
                BackKind::file => rsx! { img { class: "whole", style: soft, src: home::address(&file), alt: "" } },
            }
            if back.dim > 0.0 { div { class: "whole", style: "background: rgb(0 0 0 / {back.dim});" } }
        }
    }
}

/// Its own component, so it is only drawn again when it really is another place.
#[component]
fn Drawn(back: Backdrop, soft: String) -> Element {
    rsx! { div { class: "drawn whole", style: soft, dangerous_inner_html: crate::scene::draw(&back) } }
}
/// Snow and rain fall behind the widgets, the old screen lies over all of it.
#[component]
pub fn Weather() -> Element {
    let look = use_context::<Studio>().layout.read().effects.clone();
    rsx! {
        if look.snow > 0.0 { div { class: "snow", style: "opacity: {0.35 + look.snow * 0.65}; --flake: {css(look.weatherColor)}; --many: {1.5 - look.snow};", i {} i {} i {} } }
        if look.rain > 0.0 { div { class: "rain", style: "opacity: {0.2 + look.rain * 0.6}; --flake: {css(look.weatherColor)}; --many: {1.5 - look.rain};", i {} i {} } }
    }
}
#[component]
pub fn OldScreen() -> Element {
    let look = use_context::<Studio>().layout.read().effects.clone();
    rsx! {
        div { class: "old-screen",
            if look.grain > 0.0 { div { class: "grain", style: "opacity: {look.grain * 0.5};" } }
            if look.scanlines > 0.0 { div { class: "scanlines", style: "opacity: {look.scanlines * 0.6};" } }
            if look.vignette > 0.0 { div { class: "vignette", style: "opacity: {look.vignette};" } }
            if look.flicker > 0.0 { div { class: "flicker", style: "--dark: {look.flicker * 0.3};" } }
        }
    }
}

/// Bends what is behind the glass at its edges, like a real lens. Only Chromium can do this, which is what Windows has.
#[component]
pub fn Lens(id: String, w: f64, h: f64, radius: f64, bend: f64) -> Element {
    let edge = (w.min(h) * 0.12).clamp(4.0, 22.0);
    let map = format!(
        "<svg xmlns='http://www.w3.org/2000/svg' width='{w}' height='{h}'><defs><linearGradient id='x'><stop offset='0' stop-color='#000'/><stop offset='1' stop-color='#f00'/></linearGradient><linearGradient id='y' x2='0' y2='1'><stop offset='0' stop-color='#000'/><stop offset='1' stop-color='#00f'/></linearGradient><filter id='s'><feGaussianBlur stdDeviation='{soft}'/></filter></defs><rect width='100%' height='100%' fill='#000'/><rect width='100%' height='100%' rx='{radius}' fill='url(#x)'/><rect width='100%' height='100%' rx='{radius}' fill='url(#y)' style='mix-blend-mode:screen'/><rect x='{edge}' y='{edge}' width='{iw}' height='{ih}' rx='{radius}' fill='#800080' filter='url(#s)'/></svg>",
        soft = edge * 0.6,
        iw = (w - edge * 2.0).max(1.0),
        ih = (h - edge * 2.0).max(1.0),
    );
    let filter = format!(
        "<filter id='{id}' x='0' y='0' width='{w}' height='{h}' filterUnits='userSpaceOnUse' primitiveUnits='userSpaceOnUse' color-interpolation-filters='sRGB'><feImage href=\"data:image/svg+xml,{}\" x='0' y='0' width='{w}' height='{h}' result='map' preserveAspectRatio='none'/><feDisplacementMap in='SourceGraphic' in2='map' scale='{}' xChannelSelector='R' yChannelSelector='B'/></filter>",
        encode(&map).replace('\'', "%27"),
        -bend * 1.6,
    );
    rsx! { svg { class: "lens", dangerous_inner_html: filter } }
}

#[component]
pub fn Cat(fur: Color, lines: Color) -> Element {
    let style = format!("--fur: {}; --lines: {};", css(fur), css(lines));
    rsx! { svg { class: "cat", style, view_box: "0 0 200 180", dangerous_inner_html: CAT } }
}
const CAT: &str = "<path class='tail' d='M150 150c34 2 42-24 30-44-6-10-20-4-14 6 8 14-2 22-22 18z'/><g class='body'><path d='M42 150c0-34 22-52 56-52s56 18 56 52c0 14-20 20-56 20s-56-6-56-20z'/></g><g class='head'><path d='M44 92c-4-22-4-44 0-62l26 18c16-6 40-6 56 0l26-18c4 18 4 40 0 62-4 24-26 36-54 36s-50-12-54-36z'/><g class='face'><path class='shut' d='M66 86q8 8 16 0M114 86q8 8 16 0'/><g class='open'><circle cx='74' cy='84' r='6'/><circle cx='122' cy='84' r='6'/></g><path d='M88 100q5 6 10 0q5 6 10 0M98 96v4'/><path d='M94 94h8l-4 4z' class='nose'/><path d='M36 92l-18-4M36 100l-18 4M160 92l18-4M160 100l18 4' class='whiskers'/></g></g><g class='paws'><path d='M66 168c0-10 18-10 18 0M112 168c0-10 18-10 18 0'/></g>";

/// Every font on this computer. Reading them can take seconds, so it happens on the side as the app starts.
pub static FONTS: GlobalSignal<Vec<String>> = Signal::global(Vec::new);
pub fn system_fonts() -> Vec<String> {
    let mut all = fontdb::Database::new();
    all.load_system_fonts();
    let mut names: Vec<String> = all.faces().filter_map(|f| f.families.first().map(|n| n.0.clone())).filter(|n| !n.starts_with('.')).collect();
    names.sort_by_key(|n| n.to_lowercase());
    names.dedup();
    names
}
