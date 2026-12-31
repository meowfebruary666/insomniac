//! What a desktop has around its windows: the screen while it starts, the lock screen, a launcher, pop-ups and menus of one's own.
use super::board::PageWidgets;
use super::dress;
use super::parts::*;
use super::widgets::fill_in;
use super::{css, font};
use crate::anim;
use crate::desk::DESKTOPS;
use crate::home;
use crate::model::*;
use crate::model::Action;
use crate::player::Row;
use crate::rice::SCHEMES;
use crate::setting::{self, Change, Now, entries};
use crate::studio::{Popup, Studio, Tab};
use dioxus::prelude::*;
use dioxus::prelude::Key;
use std::time::Duration;
use tokio::time::sleep;

/// Drawn again every second, for everything that tells the time.
fn every_second() {
    let mut tick = use_signal(|| 0u32);
    use_future(move || async move {
        loop {
            sleep(Duration::from_secs(1)).await;
            tick += 1;
        }
    });
    _ = tick();
}
fn page_called(layout: &Layout, name: &str) -> Option<usize> {
    layout.pages.iter().position(|p| p.name == name)
}
/// A page of the user's own, as a picture of itself: it is looked at, not used.
#[component]
fn Shown(name: String) -> Element {
    let studio = use_context::<Studio>();
    let at = page_called(&studio.layout.read(), &name);
    let (left, top) = studio.board_at();
    let canvas = (studio.canvas)();
    let Some(at) = at else { return rsx! { p { class: "nothing-here", "choose a page for this, in the app tab" } } };
    rsx! { div { class: "shown-page", style: "left: {left}px; top: {top}px; width: {canvas.w}px; height: {canvas.h}px;", PageWidgets { at } } }
}

// MARK: While it starts

#[component]
pub fn BootScreen() -> Element {
    let mut studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let boot = &layout.boot;
    let mut shown = use_signal(|| 0usize);
    let (seconds, fades) = (boot.seconds.clamp(0.1, 60.0), boot.fades.clamp(0.0, 10.0));
    let pieces = match boot.show { BootShow::typed => boot.text.chars().count(), _ => boot.text.lines().count() }.max(1);
    use_future(move || async move {
        // The last piece stays for a moment before it goes away.
        for _ in 0..pieces {
            sleep(Duration::from_secs_f64(seconds * 0.8 / pieces as f64)).await;
            shown += 1;
        }
        sleep(Duration::from_secs_f64(seconds * 0.2)).await;
        if studio.booting.now() == 2 { studio.booting.set(1) }
        sleep(Duration::from_secs_f64(fades)).await;
        studio.booting.set(0);
        studio.sound(Heard::opens);
    });
    let leaves = (studio.booting)() == 1;
    let back = boot.back.clone().unwrap_or_else(|| Backdrop { kind: BackKind::color, color: layout.back.color, ..Backdrop::default() });
    let (class, look) = surface(&boot.surface);
    let align = match boot.align { Align::leading => "left", Align::center => "center", Align::trailing => "right" };
    let moves = anim::style(&layout, &[], &layout.motion.boot, 0);
    let color = |c: Option<crate::setting::Color>, usual: &str| c.map_or(usual.to_string(), css);
    rsx! {
        div { class: "boot", style: format!("transition: opacity {fades}s; opacity: {};", if leaves { 0 } else { 1 }), onpointerdown: move |_| if studio.layout.peek().boot.skips { studio.booting.set(0) },
            Scenery { back }
            if boot.show == BootShow::page { Shown { name: boot.page.clone() } }
            div { class: "boot-box moves {class}", style: "left: {boot.x * 100.0}%; top: {boot.y * 100.0}%; width: {boot.width}px; text-align: {align}; {look} {moves}",
                match boot.show {
                    BootShow::log => rsx! {
                        for (n , line) in boot.text.lines().enumerate().take(shown()) {
                            BootLine { key: "{n}", line: fill_in(studio, line), look: boot.look.clone() }
                        }
                    },
                    BootShow::typed => rsx! { Line { class: "typed", look: boot.look.clone(), text: fill_in(studio, &boot.text).chars().take(shown()).collect::<String>() } },
                    BootShow::logo => rsx! { pre { class: "boot-art", style: dress::text(&boot.look), if boot.art.is_empty() { "{crate::rice::CAT_ART}" } else { "{boot.art}" } } },
                    BootShow::bar => rsx! {
                        Line { class: "boot-name", look: boot.look.clone(), text: boot.name.clone() }
                        div { class: "boot-bar", style: "height: {boot.barLook.thickness}px; border-radius: {boot.barLook.thickness * boot.barLook.round}px; background: {color(boot.barLook.track, \"color-mix(in srgb, var(--text) 20%, transparent)\")};",
                            i { style: "animation-duration: {seconds}s; background: linear-gradient(90deg, {color(boot.barLook.fill, \"var(--accent)\")}, {color(boot.barLook.fill2.or(boot.barLook.fill), \"var(--accent)\")});" }
                        }
                    },
                    _ => rsx! {},
                }
            }
        }
    }
}
/// `[ ok ]` at the start of a line is green and `[ .. ]` is not, like in a list of services.
#[component]
fn BootLine(line: String, look: TextLook) -> Element {
    let split = line.strip_prefix('[').and_then(|l| l.split_once(']'));
    rsx! {
        div { class: "boot-line", style: dress::text(&look),
            match split {
                Some((sign, rest)) => rsx! { "[" i { class: if sign.to_lowercase().contains("ok") { "good" } else { "bad" }, "{sign}" } "]{rest}" },
                None => rsx! { "{line}" },
            }
        }
    }
}

