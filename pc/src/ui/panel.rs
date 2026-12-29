//! The editor. It is made from the settings themselves, so whatever can be set can be found here.
use super::fields::*;
use super::parts::*;
use super::widgets::FACTS;
use super::{css, font};
use crate::anim;
use crate::rice;
use crate::desk::DESKTOPS;
use crate::home;
use crate::model::*;
use crate::model::{Action, Key, Layout};
use crate::notice::Notice;
use crate::setting::{self, Change, Entry, entries};
use crate::studio::{Studio, Tab};
use dioxus::prelude::*;
use serde_json::json;

pub const TABS: [(Tab, &str, &str); 15] = [
    (Tab::Rice, "rice", "bowl-chopsticks"),
    (Tab::Add, "add", "plus"),
    (Tab::Desktop, "desktop", "monitor"),
    (Tab::Theme, "theme", "palette"),
    (Tab::Background, "background", "image"),
    (Tab::Moves, "animations", "clapperboard"),
    (Tab::Pages, "pages", "layers"),
    (Tab::Window, "window", "app-window"),
    (Tab::Mouse, "mouse", "mouse-pointer-2"),
    (Tab::Keys, "keys", "keyboard"),
    (Tab::Rules, "rules", "zap"),
    (Tab::Player, "player", "music"),
    (Tab::App, "app", "brush"),
    (Tab::Saved, "saved", "bookmark"),
    (Tab::Everything, "everything", "list-tree"),
];

#[component]
pub fn Panel() -> Element {
    let mut studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let chrome = &layout.chrome;
    let (surface_class, look) = surface(&chrome.editor);
    let canvas = (studio.canvas)();
    let top = if layout.window.frame == Frame::own && !(studio.fullscreen)() { layout.window.height } else { 0.0 };
    let (wide, high) = (chrome.editorWidth.clamp(240.0, 1600.0), (canvas.h - 16.0) * chrome.editorHeight.clamp(0.25, 1.0));
    let mut style = format!("width: {wide}px; height: {high}px; ");
    style += &if chrome.editorFloats {
        // It can always be reached, whatever the window did meanwhile.
        format!("left: {}px; top: {}px; right: auto; bottom: auto; ", (canvas.w - wide).max(0.0) * chrome.editorX.clamp(0.0, 1.0), top + (canvas.h - high).max(0.0) * chrome.editorY.clamp(0.0, 1.0))
    } else {
        format!("top: {}px; ", top + 8.0)
    };
    if let Some(color) = chrome.editorField { style += &format!("--ed-field: {};", css(color)) }
    style += &look;
    style += &anim::style(&layout, &[], &layout.motion.editor, 0);
    let picked = (studio.picked)().and_then(|id| Some((layout.widget(id)?.clone(), layout.path(id)?)));
    let (tab, left) = ((studio.tab)(), chrome.editorLeft);
    let (page, tiled) = (studio.open_page(), layout.pages.get(studio.open_page()).is_some_and(|p| p.tile.kind != TileKind::free));
    // The tabs in the user's order. The one that brings hidden ones back always stays.
    let mut tabs: Vec<(f64, Tab, String, String)> = TABS
        .iter()
        .enumerate()
        .filter_map(|(at, (it, name, symbol))| {
            let own = chrome.tabs.get(*name).cloned().unwrap_or_default();
            let named = if own.name.is_empty() { say(studio, name) } else { own.name };
            (!own.hidden || *it == Tab::App).then(|| (own.place.map_or(at as f64 + 1.0, |p| p - 0.5), *it, named, own.symbol.filter(|s| !s.is_empty()).unwrap_or(symbol.to_string())))
        })
        .collect();
    tabs.sort_by(|a, b| a.0.total_cmp(&b.0));
    let side = if left { "left" } else { "" };
    let tab_style = chrome.editorTabs;
    rsx! {
        aside { id: "editor", class: "moves {side} {surface_class}", style,
            header {
                if let Some((widget, _)) = &picked {
                    button { class: "plain", aria_label: "Back", onclick: move |_| studio.picked.set(None), Symbol { name: "arrow-left" } }
                    strong { "{widget.label()}" }
                } else {
                    strong { {say(studio, "customise")} }
                }
                button { class: "plain", title: "Undo", aria_label: "Undo", disabled: !studio.can_undo(), onclick: move |_| studio.undo(), Symbol { name: "undo-2" } }
                button { class: "plain", title: "Move the editor to the other side", aria_label: "Other side",
                    onclick: move |_| studio.edit("", |layout| (layout.chrome.editorFloats, layout.chrome.editorLeft) = (false, !left)),
                    Symbol { name: if left { "panel-right" } else { "panel-left" } }
                }
                button { class: "done", onclick: move |_| studio.customise(false), {say(studio, "done")} }
            }
            if let Some((widget, path)) = picked {
                for one in [widget] {
                    div { key: "{one.id.0}", class: "scroll", Inspect { widget: one, path: path.clone() } }
                }
            } else {
                nav {
                    for (_ , it , name , symbol) in tabs {
                        button { key: "{it:?}", class: if it == tab { "on" }, title: name.clone(), onclick: move |_| studio.tab.set(it),
                            if tab_style != TabStyle::words { Symbol { name: symbol } }
                            if tab_style != TabStyle::symbols { span { "{name}" } }
                        }
                    }
                }
                for tab in [tab] {
                div { key: "{tab:?}", class: "scroll",
                    if tiled && tab == Tab::Add {
                        p { class: "hint", "This page tiles itself. Drag a widget onto another to swap them, or hold Alt to pull it out."
                            button { class: "link", onclick: move |_| studio.untile(page), "Let me place everything myself" }
                        }
                    }
                    match tab {
                        Tab::Rice => rsx! { RiceTab {} },
                        Tab::Moves => rsx! { MovesTab {} },
                        Tab::Add => rsx! { AddTab {} },
                        Tab::Desktop => rsx! { DesktopTab {} },
                        Tab::Theme => rsx! { ThemeTab {} },
                        Tab::Background => rsx! {
                            BackFields { path: "back", back: layout.back.clone() }
                            Group { title: "weather and old screens", open: true, Fields { entries: under("effects", &layout.effects) } }
                        },
                        Tab::Pages => rsx! { PagesTab {} },
                        Tab::Window => rsx! { Fields { entries: under("window", &layout.window) } },
                        Tab::Mouse => rsx! {
                            Group { title: "cursor", open: true, Fields { entries: under("cursor", &layout.cursor) } }
                            Group { title: "clicks", open: true, Fields { entries: under("touch", &layout.touch) } }
                            Group { title: "what the mouse does in empty places", open: true, Binds { path: "binds", binds: layout.binds.clone(), corners: true } }
                        },
                        Tab::Keys => rsx! { KeysTab {} },
                        Tab::Rules => rsx! { RulesTab {} },
                        Tab::Player => rsx! {
                            Fields { entries: under("habits", &layout.habits) }
                            Group { title: "YouTube's video", open: true, Fields { entries: under("desk", &layout.desk).into_iter().filter(|e| e.key.starts_with("video")).collect::<Vec<_>>() } }
                        },
                        Tab::App => rsx! { AppTab {} },
                        Tab::Saved => rsx! { SavedTab {} },
                        Tab::Everything => rsx! { AllTab {} },
                    }
                }
                }
            }
        }
    }
}

