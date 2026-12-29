//! Frames, states and patterns: what every part of the app can wear, turned into CSS.
use super::{css, encode, font};
use crate::model::*;
use crate::setting::Color;

/// A frame worked out. Shadows, filters and transforms are lists in CSS, so whoever wears it has to join them with its own.
#[derive(Default)]
pub struct Dress {
    pub style: String,
    /// Shadows that lie outside, and lines and shadows that have to lie on top of what is inside.
    pub out: Vec<String>,
    pub inside: Vec<String>,
    pub filter: String,
    pub transform: String,
    pub padding: Option<String>,
    /// Pictures for the background, with their place, size and whether they repeat.
    pub layers: Vec<[String; 4]>,
}

pub fn blend(how: Blend) -> &'static str {
    match how {
        Blend::dodge => "color-dodge",
        other => other.id(),
    }
}
fn clip(shape: Outline) -> Option<&'static str> {
    Some(match shape {
        Outline::none => return None,
        Outline::slant => "polygon(var(--cut) 0, 100% 0, calc(100% - var(--cut)) 100%, 0 100%)",
        Outline::slantBack => "polygon(0 0, calc(100% - var(--cut)) 0, 100% 100%, var(--cut) 100%)",
        Outline::arrow => "polygon(0 0, calc(100% - var(--cut)) 0, 100% 50%, calc(100% - var(--cut)) 100%, 0 100%)",
        Outline::arrowBack => "polygon(var(--cut) 0, 100% 0, 100% 100%, var(--cut) 100%, 0 50%)",
        Outline::chevron => "polygon(0 0, calc(100% - var(--cut)) 0, 100% 50%, calc(100% - var(--cut)) 100%, 0 100%, var(--cut) 50%)",
        Outline::tab => "polygon(var(--cut) 0, calc(100% - var(--cut)) 0, 100% 100%, 0 100%)",
        Outline::bowl => "polygon(0 0, 100% 0, calc(100% - var(--cut)) 100%, var(--cut) 100%)",
        Outline::hexagon => "polygon(var(--cut) 0, calc(100% - var(--cut)) 0, 100% 50%, calc(100% - var(--cut)) 100%, var(--cut) 100%, 0 50%)",
        Outline::ticket => "polygon(0 0, 100% 0, 100% calc(50% - var(--cut) / 2), calc(100% - var(--cut) / 2) 50%, 100% calc(50% + var(--cut) / 2), 100% 100%, 0 100%, 0 calc(50% + var(--cut) / 2), calc(var(--cut) / 2) 50%, 0 calc(50% - var(--cut) / 2))",
        Outline::torn => "polygon(0 0, 100% 0, 100% calc(100% - 9px), 95% 100%, 90% calc(100% - 7px), 84% calc(100% - 2px), 79% calc(100% - 10px), 72% 100%, 66% calc(100% - 6px), 60% calc(100% - 1px), 53% calc(100% - 9px), 46% 100%, 40% calc(100% - 5px), 33% calc(100% - 11px), 27% 100%, 20% calc(100% - 7px), 13% 100%, 7% calc(100% - 8px), 0 calc(100% - 2px))",
        Outline::circle => "circle(closest-side)",
        Outline::diamond => "polygon(50% 0, 100% 50%, 50% 100%, 0 50%)",
    })
}
/// One tile of a pattern, and how big it is.
pub fn pattern(kind: Pattern, color: Color, size: f64, angle: f64) -> Option<(String, String)> {
    let (s, c) = (size.max(1.0), css(color));
    let square = format!("{s}px {s}px");
    let drawn = |w: f64, h: f64, inside: &str| {
        let turn = if angle != 0.0 { format!(" patternTransform='rotate({angle})'") } else { String::new() };
        // A turned tile does not meet itself, so the picture gets big and repeats inside.
        let svg = if turn.is_empty() {
            format!("<svg xmlns='http://www.w3.org/2000/svg' width='{w}' height='{h}' fill='none' stroke='{c}'>{inside}</svg>")
        } else {
            format!("<svg xmlns='http://www.w3.org/2000/svg' width='3000' height='2000'><defs><pattern id='p' width='{w}' height='{h}' patternUnits='userSpaceOnUse'{turn}><g fill='none' stroke='{c}'>{inside}</g></pattern></defs><rect width='3000' height='2000' fill='url(#p)'/></svg>")
        };
        Some((format!("url(\"data:image/svg+xml,{}\")", encode(&svg)), if turn.is_empty() { format!("{w}px {h}px") } else { "3000px 2000px".into() }))
    };
    let (half, thin) = (s / 2.0, (s / 14.0).max(1.0));
    match kind {
        Pattern::none => None,
        Pattern::dots if angle == 0.0 => Some((format!("radial-gradient(circle, {c} {}px, transparent {}px)", s / 9.0, s / 9.0 + 0.7), square)),
        Pattern::dots => drawn(s, s, &format!("<circle cx='{half}' cy='{half}' r='{}' fill='{c}' stroke='none'/>", s / 9.0)),
        Pattern::grid => drawn(s, s, &format!("<path d='M0 0H{s}M0 0V{s}' stroke-width='{}'/>", thin.min(2.0))),
        Pattern::lines => Some((format!("repeating-linear-gradient({angle}deg, {c} 0 {thin}px, transparent {thin}px {s}px)"), "auto".into())),
        Pattern::stripes => Some((format!("repeating-linear-gradient({}deg, {c} 0 {half}px, transparent {half}px {s}px)", angle + 45.0), "auto".into())),
        Pattern::checker => drawn(s, s, &format!("<path d='M0 0H{half}V{half}H0zM{half} {half}H{s}V{s}H{half}z' fill='{c}' stroke='none'/>")),
        Pattern::crosses => drawn(s, s, &format!("<path d='M{half} {}V{}M{} {half}H{}' stroke-width='{thin}' stroke-linecap='round'/>", s * 0.3, s * 0.7, s * 0.3, s * 0.7)),
        Pattern::zigzag => drawn(s, half, &format!("<path d='M{} {}L0 {} {half} {} {s} {} {} {}' stroke-width='{thin}'/>", -half, s * 0.1, s * 0.4, s * 0.1, s * 0.4, s * 1.5, s * 0.1)),
        Pattern::waves => drawn(s, half, &format!("<path d='M{} {q}Q{} {} 0 {q}T{half} {q}T{s} {q}T{} {q}' stroke-width='{thin}'/>", -half, -s * 0.25, -s * 0.05, s * 1.5, q = s * 0.25)),
        Pattern::scales => drawn(s, half, &format!("<circle cx='{half}' cy='0' r='{r}' stroke-width='{thin}'/><circle cx='0' cy='{half}' r='{r}' stroke-width='{thin}'/><circle cx='{s}' cy='{half}' r='{r}' stroke-width='{thin}'/>", r = half * 0.96)),
        Pattern::bricks => drawn(s, half, &format!("<path d='M0 0H{s}M0 {q}H{s}M{half} 0V{q}M0 {q}V{half}' stroke-width='{thin}'/>", q = s * 0.25)),
        Pattern::triangles => drawn(s, s, &format!("<path d='M0 {s}L{half} 0 {s} {s}z' fill='{c}' stroke='none'/>")),
        // The floor of every stairwell: brown and yellow, or whatever colours it is given.
        Pattern::tiles => drawn(s, s, &format!("<path d='M{half} 0L{s} {half} {half} {s} 0 {half}z' fill='{c}' stroke='none'/><path d='M0 0H{s}V{s}H0z' stroke-width='{thin}'/>")),
        Pattern::noise => Some((format!("url(\"data:image/svg+xml,{}\")", encode(&format!("<svg xmlns='http://www.w3.org/2000/svg' width='200' height='200'><filter id='n'><feTurbulence type='fractalNoise' baseFrequency='{}' numOctaves='2' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 {} 0 0 0 0 {} 0 0 0 0 {} 0 0 0 {} -0.2'/></filter><rect width='200' height='200' filter='url(#n)'/></svg>", (12.0 / s).clamp(0.05, 0.95), color.r, color.g, color.b, color.a * 1.4))), "200px 200px".into())),
    }
}

