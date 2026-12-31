//! Songs, queue, library and lyrics. The sound itself comes from YouTube's and SoundCloud's own players in players.html.
use crate::home;
use crate::model::{Habits, Library, Only, Tap};
use crate::notice::Notice;
use crate::queue::{Queue, Repeat};
use crate::search::{self, Lyrics, Source, Track};
use dioxus::core::spawn_forever;
use crate::setting::Now;
use dioxus::prelude::*;
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::collections::{BTreeMap, HashMap};
use std::time::{Duration, Instant};
use tokio::time::sleep;

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub enum State {
    #[default]
    Paused,
    Loading,
    Playing,
}

#[derive(Default, Serialize, Deserialize)]
#[serde(default)]
struct Shelf {
    liked: Vec<Track>,
    recent: Vec<Track>,
    volume: Option<f64>,
}

/// A song in a list. In the queue the same song can be there twice, so those also carry their entry.
#[derive(Clone, PartialEq)]
pub struct Row {
    pub track: Track,
    pub entry: Option<u64>,
}

#[derive(Clone, Copy, PartialEq)]
pub struct Music {
    pub queue: Signal<Queue>,
    pub state: Signal<State>,
    pub time: Signal<f64>,
    pub duration: Signal<f64>,
    pub liked: Signal<Vec<Track>>,
    pub recent: Signal<Vec<Track>>,
    pub found: Signal<Vec<Track>>,
    /// Where the next results are, for "search more".
    pub rest: Signal<search::Rest>,
    pub note: Signal<String>,
    pub searching: Signal<bool>,
    pub lyrics: Signal<Option<Lyrics>>,
    pub stand_in: Signal<Option<Track>>,
    pub message: Signal<Option<String>>,
    pub shelf: Signal<Library>,
    pub only: Signal<Only>,
    pub volume: Signal<f64>,
    pub muted: Signal<bool>,
    pub habits: Signal<Habits>,
    pub words: Signal<BTreeMap<String, String>>,
    /// Orders waiting for the page to pass them on.
    pub orders: Signal<Option<document::Eval>>,
    inner: CopyValue<Inner>,
}
#[derive(Default)]
struct Inner {
    /// Uploads that worked for songs their label blocks, so the next play starts right away.
    known: HashMap<String, Track>,
    others: Option<Vec<Track>>,
    failures: u32,
    searches: u64,
    messages: u64,
    number: u64,
    started: Option<Instant>,
    lyrics_for: u64,
    sheets: Option<Vec<search::Sheet>>,
    sleep: Option<u64>,
    waiting: Vec<Value>,
    ready: bool,
    /// The browser says it can unlock nothing.
    no_keys: bool,
    /// A protected song hung here before, so the next one gets less time.
    locks_hang: bool,
    log: Vec<String>,
}

impl Music {
    pub fn new() -> Self {
        let saved: Shelf = std::fs::read(home::HOME.join("library.json")).ok().and_then(|d| serde_json::from_slice(&d).ok()).unwrap_or_default();
        Self {
            queue: Signal::default(),
            state: Signal::default(),
            time: Signal::default(),
            duration: Signal::default(),
            liked: Signal::new(saved.liked),
            recent: Signal::new(saved.recent),
            found: Signal::default(),
            rest: Signal::default(),
            note: Signal::default(),
            searching: Signal::default(),
            lyrics: Signal::default(),
            stand_in: Signal::default(),
            message: Signal::default(),
            shelf: Signal::new(Library::recent),
            only: Signal::default(),
            volume: Signal::new(saved.volume.unwrap_or(80.0)),
            muted: Signal::default(),
            habits: Signal::default(),
            words: Signal::default(),
            orders: Signal::default(),
            inner: CopyValue::default(),
        }
    }
    pub fn track(self) -> Option<Track> {
        self.queue.read().current().map(|e| e.track.clone())
    }
    /// Where the sound really comes from, which differs from the song's own source while a stand-in plays.
    pub fn source(self) -> Option<Source> {
        self.stand_in.read().as_ref().map(|t| t.source).or_else(|| self.queue.read().current().map(|e| e.track.source))
    }
    pub fn playing(self) -> bool {
        (self.state)() == State::Playing
    }
    fn is_on(self, entry: u64) -> bool {
        self.queue.peek().current().is_some_and(|e| e.id == entry)
    }

