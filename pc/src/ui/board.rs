use super::parts::*;
use super::dress::{self, Dress};
use super::widgets::{Filled, WidgetBody};
use super::{css, font, names};
use crate::anim;
use crate::desk::{Rect, Size};
use crate::home;
use crate::model::*;
use crate::notice::Notice;
use crate::player::State;
use crate::search::Source;
use crate::studio::{Grip, Place, Placed, Studio};
use crate::setting::{Color, Setting};
use dioxus::prelude::*;

fn spot(studio: Studio, e: &PointerEvent) -> (f64, f64) {
    let (at, (x, y)) = (e.client_coordinates(), studio.board_at());
    (at.x - x, at.y - y)
}

#[component]
pub fn Board() -> Element {
    let studio = use_context::<Studio>();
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
            let mut hold = studio.hold;
            hold.set(Some(spot(studio, &e)));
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
                        div { key: "{layout.pages[at].id.0}", class: "page moves {side} {way} turn-{layout.motion.pages.id()} {strip}", style: anim::style(&layout, &[], &layout.motion.page, 0), inert: if side != "here" { "true" },
                            div { class: "empty", onpointerdown: grab }
                            PageWidgets { at }
                        }
                    }
                }
            }
        }
        for (nth , placed) in studio.fixed().into_iter().enumerate() {
            Frame { key: "{placed.widget.id.0}", placed, page: 0, nth }
        }
        Video {}
        if layout.is_empty() && !arranging { Welcome {} }
        if endless { if layout.desk.map && !layout.is_empty() { MiniMap {} } } else { Dots {} }
        if let Some(at) = (studio.drawer)() { Drawer { at } }
        if overview { Overview {} }
        if !arranging { Plus {} }
        // Nothing under the mouse lights up while something is dragged over it. page.js follows the mouse.
        if dragging {
            div { class: "shield" }
        } else if (studio.hold)().is_some() {
            div { class: "shield panning" }
        }
    }
}

#[component]
pub fn PageWidgets(at: usize) -> Element {
    let studio = use_context::<Studio>();
    let placed = studio.placed(at);
    let single = studio.layout.read().pages.get(at).is_some_and(|p| matches!(p.tile.kind, TileKind::single | TileKind::tabs));
    let tabs = studio.layout.read().pages.get(at).is_some_and(|p| p.tile.kind == TileKind::tabs);
    let first = placed.iter().find(|p| p.place == Place::Tiled).map(|p| p.rect);
    let front = if single { studio.in_front(at) } else { None };
    let end = placed.iter().filter(|p| p.place == Place::Tiled).map(|p| p.rect.right()).fold(0.0, f64::max);
    let margin = studio.layout.read().pages.get(at).map_or(0.0, |p| p.tile.margin);
    rsx! {
        for (nth , placed) in placed.into_iter().enumerate() {
            if front.is_none() || placed.place != Place::Tiled || placed.widget.tile_height().is_some() || front == Some(placed.widget.id.0) {
                Frame { key: "{placed.widget.id.0}", placed, page: at, nth }
            }
        }
        if let Some(rect) = first.filter(|_| tabs) { TileTabs { at, rect } }
        // A strip ends with the same space it starts with.
        i { class: "strip-end", style: "left: {end + margin - 1.0}px;" }
    }
}

/// The names of all widgets on a page that shows one at a time.
#[component]
fn TileTabs(at: usize, rect: Rect) -> Element {
    let mut studio = use_context::<Studio>();
    let front = studio.in_front(at);
    let Some(page) = studio.layout.read().pages.get(at).map(|p| p.id.0) else { return rsx! {} };
    let turns = studio.turns(at);
    let all: Vec<Widget> = studio.placed(at).into_iter().filter(|p| turns.contains(&p.widget.id.0)).map(|p| p.widget).collect();
    rsx! {
        div { class: "tile-tabs", style: "left: {rect.x}px; top: {rect.y - crate::desk::TABS_HIGH}px; width: {rect.w}px; height: {crate::desk::TABS_HIGH - 8.0}px;",
            for w in all {
                button { key: "{w.id.0}", class: if front == Some(w.id.0) { "on" }, onclick: move |_| _ = studio.front.write().insert(page, w.id.0), Symbol { name: w.kind.icon() } "{w.label()}" }
            }
        }
    }
}

