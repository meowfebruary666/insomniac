//! Animations: the ready-made ones, the user's own, and what they look like as CSS.
use crate::model::*;
use crate::setting::{Change, Setting, short};
use std::sync::LazyLock;

/// Written down as briefly as they can be: name, sort, seconds, ease, and what it looks like along the way.
const READY: &str = "
fade | in | 0.4 | smooth | 0 show=0 ; 100
rise | in | 0.5 | smooth | 0 y=30 show=0 ; 100
drop | in | 0.5 | smooth | 0 y=-50 show=0 ; 100
from the left | in | 0.5 | smooth | 0 x=-160 show=0 ; 100
from the right | in | 0.5 | smooth | 0 x=160 show=0 ; 100
zoom | in | 0.45 | smooth | 0 size=0.6 show=0 ; 100
shrink | in | 0.5 | smooth | 0 size=1.6 show=0 blur=8 ; 100
pop | in | 0.5 | soft | 0 size=0.3 show=0 ; 60 size=1.12 ; 80 size=0.97 ; 100
focus | in | 0.6 | smooth | 0 blur=22 show=0 ; 100
flip | in | 0.7 | smooth | 0 tiltY=90 show=0 ; 100
flip up | in | 0.7 | smooth | 0 tiltX=-90 show=0 ; 100
unfold | in | 0.6 | springy | 0 tall=0.02 show=0 ; 100
stretch | in | 0.6 | springy | 0 wide=0.05 show=0 ; 100
swing in | in | 0.8 | soft | 0 turn=-28 y=-30 show=0 ; 45 turn=12 ; 70 turn=-6 ; 100
spin in | in | 0.8 | smooth | 0 turn=-360 size=0.2 show=0 ; 100
fall and bounce | in | 0.9 | soft | 0 y=-160 show=0 ; 45 y=0 ; 62 y=-34 ; 78 y=0 ; 89 y=-9 ; 100
fly in | in | 0.8 | smooth | 0 y=420 size=0.5 turn=14 show=0 ; 100
glitch | in | 0.5 | jumps | 0 x=-14 hue=120 show=0.2 ; 25 x=12 hue=-90 ; 50 x=-7 y=4 hue=200 show=0.5 ; 75 x=5 hue=40 ; 100
pulse | loop | 1.6 | soft | 0 ; 50 size=1.06 ; 100
heartbeat | loop | 1.2 | soft | 0 ; 14 size=1.14 ; 28 size=1 ; 42 size=1.1 ; 65 size=1 ; 100
breathe | loop | 4 | soft | 0 ; 50 size=0.97 show=0.6 ; 100
float | loop | 4 | soft | 0 ; 50 y=-12 ; 100
drift about | loop | 12 | soft | 0 ; 25 x=14 y=-10 ; 50 x=-8 y=-16 ; 75 x=-14 y=6 ; 100
sway | loop | 3 | soft | 0 turn=-3 ; 50 turn=3 ; 100 turn=-3
nod | loop | 1.1 | soft | 0 ; 50 y=5 turn=3 ; 100
wiggle | loop | 0.6 | soft | 0 ; 25 turn=-6 ; 75 turn=6 ; 100
shake | loop | 0.5 | soft | 0 ; 20 x=-9 ; 40 x=9 ; 60 x=-6 ; 80 x=6 ; 100
bounce | loop | 1.1 | soft | 0 ; 45 y=-26 ; 88 y=0 wide=1.06 tall=0.9 ; 100
jelly | loop | 0.9 | soft | 0 ; 25 wide=1.16 tall=0.84 ; 45 wide=0.88 tall=1.12 ; 65 wide=1.06 tall=0.95 ; 100
spin | loop | 6 | even | 0 ; 100 turn=360
spin like a coin | loop | 4 | even | 0 ; 100 tiltY=360
lean | loop | 6 | soft | 0 tiltY=-14 ; 50 tiltY=14 tiltX=6 ; 100 tiltY=-14
rainbow | loop | 6 | even | 0 ; 100 hue=360
glow | loop | 2.4 | soft | 0 ; 50 bright=1.45 ; 100
blink | loop | 1.2 | jumps | 0 ; 50 show=0.15 ; 100
dreamy | loop | 5 | soft | 0 ; 50 blur=4 bright=1.2 ; 100
ta-da | once | 0.9 | soft | 0 ; 15 size=0.9 turn=-4 ; 35 size=1.15 turn=4 ; 50 size=1.15 turn=-4 ; 65 size=1.15 turn=4 ; 100
squish | once | 0.4 | springy | 0 ; 35 size=0.85 ; 100
jump | once | 0.6 | soft | 0 ; 20 wide=1.1 tall=0.85 ; 50 y=-44 tall=1.08 ; 100
flash | once | 0.5 | soft | 0 ; 25 bright=2.4 ; 100
full turn | once | 0.8 | smooth | 0 ; 100 turn=360
fade out | out | 0.3 | even | 0 ; 100 show=0
fall down | out | 0.45 | soft | 0 ; 100 y=420 turn=14 show=0
shrink away | out | 0.35 | soft | 0 ; 100 size=0.4 show=0
blow away | out | 0.45 | soft | 0 ; 100 x=360 turn=20 blur=8 show=0
";

