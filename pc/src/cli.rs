//! `insomniac next` and friends: orders for the app that is already running, so scripts, bars and window managers can steer it.
use crate::home::HOME;
use crate::model::{Action, Layout};
use std::fs;
use std::path::PathBuf;
use std::time::{Duration, Instant};

const HELP: &str = "insomniac                      open the player
insomniac status               what is playing, as JSON
insomniac play \"a song\"        search and play the first result
insomniac search \"a song\"
insomniac set \"theme.radius = 4\"
insomniac load friend.conf
insomniac --all                every setting there is
insomniac --folder             where the config lives

Any action works too, with a number or a name after it when it needs one:";

/// True when this start was only an order, and no window should open.
pub fn run(words: &[String], running: bool) -> bool {
    match words.first().map(String::as_str) {
        None => return false,
        Some("--help" | "-h" | "help") => {
            let actions: Vec<&str> = Action::ALL.iter().map(|a| a.id()).collect();
            println!("{HELP}\n{}", actions.join(" "));
        }
        Some("--folder") => println!("{}", HOME.display()),
        Some("--all") => println!("{}", crate::home::load(&crate::home::conf()).map_or_else(Layout::first, |l| l.0).text(true)),
        Some(_) if !running => eprintln!("insomniac is not open"),
        Some(_) => {
            let name = format!("{}-{}", std::process::id(), chrono::Local::now().timestamp_millis());
            let (order, reply) = (HOME.join("inbox").join(format!("{name}.order")), HOME.join("inbox").join(format!("{name}.reply")));
            let mut words = words.to_vec();
            // The app has its own folder, so a file is told by its whole address.
            if words[0] == "load"
                && let Some(full) = words.get(1).and_then(|p| fs::canonicalize(p).ok())
            {
                words[1] = full.display().to_string();
            }
            if fs::write(order.with_extension("new"), serde_json::to_string(&words).unwrap_or_default()).and_then(|()| fs::rename(order.with_extension("new"), &order)).is_err() {
                eprintln!("could not reach insomniac");
                return true;
            }
            let start = Instant::now();
            while start.elapsed() < Duration::from_secs(25) {
                std::thread::sleep(Duration::from_millis(50));
                if let Ok(answer) = fs::read_to_string(&reply) {
                    _ = fs::remove_file(&reply);
                    if !answer.is_empty() {
                        println!("{}", answer.trim_end());
                    }
                    return true;
                }
            }
            eprintln!("insomniac did not answer");
        }
    }
    true
}

/// Orders that came in, and where each answer goes.
pub fn inbox() -> Vec<(Vec<String>, PathBuf)> {
    let mut orders: Vec<PathBuf> = fs::read_dir(HOME.join("inbox")).into_iter().flatten().flatten().map(|f| f.path()).filter(|p| p.extension().is_some_and(|e| e == "order")).collect();
    orders.sort();
    orders
        .into_iter()
        .filter_map(|path| {
            let text = fs::read_to_string(&path).ok()?;
            _ = fs::remove_file(&path);
            Some((serde_json::from_str(&text).ok()?, path.with_extension("reply")))
        })
        .collect()
}
