//! Settings that move by themselves. A link lets any setting follow something, like the music or the time, and a mood
//! changes any number of settings for as long as something is so. What the user saved is never touched: this makes the
//! layout that is shown out of the layout that is kept.
use crate::model::*;
use crate::rice;
use crate::setting::{self, Change, Color, Value, short};
use std::collections::{BTreeMap, BTreeSet};

/// Everything a link can follow and a mood can wait for, at this moment.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Facts {
    pub playing: bool,
    /// Counted in hours, so half past nine is 9.5.
    pub hour: f64,
    pub weekend: bool,
    /// How far the year is.
    pub year: f64,
    pub page: String,
    /// Title and artist, in small letters.
    pub song: String,
    /// Different for every song.
    pub number: u64,
    pub youtube: bool,
    pub liked: bool,
    pub away: bool,
    pub width: f64,
    pub battery: Option<f64>,
    pub cover: Option<Color>,
    pub loud: f64,
    pub bass: f64,
    pub position: f64,
    pub volume: f64,
    pub cpu: f64,
    pub memory: f64,
    pub mouse: (f64, f64),
    /// Seconds since the app was opened.
    pub since: f64,
    /// Moods that a button or key switched to the other side.
    pub called: BTreeSet<String>,
}

/// Always the same for the same number, and different for its neighbours.
fn throw(number: u64) -> f64 {
    let mut n = number.wrapping_add(0x9e3779b97f4a7c15);
    n = (n ^ (n >> 30)).wrapping_mul(0xbf58476d1ce4e5b9);
    n = (n ^ (n >> 27)).wrapping_mul(0x94d049bb133111eb);
    ((n ^ (n >> 31)) >> 11) as f64 / (1u64 << 53) as f64
}
impl Follow {
    /// Changes many times a second, so it has to be looked at just as often.
    pub fn fast(self) -> bool {
        matches!(self, Follow::loud | Follow::bass | Follow::sway | Follow::mouseX | Follow::mouseY)
    }
    fn place(self, link: &Link, at: usize, facts: &Facts) -> f64 {
        match self {
            Follow::loud => facts.loud,
            Follow::bass => facts.bass,
            Follow::song => facts.position,
            Follow::volume => facts.volume,
            Follow::sway => 0.5 - 0.5 * (facts.since / link.seconds.max(0.2) * std::f64::consts::TAU).cos(),
            Follow::mouseX => facts.mouse.0,
            Follow::mouseY => facts.mouse.1,
            Follow::day => facts.hour / 24.0,
            Follow::light => 0.5 - 0.5 * (facts.hour / 24.0 * std::f64::consts::TAU).cos(),
            Follow::hour => facts.hour.fract(),
            Follow::year => facts.year,
            // Every link throws its own dice.
            Follow::chance => throw(facts.number.wrapping_mul(31).wrapping_add(at as u64 + 1)),
            Follow::battery => facts.battery.unwrap_or(100.0) / 100.0,
            Follow::cpu => facts.cpu,
            Follow::memory => facts.memory,
        }
    }
}
impl Link {
    /// Where between "the least" and "the most" this puts the setting.
    pub fn part(&self, at: usize, facts: &Facts) -> f64 {
        let place = self.follows.place(self, at, facts);
        let (low, high) = (self.low / 100.0, self.high / 100.0);
        let part = if (high - low).abs() < 1e-6 { if place >= low { 1.0 } else { 0.0 } } else { ((place - low) / (high - low)).clamp(0.0, 1.0) };
        let bent = part.powf(self.bend.clamp(0.05, 20.0));
        if self.steps >= 1.0 { (bent * self.steps.round()).round() / self.steps.round() } else { bent }
    }
    /// What the setting becomes, written the way the config writes it.
    fn value(&self, part: f64, normal: &Value) -> Option<String> {
        let one_of = |all: &[&str]| all.get(((part * all.len() as f64) as usize).min(all.len().saturating_sub(1))).map(|v| v.to_string());
        if !self.among.trim().is_empty() {
            return one_of(&self.among.split('|').map(str::trim).collect::<Vec<_>>());
        }
        match normal {
            Value::Number(_) => Some(short(self.from + (self.to - self.from) * part)),
            Value::Color(_) => Some(self.color.toward(self.color2, part).to_string()),
            Value::Flag(_) => Some(if part >= 0.5 { "on" } else { "off" }.into()),
            Value::Choice(_, all) => one_of(&all.iter().map(|c| c.0).collect::<Vec<_>>()),
            Value::Text(_) => None,
        }
    }
}
impl Mood {
    pub fn holds(&self, facts: &Facts) -> bool {
        let about = self.about.trim().to_lowercase();
        let is = match self.when {
            While::playing => facts.playing,
            While::paused => !facts.playing,
            // From ten in the evening until seven goes past midnight.
            While::hours if self.from <= self.until => (self.from..self.until).contains(&facts.hour),
            While::hours => facts.hour >= self.from || facts.hour < self.until,
            While::weekend => facts.weekend,
            While::page => !about.is_empty() && facts.page.to_lowercase() == about,
            // More than one can be named, with a | between them.
            While::song => about.split('|').map(str::trim).any(|a| !a.is_empty() && facts.song.contains(a)),
            While::youtube => !facts.song.is_empty() && facts.youtube,
            While::soundcloud => !facts.song.is_empty() && !facts.youtube,
            While::liked => facts.liked,
            While::light => facts.cover.is_some_and(|c| c.luminance() > 0.3),
            While::away => facts.away,
            While::narrow => facts.width < self.below,
            While::battery => facts.battery.is_some_and(|b| b < self.below),
            While::called => facts.called.contains(&self.name),
        };
        self.on && is != self.not
    }
}