// MARK: Locked

#[component]
pub fn LockScreen() -> Element {
    let studio = use_context::<Studio>();
    every_second();
    let mut wrong = use_signal(|| 0u32);
    let layout = studio.layout.read();
    let lock = &layout.lock;
    let (class, look) = surface(&lock.surface);
    let (field_class, field) = surface(&lock.field);
    let moves = anim::style(&layout, &[], &layout.motion.lock, 0);
    let song = if studio.music.track().is_some() && lock.song { Some(fill_in(studio, "{song} · {artist}")) } else { None };
    let word = lock.word.clone();
    // A page of one's own would be lost on top of the page that is open, so it brings its background along.
    let own = lock.back.clone().or_else(|| if lock.show == LockShow::page { Some(page_called(&layout, &lock.page).and_then(|at| layout.pages[at].back.clone()).unwrap_or_else(|| layout.back.clone())) } else { None });
    let bounces = lock.show == LockShow::bounce;
    // Two different times, so it never takes the same way twice.
    let place = if bounces { format!("--across: {:.1}s; --down: {:.1}s;", 13.0 / lock.bounce.max(0.05), 8.3 / lock.bounce.max(0.05)) } else { format!("left: {}%; top: {}%;", lock.x * 100.0, lock.y * 100.0) };
    rsx! {
        div { class: if lock.cursor { "lock" } else { "lock no-mouse" }, "data-opens": lock.with.id(), style: "--dim: {lock.dim}; --blur: {lock.blur}px;",
            if let Some(back) = own { Scenery { back: back.painted((studio.cover)()) } }
            div { class: "lock-shade" }
            if lock.show == LockShow::page { Shown { name: lock.page.clone() } }
            div { class: if bounces { "lock-box moves bounces {class}" } else { "lock-box moves {class}" }, style: "{place} {look} {moves}",
                if lock.show == LockShow::cover { if let Some(track) = studio.music.track() { Art { address: track.thumb } } }
                if !matches!(lock.show, LockShow::nothing | LockShow::page) {
                    for text in fill_in(studio, &lock.big).lines() { Line { class: "lock-line", look: lock.bigLook.clone(), text } }
                    for text in fill_in(studio, &lock.small).lines() { Line { class: "lock-line", look: lock.smallLook.clone(), text } }
                    if let Some(text) = song { Line { class: "lock-line", look: lock.songLook.clone(), text } }
                }
            }
            div { class: "lock-foot",
                if lock.with == LockOpens::word {
                    input { key: "{wrong}", class: if wrong() > 0 { format!("wrong {field_class}") } else { field_class.to_string() }, style: field, r#type: "password", autofocus: true, placeholder: if wrong() > 0 { lock.wrong.clone() } else { String::new() }, aria_label: "The word",
                        onmounted: move |e| async move { _ = e.set_focus(true).await },
                        onkeydown: move |e| if e.key() == Key::Enter { studio.page_order(serde_json::json!({ "leave": ".lock input" })) },
                        onchange: move |e| if e.value() == word { studio.unlock() } else if !e.value().is_empty() { wrong += 1 },
                    }
                }
                if !lock.hint.is_empty() { Line { look: lock.hintLook.clone(), text: lock.hint.clone() } }
            }
        }
    }
}

