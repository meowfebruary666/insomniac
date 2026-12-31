//! The app's colours for other programs, like pywal and matugen do it. The files lie in the folder `colours` next to
//! insomniac.conf, so nothing of anybody else's is ever changed. A command that should follow has to be allowed first.
use crate::home;
use crate::model::*;
use crate::rice::NAMES;
use crate::setting::Color;

/// Every colour by name: the sixteen, and what the theme uses right now.
pub fn colours(layout: &Layout, cover: Option<Color>) -> Vec<(&'static str, Color)> {
    let theme = &layout.theme;
    let accent = if theme.accentFromCover { cover.unwrap_or(theme.accent) } else { theme.accent };
    NAMES.into_iter().zip(layout.palette.colors()).chain([("accent", accent), ("ink", theme.text), ("glass", theme.glass), ("button", theme.button), ("symbol", theme.icon), ("screen", layout.back.color)]).collect()
}
/// The usual sixteen of a terminal: dark ones first, then the same again a little brighter.
fn terminal(all: &[(&str, Color)]) -> [Color; 16] {
    let get = |name: &str| all.iter().find(|c| c.0 == name).map_or(Color::default(), |c| c.1);
    ["raised", "red", "green", "yellow", "blue", "purple", "teal", "soft", "faded", "red", "green", "orange", "blue", "purple", "teal", "bright"].map(get)
}
const TERMINAL: [&str; 8] = ["black", "red", "green", "yellow", "blue", "purple", "cyan", "white"];

