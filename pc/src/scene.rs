//! Drawn backgrounds. Every line comes from three colours and a number, so any scheme fits and each number is another place.
use crate::model::{Backdrop, Scene};
use crate::setting::Color;
use std::fmt::Write as _;

/// The same number always draws the same place.
struct Dice(u64);
impl Dice {
    fn part(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        ((self.0 >> 33) as f64) / (1u64 << 31) as f64
    }
    fn from(&mut self, low: f64, high: f64) -> f64 {
        low + self.part() * (high - low)
    }
    fn whole(&mut self, low: i32, high: i32) -> i32 {
        self.from(low as f64, high as f64 + 0.999) as i32
    }
    fn is(&mut self, chance: f64) -> bool {
        self.part() < chance
    }
}
fn mix(a: Color, b: Color, part: f64) -> Color {
    let one = |a: f64, b: f64| a + (b - a) * part;
    Color::new(one(a.r, b.r), one(a.g, b.g), one(a.b, b.b), 1.0)
}
const BLACK: Color = Color::hex(0x000000, 1.0);
const WHITE: Color = Color::hex(0xffffff, 1.0);

pub fn draw(back: &Backdrop) -> String {
    let dice = &mut Dice(back.seed.abs() as u64 * 7919 + 17);
    // The first few throws of neighbouring numbers look alike.
    for _ in 0..8 {
        dice.part();
    }
    let (a, b, c) = (back.color, back.color2, back.color3);
    let inside = match back.scene {
        Scene::blocks => blocks(dice, a, b, c, back.lights),
        Scene::stairwell => stairwell(dice, a, b, c),
        Scene::carpet => carpet(dice, a, b, c),
        Scene::space => space(dice, a, b, c),
        Scene::poster => poster(dice, a, b, c),
        Scene::kitchen => kitchen(dice, a, b, c, back.lights),
        Scene::busStop => bus_stop(dice, a, b, c),
        Scene::courtyard => courtyard(dice, a, b, c, back.lights),
    };
    format!("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 1600 900' preserveAspectRatio='xMidYMax slice' width='100%' height='100%'>{inside}</svg>")
}

/// Panel blocks on a winter evening, with somebody still awake.
fn blocks(dice: &mut Dice, a: Color, b: Color, c: Color, lights: f64) -> String {
    let mut out = format!("<defs><linearGradient id='sky' x2='0' y2='1'><stop offset='0' stop-color='{a}'/><stop offset='.8' stop-color='{b}'/></linearGradient><radialGradient id='glow'><stop offset='0' stop-color='{c}' stop-opacity='.75'/><stop offset='.25' stop-color='{c}' stop-opacity='.22'/><stop offset='1' stop-color='{c}' stop-opacity='0'/></radialGradient></defs><rect width='1600' height='900' fill='url(#sky)'/>");
    let (cold, warm) = (mix(c, Color::hex(0x9fd0ff, 1.0), 0.7), mix(c, Color::hex(0xff8a3c, 1.0), 0.45));
    for layer in 0..3 {
        let near = layer as f64 / 2.0;
        let cell = [15.0, 24.0, 38.0][layer];
        let ground = [700.0, 770.0, 850.0][layer];
        let wall = mix(mix(a, b, 0.72 - near * 0.42), BLACK, near * 0.28);
        let (seam, glass, balcony) = (mix(wall, BLACK, 0.22), mix(wall, BLACK, 0.42), mix(wall, WHITE, 0.07));
        let mut x = dice.from(-160.0, -20.0);
        while x < 1620.0 {
            // Five floors without a lift, nine with one, or a tower.
            let (floors, columns) = match dice.whole(0, 5) { 0 => (5, dice.whole(12, 18)), 1 | 2 => (9, dice.whole(9, 15)), 3 => (12, dice.whole(5, 7)), 4 => (16, dice.whole(4, 6)), _ => (9, dice.whole(4, 6)) };
            let floors = if layer == 2 { floors.min(12) } else { floors };
            let (w, h) = (columns as f64 * cell, floors as f64 * cell * 1.12);
            let y = ground - h;
            let shade = mix(wall, if dice.is(0.5) { WHITE } else { BLACK }, dice.from(0.0, 0.05));
            _ = write!(out, "<path d='M{x:.0} {:.0}h{w:.0}V900H{x:.0}z' fill='{shade}'/><path d='M{:.0} {:.0}h{w:.0}v{:.0}h-{w:.0}z' fill='{seam}'/>", y, x, y - cell * 0.22, cell * 0.22);
            // The lift's little house, and an aerial nobody took down.
            if floors > 5 {
                let at = x + w * dice.from(0.2, 0.7);
                _ = write!(out, "<path d='M{at:.0} {:.0}h{:.0}v{:.0}h-{0:.0}z' fill='{seam}' transform='translate(0 0)'/>", y - cell * 0.9, cell * 1.6, cell * 0.8);
                let mast = at + cell * 0.4;
                _ = write!(out, "<path d='M{mast:.0} {:.0}v-{:.0}m-{:.0} {:.0}h{:.0}m-{:.0} {:.0}h{:.0}' stroke='{seam}' stroke-width='{:.1}' fill='none'/>", y - cell * 0.9, cell * 1.5, cell * 0.4, cell * 0.2, cell * 0.8, cell * 0.65, cell * 0.3, cell * 0.5, 0.8 + near);
            }
            let (mut seams, mut dark, mut rails) = (String::new(), String::new(), String::new());
            let mut lit: [String; 7] = Default::default();
            for floor in 1..floors {
                _ = write!(seams, "M{x:.0} {:.1}h{w:.0}", y + floor as f64 * cell * 1.12);
            }
            for column in 1..columns {
                _ = write!(seams, "M{:.1} {y:.0}v{h:.0}", x + column as f64 * cell);
            }
            let stairs = dice.whole(1, 3);
            for column in 0..columns {
                let stair = column % 5 == stairs;
                let hanging = !stair && (column + stairs) % 3 == 0;
                for floor in 0..floors {
                    let (left, top) = (x + column as f64 * cell, y + floor as f64 * cell * 1.12);
                    let (ww, wh) = if stair { (cell * 0.3, cell * 0.5) } else { (cell * 0.56, cell * 0.54) };
                    // Stairs have their windows between the floors.
                    let window = format!("M{:.1} {:.1}h{ww:.1}v{wh:.1}h-{ww:.1}z", left + (cell - ww) / 2.0, top + cell * if stair { 0.62 } else { 0.26 });
                    if stair && floor + 1 == floors {
                        continue;
                    }
                    if dice.is(if stair { lights * 1.3 } else { lights }) {
                        let kind = if stair { 1 } else { match dice.whole(0, 19) { 0..=8 => 0, 9..=13 => 1, 14 | 15 => 2, 16 => 3, 17 => 4, 18 => 5, _ => 6 } };
                        lit[kind] += &window;
                    } else {
                        dark += &window;
                    }
                    if hanging {
                        _ = write!(rails, "M{:.1} {:.1}h{:.1}v{:.1}h-{2:.1}z", left + cell * 0.08, top + cell * 0.62, cell * 0.84, cell * 0.4);
                    }
                }
            }
            _ = write!(out, "<path d='{seams}' stroke='{seam}' stroke-width='{:.1}' fill='none'/><path d='{dark}' fill='{glass}'/>", 0.5 + near * 0.8);
            for (kind, path) in lit.iter().enumerate().filter(|l| !l.1.is_empty()) {
                let (color, class) = match kind { 0 => (c, ""), 1 => (warm, ""), 2 => (cold, "tv"), 3 => (c, "lamp"), 4 => (warm, "lamp late"), 5 => (c, "lamp early"), _ => (mix(c, WHITE, 0.5), "") };
                _ = write!(out, "<path d='{path}' fill='{color}' class='{class}' opacity='{:.2}'/>", 0.62 + near * 0.33);
            }
            _ = write!(out, "<path d='{rails}' fill='{balcony}'/>");
            x += w + cell * dice.from(0.6, 5.0);
        }
        // Air between the rows.
        _ = write!(out, "<rect y='{:.0}' width='1600' height='420' fill='{b}' opacity='{:.2}'/>", ground - 300.0, 0.16 - near * 0.12);
    }
    let snow = mix(mix(b, WHITE, 0.3), a, 0.35);
    _ = write!(out, "<path d='M0 842q260-26 620-8t980-14v80H0z' fill='{snow}'/><path d='M0 868q420-22 860-4t740-10v46H0z' fill='{}'/>", mix(snow, a, 0.3));
    let dark = mix(a, BLACK, 0.45);
    let trees: Vec<f64> = (0..5).map(|_| dice.from(20.0, 1580.0)).collect();
    for x in trees {
        let mut d = String::new();
        let size = dice.from(26.0, 44.0);
        branch(dice, &mut d, x, 872.0, -90.0, size, 5);
        _ = write!(out, "<path d='{d}' stroke='{dark}' stroke-width='2' fill='none' stroke-linecap='round'/>");
    }
    let first = dice.from(120.0, 320.0);
    let (mut poles, mut wires) = (String::new(), String::new());
    for n in 0..4 {
        let x = first + n as f64 * 430.0;
        _ = write!(poles, "M{x:.0} 886V640q0-18 18-18h38");
        if n < 3 { for sag in [0.0, 12.0] { _ = write!(wires, "M{x:.0} {:.0}q215 {:.0} 430 0", 648.0 + sag, 46.0 + sag) } }
        _ = write!(out, "<circle cx='{:.0}' cy='628' r='190' fill='url(#glow)'/><ellipse cx='{0:.0}' cy='876' rx='150' ry='20' fill='{c}' opacity='.16'/><rect x='{:.0}' y='620' width='26' height='6' rx='3' fill='{c}' class='{}'/>", x + 58.0, x + 45.0, if n == 2 { "lamp early" } else { "" });
    }
    _ = write!(out, "<path d='{poles}' stroke='{dark}' stroke-width='5' fill='none'/><path d='{wires}' stroke='{dark}' stroke-width='1.6' fill='none'/>");
    out
}
fn branch(dice: &mut Dice, d: &mut String, x: f64, y: f64, angle: f64, size: f64, left: u32) {
    let (to_x, to_y) = (x + angle.to_radians().cos() * size, y + angle.to_radians().sin() * size);
    _ = write!(d, "M{x:.1} {y:.1}L{to_x:.1} {to_y:.1}");
    if left > 0 {
        for side in [-1.0, 1.0] {
            let (turn, shrink) = (side * dice.from(12.0, 34.0), dice.from(0.66, 0.84));
            branch(dice, d, to_x, to_y, angle + turn, size * shrink, left - 1);
        }
    }
}

