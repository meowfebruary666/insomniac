use super::parts::*;
use super::dress;
use super::toys::{Calendar, Clock, Gauge, Output, battery, disk, written};
use super::{WindowButtons, css};
use crate::anim;
use crate::home;
use crate::model::*;
use crate::model::Action;
use crate::notice::Notice;
use crate::player::{Row, State};
use crate::queue::Repeat;
use crate::setting::{Color, Now};
use crate::studio::Studio;
use dioxus::desktop::window;
use dioxus::prelude::*;
use serde_json::json;
use std::time::Duration;

pub fn time_now() -> (u32, u32) {
    use chrono::Timelike;
    let now = chrono::Local::now();
    (now.hour(), now.minute())
}
pub fn length(seconds: f64) -> String {
    let all = if seconds.is_finite() { seconds.max(0.0) as u64 } else { 0 };
    if all >= 3600 { format!("{}:{:02}:{:02}", all / 3600, all / 60 % 60, all % 60) } else { format!("{}:{:02}", all / 60, all % 60) }
}

#[component]
pub fn WidgetBody(widget: Widget, w: f64, h: f64) -> Element {
    match widget.kind {
        WidgetKind::search => rsx! { Search { widget } },
        WidgetKind::songs => rsx! { Songs { widget } },
        WidgetKind::player => rsx! { Player { widget, w, h } },
        WidgetKind::cover => rsx! { Cover { widget } },
        WidgetKind::title => rsx! { Title { widget } },
        WidgetKind::lyrics => rsx! { Sung { widget } },
        WidgetKind::controls => rsx! { Controls { widget, w, h } },
        WidgetKind::button => {
            let steps = widget.options.steps.clone();
            let studio = use_context::<Studio>();
            let symbol = steps.first().map_or("circle", |s| face(studio, s.action));
            let name = if widget.name.is_empty() { steps.first().map_or("button", |s| s.action.name()).to_string() } else { widget.name.clone() };
            rsx! { div { class: "middle", Press { look: look(&widget, "button"), symbol, label: name, size: w.min(h) * 0.92, onclick: move |_| studio.run(&steps) } } }
        }
        WidgetKind::seek => rsx! { div { class: "seek padded", Seek { widget } } },
        WidgetKind::volume => rsx! { div { class: "seek padded", Volume { widget } } },
        WidgetKind::shelf => rsx! { Shelf { widget, tall: h > 110.0 } },
        WidgetKind::text => rsx! { div { class: "free-text {widget.options.align.id()}", Filled { text: widget.options.text.clone(), look: widget.options.texts.get("text").cloned().unwrap_or_default(), class: "big" } } },
        WidgetKind::bars => rsx! { div { class: "sound-widget", Sound { options: widget.options.clone(), color: None } } },
        WidgetKind::fetch => rsx! { Fetch { widget } },
        WidgetKind::picture => rsx! { Picture { widget } },
        WidgetKind::clock => rsx! { Clock { widget, w, h } },
        WidgetKind::shape => rsx! {},
        WidgetKind::calendar => rsx! { Calendar { widget, w, h } },
        WidgetKind::gauge => {
            let o = &widget.options;
            rsx! { div { class: "gauge-widget", Gauge { of: o.gaugeOf, style: o.gauge, width: o.gaugeWidth, one: o.gaugeColor, two: o.gaugeColor2, track: o.gaugeTrack, says: o.gaugeText.clone(), look: o.texts.get("value").cloned().unwrap_or_default() } } }
        }
        WidgetKind::terminal => {
            let studio = use_context::<Studio>();
            let look = crate::term::look(&studio.layout.read(), &widget);
            rsx! { div { class: "terminal", "data-term": widget.id.0, "data-look": look, "data-shortcuts": widget.options.terminal.shortcuts } }
        }
        WidgetKind::output => {
            let o = &widget.options;
            let (command, every) = (o.command.clone(), o.every);
            rsx! { div { class: "output {o.align.id()}", for command in [command] { Output { key: "{command}{every}", command, every, look: o.texts.get("text").cloned().unwrap_or_default(), class: "said" } } } }
        }
        WidgetKind::cat => {
            let studio = use_context::<Studio>();
            let awake = if studio.music.playing() { "awake" } else { "asleep" };
            rsx! { div { class: "cat-widget {awake}", Cat { fur: widget.options.fur, lines: widget.options.catLines } } }
        }
        WidgetKind::panel => rsx! { Dock { tall: matches!(widget.edge, Edge::left | Edge::right) || h > w, widget, w, h } },
        // Its own sealed page: it can run scripts, but not reach the app or the user's files.
        WidgetKind::code => rsx! { iframe { class: "code", "sandbox": "allow-scripts", srcdoc: "<!doctype html><meta name=color-scheme content='light dark'><style>body{{margin:0}}</style>{widget.options.code}" } },
    }
}

fn look(widget: &Widget, id: &str) -> ButtonLook {
    widget.options.buttons.get(id).cloned().unwrap_or_default()
}
/// Buttons that show what is going on have two faces.
fn face(studio: Studio, action: Action) -> &'static str {
    match action {
        Action::play if (studio.music.state)() != State::Paused => "pause",
        Action::repeat if studio.music.queue.read().repeat == Repeat::One => "repeat-1",
        Action::mute if (studio.music.muted)() => "volume-off",
        other => other.icon(),
    }
}
fn is_on(studio: Studio, action: Action) -> bool {
    let music = studio.music;
    match action {
        Action::shuffle => music.queue.read().shuffled,
        Action::repeat => music.queue.read().repeat != Repeat::Off,
        Action::like => music.track().is_some_and(|t| music.likes(&t.id)),
        Action::mute => (music.muted)(),
        _ => false,
    }
}

