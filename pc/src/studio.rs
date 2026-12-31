//! The setup the user is building and everything that can be done to it.
use crate::anim::{self, SETS};
use crate::rice::{self, RICES, SCHEMES};
use crate::search::{cover_color, picture_color};
use crate::desk::{self, Camera, DESKTOPS, Rect, Size};
use crate::home;
use crate::live::{self, Facts, Live, Plan};
use crate::model::*;
use crate::model::Action;
use crate::notice::Notice;
use crate::player::Music;
use crate::setting::{self, Change, Color};
use dioxus::core::spawn_forever;
use dioxus::desktop::window;
use crate::setting::Now;
use dioxus::prelude::*;
use serde_json::json;
use std::collections::{BTreeMap, BTreeSet};
use std::time::{Duration, Instant, SystemTime};
use tokio::time::sleep;

static OPENED: std::sync::LazyLock<Instant> = std::sync::LazyLock::new(Instant::now);

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Tab {
    Add,
    Desktop,
    Theme,
    Background,
    Moves,
    Window,
    Mouse,
    Keys,
    Pages,
    Rules,
    App,
    Player,
    Everything,
    Saved,
}
#[derive(Clone, Copy, PartialEq)]
pub enum Grip {
    Move,
    /// Which sides follow the mouse: left, top, right, bottom.
    Size([bool; 4]),
}
#[derive(Clone, Copy, PartialEq)]
pub struct Drag {
    pub id: u64,
    pub grip: Grip,
    pub from: (f64, f64),
    pub start: Rect,
    pub now: Rect,
    /// How fast it goes, for wobbling.
    pub push: (f64, f64),
}
/// What changed and is shown for a moment.
#[derive(Clone, Copy, PartialEq)]
pub enum Popup {
    Volume,
    Song,
    Page,
    Look,
}
#[derive(Clone, Copy, PartialEq)]
pub struct Menu {
    pub at: (f64, f64),
    pub widget: Option<u64>,
}
#[derive(Clone, Copy, PartialEq)]
pub enum Place {
    Free,
    Tiled,
    Edge,
}
#[derive(Clone, PartialEq)]
pub struct Placed {
    pub widget: Widget,
    pub rect: Rect,
    pub place: Place,
}

#[derive(Clone, Copy, PartialEq)]
pub struct Studio {
    pub music: Music,
    /// What is on the screen: the setup with everything that moves by itself. Read from this one, change the other.
    pub layout: Memo<Layout>,
    /// The setup itself, the way it is edited and saved.
    pub base: Signal<Layout>,
    plan: Memo<Plan>,
    live: Signal<Live>,
    /// The mood whose look is being shown to the app right now.
    pub showing: Signal<Option<usize>>,
    before: CopyValue<Option<(Layout, Vec<Layout>)>>,
    /// Moods that a button switched.
    pub moods: Signal<BTreeSet<String>>,
    pub mouse: CopyValue<(f64, f64)>,
    pub away: CopyValue<bool>,
    pub page: Signal<usize>,
    pub drawer: Signal<Option<usize>>,
    pub overview: Signal<bool>,
    pub arranging: Signal<bool>,
    pub tab: Signal<Tab>,
    pub picked: Signal<Option<u64>>,
    pub menu: Signal<Option<Menu>>,
    /// The start-up screen: 2 is shown, 1 is on its way out, 0 is gone.
    pub booting: Signal<u8>,
    pub locked: Signal<bool>,
    /// Someone was here a moment ago.
    pub awake: CopyValue<Instant>,
    pub launching: Signal<bool>,
    pub own_menu: Signal<Option<(String, (f64, f64))>>,
    /// Which shortcuts work right now, and the first keys of one that has more than one.
    pub mode: Signal<String>,
    pub chord: Signal<String>,
    chords: CopyValue<u64>,
    pub popup: Signal<Option<Popup>>,
    popups: CopyValue<u64>,
    /// What the list of all settings should look for.
    pub finding: Signal<String>,
    pub drag: Signal<Option<Drag>>,
    /// The part of the window below the bar on top.
    pub canvas: Signal<Size>,
    pub camera: Signal<Camera>,
    /// While the mouse moves the camera, it must not glide.
    pub panning: Signal<bool>,
    /// Where the mouse holds the endless canvas.
    pub hold: Signal<Option<(f64, f64)>>,
    pub cover: Signal<Option<Color>>,
    /// Which of the background's pictures is shown.
    pub picture: Signal<usize>,
    pictured: CopyValue<Instant>,
    /// The widget each page last moved to, for strips and pages that show one at a time.
    pub front: Signal<BTreeMap<u64, u64>>,
    called: Signal<BTreeSet<u64>>,
    pub css: Signal<String>,
    pub fullscreen: Signal<bool>,
    pub setups: Signal<Vec<String>>,
    past: CopyValue<Vec<Layout>>,
    last: CopyValue<(String, Option<Instant>)>,
    saving: CopyValue<u64>,
    seen: CopyValue<[Option<SystemTime>; 2]>,
    rules: CopyValue<Vec<Instant>>,
}

impl Studio {
    pub fn new(music: Music) -> Self {
        let (layout, problems, recovered) = home::open();
        let (boots, locks) = (layout.boot.show != BootShow::none && !recovered, layout.lock.opens && !recovered);
        let base = Signal::new(layout);
        let (live, showing) = (Signal::<Live>::default(), Signal::<Option<usize>>::default());
        let plan = Memo::new(move || if showing().is_some() { Plan::default() } else { Plan::of(&base.read()) });
        let studio = Self {
            music,
            layout: Memo::new(move || if plan.read().is_empty() { base.read().clone() } else { plan.read().dress(&base.read(), &live.read()) }),
            base,
            plan,
            live,
            showing,
            before: CopyValue::default(),
            moods: Signal::default(),
            mouse: CopyValue::new((0.5, 0.5)),
            away: CopyValue::default(),
            page: Signal::default(),
            drawer: Signal::default(),
            overview: Signal::default(),
            arranging: Signal::default(),
            tab: Signal::new(Tab::Add),
            picked: Signal::default(),
            menu: Signal::default(),
            booting: Signal::new(if boots { 2 } else { 0 }),
            locked: Signal::new(locks),
            awake: CopyValue::new(Instant::now()),
            launching: Signal::default(),
            own_menu: Signal::default(),
            mode: Signal::default(),
            chord: Signal::default(),
            chords: CopyValue::default(),
            popup: Signal::default(),
            popups: CopyValue::default(),
            finding: Signal::default(),
            drag: Signal::default(),
            canvas: Signal::new(Size { w: 1180.0, h: 720.0 }),
            camera: Signal::new(Camera { x: 590.0, y: 360.0, zoom: 1.0 }),
            panning: Signal::default(),
            hold: Signal::default(),
            cover: Signal::default(),
            picture: Signal::default(),
            pictured: CopyValue::new(Instant::now()),
            front: Signal::default(),
            called: Signal::default(),
            css: Signal::new(std::fs::read_to_string(home::css()).unwrap_or_default()),
            fullscreen: Signal::default(),
            setups: Signal::new(home::setups()),
            past: CopyValue::default(),
            last: CopyValue::default(),
            saving: CopyValue::default(),
            seen: CopyValue::new([home::changed(&home::conf()), home::changed(&home::css())]),
            rules: CopyValue::default(),
        };
        if recovered {
            music.tell("that setup kept crashing, so the last one that worked is back".into());
        } else {
            studio.complain(&problems);
        }
        studio
    }
    fn complain(self, problems: &[setting::Problem]) {
        if let Some(first) = problems.first() {
            self.music.say(Notice::badConfig, &[("line", &first.line.to_string()), ("why", &first.text)]);
        }
    }

    // MARK: Changing it