/// Whitewash above, oil paint below, and the line somebody drew between them by hand.
fn stairwell(dice: &mut Dice, a: Color, b: Color, c: Color) -> String {
    let wall = mix(c, WHITE, 0.12);
    let mut out = format!("<defs><linearGradient id='paint' x2='0' y2='1'><stop offset='0' stop-color='{}'/><stop offset='1' stop-color='{}'/></linearGradient><linearGradient id='wash' x2='1' y2='1'><stop offset='0' stop-color='{wall}'/><stop offset='1' stop-color='{}'/></linearGradient><filter id='rough'><feTurbulence baseFrequency='.012 .02' numOctaves='4' seed='{}'/><feColorMatrix values='0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  .9 0 0 0 -.34'/></filter></defs><rect width='1600' height='900' fill='url(#wash)'/>", mix(b, WHITE, 0.08), mix(b, BLACK, 0.18), mix(c, BLACK, 0.2), dice.whole(1, 90));
    // Where the plaster came off.
    for _ in 0..dice.whole(3, 6) {
        let (x, y) = (dice.from(0.0, 1600.0), dice.from(20.0, 380.0));
        let mut d = format!("M{x:.0} {y:.0}");
        for n in 0..9 {
            let angle = n as f64 / 9.0 * std::f64::consts::TAU;
            let far = dice.from(14.0, 60.0);
            _ = write!(d, "L{:.0} {:.0}", x + angle.cos() * far * 1.5, y + angle.sin() * far);
        }
        _ = write!(out, "<path d='{d}z' fill='{}' opacity='.55'/>", mix(c, BLACK, 0.3));
    }
    let edge: String = (0..=16).map(|n| format!("L{} {:.1}", n * 100, 452.0 + dice.from(-3.0, 3.0))).collect();
    _ = write!(out, "<path d='M0 452{edge}V900H0z' fill='url(#paint)'/><path d='M0 452{edge}' stroke='{}' stroke-width='9' fill='none'/>", mix(b, BLACK, 0.45));
    for _ in 0..7 {
        let (mut x, mut y) = (dice.from(0.0, 1600.0), dice.from(0.0, 500.0));
        let mut d = format!("M{x:.0} {y:.0}");
        for _ in 0..dice.whole(5, 11) {
            (x, y) = (x + dice.from(-26.0, 26.0), y + dice.from(8.0, 40.0));
            _ = write!(d, "L{x:.0} {y:.0}");
        }
        _ = write!(out, "<path d='{d}' stroke='{a}' stroke-width='1.4' fill='none' opacity='.4'/>");
    }
    // Letter boxes, one of them always open.
    let (left, metal) = (dice.from(80.0, 1000.0), mix(b, a, 0.35));
    for n in 0..12 {
        let (x, y) = (left + (n % 6) as f64 * 76.0, 492.0 + (n / 6) as f64 * 104.0);
        _ = write!(out, "<rect x='{x:.0}' y='{y:.0}' width='72' height='100' fill='{metal}' stroke='{a}' stroke-width='2'/><path d='M{:.0} {:.0}h44M{0:.0} {:.0}h44M{0:.0} {:.0}h44' stroke='{a}' stroke-width='3' opacity='.7'/><text x='{:.0}' y='{:.0}' font-family='Oswald' font-size='21' fill='{}' text-anchor='middle'>{}</text>", x + 14.0, y + 60.0, y + 70.0, y + 80.0, x + 36.0, y + 38.0, mix(c, WHITE, 0.2), 37 + n);
    }
    // The floor, tiled twice and never the same.
    let tiles: String = (0..32).flat_map(|n| (0..2).map(move |row| (n, row))).filter(|(n, row)| (n + row) % 2 == 0).map(|(n, row)| format!("M{} {}h50v40h-50z", n * 50, 820 + row * 40)).collect();
    _ = write!(out, "<rect y='820' width='1600' height='80' fill='{}'/><path d='{tiles}' fill='{}'/><rect y='814' width='1600' height='8' fill='{}'/><rect width='1600' height='900' filter='url(#rough)' opacity='.35'/>", mix(c, a, 0.35), mix(b, a, 0.55), mix(a, BLACK, 0.2));
    out
}

