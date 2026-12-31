//! Search on YouTube Music and SoundCloud, through the same private addresses their own websites use.
use crate::notice::Notice;
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::collections::HashSet;
use std::sync::{LazyLock, Mutex};
use std::time::Duration;

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum Source {
    #[serde(rename = "yt")]
    YouTube,
    #[serde(rename = "sc")]
    SoundCloud,
}
impl Track {
    /// The artist, and who uploaded it when that was somebody else.
    pub fn credits(&self) -> String {
        if self.by.is_empty() || self.by == self.artist { self.artist.clone() } else { format!("{} · {}", self.artist, self.by) }
    }
}
impl Source {
    pub const ALL: [Self; 2] = [Self::YouTube, Self::SoundCloud];
    pub fn id(self) -> &'static str {
        ["yt", "sc"][self as usize]
    }
    pub fn name(self) -> &'static str {
        ["YouTube Music", "SoundCloud"][self as usize]
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Track {
    pub id: String,
    pub source: Source,
    #[serde(rename = "ref")]
    pub reference: String,
    pub title: String,
    pub artist: String,
    pub duration: f64,
    pub art: String,
    pub thumb: String,
    pub url: String,
    /// SoundCloud only gives other apps 30 seconds of this one.
    #[serde(default)]
    pub preview: bool,
    /// How long the whole song is, when only a part of it plays.
    #[serde(default)]
    pub full: f64,
    /// Copy-protected, so it only plays where the browser can unlock it.
    #[serde(default)]
    pub locked: bool,
    /// Who uploaded it, when that is somebody else than the artist.
    #[serde(default)]
    pub by: String,
}

/// Where the next results of a search are.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Rest {
    pub youtube: Option<String>,
    pub soundcloud: Option<String>,
}
impl Rest {
    pub fn is_empty(&self) -> bool {
        self.youtube.is_none() && self.soundcloud.is_none()
    }
}

pub static WEB: LazyLock<reqwest::Client> = LazyLock::new(|| {
    reqwest::Client::builder()
        .timeout(Duration::from_secs(10))
        .user_agent("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0 Safari/537.36")
        .build()
        .unwrap_or_default()
});

pub struct Found {
    pub tracks: Vec<Track>,
    pub failed: Vec<Source>,
    pub rest: Rest,
}
type Page = (Vec<Track>, Option<String>);

/// One source failing must not hide the other's results.
pub async fn both(query: &str, youtube: bool, soundcloud: bool) -> Found {
    let yt = async { if youtube { you_tube(query, SONGS).await } else { Some((vec![], None)) } };
    let sc = async { if soundcloud { sound_cloud(query).await } else { Some((vec![], None)) } };
    let (yt, sc) = tokio::join!(yt, sc);
    together(yt, sc, Rest::default())
}
/// The next results of the same search, from both sources.
pub async fn more(rest: &Rest) -> Found {
    let yt = async { match &rest.youtube { Some(token) => ask_youtube(json!({ "continuation": token })).await, None => Some((vec![], None)) } };
    let sc = async { match &rest.soundcloud { Some(address) => ask_soundcloud(address, &[]).await, None => Some((vec![], None)) } };
    let (yt, sc) = tokio::join!(yt, sc);
    together(yt, sc, rest.clone())
}
/// A source that did not answer can be asked for the same page again.
fn together(yt: Option<Page>, sc: Option<Page>, before: Rest) -> Found {
    let failed = [(yt.is_none(), Source::YouTube), (sc.is_none(), Source::SoundCloud)].into_iter().filter(|f| f.0).map(|f| f.1).collect();
    let (yt, sc) = (yt.unwrap_or((vec![], before.youtube)), sc.unwrap_or((vec![], before.soundcloud)));
    Found { tracks: interleave(yt.0, sc.0), failed, rest: Rest { youtube: yt.1, soundcloud: sc.1 } }
}
fn interleave(a: Vec<Track>, b: Vec<Track>) -> Vec<Track> {
    let (mut a, mut b, mut seen, mut mixed) = (a.into_iter(), b.into_iter(), HashSet::new(), vec![]);
    loop {
        let pair = [a.next(), b.next()];
        if pair.iter().all(Option::is_none) {
            break;
        }
        mixed.extend(pair.into_iter().flatten().filter(|t| seen.insert(t.id.clone())));
    }
    mixed.sort_by_key(|t| t.preview);
    mixed
}

