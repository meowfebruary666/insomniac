# insomniac for PC

A music player for Windows where you can customise everything, written in Rust. It searches YouTube Music and SoundCloud and plays them through their own official players.

## Start

1. Download `insomniac.exe` and open it. Nothing has to be installed.
2. Windows does not know the program yet and may warn you. Choose **More info**, then **Run anyway**.
3. Click the plus, or "start with a full player".

`Ctrl+E` opens the editor, and a right click works on anything. `Ctrl+Z` takes back whatever you did.

## Customise

- **Widgets:** 17 kinds, dragged and resized anywhere. Each piece of text, button and bar in them has its own colours, font, size and symbol.
- **Desktops:** one click makes the app behave like vxwm, Hyprland, niri, dwm, GNOME or KDE Plasma.
- **Keys, mouse and rules:** any key, click, flick or screen corner can run any list of actions. Keys can also work while another app is in front.
- **Your own CSS:** for one widget, or for the whole app.

Everything is kept in `%APPDATA%\insomniac`:

| | |
|---|---|
| `insomniac.conf` | the whole look. Save it in any text editor and the app follows at once |
| `style.css` | your own CSS |
| `setups/` | the looks you saved |
| `files/` | your pictures, videos and fonts |

## Orders

The program that is open can be steered from a terminal or a script:

```
insomniac play "a song"
insomniac next
insomniac set "theme.radius = 4"
insomniac status
insomniac --help
```

## Build it yourself

```
cd pc
cargo build --release
```

It also builds on Linux with WebKitGTK 4.1, but the songs do not play there yet: the toolkit blocks the players' pages.

Symbols by [Lucide](https://lucide.dev), font [Nunito](https://github.com/googlefonts/nunito). Their licences are in `assets`.
