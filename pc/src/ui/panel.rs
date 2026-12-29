//! The editor. It is made from the settings themselves, so whatever can be set can be found here.
use super::fields::*;
use super::parts::*;
use super::{css, font};
use crate::desk::DESKTOPS;
use crate::home;
use crate::model::*;
use crate::model::{Action, Key, Layout};
use crate::notice::Notice;
use crate::setting::{self, Change, Entry, entries};
use crate::studio::{Studio, Tab};
use dioxus::prelude::*;
use serde_json::json;

pub const TABS: [(Tab, &str, &str); 13] = [
    (Tab::Add, "add", "plus"),
    (Tab::Desktop, "desktop", "monitor"),
    (Tab::Theme, "theme", "palette"),
    (Tab::Background, "background", "image"),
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
    let top = if layout.window.frame == Frame::own && !(studio.fullscreen)() { layout.window.height } else { 0.0 };
    let mut style = format!("width: {}px; top: {}px; font-family: {};", chrome.editorWidth.max(240.0), top + 8.0, font(&chrome.editorFont));
    if let Some(color) = chrome.editorText { style += &format!("--ed-text: {};", css(color)) }
    if let Some(color) = chrome.editorAccent { style += &format!("--ed-accent: {}; --ed-on: {};", css(color), css(color.ink())) }
    if let Some(color) = chrome.editorFill { style += &format!("--ed-fill: {};", css(color)) }
    let picked = (studio.picked)().and_then(|id| Some((layout.widget(id)?.clone(), layout.path(id)?)));
    let (tab, left) = ((studio.tab)(), chrome.editorLeft);
    let (page, tiled) = (studio.open_page(), layout.pages.get(studio.open_page()).is_some_and(|p| p.tile.kind != TileKind::free));
    rsx! {
        aside { id: "editor", class: if left { "left" }, style,
            header {
                if let Some((widget, _)) = &picked {
                    button { class: "plain", aria_label: "Back", onclick: move |_| studio.picked.set(None), Symbol { name: "arrow-left" } }
                    strong { "{widget.label()}" }
                } else {
                    strong { "customise" }
                }
                button { class: "plain", title: "Undo", aria_label: "Undo", disabled: !studio.can_undo(), onclick: move |_| studio.undo(), Symbol { name: "undo-2" } }
                button { class: "plain", title: "Move the editor to the other side", aria_label: "Other side", onclick: move |_| studio.set("chrome.editorLeft", if left { "off" } else { "on" }), Symbol { name: if left { "panel-right" } else { "panel-left" } } }
                button { class: "done", onclick: move |_| studio.customise(false), "done" }
            }
            if let Some((widget, path)) = picked {
                for one in [widget] {
                    div { key: "{one.id.0}", class: "scroll", Inspect { widget: one, path: path.clone() } }
                }
            } else {
                nav {
                    for (it , name , symbol) in TABS {
                        button { key: "{name}", class: if it == tab { "on" }, title: name, onclick: move |_| studio.tab.set(it), Symbol { name: symbol } span { "{name}" } }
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
                        Tab::Add => rsx! { AddTab {} },
                        Tab::Desktop => rsx! { DesktopTab {} },
                        Tab::Theme => rsx! { ThemeTab {} },
                        Tab::Background => rsx! { BackFields { path: "back", back: layout.back.clone() } },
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
        if empty { button { class: "wide add", onclick: move |_| studio.fill(), Symbol { name: "sparkles" } "start with a full player" } }
        div { class: "kinds",
            for kind in WidgetKind::ALL.iter().copied() {
                button { key: "{kind.id()}", onclick: move |_| studio.add(kind, None), Symbol { name: kind.icon() } span { "{kind.name()}" } }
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
        Group { title: "animation", open: true, Fields { entries: under("motion", &layout.motion) } }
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
        "color2" | "color3" => !matches!(kind, BackKind::color | BackKind::file),
        "fromCover" => !matches!(kind, BackKind::cover | BackKind::file),
        "angle" => matches!(kind, BackKind::gradient | BackKind::cover),
        "speed" => kind == BackKind::aurora,
        "file" => kind == BackKind::file,
        "blur" => matches!(kind, BackKind::aurora | BackKind::cover | BackKind::file),
        _ => true,
    };
    rsx! { Fields { entries: under(&path, &back).into_iter().filter(|e| used(&e.key.replace("back.", ""))).collect::<Vec<_>>() } }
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
    let chrome = Chrome { words: Default::default(), ..layout.chrome.clone() };
    let all = under("chrome", &chrome);
    let part = |what: &[&str]| all.iter().filter(|e| what.iter().any(|w| e.key.starts_with(w))).cloned().collect::<Vec<_>>();
    rsx! {
        Group { title: "plus button", open: true, Fields { entries: part(&["plus"]) } }
        Group { title: "page dots", open: true, Fields { entries: part(&["dot"]) } }
        Group { title: "messages", Fields { entries: part(&["message"]) } }
        Group { title: "this editor", Fields { entries: part(&["editor", "grid", "scrollbar"]) } }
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
    let options = under(&format!("{path}.options"), &Options { steps: vec![], modules: vec![], buttons: Default::default(), texts: Default::default(), words: Default::default(), ..widget.options.clone() });
    let own = |keys: &[&str]| options.iter().filter(|e| keys.contains(&e.key.trim_start_matches("options."))).cloned().collect::<Vec<_>>();
    let bar: Vec<Entry> = options.iter().filter(|e| e.path().contains(".options.bar.")).cloned().collect();
    let place = under(&path, &Widget { binds: vec![], look: Look::default(), options: Options::default(), ..widget.clone() });
    let plain = |keys: &[&str]| place.iter().filter(|e| keys.contains(&e.key.as_str())).cloned().collect::<Vec<_>>();
    let stuck = widget.edge != Edge::none;
    rsx! {
        Fields { entries: own(kind.options()) }
        if kind == WidgetKind::button { Group { title: "what it does", open: true, Steps { path: "{path}.options.steps", steps: widget.options.steps.clone() } } }
        if kind == WidgetKind::panel { Group { title: "pieces", open: true, Modules { path: "{path}.options.modules", modules: widget.options.modules.clone() } } }
        for piece in kind.pieces() {
            Group { key: "button-{piece.id}", title: if kind == WidgetKind::button { "how it looks".to_string() } else { format!("{} button", piece.name) }, symbol: piece.symbol, open: kind == WidgetKind::button,
                Fields { entries: under(&format!("{path}.options.buttons.{}", piece.id), &widget.options.buttons.get(piece.id).cloned().unwrap_or_default()) }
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
        Group { title: "colours, glass, border and shadow", symbol: "palette", open: true, Fields { entries: under(&format!("{path}.look"), &widget.look) } }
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
                        Fields { entries: under(&format!("{path}.button"), &module.button) }
                    },
                    progress | volume => rsx! { Fields { entries: pick("width") } },
                    gap | cover | window => rsx! {},
                    _ => rsx! {
                        if kind == text { Fields { entries: pick("text") } }
                        Fields { entries: under(&format!("{path}.look"), &module.look) }
                    },
                }
            }
        }
    }
}

/// Right click.
#[component]
pub fn ContextMenu() -> Element {
    let mut studio = use_context::<Studio>();
    let Some(menu) = (studio.menu)() else { return rsx! {} };
    let canvas = (studio.canvas)();
    let (x, y) = (menu.at.0.min(canvas.w - 220.0), menu.at.1.min(canvas.h - 210.0));
    let close = move |_| studio.menu.set(None);
    let top = if studio.layout.read().window.frame == Frame::own { studio.layout.read().window.height } else { 0.0 };
    let at = (menu.at.0, menu.at.1 - top);
    rsx! {
        Veil { onclick: close }
        div { class: "menu", style: "left: {x}px; top: {y}px;", role: "menu",
            if let Some(id) = menu.widget {
                button { onclick: move |_| { studio.customise(true); studio.pick(id) }, Symbol { name: "paintbrush" } "customise this" }
                button { onclick: move |_| { studio.customise(true); studio.duplicate(id) }, Symbol { name: "copy" } "duplicate" }
                button { onclick: move |_| { studio.menu.set(None); studio.raise(id) }, Symbol { name: "bring-to-front" } "to the front" }
                button { onclick: move |_| { studio.menu.set(None); studio.remove(id) }, Symbol { name: "trash-2" } "remove" }
            } else {
                button { onclick: move |_| { studio.tab.set(Tab::Add); studio.customise(true) }, Symbol { name: "paintbrush" } "customise" }
                button { onclick: move |_| studio.add(WidgetKind::text, Some(at)), Symbol { name: "type" } "text here" }
                button { onclick: move |_| studio.add(WidgetKind::button, Some(at)), Symbol { name: "circle-dot" } "button here" }
                button { onclick: move |_| studio.act(&Step::new(Action::overview)), Symbol { name: "layout-grid" } "overview" }
                button { disabled: !studio.can_undo(), onclick: move |_| { studio.menu.set(None); studio.undo() }, Symbol { name: "undo-2" } "undo" }
            }
        }
    }
}
