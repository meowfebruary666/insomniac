pub mod board;
pub mod dress;
pub mod fields;
pub mod panel;
pub mod parts;
pub mod system;
pub mod toys;
pub mod widgets;

use crate::anim;
use crate::home;
use crate::model::*;
use crate::model::Action;
use crate::player::{Music, State};
use crate::search::{Source, cover_color};
use crate::setting::{Color, Value as Setting, entries};
use crate::studio::{Popup, Studio, presses, tidy_keys};
use dioxus::desktop::{HotKeyState, tao::window::ResizeDirection, window};
use dioxus::html::HasFileData;
use crate::setting::Now;
use dioxus::prelude::*;
use parts::*;
use serde_json::Value;
use std::time::Duration;
use tokio::time::sleep;

const STYLE: &str = concat!(include_str!("../../assets/xterm.css"), include_str!("../../assets/style.css"));

#[component]
pub fn App() -> Element {
    let music = use_context_provider(Music::new);
    let studio = use_context_provider(|| Studio::new(music));
    use_context_provider(|| Swaps(Memo::new(move || studio.layout.read().symbols.swaps.iter().filter(|s| !s.name.is_empty() && !s.to.is_empty()).map(|s| (s.name.clone(), s.to.clone())).collect())));
    use_hook(|| listen(studio));
    follow(studio);

    let layout = studio.layout.read();
    let beat = if (music.state)() == State::Playing { "running" } else { "paused" };
    let vars = format!("{} --beat: {beat}; {}", root_vars(&layout, (studio.cover)()), over_everything(&layout.effects));
    let arranging = (studio.arranging)();
    // Only the first press of every shortcut that works right now. While one is half typed, every key counts.
    let mode = (studio.mode)();
    let keys = layout.keys.iter().filter(|k| k.mode.trim() == mode).filter_map(|k| presses(&k.keys).split(' ').next().map(String::from)).collect::<Vec<_>>().join(" ");
    let (locked, booting) = ((studio.locked)(), (studio.booting)() > 0);
    let controls = layout.controls.clone();
    let hint = surface(&controls.hint);
    let binds = names(&layout.binds);
    let look = layout.window.clone();
    let full = (studio.fullscreen)();
    
    let corners = if full || look.frame == Frame::system { 0.0 } else { look.corners };
    let cursor = layout.cursor.clone();
    let spins = if look.borderSpin > 0.0 { "running" } else { "paused" };
    rsx! {
        style { dangerous_inner_html: STYLE }
        style { dangerous_inner_html: anim::READY_CSS.as_str() }
        style { dangerous_inner_html: dress::STATES.as_str() }
        style { dangerous_inner_html: anim::own_css(&layout.animations) }
        style { dangerous_inner_html: faces(&layout) }
        style { dangerous_inner_html: layout.effects.css.replace("</", "<\\/") }
        style { dangerous_inner_html: studio.css.read().replace("</", "<\\/") }
        div {
            id: "app",
            class: format!("{}{}", if arranging { "arranging" } else { "" }, if !arranging { others(&layout.theme) } else { "" }),
            style: "{vars} border-radius: {corners}px;",
            "data-keys": keys,
            "data-arranging": arranging,
            "data-chord": (!(studio.chord)().is_empty()).then_some("yes"),
            "data-locked": if booting { Some("boot") } else if locked { Some(layout.lock.with.id()) } else { None },
            "data-sounds": system::sounds(&layout),
            "data-switches": controls.switches.id(),
            "data-sliders": if controls.sliders != SliderLook::usual || controls.sliderFill.is_some() || controls.sliderTrack.is_some() || controls.sliderKnob.is_some() { controls.sliders.id() },
            "data-hints": controls.hints.then_some(controls.hintAfter),
            "data-mouse": (studio.follows(&[Follow::mouseX, Follow::mouseY]) || layout.menus.iter().any(|m| m.atMouse)).then_some("yes"),
            ondragover: |e| e.prevent_default(),
            ondrop: move |e| {
                e.prevent_default();
                e.files().iter().for_each(|f| dropped(studio, &f.path()));
            },
            Behind {}
            if look.frame == Frame::own && !full { Titlebar {} }
            div {
                id: "board",
                style: if look.margin > 0.0 { "margin: {look.margin}px;" },
                "data-binds": binds,
                oncontextmenu: move |e| {
                    e.prevent_default();
                    let (at, mut menu) = (point(&e), studio.menu);
                    menu.set(Some(crate::studio::Menu { at, widget: None }));
                },
                board::Board {}
            }
            if arranging { panel::Panel {} }
            board::Toast {}
            system::KeyHints {}
            system::PopupBox {}
            if (studio.launching)() && !locked { system::LauncherBox {} }
            if (studio.own_menu)().is_some() && !locked { system::OwnMenuBox {} }
            if locked { system::LockScreen {} }
            if booting { system::BootScreen {} }
            div { id: "hint", class: hint.0, style: hint.1, role: "tooltip" }
            OldScreen {}
            if (studio.menu)().is_some() { panel::ContextMenu {} }
            div { id: "pop", hidden: true, Pop {} }
            if cursor.pet {
                div { id: "pet", "data-speed": cursor.petSpeed, style: "width: {cursor.petSize}px; height: {cursor.petSize}px;", Cat { fur: cursor.petFur, lines: Color::hex(0x1b1a1c, 1.0) } }
            }
            if cursor.trail != Trail::none { canvas { id: "trail", style: "color: {css(cursor.trailColor)};", "data-kind": cursor.trail.id(), "data-size": cursor.trailSize, "data-long": cursor.trailLong } }
            if let Some(color) = look.border {
                match look.border2 {
                    Some(second) => rsx! { div { class: "window-border rim", style: "padding: {look.borderWidth}px; --one: {css(color)}; --two: {css(second)}; animation-duration: {look.borderSpin.max(0.01)}s; animation-play-state: {spins};" } },
                    None => rsx! { div { class: "window-border", style: "box-shadow: inset 0 0 0 {look.borderWidth}px {css(color)};" } },
                }
            }
            if look.frame != Frame::system && !full { Edges {} }
        }
    }
}