    pub fn word(self, notice: Notice, parts: &[(&str, &str)]) -> String {
        notice.text(&self.words.read(), parts)
    }
    pub fn say(self, notice: Notice, parts: &[(&str, &str)]) {
        self.tell(notice.text(&self.words.peek(), parts));
    }
    pub fn tell(mut self, text: String) {
        if !self.habits.peek().messages || text.is_empty() {
            return;
        }
        self.message.set(Some(text));
        self.inner.write().messages += 1;
        let (mine, seconds) = (self.inner.peek().messages, self.habits.peek().messageSeconds.clamp(1.0, 60.0));
        spawn_forever(async move {
            sleep(Duration::from_secs_f64(seconds)).await;
            if self.inner.peek().messages == mine {
                self.message.set(None);
            }
        });
    }
    fn save(self) {
        let shelf = Shelf { liked: self.liked.peek().clone(), recent: self.recent.peek().clone(), volume: Some(self.volume.now()) };
        let saved = serde_json::to_string(&shelf).is_ok_and(|text| home::write(&home::HOME.join("library.json"), &text).is_ok());
        if !saved {
            self.say(Notice::storageFull, &[]);
        }
    }

    // MARK: Library

    pub fn rows(self, library: Library) -> Vec<Row> {
        let plain = |tracks: &[Track]| tracks.iter().map(|t| Row { track: t.clone(), entry: None }).collect::<Vec<_>>();
        match library {
            Library::search => {
                let only = (self.only)();
                plain(&self.found.read()).into_iter().filter(|r| only.fits(&r.track)).collect()
            }
            Library::liked => plain(&self.liked.read()),
            Library::recent => plain(&self.recent.read()),
            Library::queue => self.queue.read().upcoming().iter().map(|e| Row { track: e.track.clone(), entry: Some(e.id) }).collect(),
        }
    }
    pub fn likes(self, id: &str) -> bool {
        self.liked.read().iter().any(|t| t.id == id)
    }
    pub fn toggle_like(mut self, track: &Track) {
        let liked = self.likes(&track.id);
        self.liked.with_mut(|all| if liked { all.retain(|t| t.id != track.id) } else { all.insert(0, track.clone()) });
        self.save();
    }
    pub async fn search(mut self, text: String) {
        let query = text.trim().to_string();
        if query.is_empty() {
            return;
        }
        self.inner.write().searches += 1;
        let mine = self.inner.peek().searches;
        self.shelf.set(Library::search);
        self.searching.set(true);
        self.note.set(String::new());
        let (youtube, soundcloud) = (self.habits.peek().youtube, self.habits.peek().soundcloud);
        let mut result = search::both(&query, youtube, soundcloud).await;
        let from = self.habits.peek().uploads;
        result.tracks.retain(|t| from.fits(t));
        if self.inner.peek().searches != mine {
            return;
        }
        self.searching.set(false);
        for source in Source::ALL {
            if let Some(first) = result.tracks.iter().find(|t| t.source == source) {
                self.order(json!({ "order": "warm", "source": source.id(), "ref": first.reference }));
            }
        }
        let asked = [youtube, soundcloud].iter().filter(|on| **on).count();
        self.note.set(match result.failed.first() {
            Some(_) if result.failed.len() == asked => self.word(Notice::offline, &[]),
            Some(failed) => self.word(Notice::sourceDown, &[("source", failed.name())]),
            None if result.tracks.is_empty() => self.word(Notice::nothingFound, &[("search", &query)]),
            None => String::new(),
        });
        self.rest.set(result.rest);
        self.found.set(result.tracks);
    }
    /// The next results of the same search, below the others. Gives how many came.
    pub async fn search_more(mut self) -> usize {
        let rest = self.rest.peek().clone();
        if rest.is_empty() || self.searching.now() {
            return 0;
        }
        let mine = self.inner.peek().searches;
        self.searching.set(true);
        let result = search::more(&rest).await;
        if self.inner.peek().searches != mine {
            return 0;
        }
        self.searching.set(false);
        if let Some(failed) = result.failed.first() {
            self.say(Notice::sourceDown, &[("source", failed.name())]);
        }
        self.rest.set(result.rest);
        let known: std::collections::HashSet<String> = self.found.peek().iter().map(|t| t.id.clone()).collect();
        let from = self.habits.peek().uploads;
        let new: Vec<Track> = result.tracks.into_iter().filter(|t| from.fits(t) && !known.contains(&t.id)).collect();
        let count = new.len();
        self.found.write().extend(new);
        count
    }

