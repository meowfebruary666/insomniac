use super::parts::*;
use super::widgets::WidgetBody;
use super::{css, font, names};
use crate::desk::{Rect, Size};
use crate::home;
use crate::model::*;
use crate::model::Frame as Top;
use crate::notice::Notice;
use crate::player::State;
use crate::search::Source;
use crate::studio::{Grip, Place, Placed, Studio};
use crate::setting::Now;
use dioxus::prelude::*;

/// How high the bar on top is, which mouse positions have to be freed of.
fn top_of(studio: Studio) -> f64 {
    let look = &studio.layout.peek().window;
    if look.frame == Top::own && !studio.fullscreen.now() { look.height } else { 0.0 }
}
fn spot(studio: Studio, e: &PointerEvent) -> (f64, f64) {
    let at = e.client_coordinates();
    (at.x, at.y - top_of(studio))
}

#[component]
pub fn Board() -> Element {
    let studio = use_context::<Studio>();
    let mut pan = use_signal(|| None::<(f64, f64)>);
    let layout = studio.layout.read();
    let (arranging, endless, overview) = ((studio.arranging)(), studio.endless(), (studio.overview)());
    let camera = (studio.camera)();
    let canvas = (studio.canvas)();
    let grid = layout.desk.grid.max(4.0) * if endless { camera.zoom } else { 1.0 };
    let dots = css(layout.chrome.gridColor.unwrap_or(layout.theme.text.with(0.16)));
    let shift = if endless { ((canvas.w / 2.0 - camera.x * camera.zoom), (canvas.h / 2.0 - camera.y * camera.zoom)) } else { (0.0, 0.0) };
    let dragging = (studio.drag)().is_some();
    let grab = move |e: PointerEvent| {
        use dioxus::html::input_data::MouseButton;
        let button = e.trigger_button();
        if studio.endless() && (button == Some(MouseButton::Primary) || button == Some(MouseButton::Auxiliary)) {
            pan.set(Some(spot(studio, &e)));
        }
        let (mut picked, mut menu) = (studio.picked, studio.menu);
        picked.set(None);
        menu.set(None);
    };
    rsx! {
        if arranging {
            div { class: "grid", style: "background-image: radial-gradient({dots} 1px, transparent 1.4px); background-size: {grid}px {grid}px; background-position: {shift.0}px {shift.1}px;" }
        }
        if endless {
            div { class: "empty", onpointerdown: grab }
            div {
                class: if (studio.panning)() || dragging { "world held" } else { "world" },
                style: "transform: translate({shift.0}px, {shift.1}px) scale({camera.zoom});",
                for at in studio.pages() {
                    {
                        let (x, y) = studio.origin(at);
                        rsx! { div { key: "{layout.pages[at].id.0}", class: "land", style: "left: {x}px; top: {y}px;", PageWidgets { at } } }
                    }
                }
            }
        } else {
            for (n , at) in studio.pages().into_iter().enumerate() {
                {
                    let open = studio.pages().iter().position(|p| *p == (studio.page)()).unwrap_or(0);
                    let side = match n.cmp(&open) { std::cmp::Ordering::Less => "before", std::cmp::Ordering::Equal => "here", _ => "after" };
                    let way = if layout.desk.flow == Flow::upDown { "down" } else { "across" };
                    let strip = if layout.pages[at].tile.kind == TileKind::strip { "strip" } else { "" };
                    rsx! {
                        div { key: "{layout.pages[at].id.0}", class: "page {side} {way} turn-{layout.motion.pages.id()} {strip}", inert: if side != "here" { "true" },
                            div { class: "empty", onpointerdown: grab }
                            PageWidgets { at }
                        }
                    }
                }
            }
        }
        for placed in studio.fixed() {
            Frame { key: "{placed.widget.id.0}", placed, page: 0 }
        }
        Video {}
        if layout.is_empty() && !arranging { Welcome {} }
        if endless { if layout.desk.map && !layout.is_empty() { MiniMap {} } } else { Dots {} }
        if let Some(at) = (studio.drawer)() { Drawer { at } }
        if overview { Overview {} }
        if !arranging { Plus {} }
        // While something is dragged nothing under the mouse may take the movement, least of all the players.
        if dragging {
            div {
                class: "shield",
                onpointermove: move |e| { let (x, y) = spot(studio, &e); studio.dragged(x, y, e.modifiers().shift()) },
                onpointerup: move |e| { let (x, y) = spot(studio, &e); studio.dropped(x, y, e.modifiers().alt()) },
            }
        }
        if let Some(from) = pan() {
            div {
                class: "shield panning",
                onpointermove: move |e| {
                    let now = spot(studio, &e);
                    let mut panning = studio.panning;
                    panning.set(true);
                    studio.pan(now.0 - from.0, now.1 - from.1);
                    pan.set(Some(now));
                },
                onpointerup: move |_| { pan.set(None); studio.settle() },
            }
        }
    }
}