// MARK: The same song elsewhere

/// Labels keep many songs out of other apps. These are other uploads of the same recording, which may be allowed: the artist's own first, then anybody's.
pub async fn other_versions(track: &Track, own: bool, any: bool) -> Vec<Track> {
    let query = format!("{} {}", track.artist, track.title);
    let (sc, yt) = tokio::join!(sound_cloud(&query), you_tube(&query, VIDEOS));
    rank(&[sc.unwrap_or_default().0, yt.unwrap_or_default().0], track, own, any)
}
fn rank(found: &[Vec<Track>], track: &Track, own: bool, any: bool) -> Vec<Track> {
    let pick = |wanted: &dyn Fn(&Track) -> bool| -> Vec<Track> {
        let mut all = vec![];
        for from in found {
            let mut same: Vec<Track> = from.iter().filter(|t| wanted(t)).cloned().collect();
            same.sort_by(|a, b| (a.locked, (a.duration - track.duration).abs()).partial_cmp(&(b.locked, (b.duration - track.duration).abs())).unwrap_or(std::cmp::Ordering::Equal));
            same.truncate(2);
            all.extend(same);
        }
        all
    };
    let mut all = if own { pick(&|t| is_same(t, track)) } else { vec![] };
    if any {
        all.extend(pick(&|t| !is_same(t, track) && is_copy(t, track)));
    }
    all
}
/// Somebody else's upload of the very same recording: it names the artist and the song, says nothing else, and is as long.
fn is_copy(other: &Track, track: &Track) -> bool {
    if other.id == track.id || other.preview || other.locked || (other.duration - track.duration).abs() > 4.0 {
        return false;
    }
    let wanted = words(&without_brackets(&track.title));
    let artist = words(track.artist.split([',', '&']).next().unwrap_or(""));
    let title = words(&other.title);
    !wanted.is_empty() && !artist.is_empty() && wanted.is_subset(&title) && artist.is_subset(&title) && {
        let own = &words(&track.title) | &words(&track.artist);
        title.iter().all(|w| own.contains(w) || PLAIN.contains(&w.as_str()))
    }
}
/// Words that say nothing about how a song sounds.
const PLAIN: [&str; 17] = ["official", "video", "audio", "music", "lyrics", "lyric", "hd", "hq", "4k", "original", "full", "song", "track", "with", "by", "the", "remastered"];
pub fn is_same(other: &Track, track: &Track) -> bool {
    if other.id == track.id || other.preview || (other.duration - track.duration).abs() > 15.0 {
        return false;
    }
    let wanted = words(&without_brackets(&track.title));
    let artist = words(track.artist.split([',', '&']).next().unwrap_or(""));
    let title = words(&other.title);
    if wanted.is_empty() || artist.is_empty() || !wanted.is_subset(&title) || !artist.is_subset(&words(&other.artist)) {
        return false;
    }
    // A remix, cover or sped-up copy is a different song, unless that is what was asked for.
    let own = words(&track.title);
    title.iter().filter(|w| CHANGED.contains(&w.as_str())).all(|w| own.contains(w))
}
const CHANGED: [&str; 32] = [
    "remix", "cover", "live", "karaoke", "instrumental", "slowed", "sped", "speed", "nightcore", "reverb", "8d", "acoustic", "mashup", "bootleg", "edit", "flip",
    "loop", "reaction", "tutorial", "piano", "tribute", "vip", "rework", "mix", "acapella", "bass", "boosted", "concert", "session", "scenes", "remake", "version",
];
fn without_brackets(text: &str) -> String {
    let mut deep = 0;
    text.chars()
        .filter(|c| {
            match c {
                '(' | '[' => deep += 1,
                ')' | ']' => {
                    deep = (deep - 1).max(0);
                    return false;
                }
                _ => {}
            }
            deep == 0
        })
        .collect()
}
fn words(text: &str) -> HashSet<String> {
    let plain: String = text.to_lowercase().chars().filter(|c| !matches!(c, '\'' | '’' | '.')).map(plain_letter).collect();
    plain.split(|c: char| !c.is_alphanumeric()).filter(|w| !w.is_empty()).map(Into::into).collect()
}
/// "Beyoncé" and "Beyonce" are the same person.
fn plain_letter(letter: char) -> char {
    match letter {
        'à'..='å' | 'ā' | 'ă' | 'ą' => 'a',
        'ç' | 'ć' | 'č' => 'c',
        'è'..='ë' | 'ē' | 'ę' | 'ě' => 'e',
        'ì'..='ï' | 'ī' | 'ı' => 'i',
        'ñ' | 'ń' | 'ň' => 'n',
        'ò'..='ö' | 'ø' | 'ō' | 'ő' => 'o',
        'ù'..='ü' | 'ū' | 'ů' | 'ű' => 'u',
        'ý' | 'ÿ' => 'y',
        'š' | 'ś' | 'ş' => 's',
        'ž' | 'ź' | 'ż' => 'z',
        'ğ' => 'g',
        'ł' => 'l',
        other => other,
    }
}