/// The pages' own background, seen through as much as the user wants.
#[component]
fn Behind() -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let back = layout.pages.get((studio.page)()).and_then(|p| p.back.clone()).unwrap_or_else(|| layout.back.clone()).painted((studio.cover)());
    // A half see-through layer loses the window's round corners on Windows, so it gets its own.
    let round = layout.window.solid < 1.0 && layout.window.frame != Frame::system && !(studio.fullscreen)();
    let clip = if round { format!("clip-path: inset(0 round {}px);", layout.window.corners) } else { String::new() };
    rsx! {
        div { class: "behind", style: "opacity: {layout.window.solid}; {clip}", Scenery { back } Weather {} }
    }
}

#[component]
fn Titlebar() -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let look = &layout.window;
    let mut style = format!("height: {}px; font-size: {}px;", look.height, look.titleSize);
    if let Some(fill) = look.fill {
        style += &format!("background: {};", css(fill));
    }
    if let Some(color) = look.titleColor {
        style += &format!("color: {};", css(color));
    }
    if let Some(name) = &look.titleFont {
        style += &format!("font-family: {};", font(name));
    }
    if look.bottom { style += "order: 2;" }
    style += &dress::Dress::new(&look.trim, 0.0).whole(vec![]);
    style += &look.css;
    if !look.modules.is_empty() {
        // The same pieces a panel is made of.
        let widget = Widget { kind: WidgetKind::panel, options: Options { modules: look.modules.clone(), ..Options::default() }, ..Widget::default() };
        return rsx! {
            div { class: "titlebar pieces", style, onmousedown: move |e| if e.trigger_button() == Some(dioxus::html::input_data::MouseButton::Primary) { window().drag() },
                widgets::Dock { widget, w: 0.0, h: look.height, tall: false }
            }
        };
    }
    let align = match look.titleAlign { Align::leading => "left", Align::center => "center", Align::trailing => "right" };
    rsx! {
        div {
            class: "titlebar side-{look.buttons.id()}",
            style,
            onmousedown: move |e| if e.trigger_button() == Some(dioxus::html::input_data::MouseButton::Primary) { window().drag() },
            ondoubleclick: |_| window().toggle_maximized(),
            span { class: "title", style: "text-align: {align};", "{look.title}" }
            if look.buttons != Side::hidden { WindowButtons {} }
            if layout.chrome.plus && layout.chrome.plusInBar && !studio.quiet() && !(studio.arranging)() && !layout.is_empty() {
                div { class: "bar-plus", onmousedown: |e| e.stop_propagation(), ondoubleclick: |e| e.stop_propagation(),
                    Press { look: layout.chrome.plusLook.clone(), symbol: "plus", label: "Customise", size: (look.height - 10.0).min(38.0), onclick: move |_| studio.plus() }
                }
            }
        }
    }
}
#[component]
pub fn WindowButtons() -> Element {
    let studio = use_context::<Studio>();
    let look = studio.layout.read().window.clone();
    let press = move |action| move |_| studio.act(&Step::new(action));
    if look.style == BarButtons::words {
        return rsx! {
            div { class: "window-buttons words", style: "zoom: {look.buttonSize}; gap: {look.buttonGap}px;", onmousedown: |e| e.stop_propagation(), ondoubleclick: |e| e.stop_propagation(),
                button { style: "--own: {css(look.minimiseColor)};", aria_label: "Minimise", onclick: press(Action::minimise), "[-]" }
                button { style: "--own: {css(look.maximiseColor)};", aria_label: "Maximise", onclick: |_| window().toggle_maximized(), "[+]" }
                button { style: "--own: {css(look.closeColor)};", aria_label: "Close", onclick: press(Action::close), "[x]" }
            }
        };
    }
    rsx! {
        div { class: "window-buttons {look.style.id()}", style: "zoom: {look.buttonSize}; gap: {look.buttonGap}px;", onmousedown: |e| e.stop_propagation(), ondoubleclick: |e| e.stop_propagation(),
            button { style: "--own: {css(look.minimiseColor)};", aria_label: "Minimise", onclick: press(Action::minimise), Symbol { name: "minus" } }
            button { style: "--own: {css(look.maximiseColor)};", aria_label: "Maximise", onclick: |_| window().toggle_maximized(), Symbol { name: "square" } }
            button { style: "--own: {css(look.closeColor)};", aria_label: "Close", onclick: press(Action::close), Symbol { name: "x" } }
        }
    }
}
/// Without the system's frame the window needs its own edges to pull on.
#[component]
fn Edges() -> Element {
    use ResizeDirection::*;
    let edges = [("n", North), ("s", South), ("e", East), ("w", West), ("ne", NorthEast), ("nw", NorthWest), ("se", SouthEast), ("sw", SouthWest)];
    rsx! {
        for (name , way) in edges {
            div { class: "edge edge-{name}", onmousedown: move |_| _ = window().window.drag_resize_window(way) }
        }
    }
}
/// What pops up where you click. The page makes copies of it.
#[component]
fn Pop() -> Element {
    let studio = use_context::<Studio>();
    let touch = studio.layout.read().touch.clone();
    let style = format!("--size: {}px; color: {};", touch.size, css(touch.color));
    let symbol = match touch.kind {
        TouchKind::none => return rsx! {},
        TouchKind::ripple => return rsx! { div { class: "pop ripple", style } },
        TouchKind::paw => "paw-print",
        TouchKind::note => "music-2",
        TouchKind::heart => "heart",
        TouchKind::star => "star",
        TouchKind::own => return rsx! { div { class: "pop", style, "{touch.text}" } },
    };
    rsx! { div { class: "pop filled", style, Symbol { name: symbol } } }
}