    /// Changes with the same tag right after each other are undone together, so a slider is one step.
    pub fn edit(mut self, tag: &str, work: impl FnOnce(&mut Layout)) {
        let before = self.base.peek().clone();
        self.base.with_mut(|layout| {
            work(layout);
            live::keep_places(&before, layout);
        });
        if before == *self.base.peek() {
            return;
        }
        let same = !tag.is_empty() && self.last.peek().0 == tag && self.last.peek().1.is_some_and(|t| t.elapsed() < Duration::from_millis(900));
        self.last.set((tag.into(), Some(Instant::now())));
        if !same {
            self.past.with_mut(|past| {
                past.push(before);
                let over = past.len().saturating_sub(100);
                past.drain(..over);
            });
        }
        self.land();
        self.save();
    }
    pub fn set(self, path: &str, value: &str) {
        self.change(path, Change::Set(value));
    }
    pub fn change(self, path: &str, change: Change) {
        let tag = if matches!(change, Change::Set(_)) { path } else { "" };
        self.edit(tag, |layout| {
            let old = layout.palette.colors();
            _ = setting::change(layout, path, &change);
            // One colour of the palette is one colour everywhere.
            if path.starts_with("palette.") {
                let new = layout.palette.colors();
                rice::recolour(layout, &old, &new);
            }
        });
    }
    pub fn can_undo(self) -> bool {
        _ = self.base.read();
        !self.past.peek().is_empty()
    }
    pub fn undo(mut self) {
        let Some(before) = self.past.write().pop() else { return };
        self.last.set(Default::default());
        self.base.set(before);
        self.land();
        self.save();
    }
    fn save(mut self) {
        // What is only being shown is not the setup yet.
        if self.showing.peek().is_some() {
            return;
        }
        *self.saving.write() += 1;
        let mine = self.saving.now();
        spawn_forever(async move {
            sleep(Duration::from_millis(400)).await;
            if self.saving.now() == mine {
                self.save_now();
            }
        });
    }
    pub fn save_now(mut self) {
        self.stop_showing(true);
        *self.saving.write() += 1;
        if home::save(&home::conf(), &self.base.peek()).is_err() {
            self.music.say(Notice::storageFull, &[]);
        }
        self.seen.write()[0] = home::changed(&home::conf());
    }
    /// After pages came or went: stay on one that exists.
    fn land(mut self) {
        let layout = self.base.peek();
        let pages: Vec<usize> = (0..layout.pages.len()).filter(|at| !layout.pages[*at].drawer).collect();
        if !pages.contains(&self.page.now()) {
            self.page.set(pages.iter().rfind(|at| **at < self.page.now()).or(pages.first()).copied().unwrap_or(0));
        }
        if self.drawer.peek().is_some_and(|at| layout.pages.get(at).is_none_or(|p| !p.drawer)) {
            self.drawer.set(None);
        }
        if self.picked.peek().is_some_and(|id| layout.widget(id).is_none()) {
            self.picked.set(None);
        }
    }
    /// Follows the files when something else changes them, like a text editor.
    pub fn watch(mut self) {
        let now = [home::changed(&home::conf()), home::changed(&home::css())];
        let before = self.seen.now();
        if now == before {
            return;
        }
        self.seen.set(now);
        if now[1] != before[1] {
            self.css.set(std::fs::read_to_string(home::css()).unwrap_or_default());
        }
        if now[0] != before[0]
            && now[0].is_some()
            && let Some((mut layout, problems)) = home::load(&home::conf())
        {
            layout.adopt(&self.base.peek());
            if layout != *self.base.peek() {
                self.past.write().push(self.base.peek().clone());
                self.base.set(layout);
                self.land();
                if problems.is_empty() {
                    self.music.say(Notice::reloaded, &[]);
                }
            }
            self.complain(&problems);
        }
    }

    // MARK: Settings that move by themselves

    /// How things are right now, for everything that depends on it.
    fn facts(self) -> Facts {
        use chrono::{Datelike, Timelike};
        let now = chrono::Local::now();
        let music = self.music;
        let (playing, since) = (music.state.now() == crate::player::State::Playing, OPENED.elapsed().as_secs_f64());
        let song = music.queue.peek().current().map(|e| e.track.clone());
        let (cpu, used, all) = crate::ui::widgets::machine();
        let mean = |bars: &[f32]| bars.iter().sum::<f32>() as f64 / bars.len().max(1) as f64;
        let (loud, bass) = match crate::sound::bars() {
            _ if !playing => (0.0, 0.0),
            Some(bars) => ((mean(&bars) * 1.5).min(1.0), mean(&bars[2..14]).min(1.0)),
            // Nothing can be heard here, so it dances to a song of its own.
            None => (0.45 + 0.3 * (since * 2.3).sin() * (since * 0.7).cos(), (1.0 - (since * 1.9).fract()).powi(2) * 0.9),
        };
        let length = music.duration.now();
        Facts {
            playing,
            hour: now.hour() as f64 + now.minute() as f64 / 60.0 + now.second() as f64 / 3600.0,
            weekend: now.weekday().num_days_from_monday() > 4,
            year: now.ordinal0() as f64 / 365.0,
            page: self.base.peek().pages.get(self.page.now()).map(|p| p.name.clone()).unwrap_or_default(),
            number: song.as_ref().map_or(0, |s| s.title.bytes().chain(s.artist.bytes()).fold(7, |n: u64, b| n.wrapping_mul(31).wrapping_add(b as u64))),
            youtube: song.as_ref().is_some_and(|s| s.source == crate::search::Source::YouTube),
            liked: song.as_ref().is_some_and(|s| music.liked.peek().iter().any(|t| t.id == s.id)),
            song: song.map(|s| format!("{} {}", s.title, s.artist).to_lowercase()).unwrap_or_default(),
            away: self.away.now(),
            width: self.canvas.peek().w,
            battery: crate::ui::toys::battery(),
            cover: self.cover.now(),
            loud,
            bass,
            position: if length > 0.0 { (music.time.now() / length).clamp(0.0, 1.0) } else { 0.0 },
            volume: music.volume.now() / 100.0,
            cpu: cpu as f64 / 100.0,
            memory: if all > 0.0 { used / all } else { 0.0 },
            mouse: self.mouse.now(),
            since,
            called: self.moods.peek().clone(),
        }
    }
    /// Moves everything that follows something, only as often as it has to.
    pub async fn follow_facts(mut self) {
        let (mut exact, mut last, mut moving) = (Live::default(), Instant::now(), false);
        loop {
            let often = self.base.peek().motion.often.clamp(1.0, 60.0);
            let fast = moving || self.plan.peek().fast();
            sleep(Duration::from_secs_f64(if fast { 1.0 / often } else { 0.25 })).await;
            let passed = last.elapsed().as_secs_f64().min(1.0);
            last = Instant::now();
            if self.plan.peek().is_empty() {
                moving = false;
                continue;
            }
            let next = self.plan.peek().step(&exact, &self.facts(), passed);
            moving = next != exact;
            if next.differs(&self.live.peek()) {
                self.live.set(next.clone());
            }
            exact = next;
        }
    }
    pub fn follows(self, what: &[Follow]) -> bool {
        self.plan.read().follows(what)
    }
    /// From here on, everything that is changed becomes part of one mood instead of the setup.
    pub fn show_mood(mut self, at: usize) {
        // Also calls off a save that was about to happen.
        self.save_now();
        let before = self.base.peek().clone();
        let Some(mood) = before.moods.get(at).cloned() else { return };
        self.before.set(Some((before, std::mem::take(&mut *self.past.write()))));
        self.showing.set(Some(at));
        self.base.with_mut(|layout| {
            for tweak in &mood.changes { _ = setting::change(layout, &tweak.setting, &Change::Set(&tweak.becomes)) }
        });
        self.picked.set(None);
    }
    pub fn stop_showing(mut self, keep: bool) {
        let Some(at) = self.showing.write().take() else { return };
        let Some((before, past)) = self.before.write().take() else { return };
        let mut after = self.base.peek().clone();
        let changes = live::take_differences(&before, &mut after);
        self.past.set(past);
        self.last.set(Default::default());
        self.base.set(before.clone());
        if keep {
            self.edit("", |layout| {
                *layout = after;
                if let Some(mood) = layout.moods.get_mut(at) { mood.changes = changes }
            });
        }
        self.land();
        self.save();
    }

    // MARK: Where things are