#[component]
fn AddTab() -> Element {
    let studio = use_context::<Studio>();
    let empty = studio.layout.read().is_empty();
    rsx! {
        if empty { button { class: "wide add", onclick: move |_| studio.fill(), Symbol { name: "sparkles" } {say(studio, "start with a full player")} } }
        div { class: "kinds",
            for kind in WidgetKind::ALL.iter().copied() {
                button { key: "{kind.id()}", onclick: move |_| studio.add(kind, None), Symbol { name: kind.icon() } span { {say(studio, kind.name())} } }
            }
        }
        p { class: "hint", "You can also drop pictures, videos, fonts and .conf setups anywhere on the window." }
    }
}
#[component]
fn DesktopTab() -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    rsx! {
        div { class: "desktops",
            for d in DESKTOPS.iter() {
                button { key: "{d.id}", onclick: move |_| studio.use_desktop(d.id), Symbol { name: d.icon } strong { "{d.like}" } span { "{d.about}" } }
            }
        }
        Group { title: "how pages and widgets behave", open: true, Fields { entries: under("desk", &layout.desk).into_iter().filter(|e| !e.key.starts_with("video") && e.key != "tidied").collect::<Vec<_>>() } }
        p { class: "hint", "How things move is under animations, and whole looks are under rice." }
    }
}
#[component]
fn ThemeTab() -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    rsx! {
        div { class: "presets",
            for preset in Preset::all() {
                button {
                    key: "{preset.name}",
                    class: if layout.theme.name == preset.name { "on" },
                    style: "background: linear-gradient(120deg, {preset.back.color}, {preset.back.color2}, {preset.back.color3}); color: {css(preset.theme.text)}; font-family: {font(&preset.theme.titleFont)};",
                    onclick: move |_| studio.wear(preset.name),
                    i { style: "background: {css(preset.theme.accent)};" }
                    "{preset.name}"
                }
            }
        }
        Fields { entries: under("theme", &layout.theme).into_iter().filter(|e| e.key != "name").collect::<Vec<_>>() }
    }
}
/// Only what the chosen kind of background uses.
#[component]
fn BackFields(path: String, back: Backdrop) -> Element {
    let kind = back.kind;
    let used = move |key: &str| match key {
        "color" => true,
        "scene" | "seed" => kind == BackKind::scene,
        "lights" => kind == BackKind::scene && back.scene == Scene::blocks,
        "color2" | "color3" => !matches!(kind, BackKind::color | BackKind::file),
        "fromCover" => !matches!(kind, BackKind::cover | BackKind::file),
        "angle" => matches!(kind, BackKind::gradient | BackKind::cover),
        "speed" => kind == BackKind::aurora,
        "file" => kind == BackKind::file,
        "blur" => matches!(kind, BackKind::aurora | BackKind::cover | BackKind::file | BackKind::scene),
        _ => true,
    };
    let studio = use_context::<Studio>();
    let (seed, scene) = (format!("{path}.seed"), kind == BackKind::scene);
    rsx! {
        Fields { entries: under(&path, &back).into_iter().filter(|e| used(&e.key.replace("back.", ""))).collect::<Vec<_>>() }
        if scene { button { class: "wide add", onclick: move |_| studio.set(&seed, &rand::random_range(1..200).to_string()), Symbol { name: "dices" } "draw another one" } }
        if kind == BackKind::file && path == "back" { button { class: "wide", onclick: move |_| studio.paint_from(false, false), Symbol { name: "pipette" } "colour the whole app from this picture" } }
    }
}