// MARK: YouTube Music

const SONGS: &str = "EgWKAQIIAWoKEAkQBRAKEAMQBA==";
const VIDEOS: &str = "EgWKAQIQAWoKEAkQChAFEAMQBA==";

async fn you_tube(query: &str, kind: &str) -> Option<Page> {
    ask_youtube(json!({ "query": query, "params": kind })).await
}
async fn ask_youtube(mut body: Value) -> Option<Page> {
    body["context"] = json!({ "client": { "clientName": "WEB_REMIX", "clientVersion": "1.20261201.01.00", "hl": "en", "gl": "US" } });
    let answer = WEB.post("https://music.youtube.com/youtubei/v1/search?prettyPrint=false").header("Origin", "https://music.youtube.com").json(&body).send().await.ok()?;
    if !answer.status().is_success() {
        return None;
    }
    let json = answer.json().await.ok()?;
    Some((parse_youtube(&json), next_youtube(&json)))
}
fn next_youtube(json: &Value) -> Option<String> {
    match json {
        Value::Array(list) => list.iter().find_map(next_youtube),
        Value::Object(all) => all.get("nextContinuationData").and_then(|n| n["continuation"].as_str()).or(all.get("continuationCommand").and_then(|n| n["token"].as_str())).map(String::from).or_else(|| all.values().find_map(next_youtube)),
        _ => None,
    }
}
fn parse_youtube(json: &Value) -> Vec<Track> {
    fn find<'a>(node: &'a Value, rows: &mut Vec<&'a Value>) {
        match node {
            Value::Array(list) => list.iter().for_each(|n| find(n, rows)),
            Value::Object(all) => {
                rows.extend(all.get("musicResponsiveListItemRenderer"));
                all.values().for_each(|n| find(n, rows));
            }
            _ => {}
        }
    }
    let mut rows = vec![];
    find(json, &mut rows);
    let list = |v: &Value| v.as_array().cloned().unwrap_or_default();
    rows.into_iter()
        .filter_map(|row| {
            let columns: Vec<String> = list(&row["flexColumns"])
                .iter()
                .map(|c| list(&c["musicResponsiveListItemFlexColumnRenderer"]["text"]["runs"]).iter().filter_map(|r| r["text"].as_str()).collect())
                .collect();
            let id = row["playlistItemData"]["videoId"].as_str()?;
            let title = columns.first().filter(|t| !t.is_empty())?;
            let parts: Vec<&str> = columns.get(1).map_or(vec![], |c| c.split(" • ").collect());
            let is_time = |p: &&&str| p.contains(':') && p.chars().all(|c| c.is_ascii_digit() || c == ':');
            let time = parts.iter().rfind(is_time).map_or(0.0, |t| seconds(t));
            let thumb = list(&row["thumbnail"]["musicThumbnailRenderer"]["thumbnail"]["thumbnails"]).last().and_then(|t| t["url"].as_str().map(String::from)).unwrap_or_default();
            // Google's pictures end in their size, which can be asked for.
            let art = thumb.rsplit_once("=w").map_or(thumb.clone(), |(before, _)| format!("{before}=w544-h544-l90-rj"));
            Some(Track {
                id: format!("yt:{id}"),
                source: Source::YouTube,
                reference: id.into(),
                title: title.clone(),
                artist: parts.first().filter(|a| !a.is_empty()).map_or("Unknown artist".into(), |a| a.to_string()),
                duration: time,
                art,
                thumb,
                url: format!("https://music.youtube.com/watch?v={id}"),
                preview: false,
                locked: false,
                full: 0.0,
                by: String::new(),
            })
        })
        .collect()
}
fn seconds(text: &str) -> f64 {
    text.split(':').fold(0.0, |all, part| all * 60.0 + part.parse::<f64>().unwrap_or(0.0))
}