/// The one that hung over the sofa and kept the wall warm.
fn carpet(dice: &mut Dice, a: Color, b: Color, c: Color) -> String {
    let mut out = format!("<rect width='1600' height='900' fill='{a}'/>");
    let (deep, soft) = (mix(a, BLACK, 0.5), mix(a, c, 0.35));
    // Frames inside frames, each with its own little pattern.
    for (inset, width, color) in [(0.0, 26.0, deep), (26.0, 8.0, c), (34.0, 58.0, b), (92.0, 8.0, c), (100.0, 24.0, deep), (124.0, 5.0, soft)] {
        _ = write!(out, "<rect x='{:.1}' y='{0:.1}' width='{:.1}' height='{:.1}' fill='none' stroke='{color}' stroke-width='{width}'/>", inset + width / 2.0, 1600.0 - inset * 2.0 - width, 900.0 - inset * 2.0 - width);
    }
    let gem = |x: f64, y: f64, w: f64, h: f64| format!("M{x:.1} {:.1}L{:.1} {y:.1}L{x:.1} {:.1}L{:.1} {y:.1}z", y - h, x + w, y + h, x - w);
    let (mut edge, mut hearts) = (String::new(), String::new());
    for n in 0..27 {
        for y in [63.0, 837.0] { let x = 63.0 + n as f64 * 56.7; edge += &gem(x, y, 20.0, 20.0); hearts += &gem(x, y, 9.0, 9.0) }
    }
    for n in 1..14 {
        for x in [63.0, 1537.0] { let y = 63.0 + n as f64 * 55.3; edge += &gem(x, y, 20.0, 20.0); hearts += &gem(x, y, 9.0, 9.0) }
    }
    _ = write!(out, "<path d='{edge}' fill='{c}'/><path d='{hearts}' fill='{a}'/>");
    let steps = dice.whole(5, 8);
    let stepped = |x: f64, y: f64, w: f64, h: f64| {
        // Woven, so every slope is a staircase.
        let n = 9;
        let (dx, dy) = (w / n as f64, h / n as f64);
        let mut d = format!("M{:.1} {:.1}", x, y - h);
        for (sx, sy, flat) in [(1.0, 1.0, true), (-1.0, 1.0, false), (-1.0, -1.0, true), (1.0, -1.0, false)] {
            for _ in 0..n { d += &if flat { format!("h{:.2}v{:.2}", dx * sx, dy * sy) } else { format!("v{:.2}h{:.2}", dy * sy, dx * sx) } }
        }
        d + "z"
    };
    let colors = [deep, c, b, a, soft, deep, c, a];
    for (at, (x, scale)) in [(800.0, 1.0), (330.0, 0.56), (1270.0, 0.56)].into_iter().enumerate() {
        for ring in 0..steps {
            let part = scale * (1.0 - ring as f64 / steps as f64);
            _ = write!(out, "<path d='{}' fill='{}'/>", stepped(x, 450.0, 300.0 * part, 270.0 * part), colors[(ring as usize + at.min(1)) % colors.len()]);
        }
    }
    let (mut stars, chance) = (String::new(), dice.from(0.55, 0.95));
    for column in 0..13 {
        for row in 0..6 {
            let (x, y) = (190.0 + column as f64 * 101.6, 190.0 + row as f64 * 104.0);
            let free = [(800.0, 330.0, 300.0), (330.0, 190.0, 175.0), (1270.0, 190.0, 175.0)].iter().all(|(cx, w, h)| (x - cx).abs() / w + (y - 450.0_f64).abs() / h > 1.12);
            // Mirrored, like everything on a carpet.
            if free && ((column.min(12 - column) * 7 + row.min(5 - row) * 3) % 5) as f64 / 5.0 < chance { stars += &(gem(x, y, 7.0, 26.0) + &gem(x, y, 26.0, 7.0)) }
        }
    }
    _ = write!(out, "<path d='{stars}' fill='{c}' opacity='.8'/><defs><pattern id='knots' width='4' height='4' patternUnits='userSpaceOnUse'><path d='M0 0h4M0 2h4' stroke='#000' stroke-width='.9' opacity='.3'/><path d='M0 0v4' stroke='#fff' stroke-width='.6' opacity='.09'/></pattern></defs><rect width='1600' height='900' fill='url(#knots)'/>");
    out
}