/// Listens to the page for as long as the app runs.
fn listen(studio: Studio) {
    let mut orders = studio.music.orders;
    let eval = document::eval(concat!(include_str!("../../assets/toys.js"), include_str!("../../assets/terminal.js"), include_str!("../../assets/page.js")));
    orders.set(Some(eval));
    spawn(async move {
        let mut eval = eval;
        while let Ok(message) = eval.recv::<Value>().await {
            hear(studio, &message);
        }
    });
    spawn(async {
        if let Ok(names) = tokio::task::spawn_blocking(system_fonts).await {
            *FONTS.write() = names;
        }
    });
    spawn(async move {
        loop {
            sleep(Duration::from_millis(if studio.music.state.now() == State::Playing { 33 } else { 250 })).await;
            if let Some(bars) = crate::sound::bars() {
                studio.page_order(serde_json::json!({ "bars": bars.iter().map(|b| (b * 100.0).round() as u8).collect::<Vec<_>>() }));
            }
        }
    });
    spawn(studio.follow_facts());
    // The clock for rules, the files, and orders from the command line.
    spawn(async move {
        let mut minute = widgets::time_now().1;
        let mut ticks = 0u32;
        loop {
            sleep(Duration::from_millis(300)).await;
            ticks += 1;
            studio.watch();
            studio.rest();
            crate::term::keep(&studio.base.peek());
            for (words, reply) in crate::cli::inbox() {
                let answer = studio.ordered(words).await;
                _ = std::fs::write(reply, answer);
            }
            hear_sound(studio);
            if ticks % 10 == 5 {
                studio.change_pictures();
            }
            if ticks % 10 == 0 {
                crate::remember_window();
            }
            if ticks == 17 {
                home::opened();
            }
            if widgets::time_now().1 != minute {
                minute = widgets::time_now().1;
                studio.happened(Moment::clock);
            }
        }
    });
    studio.happened(Moment::opens);
}