#[component]
fn Search(widget: Widget) -> Element {
    let studio = use_context::<Studio>();
    let music = studio.music;
    let mut query = use_signal(String::new);
    let typed = widget.options.texts.get("typed").map(text_style).unwrap_or_default();
    let go = move || {
        let text = query.peek().clone();
        if !studio.layout.peek().pages.iter().flat_map(|p| &p.widgets).any(|w| w.kind == WidgetKind::songs) {
            music.say(Notice::needList, &[]);
        }
        dioxus::core::spawn_forever(music.search(text));
    };
    let glass = look(&widget, "search");
    rsx! {
        label { class: "search padded",
            if !glass.hidden {
                span { class: "search-symbol", style: glass.color.map(|c| format!("color: {};", css(c))), Symbol { name: glass.symbol.unwrap_or("search".into()) } }
            }
            TextBox { class: "words", style: typed, value: "{query}", placeholder: widget.word("placeholder"), put: move |text| query.set(text), enter: move |()| go() }
            if (music.searching)() {
                span { class: "busy", Symbol { name: "loader-circle" } }
            } else if !query.read().is_empty() {
                button { class: "plain", aria_label: "Clear", onclick: move |_| query.set(String::new()), Symbol { name: "x" } }
            }
        }
    }
}
/// `Key` is both a keyboard shortcut of ours and a key of the page.
use dioxus::html::input_data::keyboard_types::Key;

#[component]
fn Songs(widget: Widget) -> Element {
    let studio = use_context::<Studio>();
    let music = studio.music;
    let list = widget.options.list.unwrap_or((music.shelf)());
    let rows = music.rows(list);
    let options = &widget.options;
    let note = match list {
        Library::search if (music.searching)() => music.word(Notice::searching, &[]),
        Library::search if !music.note.read().is_empty() => music.note.read().clone(),
        Library::search if rows.is_empty() && music.found.read().is_empty() => music.word(Notice::searchFirst, &[]),
        Library::liked if rows.is_empty() => music.word(Notice::noLiked, &[]),
        Library::recent if rows.is_empty() => music.word(Notice::noRecent, &[]),
        Library::queue if rows.is_empty() => music.word(Notice::noQueue, &[]),
        _ => String::new(),
    };
    let mut only = music.only;
    let mut style = format!("--row: {}; --row-gap: {}px; --row-round: {}px; --columns: {}; --art: {}px;", options.rowSize, options.rowGap, options.rowCorners, options.columns.round().max(1.0), options.artSize);
    if let Some(color) = options.stripe { style += &format!("--stripe: {};", css(color)) }
    if let Some(color) = options.rowLine { style += &format!("--row-line: {};", css(color)) }
    if let Some(color) = options.markColor { style += &format!("--mark: {};", css(color)) }
    let kind = format!("as-{} mark-{}{}{}{}", options.rows.id(), options.mark.id(), part(options.stripe.is_some(), " striped", ""), part(options.rowLine.is_some(), " lined", ""), part(options.artRight, " art-right", ""));
    if let Some(color) = options.highlight { style += &format!("--highlight: {};", css(color)) }
    if let Some(round) = options.artRadius { style += &format!("--art-round: {round}px;") }
    let more = look(&widget, "more");
    let more_style = [("color", more.color), ("background", more.fill)].into_iter().filter_map(|(name, c)| Some(format!("{name}: {};", css(c?)))).collect::<String>();
    let filter = options.texts.get("filter").cloned().unwrap_or_default();
    rsx! {
        div { class: "songs {kind}", style,
            if options.heading { div { class: "heading",
                Words { widget: widget.clone(), part: "heading", text: widget.word(list.id()), class: "titled" }
                if list == Library::search && options.showFilter && !music.found.read().is_empty() && !filter.hidden {
                    select {
                        class: "words dim",
                        style: text_style(&filter),
                        aria_label: "Source",
                        onchange: move |e| only.set(Only::from_id(&e.value()).unwrap_or_default()),
                        for one in Only::ALL.iter().copied() {
                            option { value: one.id(), selected: only() == one, "{one.name()}" }
                        }
                    }
                }
            } }
            if !note.is_empty() { Words { widget: widget.clone(), part: "note", text: note, class: "dim note" } }
            div { class: "rows",
                for (at , row) in rows.into_iter().enumerate() {
                    SongRow { key: "{row.track.id}-{row.entry.unwrap_or(at as u64)}", widget: widget.clone(), row, list, nth: at }
                }
                if list == Library::search && !more.hidden && !music.rest.read().is_empty() && !music.found.read().is_empty() {
                    button { class: "wide more-songs", style: more_style, disabled: (music.searching)(), onclick: move |_| { dioxus::core::spawn_forever(async move { _ = music.search_more().await }); },
                        Symbol { name: if (music.searching)() { "loader-circle".to_string() } else { more.symbol.clone().unwrap_or("search-plus".into()) } }
                        {music.word(if (music.searching)() { Notice::searching } else { Notice::searchMore }, &[])}
                    }
                }
            }
        }
    }
}
#[component]
fn SongRow(widget: Widget, row: Row, list: Library, nth: usize) -> Element {
    let studio = use_context::<Studio>();
    let music = studio.music;
    let track = row.track.clone();
    let playing = music.queue.read().current().is_some_and(|e| e.track.id == track.id) && row.entry.is_none();
    let liked = music.likes(&track.id);
    let (this, liker, adder) = (row.clone(), track.clone(), track.clone());
    let time = if track.preview { "preview".to_string() } else { length(track.duration) };
    let options = &widget.options;
    let (made, mut style) = surface(&options.rowBox);
    let mut class = format!("row moves {made}{}", if playing { " now" } else { "" });
    dress::state('o', &options.rowOn, &mut class, &mut style);
    dress::state('h', &options.rowHover, &mut class, &mut style);
    {
        let layout = studio.layout.read();
        style += &anim::style(&layout, &[], &layout.motion.rows, nth);
    }
    let effect = dress::Dress::new(&options.artEffect, options.artRadius.unwrap_or(10.0)).whole(vec![]);
    rsx! {
        div {
            class,
            style,
            role: "button",
            tabindex: 0,
            onclick: move |_| music.play(&this, list),
            onkeydown: {
                let row = row.clone();
                move |e| if e.key() == Key::Enter { music.play(&row, list) }
            },
            if options.numbers { span { class: "row-number dim small words", "{nth + 1}" } }
            if options.showArt { Art { address: if options.rows == RowStyle::list { track.thumb.clone() } else { track.art.clone() }, style: effect } }
            div { class: "names",
                Words { widget: widget.clone(), part: "title", text: track.title.clone() }
                Words { widget: widget.clone(), part: "artist", text: track.credits(), class: "dim small" }
            }
            Words { widget: widget.clone(), part: "time", text: time, class: "dim small" }
            div { class: "row-buttons", onclick: |e| e.stop_propagation(),
                Press { look: look(&widget, "like"), symbol: "heart", label: if liked { "Unlike" } else { "Like" }, size: 32.0, on: liked, onclick: move |_| music.toggle_like(&liker) }
                if let Some(entry) = row.entry {
                    Press { look: look(&widget, "remove"), symbol: "x", label: "Remove from up next", size: 32.0, onclick: move |_| { let mut queue = music.queue; queue.write().remove(entry) } }
                } else {
                    Press { look: look(&widget, "add"), symbol: "list-plus", label: "Add to up next", size: 32.0, onclick: move |_| music.add(adder.clone()) }
                }
            }
        }
    }
}