    // MARK: Playing

    pub fn play(mut self, row: &Row, library: Library) {
        self.inner.write().failures = 0;
        if let Some(entry) = row.entry {
            self.queue.write().jump(entry);
        } else {
            let tap = self.habits.peek().tap;
            if tap == Tap::add {
                return self.add(row.track.clone());
            }
            let rows = if tap == Tap::only { vec![row.clone()] } else { self.rows(library) };
            let at = rows.iter().position(|r| r.track.id == row.track.id).unwrap_or(0);
            self.queue.write().play(rows.into_iter().map(|r| r.track).collect(), at);
        }
        self.start();
    }
    pub fn add(mut self, track: Track) {
        let title = track.title.clone();
        let first = self.queue.write().add(track);
        if first { self.start() } else { self.say(Notice::added, &[("song", &title)]) }
    }
    pub fn toggle(mut self) {
        if self.queue.peek().current().is_none() {
            let recent = self.recent.peek().clone();
            if !recent.is_empty() {
                self.queue.write().play(recent, 0);
                self.start();
            }
            return;
        }
        self.order(json!({ "order": if self.state.now() == State::Playing { "pause" } else { "play" } }));
    }
    pub fn pause(self) {
        self.order(json!({ "order": "pause" }));
    }
    pub fn next(mut self) {
        if self.queue.write().step(1) {
            self.start();
        }
    }
    pub fn back(mut self) {
        if self.time.now() > self.habits.peek().restartAfter || self.queue.peek().is_first() {
            self.seek(0.0);
        } else if self.queue.write().step(-1) {
            self.start();
        }
    }
    pub fn seek(mut self, to: f64) {
        if self.queue.peek().current().is_some() {
            let to = to.clamp(0.0, self.duration.peek().max(0.0));
            self.time.set(to);
            self.order(json!({ "order": "seek", "to": to }));
        }
    }
    pub fn set_volume(mut self, to: f64) {
        self.volume.set(to.clamp(0.0, 100.0));
        self.muted.set(false);
        self.sound_level();
    }
    pub fn mute(mut self) {
        self.muted.toggle();
        self.sound_level();
    }
    fn sound_level(self) {
        self.order(json!({ "order": "volume", "to": if self.muted.now() { 0.0 } else { self.volume.now() } }));
    }
    /// After the slider is let go, so the disk is not written a hundred times on the way.
    pub fn keep_volume(self) {
        self.save();
    }
    pub fn surprise(mut self) {
        let songs = if self.liked.peek().is_empty() { self.recent.peek().clone() } else { self.liked.peek().clone() };
        if songs.is_empty() {
            return self.say(Notice::noLiked, &[]);
        }
        let at = rand::random_range(0..songs.len());
        self.inner.write().failures = 0;
        self.queue.write().play(songs, at);
        self.start();
    }
    /// Asking again switches it off.
    pub fn sleep_after(mut self, minutes: f64) {
        if self.inner.peek().sleep.is_some() || minutes <= 0.0 {
            self.inner.write().sleep = None;
            return self.say(Notice::sleepOff, &[]);
        }
        let mine: u64 = rand::random();
        self.inner.write().sleep = Some(mine);
        self.say(Notice::sleepSet, &[("minutes", &format!("{minutes:.0}"))]);
        spawn_forever(async move {
            sleep(Duration::from_secs_f64(minutes * 60.0)).await;
            if self.inner.peek().sleep == Some(mine) {
                self.inner.write().sleep = None;
                self.pause();
            }
        });
    }
    pub fn play_first(mut self) {
        let row = self.rows(Library::search).into_iter().find(|r| !r.track.preview);
        if let Some(row) = row {
            self.shelf.set(Library::search);
            self.play(&row, Library::search);
        }
    }