// MARK: Launcher

#[derive(Clone, PartialEq)]
enum Go {
    Song(Box<Row>, Library),
    Do(Step),
    Widget(u64),
    Setting(String),
    Set(String),
    Search(String),
    Command(String),
}
#[derive(Clone, PartialEq)]
struct Hit {
    symbol: String,
    name: String,
    kind: &'static str,
    go: Go,
}
/// How well a name fits what was typed. Smaller is better, nothing means not at all.
fn fits(name: &str, words: &[String]) -> Option<usize> {
    let name = name.to_lowercase();
    let mut worst = 0;
    for (n, word) in words.iter().enumerate() {
        let at = name.find(word.as_str())?;
        let edge = at == 0 || !name[..at].ends_with(char::is_alphanumeric);
        worst += if n == 0 && at == 0 { 0 } else if edge { 1 } else { 3 };
    }
    Some(worst * 1000 + name.chars().count().min(900))
}
fn found(studio: Studio, text: &str) -> Vec<Hit> {
    let layout = studio.base.read();
    let look = &layout.launcher;
    let music = studio.music;
    let hit = |symbol: &str, name: &str, kind, go| Hit { symbol: symbol.into(), name: name.into(), kind, go };
    let step = |action: Action, name: &str| Go::Do(Step { name: name.into(), ..Step::new(action) });
    let text = text.trim();
    if let Some(command) = text.strip_prefix('>').map(str::trim).filter(|_| look.commands) {
        return if command.is_empty() { vec![] } else { vec![hit("terminal", command, if crate::command::allowed(command) { "run it" } else { "asks first, then runs it" }, Go::Command(command.into()))] };
    }
    let mut out: Vec<Hit> = vec![];
    if look.settings && let Some((path, value)) = text.split_once('=') && setting::change(&mut layout.clone(), path.trim(), &Change::Set(value.trim())).is_ok() {
        out.push(hit("sliders-horizontal", text, "set it", Go::Set(text.into())));
    }
    let words: Vec<String> = text.to_lowercase().split_whitespace().map(String::from).collect();
    let mut all: Vec<Hit> = vec![];
    if look.pages {
        for (at, page) in layout.pages.iter().enumerate() {
            all.push(hit(if page.drawer { "inbox" } else { "app-window" }, &page.name, if page.drawer { "drawer" } else { "page" }, Go::Do(Step { page: at as f64, ..Step::new(Action::page) })));
        }
        if !words.is_empty() { all.extend(layout.pages.iter().flat_map(|p| &p.widgets).map(|w| hit(w.kind.icon(), w.label(), "widget", Go::Widget(w.id.0)))) }
        all.extend(layout.menus.iter().map(|m| hit("square-menu", &m.name, "menu", step(Action::menu, &m.name))));
    }
    if look.actions {
        all.extend(Action::ALL.iter().copied().filter(|a| (a.needs().is_empty() || a.needs() == ["amount"]) && !matches!(a, Action::wait | Action::launcher)).map(|a| hit(a.icon(), a.name(), "do it", Go::Do(Step::new(a)))));
    }
    if !words.is_empty() {
        if look.songs {
            let lists = [Library::queue, Library::liked, Library::recent, Library::search];
            let mut known = std::collections::HashSet::new();
            for list in lists {
                for row in music.rows(list) {
                    if known.insert(row.track.id.clone()) { all.push(hit(list.icon(), &format!("{} – {}", row.track.title, row.track.artist), "song", Go::Song(Box::new(row), list))) }
                }
            }
        }
        if look.looks {
            all.extend(SCHEMES.iter().map(|s| hit("swatch-book", s.name, "colours", step(Action::scheme, s.name))));
            all.extend(Preset::all().iter().map(|p| hit("palette", p.name, "theme", step(Action::theme, p.name))));
            all.extend(DESKTOPS.iter().map(|d| hit("monitor", d.like, "desktop", step(Action::desktop, d.id))));
            all.extend(anim::SETS.iter().map(|s| hit(s.1, s.0, "animations", step(Action::moves, s.0))));
            all.extend(studio.setups.read().iter().map(|s| hit("bookmark", s, "my setup", step(Action::setup, s))));
            all.extend(layout.moods.iter().map(|m| hit("wand-sparkles", &m.name, "for a moment", step(Action::mood, &m.name))));
        }
        if look.settings && text.chars().count() > 2 {
            all.extend(entries(&*layout).into_iter().filter(|e| !e.label.is_empty() && !e.section.starts_with("pages.")).map(|e| hit("sliders-horizontal", &format!("{} · {}", layout.title(&e.section), e.label), "setting", Go::Setting(e.path()))));
        }
    }
    let mut scored: Vec<(usize, Hit)> = all.into_iter().filter_map(|h| Some((fits(&h.name, &words)? + if h.kind == "setting" { 1500 } else { 0 }, h))).collect();
    if !words.is_empty() { scored.sort_by_key(|s| s.0) }
    let most = look.rows.max(1.0) as usize;
    let search = look.songs && !words.is_empty();
    out.extend(scored.into_iter().map(|s| s.1).take(most.saturating_sub(out.len() + search as usize)));
    if search { out.push(hit("search", text, "search for songs", Go::Search(text.into()))) }
    out
}
fn launch(mut studio: Studio, hit: &Hit) {
    studio.launching.set(false);
    match hit.go.clone() {
        Go::Song(row, list) => studio.music.play(&row, list),
        Go::Do(step) => studio.act(&step),
        Go::Widget(id) => {
            let at = studio.layout.peek().place(id).map(|p| p.0);
            at.into_iter().for_each(|at| studio.go(at));
            studio.customise(true);
            studio.pick(id);
        }
        Go::Setting(path) => {
            studio.finding.set(path);
            studio.picked.set(None);
            studio.tab.set(Tab::Everything);
            studio.customise(true);
        }
        Go::Set(text) => studio.act(&Step { name: text, ..Step::new(Action::set) }),
        Go::Search(text) => {
            studio.act(&Step::new(Action::search));
            dioxus::core::spawn_forever(async move { studio.music.search(text).await });
        }
        Go::Command(command) => {
            if !crate::command::start(&command) {
                let about = format!("{command}\n\nIt can do anything on this computer that you can. Only say yes if you know what it does.");
                crate::command::ask_for(command.clone(), "Run this command?", about, move || _ = crate::command::start(&command));
            }
        }
    }
}
#[component]
pub fn LauncherBox() -> Element {
    let mut studio = use_context::<Studio>();
    let mut text = use_signal(String::new);
    let mut chosen = use_signal(|| 0usize);
    let hits = use_memo(move || found(studio, &text.read()));
    let layout = studio.layout.read();
    let look = &layout.launcher;
    let (class, style) = surface(&look.surface);
    let (field_class, field) = surface(&look.field);
    let (row_class, row) = surface(&look.row);
    let (mut on_class, mut on_style) = (String::new(), String::new());
    dress::state('o', &look.chosen, &mut on_class, &mut on_style);
    let moves = anim::style(&layout, &[], &layout.motion.launcher, 0);
    let columns = look.columns.clamp(1.0, 12.0).round() as usize;
    let count = hits.read().len();
    let at = chosen().min(count.saturating_sub(1));
    let mut to = move |n: usize| {
        chosen.set(n);
        studio.page_order(serde_json::json!({ "show": format!("hit-{n}") }));
    };
    let plain = look.chosen == State::default();
    rsx! {
        div { class: "shade", style: "--dim: {look.dim}; --blur: {look.blur}px;", onpointerdown: move |_| studio.launching.set(false) }
        div { class: "launcher moves {class}", role: "dialog", aria_label: "Launcher", style: format!("left: {}%; top: {}%; width: {}px; {style} {moves}{}", look.x * 100.0, look.y * 100.0, look.width, if look.below { " flex-direction: column-reverse;" } else { "" }),
            div { class: "launcher-field {field_class}", style: field,
                if look.prompt.is_empty() { Symbol { name: "search" } } else { span { "{look.prompt}" } }
                input { r#type: "text", initial_value: "", placeholder: look.empty.clone(), aria_label: "Find anything", spellcheck: false, autocomplete: "off",
                    onmounted: move |e| async move { _ = e.set_focus(true).await },
                    oninput: move |e| { text.set(e.value()); chosen.set(0) },
                    onkeydown: move |e| {
                        let next = match e.key() {
                            Key::ArrowDown => Some((at + columns).min(count.saturating_sub(1))),
                            Key::ArrowUp => Some(at.saturating_sub(columns)),
                            Key::ArrowRight if columns > 1 => Some((at + 1).min(count.saturating_sub(1))),
                            Key::ArrowLeft if columns > 1 => Some(at.saturating_sub(1)),
                            Key::Tab => Some(if count == 0 { 0 } else if e.modifiers().shift() { (at + count - 1) % count } else { (at + 1) % count }),
                            Key::Enter => {
                                e.prevent_default();
                                let hit = hits.peek().get(at).cloned();
                                hit.iter().for_each(|h| launch(studio, h));
                                None
                            }
                            _ => None,
                        };
                        if let Some(next) = next {
                            e.prevent_default();
                            to(next);
                        }
                    },
                }
            }
            if count > 0 {
                div { class: "launcher-list", role: "listbox", style: "grid-template-columns: repeat({columns}, minmax(0, 1fr));",
                    for (n , hit) in hits().into_iter().enumerate() {
                        button { key: "{n}", id: "hit-{n}", role: "option", tabindex: -1, aria_selected: n == at,
                            class: format!("{row_class} {}", if n != at { "" } else if plain { "chosen" } else { &on_class }),
                            style: format!("{row}{}", if n == at { on_style.as_str() } else { "" }),
                            onmousemove: move |_| if chosen.now() != n { chosen.set(n) },
                            onclick: { let hit = hit.clone(); move |_| launch(studio, &hit) },
                            if look.symbols { Symbol { name: hit.symbol.clone() } }
                            span { class: "hit-name", "{hit.name}" }
                            if look.kinds { Line { class: "hit-kind", look: look.kindLook.clone(), text: hit.kind } }
                        }
                    }
                }
            }
        }
    }
}