#[component]
fn Transport(widget: Widget, size: f64, all: bool) -> Element {
    let studio = use_context::<Studio>();
    let on = (studio.music.state)() != State::Paused;
    let own = look(&widget, "play");
    // The second face shares the first one's colours.
    let play = if on { ButtonLook { symbol: look(&widget, "pause").symbol, ..own } } else { own };
    let press = move |action| move |_| studio.act(&Step::new(action));
    rsx! {
        if all { Press { look: look(&widget, "shuffle"), symbol: "shuffle", label: "Shuffle", size: size * 0.72, on: is_on(studio, Action::shuffle), onclick: press(Action::shuffle) } }
        Press { look: look(&widget, "back"), symbol: "skip-back", label: "Previous", size: size * 0.78, onclick: press(Action::back) }
        Press { look: play, symbol: if on { "pause" } else { "play" }, label: if on { "Pause" } else { "Play" }, size, main: true, onclick: press(Action::play) }
        Press { look: look(&widget, "next"), symbol: "skip-forward", label: "Next", size: size * 0.78, onclick: press(Action::next) }
        if all { Press { look: look(&widget, "repeat"), symbol: face(studio, Action::repeat), label: "Repeat", size: size * 0.72, on: is_on(studio, Action::repeat), onclick: press(Action::repeat) } }
    }
}
#[component]
fn Controls(widget: Widget, w: f64, h: f64) -> Element {
    rsx! { div { class: "controls", Transport { widget, size: h.min(w / 5.2).max(20.0), all: true } } }
}

#[component]
fn Player(widget: Widget, w: f64, h: f64) -> Element {
    let studio = use_context::<Studio>();
    let music = studio.music;
    let track = music.track();
    let title = track.as_ref().map_or_else(|| widget.word("empty"), |t| t.title.clone());
    let artist = track.as_ref().map_or_else(|| widget.word("emptyArtist"), |t| t.artist.clone());
    let options = &widget.options;
    let wide = w > 620.0;
    let round = options.artRadius.map(|r| format!("--art-round: {r}px;")).unwrap_or_default();
    let size = (h * 0.6).clamp(28.0, 64.0);
    let like = track.clone();
    rsx! {
        div { class: if wide { "player wide" } else { "player" }, style: "{round} --h: {h}px;",
            div { class: "now-playing",
                if options.showArt { Art { address: track.as_ref().map(|t| t.thumb.clone()).unwrap_or_default(), style: dress::Dress::new(&options.artEffect, options.artRadius.unwrap_or(10.0)).whole(vec![]) } }
                div { class: "names",
                    Words { widget: widget.clone(), part: "title", text: title }
                    Words { widget: widget.clone(), part: "artist", text: artist, class: "dim small" }
                }
                if let Some(track) = like {
                    Press { look: look(&widget, "like"), symbol: "heart", label: "Like", size: 34.0, on: is_on(studio, Action::like), onclick: move |_| music.toggle_like(&track) }
                }
            }
            div { class: "transport",
                div { class: "controls", Transport { widget: widget.clone(), size: if options.showBar && wide { size * 0.82 } else { size }, all: wide } }
                if options.showBar && wide { div { class: "seek", Seek { widget: widget.clone() } } }
            }
            if options.showVolume && wide { div { class: "seek side", Volume { widget: widget.clone() } } }
        }
    }
}

#[component]
fn Seek(widget: Widget) -> Element {
    let music = use_context::<Studio>().music;
    let mut held = use_signal(|| None::<f64>);
    let (time, most) = (held().unwrap_or((music.time)()), (music.duration)());
    rsx! {
        Words { widget: widget.clone(), part: "now", text: length(time), class: "dim small time" }
        Bar { look: widget.options.bar.clone(), at: time, most, label: "Progress", moving: move |v| held.set(Some(v)), moved: move |v| { held.set(None); music.seek(v) } }
        Words { widget: widget.clone(), part: "left", text: length(most), class: "dim small time" }
    }
}
#[component]
fn Volume(widget: Widget) -> Element {
    let studio = use_context::<Studio>();
    let music = studio.music;
    let at = if (music.muted)() { 0.0 } else { (music.volume)() };
    let symbol = match at { 0.0 => "volume-off", v if v < 50.0 => "volume-1", _ => "volume-2" };
    rsx! {
        Press { look: look(&widget, "volume"), symbol, label: "Mute", size: 32.0, onclick: move |_| music.mute() }
        Bar { look: widget.options.bar.clone(), at, most: 100.0, label: "Volume", moving: move |v| music.set_volume(v), moved: move |_| music.keep_volume() }
    }
}