pub struct Ready {
    /// in, loop, once or out: what it is best at.
    pub sort: &'static str,
    pub made: Animation,
}
pub static ALL: LazyLock<Vec<Ready>> = LazyLock::new(|| {
    let read = |line: &'static str| {
        let parts: Vec<&str> = line.split('|').map(str::trim).collect();
        let [name, sort, seconds, ease, poses] = parts[..] else { return None };
        let poses = poses.split(';').map(|pose| {
            let mut words = pose.split_whitespace();
            let mut out = Pose { at: words.next()?.parse().ok()?, ..Pose::default() };
            for word in words {
                let (key, value) = word.split_once('=')?;
                out.change(&[key], &Change::Set(value)).ok()?;
            }
            Some(out)
        });
        Some(Ready { sort, made: Animation { name: name.into(), seconds: seconds.parse().ok()?, ease: Ease::from_id(ease)?, poses: poses.collect::<Option<_>>()?, ..Animation::default() } })
    };
    READY.lines().filter(|l| !l.is_empty()).filter_map(read).collect()
});

/// The user's own come first, so a ready-made one can be replaced by one with the same name.
pub fn find<'a>(own: &'a [Animation], name: &str) -> Option<(String, &'a Animation)> {
    let mine = own.iter().position(|a| a.name == name).map(|at| (format!("own-{at}"), &own[at]));
    mine.or_else(|| ALL.iter().position(|r| r.made.name == name).map(|at| (format!("ready-{at}"), &ALL[at].made)))
}

impl Ease {
    pub fn css(self) -> &'static str {
        match self {
            Ease::smooth => "cubic-bezier(.2,.8,.3,1)",
            Ease::soft => "cubic-bezier(.45,.05,.55,.95)",
            Ease::snappy => "cubic-bezier(.1,1,.2,1)",
            Ease::bouncy => "cubic-bezier(.3,1.7,.5,1)",
            Ease::springy => "linear(0, .36 8%, .9 17%, 1.2 26%, 1.22 31%, 1.05 45%, .95 56%, .98 68%, 1.01 82%, 1)",
            Ease::hurry => "cubic-bezier(.6,0,.9,.3)",
            Ease::even => "linear",
            Ease::jumps => "steps(3)",
            Ease::own => "ease",
        }
    }
}
/// Four numbers, the way Hyprland and every curve editor on the web write them.
pub fn bezier(text: &str) -> String {
    let all: Vec<f64> = text.trim().trim_start_matches("cubic-bezier").trim_matches(['(', ')', ' ', ';']).split(',').filter_map(|n| n.trim().parse().ok()).filter(|n: &f64| n.is_finite()).collect();
    match all[..] {
        [a, b, c, d] => format!("cubic-bezier({},{},{},{})", short(a.clamp(0.0, 1.0)), short(b), short(c.clamp(0.0, 1.0)), short(d)),
        _ => "ease".into(),
    }
}
fn eased(own: &[Animation], play: &Play) -> String {
    match play.ease {
        Some(Ease::own) => bezier(&play.bezier),
        Some(ease) => ease.css().into(),
        None => find(own, &play.play).map_or("ease".into(), |(_, a)| if a.ease == Ease::own { bezier(&a.bezier) } else { a.ease.css().into() }),
    }
}
impl Cue {
    /// Goes on until something stops it.
    pub fn lasts(self) -> bool {
        matches!(self, Cue::always | Cue::playing | Cue::hover)
    }
}