/// The main shadow, the way the frame wants it to lie.
pub fn shadow(color: Color, size: f64, trim: &Trim) -> String {
    let blur = if trim.shadowSharp == Some(true) { 0.0 } else { size * 1.5 };
    let down = trim.shadowY.unwrap_or(size / 3.0);
    format!("{}px {down}px {blur}px {}px {}", trim.shadowX.unwrap_or(0.0), trim.shadowSpread.unwrap_or(0.0), css(color))
}
pub fn corners(trim: &Trim, usual: f64) -> Option<String> {
    let all = [trim.topLeft, trim.topRight, trim.bottomRight, trim.bottomLeft];
    all.iter().any(Option::is_some).then(|| all.map(|c| format!("{}px", c.unwrap_or(usual).max(0.0))).join(" "))
}
fn widths(sides: Sides, w: f64) -> String {
    let on = |yes: bool| if yes { w } else { 0.0 };
    let (top, bottom) = (matches!(sides, Sides::all | Sides::top | Sides::topBottom), matches!(sides, Sides::all | Sides::bottom | Sides::topBottom));
    let (left, right) = (matches!(sides, Sides::all | Sides::left | Sides::leftRight), matches!(sides, Sides::all | Sides::right | Sides::leftRight));
    format!("{}px {}px {}px {}px", on(top), on(right), on(bottom), on(left))
}

