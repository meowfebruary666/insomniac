#![cfg_attr(all(windows, not(debug_assertions)), windows_subsystem = "windows")]
mod anim;
mod cli;
mod command;
mod desk;
mod export;
mod home;
mod live;
mod model;
mod notice;
mod player;
mod queue;
mod rice;
mod scene;
mod search;
mod setting;
mod sound;
mod studio;
#[cfg(test)]
mod tests;
mod term;
mod ui;

use dioxus::desktop::tao::dpi::{LogicalPosition, LogicalSize};
use dioxus::desktop::{Config, WindowBuilder, window};
use std::cell::Cell;

fn main() {
    std::sync::LazyLock::force(&ui::widgets::OPENED);
    to_console();
    let words: Vec<String> = std::env::args().skip(1).collect();
    // One window at a time, or two would fight over the same files. The lock goes with the program.
    let lock = std::fs::OpenOptions::new().create(true).truncate(false).write(true).open(home::HOME.join("lock"));
    let first = lock.as_ref().is_ok_and(|l| l.try_lock().is_ok());
    if cli::run(&words, !first) {
        return;
    }
    if !first {
        cli::run(&["show".into()], true);
        return;
    }
    let spot: Option<[f64; 4]> = std::fs::read(home::HOME.join("window.json")).ok().and_then(|d| serde_json::from_slice(&d).ok());
    let [w, h, x, y] = spot.unwrap_or([1180.0, 760.0, f64::NAN, f64::NAN]);
    let mut builder = WindowBuilder::new()
        .with_title("insomniac")
        .with_transparent(true)
        .with_decorations(false)
        .with_inner_size(LogicalSize::new(w.max(320.0), h.max(200.0)))
        .with_min_inner_size(LogicalSize::new(320.0, 200.0));
    // Windows paints white behind a see-through window that has its shadow.
    #[cfg(windows)]
    {
        use dioxus::desktop::tao::platform::windows::WindowBuilderExtWindows;
        builder = builder.with_undecorated_shadow(false);
    }
    if let Ok(icon) = image::load_from_memory(include_bytes!("../assets/icon.png")) {
        let (w, h) = (icon.width(), icon.height());
        builder = builder.with_window_icon(dioxus::desktop::tao::window::Icon::from_rgba(icon.into_rgba8().into_raw(), w, h).ok());
    }
    if x.is_finite() && y.is_finite() {
        builder = builder.with_position(LogicalPosition::new(x, y));
    }
    let config = Config::new()
        .with_window(builder)
        .with_menu(None)
        .with_background_color((0, 0, 0, 0))
        .with_disable_context_menu(!cfg!(debug_assertions))
        .with_data_directory(home::HOME.join("webview"))
        // Dioxus serves the window from an http address that only exists in here. Browsers unlock protected songs on secure pages only,
        // so that one address counts as secure. The rest is what wry sets when nothing is given.
        .with_windows_browser_args("--disable-features=msWebOOUI,msPdfOOUI,msSmartScreenProtection --autoplay-policy=no-user-gesture-required --unsafely-treat-insecure-origin-as-secure=http://dioxus.index.html")
        .with_custom_protocol("insomniac", |_, request| home::answer(&request));
    dioxus::LaunchBuilder::desktop().with_cfg(config).launch(ui::App);
}

/// The window opens where it was closed.
fn remember_window() {
    thread_local!(static LAST: Cell<[f64; 4]> = const { Cell::new([0.0; 4]) });
    let it = &window().window;
    if it.is_maximized() || it.is_minimized() || it.fullscreen().is_some() {
        return;
    }
    let scale = it.scale_factor();
    let (size, at) = (it.inner_size().to_logical::<f64>(scale), it.outer_position().unwrap_or_default().to_logical::<f64>(scale));
    let now = [size.width, size.height, at.x, at.y];
    if LAST.replace(now) != now {
        _ = std::fs::write(home::HOME.join("window.json"), serde_json::to_string(&now).unwrap_or_default());
    }
}

/// A windowed program has no console on Windows, so orders typed in one would answer nothing.
fn to_console() {
    #[cfg(windows)]
    {
        #[link(name = "kernel32")]
        unsafe extern "system" {
            fn AttachConsole(process: u32) -> i32;
        }
        // SAFETY: takes a number and touches no memory of ours. It fails harmlessly when there is no console.
        unsafe { AttachConsole(u32::MAX) };
    }
}

fn blur_behind(kind: model::Behind, dark: bool) {
    #[cfg(windows)]
    {
        use dioxus::desktop::tao::platform::windows::WindowExtWindows;
        use model::Behind;
        use dioxus::desktop::tao::window::Theme;
        window().window.set_undecorated_shadow(kind != Behind::none);
        // Otherwise Windows blurs in its own light or dark, which may be the wrong one for the text.
        window().window.set_theme(Some(if dark { Theme::Dark } else { Theme::Light }));
        let it = &*window().window;
        _ = window_vibrancy::clear_acrylic(it);
        _ = window_vibrancy::clear_mica(it);
        _ = match kind {
            Behind::none => Ok(()),
            Behind::blur => window_vibrancy::apply_acrylic(it, Some((0, 0, 0, 1))),
            Behind::mica => window_vibrancy::apply_mica(it, Some(dark)),
        };
    }
    #[cfg(not(windows))]
    let _ = (kind, dark);
}