/// The app listens to the speakers only while something on it shows the sound.
fn hear_sound(studio: Studio) {
    let layout = studio.layout.peek();
    let shows = |w: &Widget| w.options.soundListen && (w.kind == WidgetKind::bars || w.kind == WidgetKind::panel && w.options.modules.iter().any(|m| m.kind == ModuleKind::bars));
    let bar = layout.window.modules.iter().any(|m| m.kind == ModuleKind::bars);
    let follows = studio.follows(&[Follow::loud, Follow::bass]);
    crate::sound::want(follows && studio.music.state.now() == State::Playing || studio.music.state.now() == State::Playing && layout.pages.iter().flat_map(|p| &p.widgets).any(shows) || bar && studio.music.state.now() == State::Playing);
}

fn hear(mut studio: Studio, message: &Value) {
    let pair = |v: &Value| Some((v[0].as_f64()?, v[1].as_f64()?));
    let widget = message["widget"].as_u64();
    if let Some(id) = message["term"].as_u64() {
        crate::term::hear(studio, id, message);
    } else if !message["heard"].is_null() {
        studio.music.heard(&message["heard"]);
    } else if let Some((w, h)) = pair(&message["size"]) {
        studio.resized(crate::desk::Size { w, h });
    } else if let Some(keys) = message["keys"].as_str() {
        let arranging = studio.arranging.now();
        match keys {
            "escape" if studio.close_front() => {}
            _ if studio.locked.now() => studio.awake.set(std::time::Instant::now()),
            "escape" => {
                if studio.menu.peek().is_some() {
                    studio.menu.set(None);
                } else if studio.overview.now() || studio.drawer.peek().is_some() {
                    studio.overview.set(false);
                    studio.drawer.set(None);
                } else if message["typing"] == false {
                    if studio.picked.peek().is_some() { studio.picked.set(None) } else { studio.customise(false) }
                }
            }
            "delete" | "backspace" if arranging => {
                let picked = studio.picked.now();
                picked.into_iter().for_each(|id| studio.remove(id));
            }
            "left" | "right" | "up" | "down" | "shift+left" | "shift+right" | "shift+up" | "shift+down" if arranging => {
                let far = if keys.starts_with("shift") { 16.0 } else { 1.0 };
                let (x, y) = match keys.trim_start_matches("shift+") { "left" => (-far, 0.0), "right" => (far, 0.0), "up" => (0.0, -far), _ => (0.0, far) };
                studio.nudge(x, y);
            }
            _ => studio.typed(keys),
        }
    } else if let (Some((dx, dy)), Some((x, y))) = (pair(&message["wheel"]), pair(&message["at"])) {
        wheel(studio, dx, dy, x, y, message["ctrl"] == true, widget);
    } else if let Some((x, y)) = pair(&message["drag"]) {
        studio.moved(x, y, message["shift"] == true);
    } else if let Some((x, y)) = pair(&message["drop"]) {
        studio.let_go(x, y, message["alt"] == true);
    } else if let Some((x, y)) = pair(&message["editor"]) {
        studio.edit("", |layout| (layout.chrome.editorFloats, layout.chrome.editorX, layout.chrome.editorY) = (true, x, y));
    } else if message["awake"] == true {
        studio.awake.set(std::time::Instant::now());
    } else if message["unlock"] == true {
        if studio.booting.now() > 0 {
            if studio.layout.peek().boot.skips { studio.booting.set(0) }
        } else {
            studio.unlock();
        }
    } else if message["rested"] == true {
        studio.settle();
    } else if let Some(touch) = message["touch"].as_str().and_then(Touch::from_id) {
        studio.touched(touch, widget);
    } else if let Some(at) = pair(&message["mouse"]) {
        studio.mouse.set(at);
    } else if let Some(focus) = message["focus"].as_bool() {
        studio.away.set(!focus);
        studio.happened(if focus { Moment::focus } else { Moment::away });
    }
}
fn wheel(mut studio: Studio, dx: f64, dy: f64, x: f64, y: f64, ctrl: bool, widget: Option<u64>) {
    use std::cell::Cell;
    use std::time::Instant;
    thread_local!(static LAST: Cell<Option<Instant>> = const { Cell::new(None) });
    if studio.overview.now() {
        return;
    }
    let endless = studio.endless() && studio.drawer.peek().is_none();
    let touch = if dy < 0.0 { Touch::wheelUp } else { Touch::wheelDown };
    let bound = |binds: &[Bind]| binds.iter().any(|b| b.touch == touch);
    let on_widget = widget.is_some_and(|id| studio.layout.peek().widget(id).is_some_and(|w| bound(&w.binds)));
    let on_empty = bound(&studio.layout.peek().binds);
    if endless && ctrl {
        studio.panning.set(true);
        return studio.zoom((-dy / 400.0).exp(), x, y);
    }
    let soon = LAST.get().is_some_and(|t| t.elapsed() < Duration::from_millis(if on_widget || on_empty { 60 } else { 350 }));
    if on_widget || on_empty {
        if !soon {
            LAST.set(Some(Instant::now()));
            studio.touched(touch, if on_widget { widget } else { None });
        }
    } else if endless {
        studio.panning.set(true);
        studio.pan(-dx, -dy);
    } else if !soon && dx.abs().max(dy.abs()) > 8.0 && studio.drawer.peek().is_none() {
        LAST.set(Some(Instant::now()));
        studio.act(&Step::new(if dx + dy > 0.0 { Action::nextPage } else { Action::previousPage }));
    }
}