impl Trim {
    /// A border that is more than one plain line all around.
    pub fn drawn(&self) -> bool {
        self.line.is_some_and(|l| l != LineStyle::solid) || self.sides.is_some_and(|s| s != Sides::all)
    }
}
impl Dress {
    pub fn new(trim: &Trim, usual: f64) -> Self {
        let mut out = Self::default();
        if *trim == Trim::default() {
            return out;
        }
        if let Some(all) = corners(trim, usual) { out.style += &format!("border-radius: {all};") }
        if let Some(kind) = trim.corner {
            let kind = match kind { Corner::round => "round", Corner::squircle => "squircle", Corner::bevel => "bevel", Corner::scoop => "scoop", Corner::notch => "notch" };
            out.style += &format!("corner-shape: {kind};");
        }
        if let Some(shape) = trim.shape.and_then(clip) { out.style += &format!("--cut: min(38%, max(8px, {}px)); clip-path: {shape};", if usual > 0.0 { usual } else { 14.0 }) }
        if let Some((picture, size)) = trim.pattern.and_then(|p| pattern(p, trim.patternColor.unwrap_or(Color::hex(0xffffff, 0.12)), trim.patternSize.unwrap_or(20.0), 0.0)) {
            out.layers.push([picture, "0 0".into(), size, "repeat".into()]);
        }
        if let Some(second) = trim.fill2 {
            // From whatever colour it has to the second one, so it starts with nothing.
            out.layers.push([format!("linear-gradient({}deg, transparent, {})", trim.fillAngle.unwrap_or(180.0), css(second)), "0 0".into(), "100% 100%".into(), "no-repeat".into()]);
        }
        if let Some(color) = trim.outer {
            out.style += &format!("outline: {}px solid {}; outline-offset: {}px;", trim.outerWidth.unwrap_or(1.5), css(color), trim.outerGap.unwrap_or(3.0));
        }
        if let Some(color) = trim.inner { out.inside.push(format!("inset 0 0 0 {}px {}", trim.innerWidth.unwrap_or(4.0), css(color))) }
        if let Some(color) = trim.shadowIn { out.inside.push(format!("inset 0 {}px {}px {}", trim.shadowInSize.unwrap_or(18.0) / 6.0, trim.shadowInSize.unwrap_or(18.0), css(color))) }
        if let Some(color) = trim.glow { let size = trim.glowSize.unwrap_or(20.0); out.out.push(format!("0 0 {size}px {0}, 0 0 {1}px {0}", css(color), size / 4.0)) }
        if trim.behindColor.is_some() || trim.behindBright.is_some() {
            let look = format!("var(--lens,) blur(var(--frost)) saturate({}) brightness({})", trim.behindColor.unwrap_or(1.5), trim.behindBright.unwrap_or(1.0));
            out.style += &format!("-webkit-backdrop-filter: {}; backdrop-filter: {look};", look.replace("var(--lens,) ", ""));
        }
        if let Some(frost) = trim.frost {
            out.style += &format!("--frost: {frost}px;");
        }
        for (name, value) in [("brightness", trim.bright), ("contrast", trim.contrast), ("saturate", trim.colorful), ("sepia", trim.sepia)] {
            if let Some(value) = value { out.filter += &format!("{name}({value}) ") }
        }
        if let Some(hue) = trim.hue { out.filter += &format!("hue-rotate({hue}deg) ") }
        if let Some(blur) = trim.blur { out.filter += &format!("blur({blur}px) ") }
        if let Some(how) = trim.blend { out.style += &format!("mix-blend-mode: {};", blend(how)) }
        if trim.moveX.is_some() || trim.moveY.is_some() { out.transform += &format!("translate({}px, {}px) ", trim.moveX.unwrap_or(0.0), trim.moveY.unwrap_or(0.0)) }
        if trim.tiltX.is_some() || trim.tiltY.is_some() { out.transform += &format!("perspective(900px) rotateX({}deg) rotateY({}deg) ", trim.tiltX.unwrap_or(0.0), trim.tiltY.unwrap_or(0.0)) }
        if let Some(skew) = trim.skew { out.transform += &format!("skewX({skew}deg) ") }
        let pads = [trim.padTop, trim.padRight, trim.padBottom, trim.padLeft];
        if pads.iter().any(Option::is_some) { out.padding = Some(pads.map(|p| p.map_or("0px".into(), |p| format!("{p}px"))).join(" ")) }
        out
    }
    /// The border itself, for things that can have a real one.
    pub fn border(&mut self, color: Color, width: f64, trim: &Trim) {
        let color = css(color);
        let sides = trim.sides.unwrap_or(Sides::all);
        match trim.line.unwrap_or(LineStyle::solid) {
            LineStyle::brackets => self.layers.splice(0..0, brackets(&color, width)).for_each(drop),
            LineStyle::neon => {
                self.style += &format!("border: 0 solid {color}; border-width: {};", widths(sides, width));
                self.out.push(format!("0 0 {}px {color}, 0 0 {}px {color}", width * 3.0, width * 9.0));
                self.inside.push(format!("inset 0 0 {}px {color}", width * 4.0));
            }
            line => self.style += &format!("border: 0 {} {color}; border-width: {};", line.id(), widths(sides, width)),
        }
    }
    /// Everything as one style, for things that have no shadow, filter or transform of their own.
    pub fn whole(mut self, shadows: Vec<String>) -> String {
        let all: Vec<String> = std::mem::take(&mut self.inside).into_iter().chain(shadows).chain(std::mem::take(&mut self.out)).collect();
        if !all.is_empty() { self.style += &format!("box-shadow: {};", all.join(", ")) }
        if !self.filter.is_empty() { self.style += &format!("filter: {};", self.filter.trim_end()) }
        if !self.transform.is_empty() { self.style += &format!("transform: {};", self.transform.trim_end()) }
        if let Some(padding) = self.padding.take() { self.style += &format!("padding: {padding};") }
        self.style += &self.pictures();
        self.style
    }
    pub fn pictures(&self) -> String {
        if self.layers.is_empty() {
            return String::new();
        }
        let part = |at: usize| self.layers.iter().map(|l| l[at].as_str()).collect::<Vec<_>>().join(", ");
        format!("background-image: {}; background-position: {}; background-size: {}; background-repeat: {};", part(0), part(1), part(2), part(3))
    }
}
/// Eight short lines that only go around the corners.
fn brackets(color: &str, width: f64) -> Vec<[String; 4]> {
    let (line, long) = (format!("linear-gradient({color}, {color})"), "min(26px, 30%)");
    ["0 0", "100% 0", "0 100%", "100% 100%"]
        .into_iter()
        .flat_map(|place| [[line.clone(), place.into(), format!("{long} {width}px"), "no-repeat".into()], [line.clone(), place.into(), format!("{width}px {long}"), "no-repeat".into()]])
        .collect()
}