// MARK: Pop-ups

#[component]
pub fn PopupBox() -> Element {
    let studio = use_context::<Studio>();
    let Some(what) = (studio.popup)() else { return rsx! {} };
    let layout = studio.layout.read();
    let look = &layout.popups;
    let (class, style) = surface(&look.surface);
    let moves = anim::style(&layout, &[], &layout.motion.popup, 0);
    let music = studio.music;
    let muted = (music.muted)();
    let volume = if muted { 0.0 } else { (music.volume)() };
    let (symbol, text) = match what {
        Popup::Volume => (if volume == 0.0 { "volume-x" } else if volume < 50.0 { "volume-1" } else { "volume-2" }, String::new()),
        Popup::Song => ("music", look.songText.clone()),
        Popup::Page => ("app-window", look.pageText.clone()),
        Popup::Look => ("palette", look.lookText.clone()),
    };
    let cover = music.track().filter(|_| what == Popup::Song && look.cover).map(|t| t.thumb);
    let words = fill_in(studio, &text);
    rsx! {
        div { key: "{what as u8}", class: "popup moves {class}", role: "status", style: format!("left: {0}%; top: {1}%; translate: -{0}% -{1}%; {style} {moves}{2}", look.x * 100.0, look.y * 100.0, if look.down { " flex-direction: column; text-align: center;" } else { "" }),
            if let Some(address) = cover { Art { address } } else if look.symbol { span { class: "popup-symbol", style: "font-size: {look.symbolSize}px;", Symbol { name: symbol } } }
            if what == Popup::Volume { Meter { look: look.barLook.clone(), show: look.show, part: volume / 100.0, width: look.width, text: look.text.clone() } }
            if what != Popup::Volume && look.words { div { class: "popup-words", for (n , line) in words.lines().enumerate() { Line { key: "{n}", look: look.text.clone(), text: line } } } }
        }
    }
}
/// How full something is, in the shape the user likes.
#[component]
fn Meter(look: BarLook, show: PopShow, part: f64, width: f64, text: TextLook) -> Element {
    let fill = look.fill.map_or("var(--accent)".into(), css);
    let track = look.track.map_or("color-mix(in srgb, currentColor 22%, transparent)".into(), css);
    let glow = look.glow.map(|c| format!("filter: drop-shadow(0 0 6px {});", css(c))).unwrap_or_default();
    let pieces = look.pieces.clamp(2.0, 120.0) as usize;
    let on = (part * pieces as f64).round() as usize;
    let end = look.thickness * look.round;
    let number = format!("{:.0}", part * 100.0);
    match show {
        PopShow::number => rsx! { Line { class: "popup-number", look: text, text: "{number}%" } },
        PopShow::line | PopShow::column => {
            let (size, inside) = if show == PopShow::line { (format!("width: {width}px; height: {}px;", look.thickness), format!("width: {}%; height: 100%;", part * 100.0)) } else { (format!("height: {width}px; width: {}px; display: flex; align-items: flex-end;", look.thickness), format!("height: {}%; width: 100%;", part * 100.0)) };
            let second = look.fill2.map_or(fill.clone(), css);
            rsx! { div { class: "meter", style: "{size} border-radius: {end}px; background: {track}; {glow}", i { style: "{inside} border-radius: {end}px; background: linear-gradient(90deg, {fill}, {second});" } } }
        }
        PopShow::blocks => rsx! { div { class: "meter blocks", style: "width: {width}px; height: {look.thickness}px; gap: {width / pieces as f64 * look.gap}px; {glow}", for n in 0..pieces { i { key: "{n}", style: format!("border-radius: {end}px; background: {};", if n < on { &fill } else { &track }) } } } },
        PopShow::ring => {
            let width = width * 0.5;
            let wide = look.thickness.min(width / 2.0);
            rsx! { div { class: "meter ring", style: "width: {width}px; height: {width}px; background: conic-gradient({fill} {part * 100.0}%, {track} 0); -webkit-mask: radial-gradient(farthest-side, #0000 calc(100% - {wide}px), #000 calc(100% - {wide}px + 1px)); {glow}" } Line { class: "meter-inside", look: text, text: number } }
        }
        PopShow::letters => {
            let mut all = look.letters.chars();
            let (full, tip, empty) = (all.next().unwrap_or('━'), all.next().unwrap_or('╸'), all.next().unwrap_or('─'));
            let line: String = (0..pieces).map(|n| if n + 1 < on || on == pieces { full } else if n + 1 == on { tip } else { empty }).collect();
            rsx! { Line { class: "popup-letters", style: "font-family: {font(\"iosevka\")}; color: {fill};", look: text, text: "{line} {number}%" } }
        }
    }
}
/// After the first keys of a longer shortcut, or inside of a mode: what the next one can be.
#[component]
pub fn KeyHints() -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let (chord, mode) = ((studio.chord)(), (studio.mode)());
    if !layout.popups.keys || chord.is_empty() && mode.is_empty() || (studio.arranging)() { return rsx! {} }
    let (class, style) = surface(&layout.popups.surface);
    let title = if chord.is_empty() { mode } else { chord };
    rsx! {
        div { class: "key-hints popup {class}", role: "status", style,
            strong { "{title}" }
            div { for (key , says) in studio.next_keys() { span { key: "{key}", kbd { "{key}" } " {says}" } } }
        }
    }
}