/// The future as it was promised.
fn space(dice: &mut Dice, a: Color, b: Color, c: Color) -> String {
    let light = mix(c, WHITE, 0.7);
    let mut out = format!("<defs><linearGradient id='sky' x2='0' y2='1'><stop offset='0' stop-color='{a}'/><stop offset='1' stop-color='{b}'/></linearGradient><linearGradient id='ball' x2='1' y2='1'><stop offset='0' stop-color='{c}'/><stop offset='1' stop-color='{}'/></linearGradient></defs><rect width='1600' height='900' fill='url(#sky)'/>", mix(b, a, 0.6));
    for (size, count, class) in [(1.0, 150, ""), (1.6, 60, "tv"), (2.3, 18, "lamp")] {
        let d: String = (0..count).map(|_| format!("M{:.0} {:.0}h.01", dice.from(0.0, 1600.0), dice.from(0.0, 780.0))).collect();
        _ = write!(out, "<path d='{d}' stroke='{light}' stroke-width='{:.1}' stroke-linecap='round' class='{class}'/>", size * 1.6);
    }
    let (x, y, r) = (dice.from(980.0, 1240.0), dice.from(300.0, 420.0), dice.from(150.0, 215.0));
    _ = write!(out, "<circle cx='{x:.0}' cy='{y:.0}' r='{r:.0}' fill='url(#ball)'/>");
    for n in 1..6 {
        let up = y - r + r * 2.0 * n as f64 / 6.0 + dice.from(-8.0, 8.0);
        let half = (r * r - (up - y) * (up - y)).max(0.0).sqrt();
        _ = write!(out, "<path d='M{:.0} {up:.0}h{:.0}' stroke='{a}' stroke-width='{:.1}' opacity='.35'/>", x - half, half * 2.0, dice.from(3.0, 15.0));
    }
    for n in 0..4 {
        let far = r * (1.5 + n as f64 * 0.42);
        _ = write!(out, "<ellipse cx='{x:.0}' cy='{y:.0}' rx='{far:.0}' ry='{:.0}' fill='none' stroke='{light}' stroke-width='{}' opacity='{:.2}' transform='rotate(-18 {x:.0} {y:.0})'/>", far * 0.3, if n == 0 { 4 } else { 1 }, 0.75 - n as f64 * 0.15);
    }
    // Beep, beep.
    _ = write!(out, "<g class='sputnik'><g transform='translate({:.0} {:.0}) rotate(24)' stroke='{light}' stroke-width='2.5' fill='none'><path d='M-8 -10L-120 -46M-10 -3L-128 -14M-10 5L-128 20M-7 11L-118 52'/><circle r='17' fill='{light}' stroke='none'/><circle cx='5' cy='-5' r='6' fill='{c}' stroke='none'/></g></g>", dice.from(380.0, 620.0), dice.from(180.0, 330.0));
    let mut hills = String::from("M0 900V770");
    for n in 0..=10 { _ = write!(hills, "L{} {:.0}", n * 160, dice.from(735.0, 805.0)) }
    _ = write!(out, "<path d='{hills}V900z' fill='{}'/><path d='M0 900V850q400-60 800-22t800-24V900z' fill='{}'/>", mix(a, b, 0.35), mix(a, BLACK, 0.35));
    // A mast listening to all of it.
    let mast = dice.from(180.0, 520.0);
    _ = write!(out, "<path d='M{:.0} 846L{mast:.0} 560L{:.0} 846M{:.0} 780h66M{:.0} 710h43M{:.0} 640h22' stroke='{}' stroke-width='5' fill='none'/><path d='M{:.0} 520a62 62 0 0 0 92 78z' fill='{light}'/><circle cx='{:.0}' cy='545' r='5' fill='{c}' class='lamp'/>", mast - 46.0, mast + 46.0, mast - 33.0, mast - 21.0, mast - 11.0, mix(a, BLACK, 0.5), mast - 34.0, mast + 34.0);
    out
}

/// Flat colour, hard corners, everything leaning forward.
fn poster(dice: &mut Dice, a: Color, b: Color, c: Color) -> String {
    let mut out = format!("<rect width='1600' height='900' fill='{a}'/>");
    let (x, y) = (dice.from(980.0, 1320.0), dice.from(520.0, 760.0));
    let turn = dice.from(0.0, 20.0);
    for n in 0..18 {
        if n % 2 == 0 {
            let point = |angle: f64| ((angle + turn).to_radians().cos() * 2200.0 + x, (angle + turn).to_radians().sin() * 2200.0 + y);
            let ((x1, y1), (x2, y2)) = (point(n as f64 * 20.0), point(n as f64 * 20.0 + 20.0));
            _ = write!(out, "<path d='M{x:.0} {y:.0}L{x1:.0} {y1:.0}L{x2:.0} {y2:.0}z' fill='{}' opacity='.5'/>", mix(a, b, 0.2));
        }
    }
    let r = dice.from(190.0, 270.0);
    _ = write!(out, "<circle cx='{x:.0}' cy='{y:.0}' r='{r:.0}' fill='{b}'/><circle cx='{x:.0}' cy='{y:.0}' r='{:.0}' fill='none' stroke='{c}' stroke-width='14'/>", r + 34.0);
    _ = write!(out, "<g transform='rotate(-24 800 450)'><rect x='-300' y='{:.0}' width='1500' height='92' fill='{c}'/><rect x='-300' y='{:.0}' width='1180' height='26' fill='{b}'/><rect x='{:.0}' y='-300' width='60' height='760' fill='{c}'/></g>", dice.from(560.0, 660.0), dice.from(690.0, 740.0), dice.from(180.0, 420.0));
    // Chimneys, and what comes out of them.
    for n in 0..4 {
        let (left, top) = (90.0 + n as f64 * 120.0, dice.from(470.0, 640.0));
        _ = write!(out, "<path d='M{left:.0} 900L{:.0} {top:.0}h34L{:.0} 900z' fill='{c}'/><path d='M{:.0} {:.0}h30' stroke='{b}' stroke-width='16'/>", left + 14.0, left + 62.0, left + 16.0, top + 30.0);
        for puff in 0..3 { _ = write!(out, "<circle cx='{:.0}' cy='{:.0}' r='{:.0}' fill='{}'/>", left + 36.0 + puff as f64 * 34.0, top - 26.0 - puff as f64 * 36.0, 18.0 + puff as f64 * 11.0, mix(a, c, 0.24 - puff as f64 * 0.06)) }
    }
    out
}

