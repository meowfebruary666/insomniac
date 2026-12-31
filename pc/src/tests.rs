use crate::desk::*;
use crate::model::*;
use crate::setting::{self, Change, Color, Value, entries};

const SCREEN: Size = Size { w: 1180.0, h: 720.0 };

/// A setup with at least one of everything.
fn full() -> Layout {
    let mut layout = Layout { pages: starter(SCREEN), ..Layout::first() };
    DESKTOPS[2].apply(&mut layout, SCREEN);
    layout.theme.shadow = Some(Color::hex(0x112233, 0.5));
    layout.chrome.words.insert("welcome".into(), "hi # \"there\"\n".into());
    layout.rules.push(Rule { steps: vec![Step { name: "a = b # c".into(), ..Step::new(Action::theme) }], ..Rule::default() });
    layout.pages[1].back = Some(Backdrop { angle: 12.345, ..Backdrop::default() });
    layout.binds.push(Bind { steps: vec![Step::new(Action::widget)], ..Bind::default() });
    layout.animations.push(Animation { poses: vec![Pose::default(), Pose { at: 50.0, turn: 4.5, css: "color: red".into(), ..Pose::default() }], ..Animation::default() });
    layout.motion.widgets.push(Play { when: Cue::song, seconds: Some(2.0), ..Play::default() });
    layout.links.push(Link { setting: "theme.radius".into(), among: "1 | 2".into(), ..Link::default() });
    layout.moods.push(Mood { changes: vec![Tweak { setting: "theme.titleFont".into(), becomes: "\"a # b\"".into() }], ..Mood::default() });
    layout.menus.push(OwnMenu { shape: MenuShape::ring, items: vec![MenuItem { steps: vec![Step::new(Action::lock)], ..MenuItem::default() }], ..OwnMenu::default() });
    layout.sounds.list.push(Sound { tone: Tone::bell, ..Sound::default() });
    layout.exports.push(Export { kind: ExportKind::kitty, command: "echo \"hi\"".into(), ..Export::default() });
    layout.symbols.swaps.push(Rename { name: "play".into(), to: "▶".into() });
    (layout.boot.show, layout.boot.back) = (BootShow::log, Some(Backdrop::default()));
    layout.lock.back = Some(Backdrop { kind: BackKind::scene, ..Backdrop::default() });
    layout.keys.push(Key { keys: "ctrl+x s".into(), mode: "songs".into(), says: "like it".into(), ..Key::default() });
    layout.chrome.plusSteps.push(Step::new(Action::rice));
    layout.chrome.menuItems.push(MenuItem { steps: vec![Step::new(Action::paint)], ..MenuItem::default() });
    layout.chrome.renames.push(Rename { name: "customise".into(), to: "\"mine\"".into() });
    layout.chrome.tabs.insert("rules".into(), TabLook { hidden: true, place: Some(2.0), ..TabLook::default() });
    layout.chrome.editor.fill = Some(Color::hex(0x334455, 0.5));
    let widget = &mut layout.pages[0].widgets[0];
    widget.look.animate.push(Play::default());
    widget.options.lines.push(Play { when: Cue::line, ..Play::default() });
    widget.binds.push(Bind { touch: Touch::hold, steps: vec![Step::default()], extra: false });
    widget.options.buttons.insert("play".into(), ButtonLook { symbol: Some("🐈".into()), ..ButtonLook::default() });
    widget.options.texts.insert("on".into(), TextLook { glow: Some(Color::hex(0xff0000, 1.0)), ..TextLook::default() });
    widget.options.modules.push(Module { steps: vec![Step::new(Action::next)], ..Module::default() });
    layout
}