#[component]
fn PagesTab() -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let (count, open) = (layout.pages.len(), studio.open_page());
    let turning = layout.pages.iter().filter(|p| !p.drawer).count();
    let endless = layout.desk.flow == Flow::canvas;
    rsx! {
        for (at , page) in layout.pages.iter().enumerate() {
            div { key: "{page.id.0}", class: if at == open { "item on" } else { "item" },
                div { class: "step-line",
                    button { class: "wide", onclick: move |_| studio.go(at), Symbol { name: if page.drawer { "inbox" } else { "app-window" } } "{at + 1}. {page.name}" }
                    // There has to be one to look at.
                    if count > 1 && (page.drawer || turning > 1) { Order { path: "pages.{at + 1}", at, count } }
                }
                if at == open {
                    Fields {
                        entries: under(&format!("pages.{}", at + 1), &Page { widgets: vec![], back: None, tile: Tile::default(), ..page.clone() })
                            .into_iter()
                            .filter(|e| !e.key.starts_with("tile") && e.key != "extra" && (e.key != "drawer" || page.drawer || turning > 1) && (endless || !["across", "down"].contains(&e.key.as_str())))
                            .collect::<Vec<_>>(),
                    }
                    Group { title: "tiling", open: true, TileFields { at } }
                    Group { title: "its own background", open: page.back.is_some(),
                        if let Some(back) = page.back.clone() {
                            BackFields { path: "pages.{at + 1}.back", back }
                            button { class: "wide", onclick: move |_| studio.change(&format!("pages.{}.back", at + 1), Change::Remove), "same as the other pages" }
                        } else {
                            button { class: "wide add", onclick: move |_| studio.change(&format!("pages.{}.back", at + 1), Change::Add), Symbol { name: "plus" } "give this page its own" }
                        }
                    }
                }
            }
        }
        button { class: "wide add", onclick: move |_| studio.new_page(), Symbol { name: "plus" } "new page" }
    }
}
#[component]
fn TileFields(at: usize) -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let Some(tile) = layout.pages.get(at).map(|p| p.tile.clone()) else { return rsx! {} };
    let kind = tile.kind;
    let used = move |key: &str| match key {
        "kind" => true,
        _ if kind == TileKind::free => false,
        "ratio" => matches!(kind, TileKind::main | TileKind::spiral),
        "columns" => matches!(kind, TileKind::columns | TileKind::grid),
        "beside" => kind == TileKind::main,
        _ => true,
    };
    rsx! { Fields { entries: under(&format!("pages.{}.tile", at + 1), &tile).into_iter().filter(|e| used(e.leaf())).collect::<Vec<_>>() } }
}

#[component]
fn KeysTab() -> Element {
    let studio = use_context::<Studio>();
    let keys = studio.layout.read().keys.clone();
    let count = keys.len();
    rsx! {
        for (at , key) in keys.into_iter().enumerate() {
            div { key: "{at}", class: "item",
                Fields { entries: under(&format!("keys.{}", at + 1), &Key { steps: vec![], ..key.clone() }).into_iter().filter(|e| e.key != "extra").collect::<Vec<_>>() }
                Steps { path: "keys.{at + 1}.steps", steps: key.steps }
                Order { path: "keys.{at + 1}", at, count }
            }
        }
        More { path: "keys", label: "new shortcut" }
    }
}
#[component]
fn RulesTab() -> Element {
    let studio = use_context::<Studio>();
    let rules = studio.layout.read().rules.clone();
    let count = rules.len();
    rsx! {
        p { class: "hint", "When this happens, do that. Rules work while insomniac is open." }
        for (at , rule) in rules.into_iter().enumerate() {
            div { key: "{at}", class: "item",
                Fields { entries: under(&format!("rules.{}", at + 1), &Rule { steps: vec![], ..rule.clone() }).into_iter().filter(|e| rule.when == Moment::clock || !["hour", "minute"].contains(&e.key.as_str())).collect::<Vec<_>>() }
                Steps { path: "rules.{at + 1}.steps", steps: rule.steps }
                Order { path: "rules.{at + 1}", at, count }
            }
        }
        More { path: "rules", label: "new rule" }
    }
}

#[component]
fn AppTab() -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let whole = &layout.chrome;
    let part = |what: &[&str]| under("chrome", whole).into_iter().filter(|e| e.section == "chrome" && what.contains(&e.key.as_str())).collect::<Vec<_>>();
    let motion = &layout.motion;
    rsx! {
        p { class: "hint", "Everything that belongs to the app itself. Nothing set means it follows the theme." }
        Group { title: "plus button", symbol: "plus", open: true,
            Fields { entries: part(&["plus", "plusInBar", "plusX", "plusY"]) }
            ButtonFields { path: "chrome.plusLook", look: whole.plusLook.clone() }
            Group { title: "what it does instead of opening this", Steps { path: "chrome.plusSteps", steps: whole.plusSteps.clone() } }
        }
        Group { title: "first screen", symbol: "sparkles",
            Fields { entries: part(&["starter", "welcomeX", "welcomeY"]) }
            Fields { entries: under("chrome.welcome", &whole.welcome) }
            Group { title: "its big plus", ButtonFields { path: "chrome.welcomeLook", look: whole.welcomeLook.clone() } }
            Group { title: "how it moves", Plays { path: "motion.welcome", plays: motion.welcome.clone() } }
        }
        Group { title: "page dots", symbol: "ellipsis",
            Fields { entries: part(&["dots", "dotOn", "dotOff", "dotSize", "dotLong", "dotGap", "dotShape", "dotsX", "dotsY"]) }
            Group { title: "the box around them", Fields { entries: under("chrome.dotBox", &whole.dotBox) } }
            Group { title: "how they move", Plays { path: "motion.dots", plays: motion.dots.clone() } }
        }
        Group { title: "messages", symbol: "message-circle",
            Fields { entries: part(&["messageAtBottom", "messageX", "messageY"]) }
            Fields { entries: under("chrome.message", &whole.message) }
            Group { title: "how they move", Plays { path: "motion.message", plays: motion.message.clone() } }
        }
        Group { title: "this editor", symbol: "brush",
            Fields { entries: part(&["editorWidth", "editorHeight", "editorLeft", "editorFloats", "editorTabs", "editorField", "scrollbar", "scrollbarSize"]) }
            Fields { entries: under("chrome.editor", &whole.editor) }
            Group { title: "how it moves", Plays { path: "motion.editor", plays: motion.editor.clone() } }
            for (it , name , symbol) in TABS {
                Group { key: "{name}", title: "tab: {name}", symbol, Fields { entries: under(&format!("chrome.tabs.{name}"), &whole.tabs.get(name).cloned().unwrap_or_default()).into_iter().filter(|e| it != Tab::App || e.leaf() != "hidden").collect::<Vec<_>>() } }
            }
        }
        Group { title: "right click menu", symbol: "mouse-pointer-click",
            Fields { entries: part(&["menuUsual"]) }
            Group { title: "your own entries", open: true,
                for (at , item) in whole.menuItems.iter().enumerate() {
                    div { key: "{at}", class: "item",
                        Fields { entries: under(&format!("chrome.menuItems.{}", at + 1), &MenuItem { steps: vec![], ..item.clone() }) }
                        Steps { path: "chrome.menuItems.{at + 1}.steps", steps: item.steps.clone() }
                        Order { path: "chrome.menuItems.{at + 1}", at, count: whole.menuItems.len() }
                    }
                }
                More { path: "chrome.menuItems", label: "new entry" }
            }
            Fields { entries: under("chrome.menu", &whole.menu) }
            Group { title: "how it moves", Plays { path: "motion.menu", plays: motion.menu.clone() } }
        }
        Group { title: "handles and grid", symbol: "move", Fields { entries: part(&["pickColor", "handleFill", "handleSize", "handleShape", "gridColor"]) } }
        Group { title: "overview", symbol: "layout-grid",
            Fields { entries: under("chrome.overview", &whole.overview) }
            Group { title: "how it moves", Plays { path: "motion.overview", plays: motion.overview.clone() } }
        }
        Group { title: "drawers", symbol: "inbox",
            Fields { entries: under("chrome.drawer", &whole.drawer) }
            Group { title: "how they move", Plays { path: "motion.drawer", plays: motion.drawer.clone() } }
        }
        Group { title: "map of the endless canvas", symbol: "map", Fields { entries: under("chrome.map", &whole.map) } }
        Group { title: "other words for anything in here", symbol: "pencil",
            p { class: "hint", "Write a name exactly as it stands in the editor or a menu, and what it should say instead." }
            for (at , rename) in whole.renames.iter().enumerate() {
                div { key: "{at}", class: "item",
                    Fields { entries: under(&format!("chrome.renames.{}", at + 1), rename) }
                    Order { path: "chrome.renames.{at + 1}", at, count: whole.renames.len() }
                }
            }
            More { path: "chrome.renames", label: "another word" }
        }
        Group { title: "everything the app says",
            p { class: "hint", "The parts in braces are filled in." }
            for notice in Notice::ALL.iter().copied() {
                TextBox { key: "{notice.id()}", placeholder: notice.name(), value: layout.chrome.words.get(notice.id()).cloned().unwrap_or_default(),
                    put: move |text: String| studio.set(&format!("chrome.words.{}", notice.id()), &word(&text))
                }
            }
        }
        Group { title: "your own CSS for the whole app",
            p { class: "hint", "Changes anything on screen, like eww or waybar. It is kept in style.css next to insomniac.conf." }
            TextBox { class: "tall", long: true, value: studio.css.read().clone(), placeholder: ".kind-cover {{ filter: hue-rotate(90deg); }}",
                put: move |text: String| {
                    if home::write(&home::css(), &text).is_err() { studio.music.say(Notice::storageFull, &[]) }
                    let mut css = studio.css;
                    css.set(text);
                }
            }
        }
    }
}