/// The links and moods of a setup with everything looked up, so that following them costs next to nothing.
#[derive(Clone, Default, PartialEq)]
pub struct Plan {
    /// By their place in the layout, with what the setting is without them.
    links: Vec<(usize, Link, Value)>,
    moods: Vec<(usize, Mood, Vec<(String, Value, String)>)>,
}
impl Plan {
    pub fn of(layout: &Layout) -> Self {
        let links = layout.links.iter().filter(|l| l.on && can_follow(&l.setting));
        if links.clone().next().is_none() && layout.moods.iter().all(|m| !m.on || m.changes.is_empty()) {
            return Self::default();
        }
        let all: BTreeMap<String, Value> = setting::entries(layout).into_iter().map(|e| (e.path(), e.value)).collect();
        let find = |path: &str| all.get(todays_name(path.trim())).cloned();
        Self {
            links: layout.links.iter().enumerate().filter(|l| l.1.on && can_follow(&l.1.setting)).filter_map(|(at, l)| Some((at, l.clone(), find(&l.setting)?))).collect(),
            moods: layout.moods.iter().enumerate().filter(|m| m.1.on).map(|(at, m)| {
                (at, m.clone(), m.changes.iter().filter(|c| can_follow(&c.setting)).filter_map(|c| Some((todays_name(c.setting.trim()).into(), find(&c.setting)?, c.becomes.clone()))).collect())
            }).collect(),
        }
    }
    pub fn is_empty(&self) -> bool {
        self.links.is_empty() && self.moods.is_empty()
    }
    pub fn fast(&self) -> bool {
        self.links.iter().any(|l| l.1.follows.fast())
    }
    pub fn follows(&self, follow: &[Follow]) -> bool {
        self.links.iter().any(|l| follow.contains(&l.1.follows))
    }
    /// One step closer to how it should be.
    pub fn step(&self, live: &Live, facts: &Facts, passed: f64) -> Live {
        let near = |now: f64, to: f64, seconds: f64| {
            let next = now + (to - now) * if seconds <= 0.0 { 1.0 } else { 1.0 - (-passed / seconds).exp() };
            // The last bit nobody can see would go on forever.
            if (to - next).abs() < 0.002 { to } else { next }
        };
        let links: Vec<f64> = self.links.iter().enumerate().map(|(n, (at, link, _))| {
            let to = link.part(*at, facts);
            live.links.get(n).map_or(to, |now| near(*now, to, link.calm))
        }).collect();
        let moods: Vec<f64> = self.moods.iter().enumerate().map(|(n, (_, mood, _))| {
            let to: f64 = if mood.holds(facts) { 1.0 } else { 0.0 };
            let Some(now) = live.moods.get(n) else { return to };
            let step = if mood.seconds <= 0.0 { 1.0 } else { passed / mood.seconds };
            if to > *now { (now + step).min(to) } else { (now - step).max(to) }
        }).collect();
        Live { links, moods }
    }
    /// The layout as it looks right now. Moods come first, and later ones win over earlier ones.
    pub fn dress(&self, layout: &Layout, live: &Live) -> Layout {
        let mut out = layout.clone();
        let mut colors: Vec<(String, String)> = vec![];
        let mut rest: Vec<(String, String)> = vec![];
        let mut now: BTreeMap<&str, Value> = BTreeMap::new();
        let mut put = |path: &str, text: String| if path.starts_with("palette.") { colors.push((path.into(), text)) } else { rest.push((path.into(), text)) };
        for ((_, _, changes), strength) in self.moods.iter().zip(&live.moods).filter(|m| *m.1 > 0.0) {
            // Gentle at both ends.
            let part = strength * strength * (3.0 - 2.0 * strength);
            for (path, normal, becomes) in changes {
                let before = now.get(path.as_str()).unwrap_or(normal).clone();
                let Some(there) = read(normal, becomes) else { continue };
                let between = blend(&before, &there, part);
                put(path, between.write());
                now.insert(path, between);
            }
        }
        for ((_, link, normal), part) in self.links.iter().zip(&live.links) {
            if let Some(text) = link.value(*part, normal) { put(todays_name(link.setting.trim()), text) }
        }
        // A colour of the scheme is one colour everywhere, so those go first and take the others along.
        if !colors.is_empty() {
            let old = out.palette.colors();
            for (path, text) in colors { _ = setting::change(&mut out, &path, &Change::Set(&text)) }
            let new = out.palette.colors();
            rice::recolour(&mut out, &old, &new);
        }
        for (path, text) in rest { _ = setting::change(&mut out, &path, &Change::Set(&text)) }
        out
    }
}
/// How far every link and mood is. This is all that changes while the app moves.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Live {
    pub links: Vec<f64>,
    pub moods: Vec<f64>,
}
impl Live {
    /// Whether anybody could see the difference. Both ends always count, or something would stop just before them.
    pub fn differs(&self, other: &Self) -> bool {
        let far = |a: &[f64], b: &[f64]| a.len() != b.len() || a.iter().zip(b).any(|(a, b)| (a - b).abs() > 0.004 || a != b && b.fract() == 0.0);
        far(&self.links, &other.links) || far(&self.moods, &other.moods)
    }
}

