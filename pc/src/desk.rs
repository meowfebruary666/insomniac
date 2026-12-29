//! The window manager: where widgets go, how they tile, the endless canvas and the ready-made desktops.
use crate::model::*;
use crate::setting::Color;

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Rect {
    pub x: f64,
    pub y: f64,
    pub w: f64,
    pub h: f64,
}
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Size {
    pub w: f64,
    pub h: f64,
}
impl Rect {
    pub const fn new(x: f64, y: f64, w: f64, h: f64) -> Self {
        Self { x, y, w, h }
    }
    pub fn right(self) -> f64 {
        self.x + self.w
    }
    pub fn bottom(self) -> f64 {
        self.y + self.h
    }
    pub fn middle(self) -> (f64, f64) {
        (self.x + self.w / 2.0, self.y + self.h / 2.0)
    }
    pub fn holds(self, x: f64, y: f64) -> bool {
        x >= self.x && y >= self.y && x <= self.right() && y <= self.bottom()
    }
    pub fn moved(self, x: f64, y: f64) -> Self {
        Self { x: self.x + x, y: self.y + y, ..self }
    }
    pub fn around(all: impl IntoIterator<Item = Self>) -> Option<Self> {
        all.into_iter().reduce(|a, b| {
            let (x, y) = (a.x.min(b.x), a.y.min(b.y));
            Self::new(x, y, a.right().max(b.right()) - x, a.bottom().max(b.bottom()) - y)
        })
    }
}

impl Widget {
    pub fn set(&mut self, rect: Rect, canvas: Size) {
        if canvas.w > 0.0 && canvas.h > 0.0 {
            (self.x, self.y, self.w, self.h) = (rect.x / canvas.w, rect.y / canvas.h, rect.w / canvas.w, rect.h / canvas.h);
        }
    }
    pub fn set_in(&mut self, rect: Rect, room: Rect) {
        self.set(rect.moved(-room.x, -room.y), Size { w: room.w, h: room.h });
    }
    pub fn rect_in(&self, room: Rect, endless: bool) -> Rect {
        self.rect(Size { w: room.w, h: room.h }, endless).moved(room.x, room.y)
    }
    /// Its place when the user puts it somewhere. The endless canvas has no sides to stay inside of.
    pub fn rect(&self, canvas: Size, endless: bool) -> Rect {
        if self.edge != Edge::none {
            return self.edge_rect(canvas);
        }
        let small = self.kind.smallest();
        let most = if endless { 4.0 } else { 1.0 };
        let w = (self.w * canvas.w).round().max(small.0).min(canvas.w * most);
        let h = (self.h * canvas.h).round().max(small.1).min(canvas.h * most);
        let (x, y) = ((self.x * canvas.w).round(), (self.y * canvas.h).round());
        if endless { Rect::new(x, y, w, h) } else { Rect::new(x.clamp(0.0, canvas.w - w), y.clamp(0.0, canvas.h - h), w, h) }
    }
    fn edge_rect(&self, canvas: Size) -> Rect {
        let gap = self.edgeGap.clamp(0.0, 200.0);
        let (wide, tall) = ((canvas.w - gap * 2.0).max(24.0), (canvas.h - gap * 2.0).max(24.0));
        let across = self.height.unwrap_or(self.w * canvas.w).round().max(24.0).min(wide);
        let down = self.height.unwrap_or(self.h * canvas.h).round().max(24.0).min(tall);
        match self.edge {
            Edge::none | Edge::top => Rect::new(gap, gap, wide, down),
            Edge::bottom => Rect::new(gap, canvas.h - gap - down, wide, down),
            Edge::left => Rect::new(gap, gap, across, tall),
            Edge::right => Rect::new(canvas.w - gap - across, gap, across, tall),
        }
    }
}