/// Nothing typed means the usual words.
fn word(text: &str) -> String {
    if text.is_empty() { "same".into() } else { json!(text).to_string() }
}
fn open_folder() {
    _ = std::process::Command::new(if cfg!(windows) { "explorer" } else { "xdg-open" }).arg(&*home::HOME).spawn();
}
#[component]
fn SavedTab() -> Element {
    let studio = use_context::<Studio>();
    let mut name = use_signal(String::new);
    let mut sure = use_signal(String::new);
    let mut keep = move || {
        let called = home::clean(&name.peek());
        if !name.peek().trim().is_empty() {
            studio.keep_setup(&called);
            name.set(String::new());
        }
    };
    rsx! {
        div { class: "step-line",
            TextBox { value: "{name}", placeholder: "name for how it looks now", put: move |text| name.set(text), enter: move |()| keep() }
            button { class: "done", onclick: move |_| keep(), "save" }
        }
        for setup in (studio.setups)() {
            div { key: "{setup}", class: "step-line",
                button { class: "wide", onclick: { let setup = setup.clone(); move |_| studio.use_setup(&home::setup(&setup), &setup) }, Symbol { name: "bookmark" } "{setup}" }
                button { class: "plain", aria_label: "Delete {setup}",
                    onclick: {
                        let setup = setup.clone();
                        move |_| if *sure.peek() == setup { studio.drop_setup(&setup) } else { sure.set(setup.clone()) }
                    },
                    if *sure.read() == setup { "delete?" } else { Symbol { name: "trash-2" } }
                }
            }
        }
        button { class: "wide", onclick: move |_| {
                dioxus::core::spawn_forever(async move {
                    if let Some(file) = rfd::AsyncFileDialog::new().add_filter("insomniac setups", &["conf", "txt"]).pick_file().await { studio.use_setup(file.path(), &file.file_name()) }
                });
            }, Symbol { name: "folder-open" } "use a setup from a file…" }
        button { class: "wide", onclick: move |_| studio.page_order(json!({ "copy": studio.layout.peek().text(false) })), Symbol { name: "copy" } "copy this setup as text" }
        button { class: "wide", onclick: |_| open_folder(), Symbol { name: "folder" } "open the folder with all of it" }
        p { class: "hint", "A setup is one text file. Send it to a friend, or keep it with your dotfiles. Pictures, videos and fonts are in the files folder next to it." }
    }
}