/// Everything is added on top of how the thing already looks, so several can run at once.
pub fn keyframes(id: &str, animation: &Animation) -> String {
    let mut poses = animation.poses.clone();
    poses.sort_by(|a, b| a.at.total_cmp(&b.at));
    for (at, end) in [(0, 0.0), (usize::MAX, 100.0)] {
        if !poses.iter().any(|p| p.at.clamp(0.0, 100.0) == end) {
            poses.insert(at.min(poses.len()), Pose { at: end, ..Pose::default() });
        }
    }
    let any = |part: fn(&Pose) -> f64, normal: f64| poses.iter().any(|p| part(p) != normal);
    let (moves, tilts, turns, skews) = (any(|p| p.x, 0.0) || any(|p| p.y, 0.0), any(|p| p.tiltX, 0.0) || any(|p| p.tiltY, 0.0), any(|p| p.turn, 0.0), any(|p| p.skew, 0.0));
    let sizes = any(|p| p.size, 1.0) || any(|p| p.wide, 1.0) || any(|p| p.tall, 1.0);
    let (shows, blurs, hues, brights) = (any(|p| p.show, 1.0), any(|p| p.blur, 0.0), any(|p| p.hue, 0.0), any(|p| p.bright, 1.0));
    let n = short;
    let (mut added, mut instead) = (String::new(), String::new());
    for p in &poses {
        let (mut transform, mut filter) = (String::new(), String::new());
        if moves { transform += &format!("translate({}px,{}px) ", n(p.x), n(p.y)) }
        if tilts { transform += &format!("perspective(900px) rotateX({}deg) rotateY({}deg) ", n(p.tiltX), n(p.tiltY)) }
        if turns { transform += &format!("rotate({}deg) ", n(p.turn)) }
        if skews { transform += &format!("skewX({}deg) ", n(p.skew)) }
        if sizes { transform += &format!("scale({},{}) ", n(p.size * p.wide), n(p.size * p.tall)) }
        if blurs { filter += &format!("blur({}px) ", n(p.blur.max(0.0))) }
        if hues { filter += &format!("hue-rotate({}deg) ", n(p.hue)) }
        if brights { filter += &format!("brightness({}) ", n(p.bright.max(0.0))) }
        if shows { filter += &format!("opacity({}) ", n(p.show.clamp(0.0, 1.0))) }
        added += &format!("{}%{{animation-composition:add;", n(p.at.clamp(0.0, 100.0)));
        if !transform.is_empty() { added += &format!("transform:{};", transform.trim_end()) }
        if !filter.is_empty() { added += &format!("filter:{};", filter.trim_end()) }
        added += "}";
        // Only a declaration list: a brace would end the frame.
        let own: String = p.css.chars().filter(|c| !matches!(c, '{' | '}' | '<')).collect();
        instead += &format!("{}%{{animation-composition:replace;transform-origin:{};{own}}}", n(p.at.clamp(0.0, 100.0)), animation.origin.css());
    }
    let mut out = format!("@keyframes {id}{{{added}}}\n");
    if doubled(animation) { out += &format!("@keyframes {id}-css{{{instead}}}\n") }
    out
}
/// Some of it cannot be added on top and needs a second one next to it.
fn doubled(animation: &Animation) -> bool {
    animation.origin != Origin::middle || animation.poses.iter().any(|p| !p.css.trim().is_empty())
}
impl Origin {
    fn css(self) -> &'static str {
        match self {
            Origin::middle => "50% 50%",
            Origin::top => "50% 0",
            Origin::bottom => "50% 100%",
            Origin::left => "0 50%",
            Origin::right => "100% 50%",
            Origin::topLeft => "0 0",
            Origin::bottomRight => "100% 100%",
        }
    }
}

