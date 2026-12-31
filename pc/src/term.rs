//! A real terminal: the computer's own shell in a pseudo-terminal, drawn by xterm.js. The player's words, like `search` and
//! `queue`, are functions in that shell. They tell the terminal what was asked for with a sequence no other program knows,
//! then wait for the answer and print it, so they also work in pipes and scripts.
use crate::command;
use crate::home::HOME;
use crate::model::*;
use crate::model::Action;
use crate::notice::Notice;
use crate::search::{Track, WEB};
use crate::setting::{self, Change, Now, Setting, Value as Is, Walk};
use crate::studio::Studio;
use base64::Engine;
use base64::prelude::BASE64_STANDARD;
use dioxus::prelude::ReadableExt;
use portable_pty::{ChildKiller, CommandBuilder, MasterPty, PtySize, native_pty_system};
use serde_json::{Value, json};
use std::collections::HashMap;
use std::io::{Read, Write};
use std::path::PathBuf;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, LazyLock, Mutex, mpsc};
use std::time::Duration;

struct Session {
    typed: mpsc::Sender<Vec<u8>>,
    master: Box<dyn MasterPty + Send>,
    killer: Box<dyn ChildKiller + Send + Sync>,
    key: String,
    reply: PathBuf,
    /// Sent to the page and not drawn yet. The shell waits when this gets too much.
    waiting: Arc<AtomicUsize>,
}
impl Drop for Session {
    fn drop(&mut self) {
        _ = self.killer.kill();
        _ = std::fs::remove_file(&self.reply);
    }
}
static OPEN: LazyLock<Mutex<HashMap<u64, Session>>> = LazyLock::new(Mutex::default);

/// The player's words. They are functions in the shell, so none of them may be the name of something everybody uses there.
pub const WORDS: [&str; 57] = [
    "hello", "search", "play", "next", "back", "pause", "add", "queue", "liked", "recent", "found", "like", "now", "lyrics", "cover", "vol", "mute", "seek", "shuffle", "repeat", "surprise", "sleepin", "player", "bars",
    "fetch", "clock", "cal", "banner", "gauges", "neko", "matrix", "pipes", "bonsai", "stars", "fire", "life", "fish", "donut", "maze",
    "conf", "theme", "scheme", "looks", "desktop", "moves", "setup", "mood", "page", "pages", "widgets", "undo", "customise", "alone", "words", "sources", "act", "insomniac-help",
];

// MARK: Which shell