#[component]
fn PageWidgets(at: usize) -> Element {
    let studio = use_context::<Studio>();
    let placed = studio.placed(at);
    let single = studio.layout.read().pages.get(at).is_some_and(|p| p.tile.kind == TileKind::single);
    let front = if single { studio.in_front(at) } else { None };
    let end = placed.iter().filter(|p| p.place == Place::Tiled).map(|p| p.rect.right()).fold(0.0, f64::max);
    let margin = studio.layout.read().pages.get(at).map_or(0.0, |p| p.tile.margin);
    rsx! {
        for placed in placed {
            if front.is_none() || placed.place != Place::Tiled || placed.widget.tile_height().is_some() || front == Some(placed.widget.id.0) {
                Frame { key: "{placed.widget.id.0}", placed, page: at }
            }
        }
        // A strip ends with the same space it starts with.
        i { class: "strip-end", style: "left: {end + margin - 1.0}px;" }
    }
}

/// Everything around a widget: its place, glass, border and shadow, and the handles while customising.
#[component]
fn Frame(placed: Placed, page: usize) -> Element {
    let studio = use_context::<Studio>();
    let Placed { widget, rect, place } = placed;
    let id = widget.id.0;
    let layout = studio.layout.read();
    let (theme, look) = (&layout.theme, &widget.look);
    let arranging = (studio.arranging)();
    let drag = (studio.drag)().filter(|d| d.id == id);
    let rect = drag.map_or(rect, |d| d.now);
    let finish = look.material.unwrap_or(theme.material);
    let radius = look.radius.unwrap_or(theme.radius).min(rect.w.min(rect.h) / 2.0).max(0.0);

    let mut style = format!("left: {}px; top: {}px; width: {}px; height: {}px; --radius: {radius}px;", rect.x, rect.y, rect.w, rect.h);
    let mut var = |name: &str, value: Option<String>| if let Some(value) = value { style += &format!("--{name}: {value};") };
    var("text", look.text.map(css));
    var("accent", look.accent.map(css));
    var("on-accent", look.accent.map(|c| css(c.ink())));
    var("glass", look.glass.map(css));
    var("button", look.button.map(css));
    var("icon", look.icon.or(look.text).map(css));
    var("font", look.font.as_deref().map(font));
    var("title-font", look.font.as_deref().map(font));
    var("scale", (look.scale != 1.0).then(|| look.scale.to_string()));
    var("bold", (look.bold != 0.0).then(|| look.bold.to_string()));
    var("pad", (look.padding != 1.0).then(|| look.padding.to_string()));
    let hidden = arranging && studio.hidden(&widget);
    if look.opacity != 1.0 || hidden { style += &format!("opacity: {};", look.opacity * if hidden { 0.4 } else { 1.0 }) }
    let wobble = drag.map_or((0.0, 0.0), |d| (d.push.0 * layout.motion.wobble * 0.5, d.push.1 * layout.motion.wobble * 0.5));
    if look.turn != 0.0 || wobble != (0.0, 0.0) { style += &format!("transform: rotate({}deg) skew({}deg, {}deg);", look.turn, -wobble.0, -wobble.1) }
    if let Some(shadow) = look.shadow.or(theme.shadow) {
        let size = look.shadowSize.unwrap_or(theme.shadowSize);
        // Loose words and pictures cast the shadow of their own shape.
        let kind = if finish == Finish::none { format!("filter: drop-shadow(0 {}px {size}px {});", size / 4.0, css(shadow)) } else { format!("--shadow: 0 {}px {}px {};", size / 3.0, size * 1.5, css(shadow)) };
        style += &kind;
    }
    let lens = cfg!(windows) && finish == Finish::regular && theme.lens > 0.0;
    if lens { style += &format!("--lens: url(#lens-{id});") }
    let bare = finish == Finish::none && look.border.is_none();
    let border = look.border.or(theme.border).filter(|_| !bare);
    let border2 = look.border2.or(if look.border.is_none() { theme.border2 } else { None });
    let (width, spin) = (look.borderWidth.unwrap_or(theme.borderWidth), look.borderSpin.unwrap_or(theme.borderSpin));
    let play = if spin > 0.0 { "running" } else { "paused" };
    style += &look.css;

    let class = format!(
        "widget kind-{} {}{}{}{}",
        widget.kind.id(),
        made_of(finish),
        if drag.is_some() { " dragged" } else { "" },
        if (studio.picked)() == Some(id) { " picked" } else { "" },
        if place == Place::Free { "" } else { " tiled" }
    );
    let binds = names(&widget.binds);
    rsx! {
        div {
            id: "widget-{id}",
            class,
            style,
            "data-id": id,
            "data-binds": if binds.is_empty() { None } else { Some(binds) },
            oncontextmenu: move |e| {
                e.prevent_default();
                e.stop_propagation();
                let (at, mut menu) = (super::point(&e), studio.menu);
                menu.set(Some(crate::studio::Menu { at, widget: Some(id) }));
            },
            if lens { Lens { id: "lens-{id}", w: rect.w, h: rect.h, radius, bend: theme.lens } }
            div { class: "body", inert: if arranging { "true" }, WidgetBody { widget: widget.clone(), w: rect.w, h: rect.h } }
            if let Some(color) = border {
                match border2 {
                    Some(second) => rsx! { div { class: "rim", style: "padding: {width}px; --one: {css(color)}; --two: {css(second)}; animation-duration: {spin.max(0.01)}s; animation-play-state: {play};" } },
                    None => rsx! { div { class: "rim plain", style: "box-shadow: inset 0 0 0 {width}px {css(color)};" } },
                }
            }
            if arranging { Handles { id, rect, place, picked: (studio.picked)() == Some(id) } }
        }
    }
}