/// Everything around a widget: its place, glass, border and shadow, and the handles while customising.
#[component]
fn Frame(placed: Placed, page: usize, nth: usize) -> Element {
    let mut studio = use_context::<Studio>();
    let Placed { widget, rect, place } = placed;
    let id = widget.id.0;
    let layout = studio.layout.read();
    let (theme, look, all) = (&layout.theme, &widget.look, &layout.all);
    let arranging = (studio.arranging)();
    let drag = (studio.drag)().filter(|d| d.id == id);
    let rect = drag.map_or(rect, |d| d.now);
    let finish = look.material.unwrap_or(theme.material);
    // Loose things have nothing behind them, unless the theme says that all of them do.
    let words = matches!(widget.kind, WidgetKind::title | WidgetKind::lyrics | WidgetKind::text | WidgetKind::clock);
    let loose = words || matches!(widget.kind, WidgetKind::controls | WidgetKind::seek | WidgetKind::volume);
    let finish = if loose && finish == Finish::none { theme.behindText } else { finish };
    let tile = layout.pages.get(page).filter(|_| place == Place::Tiled).map(|p| (p.id.0, p.tile.kind));
    let piles = tile.filter(|t| matches!(t.1, TileKind::zoom | TileKind::deck)).map(|t| t.0);
    // Cards that lie on each other cannot be made of nothing.
    let finish = if piles.is_some() && loose && finish == Finish::none { theme.material } else { finish };
    let backed = words && finish != Finish::none;
    let radius = look.radius.unwrap_or(theme.radius).min(rect.w.min(rect.h) / 2.0).max(0.0);
    // What is said for all frames is about things that can be seen to have one.
    let boxed = finish != Finish::none || matches!(widget.kind, WidgetKind::cover | WidgetKind::picture | WidgetKind::code);
    let trim = if boxed { look.trim.over(&all.trim, &Trim::default()) } else { look.trim.clone() };
    let hover = if boxed { look.hover.over(&all.hover, &crate::model::State::default()) } else { look.hover.clone() };
    let bar = look.head.over(&all.head, &Head::default());
    let mut dress = Dress::new(&trim, radius);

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
    let mut transform = std::mem::take(&mut dress.transform);
    if look.turn != 0.0 || wobble != (0.0, 0.0) { transform += &format!("rotate({}deg) skew({}deg, {}deg)", look.turn, -wobble.0, -wobble.1) }
    if !transform.is_empty() { style += &format!("transform: {};", transform.trim_end()) }
    let mut filter = std::mem::take(&mut dress.filter);
    let mut shadows = std::mem::take(&mut dress.out);
    if let Some(color) = look.shadow.or(theme.shadow) {
        let size = look.shadowSize.unwrap_or(theme.shadowSize);
        // Loose words and pictures cast the shadow of their own shape.
        if finish == Finish::none {
            let soft = if trim.shadowSharp == Some(true) { 0.0 } else { size };
            filter += &format!("drop-shadow({}px {}px {soft}px {}) ", trim.shadowX.unwrap_or(0.0), trim.shadowY.unwrap_or(size / 4.0), css(color));
        } else {
            shadows.push(dress::shadow(color, size, &trim));
        }
    }
    if let Some(color) = trim.glow.filter(|_| finish == Finish::none && !boxed) {
        shadows.clear();
        filter += &format!("drop-shadow(0 0 {}px {}) ", trim.glowSize.unwrap_or(20.0) / 2.0, css(color));
    }
    if !shadows.is_empty() { style += &format!("--shadow: {};", shadows.join(", ")) }
    if !filter.is_empty() { style += &format!("filter: {};", filter.trim_end()) }
    let lens = cfg!(windows) && finish == Finish::regular && theme.lens > 0.0;
    if lens { style += &format!("--lens: url(#lens-{id});") }
    let bare = finish == Finish::none && look.border.is_none() && !trim.drawn();
    let border = look.border.or(theme.border).filter(|_| !bare);
    let border2 = look.border2.or(if look.border.is_none() { theme.border2 } else { None });
    let (width, spin) = (look.borderWidth.unwrap_or(theme.borderWidth), look.borderSpin.unwrap_or(theme.borderSpin));
    let play = if spin > 0.0 { "running" } else { "paused" };
    if let Some(color) = look.borderHover.or(theme.borderHover) { style += &format!("--rim-hover: {};", css(color)) }

    let top = look.frameTop.unwrap_or(if bare || widget.kind == WidgetKind::panel { FrameTop::none } else { theme.frameTop });
    let (side, high) = (bar.side.unwrap_or(HeadSide::top), bar.height.unwrap_or(26.0).max(4.0));
    let upright = matches!(side, HeadSide::left | HeadSide::right);
    // A low widget is only a line of buttons or words, there a title bar would cover most of it.
    let top = if top == FrameTop::bar && (if upright { rect.w } else { rect.h }) < 70.0 + high { FrameTop::none } else { top };
    let name = if top == FrameTop::none { String::new() } else { bar.says.clone().filter(|s| !s.is_empty()).map_or_else(|| say(studio, widget.label()), |s| s.replace("{widget}", &say(studio, widget.label()))) };
    let head = if top == FrameTop::bar { high + bar.gap.unwrap_or(0.0) } else { 0.0 };
    let frame_text = look.frameText.or(theme.frameText).map_or("inherit".into(), css);
    let frame_fill = look.frameFill.or(theme.frameFill).map_or("var(--accent)".into(), css);
    let mut body = String::new();
    if head > 0.0 {
        let (name, square) = match side {
            HeadSide::top => ("top", "border-top-left-radius: 0; border-top-right-radius: 0;"),
            HeadSide::bottom => ("bottom", "border-bottom-left-radius: 0; border-bottom-right-radius: 0;"),
            HeadSide::left => ("left", "border-top-left-radius: 0; border-bottom-left-radius: 0;"),
            HeadSide::right => ("right", "border-top-right-radius: 0; border-bottom-right-radius: 0;"),
        };
        body += &format!("{name}: {head}px; {square}");
    }
    if let Some(padding) = dress.padding.take() { body += &format!("padding: {padding};") }
    let (w, h) = if upright { (rect.w - head, rect.h) } else { (rect.w, rect.h - head) };

    // The border lies over what is inside, or a cover would hide it.
    let usual = trim.drawn().then_some(theme.accent);
    let border = border.or(if bare { None } else { look.borderHover.or(theme.borderHover).map(|c| c.with(0.0)) }).or(usual);
    let mut rim = Dress { inside: std::mem::take(&mut dress.inside), ..Dress::default() };
    if let Some(color) = border.filter(|_| trim.drawn()) { rim.border(color, width.max(1.0), &trim) }
    let rim = rim.whole(vec![]);
    let border = border.filter(|_| !trim.drawn());
    style += &dress.style;
    style += &dress.pictures();
    style += &anim::style(&layout, &look.animate, &layout.motion.widgets, nth);

    let ahead = piles.is_some_and(|page| studio.front.read().get(&page).map_or(nth == 0 && tile.is_some_and(|t| t.1 == TileKind::zoom), |front| *front == id));
    let mut class = format!(
        "widget moves kind-{} {}{}{}{}{}{}",
        widget.kind.id(),
        made_of(finish),
        if drag.is_some() { " dragged" } else { "" },
        if (studio.picked)() == Some(id) { " picked" } else { "" },
        if place == Place::Free { "" } else { " tiled" },
        if ahead { " piled ahead" } else if piles.is_some() { " piled" } else { "" },
        if backed { " backed" } else { "" },
    );
    if place == Place::Edge && widget.options.hides && !arranging {
        class += &format!(" hides at-{}", widget.edge.id());
        let thick = if matches!(widget.edge, Edge::left | Edge::right) { rect.w } else { rect.h };
        style += &format!("--away: {}px;", (thick + widget.edgeGap - widget.options.hidesTo).max(0.0));
    }
    if !arranging { dress::state('h', &hover, &mut class, &mut style) }
    style += &look.css;
    let binds = names(&widget.binds);
    rsx! {
        div {
            id: "widget-{id}",
            class,
            style,
            "data-id": id,
            "data-binds": if binds.is_empty() { None } else { Some(binds) },
            onpointerdown: move |_| if let Some(page) = piles && studio.front.peek().get(&page) != Some(&id) { studio.front.write().insert(page, id); },
            oncontextmenu: move |e| {
                e.prevent_default();
                e.stop_propagation();
                let (at, mut menu) = (super::point(&e), studio.menu);
                menu.set(Some(crate::studio::Menu { at, widget: Some(id) }));
            },
            if lens { Lens { id: "lens-{id}", w: rect.w, h: rect.h, radius, bend: theme.lens } }
            div { class: "body", style: body, inert: if arranging { "true" }, WidgetBody { widget: widget.clone(), w, h } }
            if top == FrameTop::bar { FrameBar { bar: bar.clone(), name: name.clone(), fill: frame_fill, ink: frame_text.clone(), high } }
            if let Some(color) = border {
                match border2 {
                    Some(second) => rsx! { div { class: "rim", style: "padding: {width}px; --one: {css(color)}; --two: {css(second)}; animation-duration: {spin.max(0.01)}s; animation-play-state: {play};" } },
                    None => rsx! { div { class: "rim single", style: "--one: {css(color)}; --wide: {width}px;" } },
                }
            }
            if !rim.is_empty() { div { class: "rim drawn-rim", style: rim } }
            if top == FrameTop::name { div { class: "frame-name", style: "color: {frame_text}; {head_words(&bar)} {bar.css.as_deref().unwrap_or_default()}", Filled { text: name, look: TextLook::default(), class: "" } } }
            if arranging { Handles { id, rect, place, picked: (studio.picked)() == Some(id) } }
        }
    }
}
fn head_words(bar: &Head) -> String {
    let mut out = String::new();
    if let Some(name) = &bar.font { out += &format!("font-family: {};", font(name)) }
    if let Some(size) = bar.size { out += &format!("font-size: {size}px; --fs: {size}px;") }
    if let Some(letters) = bar.letters { out += &format!("text-transform: {};", if letters == Letters::normal { "none" } else { letters.id() }) }
    out
}
#[component]
fn FrameBar(bar: Head, name: String, fill: String, ink: String, high: f64) -> Element {
    let side = bar.side.unwrap_or(HeadSide::top);
    let upright = matches!(side, HeadSide::left | HeadSide::right);
    let along = if upright { "to bottom" } else { "to right" };
    let paint = bar.fill2.map_or(fill.clone(), |c| format!("linear-gradient({along}, {fill}, {})", css(c)));
    let mut style = format!("background: {paint}; color: {ink}; {}: {high}px; {}", if upright { "width" } else { "height" }, head_words(&bar));
    if let Some(line) = bar.line {
        let (x, y) = match side { HeadSide::top => (0, -1), HeadSide::bottom => (0, 1), HeadSide::left => (-1, 0), HeadSide::right => (1, 0) };
        let wide = bar.lineWidth.unwrap_or(1.0);
        style += &format!("box-shadow: inset {}px {}px 0 {};", x as f64 * wide, y as f64 * wide, css(line));
    }
    style += bar.css.as_deref().unwrap_or_default();
    let align = match bar.align { None => "", Some(Align::leading) => "leading", Some(Align::center) => "center", Some(Align::trailing) => "trailing" };
    let shape = bar.buttons.unwrap_or(HeadButtons::line);
    let color = |own: Option<Color>, usual: u32| css(own.unwrap_or(if shape == HeadButtons::dots { Color::hex(usual, 1.0) } else { Color::hex(0x808080, 0.55) }));
    let colors = [color(bar.color1, 0xec6a5e), color(bar.color2, 0xf5bf4f), color(bar.color3, 0x62c554)];
    let first = if bar.buttonsLeft == Some(true) { "first" } else { "" };
    rsx! {
        div { class: "frame-bar side-{side.id()} {first}", style,
            div { class: "frame-words {align}", Filled { text: name, look: TextLook::default(), class: "" } }
            match shape {
                HeadButtons::none | HeadButtons::line => rsx! {},
                HeadButtons::symbols => rsx! { div { class: "frame-buttons symbols", for name in ["minus", "square", "x"] { Symbol { name } } } },
                _ => rsx! { div { class: "frame-buttons {shape.id()}", for (n , color) in colors.into_iter().enumerate() { i { key: "{n}", style: "background: {color};" } } } },
            }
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
    let beside = studio.video_beside();
    let mut spot = find(studio.placed(page)).or_else(|| find(studio.fixed()));
    if endless {
        let (x, y) = studio.origin(page);
        let whole = Rect::new(0.0, 0.0, canvas.w, canvas.h);
        spot = spot.map(|(w, r)| (w, (studio.camera)().on_screen(r.moved(x, y), canvas))).filter(|(_, r)| r.w >= 200.0 && whole.holds(r.middle().0, r.middle().1));
    }
    let layout = studio.layout.read();
    let desk = &layout.desk;
    let (rect, radius) = match spot {
        _ if beside.is_some() && !(studio.overview)() => (beside.map(|b| b.1).unwrap_or_default(), layout.theme.radius),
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
    let layout = studio.layout.read();
    let chrome = &layout.chrome;
    let (class, style) = surface(&chrome.welcome);
    let style = style + &anim::style(&layout, &[], &layout.motion.welcome, 0);
    rsx! {
        div { class: "welcome-place", style: "left: {chrome.welcomeX * 100.0}%; top: {chrome.welcomeY * 100.0}%;",
            div { class: "welcome moves {class}", style,
                Press { look: chrome.welcomeLook.clone(), symbol: "plus", label: "Add something", size: 84.0, onclick: move |_| studio.plus() }
                p { {music.word(Notice::welcome, &[])} }
                if chrome.starter { button { class: "link", onclick: move |_| studio.fill(), {music.word(Notice::starter, &[])} } }
            }
        }
    }
}
#[component]
fn Plus() -> Element {
    let studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let chrome = &layout.chrome;
    let in_bar = chrome.plusInBar && layout.window.frame == crate::model::Frame::own && !(studio.fullscreen)();
    if !chrome.plus || in_bar || layout.is_empty() || studio.quiet() {
        return rsx! {};
    }
    rsx! {
        div { class: "plus", style: "left: {chrome.plusX * 100.0}%; top: {chrome.plusY * 100.0}%;",
            Press { look: chrome.plusLook.clone(), symbol: "plus", label: "Customise", size: 38.0, onclick: move |_| studio.plus() }
        }
    }
}
#[component]
fn Dots() -> Element {
    let studio = use_context::<Studio>();
    let (layout, pages) = (studio.layout.read(), studio.pages());
    let chrome = &layout.chrome;
    if !chrome.dots || pages.len() < 2 || studio.quiet() {
        return rsx! {};
    }
    let on = css(chrome.dotOn.unwrap_or(layout.theme.text.with(0.9)));
    let off = css(chrome.dotOff.unwrap_or(layout.theme.text.with(0.35)));
    let round = match chrome.dotShape { ButtonShape::circle => "99px", ButtonShape::rounded => "30%", ButtonShape::square => "0" };
    let (class, look) = surface(&chrome.dotBox);
    let words = chrome.dotStyle;
    let kind = format!("show-{} {}", words.id(), if chrome.dotsDown { "down" } else { "" });
    let style = format!(
        "left: {}%; top: {}%; --dot: {}px; --on: {on}; --off: {off}; --between: {}px; --long: {}; --dot-round: {round}; {look}{}",
        chrome.dotsX * 100.0, chrome.dotsY * 100.0, chrome.dotSize, chrome.dotGap / 2.0, chrome.dotLong, anim::style(&layout, &[], &layout.motion.dots, 0)
    );
    rsx! {
        div { class: "page-dots moves {class} {kind}", style,
            for (n , at) in pages.into_iter().enumerate() {
                button { class: if at == (studio.page)() { "on" }, title: layout.pages[at].name.clone(), aria_label: layout.pages[at].name.clone(), onclick: move |_| studio.go(at),
                    if words == DotStyle::numbers { "{n + 1}" }
                    if words == DotStyle::names { "{layout.pages[at].name}" }
                }
            }
        }
    }
}

#[component]
fn Drawer(at: usize) -> Element {
    let mut studio = use_context::<Studio>();
    let layout = studio.layout.read();
    let back = layout.pages.get(at).and_then(|p| p.back.clone());
    let (class, look) = surface(&layout.chrome.drawer);
    let moves = anim::style(&layout, &[], &layout.motion.drawer, 0);
    rsx! {
        div { class: "drawer {class}", style: "--dim: {layout.desk.drawerDim}; {look}",
            div { class: "drawer-close", onclick: move |_| if !(studio.arranging)() { studio.drawer.set(None) } }
            if let Some(back) = back { Scenery { back } }
            div { class: "drawer-page moves", style: moves, PageWidgets { at } }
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
    let (class, look) = surface(&layout.chrome.overviewPage);
    if layout.chrome.overviewLive {
        let small = layout.chrome.overviewSize / canvas.w;
        return rsx! {
            div { class: "sketch {class}", inert: "true", style: "height: {canvas.h * small}px; {look}",
                Scenery { back }
                div { class: "live", style: "width: {canvas.w}px; height: {canvas.h}px; transform: scale({small});", PageWidgets { at } }
            }
        };
    }
    rsx! {
        div { class: "sketch {class}", style: "{look} aspect-ratio: {canvas.w} / {canvas.h}; background: linear-gradient(135deg, {css(back.color)}, {css(second)}, {css(third)});",
            if back.kind == BackKind::scene { Scenery { back: back.clone() } }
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
    let (class, look) = surface(&layout.chrome.overview);
    let moves = |nth| anim::style(&layout, &[], &layout.motion.overview, nth);
    rsx! {
        div { class: "overview {class}", style: "--each: {layout.chrome.overviewSize}px; {look}", onclick: move |_| studio.overview.set(false),
            for at in 0..layout.pages.len() {
                button { class: if at == (studio.page)() { "moves on" } else { "moves" }, style: moves(at), onclick: move |e| { e.stop_propagation(); studio.go(at) },
                    Sketch { at }
                    if layout.chrome.overviewNames { span { class: "name", Symbol { name: if layout.pages[at].drawer { "inbox" } else { "app-window" } } "{layout.pages[at].name}" } }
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
    let fill = css(layout.theme.back_of_map());
    let (class, look) = surface(&layout.chrome.map);
    let rests = if stays { "" } else { "rests" };
    let boxes = css(desk.mapWidgets.unwrap_or(layout.theme.text.with(0.35)));
    let seen = css(desk.mapView.unwrap_or(layout.theme.accent));
    rsx! {
        div {
            class: "map {rests} {class}",
            style: "left: {desk.mapX * 100.0}%; top: {desk.mapY * 100.0}%; width: {size.w}px; height: {size.h}px; background: {fill}; {look}",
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
    let (class, look) = surface(&chrome.message);
    let side = if chrome.messageAtBottom { "bottom" } else { "top" };
    // It stays inside the window wherever it is put.
    let style = format!("left: {0}%; translate: -{0}% 0; {side}: {1}px; {look}{2}", chrome.messageX.clamp(0.0, 1.0) * 100.0, chrome.messageY, anim::style(&layout, &[], &layout.motion.message, 0));
    let glass = if chrome.message.finish.is_none() { "glass" } else { class };
    let busy = (studio.music.state)() == State::Loading;
    rsx! {
        div { class: "toast moves {glass}", style, role: "status", "data-busy": busy, "{text}" }
    }
}