// The three below are drawn from points, exactly as on the phone.
type Line = Vec<(f64, f64)>;
const TAU: f64 = std::f64::consts::TAU;
const PI: f64 = std::f64::consts::PI;
const WIDE: f64 = 1600.0;
#[derive(Default)]
struct Pen(String, u32);
impl Pen {
    fn path(lines: &[Line]) -> String {
        let mut d = String::new();
        for line in lines {
            for (n, (x, y)) in line.iter().enumerate() {
                _ = write!(d, "{}{x:.1} {y:.1}", if n == 0 { "M" } else { "L" });
            }
        }
        d
    }
    fn fill(&mut self, lines: &[Line], color: Color, solid: f64) {
        if !lines.is_empty() {
            _ = write!(self.0, "<path d='{}' fill='{color}' opacity='{solid:.3}'/>", Self::path(lines));
        }
    }
    /// From one colour above to another below.
    fn fade(&mut self, lines: &[Line], top: Color, under: Color) {
        self.1 += 1;
        _ = write!(self.0, "<defs><linearGradient id='f{0}' x2='0' y2='1'><stop offset='0' stop-color='{top}'/><stop offset='1' stop-color='{under}'/></linearGradient></defs><path d='{1}' fill='url(#f{0})'/>", self.1, Self::path(lines));
    }
    fn line(&mut self, lines: &[Line], color: Color, width: f64, solid: f64) {
        if !lines.is_empty() {
            _ = write!(self.0, "<path d='{}' fill='none' stroke='{color}' stroke-width='{width}' stroke-linecap='round' stroke-linejoin='round' opacity='{solid:.3}'/>", Self::path(lines));
        }
    }
}
fn rect(x: f64, y: f64, w: f64, h: f64) -> Line {
    vec![(x, y), (x + w, y), (x + w, y + h), (x, y + h), (x, y)]
}
fn oval(x: f64, y: f64, rx: f64, ry: f64, turn: f64) -> Line {
    (0..=48).map(|n| { let angle = n as f64 / 48.0 * TAU; let (dx, dy) = (angle.cos() * rx, angle.sin() * ry); (x + dx * turn.cos() - dy * turn.sin(), y + dx * turn.sin() + dy * turn.cos()) }).collect()
}
fn gem(x: f64, y: f64, w: f64, h: f64) -> Line {
    vec![(x, y - h), (x + w, y), (x, y + h), (x - w, y), (x, y - h)]
}
/// Points along something, from 0 to 1.
fn along(steps: i32, at: impl Fn(f64) -> (f64, f64)) -> Line {
    (0..=steps).map(|n| at(n as f64 / steps as f64)).collect()
}

/// Two in the morning, the kettle is on.
fn kitchen(dice: &mut Dice, a: Color, b: Color, c: Color, lights: f64) -> String {
    let mut pen = Pen::default();
    let (wall, wood, frame) = (mix(b, a, 0.35), mix(c, BLACK, 0.62), mix(mix(c, WHITE, 0.35), a, 0.3));
    pen.fade(&[rect(0.0, 0.0, WIDE, 900.0)], mix(wall, a, 0.3), wall);
    // Wallpaper with the same little flower a thousand times.
    let (mut stems, mut petals) = (vec![], vec![]);
    for column in 0..=34 {
        for row in 0..16 {
            let (x, y) = (column as f64 * 46.0 + if row % 2 == 0 { 10.0 } else { 33.0 }, 24.0 + row as f64 * 46.0);
            stems.push(vec![(x, y), (x - 3.0, y + 14.0)]);
            petals.push(gem(x, y - 3.0, 5.0, 7.0));
        }
    }
    pen.line(&stems, c, 1.2, 0.14);
    pen.fill(&petals, c, 0.16);
    // The window, and everybody else who is awake.
    let (w, y, h) = (605.0, 120.0, 330.0);
    let x = (WIDE - w) / 2.0 + dice.from(-20.0, 20.0);
    pen.fill(&[rect(x - 14.0, y - 14.0, w + 28.0, h + 28.0)], frame, 1.0);
    pen.fade(&[rect(x, y, w, h)], mix(a, BLACK, 0.3), mix(b, a, 0.35));
    let mut at = x;
    while at < x + w - 4.0 {
        let (bw, top) = (dice.from(60.0, 120.0).min(x + w - at), y + dice.from(70.0, 190.0));
        pen.fill(&[rect(at, top, bw, y + h - top)], mix(a, BLACK, dice.from(0.3, 0.5)), 1.0);
        let (mut lit, mut dark) = (vec![], vec![]);
        for column in 0..(((bw - 8.0) / 14.0) as i32).max(1) {
            for row in 0..((y + h - top - 10.0) / 17.0) as i32 {
                let pane = rect(at + 7.0 + column as f64 * 14.0, top + 9.0 + row as f64 * 17.0, 7.0, 8.0);
                if dice.is(lights) { lit.push(pane) } else { dark.push(pane) }
            }
        }
        pen.fill(&dark, mix(a, BLACK, 0.6), 1.0);
        pen.fill(&lit, c, 0.85);
        at += bw;
    }
    pen.line(&[vec![(x + w * 0.64, y), (x + w * 0.64, y + h)], vec![(x, y + 84.0), (x + w * 0.64, y + 84.0)]], frame, 11.0, 1.0);
    pen.fill(&[rect(x - 30.0, y + h + 12.0, w + 60.0, 16.0)], mix(frame, WHITE, 0.12), 1.0);
    // Lace curtains, pulled aside.
    for side in [-1.0, 1.0] {
        let edge = if side < 0.0 { x - 24.0 } else { x + w + 24.0 };
        let inner = edge - side * w * 0.32;
        let mut lace = vec![(edge, y - 30.0), (inner, y - 30.0)];
        lace.extend(along(8, |t| (inner + (edge - side * 34.0 - inner) * t * t, y - 30.0 + t * (h + 10.0))));
        lace.push((edge, y + h - 20.0));
        pen.fill(&[lace], mix(c, WHITE, 0.7), 0.22);
    }
    pen.line(&[vec![(x - 46.0, y - 32.0), (x + w + 46.0, y - 32.0)]], wood, 7.0, 1.0);
    // A plant that lives on tea leaves.
    let (pot, sill) = (x + w * dice.from(0.72, 0.86), y + h + 12.0);
    let leaves: Vec<Line> = (0..11).map(|_| { let (angle, far) = (dice.from(-2.7, -0.4), dice.from(26.0, 62.0)); oval(pot + angle.cos() * far * 0.7, sill - 38.0 + angle.sin() * far, 13.0, 6.0, angle) }).collect();
    pen.fill(&leaves, mix(Color::hex(0x6f9a6a, 1.0), b, 0.4), 1.0);
    pen.fill(&[vec![(pot - 22.0, sill - 38.0), (pot + 22.0, sill - 38.0), (pot + 15.0, sill), (pot - 15.0, sill)]], mix(wood, c, 0.3), 1.0);
    // The lamp under its cloth shade, and its circle of light.
    let lamp = WIDE * dice.from(0.42, 0.58);
    for ring in 0..10 {
        pen.fill(&[oval(lamp, 640.0, 400.0 - ring as f64 * 36.0, 260.0 - ring as f64 * 23.0, 0.0)], c, 0.034);
    }
    pen.line(&[vec![(lamp, 0.0), (lamp, 520.0)]], mix(a, BLACK, 0.5), 3.0, 1.0);
    pen.fade(&[vec![(lamp - 26.0, 520.0), (lamp + 26.0, 520.0), (lamp + 92.0, 588.0), (lamp - 92.0, 588.0)]], c, mix(c, WHITE, 0.4));
    pen.line(&(0..=22).map(|n| { let x = lamp - 90.0 + n as f64 * 180.0 / 22.0; vec![(x, 588.0), (x, 602.0)] }).collect::<Vec<_>>(), mix(c, BLACK, 0.2), 2.0, 1.0);
    // The table, in its oilcloth.
    pen.fill(&[rect(0.0, 770.0, WIDE, 130.0)], mix(mix(c, WHITE, 0.45), b, 0.35), 1.0);
    let checks: Vec<Line> = (0..48).flat_map(|n| (0..4).map(move |row| (n, row))).filter(|(n, row)| (n + row) % 2 == 0).map(|(n, row)| rect(n as f64 * 34.0, 770.0 + row as f64 * 34.0, 34.0, 34.0)).collect();
    pen.fill(&checks, mix(b, c, 0.2), 0.5);
    pen.fill(&[rect(0.0, 764.0, WIDE, 9.0)], mix(mix(c, WHITE, 0.6), b, 0.25), 1.0);
    // Tea in a glass with a metal holder. The spoon stays in.
    let (tea, metal) = (lamp - 78.0, mix(WHITE, b, 0.35));
    pen.line(&[vec![(tea + 9.0, 768.0), (tea + 25.0, 676.0)]], mix(WHITE, b, 0.25), 3.5, 1.0);
    pen.fill(&[rect(tea - 19.0, 700.0, 38.0, 92.0)], WHITE, 0.2);
    pen.fill(&[rect(tea - 17.0, 716.0, 34.0, 74.0)], mix(Color::hex(0xb4501e, 1.0), c, 0.25), 0.92);
    pen.line(&[rect(tea - 22.0, 742.0, 44.0, 52.0), oval(tea + 32.0, 766.0, 13.0, 17.0, 0.0)], metal, 5.0, 1.0);
    pen.fill(&(0..4).map(|n| gem(tea - 13.5 + n as f64 * 9.0, 768.0, 4.0, 15.0)).collect::<Vec<_>>(), metal, 1.0);
    for n in [0.0, 1.0] {
        pen.line(&[along(12, |t| (tea - 8.0 + n * 13.0 + (t * 6.0 + n).sin() * 6.0, 690.0 - t * 62.0))], WHITE, 3.0, 0.13);
    }
    // The kettle, enamelled, with a poppy on it.
    let (pan, enamel) = (lamp + 82.0, mix(b, WHITE, 0.35));
    pen.fill(&[vec![(pan - 46.0, 742.0), (pan - 86.0, 706.0), (pan - 76.0, 700.0), (pan - 38.0, 722.0)]], mix(enamel, BLACK, 0.12), 1.0);
    pen.line(&[along(16, |t| (pan - (t * PI).cos() * 44.0, 716.0 - (t * PI).sin() * 62.0))], mix(a, BLACK, 0.4), 7.0, 1.0);
    pen.fade(&[vec![(pan - 40.0, 704.0), (pan + 40.0, 704.0), (pan + 60.0, 796.0), (pan - 60.0, 796.0)]], enamel, mix(enamel, BLACK, 0.25));
    pen.fill(&[rect(pan - 42.0, 698.0, 84.0, 8.0), oval(pan, 691.0, 8.0, 8.0, 0.0)], mix(a, BLACK, 0.4), 1.0);
    pen.fill(&[oval(pan - 9.0, 748.0, 13.0, 12.0, 0.0), oval(pan + 10.0, 746.0, 13.0, 12.0, 0.0), oval(pan, 758.0, 13.0, 11.0, 0.0)], mix(Color::hex(0xd2453a, 1.0), c, 0.2), 1.0);
    pen.fill(&[oval(pan, 750.0, 5.0, 5.0, 0.0)], mix(a, BLACK, 0.5), 1.0);
    pen.0
}

