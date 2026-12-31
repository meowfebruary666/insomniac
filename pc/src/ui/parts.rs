//! Small pieces the widgets and the editor are made of.
use super::dress::{self, Dress};
use super::{css, encode, font};
use crate::anim;
use crate::home;
use crate::model::*;
use crate::setting::{Color, Setting};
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

/// Which symbols the user swapped for others.
#[derive(Clone, Copy)]
pub struct Swaps(pub Memo<HashMap<String, String>>);

/// A symbol by name, or any text or emoji.
#[component]
pub fn Symbol(#[props(into)] name: String) -> Element {
    // Any symbol can be another one everywhere, like in an icon theme.
    let swaps = use_context::<Swaps>().0;
    let name = swaps.read().get(&name).cloned().unwrap_or(name);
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
    let trim = &look.trim;
    let mut dress = Dress::new(trim, look.corners.unwrap_or(12.0));
    let mut shadows = vec![];
    // Someone who only says what kind of border wants to see one.
    if let Some(color) = look.border.or(trim.drawn().then(|| look.accent.or(look.text).unwrap_or(Color::hex(0xffffff, 0.5)))) {
        if trim.drawn() { dress.border(color, look.borderWidth, trim) } else { shadows.push(format!("inset 0 0 0 {}px {}", look.borderWidth, css(color))) }
    }
    shadows.extend(look.shadow.map(|c| dress::shadow(c, look.shadowSize, trim)));
    out += &dress.whole(shadows);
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
    let layout = studio.layout.read();
    let look = look.over(&layout.all.button, &ButtonLook::default());
    if look.hidden {
        return rsx! {};
    }
    let theme = &layout.theme;
    let mut style = format!("--size: calc({}px * var(--scale));", size * look.size.clamp(0.1, 6.0));
    let finish = look.finish.unwrap_or(theme.buttonMaterial);
    let shape = look.shape.unwrap_or(theme.buttonShape);
    style += &format!("--round: {};", round_of(shape));
    if let Some(fill) = look.fill {
        style += &format!("--fill: {}; --ink: {};", css(fill), css(fill.ink()));
    }
    if let Some(color) = look.color {
        style += &format!("--ink: {};", css(color));
    }
    if look.symbolSize != 1.0 { style += &format!("--sym: {};", look.symbolSize) }
    if look.thick != 2.0 { style += &format!("--stroke: {};", look.thick) }
    let mut dress = Dress::new(&look.trim, 12.0);
    if let Some(border) = look.border.or(look.trim.drawn().then_some(theme.accent)) { dress.border(border, look.borderWidth, &look.trim) }
    let glow = look.glow.map(|c| format!("0 0 calc(var(--size) * .5) {}", css(c)));
    let shadow = look.shadow.map(|c| dress::shadow(c, look.shadowSize, &look.trim));
    style += &dress.whole(glow.into_iter().chain(shadow).collect());
    style += &anim::style(&layout, &look.animate, &layout.motion.buttons, 0);
    let mut class = format!("press moves {}{}{}{}{}", made_of(finish), if on { " on" } else { "" }, if main { " main" } else { "" }, if look.words.is_empty() { "" } else { " worded" }, if look.solidSymbol { " filled" } else { "" });
    dress::state('o', &look.on, &mut class, &mut style);
    dress::state('h', &look.hover, &mut class, &mut style);
    dress::state('p', &look.pressed, &mut class, &mut style);
    style += &look.css;
    let hint = look.hint.clone().unwrap_or(label.clone());
    rsx! {
        button { class, style, aria_label: label, title: hint, onclick: move |_| onclick.call(()),
            Symbol { name: look.symbol.clone().filter(|s| !s.is_empty()).unwrap_or(symbol) }
            if !look.words.is_empty() { span { class: "press-words", "{look.words}" } }
        }
    }
}
fn round_of(shape: ButtonShape) -> &'static str {
    match shape { ButtonShape::circle => "50%", ButtonShape::rounded => "30%", ButtonShape::square => "4px" }
}