/// Things that follow from the setup or the music changing.
fn follow(studio: Studio) {
    let music = studio.music;
    use_effect(move || {
        let layout = studio.layout.read();
        let (mut habits, mut words) = (music.habits, music.words);
        if *habits.peek() != layout.habits {
            habits.set(layout.habits.clone());
        }
        if *words.peek() != layout.chrome.words {
            words.set(layout.chrome.words.clone());
        }
    });
    // Other programs get the colours too, once they have been still for a moment.
    let mut coming = use_signal(|| 0u64);
    use_effect(move || {
        let layout = studio.base.read();
        _ = (studio.cover)();
        if layout.exports.is_empty() { return }
        drop(layout);
        *coming.write() += 1;
        let mine = coming.now();
        spawn(async move {
            sleep(Duration::from_millis(700)).await;
            if coming.now() == mine { crate::export::write(&studio.base.peek(), studio.cover.now()) }
        });
    });
    // What pops up and what is heard when something changes. Nothing does so by itself when the app opens.
    let changed = |what: Popup, now: Memo<String>, sound: Option<Heard>| {
        let mut before = use_signal(|| None::<String>);
        use_effect(move || {
            let now = now();
            let old = before.write().replace(now.clone());
            if old.is_some_and(|old| old != now) {
                studio.pop(what);
                sound.into_iter().for_each(|s| studio.sound(s));
            }
        });
    };
    changed(Popup::Volume, use_memo(move || format!("{:.0} {}", (music.volume)(), (music.muted)())), None);
    changed(Popup::Song, use_memo(move || music.queue.read().current().map(|e| e.id.to_string()).unwrap_or_default()), Some(Heard::song));
    changed(Popup::Page, use_memo(move || (studio.page)().to_string()), Some(Heard::page));
    changed(Popup::Look, use_memo(move || { let layout = studio.base.read(); format!("{} {}", layout.palette.name, layout.theme.name) }), None);
    let message = use_memo(move || (music.message)().is_some());
    use_effect(move || if message() { studio.sound(Heard::message) });
    let opened = use_memo(move || (studio.menu)().is_some() || (studio.launching)() || (studio.own_menu)().is_some());
    use_effect(move || if opened() { studio.sound(Heard::menu) });
    let window_look = use_memo(move || {
        let layout = studio.layout.read();
        let look = layout.window.clone();
        (look.frame, look.onTop, look.behind, look.title, layout.theme.text.luminance() > 0.4)
    });
    use_effect(move || {
        let (frame, on_top, behind, title, dark) = window_look();
        let it = window();
        it.window.set_decorations(frame == Frame::system);
        it.window.set_always_on_top(on_top);
        it.window.set_title(&title);
        crate::blur_behind(behind, dark);
    });
    // Keys that also work while another app is in front.
    let everywhere = use_memo(move || studio.layout.read().keys.iter().filter(|k| k.everywhere && !k.keys.is_empty()).map(|k| tidy_keys(&k.keys)).collect::<Vec<_>>());
    use_effect(move || {
        let keys = everywhere();
        window().remove_all_shortcuts();
        for key in keys {
            let system = system_keys(&key);
            let mine = key.clone();
            let run = move |state| if state == HotKeyState::Pressed { studio.typed(&mine) };
            let made = system.parse().ok().and_then(|hot| window().create_shortcut(hot, run).ok());
            if made.is_none() {
                music.say(crate::notice::Notice::badKey, &[("keys", &key)]);
            }
        }
    });
    let line = use_memo(move || {
        // Only looked at when something moves with it, or the lyrics would be fetched for nothing.
        let wanted = |all: &[Play]| all.iter().any(|p| p.when == Cue::line);
        let layout = studio.layout.read();
        let some = layout.pages.iter().flat_map(|p| &p.widgets).any(|w| wanted(&w.look.animate) || w.options.buttons.values().any(|b| wanted(&b.animate))) || [&layout.motion.widgets, &layout.motion.buttons, &layout.motion.page, &layout.motion.dots, &layout.motion.text, &layout.motion.cover].into_iter().any(|all| wanted(all));
        if some { widgets::sung(studio, 0.0) } else { None }
    });
    use_effect(move || if line().is_some() { studio.page_order(serde_json::json!({ "cue": "line" })) });
    let song = use_memo(move || music.queue.read().current().map(|e| (e.id, e.track.clone())));
    use_effect(move || {
        let Some((_, track)) = song() else { return };
        studio.happened(Moment::starts);
        studio.page_order(serde_json::json!({ "cue": "song" }));
        studio.happened(if track.source == Source::YouTube { Moment::youtube } else { Moment::soundcloud });
        spawn(async move {
            if let Some(color) = cover_color(track.thumb.clone()).await {
                let mut cover = studio.cover;
                cover.set(Some(color));
            }
        });
    });
    let mut liked = use_signal(|| music.liked.peek().len());
    use_effect(move || {
        let now = music.liked.read().len();
        let more = now > *liked.peek();
        liked.set(now);
        if more {
            studio.happened(Moment::liked);
            studio.sound(Heard::liked);
        }
    });
    let on = use_memo(move || (music.state)() == State::Playing);
    let mut before = use_signal(|| false);
    use_effect(move || {
        let now = on();
        if before.now() != now {
            before.set(now);
            studio.happened(if now { Moment::plays } else { Moment::pauses });
            studio.sound(if now { Heard::plays } else { Heard::pauses });
            studio.page_order(serde_json::json!({ "cue": if now { "plays" } else { "pauses" } }));
        }
    });
}
/// The names the system knows keys by.
fn system_keys(keys: &str) -> String {
    let part = |p: &str| match p {
        "meta" => "Super".to_string(),
        "left" | "right" | "up" | "down" => format!("Arrow{}{}", p[..1].to_uppercase(), &p[1..]),
        "pageup" => "PageUp".into(),
        "pagedown" => "PageDown".into(),
        "plus" => "Equal".into(),
        "mediaplaypause" => "MediaPlayPause".into(),
        "mediatracknext" => "MediaTrackNext".into(),
        "mediatrackprevious" => "MediaTrackPrevious".into(),
        p => p[..p.chars().next().map_or(0, char::len_utf8)].to_uppercase() + &p[p.chars().next().map_or(0, char::len_utf8)..],
    };
    keys.split('+').map(part).collect::<Vec<_>>().join("+")
}

