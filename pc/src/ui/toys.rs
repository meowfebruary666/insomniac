//! Clocks, calendars, gauges, what commands say, and the toys everybody runs in a terminal.
use super::css;
use super::parts::*;
use super::widgets::{Filled, date_text, clock_text, length, use_now};
use crate::command;
use crate::model::*;
use crate::notice::Notice;
use crate::setting::Color;
use crate::studio::Studio;
use chrono::{Datelike, Timelike};
use dioxus::prelude::*;
use std::sync::Mutex;
use std::time::{Duration, Instant};

type Time = chrono::DateTime<chrono::Local>;

/// `%H:%M`, the way every bar on Linux writes it. Something that makes no sense gives the usual text instead of a crash.
pub fn written(now: Time, how: &str, usual: impl FnOnce() -> String) -> String {
    use std::fmt::Write;
    let mut out = String::new();
    if how.trim().is_empty() || write!(out, "{}", now.format(how)).is_err() { usual() } else { out }
}
/// "twenty past seven"
fn in_words(hour: u32, minute: u32) -> String {
    const HOURS: [&str; 12] = ["twelve", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven"];
    let near = (minute + 2) / 5 * 5;
    let name = |h: u32| HOURS[(h % 12) as usize];
    let part = |m: u32| ["", "five", "ten", "quarter", "twenty", "twenty-five", "half"][(m / 5) as usize];
    match near {
        0 => format!("{} o'clock", name(hour)),
        60 => format!("{} o'clock", name(hour + 1)),
        m if m <= 30 => format!("{} past {}", part(m), name(hour)),
        m => format!("{} to {}", part(60 - m), name(hour + 1)),
    }
}

#[component]
pub fn Clock(widget: Widget, w: f64, h: f64) -> Element {
    let now = use_now();
    let options = &widget.options;
    let time = || written(now, &options.timeFormat, || clock_text(now, options.day24, options.seconds));
    let date = written(now, &options.dateFormat, || date_text(now));
    let color = |own: Option<Color>, usual: &str| own.map_or(usual.to_string(), css);
    let (hand, second) = (color(options.handColor, "var(--text)"), color(options.secondColor, "var(--accent)"));
    let hour = if options.day24 { now.hour() } else { now.hour12().1 };
    let room = if options.date { h * 0.8 } else { h };
    let words = |text: String, size: f64| rsx! { div { style: "font-size: {size}px;", Words { widget: widget.clone(), part: "time", text, class: "titled" } } };
    let inside = match options.clockStyle {
        ClockStyle::digits => {
            let text = time();
            let long = if options.timeFormat.is_empty() { if options.seconds { 4.6 } else { 2.9 } } else { text.lines().map(|l| l.chars().count()).max().unwrap_or(1) as f64 * 0.6 };
            words(text, (h * if options.date { 0.5 } else { 0.75 }).min(w / long.max(1.0)))
        }
        ClockStyle::stacked => words(format!("{hour:02}\n{:02}", now.minute()), (room * 0.46).min(w / 1.5)),
        ClockStyle::words => rsx! { div { class: "clock-words", {words(in_words(now.hour(), now.minute()), (room * 0.36).min(w / 6.2).max(12.0))} } },
        ClockStyle::hands => {
            let turn = |part: f64| format!("rotate({:.2}deg)", part * 360.0);
            let (s, m) = (now.second() as f64, now.minute() as f64);
            let thick = options.handWidth;
            let ticks = options.ticks.round().max(0.0) as usize;
            let line = |long: f64, wide: f64, color: &str, part: f64| rsx! { line { x1: 50, y1: 56, x2: 50, y2: 50.0 - long, stroke: color.to_string(), stroke_width: wide * thick, stroke_linecap: "round", style: "transform: {turn(part)}; transform-origin: 50px 50px;" } };
            rsx! {
                svg { class: "face", style: "height: {room}px;", view_box: "0 0 100 100",
                    circle { cx: 50, cy: 50, r: 48, fill: color(options.faceColor, "transparent") }
                    for n in 0..ticks { line { key: "{n}", x1: 50, y1: 4, x2: 50, y2: if n * 4 % ticks.max(1) == 0 { 11 } else { 7 }, stroke: hand.clone(), stroke_width: 1.6, opacity: 0.6, style: "transform: {turn(n as f64 / ticks as f64)}; transform-origin: 50px 50px;" } }
                    {line(24.0, 4.4, &hand, ((now.hour() % 12) as f64 + m / 60.0) / 12.0)}
                    {line(36.0, 3.2, &hand, (m + s / 60.0) / 60.0)}
                    if options.seconds { {line(40.0, 1.2, &second, s / 60.0)} }
                    circle { cx: 50, cy: 50, r: 2.6 * thick.max(0.6), fill: second.clone() }
                }
            }
        }
        ClockStyle::rings => {
            let ring = |r: f64, part: f64, color: &str| rsx! { circle { cx: 50, cy: 50, r, fill: "none", stroke: color.to_string(), stroke_width: 5.0 * options.handWidth, stroke_linecap: "round", path_length: 100, stroke_dasharray: "{(part * 100.0).max(0.01)} 100", style: "transition: stroke-dasharray .4s;" } };
            rsx! {
                svg { class: "face", style: "height: {room}px;", view_box: "0 0 100 100",
                    circle { cx: 50, cy: 50, r: 48, fill: color(options.faceColor, "transparent") }
                    g { style: "transform: rotate(-90deg); transform-origin: 50px 50px;",
                        {ring(43.0, (now.hour() as f64 + now.minute() as f64 / 60.0) / 24.0, &hand)}
                        {ring(35.0, now.minute() as f64 / 60.0, &hand)}
                        if options.seconds { {ring(27.0, now.second() as f64 / 60.0, &second)} }
                    }
                }
            }
        }
        ClockStyle::binary => {
            let mut parts = vec![hour, now.minute()];
            if options.seconds { parts.push(now.second()) }
            let columns: Vec<u32> = parts.into_iter().flat_map(|p| [p / 10, p % 10]).collect();
            let size = (room / 5.0).min(w / (columns.len() as f64 * 1.3)).max(4.0);
            rsx! {
                div { class: "binary", style: "--dot: {size * 0.8}px; --on: {second}; --off: {hand};",
                    for (n , value) in columns.into_iter().enumerate() {
                        div { key: "{n}", for bit in [8, 4, 2, 1] { i { key: "{bit}", class: if value & bit > 0 { "on" } } } }
                    }
                }
            }
        }
    };
    rsx! {
        div { class: "clock {options.align.id()}",
            {inside}
            if options.date { Words { widget: widget.clone(), part: "date", text: date, class: "date dim" } }
        }
    }
}

#[component]
pub fn Calendar(widget: Widget, w: f64, h: f64) -> Element {
    let now = use_now().date_naive();
    let options = &widget.options;
    let first = now.with_day(1).unwrap_or(now);
    let before = if options.weekStarts { first.weekday().num_days_from_monday() } else { first.weekday().num_days_from_sunday() };
    let start = first - chrono::Days::new(before as u64);
    let days: Vec<chrono::NaiveDate> = (0..42).filter_map(|n| start.checked_add_days(chrono::Days::new(n))).collect();
    let weeks: Vec<&[chrono::NaiveDate]> = days.chunks(7).filter(|w| w.iter().any(|d| d.month() == now.month())).collect();
    let mark = options.highlight.map(|c| format!("--highlight: {};", css(c))).unwrap_or_default();
    let month = date_text(use_now()).split(' ').nth(1).unwrap_or_default().to_string();
    rsx! {
        div { class: if options.weekNumbers { "calendar numbered" } else { "calendar" }, style: "{mark} --cal: {(w / 21.0).min(h / 14.5).clamp(7.0, 60.0)}px; --row-round: {options.rowCorners}px;",
            div { class: "calendar-month", Words { widget: widget.clone(), part: "month", text: "{month} {now.year()}", class: "titled" } }
            if options.weekNumbers { span {} }
            for day in days.iter().take(7) { Words { key: "name-{day}", widget: widget.clone(), part: "week", text: day.format("%a").to_string().chars().take(2).collect::<String>(), class: "dim small" } }
            for week in weeks {
                if options.weekNumbers { Words { widget: widget.clone(), part: "week", text: week[0].iso_week().week().to_string(), class: "dim small" } }
                for day in week.iter().copied() {
                    div { key: "{day}", class: if day == now { "calendar-day now" } else if day.month() != now.month() { "calendar-day other" } else { "calendar-day" },
                        if day == now { Words { widget: widget.clone(), part: "today", text: day.day().to_string() } } else { Words { widget: widget.clone(), part: "day", text: day.day().to_string() } }
                    }
                }
            }
        }
    }
}

/// How full the disk with insomniac's folder is: gigabytes used and there.
pub fn disk() -> (f64, f64) {
    static KNOWN: Mutex<Option<((f64, f64), Instant)>> = Mutex::new(None);
    let Ok(mut known) = KNOWN.lock() else { return (0.0, 0.0) };
    if let Some((value, when)) = *known && when.elapsed() < Duration::from_secs(60) {
        return value;
    }
    let all = sysinfo::Disks::new_with_refreshed_list();
    let home = std::fs::canonicalize(&*crate::home::HOME).unwrap_or_default().display().to_string().replace(r"\\?\", "");
    let mine = all.iter().filter(|d| home.starts_with(&d.mount_point().display().to_string())).max_by_key(|d| d.mount_point().as_os_str().len());
    let gigabytes = |bytes: u64| bytes as f64 / (1u64 << 30) as f64;
    let value = mine.map_or((0.0, 0.0), |d| (gigabytes(d.total_space().saturating_sub(d.available_space())), gigabytes(d.total_space())));
    *known = Some((value, Instant::now()));
    value
}
/// Percent, when there is a battery at all.
pub fn battery() -> Option<f64> {
    #[cfg(windows)]
    {
        #[repr(C)]
        #[derive(Default)]
        struct Power { line: u8, flag: u8, percent: u8, saver: u8, left: u32, full: u32 }
        #[link(name = "kernel32")]
        unsafe extern "system" { fn GetSystemPowerStatus(status: *mut Power) -> i32; }
        let mut power = Power::default();
        // SAFETY: it fills in the twelve bytes of the struct it is given, which has the layout Windows documents.
        let worked = unsafe { GetSystemPowerStatus(&mut power) } != 0;
        (worked && power.flag & 128 == 0 && power.percent <= 100).then_some(power.percent as f64)
    }
    #[cfg(not(windows))]
    ["BAT0", "BAT1"].iter().find_map(|name| std::fs::read_to_string(format!("/sys/class/power_supply/{name}/capacity")).ok()?.trim().parse().ok())
}
/// How full something is, from 0 to 1, what it is called, and how much that is in words.
fn measured(studio: Studio, of: GaugeOf) -> (f64, &'static str, String) {
    let music = studio.music;
    let percent = |part: f64| format!("{:.0}%", part * 100.0);
    let share = |part: f64, all: f64| if all > 0.0 { (part / all).clamp(0.0, 1.0) } else { 0.0 };
    let now = chrono::Local::now();
    let (part, words) = match of {
        GaugeOf::cpu => { let part = share(super::widgets::machine().0 as f64, 100.0); (part, percent(part)) }
        GaugeOf::memory => { let (_, used, all) = super::widgets::machine(); (share(used, all), format!("{used:.1} GB")) }
        GaugeOf::disk => { let (used, all) = disk(); (share(used, all), format!("{:.0} GB free", all - used)) }
        GaugeOf::battery => battery().map_or((1.0, "plugged in".into()), |p| (p / 100.0, format!("{p:.0}%"))),
        GaugeOf::song => (share((music.time)(), (music.duration)()), length((music.time)())),
        GaugeOf::volume => { let part = share((music.volume)(), 100.0); (part, percent(part)) }
        GaugeOf::day => { let part = share(now.num_seconds_from_midnight() as f64, 86400.0); (part, percent(part)) }
        GaugeOf::year => { let part = share(now.ordinal() as f64, 365.0); (part, percent(part)) }
    };
    let name = match of { GaugeOf::song => "song", GaugeOf::day => "day", GaugeOf::year => "year", other => other.name() };
    (part, name, words)
}

/// One number, drawn. The same in a widget and in a bar.
#[component]
pub fn Gauge(of: GaugeOf, style: GaugeStyle, width: f64, one: Option<Color>, two: Option<Color>, track: Option<Color>, says: String, look: TextLook) -> Element {
    let studio = use_context::<Studio>();
    let id = use_hook(rand::random::<u32>);
    use_now();
    let (part, name, words) = measured(studio, of);
    let mut past = use_hook(|| CopyValue::new((Instant::now() - Duration::from_secs(9), Vec::<f64>::new())));
    if style == GaugeStyle::graph && past.peek().0.elapsed() > Duration::from_millis(900) {
        let mut past = past.write();
        past.0 = Instant::now();
        past.1.push(part);
        let over = past.1.len().saturating_sub(60);
        past.1.drain(..over);
    }
    let full = one.map_or("var(--accent)".to_string(), css);
    let rest = track.map_or("color-mix(in srgb, var(--text) 16%, transparent)".to_string(), css);
    let paint = if two.is_some() { format!("url(#gauge-{id})") } else { full.clone() };
    let second = two.map_or(full.clone(), css);
    let shade = rsx! { defs { linearGradient { id: "gauge-{id}", x1: 0, y1: 1, x2: 1, y2: 0, stop { offset: "0", style: "stop-color: {full};" } stop { offset: "1", style: "stop-color: {second};" } } } };
    let wide = width.clamp(1.0, 60.0);
    let text = says.replace("{value}", &words).replace("{name}", name).replace("{percent}", &format!("{:.0}%", part * 100.0));
    let label = rsx! { if !text.is_empty() { div { class: "gauge-words", Filled { text, look, class: "" } } } };
    let around = |from: f64, all: f64| {
        let r = 50.0 - wide / 2.0;
        rsx! {
            svg { class: "gauge-round", view_box: "0 0 100 100", {shade.clone()}
                g { style: "transform: rotate({from}deg); transform-origin: 50px 50px; fill: none; stroke-width: {wide}; stroke-linecap: round;",
                    circle { cx: 50, cy: 50, r, path_length: 360, stroke: rest.clone(), stroke_dasharray: "{all} 360" }
                    circle { cx: 50, cy: 50, r, path_length: 360, stroke: paint.clone(), stroke_dasharray: "{(all * part).max(0.01)} 360", style: "transition: stroke-dasharray .5s;" }
                }
            }
        }
    };
    match style {
        GaugeStyle::ring => rsx! { div { class: "gauge", {around(-90.0, 360.0)} {label} } },
        GaugeStyle::arc => rsx! { div { class: "gauge", {around(135.0, 270.0)} {label} } },
        GaugeStyle::pie => rsx! { div { class: "gauge upright", div { class: "gauge-pie", style: "background: conic-gradient({full}, {second} {part * 360.0}deg, {rest} {part * 360.0}deg);" } {label} } },
        GaugeStyle::number => rsx! { div { class: "gauge", {label} } },
        GaugeStyle::line => rsx! { div { class: "gauge flat", {label} div { class: "gauge-line", style: "height: {wide}px; background: {rest};", i { style: "width: {part * 100.0}%; background: linear-gradient(90deg, {full}, {second});" } } } },
        GaugeStyle::column => rsx! { div { class: "gauge upright", div { class: "gauge-line", style: "background: {rest};", i { style: "height: {part * 100.0}%; background: linear-gradient(0deg, {full}, {second});" } } {label} } },
        GaugeStyle::blocks => rsx! { div { class: "gauge flat", {label} div { class: "gauge-blocks", style: "height: {wide.max(4.0)}px;", for (n , color) in (0..10).map(|n| if n as f64 >= (part * 10.0).round() { &rest } else if n > 6 { &second } else { &full }).enumerate() { i { key: "{n}", style: "background: {color};" } } } } },
        GaugeStyle::graph => {
            let past = past.peek().1.clone();
            let points: Vec<String> = past.iter().enumerate().map(|(n, v)| format!("{:.1},{:.1}", 100.0 - (past.len() - 1 - n) as f64 * (100.0 / 59.0), 98.0 - v * 94.0)).collect();
            let start = 100.0 - (past.len().max(1) - 1) as f64 * (100.0 / 59.0);
            rsx! {
                div { class: "gauge",
                    svg { class: "gauge-graph", view_box: "0 0 100 100", preserve_aspect_ratio: "none", {shade.clone()}
                        polygon { points: "{start},100 {points.join(\" \")} 100,100", fill: paint.clone(), opacity: 0.3 }
                        polyline { points: points.join(" "), fill: "none", stroke: paint.clone(), stroke_width: 2, vector_effect: "non-scaling-stroke" }
                    }
                    {label}
                }
            }
        }
    }
}

/// What a command answers, again and again.
#[component]
pub fn Output(command: String, every: f64, look: TextLook, class: &'static str) -> Element {
    let mut said = use_signal(String::new);
    let studio = use_context::<Studio>();
    let order = command.clone();
    use_future(move || {
        let order = order.clone();
        async move {
            loop {
                if command::allowed(&order) {
                    let new = command::output(order.clone()).await;
                    if *said.peek() != new { said.set(new) }
                }
                tokio::time::sleep(Duration::from_secs_f64(every.clamp(1.0, 86400.0))).await;
            }
        }
    });
    if command.trim().is_empty() {
        return rsx! { Line { look, text: "…", class } };
    }
    if !command::allowed(&command) {
        return rsx! { button { class: "link words", title: command.clone(), onclick: move |e| { e.stop_propagation(); command::ask(command.clone()) }, {studio.music.word(Notice::waiting, &[])} } };
    }
    rsx! { Line { look, text: said(), class } }
}

/// page.js plays with these.
#[component]
pub fn Toy(widget: Widget) -> Element {
    let o = &widget.options;
    let one = o.toyColor.map_or("var(--accent)".into(), css);
    let two = o.toyColor2.map_or("var(--text)".into(), css);
    rsx! { canvas { class: "toy", style: "color: {one}; caret-color: {two};", "data-kind": o.toy.id(), "data-size": o.toySize, "data-speed": o.toySpeed, "data-text": o.toyText.clone(), "data-music": o.toyMusic } }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn times_in_words() {
        assert_eq!([in_words(7, 20), in_words(7, 58), in_words(23, 45), in_words(0, 1), in_words(12, 33)], ["twenty past seven", "eight o'clock", "quarter to twelve", "twelve o'clock", "twenty-five to one"]);
        let now = chrono::Local::now();
        assert_eq!(written(now, "%Q %", || "usual".into()), "usual");
        assert_eq!(written(now, "%Y", String::new), now.year().to_string());
    }
}