/// Every setting there is, by name, and the same as text.
#[component]
fn AllTab() -> Element {
    let studio = use_context::<Studio>();
    let mut find = use_signal(String::new);
    let mut text = use_signal(|| None::<String>);
    let mut problems = use_signal(Vec::<setting::Problem>::new);
    let found = use_memo(move || {
        let layout = studio.layout.read();
        let words: Vec<String> = find.read().to_lowercase().split_whitespace().map(String::from).collect();
        let all: Vec<(String, Entry)> = entries(&*layout)
            .into_iter()
            .map(|e| (layout.title(&e.section), e))
            .filter(|(title, e)| { let all = format!("{title} {} {}", e.label, e.path()).to_lowercase(); words.iter().all(|w| all.contains(w.as_str())) })
            .collect();
        (all.len(), all.into_iter().take(120).collect::<Vec<_>>())
    });
    if let Some(now) = text() {
        return rsx! {
            div { class: "step-line",
                button { class: "wide", onclick: move |_| text.set(None), Symbol { name: "arrow-left" } "back to the list" }
                button { class: "done", onclick: move |_| {
                    let mut new = Layout::default();
                    let wrong = setting::apply(&text.peek().clone().unwrap_or_default(), &mut new);
                    if wrong.is_empty() && new.pages.iter().any(|p| !p.drawer) { studio.edit("", |layout| *layout = new) }
                    problems.set(wrong);
                }, "use it" }
            }
            for p in problems() { p { class: "hint wrong", "line {p.line}: {p.text}" } }
            TextBox { class: "config", long: true, value: now, put: move |new| text.set(Some(new)) }
        };
    }
    let (count, shown) = found();
    let mut last = String::new();
    rsx! {
        div { class: "step-line",
            TextBox { focus: true, value: "{find}", placeholder: "find any setting", put: move |text| find.set(text) }
            button { title: "Edit as text", onclick: move |_| text.set(Some(studio.layout.peek().text(false))), Symbol { name: "file-text" } "text" }
        }
        for (title , entry) in shown {
            Fragment { key: "{entry.path()}",
                if std::mem::replace(&mut last, title.clone()) != title { h4 { "{title}" } }
                Field { entry }
            }
        }
        if count > 120 { p { class: "hint", "and {count - 120} more, search to see them" } }
    }
}

// MARK: One widget

#[component]
fn Inspect(widget: Widget, path: String) -> Element {
    let studio = use_context::<Studio>();
    let (kind, id) = (widget.kind, widget.id.0);
    let options = under(&format!("{path}.options"), &Options { steps: vec![], modules: vec![], lines: vec![], buttons: Default::default(), texts: Default::default(), words: Default::default(), ..widget.options.clone() });
    let own = |keys: &[&str]| options.iter().filter(|e| keys.contains(&e.key.trim_start_matches("options."))).cloned().collect::<Vec<_>>();
    let bar: Vec<Entry> = options.iter().filter(|e| e.path().contains(".options.bar.")).cloned().collect();
    let place = under(&path, &Widget { binds: vec![], look: Look::default(), options: Options::default(), ..widget.clone() });
    let plain = |keys: &[&str]| place.iter().filter(|e| keys.contains(&e.key.as_str())).cloned().collect::<Vec<_>>();
    let stuck = widget.edge != Edge::none;
    rsx! {
        Fields { entries: own(kind.options()) }
        if matches!(kind, WidgetKind::text | WidgetKind::fetch) { Braces {} }
        if kind == WidgetKind::fetch { Arts { path: "{path}.options.art" } }
        if kind == WidgetKind::lyrics { Group { title: "what the sung line does", symbol: "clapperboard", open: true, Plays { path: "{path}.options.lines", plays: widget.options.lines.clone(), lines: true } } }
        if kind == WidgetKind::panel && widget.options.modules.iter().any(|m| m.kind == ModuleKind::bars) { Group { title: "sound bars", symbol: "audio-lines", Fields { entries: own(WidgetKind::bars.options()) } } }
        if kind == WidgetKind::button { Group { title: "what it does", open: true, Steps { path: "{path}.options.steps", steps: widget.options.steps.clone() } } }
        if kind == WidgetKind::panel { Group { title: "pieces", open: true, Modules { path: "{path}.options.modules", modules: widget.options.modules.clone() } } }
        for piece in kind.pieces() {
            Group { key: "button-{piece.id}", title: if kind == WidgetKind::button { "how it looks".to_string() } else { format!("{} button", piece.name) }, symbol: piece.symbol, open: kind == WidgetKind::button,
                ButtonFields { path: "{path}.options.buttons.{piece.id}", look: widget.options.buttons.get(piece.id).cloned().unwrap_or_default() }
            }
        }
        for (part , name) in kind.texts().iter().copied() {
            Group { key: "text-{part}", title: if name == "text" { "how the text looks" } else { name }, symbol: "type",
                Fields { entries: under(&format!("{path}.options.texts.{part}"), &widget.options.texts.get(part).cloned().unwrap_or_default()) }
            }
        }
        if kind.has_bar() || kind == WidgetKind::panel { Group { title: "bar", symbol: "sliders-horizontal", Fields { entries: bar } } }
        if !kind.words().is_empty() {
            Group { title: "its words", symbol: "pencil",
                for (id , usual) in kind.words() {
                    TextBox { key: "{id}", placeholder: usual, value: widget.options.words.get(id).cloned().unwrap_or_default(),
                        put: {
                            let path = format!("{path}.options.words.{id}");
                            move |text: String| studio.set(&path, &word(&text))
                        }
                    }
                }
            }
        }
        Group { title: "its animations", symbol: "clapperboard", open: true, Plays { path: "{path}.look.animate", plays: widget.look.animate.clone() } }
        Group { title: "colours, glass, border and shadow", symbol: "palette", open: true, Fields { entries: under(&format!("{path}.look"), &Look { animate: vec![], ..widget.look.clone() }) } }
        Group { title: "place", symbol: "move",
            Fields { entries: plain(&["name", "pinned", "edge", "shown", "floats", "share", "height"]) }
            if stuck { Fields { entries: plain(&["edgeGap"]) } } else { Fields { entries: plain(&["x", "y", "w", "h"]) } }
        }
        Group { title: "what the mouse does on it", symbol: "mouse-pointer-click", Binds { path: "{path}.binds", binds: widget.binds.clone(), corners: false } }
        div { class: "kinds short",
            button { onclick: move |_| studio.duplicate(id), Symbol { name: "copy" } span { "duplicate" } }
            button { onclick: move |_| studio.raise(id), Symbol { name: "bring-to-front" } span { "to the front" } }
            button { onclick: move |_| studio.look_for_all(id), Symbol { name: "paint-roller" } span { "look for all" } }
            button { onclick: move |_| studio.remove(id), Symbol { name: "trash-2" } span { "remove" } }
        }
    }
}
#[component]
fn Modules(path: String, modules: Vec<Module>) -> Element {
    let count = modules.len();
    rsx! {
        for (at , module) in modules.into_iter().enumerate() {
            OneModule { key: "{at}-{count}", path: "{path}.{at + 1}", module, at, count }
        }
        More { path, label: "another piece" }
    }
}
#[component]
fn OneModule(path: String, module: Module, at: usize, count: usize) -> Element {
    use ModuleKind::*;
    let mut open = use_signal(|| false);
    let kind = module.kind;
    let all = under(&path, &Module { steps: vec![], look: Default::default(), button: Default::default(), ..module.clone() });
    let pick = |key: &str| all.iter().filter(|e| e.leaf() == key && e.key == key).cloned().collect::<Vec<_>>();
    rsx! {
        div { class: "item",
            div { class: "step-line",
                button { class: "wide", onclick: move |_| open.toggle(), Symbol { name: if open() { "chevron-down" } else { "chevron-right" } } if kind == button { "{module.steps.first().map_or(kind.name(), |s| s.action.name())}" } else { "{kind.name()}" } }
                Order { path: path.clone(), at, count }
            }
            if open() {
                Fields { entries: pick("kind") }
                match kind {
                    button => rsx! {
                        Steps { path: "{path}.steps", steps: module.steps.clone() }
                        ButtonFields { path: "{path}.button", look: module.button.clone() }
                    },
                    progress | volume | bars => rsx! { Fields { entries: pick("width") } },
                    gap | cover | window => rsx! {},
                    _ => rsx! {
                        if kind == text { Fields { entries: pick("text") } Braces {} }
                        Fields { entries: under(&format!("{path}.look"), &module.look) }
                    },
                }
            }
        }
    }
}