    fn start(mut self) {
        let Some(track) = self.queue.peek().current().map(|e| e.track.clone()) else { return };
        self.time.set(0.0);
        self.duration.set(track.duration);
        self.state.set(State::Loading);
        // The same song once more keeps the lyrics it has.
        if self.inner.peek().lyrics_for != self.queue.peek().current().map_or(0, |e| e.id) {
            self.lyrics.set(None);
        }
        let remember = self.habits.peek().remember.max(1.0) as usize;
        self.recent.with_mut(|all| {
            all.retain(|t| t.id != track.id);
            all.insert(0, track.clone());
            all.truncate(remember);
        });
        self.save();
        let known = self.inner.peek().known.get(&track.id).cloned();
        self.stand_in.set(known.clone());
        self.inner.write().others = None;
        self.sound(&known.unwrap_or(track));
    }
    fn sound(mut self, track: &Track) {
        self.inner.with_mut(|i| (i.number, i.started) = (i.number + 1, Some(Instant::now())));
        let number = self.inner.peek().number;
        let (locked, hangs) = (track.locked, self.inner.peek().locks_hang);
        if locked && self.inner.peek().no_keys {
            self.log("locked".into());
            return self.failed(Notice::whyLocked);
        }
        let patience = self.habits.peek().patience.clamp(3.0, 60.0);
        let patience = if locked && hangs { patience.min(4.0) } else { patience };
        self.sound_level();
        self.order(json!({ "order": "load", "n": number, "source": track.source.id(), "ref": track.reference }));
        // A player that never starts must say so instead of sitting at 0:00.
        spawn_forever(async move {
            sleep(Duration::from_secs_f64(patience)).await;
            let state = self.state.now();
            // SoundCloud sometimes says it plays while nothing moves.
            if self.inner.peek().number == number && (state == State::Loading || state == State::Playing && self.time.now() == 0.0) {
                self.log(format!("stuck{}", if locked { ", locked" } else { "" }));
                self.inner.write().locks_hang |= locked;
                self.order(json!({ "order": "reset" }));
                self.failed(if locked { Notice::whyLocked } else { Notice::whyStuck });
            }
        });
    }