#[component]
fn Handles(id: u64, rect: Rect, place: Place, picked: bool) -> Element {
    let studio = use_context::<Studio>();
    let grab = move |grip| {
        move |e: PointerEvent| {
            if e.trigger_button() == Some(dioxus::html::input_data::MouseButton::Primary) {
                e.stop_propagation();
                studio.grab(id, grip, spot(studio, &e), rect);
            }
        }
    };
    let corners = [("nw", [true, true, false, false]), ("ne", [false, true, true, false]), ("sw", [true, false, false, true]), ("se", [false, false, true, true])];
    let sides = [("w", [true, false, false, false]), ("e", [false, false, true, false]), ("n", [false, true, false, false]), ("s", [false, false, false, true])];
    rsx! {
        div { class: "handles", onpointerdown: grab(Grip::Move),
            if picked {
                for (name , sides) in corners.into_iter().chain(sides) {
                    div { class: "handle {name}", onpointerdown: grab(Grip::Size(sides)) }
                }
                if place != Place::Edge {
                    button { class: "remove", aria_label: "Remove", onpointerdown: |e| e.stop_propagation(), onclick: move |_| studio.remove(id), Symbol { name: "x" } }
                }
            }
        }
    }
}

/// YouTube only allows its player where it can be seen. It takes the place of the cover, or floats when there is none.
#[component]
fn Video() -> Element {
    let studio = use_context::<Studio>();
    let music = studio.music;
    let shown = music.source() == Some(Source::YouTube);
    let (page, canvas) = (studio.open_page(), (studio.canvas)());
    let endless = studio.endless() && (studio.drawer)().is_none();
    let drag = (studio.drag)();
    let find = |all: Vec<Placed>| all.into_iter().filter(|p| p.widget.kind == WidgetKind::cover && !studio.hidden(&p.widget)).map(|p| (p.widget.clone(), drag.filter(|d| d.id == p.widget.id.0).map_or(p.rect, |d| d.now))).find(|p| p.1.w >= 200.0 && p.1.h >= 200.0);
    let mut spot = find(studio.placed(page)).or_else(|| find(studio.fixed()));
    if endless {
        let (x, y) = studio.origin(page);
        let whole = Rect::new(0.0, 0.0, canvas.w, canvas.h);
        spot = spot.map(|(w, r)| (w, (studio.camera)().on_screen(r.moved(x, y), canvas))).filter(|(_, r)| r.w >= 200.0 && whole.holds(r.middle().0, r.middle().1));
    }
    let layout = studio.layout.read();
    let desk = &layout.desk;
    let (rect, radius) = match spot {
        Some((w, r)) if !(studio.overview)() => (r, w.look.radius.unwrap_or(layout.theme.radius)),
        _ => {
            let (w, h) = (desk.video.max(200.0), (desk.video * 0.5625).max(200.0));
            (Rect::new((canvas.w - w) * desk.videoX.clamp(0.0, 1.0), (canvas.h - h) * desk.videoY.clamp(0.0, 1.0), w, h), layout.theme.radius)
        }
    };
    let held = (studio.panning)() || drag.is_some();
    // The frame must never leave the page, or the song starts over.
    let place = if shown { format!("left: {}px; top: {}px; width: {}px; height: {}px; border-radius: {radius}px;", rect.x, rect.y, rect.w, rect.h) } else { "left: -900px; top: 0; width: 320px; height: 200px;".into() };
    rsx! {
        div { class: if held { "video held" } else { "video" }, style: place,
            iframe { id: "players", src: "{home::SITE}/players.html", allow: "autoplay; encrypted-media", title: "Player" }
        }
    }
}