const SHELLS: [&str; 9] = ["pwsh", "powershell", "cmd", "bash", "zsh", "fish", "nu", "wsl", "sh"];
/// Setups are files people send each other, so anything but a well-known shell has to be allowed first.
pub fn known(shell: &str) -> bool {
    shell.is_empty() || shell == "insomniac" || SHELLS.contains(&shell.trim_end_matches(".exe"))
}
fn best() -> String {
    if !cfg!(windows) { return "bash".into() }
    let there = |name: &str| std::env::var_os("PATH").is_some_and(|all| std::env::split_paths(&all).any(|p| p.is_absolute() && p.join(name).is_file()));
    if there("pwsh.exe") { "pwsh.exe" } else { "powershell.exe" }.into()
}
fn quote_ps(text: &str) -> String {
    // PowerShell takes curly quotes for quotes as well.
    text.chars().flat_map(|c| if matches!(c, '\'' | '‘' | '’' | '‚' | '‛') { vec![c, c] } else { vec![c] }).collect()
}
/// A prompt like "{green}{user} {accent}{folder}\n❯ " cut into words and names.
fn pieces(prompt: &str) -> Vec<(bool, String)> {
    let (mut out, mut rest) = (vec![], prompt);
    while let Some((before, (name, after))) = rest.split_once('{').and_then(|(b, r)| Some((b, r.split_once('}')?))) {
        out.push((false, before.to_string()));
        out.push((true, name.to_string()));
        rest = after;
    }
    out.push((false, rest.to_string()));
    out.retain(|p| !p.1.is_empty());
    out
}
fn color_code(name: &str) -> Option<String> {
    const NAMES: [&str; 8] = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"];
    match name {
        "plain" => Some("0".into()),
        "bold" => Some("1".into()),
        "accent" => Some("36".into()),
        name => NAMES.iter().position(|n| *n == name).map(|n| (30 + n).to_string()).or_else(|| NAMES.iter().position(|n| name.strip_prefix("light ") == Some(n)).map(|n| (90 + n).to_string())),
    }
}
/// Nothing in here is ever run: what the user or somebody else wrote stays text.
fn prompt_ps(prompt: &str) -> String {
    let parts: Vec<String> = pieces(prompt).into_iter().map(|(name, text)| match (name, text.as_str()) {
        (true, "user") => "$env:USERNAME".into(),
        (true, "computer") => "$env:COMPUTERNAME".into(),
        (true, "path") => "$PWD.Path".into(),
        (true, "folder") => "(Split-Path -Leaf $PWD.Path)".into(),
        (true, "time") => "(Get-Date -Format 'HH:mm')".into(),
        (true, name) if color_code(name).is_some() => format!("([char]27+'[{}m')", color_code(name).unwrap_or_default()),
        (true, name) => format!("'{{{}}}'", quote_ps(name)),
        (false, text) => format!("'{}'", quote_ps(text)),
    }).collect();
    format!("function global:prompt {{ (@({}) -join '')+[char]27+'[0m' }}; ", parts.join(","))
}
fn prompt_bash(prompt: &str) -> String {
    let parts: String = pieces(prompt).into_iter().map(|(name, text)| match (name, text.as_str()) {
        (true, "user") => "\\u".into(),
        (true, "computer") => "\\h".into(),
        (true, "path") => "\\w".into(),
        (true, "folder") => "\\W".into(),
        (true, "time") => "\\A".into(),
        (true, name) if color_code(name).is_some() => format!("\\[\\e[{}m\\]", color_code(name).unwrap_or_default()),
        (true, name) => format!("{{{}}}", name.replace('\\', "\\\\")),
        (false, text) => text.replace('\\', "\\\\"),
    }).collect();
    // Without promptvars, a $(command) in it is only letters.
    format!("shopt -u promptvars\nPS1='{}\\[\\e[0m\\]'\n", parts.replace('\'', "'\\''"))
}
/// The names of the user's own words, "np = now". They only ever stand for one of ours.
fn own_words(text: &str) -> Vec<String> {
    let fine = |w: &str| w.starts_with(|c: char| c.is_ascii_alphabetic()) && w.chars().all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-');
    text.lines().filter_map(|l| l.split_once('=')).filter(|(name, what)| fine(name.trim()) && WORDS.contains(&what.split_whitespace().next().unwrap_or_default())).map(|(name, _)| name.trim().to_string()).collect()
}
/// The player's words for PowerShell. Written without double quotes, so it survives being an argument.
fn words_ps(prompt: &str, own: &str) -> String {
    let words: Vec<String> = WORDS.iter().map(|w| w.to_string()).chain(own_words(own)).map(|w| format!("'{w}'")).collect();
    let mut out = String::from(
        "$global:OutputEncoding=[Console]::OutputEncoding=New-Object Text.UTF8Encoding $false; \
         function global:insomniac { $t=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes((($args | ForEach-Object { [string]$_ }) -join [string][char]31))); \
         [Console]::Write([char]27+']7777;'+$env:INSOMNIAC_KEY+';'+$t+[char]7); [void][Console]::ReadKey($true); \
         if (Test-Path -LiteralPath $env:INSOMNIAC_REPLY) { Get-Content -LiteralPath $env:INSOMNIAC_REPLY -Encoding UTF8 } }; ",
    );
    out += &format!("foreach ($w in {}) {{ Set-Item -Path ('function:global:'+$w) -Value ([scriptblock]::Create('if ($MyInvocation.PipelinePosition -lt $MyInvocation.PipelineLength) {{ insomniac --plain '+$w+' @args }} else {{ insomniac '+$w+' @args }}')) }}; ", words.join(","));
    out += "function global:more { if ($args -or $MyInvocation.ExpectingInput) { $input | & more.com @args } else { insomniac more } }; \
            function global:help { if ($args) { Get-Help @args } else { insomniac help } }; ";
    if !prompt.is_empty() { out += &prompt_ps(prompt) }
    out
}
fn words_bash(prompt: &str, own: &str) -> String {
    let mut out = String::from(
        "[ -f ~/.bashrc ] && . ~/.bashrc\ninsomniac() { local t; [ -t 1 ] || set -- --plain \"$@\"; t=$(printf '%s\\037' \"$@\" | base64 | tr -d '\\n'); { printf '\\033]7777;%s;%s\\007' \"$INSOMNIAC_KEY\" \"$t\"; read -rsn1 _; } </dev/tty >/dev/tty; cat \"$INSOMNIAC_REPLY\" 2>/dev/null; }\n",
    );
    for word in WORDS {
        // Where these are programs already, those stay. `insomniac cal` still works.
        let unless = if ["cal", "fish", "clock", "banner", "fetch"].contains(&word) { format!("command -v {word} >/dev/null || ") } else { String::new() };
        out += &format!("{unless}eval '{word}() {{ insomniac {word} \"$@\"; }}'\n");
    }
    for word in own_words(own) { out += &format!("eval '{word}() {{ insomniac {word} \"$@\"; }}' 2>/dev/null\n") }
    out += "more() { if [ -t 0 ] && [ $# -eq 0 ]; then insomniac more; else command more \"$@\"; fi; }\nhelp() { if [ $# -eq 0 ]; then insomniac help; else builtin help \"$@\"; fi; }\n";
    if !prompt.is_empty() { out += &prompt_bash(prompt) }
    out
}

