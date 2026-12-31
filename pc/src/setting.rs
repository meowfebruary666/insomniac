//! Every setting is described once, where it is declared. The editor, the searchable list and the
//! text config are all made from that, so nothing can be customisable in one and missing in another.
use std::collections::BTreeMap;
use std::fmt::Write as _;

pub type Choices = &'static [(&'static str, &'static str)];

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Color {
    pub r: f64,
    pub g: f64,
    pub b: f64,
    pub a: f64,
}
impl Default for Color {
    fn default() -> Self {
        Self::hex(0xffffff, 1.0)
    }
}
impl Color {
    pub const fn new(r: f64, g: f64, b: f64, a: f64) -> Self {
        Self { r, g, b, a }
    }
    pub const fn hex(hex: u32, a: f64) -> Self {
        Self::new((hex >> 16 & 255) as f64 / 255.0, (hex >> 8 & 255) as f64 / 255.0, (hex & 255) as f64 / 255.0, a)
    }
    pub fn parse(text: &str) -> Option<Self> {
        let digits = text.strip_prefix('#')?;
        if !matches!(digits.len(), 6 | 8) || !digits.bytes().all(|b| b.is_ascii_hexdigit()) {
            return None;
        }
        let number = u32::from_str_radix(digits, 16).ok()?;
        Some(if digits.len() == 6 { Self::hex(number, 1.0) } else { Self::hex(number >> 8, (number & 255) as f64 / 255.0) })
    }
    pub fn solid(self) -> String {
        let two = |part: f64| (part.clamp(0.0, 1.0) * 255.0).round() as u8;
        format!("#{:02x}{:02x}{:02x}", two(self.r), two(self.g), two(self.b))
    }
    pub fn with(self, a: f64) -> Self {
        Self { a, ..self }
    }
    pub fn shade(self, part: f64) -> Self {
        Self::new(self.r * part, self.g * part, self.b * part, self.a)
    }
    pub fn toward(self, other: Self, part: f64) -> Self {
        let one = |a: f64, b: f64| a + (b - a) * part;
        Self::new(one(self.r, other.r), one(self.g, other.g), one(self.b, other.b), one(self.a, other.a))
    }
    pub fn luminance(self) -> f64 {
        let linear = |v: f64| if v <= 0.04045 { v / 12.92 } else { ((v + 0.055) / 1.055).powf(2.4) };
        0.2126 * linear(self.r) + 0.7152 * linear(self.g) + 0.0722 * linear(self.b)
    }
    /// Black or white, whichever reads better on this colour.
    pub fn ink(self) -> Self {
        if self.luminance() > 0.179 { Self::hex(0x141315, 1.0) } else { Self::hex(0xffffff, 1.0) }
    }
}
impl std::fmt::Display for Color {
    fn fmt(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result {
        f.write_str(&self.solid())?;
        if self.a < 0.999 { write!(f, "{:02x}", (self.a.clamp(0.0, 1.0) * 255.0).round() as u8) } else { Ok(()) }
    }
}

/// What a setting holds. `None` follows the theme.
#[derive(Clone, Debug, PartialEq)]
pub enum Value {
    Color(Option<Color>),
    Number(Option<f64>),
    Flag(Option<bool>),
    Text(Option<String>),
    Choice(Option<&'static str>, Choices),
}
impl Value {
    pub fn write(&self) -> String {
        match self {
            Value::Color(Some(color)) => color.to_string(),
            Value::Number(Some(number)) => short(*number),
            Value::Flag(Some(flag)) => if *flag { "on" } else { "off" }.into(),
            Value::Text(Some(text)) => serde_json::to_string(text).unwrap_or_default(),
            Value::Choice(Some(name), _) => (*name).into(),
            _ => "same".into(),
        }
    }
}
pub fn short(number: f64) -> String {
    let round = (number * 1e5).round() / 1e5;
    format!("{}", if round == 0.0 { 0.0 } else { round })
}

#[derive(Clone, Debug, PartialEq)]
pub struct Entry {
    pub section: String,
    pub key: String,
    pub value: Value,
    pub optional: bool,
    /// Its name in the editor.
    pub label: String,
    pub range: Option<(f64, f64)>,
}
impl Entry {
    pub fn path(&self) -> String {
        format!("{}.{}", self.section, self.key)
    }
    /// The last part of the key, which is the setting itself.
    pub fn leaf(&self) -> &str {
        self.key.rsplit('.').next().unwrap_or(&self.key)
    }
}

/// Walks through the settings and remembers where it is.
#[derive(Default)]
pub struct Walk {
    pub path: Vec<String>,
    cut: usize,
    optional: bool,
    label: &'static str,
    range: Option<(f64, f64)>,
    pub out: Vec<Entry>,
}
impl Walk {
    /// Starts somewhere inside the setup.
    pub fn at(path: &str) -> Self {
        let path: Vec<String> = path.split('.').map(String::from).collect();
        Self { cut: path.len(), path, ..Self::default() }
    }
    pub fn leaf(&mut self, value: Value) {
        let (section, key) = (self.path[..self.cut].join("."), self.path[self.cut..].join("."));
        let label = if self.label.is_empty() { self.path.last().cloned().unwrap_or_default() } else { self.label.into() };
        self.out.push(Entry { section, key, value, optional: self.optional, label, range: self.range });
    }
    pub fn field(&mut self, name: &str, label: &'static str, range: Option<(f64, f64)>, value: &impl Setting) {
        let before = (self.cut, self.optional, self.label, self.range);
        if self.path.is_empty() {
            self.cut = 1;
        }
        (self.optional, self.label, self.range) = (false, label, range);
        self.path.push(name.into());
        value.walk(self);
        self.path.pop();
        (self.cut, self.optional, self.label, self.range) = before;
    }
}

pub enum Change<'a> {
    /// The text after the equals sign.
    Set(&'a str),
    Add,
    Remove,
    /// Swap with the one this many places further.
    Move(isize),
}
pub type Done = Result<(), String>;

pub trait Setting: Clone + PartialEq {
    const LEAF: bool = false;
    fn walk(&self, walk: &mut Walk);
    /// How an optional setting without a value looks.
    fn missing(_: &mut Walk) {}
    fn change(&mut self, keys: &[&str], change: &Change) -> Done;
    /// The same shape with nothing customised, to see what the user changed.
    fn plain(&self, normal: &Self) -> Self {
        normal.clone()
    }
    /// What is set here, and for the rest what is said for all things of its sort.
    fn over(&self, base: &Self, normal: &Self) -> Self {
        if self == normal { base.clone() } else { self.clone() }
    }
}

fn unknown(keys: &[&str]) -> Done {
    Err(format!("there is no setting called {}", keys.join(".")))
}
fn raw<'a>(keys: &[&str], change: &Change<'a>) -> Result<&'a str, String> {
    match change {
        Change::Set(raw) if keys.is_empty() => Ok(raw),
        _ => Err(format!("there is no setting called {}", keys.join("."))),
    }
}