    /// Hands an order to the page, or keeps it until the page is there.
    fn order(mut self, order: Value) {
        let eval = self.orders.now();
        match eval {
            Some(eval) if self.inner.peek().ready => _ = eval.send(json!({ "players": order })),
            _ => self.inner.write().waiting.push(order),
        }
    }
    /// What players.html has to say.
    pub fn heard(mut self, message: &Value) {
        if message["open"] == true {
            self.inner.write().ready = true;
            let waiting = std::mem::take(&mut self.inner.write().waiting);
            return waiting.into_iter().for_each(|o| self.order(o));
        }
        if let Some(unlocks) = message["unlocks"].as_array() {
            // Only an answer that names nothing but the one every browser has is a real no.
            self.inner.write().no_keys = !unlocks.is_empty() && unlocks.iter().all(|u| u == "org.w3.clearkey") && message["why"]["aac"] == true;
            return self.log(format!("unlocks: {} {}", message["unlocks"], message["why"]));
        }
        if message["n"].as_u64() != Some(self.inner.peek().number) || self.queue.peek().current().is_none() {
            return;
        }
        if !message["failed"].is_null() {
            self.log(format!("failed: {}", message["failed"]));
            self.failed(Notice::whyBroken);
        } else if !message["refused"].is_null() {
            self.log(format!("refused: {}", message["refused"]));
            self.try_other(Notice::whyRefused);
        } else if message["ended"] == true {
            let again = self.queue.peek().repeat == Repeat::One;
            if again || self.habits.peek().goOn && self.queue.write().step(1) {
                self.start();
            } else {
                self.state.set(State::Paused);
                self.time.set(0.0);
            }
        } else if message["blocked"] == true {
            self.state.set(State::Paused);
            self.say(Notice::pressAgain, &[]);
        } else if message["state"] == "playing" {
            self.state.set(State::Playing);
            self.inner.write().failures = 0;
            if let (Some(track), Some(other)) = (self.track(), self.stand_in.peek().clone()) {
                self.inner.write().known.insert(track.id, other);
            }
        } else if message["state"] == "paused" {
            self.state.set(State::Paused);
        } else if let Some(time) = message["time"].as_f64()
            && (self.state.now() != State::Loading || time > 0.0)
        {
            // A player that moves is playing, also when it forgot to say so.
            if self.state.now() == State::Loading {
                self.state.set(State::Playing);
            }
            self.time.set(time);
            if let Some(length) = message["duration"].as_f64().filter(|d| *d > 0.0 && d != &self.duration.now()) {
                self.duration.set(length);
                self.fit_lyrics();
            }
        }
    }
    fn failed(mut self, why: Notice) {
        // One upload's problem is not the song's. Try the others before giving up.
        if self.stand_in.peek().is_some() || self.inner.peek().others.is_none() && self.looks_elsewhere() {
            return self.try_other(why);
        }
        let Some(track) = self.track() else { return };
        self.inner.write().failures += 1;
        self.pause();
        // Three in a row means the source is down, not the song.
        let more = !self.queue.peek().upcoming().is_empty() && self.inner.peek().failures < 3;
        let parts = [("song", track.title.as_str()), ("why", &self.word(why, &[]))];
        if self.habits.peek().skipBroken && more && self.queue.write().step(1) {
            self.start();
            self.say(Notice::skipping, &parts);
        } else {
            self.state.set(State::Paused);
            self.say(Notice::songFailed, &parts);
        }
    }
    fn looks_elsewhere(self) -> bool {
        self.habits.peek().otherUploads || self.habits.peek().anyUpload
    }
    fn try_other(mut self, why: Notice) {
        let Some((entry, track)) = self.queue.peek().current().map(|e| (e.id, e.track.clone())) else { return };
        self.inner.with_mut(|i| {
            i.known.remove(&track.id);
            // Nothing the old upload still says counts from here.
            i.number += 1;
        });
        self.state.set(State::Loading);
        spawn_forever(async move {
            if self.inner.peek().others.is_none() {
                let (own, any) = (self.habits.peek().otherUploads, self.habits.peek().anyUpload);
                let found = if own || any { search::other_versions(&track, own, any).await } else { vec![] };
                // Another song may have been picked meanwhile.
                if !self.is_on(entry) {
                    return;
                }
                let tried = self.stand_in.peek().as_ref().map(|t| t.id.clone());
                self.inner.write().others = Some(found.into_iter().filter(|t| Some(&t.id) != tried.as_ref()).collect());
            }
            if self.inner.peek().no_keys {
                self.inner.with_mut(|i| i.others.iter_mut().for_each(|all| all.retain(|t| !t.locked)));
            }
            let next = self.inner.write().others.as_mut().filter(|o| !o.is_empty()).map(|o| o.remove(0));
            let Some(next) = next else {
                self.stand_in.set(None);
                return self.failed(why);
            };
            self.time.set(0.0);
            self.duration.set(next.duration);
            self.fit_lyrics();
            let theirs = search::is_same(&next, &track);
            self.say(if theirs { Notice::otherVersion } else { Notice::anyVersion }, &[("song", &track.title), ("from", track.source.name()), ("who", &next.artist), ("source", if next.source == Source::YouTube { "YouTube" } else { next.source.name() })]);
            self.sound(&next);
            self.stand_in.set(Some(next));
        });
    }