    /// The pages you turn between, by their place in the layout.
    pub fn pages(self) -> Vec<usize> {
        self.layout.read().pages.iter().enumerate().filter(|p| !p.1.drawer).map(|p| p.0).collect()
    }
    /// The page that is being looked at, which can be an open drawer.
    pub fn open_page(self) -> usize {
        (self.drawer)().unwrap_or((self.page)())
    }
    pub fn endless(self) -> bool {
        self.layout.read().desk.flow == Flow::canvas
    }
    pub fn hidden(self, widget: &Widget) -> bool {
        match widget.shown {
            Shown::always => self.called.read().contains(&widget.id.0),
            Shown::playing => !self.music.playing(),
            Shown::paused => self.music.playing(),
            Shown::called => !self.called.read().contains(&widget.id.0),
        }
    }
    fn terminal(self, only_alone: bool) -> Option<(Widget, bool)> {
        let layout = self.layout.read();
        let on = (self.page)();
        let wanted = |w: &&Widget| w.kind == WidgetKind::terminal && (!only_alone || w.options.terminal.alone) && !self.hidden(w);
        let pinned = layout.pages.iter().flat_map(|p| &p.widgets).filter(|w| w.everywhere()).find(wanted).map(|w| (w.clone(), true));
        pinned.or_else(|| layout.pages.get(on)?.widgets.iter().filter(|w| !w.everywhere()).find(wanted).map(|w| (w.clone(), false)))
    }
    /// The plus and the dots go while there is a terminal, which can do what they do.
    pub fn quiet(self) -> bool {
        self.layout.read().chrome.quiet && !(self.arranging)() && self.terminal(false).is_some()
    }
    /// YouTube wants its player to be seen, and the terminal wants to be read. They sit side by side when there is room.
    pub fn video_beside(self) -> Option<(TermVideo, Rect)> {
        if (self.arranging)() || self.music.source() != Some(crate::search::Source::YouTube) { return None }
        let term = self.terminal(true)?.0.options.terminal;
        let canvas = (self.canvas)();
        let (w, h) = (self.layout.read().desk.video.max(200.0), (self.layout.read().desk.video * 0.5625).max(200.0));
        let room = match term.video { TermVideo::over => false, TermVideo::left | TermVideo::right => canvas.w > w + 320.0, _ => canvas.h > h + 200.0 };
        let (x, y) = match term.video { TermVideo::left => (term.around, term.around), TermVideo::below => (canvas.w - w - term.around, canvas.h - h - term.around), _ => (canvas.w - w - term.around, term.around) };
        room.then_some((term.video, Rect::new(x, y, w, h)))
    }
    /// The terminal that is the whole app now, and whether it is on every page.
    fn alone(self) -> Option<(Placed, bool)> {
        if (self.arranging)() { return None }
        let (widget, pinned) = self.terminal(true)?;
        let (canvas, around) = ((self.canvas)(), widget.options.terminal.around);
        let mut rect = Rect::new(around, around, (canvas.w - around * 2.0).max(40.0), (canvas.h - around * 2.0).max(40.0));
        if let Some((side, video)) = self.video_beside() {
            let (wide, high) = (video.w + around.max(8.0), video.h + around.max(8.0));
            match side {
                TermVideo::left => (rect.x, rect.w) = (rect.x + wide, rect.w - wide),
                TermVideo::right => rect.w -= wide,
                TermVideo::above => (rect.y, rect.h) = (rect.y + high, rect.h - high),
                _ => rect.h -= high,
            }
        }
        Some((Placed { widget: self.layout.read().dressed(&widget), rect, place: Place::Free }, pinned))
    }
    /// Panels and pinned widgets, which stay while pages turn.
    pub fn fixed(self) -> Vec<Placed> {
        if let Some((alone, pinned)) = self.alone() { return if pinned { vec![alone] } else { vec![] } }
        let (layout, canvas) = (self.layout.read(), (self.canvas)());
        let all = layout.pages.iter().flat_map(|p| &p.widgets).filter(|w| w.everywhere());
        let (panels, pinned): (Vec<&Widget>, Vec<&Widget>) = all.partition(|w| w.edge != Edge::none);
        let shown: Vec<&Widget> = panels.into_iter().filter(|w| (self.arranging)() || !self.hidden(w)).collect();
        let rects = desk::panel_rects(&shown, canvas);
        let panels: Vec<Placed> = shown.into_iter().zip(rects).map(|(w, rect)| (layout.dressed(w), rect)).map(|(w, rect)| Placed { rect: desk::shorter(rect, &w), widget: w, place: Place::Edge }).collect();
        let room = self.room_beside(Self::taken(&panels));
        panels.into_iter().chain(pinned.into_iter().map(|w| Placed { widget: layout.dressed(w), rect: w.rect_in(room, false), place: Place::Free })).collect()
    }
    /// The sides that panels take away from everything else. One that hides takes nothing.
    fn taken(panels: &[Placed]) -> Vec<(Edge, Rect)> {
        panels.iter().filter(|p| p.place == Place::Edge && !p.widget.options.hides).map(|p| (p.widget.edge, p.rect)).collect()
    }
    fn room_beside(self, panels: Vec<(Edge, Rect)>) -> Rect {
        let canvas = (self.canvas)();
        if self.endless() || !self.layout.read().desk.room { Rect::new(0.0, 0.0, canvas.w, canvas.h) } else { desk::room(canvas, &panels) }
    }
    pub fn room(self) -> Rect {
        self.room_beside(Self::taken(&self.fixed()))
    }
    pub fn placed(self, at: usize) -> Vec<Placed> {
        let (layout, canvas) = (self.layout.read(), (self.canvas)());
        let Some(page) = layout.pages.get(at) else { return vec![] };
        if at == (self.page)() && !page.drawer && let Some((alone, pinned)) = self.alone() { return if pinned { vec![] } else { vec![alone] } }
        let panels = Self::taken(&self.fixed());
        let arranging = (self.arranging)();
        let mut own: Vec<&Widget> = page.widgets.iter().filter(|w| !w.everywhere() && (arranging || !self.hidden(w))).collect();
        let endless = self.endless() && !page.drawer;
        let tiles = page.tile.kind != TileKind::free;
        let room = self.room_beside(panels.clone());
        let mut out = vec![];
        if tiles {
            let tiled: Vec<&Widget> = own.iter().copied().filter(|w| !w.floats).collect();
            own.retain(|w| w.floats);
            let mut tile = page.tile.clone();
            if tile.smart && tiled.len() == 1 {
                (tile.gap, tile.margin, tile.top, tile.bottom) = (0.0, 0.0, 0.0, 0.0);
            }
            let area = desk::area(&tile, canvas, &panels);
            let mut rects = desk::tile(&tiled, &tile, area);
            // The chosen one lies big in the middle, on top of the others.
            if tile.kind == TileKind::zoom && tiled.len() > 1 {
                let chosen = self.front.read().get(&page.id.0).and_then(|id| tiled.iter().position(|w| w.id.0 == *id)).unwrap_or(0);
                let (w, h) = (area.w * tile.ratio.max(0.3), area.h * tile.ratio.max(0.3));
                rects[chosen] = Rect::new(area.x + (area.w - w) / 2.0, area.y + (area.h - h) / 2.0, w, h);
            }
            out.extend(tiled.into_iter().zip(rects).map(|(w, rect)| Placed { widget: layout.dressed(w), rect, place: Place::Tiled }));
        }
        out.extend(own.into_iter().map(|w| Placed { widget: layout.dressed(w), rect: w.rect_in(room, endless), place: Place::Free }));
        out
    }
    /// The big widgets that take turns, or that a strip moves between.
    pub fn turns(self, at: usize) -> Vec<u64> {
        self.placed(at).iter().filter(|p| p.place == Place::Tiled && p.widget.tile_height().is_none()).map(|p| p.widget.id.0).collect()
    }
    pub fn in_front(self, at: usize) -> Option<u64> {
        let page = self.layout.read().pages.get(at)?.id.0;
        let turns = self.turns(at);
        self.front.read().get(&page).copied().filter(|id| turns.contains(id)).or(turns.first().copied())
    }
    /// Brings one widget of the open page to where it can be seen.
    pub fn to_front(mut self, id: u64) {
        let at = self.page.now();
        let Some((page, tile)) = self.layout.peek().pages.get(at).map(|p| (p.id.0, p.tile.kind)) else { return };
        match tile {
            TileKind::free => self.raise(id),
            TileKind::strip => self.page_order(serde_json::json!({ "show": format!("widget-{id}") })),
            _ => drop(self.front.write().insert(page, id)),
        }
    }
    /// Where the board starts inside the window, below the bar on top and inside the space around it.
    pub fn board_at(self) -> (f64, f64) {
        let look = &self.layout.peek().window;
        let margin = look.margin.max(0.0);
        (margin, margin + if look.frame == Frame::own && !look.bottom && !self.fullscreen.now() { look.height } else { 0.0 })
    }
    /// The next of the background's pictures, or any other one.
    pub fn next_picture(mut self) {
        self.pictured.set(Instant::now());
        let layout = self.layout.peek();
        let back = layout.pages.get(self.page.now()).and_then(|p| p.back.as_ref()).unwrap_or(&layout.back);
        let (count, now, mixed) = (back.shots().len(), self.picture.now(), back.mixed);
        drop(layout);
        if count > 1 {
            let by = if mixed { rand::random_range(1..count) } else { 1 };
            self.picture.set((now + by) % count);
        }
    }
    pub fn change_pictures(self) {
        let every = self.layout.peek().back.every;
        if every > 0.0 && self.pictured.peek().elapsed().as_secs_f64() > every * 60.0 {
            self.next_picture();
        }
    }
    /// The left top corner of a page on the endless canvas, in pixels.
    pub fn origin(self, at: usize) -> (f64, f64) {
        let (layout, canvas) = (self.layout.read(), (self.canvas)());
        let pages: Vec<(usize, &Page)> = layout.pages.iter().enumerate().filter(|p| !p.1.drawer).collect();
        let origins = desk::origins(&pages.iter().map(|p| p.1).collect::<Vec<_>>());
        pages.iter().position(|p| p.0 == at).map_or((0.0, 0.0), |i| (origins[i].0 * canvas.w, origins[i].1 * canvas.h))
    }
    /// Everything on the endless canvas, with its page.
    pub fn spread(self) -> Vec<(usize, u64, Rect)> {
        self.pages()
            .into_iter()
            .flat_map(|at| {
                let (x, y) = self.origin(at);
                self.placed(at).into_iter().map(move |p| (at, p.widget.id.0, p.rect.moved(x, y)))
            })
            .collect()
    }
    fn home_camera(self, at: usize) -> Camera {
        let ((x, y), canvas) = (self.origin(at), (self.canvas)());
        Camera { x: x + canvas.w / 2.0, y: y + canvas.h / 2.0, zoom: 1.0 }
    }
    /// The page under the middle of the window becomes the open one.
    pub fn follow_camera(mut self) {
        let (camera, canvas) = (self.camera.now(), self.canvas.now());
        let far = |at: &usize| {
            let (x, y) = self.origin(*at);
            (x + canvas.w / 2.0 - camera.x).hypot(y + canvas.h / 2.0 - camera.y)
        };
        let near = self.pages().into_iter().min_by(|a, b| far(a).total_cmp(&far(b)));
        if let Some(near) = near.filter(|n| *n != self.page.now()) {
            self.page.set(near);
        }
    }
    pub fn pan(mut self, x: f64, y: f64) {
        self.camera.with_mut(|c| (c.x, c.y) = (c.x - x / c.zoom, c.y - y / c.zoom));
        self.follow_camera();
    }
    pub fn zoom(mut self, times: f64, x: f64, y: f64) {
        let (canvas, desk) = (self.canvas.now(), self.layout.peek().desk.clone());
        let zoom = (self.camera.peek().zoom * times).clamp(desk.farthest.min(1.0), desk.closest.max(1.0));
        self.camera.with_mut(|c| *c = c.zoomed(zoom, x, y, canvas));
        self.follow_camera();
    }
    pub fn settle(mut self) {
        self.panning.set(false);
        if self.layout.peek().desk.settles && self.camera.peek().zoom > 0.7 {
            self.camera.set(self.home_camera(self.page.now()));
        }
    }
    pub fn resized(mut self, canvas: Size) {
        if canvas == self.canvas.now() || canvas.w < 50.0 || canvas.h < 50.0 {
            return;
        }
        self.panning.set(true);
        self.canvas.set(canvas);
        self.camera.set(self.home_camera(self.page.now()));
        self.panning.set(false);
    }