/// Panels at the top and bottom take the whole width; the ones at the sides fit between them.
pub fn panel_rects(panels: &[&Widget], canvas: Size) -> Vec<Rect> {
    let (mut top, mut bottom, mut left, mut right) = (0.0f64, 0.0f64, 0.0f64, 0.0f64);
    let mut out = vec![Rect::default(); panels.len()];
    let sideways = |edge| matches!(edge, Edge::left | Edge::right);
    for pass in [false, true] {
        for (at, panel) in panels.iter().enumerate().filter(|p| sideways(p.1.edge) == pass) {
            let mut rect = panel.rect(canvas, false);
            match panel.edge {
                Edge::none => {}
                // Two panels on one side lie next to each other.
                Edge::top => (rect.y, top) = (rect.y + top, top + rect.h + panel.edgeGap),
                Edge::bottom => (rect.y, bottom) = (rect.y - bottom, bottom + rect.h + panel.edgeGap),
                Edge::left => (rect.x, left) = (rect.x + left, left + rect.w + panel.edgeGap),
                Edge::right => (rect.x, right) = (rect.x - right, right + rect.w + panel.edgeGap),
            }
            if pass {
                (rect.y, rect.h) = (rect.y + top, (rect.h - top - bottom).max(24.0));
            }
            out[at] = rect;
        }
    }
    out
}

/// A panel that does not go all the way from one side to the other.
pub fn shorter(rect: Rect, panel: &Widget) -> Rect {
    let part = panel.options.long.clamp(0.02, 1.0);
    let at = match panel.options.sits { Align::leading => 0.0, Align::center => 0.5, Align::trailing => 1.0 };
    match panel.edge {
        Edge::top | Edge::bottom => Rect { x: rect.x + rect.w * (1.0 - part) * at, w: rect.w * part, ..rect },
        Edge::left | Edge::right => Rect { y: rect.y + rect.h * (1.0 - part) * at, h: rect.h * part, ..rect },
        Edge::none => rect,
    }
}

/// Where widgets put by hand live: the window without its panels. Their places are parts of it, so a new bar covers nothing.
pub fn room(canvas: Size, panels: &[(Edge, Rect)]) -> Rect {
    let mut room = area(&Tile { gap: 0.0, margin: 0.0, top: 0.0, bottom: 0.0, ..Tile::default() }, canvas, panels);
    (room.w, room.h) = (room.w.max(200.0), room.h.max(160.0));
    room
}

/// What is left for tiles once the panels have taken their side.
pub fn area(tile: &Tile, canvas: Size, panels: &[(Edge, Rect)]) -> Rect {
    let (mut top, mut bottom, mut left, mut right) = (tile.top, tile.bottom, tile.margin, tile.margin);
    for (edge, rect) in panels {
        match edge {
            Edge::none => {}
            Edge::top => top = top.max(rect.bottom() + tile.gap),
            Edge::bottom => bottom = bottom.max(canvas.h - rect.y + tile.gap),
            Edge::left => left = left.max(rect.right() + tile.gap),
            Edge::right => right = right.max(canvas.w - rect.x + tile.gap),
        }
    }
    Rect::new(left, top, (canvas.w - left - right).max(40.0), (canvas.h - top - bottom).max(40.0))
}