// MARK: Sessions

/// Starts the shell. What it says comes out of the receiver.
fn start(id: u64, look: &Terminal, size: PtySize) -> Result<tokio::sync::mpsc::UnboundedReceiver<Vec<u8>>, String> {
    // Whoever started insomniac may have switched Ctrl+C off, and every program in the terminal would take that over.
    #[cfg(windows)]
    {
        unsafe extern "system" { fn SetConsoleCtrlHandler(handler: *const std::ffi::c_void, add: i32) -> i32; }
        // Without a handler this only says whether Ctrl+C is ignored.
        unsafe { SetConsoleCtrlHandler(std::ptr::null(), 0) };
    }
    let wanted = look.shell.trim();
    let shell = if wanted.is_empty() { best() } else { wanted.to_string() };
    let folder = HOME.join("terminal");
    std::fs::create_dir_all(&folder).map_err(|e| e.to_string())?;
    let (key, reply) = (format!("{:032x}", rand::random::<u128>()), folder.join(format!("{}-{id}.txt", std::process::id())));
    let name = PathBuf::from(&shell).file_stem().and_then(|s| s.to_str()).unwrap_or_default().to_lowercase();
    let mut run = if known(wanted) { CommandBuilder::new(&shell) } else {
        // The user's own line, with whatever stands behind the program.
        let mut parts = wanted.split_whitespace();
        let mut run = CommandBuilder::new(parts.next().unwrap_or_default());
        parts.for_each(|p| run.arg(p));
        run
    };
    if known(wanted) {
        match name.as_str() {
            "pwsh" | "powershell" => run.args(["-NoLogo", "-NoExit", "-Command", &words_ps(&look.prompt, &look.myWords)]),
            "bash" if !cfg!(windows) => {
                let file = folder.join("words.bash");
                std::fs::write(&file, words_bash(&look.prompt, &look.myWords)).map_err(|e| e.to_string())?;
                run.arg("--rcfile");
                run.arg(file);
            }
            _ => {}
        }
    }
    let home = std::env::var_os(if cfg!(windows) { "USERPROFILE" } else { "HOME" }).map(PathBuf::from);
    let at = Some(PathBuf::from(look.folder.trim())).filter(|p| p.is_absolute() && p.is_dir()).or(home);
    if let Some(at) = at { run.cwd(at) }
    for (name, value) in [("TERM", "xterm-256color"), ("COLORTERM", "truecolor"), ("TERM_PROGRAM", "insomniac"), ("INSOMNIAC_KEY", &key), ("INSOMNIAC_REPLY", &reply.display().to_string())] { run.env(name, value) }
    let pair = native_pty_system().openpty(size).map_err(|e| e.to_string())?;
    let mut child = pair.slave.spawn_command(run).map_err(|e| e.to_string())?;
    drop(pair.slave);
    let (mut reader, mut writer) = (pair.master.try_clone_reader().map_err(|e| e.to_string())?, pair.master.take_writer().map_err(|e| e.to_string())?);
    let (say, said) = tokio::sync::mpsc::unbounded_channel();
    let (typed, typing) = mpsc::channel::<Vec<u8>>();
    let waiting = Arc::new(AtomicUsize::new(0));
    let session = Session { typed, master: pair.master, killer: child.clone_killer(), key, reply, waiting: waiting.clone() };
    std::thread::spawn(move || {
        while let Ok(bytes) = typing.recv() {
            if writer.write_all(&bytes).and_then(|()| writer.flush()).is_err() { break }
        }
    });
    let ended = say.clone();
    std::thread::spawn(move || {
        let mut part = vec![0; 16 * 1024];
        while let Ok(n) = reader.read(&mut part) {
            if n == 0 || say.send(part[..n].to_vec()).is_err() { break }
            waiting.fetch_add(n, Ordering::Relaxed);
            while waiting.load(Ordering::Relaxed) > 1 << 20 { std::thread::sleep(Duration::from_millis(4)) }
        }
    });
    // Windows keeps the pipe open after the shell is gone, so its end is told separately, by saying nothing.
    std::thread::spawn(move || {
        _ = child.wait();
        std::thread::sleep(Duration::from_millis(150));
        _ = ended.send(vec![]);
    });
    if let Ok(mut open) = OPEN.lock() { open.insert(id, session); }
    Ok(said)
}
fn with<T>(id: u64, work: impl FnOnce(&mut Session) -> T) -> Option<T> {
    OPEN.lock().ok()?.get_mut(&id).map(work)
}
/// Shells of terminals that are gone go too.
pub fn keep(layout: &Layout) {
    if let Ok(mut open) = OPEN.lock()
        && !open.is_empty()
    {
        open.retain(|id, _| layout.widget(*id).is_some_and(|w| w.kind == WidgetKind::terminal));
    }
}