#[component]
fn Cover(widget: Widget) -> Element {
    let studio = use_context::<Studio>();
    let art = studio.music.track().map(|t| t.art).unwrap_or_default();
    let options = &widget.options;
    let spin = options.spin;
    let class = format!("cover moves{}{}", if spin { " record" } else { "" }, if spin && !studio.music.playing() { " still" } else { "" });
    let layout = studio.layout.read();
    let mut style = format!("--turn-long: {}s; --hole: {}%; {}", options.spinSeconds, options.hole, anim::style(&layout, &[], &layout.motion.cover, 0));
    if let Some(round) = options.artRadius { style += &format!("border-radius: {round}px;") }
    if options.reflect > 0.0 { style += &format!("-webkit-box-reflect: below 4px linear-gradient(transparent {}%, #0006);", 100.0 - options.reflect * 60.0) }
    let beat = if options.beat > 0.0 { format!("--pulse: {}; animation: pulsing .62s ease-in-out infinite alternate var(--beat, paused);", 1.0 + options.beat * 0.09) } else { String::new() };
    let effect = dress::Dress::new(&options.artEffect, options.artRadius.unwrap_or(12.0)).whole(vec![]);
    let pile = options.pileUp.round().max(0.0) as usize;
    let next: Vec<String> = if pile > 0 { studio.music.rows(Library::queue).into_iter().take(pile).map(|r| r.track.art).collect() } else { vec![] };
    rsx! {
        div { class: "cover-place", style: beat,
            for (n , art) in next.into_iter().enumerate().rev() { div { key: "pile-{n}", class: "pile", style: "--nth: {(n + 1) as f64 * (3.0 / pile as f64).min(1.0)};", Art { address: art } } }
            div { class, style,
                Art { address: art, style: effect }
                if spin && options.grooves > 0.0 { div { class: "grooves", style: "opacity: {options.grooves};" } }
            }
            if options.arm { svg { class: part(studio.music.playing(), "arm on", "arm"), view_box: "0 0 100 100", dangerous_inner_html: "<circle cx='88' cy='12' r='7'/><path d='M88 12L80 52L64 70' /><path d='M67 66l-6 7' class='needle'/>" } }
        }
    }
}
#[component]
fn Title(widget: Widget) -> Element {
    let track = use_context::<Studio>().music.track();
    let (title, artist) = track.map_or_else(|| (widget.word("empty"), widget.word("emptyArtist")), |t| (t.title, t.artist));
    rsx! {
        div { class: "song-title {widget.options.align.id()}",
            Words { widget: widget.clone(), part: "title", text: title, class: "titled big" }
            Words { widget: widget.clone(), part: "artist", text: artist, class: "dim" }
        }
    }
}
/// `rsx!` turns an inline if with words into an owned text, and the names of parts are fixed ones.
fn part(is: bool, yes: &'static str, no: &'static str) -> &'static str {
    if is { yes } else { no }
}
/// The line being sung, or what to say instead.
pub fn sung(studio: Studio, shift: f64) -> Option<(usize, String)> {
    studio.music.want_lyrics();
    let lyrics = studio.music.lyrics.read();
    let lyrics = lyrics.as_ref()?;
    lyrics.line((studio.music.time)() - shift).map(|at| (at, lyrics.synced[at].1.clone()))
}
#[component]
fn Sung(widget: Widget) -> Element {
    let studio = use_context::<Studio>();
    let music = studio.music;
    let id = widget.id.0;
    let mut options = use_signal(|| widget.options.clone());
    if *options.peek() != widget.options {
        options.set(widget.options.clone());
    }
    let at = use_memo(move || sung(studio, options.read().lyricsShift).map(|l| l.0));
    use_effect(move || {
        let (at, playing, options) = (at(), music.playing(), options.read());
        let lyrics = music.lyrics.read();
        let Some(lyrics) = lyrics.as_ref().filter(|l| !l.synced.is_empty()) else { return };
        let line = |n: usize| format!("lyric-{id}-{n}");
        let order = match options.lyricsMove {
            LineMove::still => return,
            LineMove::lines => json!({ "center": line(at.unwrap_or(0)), "at": options.lyricsAt, "seconds": options.lyricsSeconds }),
            // On its way to the next line for as long as this one is sung.
            LineMove::flow => {
                let next = at.map_or(0, |at| (at + 1).min(lyrics.synced.len() - 1));
                let left = (lyrics.synced[next].0 + options.lyricsShift - music.time.now()).clamp(0.3, 60.0);
                json!({ "center": line(next), "at": options.lyricsAt, "seconds": if playing { left } else { 0.0 }, "even": true, "stop": !playing })
            }
        };
        studio.page_order(order);
    });
    let lyrics = music.lyrics.read();
    let options = &widget.options;
    let align = options.align.id();
    let quiet = |text: String| rsx! { div { class: "lyrics alone {align}", Words { widget: widget.clone(), part: "rest", text, class: "dim" } } };
    if music.queue.read().current().is_none() {
        return quiet(widget.word("empty"));
    }
    let Some(lyrics) = lyrics.as_ref() else { return quiet(music.word(Notice::lyricsLoading, &[])) };
    if let Some(missing) = lyrics.missing {
        return quiet(music.word(missing, &[]));
    }
    if lyrics.guessed && !options.lyricsGuess {
        return rsx! { div { class: "lyrics {align}", p { Words { widget: widget.clone(), part: "rest", text: lyrics.plain.clone(), class: "lines" } } } };
    }
    let now = at();
    let moves = anim::style(&studio.layout.read(), &options.lines, &[], 0);
    // How long the line takes, for colouring it while it is sung.
    let lasts = now.map_or(0.0, |at| lyrics.synced.get(at + 1).map_or(music.duration.now(), |l| l.0) - lyrics.synced[at].0).clamp(0.3, 20.0);
    let fill = if options.lyricsFill { "sung" } else { "" };
    if options.oneLine {
        let line = now.map_or("♪".into(), |at| lyrics.synced[at].1.clone());
        return rsx! {
            div { class: "lyrics alone {align}",
                for now in [now] {
                    div { key: "{now:?}", class: "one-line moves {fill}", style: "--lasts: {lasts}s; {moves}", Words { widget: widget.clone(), part: "now", text: if line.is_empty() { "♪".into() } else { line.clone() } } }
                }
            }
        };
    }
    let style = format!(
        "--line-gap: {}px; --line-big: {}; --line-show: {}; --line-blur: {}px; --lasts: {lasts}s; --line-move: {}s; --above: {}%; --below: {}%;{}",
        options.lyricsGap, options.lyricsBig, options.lyricsShow, options.lyricsBlur, options.lyricsSeconds.min(1.0),
        options.lyricsAt.clamp(0.0, 1.0) * 100.0, 100.0 - options.lyricsAt.clamp(0.0, 1.0) * 100.0,
        if options.lyricsTilt > 0.0 { format!("transform: perspective(500px) rotateX({}deg); transform-origin: 50% 100%;", options.lyricsTilt) } else { String::new() }
    );
    let fade = if options.lyricsFade { "fades" } else { "" };
    let shift = options.lyricsShift;
    rsx! {
        div { class: "lyrics synced {fade} {align}", style, "data-lyrics": id,
            div { class: "lyrics-space" }
            for (n , (time , line)) in lyrics.synced.iter().enumerate() {
                p {
                    key: "{n}",
                    id: "lyric-{id}-{n}",
                    class: if now == Some(n) { "now moves {fill}" },
                    style: if now == Some(n) { moves.clone() },
                    onclick: {
                        let time = *time;
                        move |_| { music.seek((time + shift).max(0.0)) }
                    },
                    Words { widget: widget.clone(), part: part(now == Some(n), "now", "rest"), text: if line.is_empty() { "♪".to_string() } else { line.clone() } }
                }
            }
            div { class: "lyrics-space after" }
        }
    }
}