/// A place for every widget, in order. Bars keep their own height, everything else shares what is left.
pub fn tile(items: &[&Widget], tile: &Tile, area: Rect) -> Vec<Rect> {
    let mut all = placed(items, tile, area);
    // A strip goes on past the window, there is no other side to mirror it to.
    if tile.flipX && tile.kind != TileKind::strip {
        all.iter_mut().for_each(|r| r.x = area.x + area.right() - r.right());
    }
    if tile.flipY {
        all.iter_mut().for_each(|r| r.y = area.y + area.bottom() - r.bottom());
    }
    all
}
fn placed(items: &[&Widget], tile: &Tile, area: Rect) -> Vec<Rect> {
    let (gap, ratio, count) = (tile.gap, tile.ratio.clamp(0.1, 0.9), items.len());
    if count == 0 {
        return vec![];
    }
    match tile.kind {
        TileKind::free => items.iter().map(|_| Rect::default()).collect(),
        TileKind::stack => stack(items, area, gap),
        TileKind::main => {
            let groups = groups(items);
            if groups.len() == 1 {
                return stack(items, area, gap);
            }
            let (big, rest) = split(area, ratio, gap, !tile.beside);
            let first = big_ones(&groups, tile.masters);
            stack(&items[..first], big, gap).into_iter().chain(stack(&items[first..], rest, gap)).collect()
        }
        TileKind::deck => {
            let groups = groups(items);
            if groups.len() == 1 {
                return stack(items, area, gap);
            }
            let (big, rest) = split(area, ratio, gap, !tile.beside);
            let first = big_ones(&groups, tile.masters);
            let cards = &items[first..];
            // Every card lets the one before it look out a little.
            let out = tile.cards.max(0.0).min(rest.h * 0.6 / (cards.len() as f64 - 1.0).max(1.0));
            let high = (rest.h - out * (cards.len() as f64 - 1.0)).max(1.0);
            stack(&items[..first], big, gap).into_iter().chain((0..cards.len()).map(|n| Rect::new(rest.x, rest.y + out * n as f64, rest.w, high))).collect()
        }
        TileKind::centre => {
            let groups = groups(items);
            if groups.len() < 3 {
                return placed(items, &Tile { kind: TileKind::main, ..tile.clone() }, area);
            }
            let first = big_ones(&groups, tile.masters);
            let wide = ((area.w - gap * 2.0) * ratio).max(1.0);
            let side = ((area.w - gap * 2.0 - wide) / 2.0).max(1.0);
            let middle = first + (items.len() - first).div_ceil(2);
            let column = |n: usize, w: f64| Rect::new(area.x + if n == 0 { 0.0 } else if n == 1 { side + gap } else { side + wide + gap * 2.0 }, area.y, w, area.h);
            stack(&items[..first], column(1, wide), gap).into_iter().chain(stack(&items[first..middle], column(0, side), gap)).chain(stack(&items[middle..], column(2, side), gap)).collect()
        }
        TileKind::rows => {
            let rows = (tile.columns.max(1.0) as usize).min(count);
            let height = ((area.h - gap * (rows - 1) as f64) / rows as f64).max(1.0);
            (0..rows)
                .flat_map(|at| {
                    let part = count * (at + 1) / rows - count * at / rows;
                    let width = ((area.w - gap * (part - 1) as f64) / part as f64).max(1.0);
                    (0..part).map(move |n| Rect::new(area.x + n as f64 * (width + gap), area.y + at as f64 * (height + gap), width, height))
                })
                .collect()
        }
        TileKind::whirl => {
            let (groups, mut left) = (groups(items), area);
            let last = groups.len() - 1;
            groups
                .into_iter()
                .enumerate()
                .flat_map(|(at, group)| {
                    let mut own = left;
                    if at < last {
                        // To the left, up, to the right, down, and around again.
                        let (one, two) = split(left, if at % 4 < 2 { ratio } else { 1.0 - ratio }, gap, at % 2 == 1);
                        (own, left) = if at % 4 < 2 { (one, two) } else { (two, one) };
                    }
                    stack(group, own, gap)
                })
                .collect()
        }
        TileKind::zoom => placed(items, &Tile { kind: TileKind::grid, ..tile.clone() }, area),
        TileKind::tabs => {
            // The names of all of them need a line above.
            let line = TABS_HIGH.min(area.h / 3.0);
            placed(items, &Tile { kind: TileKind::single, ..tile.clone() }, Rect { y: area.y + line, h: area.h - line, ..area })
        }
        TileKind::columns => {
            let columns = (tile.columns.max(1.0) as usize).min(count);
            let width = ((area.w - gap * (columns - 1) as f64) / columns as f64).max(1.0);
            (0..columns)
                .flat_map(|at| {
                    let part = &items[count * at / columns..count * (at + 1) / columns];
                    stack(part, Rect::new(area.x + at as f64 * (width + gap), area.y, width, area.h), gap)
                })
                .collect()
        }
        TileKind::grid => {
            let wide = (count as f64).sqrt().ceil() as usize;
            let rows = count.div_ceil(wide);
            let height = ((area.h - gap * (rows - 1) as f64) / rows as f64).max(1.0);
            (0..count)
                .map(|at| {
                    let (row, column) = (at / wide, at % wide);
                    let line = (count - row * wide).min(wide);
                    let width = ((area.w - gap * (line - 1) as f64) / line as f64).max(1.0);
                    Rect::new(area.x + column as f64 * (width + gap), area.y + row as f64 * (height + gap), width, height)
                })
                .collect()
        }
        TileKind::spiral => {
            let (groups, mut left) = (groups(items), area);
            let last = groups.len() - 1;
            groups
                .into_iter()
                .enumerate()
                .flat_map(|(at, group)| {
                    let mut own = left;
                    if at < last {
                        (own, left) = split(left, ratio, gap, left.h >= left.w);
                    }
                    stack(group, own, gap)
                })
                .collect()
        }
        TileKind::strip => {
            let mut x = area.x;
            groups(items)
                .into_iter()
                .flat_map(|column| {
                    let share = column.iter().filter(|w| w.tile_height().is_none()).map(|w| w.w).fold(0.0, f64::max);
                    let width = area.w * if share > 0.0 { share.clamp(0.2, 1.0) } else { 0.5 };
                    let rects = stack(column, Rect::new(x, area.y, width, area.h), gap);
                    x += width + gap;
                    rects
                })
                .collect()
        }
        TileKind::single => {
            // The bars stay where they are and the big widgets take turns in the space between them.
            let Some(big) = items.iter().position(|w| w.tile_height().is_none()) else { return stack(items, area, gap) };
            let kept: Vec<usize> = (0..count).filter(|at| *at == big || items[*at].tile_height().is_some()).collect();
            let placed = stack(&kept.iter().map(|at| items[*at]).collect::<Vec<_>>(), area, gap);
            let of = |at: usize| placed[kept.iter().position(|k| *k == at).unwrap_or(0)];
            (0..count).map(|at| if items[at].tile_height().is_none() { of(big) } else { of(at) }).collect()
        }
    }
}