#[component]
fn Welcome() -> Element {
    let studio = use_context::<Studio>();
    let music = studio.music;
    rsx! {
        div { class: "welcome",
            button { class: "press glass huge", aria_label: "Add something", onclick: move |_| studio.customise(true), Symbol { name: "plus" } }
            p { {music.word(Notice::welcome, &[])} }
            button { class: "link", onclick: move |_| studio.fill(), {music.word(Notice::starter, &[])} }
        }
    }
}
#[component]
fn Plus() -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let chrome = &layout.chrome;
    let in_bar = chrome.plusInBar && layout.window.frame == Top::own && !(studio.fullscreen)();
    if !chrome.plus || in_bar || layout.is_empty() {
        return rsx! {};
    }
    rsx! {
        div { class: "plus", style: "left: {chrome.plusX * 100.0}%; top: {chrome.plusY * 100.0}%;",
            Press { look: chrome.plusLook.clone(), symbol: "plus", label: "Customise", size: 38.0, onclick: move |_| studio.customise(true) }
        }
    }
}
#[component]
fn Dots() -> Element {
    let studio = use_context::<Studio>();
    let (layout, pages) = (studio.layout.read(), studio.pages());
    let chrome = &layout.chrome;
    if !chrome.dots || pages.len() < 2 {
        return rsx! {};
    }
    let on = css(chrome.dotOn.unwrap_or(layout.theme.text.with(0.9)));
    let off = css(chrome.dotOff.unwrap_or(layout.theme.text.with(0.35)));
    rsx! {
        div { class: "dots", style: "top: {chrome.dotsY * 100.0}%; --dot: {chrome.dotSize}px; --on: {on}; --off: {off};",
            for at in pages {
                button { class: if at == (studio.page)() { "on" }, title: layout.pages[at].name.clone(), aria_label: layout.pages[at].name.clone(), onclick: move |_| studio.go(at) }
            }
        }
    }
}

#[component]
fn Drawer(at: usize) -> Element {
    let mut studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let back = layout.pages.get(at).and_then(|p| p.back.clone());
    rsx! {
        div { class: "drawer", style: "--dim: {layout.desk.drawerDim};",
            div { class: "drawer-close", onclick: move |_| if !(studio.arranging)() { studio.drawer.set(None) } }
            if let Some(back) = back { Scenery { back } }
            div { class: "drawer-page", PageWidgets { at } }
        }
    }
}