impl Setting for f64 {
    const LEAF: bool = true;
    fn walk(&self, walk: &mut Walk) {
        walk.leaf(Value::Number(Some(*self)));
    }
    fn missing(walk: &mut Walk) {
        walk.leaf(Value::Number(None));
    }
    fn change(&mut self, keys: &[&str], change: &Change) -> Done {
        let raw = raw(keys, change)?;
        let number: f64 = raw.parse().map_err(|_| format!("needs a number, not {raw}"))?;
        // Past this nothing on a screen makes sense, and drawing it could take all the memory.
        *self = if number.is_finite() { number.clamp(-100_000.0, 100_000.0) } else { return Err("needs a normal number".into()) };
        Ok(())
    }
}
impl Setting for bool {
    const LEAF: bool = true;
    fn walk(&self, walk: &mut Walk) {
        walk.leaf(Value::Flag(Some(*self)));
    }
    fn missing(walk: &mut Walk) {
        walk.leaf(Value::Flag(None));
    }
    fn change(&mut self, keys: &[&str], change: &Change) -> Done {
        *self = match raw(keys, change)? {
            "on" | "true" | "yes" => true,
            "off" | "false" | "no" => false,
            other => return Err(format!("can be on or off, not {other}")),
        };
        Ok(())
    }
}
impl Setting for String {
    const LEAF: bool = true;
    fn walk(&self, walk: &mut Walk) {
        walk.leaf(Value::Text(Some(self.clone())));
    }
    fn missing(walk: &mut Walk) {
        walk.leaf(Value::Text(None));
    }
    fn change(&mut self, keys: &[&str], change: &Change) -> Done {
        let raw = raw(keys, change)?;
        *self = if raw.starts_with('"') { serde_json::from_str(raw).unwrap_or_else(|_| raw.into()) } else { raw.into() };
        Ok(())
    }
}
impl Setting for Color {
    const LEAF: bool = true;
    fn walk(&self, walk: &mut Walk) {
        walk.leaf(Value::Color(Some(*self)));
    }
    fn missing(walk: &mut Walk) {
        walk.leaf(Value::Color(None));
    }
    fn change(&mut self, keys: &[&str], change: &Change) -> Done {
        let raw = raw(keys, change)?;
        *self = Color::parse(raw).ok_or_else(|| format!("needs a colour like #ffaa00, not {raw}"))?;
        Ok(())
    }
}
impl<T: Setting + Default> Setting for Option<T> {
    const LEAF: bool = T::LEAF;
    fn walk(&self, walk: &mut Walk) {
        walk.optional = true;
        match self {
            Some(some) => some.walk(walk),
            None => T::missing(walk),
        }
    }
    fn change(&mut self, keys: &[&str], change: &Change) -> Done {
        if keys.is_empty() && matches!(change, Change::Set("same") | Change::Remove) {
            *self = None;
            return Ok(());
        }
        if keys.is_empty() && matches!(change, Change::Add) {
            *self = Some(T::default());
            return Ok(());
        }
        let mut new = self.clone().unwrap_or_default();
        new.change(keys, change)?;
        *self = Some(new);
        Ok(())
    }
    fn plain(&self, normal: &Self) -> Self {
        if T::LEAF { normal.clone() } else { self.as_ref().map(|some| some.plain(&T::default())) }
    }
}
impl<T: Setting + Default> Setting for Vec<T> {
    fn walk(&self, walk: &mut Walk) {
        let before = walk.cut;
        walk.cut = walk.path.len() + 1;
        for (at, item) in self.iter().enumerate() {
            walk.path.push((at + 1).to_string());
            item.walk(walk);
            walk.path.pop();
        }
        walk.cut = before;
    }
    fn change(&mut self, keys: &[&str], change: &Change) -> Done {
        let Some((first, rest)) = keys.split_first() else {
            return if matches!(change, Change::Add) { self.push(T::default()); Ok(()) } else { unknown(keys) };
        };
        // One past the end adds a new one.
        let Some(at) = first.parse::<usize>().ok().and_then(|n| n.checked_sub(1)).filter(|at| *at <= self.len()) else { return unknown(keys) };
        if rest.is_empty() {
            match change {
                Change::Remove if at < self.len() => drop(self.remove(at)),
                Change::Move(by) if at < self.len() => {
                    let to = (at as isize + by).clamp(0, self.len() as isize - 1) as usize;
                    let item = self.remove(at);
                    self.insert(to, item);
                }
                _ => return unknown(keys),
            }
            return Ok(());
        }
        if at < self.len() {
            return self[at].change(rest, change);
        }
        let mut new = T::default();
        new.change(rest, change)?;
        self.push(new);
        Ok(())
    }
    fn plain(&self, _: &Self) -> Self {
        self.iter().map(|item| item.plain(&T::default())).collect()
    }
}
impl<T: Setting + Default> Setting for BTreeMap<String, T> {
    fn walk(&self, walk: &mut Walk) {
        for (key, item) in self {
            walk.path.push(key.clone());
            item.walk(walk);
            walk.path.pop();
        }
    }
    fn change(&mut self, keys: &[&str], change: &Change) -> Done {
        let Some((first, rest)) = keys.split_first() else { return unknown(keys) };
        if rest.is_empty() && matches!(change, Change::Remove | Change::Set("same")) {
            self.remove(*first);
            return Ok(());
        }
        let mut new = self.get(*first).cloned().unwrap_or_default();
        new.change(rest, change)?;
        self.insert((*first).into(), new);
        Ok(())
    }
    fn plain(&self, _: &Self) -> Self {
        if T::LEAF { Self::new() } else { self.iter().map(|(key, item)| (key.clone(), item.plain(&T::default()))).collect() }
    }
    fn over(&self, base: &Self, _: &Self) -> Self {
        let mut all = base.clone();
        for (key, item) in self {
            let new = all.get(key).map_or_else(|| item.clone(), |old| item.over(old, &T::default()));
            all.insert(key.clone(), new);
        }
        all
    }
}