/// Bars join the next big widget, so a search bar never takes a big place for itself.
pub fn groups<'a, 'b>(items: &'a [&'b Widget]) -> Vec<&'a [&'b Widget]> {
    let (mut columns, mut from) = (vec![], 0);
    let last = items.iter().rposition(|w| w.tile_height().is_none());
    for (at, item) in items.iter().enumerate() {
        if item.tile_height().is_none() {
            let to = if Some(at) == last { items.len() } else { at + 1 };
            columns.push(&items[from..to]);
            from = to;
        }
    }
    if columns.is_empty() { vec![items] } else { columns }
}
pub const TABS_HIGH: f64 = 40.0;
/// How many widgets lie in the big place: the first few groups, but never all of them.
fn big_ones(groups: &[&[&Widget]], many: f64) -> usize {
    let many = (many.max(1.0) as usize).min(groups.len() - 1).max(1);
    groups[..many].iter().map(|g| g.len()).sum()
}
fn split(rect: Rect, ratio: f64, gap: f64, down: bool) -> (Rect, Rect) {
    let whole = ((if down { rect.h } else { rect.w }) - gap).max(2.0);
    let (one, two) = (whole * ratio, whole * (1.0 - ratio));
    if down {
        (Rect { h: one, ..rect }, Rect { y: rect.y + one + gap, h: two, ..rect })
    } else {
        (Rect { w: one, ..rect }, Rect { x: rect.x + one + gap, w: two, ..rect })
    }
}
fn stack(items: &[&Widget], area: Rect, gap: f64) -> Vec<Rect> {
    let count = items.len() as f64;
    let room = (area.h - gap * (count - 1.0)).max(count);
    let fixed: f64 = items.iter().filter_map(|w| w.tile_height()).sum();
    let shares: f64 = items.iter().filter(|w| w.tile_height().is_none()).map(|w| w.share.max(0.05)).sum();
    // Big widgets keep a quarter of the space however many bars there are.
    let most = if shares == 0.0 { room } else { room * 0.75 };
    let shrink = if fixed > most { most / fixed } else { 1.0 };
    let left = (room - fixed * shrink).max(0.0);
    let mut y = area.y + if shares == 0.0 { left / 2.0 } else { 0.0 };
    items
        .iter()
        .map(|item| {
            let height = item.tile_height().map_or_else(|| left * item.share.max(0.05) / shares, |own| own * shrink).max(1.0);
            let rect = Rect::new(area.x, y, area.w, height);
            y += height + gap;
            rect
        })
        .collect()
}