#[component]
fn Shelf(widget: Widget, tall: bool) -> Element {
    let mut shelf = use_context::<Studio>().music.shelf;
    let style = widget.options.highlight.map(|c| format!("--highlight: {};", css(c))).unwrap_or_default();
    let round = format!("--row-round: {}px;", widget.options.rowCorners);
    rsx! {
        div { class: if tall { "shelf tall" } else { "shelf" }, style: "{style}{round}",
            for library in Library::ALL.iter().copied() {
                {
                    let (on, look) = (shelf() == library, look(&widget, library.id()));
                    let ink = look.color.map(|c| format!("color: {};", css(c))).unwrap_or_default();
                    let fill = look.fill.map(|c| format!("background: {};", css(c))).unwrap_or_default();
                    let (made, mut style) = surface(&widget.options.rowBox);
                    let mut class = format!("tab {made}{}", if on { " on" } else { "" });
                    dress::state('o', &widget.options.rowOn, &mut class, &mut style);
                    dress::state('h', &widget.options.rowHover, &mut class, &mut style);
                    rsx! {
                        if !look.hidden {
                            button { class: "{class}", style: "{style}{fill}", title: library.name(), onclick: move |_| shelf.set(library),
                                span { style: "{ink} --size: {look.size};", class: "tab-symbol", Symbol { name: look.symbol.clone().unwrap_or(library.icon().to_string()) } }
                                if widget.options.showLabels { Words { widget: widget.clone(), part: part(on, "on", "off"), text: widget.word(library.id()) } }
                            }
                        }
                    }
                }
            }
        }
    }
}