// MARK: SoundCloud

static KEY: Mutex<Option<String>> = Mutex::new(None);

async fn key() -> Option<String> {
    let known = KEY.lock().ok()?.clone();
    if known.is_some() {
        return known;
    }
    let page = WEB.get("https://soundcloud.com/").send().await.ok()?.text().await.ok()?;
    let found = client_id(&page)?;
    *KEY.lock().ok()? = Some(found.clone());
    Some(found)
}
fn client_id(page: &str) -> Option<String> {
    let id: String = page.split_once(r#""apiClient","data":{"id":""#)?.1.chars().take_while(|c| c.is_ascii_alphanumeric()).collect();
    (id.len() == 32).then_some(id)
}
const SEARCH: &str = "https://api-v2.soundcloud.com/search/tracks";
async fn sound_cloud(query: &str) -> Option<Page> {
    ask_soundcloud(SEARCH, &[("q", query), ("limit", "50")]).await
}
async fn ask_soundcloud(address: &str, query: &[(&str, &str)]) -> Option<Page> {
    // The key expires, so a refused request gets one retry with a fresh one.
    for _ in 0..2 {
        let answer = WEB.get(address).query(query).query(&[("client_id", key().await?)]).send().await.ok()?;
        if answer.status().is_success() {
            let json: Value = answer.json().await.ok()?;
            // The key goes along with it, so it only ever goes back to where it came from.
            let next = json["next_href"].as_str().filter(|n| n.starts_with(SEARCH)).map(String::from);
            return Some((parse_soundcloud(&json), next));
        }
        *KEY.lock().ok()? = None;
        if !matches!(answer.status().as_u16(), 401 | 403) {
            return None;
        }
    }
    None
}
fn parse_soundcloud(json: &Value) -> Vec<Track> {
    let text = |v: &Value| v.as_str().filter(|t| !t.is_empty()).map(String::from);
    let mut tracks: Vec<Track> = json["collection"]
        .as_array()
        .into_iter()
        .flatten()
        .filter_map(|item| {
            let (id, title) = (item["id"].as_u64()?, item["title"].as_str()?);
            let url = item["permalink_url"].as_str().filter(|u| u.starts_with("https://soundcloud.com/"))?;
            if item["policy"] == "BLOCK" || item["embeddable_by"] != "all" {
                return None;
            }
            let avatar = text(&item["user"]["avatar_url"]).filter(|a| !a.contains("default_avatar"));
            let cover = text(&item["artwork_url"]).or(avatar).unwrap_or_default();
            let (who, artist) = (text(&item["user"]["username"]), text(&item["publisher_metadata"]["artist"]));
            let official = item["user"]["badges"]["verified"] == true || item["user"]["verified"] == true || item["monetization_model"] == "AD_SUPPORTED" && artist.is_some();
            // Fans write the artist into the title. Somebody who names nobody else uploaded something of their own.
            let named = artist.clone().or(title.split_once(" - ").map(|t| t.0.to_string()));
            let same = named.is_none_or(|a| !words(who.as_deref().unwrap_or_default()).is_disjoint(&words(&a)));
            Some(Track {
                by: if official || same { String::new() } else { who.clone().unwrap_or_default() },
                id: format!("sc:{id}"),
                source: Source::SoundCloud,
                reference: id.to_string(),
                title: title.into(),
                artist: artist.or(who).unwrap_or("Unknown artist".into()),
                duration: (item["duration"].as_f64().unwrap_or(0.0) / 1000.0).round(),
                art: cover.replace("-large.", "-t500x500."),
                thumb: cover,
                url: url.into(),
                preview: item["policy"] == "SNIP",
                full: (item["full_duration"].as_f64().unwrap_or(0.0) / 1000.0).round(),
                locked: item["media"]["transcodings"].as_array().is_some_and(|all| !all.is_empty() && all.iter().all(|t| t["format"]["protocol"].as_str().is_some_and(|p| p.contains("encrypted")))),
            })
        })
        .collect();
    tracks.sort_by_key(|t| t.preview);
    tracks
}

// MARK: Lyrics

/// One answer of the lyrics service.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Sheet {
    title: String,
    artist: String,
    duration: f64,
    synced: Vec<(f64, String)>,
    plain: String,
}
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Lyrics {
    pub synced: Vec<(f64, String)>,
    /// Nobody wrote down when the lines are sung, so the times are spread over the song.
    pub guessed: bool,
    pub plain: String,
    pub missing: Option<Notice>,
}
impl Lyrics {
    /// The line being sung at this moment.
    pub fn line(&self, time: f64) -> Option<usize> {
        self.synced.iter().rposition(|l| l.0 <= time + 0.2)
    }
    pub fn missing(why: Notice) -> Self {
        Self { missing: Some(why), ..Self::default() }
    }
    /// The best of what was found, for a recording of this length.
    pub fn choose(sheets: &[Sheet], track: &Track, length: f64) -> Self {
        let length = if track.preview { track.full } else { length };
        let off = |s: &&Sheet| (s.duration - length).abs();
        let timed = sheets.iter().filter(|s| !s.synced.is_empty()).min_by(|a, b| off(a).total_cmp(&off(b)));
        let words = sheets.iter().filter(|s| !s.plain.is_empty()).min_by(|a, b| off(a).total_cmp(&off(b)));
        // A slowed or sped up copy sings the same lines at another pace.
        let own = self::words(&track.title);
        let paced = ["slowed", "sped", "speed", "nightcore", "daycore"].iter().any(|w| own.contains(*w));
        match (timed, words) {
            (Some(sheet), _) if paced && sheet.duration > 0.0 && length > 0.0 => {
                let pace = length / sheet.duration;
                Self { synced: sheet.synced.iter().map(|(at, line)| (at * pace, line.clone())).collect(), plain: sheet.plain.clone(), ..Self::default() }
            }
            (Some(sheet), _) if off(&sheet) < 15.0 || length <= 0.0 => Self { synced: sheet.synced.clone(), plain: sheet.plain.clone(), ..Self::default() },
            (_, Some(sheet)) => Self { synced: guess(&sheet.plain, [length, sheet.duration, 200.0].into_iter().find(|l| *l > 0.0).unwrap_or_default()), guessed: true, plain: sheet.plain.clone(), missing: None },
            (Some(sheet), None) => Self { synced: sheet.synced.clone(), ..Self::default() },
            _ => Self::missing(Notice::noLyrics),
        }
    }
}
/// Only asked for when something shows lyrics, so song names are not sent out for nothing. Nothing at all means the service is down.
pub async fn sheets(track: &Track) -> Option<Vec<Sheet>> {
    let (mut found, mut answered) = (vec![], false);
    for (title, artist) in lyric_names(track) {
        let query = if artist.is_empty() { vec![("q", title)] } else { vec![("track_name", title), ("artist_name", artist)] };
        let ask = async { WEB.get("https://lrclib.net/api/search").query(&query).send().await?.error_for_status()?.json::<Value>().await };
        let Ok(json) = ask.await else { continue };
        answered = true;
        found.extend(read_sheets(&json, track));
        // Good enough to stop asking.
        let length = if track.preview { track.full } else { track.duration };
        if found.iter().any(|s| !s.synced.is_empty() && (s.duration - length).abs() < 15.0) {
            break;
        }
    }
    answered.then_some(found)
}
/// Uploads are called things like "Artist - Song (Official Audio) [prod. someone]". These are the names worth asking for, best first.
fn lyric_names(track: &Track) -> Vec<(String, String)> {
    let artist = track.artist.split([',', '&']).next().unwrap_or("").trim().to_string();
    let title = tidy_title(&track.title);
    let mut all = vec![];
    if let Some((left, right)) = [" - ", " – ", " — ", " | "].iter().find_map(|dash| title.split_once(dash)) {
        all.push((right.trim().to_string(), left.trim().to_string()));
        all.push((left.trim().to_string(), right.trim().to_string()));
    }
    all.push((title.clone(), artist.clone()));
    all.push((format!("{artist} {title}"), String::new()));
    all.push((title, String::new()));
    all.retain(|(title, _)| !title.trim().is_empty());
    let mut seen = HashSet::new();
    all.retain(|names| seen.insert(names.clone()));
    all
}
fn tidy_title(title: &str) -> String {
    let plain = without_brackets(title);
    let lower = plain.to_lowercase();
    // Lowercasing can change how long a letter is, so the cut is only made where it is still a letter's edge.
    let end = [" feat", " ft.", " ft ", " prod", " slowed", " sped up", " nightcore", " official ", " lyrics"].iter().filter_map(|w| lower.find(w)).min().filter(|at| *at > 0 && plain.is_char_boundary(*at)).unwrap_or(plain.len());
    let tidy = plain[..end].split_whitespace().collect::<Vec<_>>().join(" ").trim_matches(['-', ' ', '"', '|']).to_string();
    if tidy.is_empty() { title.trim().into() } else { tidy }
}
/// Leaves out songs that only sound alike by name.
fn read_sheets(json: &Value, track: &Track) -> Vec<Sheet> {
    let names = words(&format!("{} {}", track.title, track.artist));
    let text = |v: &Value| v.as_str().unwrap_or_default().to_string();
    json.as_array()
        .into_iter()
        .flatten()
        .map(|hit| Sheet { title: text(&hit["trackName"]), artist: text(&hit["artistName"]), duration: hit["duration"].as_f64().unwrap_or(0.0), synced: parse_lrc(&text(&hit["syncedLyrics"])), plain: text(&hit["plainLyrics"]) })
        .filter(|s| {
            let (title, artist) = (words(&tidy_title(&s.title)), words(&s.artist));
            !title.is_empty() && title.is_subset(&names) && !artist.is_disjoint(&names)
        })
        .collect()
}
/// Longer lines take longer to sing, and an empty line is a breath.
fn guess(plain: &str, length: f64) -> Vec<(f64, String)> {
    let lines: Vec<&str> = plain.lines().map(str::trim).filter(|l| !(l.starts_with('[') && l.ends_with(']'))).collect();
    let weight = |line: &str| if line.is_empty() { 1.2 } else { 1.0 + line.chars().count() as f64 / 22.0 };
    let all: f64 = lines.iter().map(|l| weight(l)).sum();
    let (start, end) = ((length * 0.06).min(14.0), length * 0.95);
    let (mut at, mut out) = (start, vec![]);
    for line in lines {
        if !line.is_empty() {
            out.push((at, line.to_string()));
        }
        at += weight(line) / all.max(1.0) * (end - start).max(0.0);
    }
    out
}
fn parse_lrc(lrc: &str) -> Vec<(f64, String)> {
    let mut lines = vec![];
    for row in lrc.lines() {
        let (mut rest, mut times) = (row, vec![]);
        // One line can carry several times when it is sung more than once.
        while let Some((stamp, after)) = rest.strip_prefix('[').and_then(|r| r.split_once(']')) {
            if let Some((Ok(minutes), Ok(seconds))) = stamp.split_once(':').map(|(m, s)| (m.parse::<f64>(), s.parse::<f64>())) {
                times.push(minutes * 60.0 + seconds);
            }
            rest = after;
        }
        lines.extend(times.into_iter().map(|t| (t, rest.trim().to_string())));
    }
    lines.sort_by(|a, b| a.0.total_cmp(&b.0));
    lines
}

