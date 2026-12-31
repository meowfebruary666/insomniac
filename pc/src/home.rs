//! Where everything is kept: a folder of plain text files, like dotfiles.
use crate::model::{Layout, Page};
use crate::setting::{self, Problem};
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::LazyLock;
use std::time::SystemTime;

pub static HOME: LazyLock<PathBuf> = LazyLock::new(|| {
    let given = |name: &str| std::env::var_os(name).filter(|v| !v.is_empty()).map(PathBuf::from);
    let base = if cfg!(windows) { given("APPDATA") } else { given("XDG_CONFIG_HOME").or_else(|| Some(given("HOME")?.join(".config"))) };
    let home = given("INSOMNIAC_HOME").unwrap_or_else(|| base.unwrap_or_else(std::env::temp_dir).join("insomniac"));
    for folder in ["setups", "files", "inbox"] {
        _ = fs::create_dir_all(home.join(folder));
    }
    home
});

pub fn conf() -> PathBuf {
    HOME.join("insomniac.conf")
}
pub fn css() -> PathBuf {
    HOME.join("style.css")
}
pub fn setup(name: &str) -> PathBuf {
    HOME.join("setups").join(format!("{}.conf", clean(name)))
}
/// A name that is safe as a file name everywhere.
pub fn clean(name: &str) -> String {
    let name: String = name.chars().map(|c| if c.is_control() || r#"<>:"/\|?*"#.contains(c) { '-' } else { c }).take(80).collect();
    match name.trim_matches([' ', '.']) {
        "" => "unnamed".into(),
        name => name.into(),
    }
}
/// Writes next to it first, so a crash never leaves half a file.
pub fn write(path: &Path, text: &str) -> std::io::Result<()> {
    let draft = path.with_extension("new");
    fs::write(&draft, text)?;
    fs::rename(draft, path)
}
pub fn changed(path: &Path) -> Option<SystemTime> {
    fs::metadata(path).ok()?.modified().ok()
}

const HEADER: &str = "# insomniac's whole look. Save this file and the app follows at once.\n# The app writes it too, and then your own comments go. `insomniac --all` prints every setting there is.\n\n";

pub fn save(path: &Path, layout: &Layout) -> std::io::Result<()> {
    write(path, &(HEADER.to_string() + &layout.text(false)))
}
pub fn load(path: &Path) -> Option<(Layout, Vec<Problem>)> {
    let text = fs::read_to_string(path).ok()?;
    let mut layout = Layout::default();
    let problems = setting::apply(&text, &mut layout);
    if layout.pages.iter().all(|p| p.drawer) {
        layout.pages.insert(0, Page::default());
    }
    Some((layout, problems))
}
pub fn setups() -> Vec<String> {
    let mut names: Vec<String> = fs::read_dir(HOME.join("setups"))
        .into_iter()
        .flatten()
        .flatten()
        .filter_map(|f| f.path().file_name()?.to_str()?.strip_suffix(".conf").map(String::from))
        .collect();
    names.sort_by_key(|n| n.to_lowercase());
    names
}
/// Copies one of the user's own files in, so the setup keeps working when the original goes.
pub fn keep(from: &Path) -> Option<String> {
    let name = clean(from.file_name()?.to_str()?);
    let (stem, end) = name.rsplit_once('.').unwrap_or((&name, ""));
    let same = |to: &Path| fs::metadata(to).ok().map(|m| m.len()) == fs::metadata(from).ok().map(|m| m.len());
    let mut to = HOME.join("files").join(&name);
    let mut count = 2;
    while to.exists() && !same(&to) {
        to = HOME.join("files").join(format!("{stem} {count}.{end}"));
        count += 1;
    }
    if !to.exists() {
        fs::copy(from, &to).ok()?;
    }
    to.file_name()?.to_str().map(String::from)
}

/// Two openings in a row that did not last mean the setup is the problem. The last one that worked comes back.
pub fn open() -> (Layout, Vec<Problem>, bool) {
    let (counter, good) = (HOME.join("opening"), HOME.join("good.conf"));
    let tries: u32 = fs::read_to_string(&counter).ok().and_then(|t| t.trim().parse().ok()).unwrap_or(0);
    _ = fs::write(&counter, (tries + 1).to_string());
    if tries >= 2 && good.exists() {
        _ = fs::copy(conf(), setup("the one that crashed"));
        _ = fs::copy(&good, conf());
        _ = fs::write(&counter, "1");
        if let Some((layout, problems)) = load(&conf()) {
            return (layout, problems, true);
        }
    }
    load(&conf()).map_or((Layout::first(), vec![], false), |(layout, problems)| (layout, problems, false))
}
pub fn opened() {
    _ = fs::remove_file(HOME.join("opening"));
    if conf().exists() {
        _ = fs::copy(conf(), HOME.join("good.conf"));
    }
}

/// Answers the page's own requests: the players and the user's files. Nothing else can be reached through it.
pub fn answer(request: &dioxus::desktop::wry::http::Request<Vec<u8>>) -> dioxus::desktop::wry::http::Response<std::borrow::Cow<'static, [u8]>> {
    use dioxus::desktop::wry::http::Response;
    use std::io::{Read, Seek, SeekFrom};
    let gone = || Response::builder().status(404).body(vec![].into()).unwrap_or_default();
    let path = unescape(request.uri().path().trim_start_matches('/'));
    let fixed = |kind: &str, body: &'static [u8]| Response::builder().header("Content-Type", kind).header("Access-Control-Allow-Origin", "*").body(body.into()).unwrap_or_default();
    match path.as_str() {
        "players.html" => return fixed("text/html; charset=utf-8", include_bytes!("../assets/players.html")),
        "xterm.js" => return fixed("text/javascript; charset=utf-8", include_bytes!("../assets/xterm.js")),
        "nunito.woff2" => return fixed("font/woff2", include_bytes!("../assets/nunito.woff2")),
        "nunito-ext.woff2" => return fixed("font/woff2", include_bytes!("../assets/nunito-ext.woff2")),
        path => {
            const FONTS: [(&str, &[u8]); 16] = [
                ("iosevka", include_bytes!("../assets/fonts/iosevka-latin.woff2")), ("iosevka-bold", include_bytes!("../assets/fonts/iosevka-latin-bold.woff2")), ("iosevka-cyr", include_bytes!("../assets/fonts/iosevka-cyrillic.woff2")),
                ("iosevka-cyr-bold", include_bytes!("../assets/fonts/iosevka-cyrillic-bold.woff2")), ("iosevka-more", include_bytes!("../assets/fonts/iosevka-extra.woff2")), ("iosevka-more-bold", include_bytes!("../assets/fonts/iosevka-extra-bold.woff2")),
                ("jetbrains", include_bytes!("../assets/fonts/jetbrains.woff2")), ("jetbrains-ext", include_bytes!("../assets/fonts/jetbrains-ext.woff2")), ("jetbrains-cyr", include_bytes!("../assets/fonts/jetbrains-cyr.woff2")),
                ("russo", include_bytes!("../assets/fonts/russo.woff2")), ("russo-cyr", include_bytes!("../assets/fonts/russo-cyr.woff2")), ("oswald", include_bytes!("../assets/fonts/oswald.woff2")), ("oswald-cyr", include_bytes!("../assets/fonts/oswald-cyr.woff2")),
                ("pixel", include_bytes!("../assets/fonts/pixel.woff2")), ("pixel-cyr", include_bytes!("../assets/fonts/pixel-cyr.woff2")), ("segments", include_bytes!("../assets/fonts/segments.woff2")),
            ];
            let asked = path.strip_prefix("fonts/").and_then(|p| p.strip_suffix(".woff2"));
            if let Some(font) = FONTS.iter().find(|f| Some(f.0) == asked) {
                return fixed("font/woff2", font.1);
            }
        }
    }
    let Some(name) = path.strip_prefix("file/").filter(|n| !n.contains(['/', '\\', ':']) && *n != "..") else { return gone() };
    let Ok(mut file) = fs::File::open(HOME.join("files").join(name)) else { return gone() };
    let length = file.metadata().map_or(0, |m| m.len());
    let kind = kind(name);
    // Videos are asked for in parts.
    let range = request.headers().get("Range").and_then(|r| r.to_str().ok()?.strip_prefix("bytes=")?.split_once('-')).map(|(from, to)| {
        let from = from.parse::<u64>().unwrap_or(0);
        (from, to.parse::<u64>().unwrap_or(u64::MAX).min(from + (4 << 20) - 1).min(length.saturating_sub(1)))
    });
    let mut body = vec![];
    let base = Response::builder().header("Content-Type", kind).header("Access-Control-Allow-Origin", "*").header("Accept-Ranges", "bytes");
    let done = match range {
        Some((from, to)) if from <= to && length > 0 => {
            if file.seek(SeekFrom::Start(from)).is_err() || file.take(to - from + 1).read_to_end(&mut body).is_err() {
                return gone();
            }
            base.status(206).header("Content-Range", format!("bytes {from}-{to}/{length}"))
        }
        _ if file.read_to_end(&mut body).is_ok() => base,
        _ => return gone(),
    };
    done.body(body.into()).unwrap_or_default()
}
fn kind(name: &str) -> &'static str {
    match name.rsplit('.').next().unwrap_or("").to_lowercase().as_str() {
        "png" => "image/png",
        "jpg" | "jpeg" => "image/jpeg",
        "gif" => "image/gif",
        "webp" => "image/webp",
        "avif" => "image/avif",
        "svg" => "image/svg+xml",
        "mp4" | "m4v" | "mov" => "video/mp4",
        "webm" => "video/webm",
        "mp3" => "audio/mpeg",
        "wav" => "audio/wav",
        "ogg" | "oga" | "opus" => "audio/ogg",
        "m4a" => "audio/mp4",
        "flac" => "audio/flac",
        "ttf" => "font/ttf",
        "otf" => "font/otf",
        "woff2" => "font/woff2",
        _ => "application/octet-stream",
    }
}
pub fn is_video(name: &str) -> bool {
    kind(name).starts_with("video/")
}
/// The address of one of the user's files inside the app.
pub fn address(name: &str) -> String {
    let safe: String = name.bytes().map(|b| if b.is_ascii_alphanumeric() || b"-_.".contains(&b) { (b as char).to_string() } else { format!("%{b:02X}") }).collect();
    format!("{SITE}/file/{safe}")
}
/// YouTube's player wants to live on a page with a proper address.
pub const SITE: &str = if cfg!(windows) { "http://insomniac.localhost" } else { "insomniac://localhost" };

fn unescape(text: &str) -> String {
    let (bytes, mut out, mut at) = (text.as_bytes(), vec![], 0);
    while at < bytes.len() {
        let code = (bytes[at] == b'%').then(|| text.get(at + 1..at + 3).and_then(|h| u8::from_str_radix(h, 16).ok())).flatten();
        out.push(code.unwrap_or(bytes[at]));
        at += if code.is_some() { 3 } else { 1 };
    }
    String::from_utf8_lossy(&out).into_owned()
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn names_are_safe_and_addresses_come_back() {
        assert_eq!(clean("../a:b?.."), "-a-b-");
        assert_eq!(clean(" . "), "unnamed");
        let name = "my cät 100%.png";
        assert_eq!(unescape(address(name).rsplit('/').next().unwrap()), name);
        let ask = |path: &str| answer(&dioxus::desktop::wry::http::Request::builder().uri(format!("http://x{path}")).body(vec![]).unwrap()).status().as_u16();
        assert_eq!([ask("/players.html"), ask("/file/%2e%2e"), ask("/file/..%2F..%2Fetc%2Fpasswd"), ask("/file/C:%5Cx"), ask("/nope")], [200, 404, 404, 404, 404]);
    }
}