/// Where you are looking on the endless canvas. `x` and `y` are the point in the middle of the window.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Camera {
    pub x: f64,
    pub y: f64,
    pub zoom: f64,
}
impl Camera {
    pub fn on_canvas(self, x: f64, y: f64, screen: Size) -> (f64, f64) {
        ((x - screen.w / 2.0) / self.zoom + self.x, (y - screen.h / 2.0) / self.zoom + self.y)
    }
    pub fn on_screen(self, rect: Rect, screen: Size) -> Rect {
        let z = self.zoom;
        Rect::new((rect.x - self.x) * z + screen.w / 2.0, (rect.y - self.y) * z + screen.h / 2.0, rect.w * z, rect.h * z)
    }
    /// Zooms while the point under the mouse stays under the mouse.
    pub fn zoomed(self, zoom: f64, x: f64, y: f64, screen: Size) -> Self {
        let held = self.on_canvas(x, y, screen);
        Self { x: held.0 - (x - screen.w / 2.0) / zoom, y: held.1 - (y - screen.h / 2.0) / zoom, zoom }
    }
    pub fn showing(rect: Rect, screen: Size, most: f64, least: f64) -> Self {
        let (x, y) = rect.middle();
        let fit = (screen.w / rect.w.max(1.0)).min(screen.h / rect.h.max(1.0));
        Self { x, y, zoom: fit.max(least).min(most) }
    }
}
/// Where each page lies on the endless canvas, counted in windows. Pages follow each other unless moved.
pub fn origins(pages: &[&Page]) -> Vec<(f64, f64)> {
    let mut next = 0.0;
    pages
        .iter()
        .map(|page| {
            let x = page.across.unwrap_or(next);
            next = x + 1.0;
            (x, page.down)
        })
        .collect()
}

// MARK: Ready-made

/// Everything a player needs: one page to find songs, one for the song that is on.
pub fn starter(canvas: Size) -> Vec<Page> {
    let gap = 14.0;
    let make = |kind, rect: Rect, change: &dyn Fn(&mut Widget)| {
        let mut widget = Widget::new(kind);
        widget.set(rect, canvas);
        change(&mut widget);
        widget
    };
    let same = |_: &mut Widget| {};
    let (wide, tall) = (canvas.w - gap * 2.0, canvas.h - gap * 2.0);
    let side = (wide * 0.17).clamp(150.0, 230.0);
    let right = (wide * 0.27).clamp(200.0, 380.0).min(tall * 0.5);
    let bar = 84.0;
    let below = gap + tall - bar;
    let height = below - gap * 2.0;
    let (middle, end) = (gap + side + gap, gap + wide - right);
    let main = end - gap - middle;
    let find = Page {
        widgets: vec![
            make(WidgetKind::shelf, Rect::new(gap, gap, side, height), &same),
            make(WidgetKind::search, Rect::new(middle, gap, main, 52.0), &same),
            make(WidgetKind::songs, Rect::new(middle, gap * 2.0 + 52.0, main, height - 52.0 - gap), &same),
            make(WidgetKind::cover, Rect::new(end, gap, right, right), &same),
            make(WidgetKind::title, Rect::new(end, gap * 2.0 + right, right, 76.0), &same),
            make(WidgetKind::lyrics, Rect::new(end, gap * 3.0 + right + 76.0, right, height - right - 76.0 - gap * 2.0), &same),
            make(WidgetKind::player, Rect::new(gap, below, wide, bar), &same),
        ],
        ..Page::named("find")
    };
    let art = (tall * 0.5).min(wide * 0.4);
    let left = gap + (wide * 0.5 - art) / 2.0;
    let mut y = gap + (tall - art - 76.0 - 48.0 - 80.0 - gap * 3.0) / 2.0;
    let mut playing = vec![];
    for (kind, h) in [(WidgetKind::cover, art), (WidgetKind::title, 76.0), (WidgetKind::seek, 48.0), (WidgetKind::controls, 80.0)] {
        playing.push(make(kind, Rect::new(left, y, art, h), &|w| w.options.align = Align::center));
        y += h + gap;
    }
    playing.push(make(WidgetKind::lyrics, Rect::new(gap + wide * 0.52, gap * 3.0, wide * 0.46, tall - gap * 4.0), &|w| {
        w.look.scale = 1.7;
    }));
    vec![find, Page { widgets: playing, ..Page::named("playing") }]
}