/// The last one went at 23:40, says a woman who is also waiting.
fn bus_stop(dice: &mut Dice, a: Color, b: Color, c: Color) -> String {
    let mut pen = Pen::default();
    pen.fade(&[rect(0.0, 0.0, WIDE, 900.0)], a, mix(b, c, 0.22));
    for _ in 0..110 {
        let (x, y, solid) = (dice.from(0.0, WIDE), dice.from(0.0, 420.0), dice.from(0.1, 0.5));
        pen.fill(&[gem(x, y, 1.3, 1.3)], WHITE, solid);
    }
    for (base, up, part) in [(640.0, 40.0, 0.35), (668.0, 22.0, 0.55)] {
        let mut hills = vec![(0.0, 760.0)];
        for n in 0..=10 { hills.push((n as f64 / 10.0 * WIDE, base - dice.from(0.0, up))) }
        hills.push((WIDE, 760.0));
        pen.fill(&[hills], mix(b, a, part), 1.0);
    }
    // Wires on their way to somewhere else.
    let (steel, apart, first) = (mix(a, BLACK, 0.35), 260.0, dice.from(20.0, 90.0));
    for n in -1..=7 {
        let x = first + n as f64 * apart;
        pen.line(&[vec![(x - 17.0, 676.0), (x, 470.0), (x + 17.0, 676.0)], vec![(x - 11.0, 610.0), (x + 11.0, 610.0)], vec![(x - 34.0, 500.0), (x + 34.0, 500.0)], vec![(x - 26.0, 524.0), (x + 26.0, 524.0)]], steel, 2.2, 1.0);
        let wires = [(-34.0, 500.0), (34.0, 500.0), (-26.0, 524.0), (26.0, 524.0)].map(|(arm, up)| along(12, |t| (x + arm + t * apart, up + (t * PI).sin() * 34.0)));
        pen.line(&wires, steel, 0.9, 1.0);
    }
    let ground = mix(b, a, 0.6);
    pen.fade(&[rect(0.0, 676.0, WIDE, 224.0)], ground, mix(ground, BLACK, 0.3));
    pen.fill(&[vec![(0.0, 822.0), (WIDE, 806.0), (WIDE, 868.0), (0.0, 888.0)]], mix(a, BLACK, 0.4), 1.0);
    pen.line(&(0..18).map(|n| { let x = 10.0 + n as f64 * 90.0; vec![(x, 855.0 - x / WIDE * 18.0), (x + 44.0, 855.0 - (x + 44.0) / WIDE * 18.0)] }).collect::<Vec<_>>(), mix(c, WHITE, 0.3), 4.0, 0.55);
    // Concrete that wanted to be a wave, with a mosaic nobody ordered twice.
    let (w, floor, roof, stone) = (330.0, 796.0, 560.0, mix(mix(c, WHITE, 0.4), b, 0.42));
    let x = (WIDE - w) / 2.0 + dice.from(-14.0, 14.0);
    pen.fill(&[rect(x - 14.0, floor, w + 28.0, 16.0)], mix(stone, BLACK, 0.4), 1.0);
    pen.fill(&[rect(x + 14.0, roof, w - 28.0, floor - roof)], mix(stone, BLACK, 0.34), 1.0);
    let size = 11.0;
    let (columns, rows) = (((w - 36.0) / size) as i32, ((floor - roof - 60.0) / size) as i32);
    let (middle, sun) = (columns as f64 / 2.0, dice.from(0.42, 0.6) * rows as f64);
    let tones = [c, mix(c, Color::hex(0xe04a34, 1.0), 0.6), mix(b, WHITE, 0.35), mix(b, Color::hex(0x3f8fd0, 1.0), 0.55), mix(stone, WHITE, 0.4)];
    let mut tiles: [Vec<Line>; 5] = Default::default();
    for column in 0..columns {
        for row in 0..rows {
            let (dx, dy) = (column as f64 + 0.5 - middle, row as f64 + 0.5 - sun);
            let (far, ray) = (dx.hypot(dy), ((dy.atan2(dx) + PI) / TAU * 24.0) as i32 % 2 == 0);
            let mut tone = if far < 3.4 { 0 } else if far < 4.6 { 1 } else if ray && far < 11.0 { 0 } else { 3 };
            if row as f64 > rows as f64 - 3.0 + (column as f64 * 0.8).sin() * 1.2 { tone = 2 }
            if dice.is(0.07) { tone = 4 }
            // Some of them fell off.
            if !dice.is(0.05) { tiles[tone].push(rect(x + 18.0 + column as f64 * size, roof + 26.0 + row as f64 * size, size - 1.4, size - 1.4)) }
        }
    }
    for (tone, all) in tiles.iter().enumerate() { pen.fill(all, tones[tone], 1.0) }
    for side in [x, x + w - 22.0] { pen.fade(&[rect(side, roof - 6.0, 22.0, floor - roof + 6.0)], stone, mix(stone, BLACK, 0.3)) }
    let mut waves = along(30, |t| (x - 26.0 + t * (w + 52.0), roof - 14.0 - (t * PI * 3.0).sin().abs() * 40.0));
    waves.extend([(x + w + 26.0, roof + 6.0), (x - 26.0, roof + 6.0)]);
    pen.fade(&[waves], mix(stone, WHITE, 0.15), mix(stone, BLACK, 0.1));
    pen.fill(&[rect(x + 34.0, 752.0, w - 68.0, 9.0), rect(x + w * 0.2 - 5.0, 760.0, 10.0, 36.0), rect(x + w * 0.5 - 5.0, 760.0, 10.0, 36.0), rect(x + w * 0.8 - 5.0, 760.0, 10.0, 36.0)], mix(a, BLACK, 0.45), 1.0);
    // The sign, and one lamp for the whole road.
    let sign = x + w + 30.0;
    pen.line(&[vec![(sign, 812.0), (sign, 610.0)]], steel, 5.0, 1.0);
    pen.fill(&[rect(sign - 21.0, 594.0, 42.0, 52.0)], a, 1.0);
    pen.fill(&[rect(sign - 19.0, 596.0, 38.0, 48.0)], c, 1.0);
    pen.fill(&[rect(sign - 11.0, 606.0, 22.0, 17.0), rect(sign - 9.0, 623.0, 5.0, 5.0), rect(sign + 4.0, 623.0, 5.0, 5.0)], a, 1.0);
    let pole = x - 24.0;
    for ring in 0..10 { let r = 230.0 - ring as f64 * 22.0; pen.fill(&[oval(pole + 62.0, 470.0, r, r, 0.0)], c, 0.032) }
    pen.fill(&[oval(pole + 62.0, 806.0, 170.0, 15.0, 0.0)], c, 0.18);
    pen.line(&[vec![(pole, 816.0), (pole, 480.0), (pole + 5.0, 466.0), (pole + 20.0, 460.0), (pole + 58.0, 460.0)]], steel, 5.0, 1.0);
    _ = write!(pen.0, "<rect x='{:.0}' y='458' width='30' height='7' rx='3' fill='{}' class='lamp early'/>", pole + 46.0, mix(c, WHITE, 0.4));
    // Grass that comes through everything.
    let grass: Vec<Line> = (0..320).map(|_| { let (x, y, tall) = (dice.from(0.0, WIDE), dice.from(884.0, 902.0), dice.from(10.0, 40.0)); vec![(x, y), (x + dice.from(-9.0, 9.0), y - tall)] }).collect();
    pen.line(&grass, mix(a, BLACK, 0.55), 1.7, 1.0);
    pen.0
}