    // MARK: Going places

    pub fn go(mut self, to: usize) {
        let Some(drawer) = self.layout.peek().pages.get(to).map(|p| p.drawer) else { return };
        self.overview.set(false);
        self.menu.set(None);
        if drawer {
            return self.drawer.set(Some(to));
        }
        self.drawer.set(None);
        let moved = self.page.now() != to;
        self.page.set(to);
        self.picked.set(None);
        if moved { self.happened(Moment::page) }
        if self.endless() {
            self.camera.set(self.home_camera(to));
        }
    }
    fn step_page(self, by: isize) {
        let pages = self.pages();
        let Some(at) = pages.iter().position(|p| *p == self.page.now()) else { return };
        self.go(pages[(at as isize + by).rem_euclid(pages.len() as isize) as usize]);
    }
    fn step_widget(mut self, by: isize) {
        let next = |len: usize, at: usize| (at as isize + by).rem_euclid(len as isize) as usize;
        if self.endless() && self.drawer.peek().is_none() {
            let (all, camera, canvas) = (self.spread(), self.camera.now(), self.canvas.now());
            let far = |r: &Rect| (r.middle().0 - camera.x).hypot(r.middle().1 - camera.y);
            let Some(now) = (0..all.len()).min_by(|a, b| far(&all[*a].2).total_cmp(&far(&all[*b].2))) else { return };
            let (page, _, rect) = all[next(all.len(), now)];
            self.camera.set(Camera::showing(Rect::new(rect.x - 24.0, rect.y - 24.0, rect.w + 48.0, rect.h + 48.0), canvas, 1.0, 0.1));
            return self.page.set(page);
        }
        let at = self.open_page();
        let turns = self.turns(at);
        let (Some(front), Some(page), kind) = (self.in_front(at), self.layout.peek().pages.get(at).map(|p| p.id.0), self.layout.peek().pages[at].tile.kind) else { return };
        let Some(now) = turns.iter().position(|id| *id == front).filter(|_| turns.len() > 1) else { return };
        let to = turns[next(turns.len(), now)];
        self.front.write().insert(page, to);
        if kind == TileKind::main {
            // Like dwm: the next one comes to the big place.
            self.edit("", |layout| {
                let all = std::mem::take(&mut layout.pages[at].widgets);
                let (mut tiled, rest): (Vec<Widget>, Vec<Widget>) = all.into_iter().partition(|w| !w.everywhere() && !w.floats);
                let sizes: Vec<usize> = desk::groups(&tiled.iter().collect::<Vec<_>>()).iter().map(|g| g.len()).collect();
                match (by > 0, sizes.first(), sizes.last()) {
                    (true, Some(first), _) => tiled.rotate_left(*first),
                    (false, _, Some(last)) => tiled.rotate_right(*last),
                    _ => {}
                }
                tiled.extend(rest);
                layout.pages[at].widgets = tiled;
            });
        }
        self.page_order(json!({ "show": format!("widget-{to}") }));
    }
    /// Orders for the page itself, like scrolling to something.
    pub fn page_order(self, order: serde_json::Value) {
        if let Some(eval) = self.music.orders.now() {
            _ = eval.send(order);
        }
    }
    pub fn customise(mut self, on: bool) {
        self.arranging.set(on);
        self.menu.set(None);
        if on {
            self.overview.set(false);
            if self.endless() && self.camera.peek().zoom != 1.0 {
                self.camera.set(self.home_camera(self.page.now()));
            }
        } else {
            self.picked.set(None);
        }
    }
    /// The plus opens the editor, unless the user gave it something else to do.
    pub fn plus(self) {
        let steps = self.layout.peek().chrome.plusSteps.clone();
        if steps.is_empty() { self.customise(true) } else { self.run(&steps) }
    }
    /// Another name for one of the user's own animations, everywhere it is used.
    pub fn rename_animation(self, at: usize, name: &str) {
        let Some(old) = self.base.peek().animations.get(at).map(|a| a.name.clone()) else { return };
        let name = name.trim();
        if name.is_empty() || name == old {
            return;
        }
        let used: Vec<String> = setting::entries(&*self.base.peek()).into_iter().filter(|e| e.leaf() == "play" && e.value == setting::Value::Text(Some(old.clone()))).map(|e| e.path()).collect();
        let quoted = json!(name).to_string();
        self.edit("animation name", |layout| {
            layout.animations[at].name = name.into();
            for path in used {
                _ = setting::change(layout, &path, &Change::Set(&quoted));
            }
        });
    }
    pub fn pick(mut self, id: u64) {
        self.picked.set(Some(id));
        self.menu.set(None);
    }

