//! Commands of the user's own, like in polybar or waybar.
//! Setups are files people send each other, so a command only ever runs after it was allowed on this computer,
//! in a window of the system that no setup can restyle. What is allowed is kept outside of the setup.
use crate::home;
use dioxus::prelude::*;
use std::collections::BTreeSet;
use std::io::Read;
use std::path::PathBuf;
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

pub static ALLOWED: GlobalSignal<BTreeSet<String>> = Signal::global(|| read(&std::fs::read_to_string(file()).unwrap_or_default()));

fn file() -> PathBuf {
    home::HOME.join("allowed-commands.json")
}
fn read(text: &str) -> BTreeSet<String> {
    serde_json::from_str(text).unwrap_or_default()
}
pub fn allowed(command: &str) -> bool {
    ALLOWED.read().contains(command)
}
/// Asks in a window of the system. Yes is remembered for exactly these letters.
pub fn ask(command: String) {
    let about = format!("{command}\n\nIt can do anything on this computer that you can. Only say yes if you know what it does. Commands from other people's setups can be harmful.");
    ask_for(command, "Run this command?", about, || {});
}
/// Asks for anything else that reaches outside of the app, and goes on when it is allowed.
pub fn ask_for(what: String, title: &'static str, about: String, then: impl FnOnce() + 'static) {
    dioxus::core::spawn_forever(async move {
        let asked = rfd::AsyncMessageDialog::new()
            .set_level(rfd::MessageLevel::Warning)
            .set_title(title)
            .set_description(about)
            .set_buttons(rfd::MessageButtons::YesNo);
        if asked.show().await == rfd::MessageDialogResult::Yes {
            ALLOWED.write().insert(what);
            _ = home::write(&file(), &serde_json::to_string_pretty(&*ALLOWED.peek()).unwrap_or_default());
            then();
        }
    });
}
pub fn forbid(command: &str) {
    ALLOWED.write().remove(command);
    _ = home::write(&file(), &serde_json::to_string_pretty(&*ALLOWED.peek()).unwrap_or_default());
}

fn shell(command: &str) -> Command {
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        let mut shell = Command::new("cmd");
        // As it is written: cmd has its own idea of quotes. And no black window flashing up.
        shell.raw_arg("/C ").raw_arg(command).creation_flags(0x0800_0000);
        shell
    }
    #[cfg(not(windows))]
    {
        let mut shell = Command::new("sh");
        shell.arg("-c").arg(command);
        shell
    }
}
/// Starts it and goes on. False when it was never allowed.
pub fn start(command: &str) -> bool {
    if !ALLOWED.peek().contains(command) {
        return false;
    }
    if let Ok(mut child) = shell(command).current_dir(&*home::HOME).stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).spawn() {
        std::thread::spawn(move || child.wait());
    }
    true
}
/// What it says. One that takes longer than ten seconds is stopped.
pub async fn output(command: String) -> String {
    if !ALLOWED.peek().contains(&command) {
        return String::new();
    }
    tokio::task::spawn_blocking(move || said(&command)).await.unwrap_or_default()
}
fn said(command: &str) -> String {
    let Ok(mut child) = shell(command).current_dir(&*home::HOME).stdin(Stdio::null()).stdout(Stdio::piped()).stderr(Stdio::null()).spawn() else { return "?".into() };
    let Some(pipe) = child.stdout.take() else { return String::new() };
    let reader = std::thread::spawn(move || {
        let mut all = vec![];
        _ = pipe.take(64 * 1024).read_to_end(&mut all);
        String::from_utf8_lossy(&all).into_owned()
    });
    let start = Instant::now();
    while !reader.is_finished() || child.try_wait().is_ok_and(|done| done.is_none()) {
        if start.elapsed() > Duration::from_secs(10) || reader.is_finished() && start.elapsed() > Duration::from_secs(2) {
            _ = child.kill();
            _ = child.wait();
            break;
        }
        std::thread::sleep(Duration::from_millis(15));
    }
    if !reader.is_finished() {
        return "?".into();
    }
    plain(&reader.join().unwrap_or_default())
}
/// Without the colours meant for terminals.
fn plain(text: &str) -> String {
    let (mut out, mut letters) = (String::new(), text.chars().peekable());
    while let Some(letter) = letters.next() {
        if letter == '\u{1b}' {
            if letters.next_if_eq(&'[').is_some() {
                while letters.next().is_some_and(|c| !('@'..='~').contains(&c)) {}
            }
        } else if letter != '\r' {
            out.push(letter);
        }
    }
    out.trim_end().into()
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn commands_answer_and_colours_go() {
        assert_eq!(plain("\u{1b}[1;31mred\u{1b}[0m and\r\nblue\n"), "red and\nblue");
        assert_eq!(said("echo hello"), "hello");
        assert_eq!(read("no list"), BTreeSet::new());
    }
}