/// What the page's side of a terminal says.
pub fn hear(studio: Studio, id: u64, message: &Value) {
    let size = |v: &Value| Some(PtySize { cols: v[0].as_u64()?.clamp(2, 1000) as u16, rows: v[1].as_u64()?.clamp(1, 1000) as u16, pixel_width: 0, pixel_height: 0 });
    if let Some(text) = message["typed"].as_str() {
        with(id, |s| s.typed.send(text.as_bytes().to_vec()));
    } else if let Some(n) = message["drawn"].as_u64() {
        with(id, |s| { let left = s.waiting.load(Ordering::Relaxed); s.waiting.fetch_sub(left.min(n as usize), Ordering::Relaxed) });
    } else if let Some(size) = size(&message["size"]) {
        with(id, |s| s.master.resize(size));
    } else if let Some(size) = size(&message["open"]) {
        let Some(look) = studio.base.peek().widget(id).map(|w| w.options.terminal.clone()) else { return };
        let tell = move |what: Value| studio.page_order(json!({ "term": id, "say": what }));
        let refused = !known(look.shell.trim()) && !command::allowed(look.shell.trim());
        if look.shell.trim() == "insomniac" || refused {
            return tell(json!({ "own": true, "why": if refused { studio.music.word(Notice::askFirst, &[("command", &look.shell)]) } else { String::new() } }));
        }
        let shell = look.shell.trim().trim_end_matches(".exe");
        let words = matches!(shell, "" | "pwsh" | "powershell") || shell == "bash" && !cfg!(windows);
        match start(id, &look, size) {
            Err(why) => tell(json!({ "own": true, "why": why })),
            Ok(mut said) => _ = dioxus::core::spawn_forever(async move {
                tell(json!({ "started": true, "words": words }));
                while let Some(mut bytes) = said.recv().await {
                    let mut over = bytes.is_empty();
                    while !over && bytes.len() < 1 << 16 && let Ok(more) = said.try_recv() {
                        over = more.is_empty();
                        bytes.extend(more);
                    }
                    if !bytes.is_empty() { tell(json!({ "data": BASE64_STANDARD.encode(&bytes) })) }
                    if over { break }
                }
                if let Ok(mut open) = OPEN.lock() { open.remove(&id); }
                tell(json!({ "ended": true }));
            }),
        };
    } else if let (Some(key), Some(n)) = (message["key"].as_str(), message["check"].as_u64()) {
        // Only the shell's own functions know the key, so a text file that is shown cannot order anything.
        let right = with(id, |s| s.key == key).unwrap_or(false);
        studio.page_order(json!({ "term": id, "answer": n, "value": right }));
    } else if let Some(text) = message["reply"].as_str() {
        with(id, |s| {
            _ = std::fs::write(&s.reply, text);
            s.typed.send(b"\r".to_vec())
        });
    } else if let Some(n) = message["ask"].as_u64() {
        let (what, with) = (message["what"].as_str().unwrap_or_default().to_string(), message["with"].clone());
        dioxus::core::spawn_forever(async move {
            let value = ask(studio, id, &what, &with).await;
            studio.page_order(json!({ "term": id, "answer": n, "value": value }));
        });
    }
}