    // MARK: Building

    /// Puts a new one in the middle, or where the mouse asked for it.
    pub fn add(mut self, kind: WidgetKind, at: Option<(f64, f64)>) {
        let (page, canvas) = (self.open_page(), self.canvas.now());
        let mut widget = Widget::new(kind);
        let (w, h) = (kind.size().0.min(canvas.w - 24.0), kind.size().1.min(canvas.h - 24.0));
        let (x, y) = at.unwrap_or((canvas.w / 2.0, canvas.h / 2.0));
        // New ones do not land exactly on top of each other.
        let shift = if at.is_none() { (self.layout.peek().pages[page].widgets.len() % 8) as f64 * 18.0 } else { 0.0 };
        widget.set_in(Rect::new((x - w / 2.0 + shift).clamp(0.0, canvas.w - w), (y - h / 2.0 + shift).clamp(0.0, canvas.h - h), w, h), self.room());
        if kind == WidgetKind::panel {
            (widget.edge, widget.height) = (Edge::bottom, Some(56.0));
            let press = |action| Module { steps: vec![Step::new(action)], ..Module::default() };
            let piece = |kind| Module { kind, ..Module::default() };
            widget.options.modules = vec![piece(ModuleKind::pages), piece(ModuleKind::song), piece(ModuleKind::gap), press(Action::back), press(Action::play), press(Action::next), piece(ModuleKind::gap), piece(ModuleKind::clock)];
        }
        if kind == WidgetKind::button {
            widget.options.steps = vec![Step::new(Action::play)];
        }
        // It can do everything the others do, so they make room. They are only hidden: `alone` brings them back.
        widget.options.terminal.alone = kind == WidgetKind::terminal;
        let id = widget.id.0;
        self.edit("", |layout| layout.pages[page].widgets.push(widget));
        self.arranging.set(true);
        self.pick(id);
    }
    pub fn remove(self, id: u64) {
        self.edit("", |layout| layout.pages.iter_mut().for_each(|p| p.widgets.retain(|w| w.id.0 != id)));
    }
    pub fn duplicate(self, id: u64) {
        let Some(mut copy) = self.base.peek().widget(id).cloned() else { return };
        copy.id = Default::default();
        (copy.x, copy.y, copy.extra) = (copy.x + 0.02, copy.y + 0.03, false);
        let new = copy.id.0;
        self.edit("", |layout| {
            if let Some((page, at)) = layout.place(id) {
                layout.pages[page].widgets.insert(at + 1, copy);
            }
        });
        self.pick(new);
    }
    /// To the front, which is the end of the list.
    pub fn raise(self, id: u64) {
        self.edit("", |layout| {
            if let Some((page, at)) = layout.place(id) {
                let widget = layout.pages[page].widgets.remove(at);
                layout.pages[page].widgets.push(widget);
            }
        });
    }
    pub fn new_page(self) {
        self.edit("", |layout| {
            let name = format!("page {}", layout.pages.len() + 1);
            layout.pages.push(Page::named(&name));
        });
        self.go(self.layout.peek().pages.len() - 1);
    }
    /// Every widget gets the look of this one, except how it is turned and its own CSS.
    pub fn look_for_all(self, id: u64) {
        let Some(look) = self.base.peek().widget(id).map(|w| w.look.clone()) else { return };
        self.edit("", |layout| {
            for widget in layout.pages.iter_mut().flat_map(|p| &mut p.widgets).filter(|w| w.id.0 != id) {
                let own = widget.look.clone();
                // Loose words stay loose.
                let material = if widget.kind.material().is_some() { own.material } else { look.material };
                widget.look = Look { material, turn: own.turn, css: own.css, ..look.clone() };
            }
        });
    }
    /// Lets go of the tiling with everything staying where it is.
    pub fn untile(self, at: usize) {
        let (placed, room) = (self.placed(at), self.room());
        self.edit("", |layout| {
            for p in placed.iter().filter(|p| p.place == Place::Tiled) {
                if let Some(widget) = layout.widget_mut(p.widget.id.0) {
                    widget.set_in(p.rect, room);
                }
            }
            layout.pages[at].tile.kind = TileKind::free;
        });
    }
    pub fn fill(self) {
        let canvas = self.canvas.now();
        self.edit("", |layout| layout.pages = desk::starter(canvas));
    }
    pub fn use_desktop(mut self, id: &str) {
        let (canvas, name) = (self.canvas.now(), id.to_string());
        let Some(desktop) = DESKTOPS.iter().find(|d| d.id == id || d.like == id) else {
            return self.music.say(Notice::noDesktop, &[("name", &name)]);
        };
        self.edit("", |layout| desktop.apply(layout, canvas));
        self.drawer.set(None);
        self.camera.set(self.home_camera(self.page.now()));
    }
    pub fn wear(self, name: &str) {
        let presets = Preset::all();
        let now = presets.iter().position(|p| p.name == self.base.peek().theme.name);
        let at = if name.is_empty() { Some(now.map_or(0, |at| (at + 1) % presets.len())) } else { presets.iter().position(|p| p.name == name) };
        match at {
            Some(at) => self.edit("theme", |layout| desk::wear(layout, &presets[at])),
            None => self.music.say(Notice::noTheme, &[("name", name)]),
        }
    }
    /// An empty name means the next one.
    pub fn use_rice(mut self, name: &str) {
        let now = RICES.iter().position(|r| r.name == self.base.peek().theme.name);
        let next = now.map_or(0, |at| (at + 1) % RICES.len());
        let Some(rice) = (if name.is_empty() { RICES.get(next) } else { RICES.iter().find(|r| r.name == name) }) else {
            return self.music.say(Notice::noRice, &[("name", name)]);
        };
        let (canvas, cover) = (self.canvas.now(), self.cover.now());
        self.edit("", |layout| rice::wear(layout, rice, canvas, cover));
        self.drawer.set(None);
        self.camera.set(self.home_camera(self.page.now()));
    }
    pub fn use_scheme(self, name: &str) {
        let now = SCHEMES.iter().position(|s| s.name == self.layout.peek().palette.name);
        let next = now.map_or(0, |at| (at + 1) % SCHEMES.len());
        match if name.is_empty() { SCHEMES.get(next) } else { rice::scheme(name) } {
            Some(scheme) => self.edit("scheme", |layout| rice::paint(layout, scheme.name, &scheme.colors)),
            None => self.music.say(Notice::noScheme, &[("name", name)]),
        }
    }
    /// Colours made from the song's cover, or from the picture in the background.
    pub fn paint_from(self, cover: bool, light: bool) {
        let file = self.layout.peek().back.file.clone().filter(|f| !home::is_video(f));
        let thumb = self.music.track().map(|t| t.thumb).filter(|t| !t.is_empty());
        spawn_forever(async move {
            let color = if cover {
                match thumb { Some(address) => cover_color(address).await, None => None }
            } else {
                file.and_then(|f| std::fs::read(home::HOME.join("files").join(f)).ok()).and_then(|bytes| picture_color(&bytes))
            };
            match color {
                Some(color) => self.edit("scheme", |layout| rice::paint(layout, if cover { "from the cover" } else { "from the picture" }, &rice::from_color(color, light, &layout.palette.clone()))),
                None => self.music.say(Notice::noPicture, &[]),
            }
        });
    }
    pub fn use_moves(self, name: &str) {
        let known = SETS.iter().any(|s| s.0 == name);
        if known { self.edit("", |layout| _ = anim::wear(layout, name)) } else { self.music.say(Notice::noMoves, &[("name", name)]) }
    }
    pub fn keep_setup(mut self, name: &str) {
        if home::save(&home::setup(name), &self.base.peek()).is_err() {
            self.music.say(Notice::storageFull, &[]);
        }
        self.setups.set(home::setups());
    }
    pub fn drop_setup(mut self, name: &str) {
        _ = std::fs::remove_file(home::setup(name));
        self.setups.set(home::setups());
    }
    pub fn use_setup(self, path: &std::path::Path, name: &str) {
        match home::load(path) {
            Some((layout, problems)) => {
                self.edit("", |now| *now = layout);
                self.complain(&problems);
            }
            None => self.music.say(Notice::noSetup, &[("name", name)]),
        }
    }

    // MARK: Dragging widgets