/// A picture or video becomes a widget, a font can be used, and a setup is put on.
fn dropped(studio: Studio, path: &std::path::Path) {
    let name = path.file_name().and_then(|n| n.to_str()).unwrap_or_default().to_lowercase();
    if name.ends_with(".conf") {
        return studio.use_setup(path, &name);
    }
    let Some(kept) = home::keep(path) else { return studio.music.say(crate::notice::Notice::badFile, &[]) };
    if [".ttf", ".otf", ".woff2"].iter().any(|end| name.ends_with(end)) {
        return studio.set("theme.titleFont", &format!("file:{kept}"));
    }
    studio.add(WidgetKind::picture, None);
    let id = studio.picked.now();
    studio.edit("", |layout| {
        if let Some(widget) = id.and_then(|id| layout.widget_mut(id)) {
            widget.options.file = Some(kept);
        }
    });
}

// MARK: Looks as CSS

pub fn css(color: Color) -> String {
    color.to_string()
}
/// A font by the name the user knows it by.
pub fn font(name: &str) -> String {
    match name {
        "rounded" => "'Nunito', ui-rounded, sans-serif".into(),
        "system" => "'Segoe UI Variable Text', 'Segoe UI', system-ui, sans-serif".into(),
        "serif" => "'Iowan Old Style', Georgia, 'Noto Serif', serif".into(),
        "iosevka" => "'Iosevka', 'Cascadia Mono', Consolas, monospace".into(),
        "jetbrains" => "'JetBrains Mono', 'Cascadia Code', Consolas, monospace".into(),
        "russo" => "'Russo One', Impact, sans-serif".into(),
        "oswald" => "'Oswald', Impact, 'Arial Narrow', sans-serif".into(),
        "pixel" => "'Pixelify Sans', 'MS Sans Serif', monospace".into(),
        "segments" => "'DSEG14', 'JetBrains Mono', Consolas, monospace".into(),
        "mono" => "'Cascadia Code', 'JetBrains Mono', Consolas, monospace".into(),
        own => format!("'{}', system-ui, sans-serif", own.replace(['\'', '"', '\\', ';', '{', '}', '<'], "")),
    }
}
fn faces(layout: &Layout) -> String {
    let mut out = format!(
        "@font-face {{ font-family: Nunito; font-weight: 200 1000; src: url({0}/nunito.woff2); }} @font-face {{ font-family: Nunito; font-weight: 200 1000; src: url({0}/nunito-ext.woff2); unicode-range: U+100-2BA, U+1E00-1E9F, U+20A0-20C0; }}",
        home::SITE
    );
    let cyrillic = "unicode-range: U+301, U+400-45F, U+490-491, U+4B0-4B1, U+2116;";
    let latin = "unicode-range: U+20-7E, U+A0-FF, U+131, U+152-153, U+2013-2014, U+2018-201A, U+201C-201E, U+2022, U+2026, U+20AC, U+2122, U+2191, U+2193, U+2212;";
    for (file, range) in [("iosevka-more", "unicode-range: U+100-1FBFF;"), ("iosevka", latin), ("iosevka-cyr", cyrillic)] {
        for (end, weight) in [("", "100 550"), ("-bold", "551 900")] {
            out += &format!("@font-face {{ font-family: Iosevka; font-weight: {weight}; src: url({}/fonts/{file}{end}.woff2); {range} }}", home::SITE);
        }
    }
    for (name, file, range) in [("JetBrains Mono", "jetbrains", ""), ("JetBrains Mono", "jetbrains-ext", "unicode-range: U+100-2BA, U+1E00-1E9F;"), ("JetBrains Mono", "jetbrains-cyr", cyrillic), ("Russo One", "russo", ""), ("Russo One", "russo-cyr", cyrillic), ("Oswald", "oswald", ""), ("Oswald", "oswald-cyr", cyrillic), ("Pixelify Sans", "pixel", ""), ("Pixelify Sans", "pixel-cyr", cyrillic), ("DSEG14", "segments", "unicode-range: U+21-7E;")] {
        out += &format!("@font-face {{ font-family: '{name}'; font-weight: 100 900; src: url({}/fonts/{file}.woff2); {range} }}", home::SITE);
    }
    let mut names: Vec<String> = entries(layout).into_iter().filter_map(|e| if let Setting::Text(Some(text)) = e.value { text.strip_prefix("file:").map(String::from) } else { None }).collect();
    names.sort();
    names.dedup();
    for name in names {
        out += &format!("@font-face {{ font-family: {}; src: url({}); }}", font(&format!("file:{name}")).split(',').next().unwrap_or_default(), home::address(&name));
    }
    out
}
/// What the mouse is not on steps back, like inactive windows.
fn others(theme: &Theme) -> &'static str {
    let filter = (theme.othersColor, theme.othersLight, theme.othersBlur) != (1.0, 1.0, 0.0);
    if filter { " focuses filters" } else if theme.others < 1.0 || theme.othersSize != 1.0 { " focuses" } else { "" }
}
fn root_vars(layout: &Layout, cover: Option<Color>) -> String {
    let (theme, motion) = (&layout.theme, &layout.motion);
    let accent = if theme.accentFromCover { cover.unwrap_or(theme.accent) } else { theme.accent };
    let speed = motion.speed.max(0.05);
    let own = anim::bezier(&motion.bezier);
    let (move_, curve) = match motion.curve {
        Curve::smooth => (0.45, "cubic-bezier(.3,.9,.3,1)"),
        Curve::snappy => (0.24, "cubic-bezier(.2,1,.3,1)"),
        Curve::bouncy => (0.6, "cubic-bezier(.3,1.5,.5,1)"),
        Curve::even => (0.35, "linear"),
        Curve::still => (0.0, "linear"),
        Curve::own => (0.45, own.as_str()),
    };
    let mut out = format!(
        "--text: {}; --accent: {}; --on-accent: {}; --icon: {}; --button: {}; --glass: {}; --frost: {}px; --shine: {}; --radius: {}px; --title-font: {}; --font: {}; --scale: 1; --bold: 0; --pad: 1; --move: {}s; --curve: {curve}; --press: {}; --hover: {}; --scrollbar: {};",
        css(theme.text), css(accent), css(accent.ink()), css(theme.icon), css(theme.button), css(theme.glass), theme.frost, theme.shine, theme.radius,
        font(&theme.titleFont), font(&theme.bodyFont), motion.moveSeconds.unwrap_or(move_) / speed, motion.press, motion.hover,
        css(layout.chrome.scrollbar.unwrap_or(theme.text.with(0.25))),
    );
    let chrome = &layout.chrome;
    let round = match chrome.handleShape { ButtonShape::circle => "50%", ButtonShape::rounded => "30%", ButtonShape::square => "0" };
    out += &format!("--scroll: {}px; --pick: {}; --handle: {}px; --handle-round: {round};", chrome.scrollbarSize, chrome.pickColor.map_or("var(--accent)".into(), css), chrome.handleSize);
    if let Some(fill) = chrome.handleFill { out += &format!("--handle-fill: {};", css(fill)) }
    if theme.othersSize != 1.0 { out += &format!("--others-size: {};", theme.othersSize) }
    if (theme.othersColor, theme.othersLight, theme.othersBlur) != (1.0, 1.0, 0.0) { out += &format!("--others-filter: saturate({}) brightness({}) blur({}px);", theme.othersColor, theme.othersLight, theme.othersBlur) }
    out += &format!("--back: {};", css(layout.back.color.with(1.0)));
    let (symbols, controls) = (&layout.symbols, &layout.controls);
    out += &format!("--sym-thick: {}; --sym-size: {}; --sym-ends: {}; --sym-joins: {};", symbols.thick, symbols.size, symbols.ends.id(), if symbols.ends == Ends::round { "round" } else { "miter" });
    if symbols.filled { out += &format!("--sym-fill: color-mix(in srgb, currentColor {:.0}%, transparent);", symbols.solid * 100.0) }
    for (name, color) in [("switch-on", controls.switchOn), ("switch-off", controls.switchOff), ("switch-knob", controls.switchKnob), ("slider-fill", controls.sliderFill), ("slider-track", controls.sliderTrack), ("slider-knob", controls.sliderKnob), ("caret", controls.caret), ("marked", controls.marked), ("marked-text", controls.markedText), ("focus", controls.focus)] {
        if let Some(color) = color { out += &format!("--{name}: {};", css(color)) }
    }
    let line = match controls.focusLine { LineStyle::brackets | LineStyle::neon => "solid", other => other.id() };
    out += &format!("--focus-width: {}px; --focus-gap: {}px; --focus-line: {line}; --field-corners: {}px;", controls.focusWidth, controls.focusGap, controls.fieldCorners);
    if let Some(color) = controls.fieldBorder { out += &format!("--field-border: inset 0 0 0 {}px {};", controls.fieldWidth, css(color)) }
    out += &format!("--others: {}; --rim: {}; --rim-width: {}px;", theme.others, theme.border.map_or("transparent".into(), css), theme.borderWidth);
    if let Some(cursor) = cursor_css(&layout.cursor) {
        out += &format!("--cursor: {cursor};");
    }
    out
}
fn cursor_css(cursor: &Cursor) -> Option<String> {
    let size = cursor.size.clamp(8.0, 128.0).round();
    let color = cursor.color.solid();
    let drawn = |shape: &str, x: f64, y: f64| {
        let svg = format!("<svg xmlns='http://www.w3.org/2000/svg' width='{size}' height='{size}' viewBox='0 0 24 24' fill='{color}' stroke='#1b1a1c' stroke-width='1.3' stroke-linejoin='round' stroke-linecap='round'>{shape}</svg>");
        Some(format!("url(\"data:image/svg+xml,{}\") {} {}, auto", encode(&svg), (x * size).round(), (y * size).round()))
    };
    let symbol = |name: &str| icon(name).map(|i| i.replace('"', "'"));
    match cursor.kind {
        CursorKind::normal => None,
        CursorKind::cat => drawn("<path d='M4 21V7l1-5 5 4h4l5-4 1 5v8a6 6 0 0 1-6 6z'/><path d='M8.5 11v1.5M15.500 11v1.500M10.500 16q1.500 1.500 3 0' fill='none'/>", 0.2, 0.1),
        CursorKind::paw => drawn(&symbol("paw-print")?, 0.5, 0.2),
        CursorKind::note => drawn(&symbol("music-2")?, 0.3, 0.75),
        CursorKind::heart => drawn(&symbol("heart")?, 0.5, 0.2),
        CursorKind::dot => drawn("<circle cx='12' cy='12' r='8'/>", 0.5, 0.5),
        CursorKind::own => {
            let text = cursor.text.replace('&', "&amp;").replace('<', "&lt;");
            drawn(&format!("<text x='12' y='19' text-anchor='middle' font-size='19' stroke='none'>{text}</text>"), 0.5, 0.2)
        }
        CursorKind::file => cursor.file.as_ref().map(|f| format!("url(\"{}\"), auto", home::address(f))),
    }
}
pub fn encode(text: &str) -> String {
    text.bytes().map(|b| if b.is_ascii_alphanumeric() || b" -_.!~*'()=/:;,".contains(&b) { (b as char).to_string() } else { format!("%{b:02X}") }).collect()
}
pub fn names(binds: &[Bind]) -> String {
    binds.iter().map(|b| b.touch.id()).collect::<Vec<_>>().join(" ")
}
/// Where the mouse is, counted from the corner of the board.
pub fn point(e: &Event<MouseData>) -> (f64, f64) {
    let at = e.client_coordinates();
    (at.x, at.y)
}