// MARK: What the player's words need

fn library(name: &str) -> Library {
    Library::from_id(name).unwrap_or(Library::search)
}
async fn ask(studio: Studio, id: u64, what: &str, with: &Value) -> Value {
    let music = studio.music;
    let text = |name: &str| with[name].as_str().unwrap_or_default().to_string();
    let song = |t: &Track| json!({ "id": t.id, "title": t.title, "artist": t.artist, "by": t.by, "time": t.duration, "from": t.source.id(), "preview": t.preview, "liked": music.liked.peek().iter().any(|l| l.id == t.id), "art": t.art, "thumb": t.thumb });
    let rows = |list: Library| -> Value { music.rows(list).iter().map(|r| song(&r.track)).collect() };
    match what {
        "search" => {
            music.search(text("text")).await;
            json!({ "rows": rows(Library::search), "note": music.note.peek().clone(), "more": !music.rest.peek().is_empty() })
        }
        "more" => {
            let before = music.rows(Library::search).len();
            // A page can have nothing new in it, so a few are tried.
            for _ in 0..3 {
                if music.search_more().await > 0 || music.rest.peek().is_empty() { break }
            }
            json!({ "rows": rows(Library::search), "from": before, "more": !music.rest.peek().is_empty() })
        }
        "list" => json!({ "rows": rows(library(&text("list"))), "more": !music.rest.peek().is_empty() }),
        "song" => {
            let (list, at) = (library(&text("list")), with["at"].as_u64().unwrap_or(0) as usize);
            let Some(row) = music.rows(list).get(at).map(|r| crate::player::Row { track: r.track.clone(), entry: r.entry }) else { return Value::Null };
            let found = song(&row.track);
            match text("do").as_str() {
                "add" => music.add(row.track),
                "like" => music.toggle_like(&row.track),
                _ => music.play(&row, list),
            }
            found
        }
        "now" => {
            let track = music.track();
            json!({
                "song": track.as_ref().map(song), "state": format!("{:?}", music.state.now()), "time": music.time.now(), "length": music.duration.now(), "volume": music.volume.now(), "muted": music.muted.now(),
                "shuffle": music.queue.peek().shuffled, "repeat": format!("{:?}", music.queue.peek().repeat), "playing": music.source().map(|s| s.id()),
            })
        }
        "lyrics" => {
            music.want_lyrics();
            for _ in 0..60 {
                if music.lyrics.peek().is_some() || music.queue.peek().current().is_none() { break }
                tokio::time::sleep(Duration::from_millis(150)).await;
            }
            music.lyrics.peek().as_ref().map_or(Value::Null, |l| json!({ "lines": l.synced, "guessed": l.guessed, "missing": l.missing.map(|m| music.word(m, &[])) }))
        }
        "picture" => {
            // Only the covers of songs, which are on the open web.
            let address = text("address");
            if !address.starts_with("https://") { return Value::Null }
            let load = async { WEB.get(&address).send().await.ok()?.bytes().await.ok() };
            load.await.filter(|b| b.len() < 8 << 20).map_or(Value::Null, |b| json!(format!("data:image/{};base64,{}", if b.starts_with(b"\x89PNG") { "png" } else { "jpeg" }, BASE64_STANDARD.encode(&b))))
        }
        "facts" => {
            let own = studio.layout.peek().widget(id).map(|w| (w.options.facts.clone(), w.options.art.clone())).unwrap_or_default();
            json!({ "facts": crate::ui::widgets::fill_in(studio, &own.0), "art": own.1 })
        }
        "fill" => json!(crate::ui::widgets::fill_in(studio, &text("text"))),
        "settings" => {
            let layout = studio.base.peek().clone();
            let words: Vec<String> = text("find").to_lowercase().split_whitespace().map(String::from).collect();
            let all = setting::entries(&layout);
            let shown = |e: &&setting::Entry| { let whole = format!("{} {} {}", layout.title(&e.section), e.label, e.path()).to_lowercase(); words.iter().all(|w| whole.contains(w.as_str())) };
            let count = all.iter().filter(shown).count();
            json!({ "count": count, "rows": all.iter().filter(shown).take(with["most"].as_u64().unwrap_or(40) as usize).map(|e| json!({
                "path": e.path(), "label": e.label, "of": layout.title(&e.section), "value": e.value.write(), "range": e.range.map(|r| [r.0, r.1]),
                "choices": if let Is::Choice(_, all) = &e.value { all.iter().map(|c| c.0).collect() } else { vec![] },
            })).collect::<Vec<_>>() })
        }
        "set" => {
            let (path, value) = (text("path"), text("value"));
            let mut copy = studio.base.peek().clone();
            let now = setting::entries(&copy).into_iter().find(|e| e.path() == todays_name(&path));
            // Words are written without quotes here.
            let value = if matches!(now.as_ref().map(|e| &e.value), Some(Is::Text(_))) && value != "same" && !value.starts_with('"') { json!(value).to_string() } else { value };
            match setting::change(&mut copy, &path, &Change::Set(&value)) {
                Ok(()) => {
                    studio.set(&path, &value);
                    let new = setting::entries(&*studio.base.peek()).into_iter().find(|e| e.path() == todays_name(&path)).map(|e| e.value.write());
                    json!({ "path": path, "before": now.map(|e| e.value.write()), "value": new })
                }
                Err(why) => json!({ "wrong": why }),
            }
        }
        "names" => json!(match text("of").as_str() {
            "theme" => Preset::all().iter().map(|p| p.name.to_string()).collect::<Vec<_>>(),
            "scheme" => crate::rice::SCHEMES.iter().map(|s| s.name.to_string()).collect(),
            "looks" => crate::rice::RICES.iter().map(|r| r.name.to_string()).collect(),
            "desktop" => crate::desk::DESKTOPS.iter().map(|d| d.like.to_string()).collect(),
            "moves" => crate::anim::SETS.iter().map(|s| s.0.to_string()).collect(),
            "setup" => studio.setups.peek().clone(),
            "mood" => studio.base.peek().moods.iter().map(|m| m.name.clone()).collect(),
            "page" => studio.base.peek().pages.iter().map(|p| p.name.clone()).collect(),
            "widget" => WidgetKind::ALL.iter().map(|k| k.id().to_string()).collect(),
            _ => Action::ALL.iter().map(|a| a.id().to_string()).collect(),
        }),
        // Any order that also works from outside of the app, except those that would end up here again.
        "act" => {
            let words: Vec<String> = with["words"].as_array().into_iter().flatten().filter_map(|w| w.as_str().map(String::from)).collect();
            json!(studio.ordered(words).await)
        }
        "add" => WidgetKind::from_id(&text("kind")).map_or(Value::Null, |kind| { studio.add(kind, None); json!(true) }),
        "customise" => {
            studio.customise(true);
            studio.pick(id);
            Value::Null
        }
        "alone" => {
            let path = studio.base.peek().path(id).map(|p| format!("{p}.options.terminal.alone"));
            let now = studio.base.peek().widget(id).is_some_and(|w| w.options.terminal.alone);
            if let Some(path) = path { studio.set(&path, if now { "off" } else { "on" }) }
            json!(!now)
        }
        "volume" => { music.set_volume(with["to"].as_f64().unwrap_or(50.0)); music.keep_volume(); Value::Null }
        "seek" => { music.seek(with["to"].as_f64().unwrap_or(0.0)); Value::Null }
        _ => Value::Null,
    }
}