    pub fn grab(mut self, id: u64, grip: Grip, at: (f64, f64), rect: Rect) {
        self.pick(id);
        self.drag.set(Some(Drag { id, grip, from: at, start: rect, now: rect, push: (0.0, 0.0) }));
    }
    pub fn moved(mut self, x: f64, y: f64, free: bool) {
        if self.drag.now().is_some() {
            self.dragged(x, y, free);
        } else if let Some(from) = self.hold.now() {
            self.panning.set(true);
            self.pan(x - from.0, y - from.1);
            self.hold.set(Some((x, y)));
        }
    }
    pub fn let_go(mut self, x: f64, y: f64, loose: bool) {
        if self.drag.now().is_some() {
            self.dropped(x, y, loose);
        } else if self.hold.write().take().is_some() {
            self.settle();
        }
    }
    fn dragged(mut self, x: f64, y: f64, free: bool) {
        let Some(drag) = self.drag.now() else { return };
        let zoom = if self.endless() && self.drawer.peek().is_none() { self.camera.peek().zoom } else { 1.0 };
        let (dx, dy) = ((x - drag.from.0) / zoom, (y - drag.from.1) / zoom);
        let step = if free { 1.0 } else { self.layout.peek().desk.snap.max(1.0) };
        let snap = |v: f64| (v / step).round() * step;
        let small = self.layout.peek().widget(drag.id).map_or((32.0, 28.0), |w| w.kind.smallest());
        let s = drag.start;
        let now = match drag.grip {
            Grip::Move => Rect::new(snap(s.x + dx), snap(s.y + dy), s.w, s.h),
            Grip::Size([left, top, right, bottom]) => {
                let (mut x1, mut y1, mut x2, mut y2) = (s.x, s.y, s.right(), s.bottom());
                if left { x1 = snap(x1 + dx).min(x2 - small.0) }
                if top { y1 = snap(y1 + dy).min(y2 - small.1) }
                if right { x2 = snap(x2 + dx).max(x1 + small.0) }
                if bottom { y2 = snap(y2 + dy).max(y1 + small.1) }
                Rect::new(x1, y1, x2 - x1, y2 - y1)
            }
        };
        let push = ((now.x - drag.now.x).clamp(-40.0, 40.0), (now.y - drag.now.y).clamp(-40.0, 40.0));
        self.drag.set(Some(Drag { now, push, ..drag }));
    }
    /// `loose` pulls a widget out of the tiling and leaves it where it was dropped.
    fn dropped(mut self, x: f64, y: f64, loose: bool) {
        let Some(drag) = self.drag.write().take() else { return };
        let (canvas, room) = (self.canvas.now(), self.room());
        let at = self.layout.peek().place(drag.id).map_or(0, |p| p.0);
        let all = if self.layout.peek().widget(drag.id).is_some_and(|w| w.everywhere()) { self.fixed() } else { self.placed(at) };
        let Some(own) = all.iter().find(|p| p.widget.id.0 == drag.id) else { return };
        if drag.now == drag.start {
            return;
        }
        match own.place {
            Place::Tiled if loose => self.edit("", |layout| {
                if let Some(widget) = layout.widget_mut(drag.id) {
                    widget.floats = true;
                    widget.set_in(drag.now, room);
                }
            }),
            Place::Tiled if drag.grip == Grip::Move => {
                let (ox, oy) = if self.endless() && self.drawer.peek().is_none() { self.origin(at) } else { (0.0, 0.0) };
                let point = if self.endless() && self.drawer.peek().is_none() { self.camera.peek().on_canvas(x, y, canvas) } else { (x, y) };
                let under = all.iter().find(|p| p.place == Place::Tiled && p.widget.id.0 != drag.id && p.rect.holds(point.0 - ox, point.1 - oy)).map(|p| p.widget.id.0);
                if let Some(under) = under {
                    self.edit("", |layout| {
                        if let (Some(a), Some(b)) = (layout.place(drag.id), layout.place(under)) {
                            layout.pages[a.0].widgets.swap(a.1, b.1);
                        }
                    });
                }
            }
            Place::Tiled => self.stretch_tile(at, &drag, own),
            Place::Edge => {
                let (size, side) = (drag.now, own.widget.edge);
                if drag.grip == Grip::Move {
                    // Dropped near another side, it sticks there.
                    let near = [(Edge::top, y), (Edge::bottom, canvas.h - y), (Edge::left, x), (Edge::right, canvas.w - x)];
                    let side = near.into_iter().min_by(|a, b| a.1.total_cmp(&b.1)).map_or(side, |n| n.0);
                    return self.edit("", |layout| layout.widget_mut(drag.id).into_iter().for_each(|w| w.edge = side));
                }
                let thick = if matches!(side, Edge::left | Edge::right) { size.w } else { size.h };
                self.edit("", |layout| layout.widget_mut(drag.id).into_iter().for_each(|w| w.height = Some(thick)));
            }
            Place::Free => self.edit("", |layout| layout.widget_mut(drag.id).into_iter().for_each(|w| w.set_in(drag.now, room))),
        }
    }
    fn stretch_tile(self, at: usize, drag: &Drag, own: &Placed) {
        let area = self.canvas.now();
        self.edit("", |layout| {
            let kind = layout.pages[at].tile.kind;
            let beside = layout.pages[at].tile.beside;
            let ratio = &mut layout.pages[at].tile.ratio;
            if kind == TileKind::main || kind == TileKind::spiral {
                let grown = if beside || kind == TileKind::spiral { (drag.now.w - drag.start.w) / area.w } else { (drag.now.h - drag.start.h) / area.h };
                *ratio = (*ratio + grown).clamp(0.1, 0.9);
            }
            let Some(widget) = layout.widget_mut(drag.id) else { return };
            if kind == TileKind::strip {
                widget.w = (drag.now.w / area.w).clamp(0.2, 1.0);
            }
            if own.widget.tile_height().is_some() {
                widget.height = Some(drag.now.h);
            } else if drag.now.h != drag.start.h {
                widget.share = (own.widget.share * drag.now.h / drag.start.h.max(1.0)).clamp(0.1, 8.0);
            }
        });
    }
    /// The arrow keys, for exact places.
    pub fn nudge(self, x: f64, y: f64) {
        let (Some(id), canvas) = (self.picked.now(), self.room()) else { return };
        self.edit("nudge", |layout| layout.widget_mut(id).into_iter().for_each(|w| (w.x, w.y) = (w.x + x / canvas.w, w.y + y / canvas.h)));
    }

    // MARK: Doing things