pub struct Desktop {
    pub id: &'static str,
    pub like: &'static str,
    pub about: &'static str,
    pub icon: &'static str,
}
const fn desktop(id: &'static str, like: &'static str, about: &'static str, icon: &'static str) -> Desktop {
    Desktop { id, like, about, icon }
}
/// They change how the app moves and arranges itself, and leave the user's colours and widgets alone.
pub const DESKTOPS: [Desktop; 7] = [
    desktop("pages", "how it starts", "Turn between pages. Widgets stay exactly where you put them.", "gallery-horizontal"),
    desktop("endless", "like vxwm", "One surface with no edges. Drag to look around, scroll with Ctrl to zoom, double click for all of it.", "move"),
    desktop("tiles", "like Hyprland", "Widgets fit themselves together, with a glowing border, bouncy movement and a drawer on Alt+S.", "layout-dashboard"),
    desktop("strip", "like niri", "Columns on a strip that keeps going sideways. Pages go up and down.", "columns-3"),
    desktop("one", "like dwm", "One big widget and a stack beside it. Alt+J and Alt+K move through them.", "panel-left"),
    desktop("bar", "like GNOME", "A bar on top, a dock below, and every page at once from the top left corner.", "dock"),
    desktop("taskbar", "like KDE Plasma", "One panel below with everything on it, and wobbly widgets.", "panel-bottom"),
];