/// Every child in this yard has been to space and is back for dinner.
fn courtyard(dice: &mut Dice, a: Color, b: Color, c: Color, lights: f64) -> String {
    let mut pen = Pen::default();
    pen.fade(&[rect(0.0, 0.0, WIDE, 900.0)], mix(a, b, 0.2), mix(c, b, 0.45));
    // Two blocks close to the eye, so the sky is only a piece.
    let places = [(-10.0, WIDE + 20.0, dice.from(400.0, 450.0), 30.0, 0.35), (-10.0, WIDE * 0.3, dice.from(150.0, 220.0), 44.0, 0.55), (WIDE * 0.76, WIDE * 0.24 + 10.0, dice.from(190.0, 270.0), 44.0, 0.62)];
    for (x, w, top, cell, part) in places {
        let wall = mix(b, a, part);
        let (columns, floors) = (((w / cell) as i32).max(1), ((770.0 - top) / (cell * 1.15)) as i32);
        let one = w / columns as f64;
        pen.fade(&[rect(x, top, w, 780.0 - top)], wall, mix(wall, BLACK, 0.18));
        pen.fill(&[rect(x, top - 9.0, w, 9.0)], mix(wall, BLACK, 0.35), 1.0);
        let (mut seams, mut dark, mut lit, mut rails) = (vec![], vec![], vec![], vec![]);
        for floor in 0..floors {
            let y = top + floor as f64 * cell * 1.15;
            seams.push(vec![(x, y), (x + w, y)]);
            for column in 0..columns {
                let left = x + column as f64 * one;
                let pane = rect(left + one * 0.22, y + cell * 0.26, one * 0.56, cell * 0.56);
                if dice.is(lights) { lit.push(pane) } else { dark.push(pane) }
                if column % 3 == 1 { rails.push(rect(left + one * 0.06, y + cell * 0.64, one * 0.88, cell * 0.42)) }
            }
        }
        for column in 1..columns { let at = x + column as f64 * one; seams.push(vec![(at, top), (at, 780.0)]) }
        pen.line(&seams, mix(wall, BLACK, 0.25), 1.2, 1.0);
        pen.fill(&dark, mix(a, BLACK, 0.25), 1.0);
        pen.fill(&lit, mix(c, WHITE, 0.25), 1.0);
        pen.fill(&rails, mix(wall, WHITE, 0.1), 1.0);
    }
    // Poplars older than the houses.
    for at in [0.34, 0.7] {
        let (x, tall) = (WIDE * at + dice.from(-12.0, 12.0), dice.from(300.0, 380.0));
        pen.fill(&[rect(x - 5.0, 720.0, 10.0, 70.0)], mix(a, BLACK, 0.5), 1.0);
        let crown: Vec<Line> = (0..26).map(|n| { let t = n as f64 / 26.0; oval(x + dice.from(-14.0, 14.0), 740.0 - t * tall, 30.0 * ((t * 0.86 + 0.12) * PI).sin() + 5.0, 25.0, 0.0) }).collect();
        pen.fill(&crown, mix(Color::hex(0x4f7350, 1.0), a, 0.5), 1.0);
    }
    let sand = mix(c, b, 0.5);
    pen.fade(&[rect(0.0, 772.0, WIDE, 128.0)], mix(sand, a, 0.35), mix(sand, a, 0.6));
    pen.fill(&[oval(WIDE / 2.0, 836.0, 250.0, 32.0, 0.0)], mix(sand, WHITE, 0.12), 1.0);
    // The rocket. Climb inside, mind the paint.
    let x = WIDE / 2.0 + dice.from(-24.0, 24.0);
    let (red, blue, yellow) = (mix(Color::hex(0xd8432f, 1.0), c, 0.12), mix(Color::hex(0x3d78b8, 1.0), b, 0.2), mix(c, Color::hex(0xffd24a, 1.0), 0.6));
    let half = |y: f64| if y < 420.0 { (y - 330.0).max(0.0) * 0.5 } else if y < 560.0 { 45.0 + (y - 420.0) * 0.13 } else if y < 690.0 { 63.0 - (y - 560.0) * 0.08 } else { 52.6 };
    pen.fill(&[oval(x, 838.0, 130.0, 13.0, 0.0)], BLACK, 0.25);
    for side in [-1.0, 1.0] {
        pen.line(&[vec![(x + side * 50.0, 660.0), (x + side * 112.0, 780.0), (x + side * 112.0, 836.0)], vec![(x + side * 54.0, 740.0), (x + side * 112.0, 800.0)], vec![(x + side * 80.0, 718.0), (x + side * 80.0, 764.0)]], red, 7.0, 1.0);
    }
    for (n, rib) in [-1.0, -0.62, 0.0, 0.62, 1.0].into_iter().enumerate() {
        pen.line(&[(0..=41).map(|s| { let y = 330.0 + s as f64 * 12.0; (x + half(y) * rib, y) }).collect()], if n % 2 == 0 { blue } else { yellow }, 5.5, 1.0);
    }
    for n in 0..10 {
        let y = 384.0 + n as f64 * 48.0;
        pen.line(&[along(12, |t| (x - (t * PI).cos() * half(y), y + (t * PI).sin() * 7.0))], [red, yellow, blue][n % 3], 5.0, 1.0);
    }
    pen.fill(&[gem(x, 322.0, 9.0, 22.0)], red, 1.0);
    pen.line(&[oval(x, 500.0, 19.0, 19.0, 0.0)], mix(WHITE, c, 0.3), 6.0, 1.0);
    // Where carpets are beaten, and two halves of tyres as swans.
    let (rack, bar) = (if x > WIDE / 2.0 { WIDE * 0.12 } else { WIDE * 0.76 }, 90.0);
    pen.line(&[vec![(rack, 830.0), (rack, 716.0), (rack + bar, 716.0), (rack + bar, 830.0)]], mix(a, BLACK, 0.4), 6.0, 1.0);
    pen.fill(&[rect(rack + bar * 0.16, 713.0, bar * 0.68, 79.0)], mix(red, a, 0.25), 1.0);
    pen.fill(&[gem(rack + bar / 2.0, 752.0, bar * 0.22, 26.0)], yellow, 1.0);
    for n in 0..21 {
        let tyre = 34.0 + n as f64 * 74.0;
        pen.line(&[along(12, |t| (tyre - (t * PI).cos() * 22.0, 884.0 - (t * PI).sin() * 22.0))], [mix(WHITE, b, 0.2), mix(red, a, 0.2), mix(yellow, a, 0.2)][n % 3], 9.0, 1.0);
    }
    pen.0
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_place_can_be_drawn() {
        for scene in Scene::ALL.iter().copied() {
            for seed in [0.0, 1.0, 42.0, -3.0] {
                let back = Backdrop { scene, seed, ..Backdrop::default() };
                let picture = draw(&back);
                if let Ok(folder) = std::env::var("SCENES") { std::fs::write(format!("{folder}/pc-{scene:?}-{seed}.svg"), &picture).unwrap() }
                assert_eq!(picture, draw(&back));
                assert!(picture.len() > 1500 && picture.len() < 700_000 && !picture.contains("NaN"), "{scene:?} {}", picture.len());
                for tag in ["path", "rect", "circle"] {
                    assert_eq!(picture.matches(&format!("<{tag} ")).count(), picture.split(&format!("<{tag} ")).skip(1).filter(|p| p.split_once('>').is_some_and(|p| p.0.ends_with('/'))).count(), "{scene:?} {tag}");
                }
            }
            assert_ne!(draw(&Backdrop { scene, seed: 1.0, ..Backdrop::default() }), draw(&Backdrop { scene, seed: 2.0, ..Backdrop::default() }));
        }
    }
}