/// What can be written in braces.
#[component]
fn Braces() -> Element {
    rsx! {
        Group { title: "words that fill themselves in", symbol: "braces",
            div { class: "braces", for (name , about) in FACTS { span { key: "{name}", b { "{{{name}}}" } " {about}" } } }
        }
    }
}
#[component]
fn Arts(path: String) -> Element {
    let studio = use_context::<Studio>();
    let mut all: Vec<&'static str> = vec![];
    rice::RICES.iter().for_each(|r| if !all.contains(&r.art) { all.push(r.art) });
    rsx! {
        div { class: "arts",
            for (n , art) in all.into_iter().enumerate() {
                button { key: "{n}", aria_label: "Drawing {n + 1}", onclick: { let path = path.clone(); move |_| studio.set(&path, &json!(art).to_string()) }, pre { "{art}" } }
            }
        }
    }
}

// MARK: Rice

#[component]
fn RiceTab() -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let mut find = use_signal(String::new);
    let mut pasted = use_signal(String::new);
    let words = find.read().to_lowercase();
    let gap = layout.pages.iter().map(|p| p.tile.gap).next().unwrap_or(12.0);
    let part = |names: &[&str]| under("theme", &layout.theme).into_iter().filter(|e| names.contains(&e.key.as_str())).collect::<Vec<_>>();
    let theme = |names: &[&str]| part(names);
    let mix = move |_| {
        let (rice, scheme) = (&rice::RICES[rand::random_range(0..rice::RICES.len())], &rice::SCHEMES[rand::random_range(0..rice::SCHEMES.len())]);
        studio.use_rice(rice.name);
        studio.edit("scheme", |layout| rice::paint(layout, scheme.name, &scheme.colors));
    };
    let list = |soviet: bool| rice::RICES.iter().filter(move |r| r.soviet == soviet);
    let now = layout.theme.name.clone();
    rsx! {
        p { class: "hint", "One click changes the whole look. Your widgets, words, keys and own animations stay, and undo brings the old look back." }
        for (soviet , title) in [(true, "post-soviet"), (false, "more rices")] {
            h4 { key: "{title}", {say(studio, title)} }
            div { class: "rices",
                for r in list(soviet) {
                    RiceCard { key: "{r.name}", name: r.name, on: now == r.name }
                }
            }
        }
        button { class: "wide add", onclick: mix, Symbol { name: "shuffle" } {say(studio, "mix me one")} }
        h4 { {say(studio, "colours for all of it")} }
        div { class: "step-line",
            button { onclick: move |_| studio.paint_from(true, false), Symbol { name: "pipette" } "from the cover" }
            button { onclick: move |_| studio.paint_from(true, true), Symbol { name: "sun" } "light, from the cover" }
        }
        TextBox { value: "{find}", placeholder: "find colours, like nord", put: move |text| find.set(text) }
        div { class: "schemes",
            for s in rice::SCHEMES.iter().filter(|s| words.split_whitespace().all(|w| s.name.contains(w))) {
                button { key: "{s.name}", class: if layout.palette.name == s.name { "on" }, style: "background: {s.colors[0]}; color: {s.colors[5]};", onclick: move |_| studio.use_scheme(s.name),
                    span { "{s.name}" }
                    div { class: "swatches", for n in 8..15 { i { key: "{n}", style: "background: {s.colors[n]};" } } }
                }
            }
        }
        Group { title: "each colour", symbol: "palette",
            p { class: "hint", "Change one, and everything painted with it changes too." }
            Fields { entries: under("palette", &layout.palette) }
        }
        Group { title: "paste a colour scheme", symbol: "clipboard",
            p { class: "hint", "Any base16 file works, or just sixteen colours." }
            TextBox { long: true, value: "{pasted}", placeholder: "base00: \"1e1e2e\" …", put: move |text: String| {
                pasted.set(text.clone());
                if let Some((name, colors)) = rice::read_scheme(&text) { studio.edit("scheme", |layout| rice::paint(layout, &name, &colors)) }
            } }
        }
        Group { title: "borders, corners and gaps", symbol: "square-dashed", open: true,
            div { class: "field", role: "group", aria_label: "gaps on every page",
                span { class: "label", {say(studio, "gaps on every page")} }
                div { class: "control",
                    Slider { low: 0.0, high: 60.0, step: "1", value: gap, label: "Gaps", moving: move |v: f64| studio.edit("gaps", |layout| layout.pages.iter_mut().for_each(|p| (p.tile.gap, p.tile.margin, p.tile.top, p.tile.bottom) = (v, v, v, v))) }
                }
            }
            Fields { entries: theme(&["behindText", "radius", "border", "border2", "borderWidth", "borderSpin", "borderHover", "others", "shadow", "shadowSize", "frameTop", "frameFill", "frameText"]) }
        }
        Group { title: "weather and old screens", symbol: "snowflake", Fields { entries: under("effects", &layout.effects) } }
    }
}
/// A little window in the colours, corners and borders of the rice.
#[component]
fn RiceCard(name: &'static str, on: bool) -> Element {
    let studio = use_context::<Studio>();
    let made = use_hook(|| {
        let mut layout = Layout { pages: vec![Page::default()], ..Layout::default() };
        let rice = rice::RICES.iter().find(|r| r.name == name)?;
        rice::wear(&mut layout, rice, crate::desk::Size { w: 1180.0, h: 720.0 }, None);
        Some(std::rc::Rc::new((layout, rice.about)))
    });
    let Some(made) = made else { return rsx! {} };
    let (layout, about) = (&made.0, made.1);
    let (theme, colors) = (&layout.theme, layout.palette.colors());
    let border = theme.border.or(theme.borderHover).map_or("transparent".into(), css);
    let second = theme.border2.map_or(border.clone(), css);
    let glass = theme.glass.with(theme.glass.a.max(0.6));
    let bars: Vec<&Widget> = layout.pages[0].widgets.iter().filter(|w| w.kind == WidgetKind::panel).collect();
    let round = (theme.radius / 3.0).min(9.0);
    rsx! {
        button { class: if on { "rice on" } else { "rice" }, title: about, onclick: move |_| studio.use_rice(name),
            div { class: "rice-view",
                Scenery { back: layout.back.clone() }
                for (n , bar) in bars.into_iter().enumerate() { i { key: "bar-{n}", class: "rice-bar {bar.edge.id()} {bar.options.islands.id()}", style: "--fill: {glass}; border-radius: {bar.look.radius.unwrap_or(0.0) / 3.0}px;" } }
                for n in 0..3 { div { key: "{n}", class: "rice-window w{n}", style: "border-radius: {round}px; background: linear-gradient({glass}, {glass}) padding-box, linear-gradient(120deg, {border}, {second}) border-box; border-width: {(theme.borderWidth * 0.7).max(1.0)}px;", for c in 0..3 { i { key: "{c}", style: "background: {colors[8 + (n * 3 + c) % 8]};" } } } }
            }
            strong { style: "font-family: {font(&theme.titleFont)};", "{name}" }
            span { "{about}" }
        }
    }
}