impl Desktop {
    pub fn apply(&self, layout: &mut Layout, canvas: Size) {
        if layout.is_empty() {
            layout.pages = starter(canvas);
        }
        // What the last desktop brought along goes, what the user made stays.
        layout.binds.retain(|b| !b.extra);
        layout.keys.retain(|k| !k.extra);
        for page in &mut layout.pages {
            page.widgets.retain(|w| !w.extra);
        }
        layout.pages.retain(|p| !(p.extra && p.widgets.is_empty()));
        if layout.pages.is_empty() {
            layout.pages.push(Page::default());
        }
        layout.desk.flow = Flow::sideways;
        let usual = Motion::default();
        layout.motion = Motion { curve: usual.curve, speed: usual.speed, pages: usual.pages, wobble: usual.wobble, ..layout.motion.clone() };
        if layout.desk.tidied {
            (layout.chrome.plus, layout.chrome.dots, layout.desk.tidied) = (true, true, false);
        }
        (layout.theme.border, layout.theme.border2, layout.theme.borderWidth, layout.theme.borderSpin) = (None, None, 1.5, 0.0);

        let step = Step::new;
        let tiles = |layout: &mut Layout, kind, gap: f64| {
            for page in layout.pages.iter_mut().filter(|p| !p.drawer) {
                page.tile = Tile { kind, gap, margin: gap, top: gap, bottom: gap.max(24.0), ..Tile::default() };
            }
        };
        let key = |layout: &mut Layout, keys: &str, step: Step| {
            if !layout.keys.iter().any(|k| k.keys == keys) {
                layout.keys.push(Key { keys: keys.into(), steps: vec![step], extra: true, ..Key::default() });
            }
        };
        let mouse = |layout: &mut Layout, touch, step: Step| {
            if !layout.binds.iter().any(|b| b.touch == touch) {
                layout.binds.push(Bind { touch, steps: vec![step], extra: true });
            }
        };
        let panel = |layout: &mut Layout, edge, height: f64, corners: f64, modules: Vec<Module>| {
            let mut widget = Widget::new(WidgetKind::panel);
            (widget.edge, widget.extra, widget.height, widget.look.radius, widget.options.modules) = (edge, true, Some(height), Some(corners), modules);
            layout.pages[0].widgets.push(widget);
        };
        let tidy = |layout: &mut Layout| {
            if layout.chrome.plus && layout.chrome.dots {
                (layout.chrome.plus, layout.chrome.dots, layout.desk.tidied) = (false, false, true);
            }
        };
        let press = |action| Module { steps: vec![step(action)], ..Module::default() };
        let piece = |kind| Module { kind, ..Module::default() };

        tiles(layout, TileKind::free, 12.0);
        match self.id {
            "endless" => {
                layout.desk.flow = Flow::canvas;
                mouse(layout, Touch::doubleTap, step(Action::overview));
                key(layout, "home", step(Action::home));
                key(layout, "alt+right", step(Action::nextWidget));
                key(layout, "alt+left", step(Action::previousWidget));
            }
            "tiles" => {
                tiles(layout, TileKind::spiral, 10.0);
                layout.motion = Motion { curve: Curve::bouncy, speed: 1.2, pages: Turn::shrink, ..layout.motion.clone() };
                (layout.theme.border, layout.theme.border2, layout.theme.borderWidth, layout.theme.borderSpin) = (Some(layout.theme.accent), Some(layout.back.color3), 2.0, 8.0);
                let (mut clock, mut cat) = (Widget::new(WidgetKind::clock), Widget::new(WidgetKind::cat));
                (clock.extra, clock.options.align, cat.extra) = (true, Align::center, true);
                let tile = Tile { kind: TileKind::stack, top: canvas.h * 0.2, bottom: canvas.h * 0.2, margin: canvas.w * 0.3, ..Tile::default() };
                layout.pages.push(Page { drawer: true, extra: true, tile, widgets: vec![clock, cat], ..Page::named("drawer") });
                let drawer = Step { page: layout.pages.len() as f64 - 1.0, ..step(Action::drawer) };
                key(layout, "alt+s", drawer);
                key(layout, "alt+t", step(Action::tiling));
            }
            "strip" => {
                layout.desk.flow = Flow::upDown;
                tiles(layout, TileKind::strip, 14.0);
                layout.motion = Motion { curve: Curve::snappy, ..layout.motion.clone() };
                key(layout, "alt+right", step(Action::nextWidget));
                key(layout, "alt+left", step(Action::previousWidget));
            }
            "one" => {
                tiles(layout, TileKind::main, 6.0);
                layout.motion = Motion { curve: Curve::snappy, speed: 1.6, pages: Turn::fade, ..layout.motion.clone() };
                layout.theme.border = Some(layout.theme.text.with(0.25));
                key(layout, "alt+j", step(Action::nextWidget));
                key(layout, "alt+k", step(Action::previousWidget));
                key(layout, "alt+space", step(Action::tiling));
            }
            "bar" => {
                tidy(layout);
                tiles(layout, TileKind::columns, 12.0);
                use ModuleKind::*;
                let top = vec![press(Action::overview), piece(pages), piece(gap), piece(clock), piece(gap), piece(volume), press(Action::customise)];
                panel(layout, Edge::top, 42.0, 21.0, top);
                let dock = [Action::search, Action::liked, Action::recent, Action::queue].map(press).into_iter().chain([piece(gap)]);
                let dock = dock.chain([Action::back, Action::play, Action::next].map(press)).chain([piece(gap), piece(song), press(Action::like)]);
                panel(layout, Edge::bottom, 64.0, 26.0, dock.collect());
                mouse(layout, Touch::topLeft, step(Action::overview));
            }
            "taskbar" => {
                tidy(layout);
                tiles(layout, TileKind::columns, 12.0);
                layout.motion = Motion { curve: Curve::bouncy, wobble: 1.0, ..layout.motion.clone() };
                use ModuleKind::*;
                let all = vec![press(Action::overview), piece(pages), piece(cover), piece(song), press(Action::back), press(Action::play), press(Action::next), piece(progress), piece(gap), piece(volume), piece(clock), press(Action::customise)];
                panel(layout, Edge::bottom, 52.0, 14.0, all);
            }
            _ => {}
        }
        if matches!(self.id, "tiles" | "one" | "strip" | "bar" | "taskbar") {
            for (at, page) in ["alt+1", "alt+2", "alt+3", "alt+4", "alt+5"].into_iter().zip(0..) {
                key(layout, at, Step { page: page as f64, ..step(Action::page) });
            }
        }
    }
}

/// The colours belong to the preset, the borders and shadows to the desktop.
pub fn wear(layout: &mut Layout, preset: &Preset) {
    crate::rice::unpaint(layout);
    let old = std::mem::replace(&mut layout.theme, preset.theme.clone());
    layout.theme.border = old.border.map(|c: Color| if c.a < 0.99 { preset.theme.text.with(c.a) } else { preset.theme.accent });
    layout.theme.border2 = old.border2.map(|_| preset.back.color3);
    (layout.theme.borderWidth, layout.theme.borderSpin, layout.theme.shadow, layout.theme.shadowSize) = (old.borderWidth, old.borderSpin, old.shadow, old.shadowSize);
    layout.back = preset.back.clone();
}