/// The ready-made ones as a style sheet. They never change.
pub static READY_CSS: LazyLock<String> = LazyLock::new(|| ALL.iter().enumerate().map(|(at, r)| keyframes(&format!("ready-{at}"), &r.made)).collect());
pub fn own_css(own: &[Animation]) -> String {
    own.iter().enumerate().map(|(at, a)| keyframes(&format!("own-{at}"), a)).collect()
}

/// One animation the way the CSS property wants it.
pub fn shorthand(own: &[Animation], play: &Play, speed: f64, wait: f64) -> String {
    let Some((id, animation)) = find(own, &play.play) else { return "none".into() };
    let seconds = play.seconds.unwrap_or(animation.seconds).max(0.0) / speed.max(0.05);
    let times = play.times.unwrap_or(if play.when.lasts() { 0.0 } else { 1.0 });
    // Something that only happens now and then has to end, or it could never happen again.
    let times = if times <= 0.0 && (play.when.lasts() || play.when == Cue::shows) { "infinite".to_string() } else { short(times.max(1.0)) };
    let rest = format!(
        "{}s {} {}s {times} {} {} {}",
        short(seconds), eased(own, play), short(play.delay / speed.max(0.05) + wait),
        if play.back { "alternate" } else { "normal" }, if play.stay { "both" } else { "backwards" },
        if play.when == Cue::playing { "var(--beat, running)" } else { "running" },
    );
    if doubled(animation) { format!("{id} {rest}, {id}-css {rest}") } else { format!("{id} {rest}") }
}
/// The variables that make one thing move. What a thing says about a moment itself counts before what is said for all of its kind.
pub fn style(layout: &Layout, own: &[Play], all: &[Play], nth: usize) -> String {
    let mut out = String::new();
    if own.is_empty() && all.is_empty() || layout.motion.off {
        return out;
    }
    let shared = all.iter().filter(|p| !own.iter().any(|o| o.when == p.when));
    let plays: Vec<&Play> = own.iter().chain(shared).collect();
    for cue in Cue::ALL {
        let wait = if *cue == Cue::shows { layout.motion.stagger * nth.min(30) as f64 } else { 0.0 };
        let these: Vec<String> = plays.iter().filter(|p| p.when == *cue).map(|p| shorthand(&layout.animations, p, layout.motion.speed, wait)).collect();
        if !these.is_empty() {
            out += &format!("--on-{}: {};", cue.id(), these.join(", "));
        }
    }
    out
}

/// What the ready-made ones are good for.
pub const SORTS: [(&str, &str); 4] = [("in", "showing up"), ("loop", "going on and on"), ("once", "once in a while"), ("out", "going away")];