pub fn text_style(look: &TextLook) -> String {
    dress::text(look)
}
/// A few words with their own look. What the user says for all texts counts where this one says nothing.
#[component]
pub fn Line(look: TextLook, #[props(into)] text: String, #[props(into, default)] class: String, #[props(into, default)] style: String) -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let look = look.over(&layout.all.text, &TextLook::default());
    if look.hidden {
        return rsx! {};
    }
    let mut text = text;
    let most = look.most.max(0.0) as usize;
    if most > 0 && text.chars().count() > most {
        text = text.chars().take(most.saturating_sub(1)).collect::<String>().trim_end().to_string() + "…";
    }
    let text = format!("{}{text}{}", look.before, look.after);
    let moves = anim::style(&layout, &look.animate, &layout.motion.text, 0);
    let moving = if moves.is_empty() { "" } else { "moves" };
    let style = format!("{}{moves}{style}", dress::text(&look));
    if look.long == Long::scroll {
        return rsx! { span { class: "words marquee {moving} {class}", style, "data-speed": look.scroll, i { "data-text": text.clone(), "{text}" } } };
    }
    rsx! { span { class: "words {moving} {class}", style, "{text}" } }
}
/// One piece of text in a widget, with the user's own look for it.
#[component]
pub fn Words(widget: Widget, part: &'static str, #[props(into)] text: String, #[props(into, default)] class: String) -> Element {
    rsx! { Line { look: widget.options.texts.get(part).cloned().unwrap_or_default(), text, class } }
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
            style: format!("--part: {:.2}%; {style}", if high > low { (held().unwrap_or(value) - low) / (high - low) * 100.0 } else { 0.0 }),
            class,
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
    let studio = use_context::<Studio>();
    let look = look.over(&studio.layout.read().all.bar, &BarLook::default());
    let part = if most > 0.0 { (at / most * 100.0).clamp(0.0, 100.0) } else { 0.0 };
    let plain = look.style == BarStyle::line;
    // Blocks and letters say well enough how far it is, a knob on them has to be asked for.
    let knob = if plain || look.knob.is_some() || !look.knobText.is_empty() || look.style == BarStyle::wave { look.knobSize } else { 0.0 };
    let mut style = format!("--at: {part}%; --thick: {}px; --knob: {knob}px; --ends: {}; --knob-round: {};", look.thickness, look.round, round_of(look.knobShape));
    if let Some(color) = look.fill { style += &format!("--bar: {};", css(color)) }
    if let Some(color) = look.fill2 { style += &format!("--bar2: {};", css(color)) }
    if let Some(color) = look.track { style += &format!("--track: {};", css(color)) }
    if let Some(color) = look.knob { style += &format!("--knob-color: {};", css(color)) }
    if let Some(thick) = look.trackThickness { style += &format!("--track-thick: {thick}px;") }
    if let Some(color) = look.border { style += &format!("--knob-line: inset 0 0 0 2px {};", css(color)) }
    if let Some(color) = look.glow { style += &format!("filter: drop-shadow(0 0 6px {});", css(color)) }
    if !look.knobText.is_empty() {
        let svg = format!("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 20 20'><text x='10' y='16' text-anchor='middle' font-size='16'>{}</text></svg>", escape(&look.knobText));
        style += &format!("--knob-color: transparent; --knob-text: url(\"data:image/svg+xml,{}\");", encode(&svg));
    }
    let class = if look.knobHover { "bar shy" } else { "bar" };
    if plain {
        return rsx! { Slider { class, style, value: at, low: 0.0, high: most.max(0.001), label, moving, moved } };
    }
    let pieces = look.pieces.clamp(1.0, 400.0).round();
    rsx! {
        div { class: "bar-box", style: "{style} --one: {100.0 / pieces}%; --solid: {(1.0 - look.gap) * 100.0 / pieces}%;",
            if look.style == BarStyle::letters {
                svg { class: "bar-letters", dangerous_inner_html: letters(&look.letters, part / 100.0, pieces as usize) }
            } else {
                div { class: "bar-view {look.style.id()}", i {} i { class: "full" } }
            }
            Slider { class: "{class} over", value: at, low: 0.0, high: most.max(0.001), label, moving, moved }
        }
    }
}
fn escape(text: &str) -> String {
    text.replace('&', "&amp;").replace('<', "&lt;").replace('>', "&gt;")
}
/// `━━━━╸────`, stretched to fit.
fn letters(all: &str, part: f64, count: usize) -> String {
    let mut all = all.chars();
    let full = all.next().unwrap_or('━');
    let end = all.next().unwrap_or(full);
    let empty = all.next().unwrap_or(' ');
    let done = ((count - 1) as f64 * part).round() as usize;
    let many = |c: char, n: usize| escape(&c.to_string().repeat(n));
    format!("<text xml:space='preserve' x='0' y='50%' dominant-baseline='central' textLength='100%' lengthAdjust='spacingAndGlyphs'><tspan class='full'>{}{}</tspan><tspan>{}</tspan></text>", many(full, done), many(end, 1), many(empty, count - 1 - done))
}