/// The most vivid colour of a cover, bright enough to read on black.
pub async fn cover_color(address: String) -> Option<crate::setting::Color> {
    picture_color(&picture(address).await?)
}
pub async fn picture(address: String) -> Option<Vec<u8>> {
    Some(WEB.get(address).send().await.ok()?.bytes().await.ok()?.to_vec())
}
pub fn picture_color(bytes: &[u8]) -> Option<crate::setting::Color> {
    let picture = image::load_from_memory(bytes).ok()?.thumbnail(24, 24).to_rgb8();
    let (mut sum, mut all) = ([0.0; 3], 0.0001);
    for pixel in picture.pixels() {
        let [r, g, b] = pixel.0.map(|v| v as f64 / 255.0);
        let (most, least) = (r.max(g).max(b), r.min(g).min(b));
        let weight = 0.02 + (most - least) * most;
        for (part, value) in sum.iter_mut().zip([r, g, b]) {
            *part += value * weight;
        }
        all += weight;
    }
    let [r, g, b] = sum.map(|v| v / all);
    let lift = (0.85 / r.max(g).max(b).max(0.05)).min(3.0);
    Some(crate::setting::Color::new((r * lift).min(1.0), (g * lift).min(1.0), (b * lift).min(1.0), 1.0))
}

#[cfg(test)]
pub mod tests {
    use super::*;