// MARK: Animations

#[component]
fn MovesTab() -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let motion = &layout.motion;
    let mine = layout.animations.clone();
    let count = mine.len();
    let lists: [(&str, &str, &str, &Vec<Play>); 11] = [
        ("widgets", "every widget", "layout-grid", &motion.widgets), ("buttons", "every button", "circle-dot", &motion.buttons), ("rows", "songs in lists", "list-music", &motion.rows), ("page", "pages", "layers", &motion.page),
        ("editor", "this editor", "brush", &motion.editor), ("menu", "right click menu", "mouse-pointer-click", &motion.menu), ("message", "messages", "message-circle", &motion.message), ("welcome", "first screen", "sparkles", &motion.welcome),
        ("overview", "overview", "layout-dashboard", &motion.overview), ("drawer", "drawers", "inbox", &motion.drawer), ("dots", "page dots", "ellipsis", &motion.dots),
    ];
    let copy = move |animation: &Animation| {
        let taken = studio.layout.peek().animations.clone();
        let name = (1..).map(|n| if n == 1 { format!("my {}", animation.name) } else { format!("my {} {n}", animation.name) }).find(|n| !taken.iter().any(|a| a.name == *n)).unwrap_or_default();
        let new = Animation { name, ..animation.clone() };
        studio.edit("", |layout| layout.animations.push(new));
    };
    rsx! {
        h4 { {say(studio, "all at once")} }
        div { class: "kinds",
            for (name , symbol , _) in anim::SETS { button { key: "{name}", onclick: move |_| studio.use_moves(name), Symbol { name: symbol } span { {say(studio, name)} } } }
        }
        h4 { {say(studio, "what moves, and when")} }
        for (id , title , symbol , plays) in lists {
            Group { key: "{id}", title, symbol, open: !plays.is_empty(), Plays { path: "motion.{id}", plays: plays.clone() } }
        }
        p { class: "hint", "One widget or button can have its own: click it and look for \"its animations\"." }
        h4 { {say(studio, "yours")} }
        for (at , animation) in mine.into_iter().enumerate() {
            OneAnimation { key: "{at}-{count}", animation, at, count }
        }
        button { class: "wide add", onclick: move |_| copy(&Animation { name: "animation".into(), poses: vec![Pose { y: 40.0, turn: -8.0, show: 0.0, ..Pose::default() }, Pose { at: 60.0, y: -10.0, ..Pose::default() }, Pose { at: 100.0, ..Pose::default() }], ..Animation::default() }), Symbol { name: "plus" } {say(studio, "make a new one")} }
        h4 { {say(studio, "ready-made, click one to make it yours")} }
        for (sort , title) in anim::SORTS {
            div { key: "{sort}", class: "moves-grid",
                span { class: "sort", {say(studio, title)} }
                for r in anim::ALL.iter().filter(|r| r.sort == sort) {
                    button { key: "{r.made.name}", class: "demo", onclick: move |_| copy(&r.made),
                        i { style: "--try: {demo(&r.made)};" }
                        span { "{r.made.name}" }
                    }
                }
            }
        }
        Group { title: "movement of pages, buttons and widgets", symbol: "sliders-horizontal", open: true, Fields { entries: under("motion", motion).into_iter().filter(|e| e.section == "motion").collect::<Vec<_>>() } }
    }
}
fn demo(animation: &Animation) -> String {
    anim::shorthand(std::slice::from_ref(animation), &Play { when: Cue::always, play: animation.name.clone(), ..Play::default() }, 1.0, 0.0)
        // It is asked for as if it were the only one, so its number has to be the real one.
        .replace("own-0", &anim::ALL.iter().position(|r| r.made == *animation).map_or("own-0".into(), |at| format!("ready-{at}")))
}
/// Making one: any number of moments, and what is different in each.
#[component]
fn OneAnimation(animation: Animation, at: usize, count: usize) -> Element {
    let studio = use_context::<Studio>();
    let mut open = use_signal(|| at + 1 == count && count > 0);
    let mut chosen = use_signal(|| 0usize);
    let path = format!("animations.{}", at + 1);
    let play = Play { when: Cue::always, play: animation.name.clone(), ..Play::default() };
    let demo = anim::shorthand(&studio.layout.read().animations, &play, 1.0, 0.0);
    let poses = animation.poses.len();
    let pose = chosen().min(poses.saturating_sub(1));
    let plain = under(&path, &Animation { poses: vec![], ..animation.clone() }).into_iter().filter(|e| e.leaf() != "name").collect::<Vec<_>>();
    let add = move |_| {
        studio.edit("", |layout| {
            let poses = &mut layout.animations[at].poses;
            // Halfway to the next one, looking like this one.
            let now = poses.get(pose).cloned().unwrap_or_default();
            let next = poses.get(pose + 1).map_or(100.0, |p| p.at);
            let new = Pose { at: ((now.at + next) / 2.0).round(), ..now };
            poses.insert((pose + 1).min(poses.len()), new);
        });
        chosen.set(pose + 1);
    };
    rsx! {
        div { class: "item",
            div { class: "step-line",
                span { class: "demo on", i { style: "--try: {demo};" } }
                TextBox { value: animation.name.clone(), label: "Name", put: move |text: String| studio.rename_animation(at, &text) }
                button { class: "plain", aria_label: "Edit", onclick: move |_| open.toggle(), Symbol { name: if open() { "chevron-up" } else { "chevron-down" } } }
                Order { path: path.clone(), at, count }
            }
            if open() {
                Fields { entries: plain }
                div { class: "timeline",
                    for (n , p) in animation.poses.iter().enumerate() {
                        button { key: "{n}", class: if n == pose { "on" }, style: "left: {p.at.clamp(0.0, 100.0)}%;", aria_label: "Moment at {p.at}%", onclick: move |_| chosen.set(n), "{p.at.round()}" }
                    }
                }
                div { class: "step-line",
                    button { class: "wide add", onclick: add, Symbol { name: "plus" } "another moment" }
                    if poses > 1 { button { class: "plain", aria_label: "Remove this moment", onclick: { let path = path.clone(); move |_| studio.change(&format!("{path}.poses.{}", pose + 1), Change::Remove) }, Symbol { name: "trash-2" } } }
                }
                if let Some(now) = animation.poses.get(pose) {
                    for (n , now) in [(pose, now.clone())] { div { key: "{n}", class: "group-body", Fields { entries: under(&format!("{path}.poses.{}", n + 1), &now) } } }
                }
            }
        }
    }
}