/// Little drawings of a page: its background and a box for every widget.
#[component]
fn Sketch(at: usize) -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let (canvas, back) = ((studio.canvas)(), layout.pages[at].back.clone().unwrap_or_else(|| layout.back.clone()));
    let (second, third) = if back.kind == BackKind::color { (back.color, back.color) } else { (back.color2, back.color3) };
    let part = |v: f64, whole: f64| v / whole * 100.0;
    let all = studio.placed(at).into_iter().chain(studio.fixed());
    rsx! {
        div { class: "sketch", style: "aspect-ratio: {canvas.w} / {canvas.h}; background: linear-gradient(135deg, {css(back.color)}, {css(second)}, {css(third)});",
            for p in all {
                div { class: "box", style: "left: {part(p.rect.x, canvas.w)}%; top: {part(p.rect.y, canvas.h)}%; width: {part(p.rect.w, canvas.w)}%; height: {part(p.rect.h, canvas.h)}%;", Symbol { name: p.widget.kind.icon() } }
            }
        }
    }
}
#[component]
fn Overview() -> Element {
    let mut studio = use_context::<Studio>();
    let layout = studio.layout.read();
    rsx! {
        div { class: "overview", onclick: move |_| studio.overview.set(false),
            for at in 0..layout.pages.len() {
                button { class: if at == (studio.page)() { "on" }, onclick: move |e| { e.stop_propagation(); studio.go(at) },
                    Sketch { at }
                    span { class: "name", Symbol { name: if layout.pages[at].drawer { "inbox" } else { "app-window" } } "{layout.pages[at].name}" }
                }
            }
        }
    }
}

/// The whole canvas in small. Clicking goes there.
#[component]
fn MiniMap() -> Element {
    let mut studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let (desk, camera, canvas) = (&layout.desk, (studio.camera)(), (studio.canvas)());
    let view = Rect::new(camera.x - canvas.w / 2.0 / camera.zoom, camera.y - canvas.h / 2.0 / camera.zoom, canvas.w / camera.zoom, canvas.h / camera.zoom);
    let all = studio.spread();
    let pages = studio.pages().into_iter().map(|at| { let (x, y) = studio.origin(at); Rect::new(x, y, canvas.w, canvas.h) });
    let whole = Rect::around(pages.chain([view])).unwrap_or(view);
    let scale = desk.mapSize / whole.w.max(whole.h).max(1.0);
    let size = Size { w: whole.w * scale, h: whole.h * scale };
    let place = move |r: Rect| format!("left: {}px; top: {}px; width: {}px; height: {}px;", (r.x - whole.x) * scale, (r.y - whole.y) * scale, r.w * scale, r.h * scale);
    let stays = desk.mapStays || (studio.panning)() || camera.zoom < 0.9 || (studio.arranging)();
    let fill = css(desk.mapFill.unwrap_or(layout.theme.back_of_map()));
    let boxes = css(desk.mapWidgets.unwrap_or(layout.theme.text.with(0.35)));
    let seen = css(desk.mapView.unwrap_or(layout.theme.accent));
    rsx! {
        div {
            class: if stays { "map" } else { "map rests" },
            style: "left: {desk.mapX * 100.0}%; top: {desk.mapY * 100.0}%; width: {size.w}px; height: {size.h}px; background: {fill};",
            onclick: move |e| {
                let at = e.element_coordinates();
                studio.camera.with_mut(|c| (c.x, c.y) = (whole.x + at.x / scale, whole.y + at.y / scale));
                studio.follow_camera();
            },
            for (_ , id , rect) in all {
                i { key: "{id}", style: "{place(rect)} background: {boxes};" }
            }
            i { class: "view", style: "{place(view)} border-color: {seen};" }
        }
    }
}
impl Theme {
    fn back_of_map(&self) -> crate::setting::Color {
        self.text.ink().with(0.35)
    }
}

#[component]
pub fn Toast() -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let chrome = &layout.chrome;
    let Some(text) = (studio.music.message)() else { return rsx! {} };
    let mut style = format!("font-size: {}px; --radius: {}px;", chrome.messageSize, chrome.messageCorners);
    if let Some(color) = chrome.messageText { style += &format!("color: {};", css(color)) }
    if let Some(color) = chrome.messageFill { style += &format!("--glass: {};", css(color)) }
    let side = if chrome.messageAtBottom { "low" } else { "high" };
    let busy = (studio.music.state)() == State::Loading;
    rsx! {
        div { class: "toast {made_of(chrome.messageFinish)} {side}", style, role: "status", "data-busy": busy, "{text}" }
    }
}
