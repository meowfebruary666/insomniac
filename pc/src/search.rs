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
}
/// One source failing must not hide the other's results.
pub async fn both(query: &str, youtube: bool, soundcloud: bool) -> Found {
    let yt = async { if youtube { you_tube(query, SONGS).await } else { Some(vec![]) } };
    let sc = async { if soundcloud { sound_cloud(query).await } else { Some(vec![]) } };
    let (yt, sc) = tokio::join!(yt, sc);
    let failed = [(yt.is_none(), Source::YouTube), (sc.is_none(), Source::SoundCloud)].into_iter().filter(|f| f.0).map(|f| f.1).collect();
    Found { tracks: interleave(yt.unwrap_or_default(), sc.unwrap_or_default()), failed }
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

/// Labels keep many songs out of other apps. These are the artist's own other uploads of the same recording, which may be allowed.
pub async fn other_versions(track: &Track) -> Vec<Track> {
    let query = format!("{} {}", track.artist, track.title);
    let (sc, yt) = tokio::join!(sound_cloud(&query), you_tube(&query, VIDEOS));
    [sc, yt]
        .into_iter()
        .flat_map(|found| {
            let mut same: Vec<Track> = found.unwrap_or_default().into_iter().filter(|t| is_same(t, track)).collect();
            same.sort_by(|a, b| (a.duration - track.duration).abs().total_cmp(&(b.duration - track.duration).abs()));
            same.truncate(2);
            same
        })
        .collect()
}
fn is_same(other: &Track, track: &Track) -> bool {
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

async fn you_tube(query: &str, kind: &str) -> Option<Vec<Track>> {
    let body = json!({
        "context": { "client": { "clientName": "WEB_REMIX", "clientVersion": "1.20261201.01.00", "hl": "en", "gl": "US" } },
        "query": query, "params": kind,
    });
    let answer = WEB.post("https://music.youtube.com/youtubei/v1/search?prettyPrint=false").header("Origin", "https://music.youtube.com").json(&body).send().await.ok()?;
    if !answer.status().is_success() {
        return None;
    }
    Some(parse_youtube(&answer.json().await.ok()?))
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
async fn sound_cloud(query: &str) -> Option<Vec<Track>> {
    // The key expires, so a refused request gets one retry with a fresh one.
    for _ in 0..2 {
        let answer = WEB.get("https://api-v2.soundcloud.com/search/tracks").query(&[("q", query), ("limit", "20"), ("client_id", &key().await?)]).send().await.ok()?;
        if answer.status().is_success() {
            return Some(parse_soundcloud(&answer.json().await.ok()?));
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
            Some(Track {
                id: format!("sc:{id}"),
                source: Source::SoundCloud,
                reference: id.to_string(),
                title: title.into(),
                artist: text(&item["publisher_metadata"]["artist"]).or(text(&item["user"]["username"])).unwrap_or("Unknown artist".into()),
                duration: (item["duration"].as_f64().unwrap_or(0.0) / 1000.0).round(),
                art: cover.replace("-large.", "-t500x500."),
                thumb: cover,
                url: url.into(),
                preview: item["policy"] == "SNIP",
            })
        })
        .collect();
    tracks.sort_by_key(|t| t.preview);
    tracks
}

// MARK: Lyrics

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Lyrics {
    pub synced: Vec<(f64, String)>,
    pub plain: String,
    pub missing: Option<Notice>,
}
impl Lyrics {
    /// The line being sung at this moment.
    pub fn line(&self, time: f64) -> Option<usize> {
        self.synced.iter().rposition(|l| l.0 <= time + 0.2)
    }
    /// Only asked for when something shows lyrics, so song names are not sent out for nothing.
    pub async fn fetch(track: &Track) -> Self {
        let ask = async { WEB.get("https://lrclib.net/api/search").query(&[("track_name", &track.title), ("artist_name", &track.artist)]).send().await?.error_for_status()?.json().await };
        ask.await.map_or(Self { missing: Some(Notice::lyricsDown), ..Self::default() }, |json: Value| Self::pick(&json, track))
    }
    fn pick(json: &Value, track: &Track) -> Self {
        let off = |hit: &Value| (hit["duration"].as_f64().unwrap_or(f64::INFINITY) - track.duration).abs();
        let mut hits: Vec<&Value> = json.as_array().into_iter().flatten().collect();
        hits.sort_by(|a, b| off(a).total_cmp(&off(b)));
        let has = |hit: &Value, key: &str| hit[key].as_str().filter(|t| !t.is_empty()).map(String::from);
        if !track.preview
            && let Some(lrc) = hits.iter().filter(|h| off(h) < 4.0).find_map(|h| has(h, "syncedLyrics"))
        {
            return Self { synced: parse_lrc(&lrc), ..Self::default() };
        }
        match hits.iter().find_map(|h| has(h, "plainLyrics")) {
            Some(plain) => Self { plain, ..Self::default() },
            None => Self { missing: Some(Notice::noLyrics), ..Self::default() },
        }
    }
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
    let bytes = WEB.get(address).send().await.ok()?.bytes().await.ok()?;
    let picture = image::load_from_memory(&bytes).ok()?.thumbnail(24, 24).to_rgb8();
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
        Track { id: id.into(), source: Source::SoundCloud, reference: id.into(), title: title.into(), artist: artist.into(), duration, art: String::new(), thumb: String::new(), url: String::new(), preview: false }
    }

    #[test]
    fn finds_the_same_recording_only() {
        let song = track("yt:1", "Halo (Radio Edit)", "Beyoncé, Someone", 261.0);
        assert!(is_same(&track("2", "Beyonce - Halo", "Beyonce", 259.0), &song));
        assert!(!is_same(&track("3", "Halo (Slowed)", "Beyonce", 262.0), &song));
        assert!(!is_same(&track("4", "Halo", "Some Fan", 261.0), &song));
        assert!(!is_same(&track("5", "Halo", "Beyonce", 300.0), &song));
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
        assert_eq!(client_id(&format!(r#"x"apiClient","data":{{"id":"{}"}}"#, "a".repeat(32))).unwrap().len(), 32);
    }
    #[test]
    fn follows_the_singing() {
        let lyrics = Lyrics { synced: parse_lrc("[ar:Me]\n[00:10.50][00:30.00]again\n[00:20.00] once "), ..Lyrics::default() };
        assert_eq!(lyrics.synced, [(10.5, "again".into()), (20.0, "once".into()), (30.0, "again".into())]);
        assert_eq!((lyrics.line(5.0), lyrics.line(10.4), lyrics.line(25.0)), (None, Some(0), Some(1)));
    }
}