#[test]
fn every_setting_can_be_written_and_read() {
    // Colours are written in 256 steps, so it starts from what has been written once.
    let mut layout = full();
    setting::apply(&full().text(true), &mut layout);
    let all = entries(&layout);
    assert!(all.len() > 900, "{}", all.len());
    for entry in &all {
        let mut copy = layout.clone();
        setting::change(&mut copy, &entry.path(), &Change::Set(&entry.value.write())).unwrap_or_else(|why| panic!("{}: {why}", entry.path()));
        assert!(copy == layout, "{}", entry.path());
    }
}
#[test]
fn the_text_rebuilds_the_setup() {
    for layout in [full(), Layout::first(), Layout::default()] {
        for all in [false, true] {
            let text = layout.text(all);
            let mut copy = Layout::default();
            assert_eq!(setting::apply(&text, &mut copy), [], "{text}");
            assert_eq!(copy.text(true), layout.text(true));
        }
    }
    assert!(Layout::first().text(false).lines().count() < 100);
}
#[test]
fn old_names_and_symbols_still_work() {
    let mut layout = Layout::default();
    assert_eq!(setting::apply("[chrome]\neditorFill = #112233\nmessageCorners = 4\n[desk]\nmapFill = #445566", &mut layout), []);
    assert_eq!((layout.chrome.editor.fill.unwrap().solid(), layout.chrome.message.corners, layout.chrome.map.fill.unwrap().solid()), ("#112233".into(), Some(4.0), "#445566".into()));
    let symbols = Action::ALL.iter().map(|a| a.icon()).chain(WidgetKind::ALL.iter().map(|k| k.icon())).chain(crate::anim::SETS.iter().map(|s| s.1)).chain(crate::ui::panel::TABS.iter().map(|t| t.2));
    for symbol in symbols {
        assert!(crate::ui::parts::icon(symbol).is_some(), "{symbol}");
    }
}
#[test]
fn snippets_from_a_phone_work_and_mistakes_are_explained() {
    let mut layout = full();
    let before = layout.clone();
    let problems = setting::apply(
        "# from a friend\n[theme]\nborder = #ff000080 # red\nradius = lots\nstatusBar = on\nmaterial = wood\n[desk]\nflow = canvas\nnonsense\n[pages.1.widgets.1]\nlook.radius = 4\nlook.radius = same\n[theme]\nborder2 = same",
        &mut layout,
    );
    assert_eq!(problems.iter().map(|p| p.line).collect::<Vec<_>>(), [4, 5, 6, 9]);
    assert!(problems[2].text.contains("regular, clear"), "{}", problems[2].text);
    assert_eq!(layout.theme.border.unwrap().to_string(), "#ff000080");
    assert_eq!((layout.desk.flow, layout.theme.border2, layout.pages[0].widgets[0].look.radius), (Flow::canvas, None, None));
    assert_eq!(layout.pages.len(), before.pages.len());
}
#[test]
fn lists_can_grow_shrink_and_move() {
    let mut layout = full();
    let count = layout.keys.len();
    let mut go = |path: &str, change: Change| setting::change(&mut layout, path, &change).unwrap();
    go("keys", Change::Add);
    go(&format!("keys.{}.keys", count + 1), Change::Set("ctrl+q"));
    go(&format!("keys.{}.steps", count + 1), Change::Add);
    go(&format!("keys.{}", count + 1), Change::Move(-(count as isize)));
    go("keys.2", Change::Remove);
    go("pages.1.back", Change::Add);
    go("pages.2.back", Change::Remove);
    assert_eq!((layout.keys.len(), layout.keys[0].keys.as_str(), layout.keys[0].steps.len()), (count, "ctrl+q", 1));
    assert!(layout.pages[0].back.is_some() && layout.pages[1].back.is_none());
    assert!(setting::change(&mut layout, "keys.99", &Change::Remove).is_err());
}
#[test]
fn tiles_never_overlap_or_leave_the_window() {
    let page = &starter(SCREEN)[0];
    let widgets: Vec<&Widget> = page.widgets.iter().collect();
    for kind in TileKind::ALL.iter().copied().filter(|k| *k != TileKind::free) {
        for count in 1..=widgets.len() {
            for (beside, flip, masters) in [(false, false, 1.0), (true, true, 1.0), (true, false, 3.0)] {
                let tile = Tile { kind, beside, flipX: flip, flipY: flip, masters, ..Tile::default() };
                let area = area(&tile, SCREEN, &[(Edge::left, Rect::new(8.0, 8.0, 100.0, 700.0))]);
                assert_eq!(area.x, 120.0);
                let rects = crate::desk::tile(&widgets[..count], &tile, area);
                assert_eq!(rects.len(), count);
                for (at, a) in rects.iter().enumerate() {
                    assert!(a.w >= 1.0 && a.h >= 1.0 && a.bottom() <= area.bottom() + 0.5, "{kind:?} {a:?}");
                    assert!(kind == TileKind::strip || a.right() <= area.right() + 0.5, "{kind:?} {a:?}");
                    for b in &rects[at + 1..] {
                        let apart = a.right() <= b.x + 0.5 || b.right() <= a.x + 0.5 || a.bottom() <= b.y + 0.5 || b.bottom() <= a.y + 0.5;
                        assert!(apart || matches!(kind, TileKind::single | TileKind::tabs) && a == b || kind == TileKind::deck, "{kind:?} {a:?} {b:?}");
                    }
                }
            }
        }
    }
}
#[test]
fn the_starter_fits_small_and_big_windows() {
    for (w, h) in [(760.0, 520.0), (1180.0, 720.0), (2560.0, 1400.0)] {
        let canvas = Size { w, h };
        for page in starter(canvas) {
            let rects: Vec<Rect> = page.widgets.iter().map(|w| w.rect(canvas, false)).collect();
            for (at, a) in rects.iter().enumerate() {
                assert!(a.x >= 0.0 && a.y >= 0.0 && a.right() <= w && a.bottom() <= h, "{w} {a:?}");
                for b in &rects[at + 1..] {
                    assert!(a.right() <= b.x + 1.0 || b.right() <= a.x + 1.0 || a.bottom() <= b.y + 1.0 || b.bottom() <= a.y + 1.0, "{w}x{h} {} {a:?} {b:?}", page.name);
                }
            }
        }
    }
}
#[test]
fn desktops_leave_what_you_made_alone() {
    let mut layout = Layout { pages: starter(SCREEN), ..Layout::first() };
    layout.theme.text = Color::hex(0x123456, 1.0);
    let before = layout.clone();
    for desktop in DESKTOPS.iter().chain(&DESKTOPS) {
        desktop.apply(&mut layout, SCREEN);
        assert_eq!(layout.theme.text, before.theme.text);
        for (page, old) in layout.pages.iter().zip(&before.pages) {
            assert_eq!(page.widgets.iter().filter(|w| !w.extra).count(), old.widgets.len());
        }
    }
    DESKTOPS[0].apply(&mut layout, SCREEN);
    assert_eq!((layout.pages.len(), layout.keys.len(), layout.binds.len(), layout.chrome.plus), (2, before.keys.len(), 0, true));
}
#[test]
fn panels_share_the_sides() {
    let panel = |edge, height| Widget { edge, height: Some(height), edgeGap: 10.0, ..Widget::new(WidgetKind::panel) };
    let all = [panel(Edge::left, 60.0), panel(Edge::top, 40.0), panel(Edge::top, 30.0), panel(Edge::bottom, 50.0)];
    let rects = panel_rects(&all.iter().collect::<Vec<_>>(), SCREEN);
    assert_eq!((rects[1].y, rects[2].y, rects[3].y), (10.0, 60.0, 660.0));
    assert_eq!((rects[0].y, rects[0].bottom()), (100.0, 650.0));
}
#[test]
fn the_camera_holds_what_the_mouse_is_on() {
    let camera = Camera { x: 100.0, y: 50.0, zoom: 1.0 };
    let before = camera.on_canvas(300.0, 200.0, SCREEN);
    let after = camera.zoomed(2.5, 300.0, 200.0, SCREEN).on_canvas(300.0, 200.0, SCREEN);
    assert!((before.0 - after.0).abs() < 1e-9 && (before.1 - after.1).abs() < 1e-9);
}
#[test]
fn colours_and_symbols() {
    assert_eq!(Color::hex(0xffffff, 1.0).ink(), Color::hex(0x141315, 1.0));
    assert_eq!(Value::Color(None).write(), "same");
    let known: Vec<&str> = include_str!("../assets/icons.txt").lines().filter_map(|l| l.split_once('\t').map(|l| l.0)).collect();
    for icon in Action::ALL.iter().map(|a| a.icon()).chain(WidgetKind::ALL.iter().map(|k| k.icon())).chain(WidgetKind::ALL.iter().flat_map(|k| k.pieces()).map(|p| p.symbol)).chain(DESKTOPS.iter().map(|d| d.icon)).chain(Library::ALL.iter().map(|l| l.icon())) {
        assert!(known.contains(&icon), "no symbol called {icon}");
    }
}
#[test]
fn messages_can_be_reworded() {
    use crate::notice::Notice;
    let own = [("skipping".to_string(), "nope: {song} ({why}) {what}".to_string())].into();
    assert_eq!(Notice::skipping.text(&own, &[("song", "{why}"), ("why", "x")]), "nope: {why} (x) {what}");
    assert_eq!(Notice::added.text(&own, &[("song", "A")]), "A added to up next");
}
#[test]
fn widgets_make_room_for_bars_and_stay_where_they_are_dropped() {
    let room = room(SCREEN, &[(Edge::top, Rect::new(10.0, 10.0, SCREEN.w - 20.0, 40.0)), (Edge::left, Rect::new(0.0, 0.0, 60.0, SCREEN.h))]);
    assert_eq!((room.x, room.y), (60.0, 50.0));
    let mut widget = Widget::new(WidgetKind::text);
    for spot in [Rect::new(60.0, 50.0, 240.0, 120.0), Rect::new(301.0, 222.0, 333.0, 144.0)] {
        widget.set_in(spot, room);
        let now = widget.rect_in(room, false);
        assert!((now.x - spot.x).abs() < 1.0 && (now.y - spot.y).abs() < 1.0 && (now.w - spot.w).abs() < 1.0, "{now:?}");
    }
    widget.set_in(Rect::new(0.0, 0.0, 240.0, 120.0), room);
    assert!(widget.rect_in(room, false).x >= 60.0);
}