#[component]
fn Picture(widget: Widget) -> Element {
    let fit = if widget.options.fill { "cover" } else { "contain" };
    match widget.options.file.as_deref().filter(|f| !f.is_empty()) {
        None => rsx! { div { class: "middle dim", Symbol { name: "image-plus" } } },
        Some(file) if home::is_video(file) => rsx! { video { class: "picture", style: "object-fit: {fit};", src: home::address(file), autoplay: true, muted: true, r#loop: true } },
        Some(file) => rsx! { img { class: "picture", style: "object-fit: {fit};", src: home::address(file), alt: "", draggable: false } },
    }
}

/// Wakes up every second, for clocks.
pub fn use_now() -> chrono::DateTime<chrono::Local> {
    let mut now = use_signal(chrono::Local::now);
    use_future(move || async move {
        loop {
            tokio::time::sleep(Duration::from_millis(1000 - chrono::Local::now().timestamp_subsec_millis().min(999) as u64)).await;
            now.set(chrono::Local::now());
        }
    });
    now()
}
pub fn clock_text(now: chrono::DateTime<chrono::Local>, day24: bool, seconds: bool) -> String {
    use chrono::Timelike;
    let hour = if day24 { format!("{:02}", now.hour()) } else { now.hour12().1.to_string() };
    let end = if day24 { "" } else if now.hour12().0 { " pm" } else { " am" };
    if seconds { format!("{hour}:{:02}:{:02}{end}", now.minute(), now.second()) } else { format!("{hour}:{:02}{end}", now.minute()) }
}
pub fn date_text(now: chrono::DateTime<chrono::Local>) -> String {
    use chrono::Datelike;
    const MONTHS: [&str; 12] = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
    const DAYS: [&str; 7] = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"];
    format!("{}, {} {}", DAYS[now.weekday().num_days_from_monday() as usize], MONTHS[now.month0() as usize], now.day())
}
// MARK: Panels

#[component]
pub fn Dock(widget: Widget, w: f64, h: f64, tall: bool) -> Element {
    let studio = use_context::<Studio>();
    let thick = if tall { w } else { h };
    let options = &widget.options;
    let pieces = options.modules.iter().cloned().enumerate();
    // Runs of pieces that share an island. A stretching gap is always between two.
    let mut runs: Vec<(bool, Vec<(usize, Module)>)> = vec![];
    for (at, module) in pieces {
        let gap = module.kind == ModuleKind::gap;
        match runs.last_mut() {
            Some((false, run)) if !gap && options.islands != Islands::pieces => run.push((at, module)),
            _ => runs.push((gap, vec![(at, module)])),
        }
    }
    let (made, island) = surface(&options.island);
    let between = options.between.clone();
    let count = options.modules.len();
    // A line between two pieces, but not next to a gap or at the ends.
    let gaps: Vec<bool> = options.modules.iter().map(|m| m.kind == ModuleKind::gap).collect();
    let parted = move |at: usize| !between.is_empty() && at + 1 < count && !gaps[at] && !gaps[at + 1];
    let grows = if options.magnify > 1.0 && !(studio.arranging)() { " grows" } else { "" };
    let loose = matches!(options.islands, Islands::none);
    rsx! {
        div {
            class: if tall { "dock tall {options.islands.id()}{grows}" } else { "dock {options.islands.id()}{grows}" },
            style: "gap: {options.moduleGap}px; --thick: {thick}px; --island: {options.islandGap}px; --grow: {options.magnify};",
            for (gap , run) in runs {
                if gap || loose {
                    for (at , module) in run {
                        Piece { key: "{at}-{module.kind.id()}", widget: widget.clone(), module, thick }
                        if parted(at) { Line { key: "between-{at}", look: options.betweenLook.clone(), text: options.between.clone(), class: "between" } }
                    }
                } else {
                    div { key: "island-{run[0].0}", class: "island {made}", style: "gap: {options.moduleGap}px; {island}",
                        for (n , (at , module)) in run.clone().into_iter().enumerate() {
                            Piece { key: "{at}-{module.kind.id()}", widget: widget.clone(), module, thick: thick - 6.0 }
                            if n + 1 < run.len() && parted(at) { Line { key: "between-{at}", look: options.betweenLook.clone(), text: options.between.clone(), class: "between" } }
                        }
                    }
                }
            }
        }
    }
}
/// A piece in its own little box, and what the mouse does on it.
#[component]
fn Piece(widget: Widget, module: Module, thick: f64) -> Element {
    let studio = use_context::<Studio>();
    let (made, mut style) = surface(&module.surface);
    let mut class = format!("piece {made}");
    dress::state('h', &module.hover, &mut class, &mut style);
    // Nothing of its own: then it is as if this box was not there.
    if style.is_empty() && module.kind != ModuleKind::gap && widget.options.magnify <= 1.0 { class += " none" }
    if module.kind == ModuleKind::gap { class += " gap" }
    let wheel = !module.upSteps.is_empty() || !module.downSteps.is_empty();
    let clicks = module.kind != ModuleKind::button && !module.steps.is_empty();
    let (left, right, up, down) = (module.steps.clone(), module.rightSteps.clone(), module.upSteps.clone(), module.downSteps.clone());
    let menu = !right.is_empty();
    let mut turned = use_hook(|| CopyValue::new(std::time::Instant::now() - Duration::from_secs(1)));
    rsx! {
        div {
            class, style,
            "data-wheel": if wheel { Some("true") } else { None },
            onclick: move |_| if clicks { studio.run(&left) },
            oncontextmenu: move |e| if menu { e.prevent_default(); e.stop_propagation(); studio.run(&right) },
            onwheel: move |e| if wheel && turned.peek().elapsed() > Duration::from_millis(60) {
                turned.set(std::time::Instant::now());
                studio.run(if e.delta().strip_units().y < 0.0 { &up } else { &down })
            },
            // With the bar on top switched off, the window can still be moved by an empty place in a panel.
            onmousedown: move |_| if module.kind == ModuleKind::gap && !clicks && !(studio.arranging)() { window().drag() },
            ondoubleclick: move |_| if module.kind == ModuleKind::gap && !clicks { window().toggle_maximized() },
            Inner { widget, module: module.clone(), thick }
        }
    }
}
#[component]
fn Inner(widget: Widget, module: Module, thick: f64) -> Element {
    let studio = use_context::<Studio>();
    let music = studio.music;
    let size = (thick * 0.72).clamp(12.0, 60.0);
    // `{}` in the user's own way of writing it stands for what would be there anyway.
    let words = |text: String, class: &'static str| {
        if module.format.is_empty() { rsx! { Line { look: module.look.clone(), text, class } } } else { rsx! { Filled { text: module.format.replace("{}", &text.replace('{', "(").replace('}', ")")), look: module.look.clone(), class } } }
    };
    let fixed = format!("width: {}px;", module.width);
    match module.kind {
        ModuleKind::button => {
            let steps = module.steps.clone();
            let first = steps.first().map(|s| s.action);
            let symbol = first.map_or("circle", |a| face(studio, a));
            rsx! { Press { look: module.button.clone(), symbol, label: first.map_or("nothing yet", |a| a.name()), size, on: first.is_some_and(|a| is_on(studio, a)), onclick: move |_| studio.run(&steps) } }
        }
        ModuleKind::song => words(music.track().map_or_else(|| widget.word("empty"), |t| t.title), "song-name"),
        ModuleKind::artist => words(music.track().map(|t| t.artist).unwrap_or_default(), "song-name dim"),
        ModuleKind::cover => rsx! { div { class: "dock-art", style: "width: {size}px; height: {size}px;", Art { address: music.track().map(|t| t.thumb).unwrap_or_default() } } },
        ModuleKind::lyric => {
            let line = sung(studio, 0.0).map(|l| l.1).filter(|l| !l.is_empty()).unwrap_or("♪".into());
            words(line, "song-name")
        }
        ModuleKind::played => words(length((music.time)()), "time"),
        ModuleKind::left => words(format!("-{}", length((music.duration)() - (music.time)())), "time"),
        ModuleKind::upNext => words(music.rows(Library::queue).first().map_or("nothing".into(), |r| r.track.title.clone()), "song-name dim"),
        ModuleKind::progress => rsx! { div { class: "dock-bar", style: fixed, Bar { look: widget.options.bar.clone(), at: (music.time)(), most: (music.duration)(), label: "Progress", moving: |_| {}, moved: move |v| music.seek(v) } } },
        ModuleKind::volume => rsx! { div { class: "dock-bar seek", style: fixed, Volume { widget: widget.clone() } } },
        ModuleKind::pages => rsx! { Switcher { module: module.clone() } },
        ModuleKind::clock => rsx! { Ticker { look: module.look.clone(), date: false, format: module.format.clone() } },
        ModuleKind::date => rsx! { Ticker { look: module.look.clone(), date: true, format: module.format.clone() } },
        ModuleKind::text => rsx! { Filled { text: module.text.clone(), look: module.look.clone(), class: "" } },
        ModuleKind::tiling => {
            let kind = studio.layout.read().pages.get((studio.page)()).map(|p| p.tile.kind).unwrap_or_default();
            let sign = match kind { TileKind::free => "><>", TileKind::stack => "[S]", TileKind::main => "[]=", TileKind::columns => "|||", TileKind::grid => "###", TileKind::spiral => "[@]", TileKind::strip => "<->", TileKind::single => "[M]", TileKind::centre => "|M|", TileKind::rows => "===", TileKind::whirl => "(@)", TileKind::deck => "[D]", TileKind::tabs => "[T]", TileKind::zoom => "(O)" };
            let next = move |_| studio.act(&Step::new(Action::tiling));
            rsx! { button { class: "plain-words", title: kind.name(), onclick: next, {words(sign.into(), "time")} } }
        }
        ModuleKind::widgets => {
            let at = (studio.page)();
            let all: Vec<(u64, &'static str, String)> = studio.placed(at).iter().map(|p| (p.widget.id.0, p.widget.kind.icon(), p.widget.label().to_string())).collect();
            rsx! {
                div { class: "switcher tasks", style: text_style(&module.look),
                    for (id , symbol , name) in all {
                        button { key: "{id}", class: if studio.in_front(at) == Some(id) { "on" }, title: name.clone(), onclick: move |_| studio.to_front(id), Symbol { name: symbol } if module.width > 60.0 { "{name}" } }
                    }
                }
            }
        }
        ModuleKind::line => rsx! { i { class: "line-between", style: module.look.color.map(|c| format!("background: {};", css(c))) } },
        ModuleKind::output => rsx! { for command in [module.text.clone()] { Output { key: "{command}{module.every}", command, every: module.every, look: module.look.clone(), class: "said" } } },
        ModuleKind::gauge => {
            let round = matches!(module.gauge, GaugeStyle::ring | GaugeStyle::arc | GaugeStyle::pie | GaugeStyle::column);
            let place = if round { format!("width: {size}px; height: {size}px;") } else { format!("width: {}px; height: {size}px;", module.width) };
            rsx! { div { class: "dock-gauge", style: place, Gauge { of: module.of, style: module.gauge, width: if round { 13.0 } else { 6.0 }, one: module.look.color, two: module.look.color2, track: None, says: module.format.clone(), look: TextLook { color2: None, color: None, ..module.look.clone() } } } }
        }
        ModuleKind::bars => rsx! { div { class: "dock-sound", style: fixed, Sound { options: widget.options.clone(), color: module.look.color } } },
        ModuleKind::window => rsx! { WindowButtons {} },
        ModuleKind::gap => rsx! {},
    }
}
/// The pages as numbers, dots, names or whatever the user draws for them.
#[component]
fn Switcher(module: Module) -> Element {
    let studio = use_context::<Studio>();
    let (pages, open) = (studio.pages(), (studio.page)());
    let own: Vec<String> = module.pagesOwn.split_whitespace().map(String::from).collect();
    let sign = |n: usize, at: usize| match module.pagesShow {
        PagesShow::numbers => (n + 1).to_string(),
        PagesShow::names => studio.layout.read().pages[at].name.clone(),
        PagesShow::roman => ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"].get(n).map_or((n + 1).to_string(), |r| r.to_string()),
        PagesShow::kanji => ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十"].get(n).map_or((n + 1).to_string(), |r| r.to_string()),
        PagesShow::dots | PagesShow::lines => String::new(),
        // Two symbols are for the open page and the others, more are one for each.
        PagesShow::own => match own.len() { 0 => "●".into(), 1 => own[0].clone(), 2 => own[usize::from(at != open)].clone(), count => own[n % count].clone() },
    };
    rsx! {
        div { class: "switcher show-{module.pagesShow.id()}", style: text_style(&module.look),
            for (n , at) in pages.into_iter().enumerate() {
                button { key: "{at}", class: if at == open { "on" }, title: studio.layout.read().pages[at].name.clone(), onclick: move |_| studio.go(at), {sign(n, at)} }
            }
        }
    }
}
/// Text with things like {song} or {cpu} in it, which are filled in and stay up to date.
#[component]
pub fn Filled(text: String, look: TextLook, class: &'static str) -> Element {
    if text.contains('{') { rsx! { Live { text, look, class } } } else { rsx! { Line { text, look, class } } }
}
#[component]
fn Live(text: String, look: TextLook, class: &'static str) -> Element {
    let studio = use_context::<Studio>();
    use_now();
    let text = fill_in(studio, &text);
    rsx! { Line { look, text, class } }
}
/// What can stand in braces, and what it is about.
pub const FACTS: [(&str, &str); 33] = [
    ("song", "song"), ("artist", "artist"), ("line", "line being sung"), ("played", "time played"), ("left", "time left"), ("length", "song length"), ("source", "where it plays from"), ("volume", "volume"),
    ("liked", "how many songs you like"), ("queue", "how many songs are up next"), ("time", "time"), ("seconds", "time with seconds"), ("date", "date"), ("weekday", "day of the week"), ("day", "day"), ("month", "month"),
    ("cpu", "processor"), ("memory", "memory"), ("uptime", "how long the computer is on"), ("open", "how long insomniac is open"), ("rice", "rice or theme"), ("colours", "colour scheme"), ("tiling", "tiling"), ("font", "font"), ("version", "version"),
    ("next", "next song"), ("page", "name of the page"), ("widgets", "how many widgets are on it"), ("theme", "theme"), ("disk", "disk"), ("battery", "battery"), ("system", "Windows or Linux, and which"), ("computer", "name of the computer"),
];
fn fact(studio: Studio, name: &str) -> Option<String> {
    use chrono::Datelike;
    let (music, now) = (studio.music, chrono::Local::now());
    let track = || music.track();
    let long = |seconds: u64| match (seconds / 86400, seconds / 3600 % 24, seconds / 60 % 60) { (0, 0, m) => format!("{m} min"), (0, h, m) => format!("{h} h {m} min"), (d, h, _) => format!("{d} d {h} h") };
    Some(match name {
        "song" => track().map_or("nothing".into(), |t| t.title),
        "artist" => track().map_or("nobody".into(), |t| t.artist),
        "line" => sung(studio, 0.0).map(|l| l.1).filter(|l| !l.is_empty()).unwrap_or("♪".into()),
        "played" => length((music.time)()),
        "left" => length((music.duration)() - (music.time)()),
        "length" => length((music.duration)()),
        "source" => music.source().map_or("nowhere".into(), |s| s.name().into()),
        "volume" => format!("{}%", (music.volume)().round()),
        "liked" => music.liked.read().len().to_string(),
        "queue" => music.rows(Library::queue).len().to_string(),
        "time" => clock_text(now, true, false),
        "seconds" => clock_text(now, true, true),
        "date" => date_text(now),
        "weekday" => date_text(now).split(',').next().unwrap_or_default().into(),
        "month" => date_text(now).split(' ').nth(1).unwrap_or_default().into(),
        "day" => now.day().to_string(),
        "cpu" => format!("{:.0}%", machine().0),
        "memory" => { let (_, used, all) = machine(); format!("{used:.1} / {all:.0} GB") }
        "uptime" => long(sysinfo::System::uptime()),
        "open" => long(OPENED.elapsed().as_secs()),
        "rice" => studio.layout.read().theme.name.clone(),
        "colours" => studio.layout.read().palette.name.clone(),
        "tiling" => { let layout = studio.layout.read(); layout.pages.get((studio.page)()).map_or("none", |p| if p.tile.kind == TileKind::free { "by hand" } else { p.tile.kind.name() }).into() }
        "font" => studio.layout.read().theme.bodyFont.trim_start_matches("file:").into(),
        "next" => music.rows(Library::queue).first().map_or("nothing".into(), |r| r.track.title.clone()),
        "page" => studio.layout.read().pages.get((studio.page)()).map(|p| p.name.clone()).unwrap_or_default(),
        "widgets" => studio.layout.read().pages.get((studio.page)()).map_or(0, |p| p.widgets.len()).to_string(),
        "theme" => studio.layout.read().theme.name.clone(),
        "disk" => { let (used, all) = disk(); format!("{used:.0} / {all:.0} GB") }
        "battery" => battery().map_or("plugged in".into(), |p| format!("{p:.0}%")),
        "system" => sysinfo::System::long_os_version().unwrap_or_default(),
        "computer" => sysinfo::System::host_name().unwrap_or_default(),
        "version" => env!("CARGO_PKG_VERSION").into(),
        _ => return None,
    })
}
pub static OPENED: std::sync::LazyLock<std::time::Instant> = std::sync::LazyLock::new(std::time::Instant::now);
/// How busy the computer is: percent, and gigabytes used and there.
pub fn machine() -> (f32, f64, f64) {
    use std::sync::Mutex;
    use std::time::Instant;
    static KNOWN: Mutex<Option<(sysinfo::System, Instant)>> = Mutex::new(None);
    let Ok(mut known) = KNOWN.lock() else { return (0.0, 0.0, 0.0) };
    let (system, when) = known.get_or_insert_with(|| (sysinfo::System::new(), Instant::now() - Duration::from_secs(9)));
    if when.elapsed() > Duration::from_millis(1800) {
        system.refresh_cpu_usage();
        system.refresh_memory();
        *when = Instant::now();
    }
    let gigabytes = |bytes: u64| bytes as f64 / (1u64 << 30) as f64;
    (system.global_cpu_usage(), gigabytes(system.used_memory()), gigabytes(system.total_memory()))
}
pub fn fill_in(studio: Studio, text: &str) -> String {
    let (mut out, mut rest) = (String::new(), text);
    while let Some((before, after)) = rest.split_once('{') {
        out += before;
        match after.split_once('}').and_then(|(name, after)| Some((fact(studio, name)?, after))) {
            Some((value, after)) => (out, rest) = (out + &value, after),
            None => (out, rest) = (out + "{", after),
        }
    }
    out + rest
}
/// Bars that follow the sound. page.js draws them; on its own computer's silence they dance by themselves.
#[component]
fn Sound(options: Options, color: Option<Color>) -> Element {
    let one = options.soundColor.or(color).map_or("var(--accent)".into(), css);
    let two = options.soundColor2.map_or(one.clone(), css);
    rsx! {
        canvas {
            class: "sound",
            style: "color: {one}; caret-color: {two};",
            "data-look": options.soundStyle.id(),
            "data-count": options.soundCount.round().max(1.0),
            "data-gap": options.soundGap,
            "data-round": options.soundRound,
            "data-high": options.soundHigh,
            "data-calm": options.soundCalm,
        }
    }
}
/// Like neofetch: a drawing, a few facts and the colours.
#[component]
fn Fetch(widget: Widget) -> Element {
    let studio = use_context::<Studio>();
    use_now();
    let options = &widget.options;
    let look = |part: &str| options.texts.get(part).cloned().unwrap_or_default();
    let (art, facts) = (look("art"), look("fact"));
    let paint = |color: Option<Color>, look: &TextLook| look.color.or(color).map_or("var(--accent)".into(), css);
    let first = options.factColor.map_or("var(--accent)".into(), css);
    let colors = studio.layout.read().palette.colors();
    rsx! {
        div { class: "fetch padded",
            if !art.hidden && !options.art.trim().is_empty() { pre { class: "words", style: "{text_style(&art)} color: {paint(options.artColor, &art)};", "{options.art}" } }
            if !facts.hidden {
                div { class: "facts",
                    for (n , line) in options.facts.lines().enumerate() {
                        {
                            // Only what the user wrote is split, not a song's title.
                            let (word, rest) = match line.trim_end().split_once(' ') { Some((word, rest)) if !word.contains('{') => (format!("{word} "), fill_in(studio, rest)), _ => (String::new(), fill_in(studio, line)) };
                            rsx! { div { key: "{n}", class: "words", style: text_style(&facts), b { style: "color: {first};", "{word}" } "{rest}" } }
                        }
                    }
                    if options.swatches {
                        div { class: "swatches", for (n , color) in colors.into_iter().enumerate() { i { key: "{n}", style: "background: {color};" } } }
                    }
                }
            }
        }
    }
}
#[component]
fn Ticker(look: TextLook, date: bool, format: String) -> Element {
    let now = use_now();
    let text = written(now, &format, || if date { date_text(now) } else { clock_text(now, true, false) });
    rsx! { Line { look, text, class: "time" } }
}