/// The file's usual name and what is in it.
pub fn written(export: &Export, layout: &Layout, cover: Option<Color>) -> (String, String) {
    let all = colours(layout, cover);
    let get = |name: &str| all.iter().find(|c| c.0 == name).map_or(Color::default(), |c| c.1);
    let hex = |name: &str| get(name).solid();
    let bare = |c: Color| c.solid().trim_start_matches('#').to_string();
    let sixteen = terminal(&all);
    let (back, text, accent, chosen) = (hex("back"), hex("text"), hex("accent"), hex("chosen"));
    let lines = |make: &dyn Fn(&str, Color) -> String| all.iter().map(|(name, c)| make(name, *c) + "\n").collect::<String>();
    let numbered = |make: &dyn Fn(usize, String) -> String| sixteen.iter().enumerate().map(|(n, c)| make(n, c.solid()) + "\n").collect::<String>();
    let mut json: serde_json::Map<String, serde_json::Value> = Default::default();
    let mut put = |key: &str, value: String| _ = json.insert(key.into(), value.into());
    let (name, out) = match export.kind {
        ExportKind::own => ("mine.txt", filled(&export.template, &all, layout)),
        ExportKind::css => ("colours.css", format!(":root {{\n{}}}\n", lines(&|n, c| format!("  --{n}: {c};")))),
        ExportKind::json => {
            all.iter().for_each(|(n, c)| put(n, c.solid()));
            ("colours.json", pretty(json))
        }
        ExportKind::waybar => ("colours-bar.css", lines(&|n, c| format!("@define-color {n} {};", c.solid())) + &format!(":root {{\n{}}}\n", lines(&|n, c| format!("  --{n}: {};", c.solid())))),
        ExportKind::kitty => ("kitty.conf", format!("background {back}\nforeground {text}\ncursor {accent}\nselection_background {chosen}\nselection_foreground {text}\nactive_border_color {accent}\n{}", numbered(&|n, c| format!("color{n} {c}")))),
        ExportKind::alacritty => {
            let part = |title: &str, from: usize| format!("[colors.{title}]\n{}\n", (0..8).map(|n| format!("{} = \"{}\"\n", ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"][n], sixteen[from + n].solid())).collect::<String>());
            ("alacritty.toml", format!("[colors.primary]\nbackground = \"{back}\"\nforeground = \"{text}\"\n\n{}{}", part("normal", 0), part("bright", 8)))
        }
        ExportKind::foot => ("foot.ini", format!("[colors]\nbackground={}\nforeground={}\n{}", bare(get("back")), bare(get("text")), (0..16).map(|n| format!("{}{}={}\n", if n < 8 { "regular" } else { "bright" }, n % 8, bare(sixteen[n]))).collect::<String>())),
        ExportKind::ghostty => ("ghostty", format!("background = {back}\nforeground = {text}\ncursor-color = {accent}\n{}", numbered(&|n, c| format!("palette = {n}={c}")))),
        ExportKind::xresources => ("Xresources", format!("*background: {back}\n*foreground: {text}\n*cursorColor: {accent}\n{}", numbered(&|n, c| format!("*color{n}: {c}")))),
        ExportKind::windowsTerminal => {
            put("name", "insomniac".into());
            put("background", back);
            put("foreground", text);
            put("cursorColor", accent);
            put("selectionBackground", chosen);
            TERMINAL.iter().enumerate().for_each(|(n, name)| {
                put(name, sixteen[n].solid());
                put(&format!("bright{}{}", name[..1].to_uppercase(), &name[1..]), sixteen[n + 8].solid());
            });
            ("windows-terminal.json", pretty(json))
        }
        ExportKind::vscode => {
            let (raised, faded, soft, on) = (hex("raised"), hex("faded"), hex("soft"), get("accent").ink().solid());
            for (key, color) in [
                ("editor.background", &back), ("editor.foreground", &text), ("editorCursor.foreground", &accent), ("editor.selectionBackground", &chosen), ("editorLineNumber.foreground", &faded), ("sideBar.background", &raised), ("sideBar.foreground", &soft),
                ("activityBar.background", &back), ("activityBar.foreground", &accent), ("titleBar.activeBackground", &back), ("titleBar.activeForeground", &text), ("statusBar.background", &raised), ("statusBar.foreground", &soft), ("tab.activeBackground", &back),
                ("tab.inactiveBackground", &raised), ("tab.activeForeground", &text), ("tab.inactiveForeground", &faded), ("panel.background", &back), ("input.background", &raised), ("list.activeSelectionBackground", &chosen), ("list.hoverBackground", &raised),
                ("focusBorder", &accent), ("button.background", &accent), ("button.foreground", &on), ("badge.background", &accent), ("badge.foreground", &on), ("terminal.background", &back), ("terminal.foreground", &text),
            ] {
                put(key, color.clone());
            }
            TERMINAL.iter().enumerate().for_each(|(n, name)| {
                let name = match *name { "purple" => "Magenta".into(), name => format!("{}{}", name[..1].to_uppercase(), &name[1..]) };
                put(&format!("terminal.ansi{name}"), sixteen[n].solid());
                put(&format!("terminal.ansiBright{name}"), sixteen[n + 8].solid());
            });
            ("vscode.json", pretty(serde_json::Map::from_iter([("workbench.colorCustomizations".to_string(), json.into())])))
        }
        ExportKind::rofi => ("rofi.rasi", format!("* {{\n{}}}\n", lines(&|n, c| format!("  {n}: {};", c.solid())))),
        ExportKind::hyprland => ("hyprland.conf", lines(&|n, c| format!("${n} = rgb({})", bare(c))) + "general {\n  col.active_border = $accent $purple 45deg\n  col.inactive_border = $chosen\n}\n"),
        ExportKind::polybar => ("polybar.ini", format!("[colors]\n{}", lines(&|n, c| format!("{n} = {}", c.solid())))),
        ExportKind::rainmeter => ("rainmeter.inc", format!("[Variables]\n{}", lines(&|n, c| format!("{n}={},{},{}", byte(c.r), byte(c.g), byte(c.b))))),
        ExportKind::komorebi => {
            for (key, name) in [("single", "accent"), ("stack", "green"), ("monocle", "purple"), ("floating", "yellow"), ("unfocused", "chosen")] { put(key, hex(name)) }
            ("komorebi.json", pretty(serde_json::Map::from_iter([("border_colours".to_string(), json.into())])))
        }
        ExportKind::vim => ("insomniac.vim", format!("hi clear\nset termguicolors\nlet g:colors_name = 'insomniac'\nhi Normal guifg={text} guibg={back}\nhi Comment guifg={} gui=italic\nhi LineNr guifg={}\nhi CursorLine guibg={}\nhi Visual guibg={chosen}\nhi String guifg={}\nhi Number guifg={}\nhi Function guifg={}\nhi Statement guifg={}\nhi Type guifg={}\nhi Identifier guifg={}\nhi Error guifg={}\nhi StatusLine guifg={text} guibg={}\n", hex("faded"), hex("faded"), hex("raised"), hex("green"), hex("orange"), hex("blue"), hex("purple"), hex("yellow"), hex("teal"), hex("red"), hex("chosen"))),
        ExportKind::base16 => ("base16.yaml", format!("scheme: \"{}\"\nauthor: \"insomniac\"\n{}", layout.palette.name.replace('"', ""), layout.palette.colors().iter().enumerate().map(|(n, c)| format!("base{n:02X}: \"{}\"\n", bare(*c))).collect::<String>())),
    };
    let own = home::clean(&export.exportName);
    (if export.exportName.trim().is_empty() { name.into() } else { own }, out)
}
fn byte(part: f64) -> u8 {
    (part.clamp(0.0, 1.0) * 255.0).round() as u8
}
fn pretty(json: serde_json::Map<String, serde_json::Value>) -> String {
    serde_json::to_string_pretty(&json).unwrap_or_default() + "\n"
}
/// `{accent}` is `#f2b59a`, `{accent.bare}` is without the #, `{accent.r}` is 242, and `{accent.rgb}` is `242, 181, 154`.
fn filled(text: &str, all: &[(&str, Color)], layout: &Layout) -> String {
    let word = |key: &str| {
        let (name, part) = key.split_once('.').unwrap_or((key, ""));
        if name == "font" { return Some(layout.theme.bodyFont.trim_start_matches("file:").to_string()) }
        if name == "corners" { return Some(layout.theme.radius.round().to_string()) }
        let color = all.iter().find(|c| c.0 == name)?.1;
        let (r, g, b) = (byte(color.r), byte(color.g), byte(color.b));
        Some(match part { "" => color.solid(), "bare" => color.solid()[1..].into(), "r" => r.to_string(), "g" => g.to_string(), "b" => b.to_string(), "rgb" => format!("{r}, {g}, {b}"), "a" => format!("{:.2}", color.a), _ => return None })
    };
    let (mut out, mut rest) = (String::new(), text);
    while let Some((before, after)) = rest.split_once('{') {
        out += before;
        match after.split_once('}').and_then(|(key, after)| Some((word(key)?, after))) {
            Some((value, after)) => (out, rest) = (out + &value, after),
            // Braces that mean nothing here belong to the file.
            None => (out, rest) = (out + "{", after),
        }
    }
    out + rest
}

/// Writes what changed, and runs what should follow. Nothing happens while everything is as it was.
pub fn write(layout: &Layout, cover: Option<Color>) {
    let folder = home::HOME.join("colours");
    for export in layout.exports.iter().filter(|e| e.on) {
        let (name, text) = written(export, layout, cover);
        let path = folder.join(name);
        if std::fs::read_to_string(&path).is_ok_and(|now| now == text) {
            continue;
        }
        _ = std::fs::create_dir_all(&folder);
        if home::write(&path, &text).is_ok() && !export.command.trim().is_empty() {
            crate::command::start(&export.command);
        }
    }
}

/// Puts a picture on the computer's desktop. Only after it was allowed once.
pub fn wallpaper(bytes: &[u8]) -> bool {
    // Windows does not know every kind of picture, so it gets one it does know.
    let path = home::HOME.join("wallpaper.jpg");
    let made = image::load_from_memory(bytes).ok().and_then(|p| p.into_rgb8().save_with_format(&path, image::ImageFormat::Jpeg).ok());
    if made.is_none() {
        return false;
    }
    #[cfg(windows)]
    {
        use std::os::windows::ffi::OsStrExt;
        #[link(name = "user32")]
        unsafe extern "system" {
            fn SystemParametersInfoW(action: u32, number: u32, text: *mut u16, how: u32) -> i32;
        }
        let mut wide: Vec<u16> = path.as_os_str().encode_wide().chain([0]).collect();
        // SAFETY: SPI_SETDESKWALLPAPER reads a path that ends with a zero. It lives until the call is over.
        unsafe { SystemParametersInfoW(20, 0, wide.as_mut_ptr(), 3) != 0 }
    }
    #[cfg(not(windows))]
    {
        let address = format!("file://{}", path.display());
        ["picture-uri", "picture-uri-dark"].iter().all(|key| std::process::Command::new("gsettings").args(["set", "org.gnome.desktop.background", key, &address]).status().is_ok_and(|s| s.success()))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn colours_can_be_written_for_every_program() {
        let layout = Layout::default();
        let mut names = std::collections::BTreeSet::new();
        for kind in ExportKind::ALL.iter().copied() {
            let (name, text) = written(&Export { kind, ..Export::default() }, &layout, None);
            assert!(names.insert(name.clone()) && !text.is_empty(), "{name}");
            if name.ends_with(".json") { serde_json::from_str::<serde_json::Value>(&text).unwrap_or_else(|why| panic!("{name}: {why}")); }
        }
        let own = Export { kind: ExportKind::own, exportName: "../my:file".into(), template: "a { x: {accent.rgb} } {accent.bare} {nope}".into(), ..Export::default() };
        assert_eq!(written(&own, &layout, None), ("-my-file".into(), "a { x: 242, 181, 154 } f2b59a {nope}".into()));
    }
}