/// Everything the page needs to know about how a terminal looks.
pub fn look(layout: &Layout, widget: &Widget) -> String {
    let term = &widget.options.terminal;
    let mut walk = Walk::at("terminal");
    term.walk(&mut walk);
    let mut out: serde_json::Map<String, Value> = walk.out.into_iter().map(|e| (e.key.clone(), match e.value {
        Is::Color(c) => c.map_or(Value::Null, |c| json!(c.to_string())),
        Is::Number(n) => json!(n),
        Is::Flag(f) => json!(f),
        Is::Choice(c, _) => json!(c),
        Is::Text(t) => json!(t),
    })).collect();
    let base = layout.palette.colors();
    let white = crate::setting::Color::hex(0xffffff, 1.0);
    let slots = [1, 8, 11, 10, 13, 14, 12, 5, 3, 8, 11, 10, 13, 14, 12, 7];
    let own = [term.color0, term.color1, term.color2, term.color3, term.color4, term.color5, term.color6, term.color7, term.color8, term.color9, term.color10, term.color11, term.color12, term.color13, term.color14, term.color15];
    let colors: Vec<String> = own.iter().zip(slots).enumerate().map(|(n, (own, slot))| own.unwrap_or(if (9..15).contains(&n) { base[slot].toward(white, 0.25) } else { base[slot] }).to_string()).collect();
    out.insert("colors".into(), json!(colors));
    out.insert("ink".into(), json!(term.ink.or(widget.look.text).unwrap_or(layout.theme.text).to_string()));
    out.insert("accent".into(), json!(term.accent.or(widget.look.accent).unwrap_or(layout.theme.accent).to_string()));
    out.insert("family".into(), json!(crate::ui::font(&term.font)));
    out.insert("commands".into(), json!(WORDS.as_slice()));
    out.insert("version".into(), json!(env!("CARGO_PKG_VERSION")));
    Value::Object(out).to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_prompt_is_only_text() {
        assert_eq!(prompt_ps("{green}{user}{plain} it's $(x)"), "function global:prompt { (@(([char]27+'[32m'),$env:USERNAME,([char]27+'[0m'),' it''s $(x)') -join '')+[char]27+'[0m' }; ");
        assert_eq!(prompt_bash("{accent}{folder} \\ '$(x)' {odd}"), "shopt -u promptvars\nPS1='\\[\\e[36m\\]\\W \\\\ '\\''$(x)'\\'' {odd}\\[\\e[0m\\]'\n");
        assert_eq!(quote_ps("a’b"), "a’’b");
    }
    #[test]
    fn the_page_gets_every_setting_by_its_name() {
        let widget = Widget::new(WidgetKind::terminal);
        let look: Value = serde_json::from_str(&look(&Layout::default(), &widget)).unwrap();
        for name in ["scrollback", "size", "thick", "starts", "row", "artRamp", "toySpeed", "cursor"] { assert!(!look[name].is_null(), "{name} is missing in {look}"); }
        assert_eq!((look["cursor"].as_str(), look["colors"].as_array().unwrap().len()), (Some("block"), 16));
    }
    #[test]
    fn only_well_known_shells_start_unasked() {
        assert!(known("") && known("bash") && known("pwsh.exe") && known("insomniac"));
        assert!(!known("bash -c evil") && !known("C:\\evil.exe") && !known("./bash"));
        assert!(!words_ps("{user}", "np = now").contains('"')); assert_eq!(own_words("np = now\na;b = now\nx = rm -rf\nq=queue"), ["np", "q"]);
    }
    /// The whole way round with a real shell: a word is asked for, answered, and goes through a pipe.
    #[cfg(unix)]
    #[test]
    fn the_shell_asks_and_gets_its_answer() {
        let look = Terminal { shell: "bash".into(), ..Terminal::default() };
        let mut said = start(77, &look, PtySize { rows: 24, cols: 80, pixel_width: 0, pixel_height: 0 }).unwrap();
        with(77, |s| s.typed.send(b"queue 'a b' | tr a-z A-Z; echo done-$((40+2)); exit\n".to_vec())).unwrap().unwrap();
        let (mut all, mut answered) = (String::new(), false);
        while let Some(bytes) = said.blocking_recv() {
            if bytes.is_empty() { break }
            all += &String::from_utf8_lossy(&bytes);
            if !answered && let Some(asked) = all.split_once("\u{1b}]7777;").and_then(|a| a.1.split_once('\u{7}')).map(|a| a.0.to_string()) {
                answered = true;
                let (key, words) = asked.split_once(';').unwrap();
                assert!(with(77, |s| s.key == key).unwrap());
                assert_eq!(BASE64_STANDARD.decode(words).unwrap(), b"--plain\x1fqueue\x1fa b\x1f");
                with(77, |s| { std::fs::write(&s.reply, "one song\n").unwrap(); s.typed.send(b"\r".to_vec()) }).unwrap().unwrap();
            }
        }
        assert!(all.contains("ONE SONG") && all.contains("done-42"), "{all}");
    }
}