    /// Called by whatever shows lyrics, so nothing is sent out while nothing does.
    pub fn want_lyrics(mut self) {
        let Some((entry, track)) = self.queue.read().current().map(|e| (e.id, e.track.clone())) else { return };
        if self.inner.peek().lyrics_for == entry {
            return;
        }
        self.inner.write().lyrics_for = entry;
        self.inner.write().sheets = None;
        spawn_forever(async move {
            let found = search::sheets(&track).await;
            if self.is_on(entry) {
                match found {
                    Some(found) => {
                        self.inner.write().sheets = Some(found);
                        self.fit_lyrics();
                    }
                    None => self.lyrics.set(Some(Lyrics::missing(Notice::lyricsDown))),
                }
            }
        });
    }
    /// Another upload can be longer or shorter, and then other lyrics fit better.
    /// Only in test builds: acts as if a song played, on machines where none can. `guess` leaves the times out.
    #[cfg(debug_assertions)]
    pub fn rehearse(mut self, guess: bool) {
        let words = "The kettle hums, the hallway light is low\nNine floors of windows and nowhere to go\nSnow on the wires and salt on the stairs\nSomebody's radio, nobody cares\n\nOh, leave one window on for me\nI'm coming home on the last trolley\nCount every light until it's three\nAnd leave one window on for me\n\nThe lift is broken, it was broken before\nTwo cats are guarding the basement door\nA coat on the hook and tea gone cold\nWe were the future, or so we were told";
        let track = |n: usize| Track { id: format!("rehearsal-{n}"), title: ["One Window On", "Last Trolley", "Salt on the Stairs", "Nobody's Radio", "Tea Gone Cold", "Two Cats"][n].into(), artist: "The Rehearsal".into(), duration: 60.0, source: Source::SoundCloud, reference: String::new(), art: String::new(), thumb: String::new(), url: String::new(), preview: false, full: Default::default(), locked: false, by: String::new() };
        let mut time = 1.0;
        let lines = words.lines().enumerate().map(|(n, line)| { let at = time; time += 2.0 + (n % 3) as f64; (at, line.to_string()) }).collect();
        self.queue.write().play((0..6).map(track).collect(), 0);
        self.recent.set((0..6).map(track).collect());
        self.inner.write().lyrics_for = self.queue.peek().current().map_or(0, |e| e.id);
        self.duration.set(60.0);
        self.time.set(0.0);
        self.lyrics.set(Some(Lyrics { synced: lines, guessed: guess, ..Lyrics::default() }));
        self.state.set(State::Playing);
        spawn_forever(async move {
            while self.time.now() < 59.0 {
                sleep(Duration::from_millis(250)).await;
                if self.state.now() == State::Playing { self.time += 0.25; }
            }
        });
    }
    fn fit_lyrics(mut self) {
        let fitting = match (self.track(), self.inner.peek().sheets.as_ref()) {
            (Some(track), Some(sheets)) => Lyrics::choose(sheets, &track, self.duration.now()),
            _ => return,
        };
        if self.lyrics.peek().as_ref() != Some(&fitting) {
            self.lyrics.set(Some(fitting));
        }
    }

    fn log(mut self, line: String) {
        self.inner.with_mut(|i| {
            i.log.push(line);
            let over = i.log.len().saturating_sub(50);
            i.log.drain(..over);
        });
    }
    /// For `insomniac status`, which other programs can read.
    pub fn status(self) -> Value {
        let track = self.queue.peek().current().map(|e| e.track.clone());
        json!({
            "state": format!("{:?}", self.state.peek()).to_lowercase(),
            "title": track.as_ref().map(|t| &t.title), "artist": track.as_ref().map(|t| &t.artist), "url": track.as_ref().map(|t| &t.url),
            "source": self.stand_in.peek().as_ref().or(track.as_ref()).map(|t| t.source.id()),
            "time": self.time.now(), "duration": self.duration.now(), "volume": self.volume.now(),
            "line": self.lyrics.peek().as_ref().and_then(|l| l.line(self.time.now()).map(|at| l.synced[at].1.clone())),
            "lyrics": self.lyrics.peek().as_ref().map(|l| if l.synced.is_empty() { "none" } else if l.guessed { "guessed" } else { "timed" }),
            "found": self.found.peek().len(), "message": self.message.peek().clone(), "log": self.inner.peek().log.clone(),
        })
    }
}