/// The classes and variables that make something change under the mouse (`h`), while pressed (`p`) or while it is on (`o`).
pub fn state(when: char, look: &State, class: &mut String, style: &mut String) {
    if *look == State::default() {
        return;
    }
    let mut put = |name: char, value: Option<String>| {
        if let Some(value) = value {
            *class += &format!(" {when}{name}");
            *style += &format!("--{when}{name}: {value};");
        }
    };
    put('f', look.fill.map(css));
    put('t', look.text.map(css));
    let lines: Vec<String> = look.border.map(|c| format!("inset 0 0 0 {}px {}", look.borderWidth, css(c))).into_iter().chain(look.glow.map(|c| format!("0 0 {}px {}", look.glowSize, css(c)))).collect();
    put('s', (!lines.is_empty()).then(|| lines.join(", ")));
    put('c', look.corners.map(|c| format!("{c}px")));
    put('z', look.size.map(|s| s.to_string()));
    put('l', look.lift.map(|l| format!("0 {}px", -l)));
    put('r', look.turn.map(|t| format!("{t}deg")));
    put('o', look.solid.map(|s| s.to_string()));
}
/// The rules those classes stand for. What is pressed counts more than what is only pointed at.
pub static STATES: std::sync::LazyLock<String> = std::sync::LazyLock::new(|| {
    let mut out = String::new();
    for (when, is) in [('o', ":is(.on, .now)"), ('h', ":is(:hover, .hot)"), ('p', ":active")] {
        for (name, what) in [
            ('f', "background-color: V !important"), ('t', "color: V !important; --text: V !important; --icon: V !important; --ink: V !important"), ('s', "box-shadow: V !important"), ('c', "border-radius: V !important"),
            ('z', "scale: V !important"), ('l', "translate: V !important"), ('r', "rotate: V !important"), ('o', "opacity: V !important"),
        ] {
            out += &format!(".{when}{name}{is} {{ {} }}\n", what.replace('V', &format!("var(--{when}{name})")));
        }
    }
    out
});