// MARK: Menus of one's own

#[component]
pub fn OwnMenuBox() -> Element {
    let mut studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let Some((name, mouse)) = (studio.own_menu)() else { return rsx! {} };
    let Some(menu) = layout.menus.iter().find(|m| m.name == name).cloned() else { return rsx! {} };
    let (class, style) = surface(&menu.surface);
    let (each_class, each) = surface(&menu.each);
    let (mut state_class, mut state) = (String::new(), String::new());
    dress::state('h', &menu.hover, &mut state_class, &mut state);
    let ring = menu.shape == MenuShape::ring;
    let (x, y) = if menu.atMouse { mouse } else { (menu.x, menu.y) };
    // A ring has its middle where it opens. Everything else stays inside of the window wherever it is put.
    let place = if ring { format!("left: {}%; top: {}%;", x * 100.0, y * 100.0) } else { format!("left: {0}%; top: {1}%; translate: -{0}% -{1}%;", x * 100.0, y * 100.0) };
    let shape = match menu.shape {
        MenuShape::list => "display: flex; flex-direction: column;".into(),
        MenuShape::row => "display: flex;".into(),
        MenuShape::grid => format!("display: grid; grid-template-columns: repeat({}, 1fr);", menu.columns.max(1.0).round()),
        MenuShape::ring => String::new(),
    };
    let count = menu.items.len().max(1) as f64;
    let moves = anim::style(&layout, &[], &layout.motion.ownMenu, 0);
    let stays = menu.stays;
    let close = move |_| studio.own_menu.set(None);
    rsx! {
        div { class: "shade", style: "--dim: {menu.dim}; --blur: {menu.blur}px;", onpointerdown: close }
        div { class: "own-menu moves {menu.shape.id()} {class}", role: "menu", aria_label: menu.name.clone(), style: "{place} {shape} gap: {menu.gap}px; --each: {menu.size}px; {style} {moves}",
            if !menu.title.is_empty() { strong { class: "own-title", "{menu.title}" } }
            if ring && !menu.middle.is_empty() { span { class: "own-middle", Symbol { name: menu.middle.clone() } } }
            for (n , item) in menu.items.iter().cloned().enumerate() {
                button { key: "{n}", role: "menuitem", class: "{each_class} {state_class}", title: if !menu.names { item.name.clone() },
                    style: {
                        let turn = (n as f64 / count * 360.0 + menu.turned - 90.0).to_radians();
                        let at = if ring { format!("left: {:.1}px; top: {:.1}px;", turn.cos() * menu.reach, turn.sin() * menu.reach) } else { String::new() };
                        format!("{at} {each} {state} --nth: {n};")
                    },
                    onclick: move |_| {
                        if !stays { studio.own_menu.set(None) }
                        studio.run(&item.steps);
                    },
                    if menu.symbols { Symbol { name: item.symbol.clone().filter(|s| !s.is_empty()).unwrap_or(item.steps.first().map_or("circle", |s| s.action.icon()).into()) } }
                    if menu.names { span { "{item.name}" } }
                }
            }
            if menu.items.is_empty() { p { class: "nothing-here", "nothing in this menu yet" } }
        }
    }
}

/// Which sounds there are, for the page that makes them.
pub fn sounds(layout: &Layout) -> String {
    let all = &layout.sounds;
    if !all.on || all.list.is_empty() {
        return String::new();
    }
    let list: Vec<_> = all.list.iter().filter(|s| s.on).map(|s| serde_json::json!({ "when": s.when.id(), "tone": s.tone.id(), "name": s.name, "pitch": s.pitch, "long": s.long, "loud": s.loud * all.loud, "varies": s.varies, "file": if s.soundFile.is_empty() { String::new() } else { home::address(&s.soundFile) } })).collect();
    serde_json::Value::from(list).to_string()
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn the_best_fit_comes_first() {
        let words = |t: &str| t.split(' ').map(String::from).collect::<Vec<_>>();
        assert!(fits("next song", &words("next")) < fits("the next page", &words("next")));
        assert!(fits("the next page", &words("next")) < fits("unnexted", &words("next")));
        assert_eq!(fits("next song", &words("song page")), None);
        assert!(fits("anything", &[]).is_some());
    }
}