/// Tells widgets and pages apart while the app runs. It is not a setting, so it never shows up anywhere.
#[derive(Clone, Copy, Debug)]
pub struct Id(pub u64);
impl Default for Id {
    fn default() -> Self {
        static NEXT: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(1);
        Self(NEXT.fetch_add(1, std::sync::atomic::Ordering::Relaxed))
    }
}
impl PartialEq for Id {
    fn eq(&self, _: &Self) -> bool {
        true
    }
}
impl Setting for Id {
    const LEAF: bool = true;
    fn walk(&self, _: &mut Walk) {}
    fn change(&mut self, keys: &[&str], _: &Change) -> Done {
        unknown(keys)
    }
}

/// Declares a group of settings: `name: type = default, "label" in low..high;`
#[macro_export]
macro_rules! settings {
    ($($(#[$doc:meta])* pub struct $name:ident { $($(#[$fdoc:meta])* $field:ident: $type:ty = $default:expr $(, $label:literal $(in $low:literal..$high:literal)?)?;)* })*) => {$(
        $(#[$doc])*
        #[derive(Clone, Debug, PartialEq)]
        pub struct $name { $($(#[$fdoc])* pub $field: $type,)* }
        impl Default for $name {
            fn default() -> Self { Self { $($field: $default,)* } }
        }
        impl $crate::setting::Setting for $name {
            fn walk(&self, walk: &mut $crate::setting::Walk) {
                $(walk.field(stringify!($field), concat!("", $($label)?), $crate::settings!(@range $($($low, $high)?)?), &self.$field);)*
            }
            fn change(&mut self, keys: &[&str], change: &$crate::setting::Change) -> $crate::setting::Done {
                match keys.split_first() {
                    $(Some((&stringify!($field), rest)) => self.$field.change(rest, change),)*
                    _ => Err(format!("there is no setting called {}", keys.join("."))),
                }
            }
            fn plain(&self, normal: &Self) -> Self {
                Self { $($field: $crate::setting::Setting::plain(&self.$field, &normal.$field),)* }
            }
            fn over(&self, base: &Self, normal: &Self) -> Self {
                Self { $($field: $crate::setting::Setting::over(&self.$field, &base.$field, &normal.$field),)* }
            }
        }
    )*};
    (@range) => { None };
    (@range $low:literal, $high:literal) => { Some(($low as f64, $high as f64)) };
}

/// Declares a setting that is one of a few: `name = "label"`. The first one is the default.
#[macro_export]
macro_rules! choices {
    ($($(#[$doc:meta])* pub enum $name:ident { $first:ident = $flabel:literal $(, $case:ident = $label:literal)* $(,)? })*) => {$(
        $(#[$doc])*
        #[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, PartialOrd, Ord)]
        pub enum $name { #[default] $first, $($case,)* }
        #[allow(dead_code)]
        impl $name {
            pub const ALL: &'static [Self] = &[Self::$first, $(Self::$case,)*];
            pub const NAMES: $crate::setting::Choices = &[(stringify!($first), $flabel), $((stringify!($case), $label),)*];
            pub fn id(self) -> &'static str { Self::NAMES[self as usize].0 }
            pub fn name(self) -> &'static str { Self::NAMES[self as usize].1 }
            pub fn from_id(id: &str) -> Option<Self> { Self::ALL.iter().copied().find(|c| c.id() == id) }
        }
        impl $crate::setting::Setting for $name {
            const LEAF: bool = true;
            fn walk(&self, walk: &mut $crate::setting::Walk) { walk.leaf($crate::setting::Value::Choice(Some(self.id()), Self::NAMES)); }
            fn missing(walk: &mut $crate::setting::Walk) { walk.leaf($crate::setting::Value::Choice(None, Self::NAMES)); }
            fn change(&mut self, keys: &[&str], change: &$crate::setting::Change) -> $crate::setting::Done {
                let $crate::setting::Change::Set(raw) = change else { return Err("this is one setting, not a list".into()) };
                if !keys.is_empty() { return Err(format!("there is no setting called {}", keys.join("."))) }
                *self = Self::from_id(raw).ok_or_else(|| format!("can be: {}", Self::NAMES.iter().map(|n| n.0).collect::<Vec<_>>().join(", ")))?;
                Ok(())
            }
        }
    )*};
}

/// Reads without listening and without holding on. Passing `*signal.peek()` to something that writes the
/// same signal crashes, because the borrow lasts until the whole call is over.
pub trait Now<T> {
    fn now(&self) -> T;
}
impl<T: Copy + 'static, S: dioxus::signals::ReadableExt<Target = T>> Now<T> for S {
    fn now(&self) -> T {
        *self.peek()
    }
}

/// `chrome.dots` switches between on and off, `theme.radius = 0 | 12 | 30` goes on to the next of these.
pub fn swap(all: &mut impl Setting, text: &str) -> Done {
    let (path, values) = text.split_once('=').map_or((text.trim(), ""), |(p, v)| (p.trim(), v.trim()));
    let path = crate::model::todays_name(path);
    let now = entries(all).into_iter().find(|e| e.path() == path).ok_or_else(|| format!("there is no setting called {path}"))?.value;
    let choices: Vec<String> = match (&now, values) {
        (_, v) if !v.is_empty() => v.split('|').map(|v| v.trim().to_string()).collect(),
        (Value::Flag(_), _) => vec!["on".into(), "off".into()],
        (Value::Choice(_, all), _) => all.iter().map(|c| c.0.to_string()).collect(),
        _ => return Err(format!("say between what, like {path} = 1 | 2")),
    };
    let same = |v: &str| v.trim_matches('"') == now.write().trim_matches('"');
    let next = choices.iter().position(|c| same(c)).map_or(0, |at| (at + 1) % choices.len());
    let mut copy = all.clone();
    let wrong = apply(&format!("{path} = {}", choices[next]), &mut copy);
    if let Some(first) = wrong.into_iter().next() { return Err(first.text) }
    *all = copy;
    Ok(())
}

// MARK: The whole setup as text

pub fn entries(all: &impl Setting) -> Vec<Entry> {
    let mut walk = Walk::default();
    all.walk(&mut walk);
    walk.out
}
pub fn change(all: &mut impl Setting, path: &str, change: &Change) -> Done {
    all.change(&crate::model::todays_name(path).split('.').collect::<Vec<_>>(), change)
}

/// These lines are always written, so everything in a list has at least one.
const MUST: [&str; 7] = ["name", "at", "kind", "touch", "keys", "when", "action"];

/// `all` also lists what was never changed. `title` says in words what a section is about.
pub fn text<T: Setting + Default>(setup: &T, all: bool, title: impl Fn(&str) -> String) -> String {
    let normal: BTreeMap<String, Value> =
        if all { BTreeMap::new() } else { entries(&setup.plain(&T::default())).into_iter().map(|e| (e.path(), e.value)).collect() };
    let (mut out, mut section) = (String::new(), String::new());
    for entry in entries(setup) {
        // A background of its own that is still plain has to be written too, or it would be gone after the next start.
        let must = MUST.contains(&entry.key.as_str()) && entry.section.contains('.') || entry.key == "back.kind";
        if !all && !must && normal.get(&entry.path()) == Some(&entry.value) {
            continue;
        }
        if entry.section != section {
            let gap = if section.is_empty() { "" } else { "\n" };
            section = entry.section.clone();
            _ = writeln!(out, "{gap}[{section}]  # {}", title(&section));
        }
        _ = write!(out, "{} = {}", entry.key, entry.value.write());
        if let Value::Choice(_, names) = entry.value
            && (all || names.len() <= 8)
        {
            _ = write!(out, "  # {}", names.iter().map(|n| n.0).collect::<Vec<_>>().join(" "));
        }
        out.push('\n');
    }
    out
}

#[derive(Clone, Debug, PartialEq)]
pub struct Problem {
    pub line: usize,
    pub text: String,
}

/// Reads a config on top of what is there. A few lines are enough: everything not mentioned stays as it is.
pub fn apply(text: &str, setup: &mut impl Setting) -> Vec<Problem> {
    let (mut problems, mut section) = (vec![], String::new());
    for (at, line) in text.lines().enumerate() {
        let line = uncommented(line);
        if line.is_empty() {
            continue;
        }
        if let Some(name) = line.strip_prefix('[').and_then(|l| l.strip_suffix(']')) {
            section = name.trim().into();
            continue;
        }
        let Some((key, value)) = line.split_once('=') else {
            problems.push(Problem { line: at + 1, text: "this needs a name, an = and a value".into() });
            continue;
        };
        let (key, value) = (key.trim(), value.trim());
        let path = if section.is_empty() { key.into() } else { format!("{section}.{key}") };
        if let Some(lines) = crate::model::todays_lines(&path, value) {
            for (path, value) in lines { _ = change(setup, &path, &Change::Set(&value)) }
            continue;
        }
        if let Err(why) = change(setup, &path, &Change::Set(value)) {
            problems.push(Problem { line: at + 1, text: if why.starts_with("there is") { format!("there is no setting called {path}") } else { format!("{key} {why}") } });
        }
    }
    problems
}
/// Cuts off a comment, but not a colour or a # inside quotes.
fn uncommented(line: &str) -> &str {
    let (mut quoted, mut skip, mut last) = (false, false, ' ');
    for (at, letter) in line.char_indices() {
        if skip {
            skip = false;
        } else if quoted && letter == '\\' {
            skip = true;
        } else if letter == '"' {
            quoted = !quoted;
        } else if letter == '#' && !quoted && last.is_whitespace() {
            let word = line[at..].split_whitespace().next().unwrap_or("");
            if Color::parse(word).is_none() || !line[..at].trim_end().ends_with('=') {
                return line[..at].trim();
            }
        }
        last = letter;
    }
    line.trim()
}