/// Whole sets of animations, in the same words as the config.
pub const SETS: [(&str, &str, &str); 6] = [
    ("calm", "moon", "[motion.widgets.1]\nwhen = shows\nplay = fade\n[motion.page.1]\nwhen = shows\nplay = fade\n[motion.menu.1]\nwhen = shows\nplay = fade\n[motion]\nstagger = 0.05\npages = fade"),
    ("lively", "sparkles", "[motion.widgets.1]\nwhen = shows\nplay = rise\n[motion.buttons.1]\nwhen = tap\nplay = squish\n[motion.rows.1]\nwhen = shows\nplay = from the left\n[motion.menu.1]\nwhen = shows\nplay = pop\n[motion.editor.1]\nwhen = shows\nplay = from the right\n[motion.message.1]\nwhen = shows\nplay = rise\n[motion]\nstagger = 0.04"),
    ("bouncy", "circle-dot", "[motion.widgets.1]\nwhen = shows\nplay = fall and bounce\n[motion.widgets.2]\nwhen = song\nplay = jelly\n[motion.buttons.1]\nwhen = hover\nplay = jelly\n[motion.buttons.2]\nwhen = tap\nplay = jump\n[motion.menu.1]\nwhen = shows\nplay = unfold\n[motion.editor.1]\nwhen = shows\nplay = pop\n[motion.message.1]\nwhen = shows\nplay = fall and bounce\n[motion]\ncurve = bouncy\nstagger = 0.07"),
    ("party", "audio-lines", "[motion.widgets.1]\nwhen = shows\nplay = spin in\n[motion.widgets.2]\nwhen = playing\nplay = nod\n[motion.widgets.3]\nwhen = song\nplay = ta-da\n[motion.buttons.1]\nwhen = playing\nplay = rainbow\n[motion.buttons.2]\nwhen = tap\nplay = full turn\n[motion.rows.1]\nwhen = shows\nplay = flip up\n[motion.menu.1]\nwhen = shows\nplay = spin in\n[motion.message.1]\nwhen = shows\nplay = ta-da\n[motion]\nstagger = 0.06"),
    ("broken screen", "zap", "[motion.widgets.1]\nwhen = shows\nplay = glitch\n[motion.widgets.2]\nwhen = song\nplay = glitch\n[motion.buttons.1]\nwhen = tap\nplay = glitch\n[motion.menu.1]\nwhen = shows\nplay = glitch\n[motion.editor.1]\nwhen = shows\nplay = glitch\n[motion]\nstagger = 0.03"),
    ("none", "x", ""),
];
/// Puts on a set. The widgets' own animations and everything made by the user stay.
pub fn wear(layout: &mut Layout, name: &str) -> bool {
    let Some(set) = SETS.iter().find(|s| s.0 == name) else { return false };
    let old = std::mem::take(&mut layout.motion);
    layout.motion = Motion { curve: old.curve, bezier: old.bezier, moveSeconds: old.moveSeconds, press: old.press, hover: old.hover, wobble: old.wobble, speed: old.speed, ..Motion::default() };
    crate::setting::apply(set.2, layout).is_empty()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_ready_ones_are_all_understood() {
        assert_eq!(ALL.len(), READY.lines().filter(|l| !l.is_empty()).count());
        for r in ALL.iter() {
            assert!(r.made.poses.len() > 1 && ["in", "loop", "once", "out"].contains(&r.sort), "{}", r.made.name);
            assert!(!r.made.seconds.is_nan() && ALL.iter().filter(|o| o.made.name == r.made.name).count() == 1);
        }
        for set in SETS {
            let mut layout = Layout::default();
            assert!(wear(&mut layout, set.0), "{}", set.0);
            let motion = &layout.motion;
            for play in [&motion.widgets, &motion.buttons, &motion.rows, &motion.page, &motion.menu, &motion.editor, &motion.message].into_iter().flatten() {
                assert!(find(&[], &play.play).is_some(), "{}", play.play);
            }
        }
    }
    #[test]
    fn own_animations_become_css() {
        let mine = Animation { name: "rise".into(), poses: vec![Pose { at: 40.0, y: -8.0, css: "color: red; } body { x".into(), ..Pose::default() }], ..Animation::default() };
        let css = keyframes("own-0", &mine);
        assert!(css.contains("0%{animation-composition:add;transform:translate(0px,0px);}40%{animation-composition:add;transform:translate(0px,-8px);}100%"), "{css}");
        assert_eq!(css.matches('{').count(), css.matches('}').count(), "{css}");
        let layout = Layout { animations: vec![mine], ..Layout::default() };
        let play = |when, name: &str| Play { when, play: name.into(), ..Play::default() };
        let out = style(&layout, &[play(Cue::shows, "rise")], &[play(Cue::shows, "fade"), play(Cue::always, "pulse"), play(Cue::tap, "gone")], 0);
        assert!(out.contains("--on-shows: own-0 ") && out.contains("own-0-css ") && out.contains("infinite") && out.contains("--on-tap: none;"), "{out}");
        assert_eq!(out.matches("--on-shows").count(), 1);
    }
}