#[component]
pub fn Art(address: String, #[props(into, default)] style: String) -> Element {
    // One that cannot be loaded is the same as none.
    let mut broken = use_signal(String::new);
    rsx! {
        div { class: "art", style,
            if address.is_empty() || *broken.read() == address { Symbol { name: "music" } } else { img { src: address.clone(), alt: "", draggable: false, onerror: move |_| broken.set(address.clone()) } }
        }
    }
}

/// One background: a colour, a gradient, moving light, the cover or the user's own file, and everything that can lie over it.
#[component]
pub fn Scenery(back: Backdrop) -> Element {
    let studio = use_context::<Studio>();
    let id = use_hook(rand::random::<u32>);
    let art = studio.music.queue.read().current().map(|e| e.track.art.clone()).unwrap_or_default();
    let (a, b, c) = (css(back.color), css(back.color2), css(back.color3));
    let mut filter = String::new();
    if back.blur > 0.0 { filter += &format!("blur({}px) ", back.blur) }
    if back.repaint > 0.0 { filter += &format!("url(#repaint-{id}) ") }
    for (name, value) in [("brightness", back.bright), ("contrast", back.contrast), ("saturate", back.colorful)] {
        if value != 1.0 { filter += &format!("{name}({value}) ") }
    }
    if back.hue != 0.0 { filter += &format!("hue-rotate({}deg) ", back.hue) }
    // It has to reach past the window wherever it moves or blurs, or its edges would be seen.
    let mut far = String::new();
    let past = back.blur + back.parallax;
    if past > 0.0 { far += &format!("inset: -{past}px;") }
    if !filter.is_empty() { far += &format!("filter: {};", filter.trim_end()) }
    if back.parallax > 0.0 { far += &format!("translate: calc(var(--mouse-x, 0) * {0}px) calc(var(--mouse-y, 0) * {0}px);", -back.parallax) }
    let mut moves = vec![];
    if back.drift > 0.0 { far += &format!("--drift: {};", 1.0 + back.drift * 0.3); moves.push("drifting 45s ease-in-out infinite alternate".to_string()) }
    if back.pulse > 0.0 { far += &format!("--pulse: {};", 1.0 + back.pulse * 0.06); moves.push("pulsing .62s ease-in-out infinite alternate var(--beat, paused)".into()) }
    if !moves.is_empty() { far += &format!("animation: {};", moves.join(", ")) }
    let place = format!("{}% {}%", back.placeX * 100.0, back.placeY * 100.0);
    let fit = match back.fit { Fit::cover => "cover", Fit::contain => "contain", Fit::stretch => "fill", Fit::own | Fit::tile => "none" };
    let mut shown = format!("object-fit: {fit}; object-position: {place};");
    if (back.zoom != 1.0 || back.flip) && back.fit != Fit::tile {
        shown += &format!("transform-origin: {place}; transform: scale({}, {});", back.zoom * if back.flip { -1.0 } else { 1.0 }, back.zoom);
    }
    let over = if back.kind == BackKind::pattern && back.pattern == Pattern::none { Pattern::dots } else { back.pattern };
    let over = dress::pattern(over, back.patternColor, back.patternSize, back.patternAngle);
    rsx! {
        div { class: "scenery", style: "background: {a};",
            if back.repaint > 0.0 { svg { class: "lens", dangerous_inner_html: repaint(&format!("repaint-{id}"), back.repaint, &studio.layout.read()) } }
            div { class: "whole", style: far,
                match back.kind {
                    BackKind::color | BackKind::pattern => rsx! {},
                    BackKind::gradient => rsx! { div { class: "whole", style: "background: linear-gradient({back.angle}deg, {a}, {b}, {c});" } },
                    BackKind::aurora => {
                        let pace = if back.speed > 0.0 { 40.0 / back.speed } else { 0.0 };
                        let play = if back.speed > 0.0 { "running" } else { "paused" };
                        rsx! { div { class: "aurora whole", style: "--a: {a}; --b: {b}; --c: {c}; --pace: {pace}s; --play: {play};", i {} i {} i {} } }
                    }
                    BackKind::cover if art.is_empty() => rsx! { div { class: "whole", style: "background: linear-gradient({back.angle}deg, {a}, {b}, {c});" } },
                    BackKind::cover => rsx! { img { class: "whole", style: shown, src: art, alt: "" } },
                    BackKind::scene => rsx! { Drawn { back: back.clone() } },
                    BackKind::file => rsx! { Slides { back: back.clone(), style: shown } },
                }
            }
            if let Some(color) = back.tint { div { class: "whole", style: "background: {css(color)}; mix-blend-mode: {dress::blend(back.tintHow)};" } }
            if let Some((picture, size)) = over { div { class: "whole", style: "background-image: {picture}; background-size: {size};" } }
            if back.dim > 0.0 { div { class: "whole", style: "background: rgb(0 0 0 / {back.dim});" } }
        }
    }
}
/// Every shade of a picture becomes the colour of the scheme that is as light.
fn repaint(id: &str, much: f64, layout: &Layout) -> String {
    let all = layout.palette.colors();
    let mut ramp = [all[0], all[2], all[4], layout.theme.accent.with(1.0), all[5]];
    ramp.sort_by(|a, b| a.luminance().total_cmp(&b.luminance()));
    let table = |part: fn(&Color) -> f64| ramp.iter().map(|c| format!("{:.3}", part(c))).collect::<Vec<_>>().join(" ");
    let much = much.clamp(0.0, 1.0);
    format!(
        "<filter id='{id}' x='0' y='0' width='1' height='1' color-interpolation-filters='sRGB'><feColorMatrix type='saturate' values='0'/><feComponentTransfer result='new'><feFuncR type='table' tableValues='{}'/><feFuncG type='table' tableValues='{}'/><feFuncB type='table' tableValues='{}'/></feComponentTransfer><feComposite in='new' in2='SourceGraphic' operator='arithmetic' k2='{much}' k3='{}'/></filter>",
        table(|c| c.r), table(|c| c.g), table(|c| c.b), 1.0 - much
    )
}
impl Backdrop {
    /// The picture, and the ones that take turns with it.
    pub fn shots(&self) -> Vec<String> {
        self.file.iter().chain(self.pictures.iter().filter_map(|p| p.file.as_ref())).filter(|f| !f.is_empty()).cloned().collect()
    }
}
/// The picture that is shown, and under it the one before, for as long as the new one takes to come.
#[component]
fn Slides(back: Backdrop, style: String) -> Element {
    let studio = use_context::<Studio>();
    let all = back.shots();
    let mut seen = use_hook(|| CopyValue::new((String::new(), String::new())));
    let Some(file) = all.get((studio.picture)() % all.len().max(1)).cloned() else { return rsx! {} };
    if seen.peek().1 != file {
        let before = std::mem::take(&mut seen.write().1);
        seen.set((before, file));
    }
    let (before, now) = seen.peek().clone();
    let swap = if before.is_empty() { String::new() } else { format!("swap-{}", back.swap.id()) };
    let long = format!("--long: {}s;", if back.swap == Swap::none { 0.0 } else { back.swapSeconds });
    rsx! {
        for (class , file) in [(String::new(), before), (swap, now)] {
            if !file.is_empty() {
                div { key: "{file}", class: "whole {class}", style: long.clone(),
                    if home::is_video(&file) {
                        video { class: "whole", style: style.clone(), src: home::address(&file), autoplay: true, muted: true, r#loop: true }
                    } else if back.fit == Fit::tile {
                        div { class: "whole", style: "background: url(\"{home::address(&file)}\") {back.placeX * 100.0}% {back.placeY * 100.0}% / {back.zoom * 25.0}%;" }
                    } else {
                        img { class: "whole", style: style.clone(), src: home::address(&file), alt: "" }
                    }
                }
            }
        }
    }
}

/// Its own component, so it is only drawn again when it really is another place.
#[component]
fn Drawn(back: Backdrop) -> Element {
    rsx! { div { class: "drawn whole", dangerous_inner_html: crate::scene::draw(&back) } }
}
/// Petals, leaves, embers and whatever else comes down. page.js moves them.
#[component]
fn Falling(look: Effects) -> Element {
    rsx! {
        canvas { class: "falls whole", style: "color: {css(look.fallsColor)};", "data-kind": look.falls.id(), "data-text": look.fallsText, "data-many": look.fallsMany, "data-size": look.fallsSize, "data-speed": look.fallsSpeed, "data-wind": look.fallsWind }
    }
}
/// Snow and rain fall behind the widgets, the old screen lies over all of it.
#[component]
pub fn Weather() -> Element {
    let look = use_context::<Studio>().layout.read().effects.clone();
    rsx! {
        if look.snow > 0.0 { div { class: "snow", style: "opacity: {0.35 + look.snow * 0.65}; --flake: {css(look.weatherColor)}; --many: {1.5 - look.snow};", i {} i {} i {} } }
        if look.rain > 0.0 { div { class: "rain", style: "opacity: {0.2 + look.rain * 0.6}; --flake: {css(look.weatherColor)}; --many: {1.5 - look.rain};", i {} i {} } }
        if look.falls != Falls::nothing && !look.fallsFront { Falling { look } }
    }
}
#[component]
pub fn OldScreen() -> Element {
    let look = use_context::<Studio>().layout.read().effects.clone();
    let (line, size) = ((look.scanSize / 3.0).max(1.0), look.scanSize.max(2.0));
    rsx! {
        div { class: "old-screen",
            if look.falls != Falls::nothing && look.fallsFront { Falling { look: look.clone() } }
            if look.grain > 0.0 { div { class: "grain", style: "opacity: {look.grain * 0.5};" } }
            if look.scanlines > 0.0 { div { style: "opacity: {look.scanlines * 0.6}; background: repeating-linear-gradient(#0000 0 {size - line}px, #000a {size - line}px {size}px);" } }
            if look.vignette > 0.0 { div { class: "vignette", style: "opacity: {look.vignette};" } }
            if look.flicker > 0.0 { div { class: "flicker", style: "--dark: {look.flicker * 0.3};" } }
            if look.warm > 0.0 { div { style: "background: rgb(255 172 92 / {look.warm * 0.75}); mix-blend-mode: multiply;" } }
            if look.curve > 0.0 { div { class: "tube", style: "--curve-by: {look.curve};" } }
            if look.duo > 0.0 || look.levels >= 2.0 { svg { class: "lens", dangerous_inner_html: duo(&look) } }
            if look.split > 0.0 { svg { class: "lens", dangerous_inner_html: split(look.split) } }
        }
    }
}
/// Only so many shades of every colour, and then only the way from one colour to another.
fn duo(look: &Effects) -> String {
    let mut inside = String::new();
    if look.levels >= 2.0 {
        let count = look.levels.round();
        let table = (0..count as usize).map(|n| format!("{:.3}", n as f64 / (count - 1.0))).collect::<Vec<_>>().join(" ");
        inside += &format!("<feComponentTransfer result='few'>{}</feComponentTransfer>", ["R", "G", "B"].map(|c| format!("<feFunc{c} type='discrete' tableValues='{table}'/>")).concat());
    }
    if look.duo > 0.0 {
        let (dark, light) = (look.duoDark, look.duoLight);
        let ways = [("R", dark.r, light.r), ("G", dark.g, light.g), ("B", dark.b, light.b)].map(|(c, a, b)| format!("<feFunc{c} type='table' tableValues='{a:.3} {b:.3}'/>")).concat();
        let from = if look.levels >= 2.0 { "few" } else { "SourceGraphic" };
        inside += &format!("<feColorMatrix in='{from}' type='saturate' values='0'/><feComponentTransfer result='two'>{ways}</feComponentTransfer><feComposite in='two' in2='{from}' operator='arithmetic' k1='0' k2='{0}' k3='{1}' k4='0'/>", look.duo.min(1.0), 1.0 - look.duo.min(1.0));
    }
    format!("<filter id='duo' x='0' y='0' width='1' height='1' color-interpolation-filters='sRGB'>{inside}</filter>")
}
/// Red goes left and blue goes right, like a badly set screen.
fn split(far: f64) -> String {
    format!("<filter id='split' x='0' y='0' width='1' height='1' color-interpolation-filters='sRGB'><feColorMatrix in='SourceGraphic' values='1 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 0' result='r'/><feOffset in='r' dx='{}' result='r'/><feColorMatrix in='SourceGraphic' values='0 0 0 0 0 0 1 0 0 0 0 0 0 0 0 0 0 0 1 0' result='g'/><feColorMatrix in='SourceGraphic' values='0 0 0 0 0 0 0 0 0 0 0 0 1 0 0 0 0 0 1 0' result='b'/><feOffset in='b' dx='{far}' result='b'/><feBlend in='r' in2='g' mode='screen' result='rg'/><feBlend in='rg' in2='b' mode='screen'/></filter>", -far)
}
/// What is done to every pixel of the app at once.
pub fn over_everything(look: &Effects) -> String {
    let mut out = String::new();
    if look.split > 0.0 { out += "url(#split) " }
    if look.duo > 0.0 || look.levels >= 2.0 { out += "url(#duo) " }
    for (name, value, normal) in [("brightness", look.bright, 1.0), ("contrast", look.contrast, 1.0), ("saturate", look.colorful, 1.0), ("sepia", look.sepia, 0.0), ("invert", look.invert, 0.0)] {
        if value != normal { out += &format!("{name}({value}) ") }
    }
    if look.hue != 0.0 { out += &format!("hue-rotate({}deg) ", look.hue) }
    if out.is_empty() { out } else { format!("filter: {};", out.trim_end()) }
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