/// A link that changes links would never come to rest, and pages cannot become other pages.
pub fn can_follow(path: &str) -> bool {
    let path = path.trim();
    !path.is_empty() && !["links.", "moods.", "rules.", "keys.", "binds."].iter().any(|no| path.starts_with(no)) && !path.ends_with(".kind") | path.ends_with("back.kind") | path.ends_with("tile.kind") | path.ends_with("touch.kind") | path.ends_with("cursor.kind")
}
/// A written value as the same sort of thing as another one.
pub fn read(like: &Value, text: &str) -> Option<Value> {
    let text = text.trim();
    let same = text == "same";
    Some(match like {
        Value::Color(_) => Value::Color(if same { None } else { Some(Color::parse(text)?) }),
        Value::Number(_) => Value::Number(if same { None } else { Some(text.parse().ok()?) }),
        Value::Flag(_) => Value::Flag(if same { None } else { Some(matches!(text, "on" | "true" | "yes")) }),
        Value::Choice(_, all) => Value::Choice(if same { None } else { Some(all.iter().find(|c| c.0 == text)?.0) }, all),
        Value::Text(_) => Value::Text(if same { None } else { Some(if text.starts_with('"') { serde_json::from_str(text).unwrap_or_else(|_| text.into()) } else { text.into() }) }),
    })
}
/// Numbers and colours go there step by step, everything else changes halfway.
fn blend(from: &Value, to: &Value, part: f64) -> Value {
    match (from, to) {
        (Value::Number(Some(a)), Value::Number(Some(b))) => Value::Number(Some(a + (b - a) * part)),
        (Value::Color(Some(a)), Value::Color(Some(b))) => Value::Color(Some(a.toward(*b, part))),
        _ => if part >= 0.5 { to.clone() } else { from.clone() },
    }
}
/// Takes what was changed while showing a mood out of the setup again and gives it back as a list. Widgets that were
/// added or moved meanwhile stay.
pub fn take_differences(before: &Layout, after: &mut Layout) -> Vec<Tweak> {
    let places = Places::between(before, after);
    let old: BTreeMap<String, Value> = setting::entries(before).into_iter().map(|e| (places.now(&e.path()), e.value)).collect();
    let new: Vec<(String, Value)> = setting::entries(after).into_iter().map(|e| (e.path(), e.value)).filter(|(path, value)| can_follow(path) && old.get(path).is_some_and(|o| o != value)).collect();
    for (path, _) in &new { _ = setting::change(after, path, &Change::Set(&old[path].write())) }
    new.into_iter().map(|(setting, value)| Tweak { setting, becomes: value.write() }).collect()
}
/// Settings are called by their place, and places change when a widget or page is moved.
struct Places {
    old: Vec<(u64, String)>,
    new: BTreeMap<u64, String>,
}
impl Places {
    fn between(before: &Layout, after: &Layout) -> Self {
        let all = |layout: &Layout| -> Vec<(u64, String)> {
            layout.pages.iter().enumerate().flat_map(|(p, page)| std::iter::once((page.id.0, format!("pages.{}.", p + 1))).chain(page.widgets.iter().enumerate().map(move |(w, widget)| (widget.id.0, format!("pages.{}.widgets.{}.", p + 1, w + 1))))).collect()
        };
        Self { old: all(before), new: all(after).into_iter().collect() }
    }
    /// Nothing is left of what was there, so this is another setup, where the same places mean something else.
    fn strangers(&self) -> bool {
        !self.old.iter().any(|o| self.new.contains_key(&o.0))
    }
    /// The same setting's new name, or nothing when it is gone.
    fn now(&self, path: &str) -> String {
        // The widget first, because its page is a part of its place.
        let Some((id, place)) = self.old.iter().filter(|o| path.starts_with(&o.1)).max_by_key(|o| o.1.len()) else { return path.into() };
        self.new.get(id).map_or(String::new(), |to| format!("{to}{}", &path[place.len()..]))
    }
}
/// Lets links and moods go on meaning the same widget after it was moved.
pub fn keep_places(before: &Layout, after: &mut Layout) {
    if after.links.is_empty() && after.moods.is_empty() {
        return;
    }
    let places = Places::between(before, after);
    if places.strangers() {
        return;
    }
    for link in &mut after.links { link.setting = places.now(&link.setting) }
    for tweak in after.moods.iter_mut().flat_map(|m| &mut m.changes) { tweak.setting = places.now(&tweak.setting) }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::desk::{Size, starter};

    fn layout() -> Layout {
        Layout { pages: starter(Size { w: 1180.0, h: 720.0 }), ..Layout::first() }
    }
    fn link(setting: &str, follows: Follow, from: f64, to: f64) -> Link {
        Link { setting: setting.into(), follows, from, to, calm: 0.0, ..Link::default() }
    }
    fn shown(layout: &Layout, facts: &Facts) -> Layout {
        let plan = Plan::of(layout);
        plan.dress(layout, &plan.step(&Live::default(), facts, 0.1))
    }

    #[test]
    fn a_setting_follows_the_music() {
        let mut l = layout();
        l.links = vec![link("theme.radius", Follow::loud, 0.0, 40.0), link("chrome.dots", Follow::song, 0.0, 1.0), Link { color2: Color::hex(0, 1.0), ..link("theme.accent", Follow::loud, 0.0, 1.0) }, link("no.such", Follow::loud, 0.0, 1.0)];
        let now = shown(&l, &Facts { loud: 0.5, position: 0.2, ..Facts::default() });
        assert_eq!((now.theme.radius, now.chrome.dots), (20.0, false));
        assert_eq!(now.theme.accent.to_string(), "#808080");
        // Only what is asked for changes, and what is saved does not.
        assert_eq!(now.back, l.back);
        assert_eq!(l.theme.radius, 24.0);
    }
    #[test]
    fn steps_ends_and_lists() {
        let part = |link: Link, day: f64| link.part(0, &Facts { hour: day * 24.0, ..Facts::default() });
        let day = link("theme.radius", Follow::day, 0.0, 1.0);
        assert_eq!(part(Link { low: 50.0, high: 100.0, ..day.clone() }, 0.25), 0.0);
        assert_eq!(part(Link { low: 50.0, high: 100.0, ..day.clone() }, 0.75), 0.5);
        assert_eq!(part(Link { steps: 2.0, ..day.clone() }, 0.6), 0.5);
        assert_eq!(part(Link { low: 100.0, high: 0.0, ..day.clone() }, 0.25), 0.75);
        let fonts = Link { among: "serif | mono | pixel".into(), ..day };
        assert_eq!(fonts.value(0.5, &Value::Text(None)).as_deref(), Some("mono"));
        assert_eq!(fonts.value(1.0, &Value::Text(None)).as_deref(), Some("pixel"));
    }
    #[test]
    fn a_mood_comes_and_goes() {
        let mut l = layout();
        let night = Mood { name: "night".into(), when: While::hours, from: 22.0, until: 7.0, seconds: 1.0, changes: vec![Tweak { setting: "back.blur".into(), becomes: "40".into() }, Tweak { setting: "theme.titleFont".into(), becomes: "\"mono\"".into() }, Tweak { setting: "theme.border".into(), becomes: "#ff0000".into() }], ..Mood::default() };
        l.moods = vec![night];
        let (late, noon) = (Facts { hour: 23.5, ..Facts::default() }, Facts { hour: 12.0, ..Facts::default() });
        assert_eq!(shown(&l, &late).back.blur, 40.0);
        assert_eq!(shown(&l, &late).theme.titleFont, "mono");
        assert_eq!(shown(&l, &Facts { hour: 6.9, ..Facts::default() }).theme.border, Some(Color::hex(0xff0000, 1.0)));
        assert!(shown(&l, &noon) == l);
        // Halfway there.
        let plan = Plan::of(&l);
        let day = plan.step(&Live::default(), &noon, 0.1);
        let half = plan.step(&day, &late, 0.5);
        assert_eq!(plan.dress(&l, &half).back.blur, 20.0);
        let there = plan.step(&half, &late, 0.6);
        assert!(there.differs(&half) && plan.step(&there, &late, 0.6) == there);
        l.moods[0].not = true;
        assert_eq!(shown(&l, &noon).back.blur, 40.0);
    }
    #[test]
    fn moods_know_what_is_so() {
        let is = |when, about: &str, facts: Facts| Mood { when, about: about.into(), below: 700.0, name: "x".into(), ..Mood::default() }.holds(&facts);
        assert!(is(While::song, "Кино | molchat", Facts { song: "группа крови кино".into(), ..Facts::default() }));
        assert!(!is(While::song, "", Facts { song: "anything".into(), ..Facts::default() }));
        assert!(is(While::page, "Find", Facts { page: "find".into(), ..Facts::default() }));
        assert!(is(While::narrow, "", Facts { width: 600.0, ..Facts::default() }));
        assert!(is(While::called, "", Facts { called: ["x".to_string()].into(), ..Facts::default() }));
        assert!(!is(While::youtube, "", Facts { youtube: true, ..Facts::default() }));
    }
    #[test]
    fn one_scheme_colour_takes_the_others_along() {
        let mut l = layout();
        l.theme.text = l.palette.text;
        l.moods = vec![Mood { when: While::paused, changes: vec![Tweak { setting: "palette.text".into(), becomes: "#00ff00".into() }], ..Mood::default() }];
        assert_eq!(shown(&l, &Facts::default()).theme.text.to_string(), "#00ff00");
    }
    #[test]
    fn showing_it_makes_a_mood() {
        let before = layout();
        let mut after = before.clone();
        after.theme.radius = 3.0;
        after.pages[0].widgets[0].look.border = Some(Color::hex(0x123456, 1.0));
        after.pages[0].widgets.push(Widget::new(WidgetKind::cat));
        // The first widget goes to the end, and is still the same one.
        let first = after.pages[0].widgets.remove(0);
        after.pages[0].widgets.push(first);
        let place = after.pages[0].widgets.len();
        let changes = take_differences(&before, &mut after);
        assert_eq!(changes, [Tweak { setting: "theme.radius".into(), becomes: "3".into() }, Tweak { setting: format!("pages.1.widgets.{place}.look.border"), becomes: "#123456".into() }]);
        assert_eq!((after.theme.radius, after.pages[0].widgets.len()), (before.theme.radius, before.pages[0].widgets.len() + 1));
        let l = Layout { moods: vec![Mood { when: While::paused, changes, ..Mood::default() }], ..after };
        let now = shown(&l, &Facts::default());
        assert!(now.theme.radius == 3.0 && now.pages[0].widgets[place - 1].look.border.is_some() && l.pages[0].widgets[place - 1].look.border.is_none());
    }
    #[test]
    fn a_moved_widget_keeps_its_links() {
        let before = layout();
        let mut after = before.clone();
        after.links = vec![link("pages.1.widgets.1.look.turn", Follow::loud, 0.0, 9.0), link("pages.1.widgets.2.look.turn", Follow::loud, 0.0, 9.0), link("pages.1.back.blur", Follow::loud, 0.0, 9.0), link("theme.radius", Follow::loud, 0.0, 9.0)];
        let widget = after.pages[0].widgets.remove(0);
        after.pages[0].widgets.push(widget);
        let last = after.pages[0].widgets.len();
        after.pages[0].widgets.remove(0);
        keep_places(&before, &mut after);
        let paths: Vec<&str> = after.links.iter().map(|l| l.setting.as_str()).collect();
        // Another setup keeps its own names.
        let mut other = Layout { links: after.links.clone(), ..layout() };
        keep_places(&before, &mut other);
        assert_eq!(other.links, after.links);
        assert_eq!(paths, [&format!("pages.1.widgets.{}.look.turn", last - 1), "", "pages.1.back.blur", "theme.radius"]);
    }
    #[test]
    fn it_never_changes_itself() {
        for path in ["links.1.from", "moods.1.on", "pages.1.widgets.1.kind", ""] { assert!(!can_follow(path), "{path}") }
        for path in ["back.kind", "pages.1.tile.kind", "effects.hue"] { assert!(can_follow(path), "{path}") }
    }
}