    pub fn run(self, steps: &[Step]) {
        for (at, step) in steps.iter().enumerate() {
            if step.action == Action::wait {
                let (seconds, rest) = (step.amount.clamp(0.0, 86400.0), steps[at + 1..].to_vec());
                spawn_forever(async move {
                    sleep(Duration::from_secs_f64(seconds)).await;
                    self.run(&rest);
                });
                return;
            }
            self.act(step);
        }
    }
    pub fn act(mut self, step: &Step) {
        let music = self.music;
        let show = |mut music: Music, library| {
            music.shelf.set(library);
            self.show_kind(WidgetKind::songs);
        };
        let screen = self.canvas.now();
        match step.action {
            Action::play => music.toggle(),
            Action::next => music.next(),
            Action::back => music.back(),
            Action::forward => music.seek(music.time.now() + step.amount),
            Action::rewind => music.seek(music.time.now() - step.amount),
            Action::louder => music.set_volume(music.volume.now() + step.amount),
            Action::quieter => music.set_volume(music.volume.now() - step.amount),
            Action::mute => music.mute(),
            Action::shuffle => self.music.queue.write().toggle_shuffle(),
            Action::repeat => self.music.queue.write().cycle_repeat(),
            Action::like => music.track().iter().for_each(|t| music.toggle_like(t)),
            Action::surprise => music.surprise(),
            Action::sleep => music.sleep_after(step.amount),
            Action::find => {
                self.show_kind(WidgetKind::search);
                self.page_order(json!({ "focus": ".search input" }));
            }
            Action::search => show(music, Library::search),
            Action::more => {
                show(music, Library::search);
                spawn_forever(async move { _ = music.search_more().await });
            }
            Action::liked => show(music, Library::liked),
            Action::recent => show(music, Library::recent),
            Action::queue => show(music, Library::queue),
            Action::emptyQueue => self.music.queue.write().empty(),
            Action::page => self.go(step.page.max(0.0) as usize),
            Action::nextPage => self.step_page(1),
            Action::previousPage => self.step_page(-1),
            Action::home => self.go(self.pages().first().copied().unwrap_or(0)),
            Action::overview if self.endless() => {
                // Out to see all of it, and back.
                let all = Rect::around(self.pages().into_iter().map(|at| {
                    let (x, y) = self.origin(at);
                    Rect::new(x - 30.0, y - 30.0, screen.w + 60.0, screen.h + 60.0)
                }));
                let out = Camera::showing(all.unwrap_or_default(), screen, 1.0, 0.05);
                let there = (self.camera.peek().zoom - out.zoom).abs() < 0.02 && out.zoom < 0.98;
                self.camera.set(if there { self.home_camera(self.page.now()) } else { out });
            }
            Action::overview => {
                let on = !self.overview.now();
                self.customise(false);
                self.drawer.set(None);
                self.overview.set(on);
            }
            Action::drawer => {
                let at = step.page.max(0.0) as usize;
                let drawers: Vec<usize> = self.layout.peek().pages.iter().enumerate().filter(|p| p.1.drawer).map(|p| p.0).collect();
                match drawers.iter().find(|d| **d == at).or(drawers.first()) {
                    None => music.say(Notice::noDrawer, &[]),
                    Some(at) => {
                        let open = self.drawer.now() == Some(*at);
                        self.drawer.set((!open).then_some(*at));
                    }
                }
            }
            Action::nextWidget => self.step_widget(1),
            Action::previousWidget => self.step_widget(-1),
            Action::zoomIn | Action::zoomOut => {
                if self.endless() {
                    self.zoom(if step.action == Action::zoomIn { 1.25 } else { 0.8 }, screen.w / 2.0, screen.h / 2.0);
                }
            }
            Action::tiling => {
                let at = self.open_page();
                let kinds = TileKind::ALL;
                self.edit("", |layout| {
                    let tile = &mut layout.pages[at].tile;
                    tile.kind = kinds[(tile.kind as usize + 1) % kinds.len()];
                });
                music.tell(self.layout.peek().pages[at].tile.kind.name().into());
            }
            Action::rice => self.use_rice(&step.name),
            Action::scheme => self.use_scheme(&step.name),
            Action::paint => self.paint_from(true, false),
            Action::moves => self.use_moves(&step.name),
            Action::theme => self.wear(&step.name),
            Action::desktop => {
                let next = DESKTOPS[(DESKTOPS.iter().position(|d| d.like == step.name || d.id == step.name)).unwrap_or(0)].id;
                self.use_desktop(if step.name.is_empty() { next } else { &step.name });
            }
            Action::setup => self.use_setup(&home::setup(&step.name), &step.name),
            Action::widget => {
                let name = step.target.clone().unwrap_or_default();
                let found = self.layout.peek().pages.iter().flat_map(|p| &p.widgets).find(|w| w.label() == name).map(|w| w.id.0);
                match found {
                    None => music.say(Notice::noWidget, &[("name", &name)]),
                    Some(id) => self.called.with_mut(|all| if !all.remove(&id) { _ = all.insert(id) }),
                }
            }
            Action::undo => self.undo(),
            Action::wait => {}
            Action::mood => {
                let found = self.base.peek().moods.iter().position(|m| m.name == step.name).map(|at| (at, self.base.peek().moods[at].clone()));
                match found {
                    None => music.say(Notice::noMood, &[("name", &step.name)]),
                    Some((_, mood)) if mood.when == While::called => self.moods.with_mut(|all| if !all.remove(&mood.name) { _ = all.insert(mood.name) }),
                    // One that waits for something is switched off and on as a whole.
                    Some((at, mood)) => self.edit("", |layout| layout.moods[at].on = !mood.on),
                }
            }
            Action::launcher => self.launching.toggle(),
            Action::lock => self.lock(),
            Action::menu => {
                let name = self.layout.peek().menus.iter().find(|m| m.name == step.name || step.name.is_empty()).map(|m| m.name.clone());
                match name {
                    None => music.say(Notice::noMenu, &[]),
                    Some(name) => {
                        let open = self.own_menu.peek().as_ref().is_some_and(|m| m.0 == name);
                        self.menu.set(None);
                        self.own_menu.set((!open).then(|| (name, self.mouse.now())));
                    }
                }
            }
            Action::mode => {
                let name = step.name.trim().to_string();
                if !name.is_empty() && !self.layout.peek().keys.iter().any(|k| k.mode.trim() == name) { return music.say(Notice::noMode, &[("name", &name)]) }
                let same = *self.mode.peek() == name;
                self.mode.set(if same { String::new() } else { name });
            }
            Action::sound => self.page_order(json!({ "sound": "asked", "name": step.name })),
            Action::wallpaper => self.wallpaper(),
            Action::message => music.tell(step.name.clone()),
            Action::customise => self.customise(!self.arranging.now()),
            Action::fullscreen => {
                self.fullscreen.toggle();
                window().set_fullscreen(self.fullscreen.now());
            }
            Action::onTop => {
                let on = !self.base.peek().window.onTop;
                self.set("window.onTop", if on { "on" } else { "off" });
            }
            Action::set => {
                let mut problems = vec![];
                self.edit("", |layout| problems = setting::apply(&step.name, layout));
                self.complain(&problems);
            }
            Action::swap => {
                let mut wrong = None;
                self.edit("", |layout| wrong = setting::swap(layout, &step.name).err());
                if let Some(why) = wrong { music.say(Notice::badSwap, &[("why", &why)]) }
            }
            Action::picture => self.next_picture(),
            Action::run => if !crate::command::start(&step.name) { music.say(Notice::askFirst, &[("command", &step.name)]) },
            Action::minimise => window().window.set_minimized(true),
            Action::close => {
                self.save_now();
                crate::remember_window();
                window().close();
            }
        }
    }
    /// Goes to a page with this kind of widget on it, unless one can be seen already.
    fn show_kind(self, kind: WidgetKind) {
        let layout = self.layout.peek();
        let has = |p: &Page| p.widgets.iter().any(|w| w.kind == kind);
        if layout.pages.iter().flat_map(|p| &p.widgets).any(|w| w.kind == kind && w.everywhere()) || layout.pages.get(self.open_page()).is_some_and(has) {
            return;
        }
        if let Some(at) = layout.pages.iter().position(has) {
            self.go(at);
        }
    }
    pub fn touched(self, touch: Touch, widget: Option<u64>) {
        let layout = self.layout.peek();
        let binds = match widget {
            Some(id) => layout.widget(id).map(|w| &w.binds),
            None => Some(&layout.binds),
        };
        let steps: Vec<Step> = binds.into_iter().flatten().filter(|b| b.touch == touch).flat_map(|b| b.steps.clone()).collect();
        drop(layout);
        if !self.arranging.now() {
            self.run(&steps);
        }
    }
    pub fn typed(mut self, keys: &str) {
        let (before, mode) = (self.chord.peek().clone(), self.mode.peek().clone());
        let pressed = if before.is_empty() { keys.to_string() } else { format!("{before} {keys}") };
        let layout = self.layout.peek();
        let own = || layout.keys.iter().filter(|k| k.mode.trim() == mode || k.everywhere && before.is_empty());
        let steps: Vec<Step> = own().filter(|k| presses(&k.keys) == pressed).flat_map(|k| k.steps.clone()).collect();
        let waits = steps.is_empty() && own().any(|k| presses(&k.keys).starts_with(&format!("{pressed} ")));
        drop(layout);
        *self.chords.write() += 1;
        if waits {
            self.chord.set(pressed);
            let mine = self.chords.now();
            spawn_forever(async move {
                sleep(Duration::from_secs(5)).await;
                if self.chords.now() == mine { self.chord.set(String::new()) }
            });
            return;
        }
        if !before.is_empty() { self.chord.set(String::new()) }
        self.run(&steps);
    }
    /// The keys that do something right now, and how the user calls that. After the first keys of a longer shortcut: what can come next.
    pub fn next_keys(self) -> Vec<(String, String)> {
        let (layout, before, mode) = (self.layout.read(), self.chord.read(), self.mode.read());
        let start = if before.is_empty() { String::new() } else { format!("{before} ") };
        let mut out: Vec<(String, String)> = vec![];
        for key in layout.keys.iter().filter(|k| k.mode.trim() == *mode && !k.keys.trim().is_empty()) {
            let presses = presses(&key.keys);
            let Some(rest) = presses.strip_prefix(&start) else { continue };
            let next = rest.split(' ').next().unwrap_or_default();
            let says = if rest != next { "…".into() } else if key.says.is_empty() { key.steps.iter().map(|s| if s.name.is_empty() { s.action.name().to_string() } else { format!("{}: {}", s.action.name(), s.name) }).collect::<Vec<_>>().join(", ") } else { key.says.clone() };
            if !next.is_empty() && !out.iter().any(|o| o.0 == next) { out.push((next.into(), says)) }
        }
        out
    }