    pub fn track(id: &str, title: &str, artist: &str, duration: f64) -> Track {
        Track { id: id.into(), source: Source::SoundCloud, reference: id.into(), title: title.into(), artist: artist.into(), duration, art: String::new(), thumb: String::new(), url: String::new(), preview: false, full: 0.0, locked: false, by: String::new() }
    }

    #[test]
    fn finds_the_same_recording_only() {
        let song = track("yt:1", "Halo (Radio Edit)", "Beyoncé, Someone", 261.0);
        assert!(is_same(&track("2", "Beyonce - Halo", "Beyonce", 259.0), &song));
        assert!(!is_same(&track("3", "Halo (Slowed)", "Beyonce", 262.0), &song));
        assert!(!is_same(&track("4", "Halo", "Some Fan", 261.0), &song));
        assert!(!is_same(&track("5", "Halo", "Beyonce", 300.0), &song));
        // Others may help out, but only with the very same recording.
        assert!(is_copy(&track("6", "Beyoncé - Halo (Official Video)", "Some Fan", 262.0), &song));
        assert!(!is_copy(&track("7", "Beyoncé - Halo (Kygo Remix)", "Some Fan", 261.0), &song));
        assert!(!is_copy(&track("8", "Beyoncé - Halo", "Some Fan", 270.0), &song));
        assert!(!is_copy(&track("9", "Halo", "Some Fan", 261.0), &song));
        let locked = Track { locked: true, ..track("10", "Halo", "Beyonce", 261.0) };
        let found = [vec![track("6", "Beyoncé - Halo", "Some Fan", 262.0), locked, track("2", "Halo", "Beyonce", 259.0)]];
        let ids = |own, any| rank(&found, &song, own, any).into_iter().map(|t| t.id).collect::<Vec<_>>();
        assert_eq!(ids(true, true), ["2", "10", "6"]);
        assert_eq!((ids(true, false).len(), ids(false, true)), (2, vec!["6".to_string()]));
    }
    #[test]
    fn reads_both_websites() {
        let yt = json!({ "a": [{ "musicResponsiveListItemRenderer": {
            "playlistItemData": { "videoId": "abc" },
            "flexColumns": [
                { "musicResponsiveListItemFlexColumnRenderer": { "text": { "runs": [{ "text": "Song" }] } } },
                { "musicResponsiveListItemFlexColumnRenderer": { "text": { "runs": [{ "text": "Me" }, { "text": " • " }, { "text": "Album" }, { "text": " • " }, { "text": "1:02:03" }] } } }],
            "thumbnail": { "musicThumbnailRenderer": { "thumbnail": { "thumbnails": [{ "url": "https://x/y=w60-h60-l90-rj" }] } } } } }] });
        let found = parse_youtube(&yt);
        assert_eq!((found[0].artist.as_str(), found[0].duration, found[0].art.as_str()), ("Me", 3723.0, "https://x/y=w544-h544-l90-rj"));
        let item = |id: u64, policy: &str| json!({ "id": id, "title": "T", "permalink_url": "https://soundcloud.com/a/b", "policy": policy, "embeddable_by": "all", "duration": 61400, "artwork_url": "https://i/x-large.jpg", "user": { "username": "U" } });
        let found = parse_soundcloud(&json!({ "collection": [item(1, "SNIP"), item(2, "ALLOW"), item(3, "BLOCK")] }));
        assert_eq!(found.iter().map(|t| (t.reference.as_str(), t.preview, t.duration)).collect::<Vec<_>>(), [("2", false, 61.0), ("1", true, 61.0)]);
        let upload = |title: &str, who: &str, artist: Option<&str>, verified: bool| parse_soundcloud(&json!({ "collection": [{ "id": 1, "title": title, "permalink_url": "https://soundcloud.com/a/b", "embeddable_by": "all", "user": { "username": who, "verified": verified }, "publisher_metadata": { "artist": artist } }] }))[0].by.clone();
        assert_eq!([upload("Кино - Группа крови", "mor", None, false), upload("Группа крови", "Кино", Some("Кино"), false), upload("My Song", "Me", None, false), upload("A - B", "Label", None, true)], ["mor", "", "", ""]);
        assert_eq!(next_youtube(&json!({ "a": [{ "b": { "nextContinuationData": { "continuation": "xyz" } } }] })).as_deref(), Some("xyz"));
        let media = |protocols: &[&str]| parse_soundcloud(&json!({ "collection": [{ "id": 1, "title": "T", "permalink_url": "https://soundcloud.com/a/b", "embeddable_by": "all", "media": { "transcodings": protocols.iter().map(|p| json!({ "format": { "protocol": p } })).collect::<Vec<_>>() } }] }))[0].locked;
        assert_eq!([media(&["cbc-encrypted-hls", "ctr-encrypted-hls"]), media(&["hls", "ctr-encrypted-hls"]), media(&[])], [true, false, false]);
        assert_eq!(client_id(&format!(r#"x"apiClient","data":{{"id":"{}"}}"#, "a".repeat(32))).unwrap().len(), 32);
    }
    #[test]
    fn follows_the_singing() {
        let lyrics = Lyrics { synced: parse_lrc("[ar:Me]\n[00:10.50][00:30.00]again\n[00:20.00] once "), ..Lyrics::default() };
        assert_eq!(lyrics.synced, [(10.5, "again".into()), (20.0, "once".into()), (30.0, "again".into())]);
        assert_eq!((lyrics.line(5.0), lyrics.line(10.4), lyrics.line(25.0)), (None, Some(0), Some(1)));
    }
    #[test]
    fn lyrics_are_found_for_messy_names() {
        let song = track("1", "Laufey - From The Start (Official Audio) [4K] feat. Nobody", "random uploads", 170.0);
        assert_eq!(lyric_names(&song)[0], ("From The Start".to_string(), "Laufey".to_string()));
        assert_eq!(lyric_names(&track("2", "Halo", "Beyoncé, Someone", 1.0))[0], ("Halo".to_string(), "Beyoncé".to_string()));
        let hit = |title: &str, artist: &str, duration: f64, synced: &str| json!({ "trackName": title, "artistName": artist, "duration": duration, "syncedLyrics": synced, "plainLyrics": "[Verse]\none\n\ntwo is longer\nthree" });
        let found = read_sheets(&json!([hit("From the Start", "Laufey", 169.0, "[00:10.00]one"), hit("From the Start", "Somebody Else", 170.0, "[00:99.00]no"), hit("Other", "Laufey", 170.0, "")]), &song);
        assert_eq!(found.len(), 1);
        let lyrics = Lyrics::choose(&found, &song, 170.0);
        assert_eq!((lyrics.guessed, lyrics.synced.as_slice()), (false, &[(10.0, "one".to_string())][..]));
        // Twice as slow, so everything is sung twice as late.
        assert_eq!(Lyrics::choose(&found, &track("3", "from the start slowed", "laufey", 338.0), 338.0).synced[0].0, 20.0);
    }
    #[test]
    fn lyrics_without_times_still_move() {
        let song = track("1", "A", "B", 200.0);
        let plain = Sheet { duration: 200.0, plain: "[Verse]\none\n\ntwo is longer\nthree".into(), ..Sheet::default() };
        let lyrics = Lyrics::choose(&[plain], &song, 200.0);
        assert!(lyrics.guessed && lyrics.synced.len() == 3);
        assert!(lyrics.synced.windows(2).all(|l| l[0].0 < l[1].0) && lyrics.synced[0].0 > 5.0 && lyrics.synced[2].0 < 190.0);
        assert_eq!(Lyrics::choose(&[], &song, 200.0).missing, Some(Notice::noLyrics));
    }
}