/// How words look.
pub fn text(look: &TextLook) -> String {
    let mut out = String::new();
    if let Some(color) = look.color { out += &format!("color: {};", css(color)) }
    if let Some(name) = &look.font { out += &format!("font-family: {};", font(name)) }
    if look.size != 1.0 { out += &format!("--size: {};", look.size) }
    if look.bold != 0.0 { out += &format!("--more: {};", look.bold) }
    if look.italic { out += "font-style: italic;" }
    let line = match look.line { TextLine::none if look.underline => Some("underline"), TextLine::none => None, TextLine::under => Some("underline"), TextLine::wavy => Some("underline wavy"), TextLine::dotted => Some("underline dotted"), TextLine::dashed => Some("underline dashed"), TextLine::double => Some("underline double"), TextLine::over => Some("overline"), TextLine::through => Some("line-through") };
    if let Some(line) = line { out += &format!("text-decoration: {line} {}; text-underline-offset: .22em;", look.lineColor.map_or("currentColor".into(), css)) }
    if look.spacing != 0.0 { out += &format!("letter-spacing: {}px;", look.spacing) }
    if look.letters != Letters::normal { out += &format!("text-transform: {};", look.letters.id()) }
    if let Some(color) = look.outline { out += &format!("-webkit-text-stroke: {}px {}; paint-order: stroke fill;", look.outlineWidth, css(color)) }
    let mut shadows = vec![];
    if let Some(color) = look.shadow { shadows.push(format!("{}px {}px {}px {}", look.shadowX, look.shadowY, look.shadowBlur, css(color))) }
    if let Some(glow) = look.glow { shadows.push(format!("0 0 {1}px {0}, 0 0 {2}px {0}", css(glow), 8.0 * look.glowSize, 18.0 * look.glowSize)) }
    if let Some(second) = look.color2 {
        // The letters become a window to a gradient behind them. A shadow would lie on top of it, so it becomes a filter.
        let one = look.color.map_or("var(--text)".into(), css);
        let two = css(second);
        let colors = if look.shine > 0.0 { format!("{one}, {two}, {one}, {two}, {one}") } else { format!("{one}, {two}") };
        out += &format!("background: linear-gradient({}deg, {colors}); -webkit-background-clip: text; background-clip: text; -webkit-text-fill-color: transparent;", look.angle);
        if look.shine > 0.0 { out += &format!("background-size: 200% 200%; animation: shine {}s linear infinite;", look.shine) }
        if let Some(first) = shadows.first() { out += &format!("filter: drop-shadow({});", first.split(", ").next().unwrap_or_default()) }
    } else if !shadows.is_empty() {
        out += &format!("text-shadow: {};", shadows.join(", "));
    }
    if look.hollow { out += "-webkit-text-fill-color: transparent;" }
    if let Some(fill) = look.fill.filter(|_| look.color2.is_none()) { out += &format!("background: {}; border-radius: {}px; padding: .12em {}px;", css(fill), look.fillCorners, look.fillSpace) }
    if look.solid != 1.0 { out += &format!("opacity: {};", look.solid) }
    if look.tall > 0.0 { out += &format!("line-height: {};", look.tall) }
    if look.wide != 1.0 || look.turn != 0.0 || !look.animate.is_empty() { out += "display: inline-block;" }
    if look.wide != 1.0 { out += &format!("scale: {} 1;", look.wide) }
    if look.turn != 0.0 { out += &format!("rotate: {}deg;", look.turn) }
    match look.long { Long::wrap => out += "white-space: normal; overflow-wrap: anywhere;", Long::fade => out += "text-overflow: clip; -webkit-mask-image: linear-gradient(90deg, #000 78%, transparent); mask-image: linear-gradient(90deg, #000 78%, transparent);", _ => {} }
    out += &look.css;
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn nothing_set_changes_nothing() {
        assert_eq!(Dress::new(&Trim::default(), 10.0).whole(vec![]), "");
        assert_eq!(text(&TextLook::default()), "");
        let (mut class, mut style) = (String::new(), String::new());
        state('h', &State::default(), &mut class, &mut style);
        assert_eq!(class + &style, "");
    }
    #[test]
    fn every_choice_becomes_css() {
        let red = Color::hex(0xff0000, 1.0);
        for kind in Pattern::ALL.iter().skip(1) {
            for angle in [0.0, 30.0] {
                let (picture, _) = pattern(*kind, red, 20.0, angle).unwrap();
                assert!(!picture.contains("NaN") && picture.matches('(').count() == picture.matches(')').count(), "{picture}");
            }
        }
        for line in LineStyle::ALL {
            let trim = Trim { line: Some(*line), sides: Some(Sides::topBottom), ..Trim::default() };
            let mut dress = Dress::new(&trim, 0.0);
            dress.border(red, 2.0, &trim);
            assert!(dress.whole(vec![]).contains("#ff0000"), "{line:?}");
        }
        let trim = Trim { topLeft: Some(3.0), padLeft: Some(5.0), blur: Some(1.0), inner: Some(red), glow: Some(red), ..Trim::default() };
        let style = Dress::new(&trim, 9.0).whole(vec!["0 0 1px red".into()]);
        for part in ["border-radius: 3px 9px 9px 9px", "padding: 0px 0px 0px 5px", "filter: blur(1px)", "inset 0 0 0 4px #ff0000, 0 0 1px red, 0 0 20px"] {
            assert!(style.contains(part), "{part} in {style}");
        }
    }
}