    // MARK: Things on top of everything

    /// Escape closes whatever is in front. False when nothing was.
    pub fn close_front(mut self) -> bool {
        if self.locked.now() {
            self.unlock();
        } else if self.launching.now() {
            self.launching.set(false);
        } else if self.own_menu.peek().is_some() {
            self.own_menu.set(None);
        } else if !self.chord.peek().is_empty() || !self.mode.peek().is_empty() {
            self.chord.set(String::new());
            self.mode.set(String::new());
        } else {
            return false;
        }
        true
    }
    pub fn lock(mut self) {
        if self.locked.now() {
            return;
        }
        self.customise(false);
        self.launching.set(false);
        self.own_menu.set(None);
        self.locked.set(true);
        self.sound(Heard::locks);
        if self.layout.peek().lock.full && !self.fullscreen.now() { window().set_fullscreen(true) }
    }
    pub fn unlock(mut self) {
        self.awake.set(Instant::now());
        if !self.locked.now() {
            return;
        }
        self.locked.set(false);
        self.sound(Heard::unlocks);
        if !self.fullscreen.now() { window().set_fullscreen(false) }
    }
    /// Locks by itself after a while without anybody. Asked again and again.
    pub fn rest(self) {
        let lock = &self.layout.peek().lock;
        let playing = self.music.state.now() == crate::player::State::Playing;
        if lock.after > 0.0 && !self.locked.now() && !self.arranging.now() && (lock.playing || !playing) && self.awake.now().elapsed().as_secs_f64() > lock.after * 60.0 {
            self.lock();
        }
    }
    pub fn sound(self, when: Heard) {
        self.page_order(json!({ "sound": when.id() }));
    }
    pub fn pop(mut self, what: Popup) {
        let popups = self.layout.peek().popups.clone();
        let wanted = match what { Popup::Volume => popups.volume, Popup::Song => popups.song, Popup::Page => popups.page, Popup::Look => popups.look };
        if !wanted || self.booting.now() > 0 {
            return;
        }
        self.popup.set(Some(what));
        *self.popups.write() += 1;
        let mine = self.popups.now();
        spawn_forever(async move {
            sleep(Duration::from_secs_f64(popups.seconds.clamp(0.1, 60.0))).await;
            if self.popups.now() == mine { self.popup.set(None) }
        });
    }
    /// The background's picture, or else the song's cover, on the computer's own desktop.
    fn wallpaper(self) {
        const ASKED: &str = "insomniac: change the wallpaper";
        if !crate::command::allowed(ASKED) {
            return crate::command::ask_for(ASKED.into(), "Change your wallpaper?", "insomniac wants to put its background picture, or the cover of the song, on your desktop. Your old wallpaper can only be put back by you.".into(), move || self.wallpaper());
        }
        let file = self.layout.peek().back.file.clone().filter(|f| self.layout.peek().back.kind == BackKind::file && !home::is_video(f));
        let thumb = self.music.track().map(|t| t.thumb).filter(|t| !t.is_empty());
        spawn_forever(async move {
            let bytes = match (file, thumb) {
                (Some(file), _) => std::fs::read(home::HOME.join("files").join(file)).ok(),
                (None, Some(address)) => crate::search::picture(address).await,
                _ => None,
            };
            let done = bytes.is_some_and(|b| crate::export::wallpaper(&b));
            self.music.say(if done { Notice::wallpaperSet } else { Notice::noWallpaper }, &[]);
        });
    }
    pub fn happened(mut self, moment: Moment) {
        let (hour, minute) = crate::ui::widgets::time_now();
        let song = self.music.queue.peek().current().map(|e| format!("{} {}", e.track.title, e.track.artist).to_lowercase()).unwrap_or_default();
        let is_now = |r: &Rule| (r.when != Moment::clock || (r.hour as u32, r.minute as u32) == (hour, minute)) && (r.about.trim().is_empty() || song.contains(&r.about.trim().to_lowercase()));
        let steps: Vec<Step> = self.layout.peek().rules.iter().filter(|r| r.on && r.when == moment && is_now(r)).flat_map(|r| r.steps.clone()).collect();
        if steps.is_empty() {
            return;
        }
        // A rule that plays the next song when a song starts would never end.
        self.rules.with_mut(|past| {
            past.retain(|t| t.elapsed() < Duration::from_secs(10));
            past.push(Instant::now());
        });
        if self.rules.peek().len() > 8 {
            self.rules.write().clear();
            self.edit("", |layout| layout.rules.iter_mut().filter(|r| r.when == moment).for_each(|r| r.on = false));
            return self.music.say(Notice::ruleLoop, &[]);
        }
        self.run(&steps);
    }

    /// Orders from the command line: `insomniac next`, `insomniac play "a song"`, `insomniac set "theme.radius = 4"`.
    pub async fn ordered(self, words: Vec<String>) -> String {
        let rest = words.get(1..).unwrap_or_default().join(" ");
        match words.first().map(String::as_str).unwrap_or_default() {
            "show" => {
                window().window.set_minimized(false);
                window().window.set_focus();
            }
            #[cfg(debug_assertions)]
            "rehearse" => self.music.rehearse(rest == "guess"),
            "status" => return self.music.status().to_string(),
            "play" | "search" if !rest.is_empty() => {
                self.music.search(rest).await;
                if words[0] == "play" {
                    self.music.play_first();
                }
            }
            "set" => {
                let mut problems = vec![];
                self.edit("", |layout| problems = setting::apply(&rest, layout));
                return problems.iter().map(|p| p.text.clone() + "\n").collect();
            }
            "load" => self.use_setup(std::path::Path::new(&rest), &rest),
            "start" => self.fill(),
            "pick" => {
                let found = self.layout.peek().pages.iter().flat_map(|p| &p.widgets).find(|w| w.label() == rest).map(|w| w.id.0);
                self.customise(true);
                found.into_iter().for_each(|id| self.pick(id));
            }
            "tab" => {
                self.customise(true);
                let mut tab = self.tab;
                crate::ui::panel::TABS.iter().filter(|t| t.1 == rest).for_each(|t| tab.set(t.0));
            }
            word => match Action::from_id(word) {
                Some(action) => {
                    let number = rest.parse().ok();
                    self.act(&Step { page: number.unwrap_or(1.0) - 1.0, amount: number.unwrap_or(15.0), target: Some(rest.clone()), name: rest, action });
                }
                None => return format!("there is no order called {word}"),
            },
        }
        String::new()
    }
}

/// "Ctrl+K s" is two presses, one after the other.
pub fn presses(keys: &str) -> String {
    let mut keys = keys.trim().to_string();
    while keys.contains(" +") || keys.contains("+ ") { keys = keys.replace(" +", "+").replace("+ ", "+") }
    keys.split_whitespace().map(tidy_keys).collect::<Vec<_>>().join(" ")
}
/// "Shift + CTRL + k" and "ctrl+shift+k" are the same keys.
pub fn tidy_keys(keys: &str) -> String {
    let lower = keys.to_lowercase();
    let mut parts: Vec<&str> = lower.split('+').map(str::trim).filter(|p| !p.is_empty()).map(|p| match p { "control" => "ctrl", "super" | "win" => "meta", "esc" => "escape", p => p }).collect();
    let rank = |p: &str| ["ctrl", "alt", "shift", "meta"].iter().position(|m| *m == p).unwrap_or(4);
    parts.sort_by_key(|p| rank(p));
    parts.join("+")
}
#[test]
fn keys_can_be_written_any_way() {
    assert_eq!(tidy_keys(" Shift + CTRL+k"), "ctrl+shift+k");
    assert_eq!(tidy_keys("Super+Esc"), "meta+escape");
    assert_eq!(presses(" Shift + CTRL+k  S "), "ctrl+shift+k s");
}