/// Right click.
#[component]
pub fn ContextMenu() -> Element {
    let mut studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let Some(menu) = (studio.menu)() else { return rsx! {} };
    let chrome = &layout.chrome;
    let widget = menu.widget;
    let own: Vec<MenuItem> = chrome.menuItems.iter().filter(|i| match i.place { Where::both => true, Where::widget => widget.is_some(), Where::empty => widget.is_none() }).cloned().collect();
    let usual: Vec<(&str, &str)> = match widget {
        _ if !chrome.menuUsual => vec![],
        Some(_) => vec![("paintbrush", "customise this"), ("copy", "duplicate"), ("bring-to-front", "to the front"), ("trash-2", "remove")],
        None => vec![("paintbrush", "customise"), ("bowl-chopsticks", "rice"), ("type", "text here"), ("circle-dot", "button here"), ("layout-grid", "overview"), ("undo-2", "undo")],
    };
    let canvas = (studio.canvas)();
    let top = if layout.window.frame == Frame::own { layout.window.height } else { 0.0 };
    let high = (own.len() + usual.len()) as f64 * chrome.menu.size.map_or(38.0, |s| s * 1.35 + 18.0) + 16.0;
    let (x, y) = (menu.at.0.min(canvas.w - 220.0).max(0.0), menu.at.1.min(canvas.h + top - high).max(0.0));
    let at = (menu.at.0, menu.at.1 - top);
    let (class, look) = surface(&chrome.menu);
    let moves = anim::style(&layout, &[], &layout.motion.menu, 0);
    let pick = move |name: &str| {
        studio.menu.set(None);
        match (name, widget) {
            ("customise this", Some(id)) => { studio.customise(true); studio.pick(id) }
            ("duplicate", Some(id)) => { studio.customise(true); studio.duplicate(id) }
            ("to the front", Some(id)) => studio.raise(id),
            ("remove", Some(id)) => studio.remove(id),
            ("rice", _) => { studio.tab.set(Tab::Rice); studio.customise(true) }
            ("text here", _) => studio.add(WidgetKind::text, Some(at)),
            ("button here", _) => studio.add(WidgetKind::button, Some(at)),
            ("overview", _) => studio.act(&Step::new(Action::overview)),
            ("undo", _) => studio.undo(),
            _ => { studio.tab.set(Tab::Add); studio.customise(true) }
        }
    };
    rsx! {
        Veil { onclick: move |_| studio.menu.set(None) }
        div { class: "menu moves {class}", style: "left: {x}px; top: {y}px; {look} {moves}", role: "menu",
            for (symbol , name) in usual {
                button { key: "{name}", disabled: name == "undo" && !studio.can_undo(), onclick: { let mut pick = pick; move |_| pick(name) }, Symbol { name: symbol } {say(studio, name)} }
            }
            for (n , item) in own.into_iter().enumerate() {
                button { key: "own-{n}", onclick: move |_| { studio.menu.set(None); studio.run(&item.steps) },
                    Symbol { name: item.symbol.clone().filter(|s| !s.is_empty()).unwrap_or(item.steps.first().map_or("circle", |s| s.action.icon()).into()) }
                    "{item.name}"
                }
            }
        }
    }
}
