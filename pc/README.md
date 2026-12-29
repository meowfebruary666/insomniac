# insomniac for PC

A music player for Windows where you can customise everything, written in Rust. It searches YouTube Music and SoundCloud and plays them through their own official players.

## Start

1. Download `insomniac.exe` and open it. Nothing has to be installed.
2. Windows does not know the program yet and may warn you. Choose **More info**, then **Run anyway**.
3. Click the plus, or "start with a full player".

`Ctrl+E` opens the editor, and a right click works on anything. `Ctrl+Z` takes back whatever you did.

## Customise

- **Rices:** one click changes the whole look: bars, borders, colours, fonts, background and movement. The first nine are post-Soviet (panel blocks, a stairwell, a carpet, an old clock radio, the space age, a poster and more), then come looks known from Linux.
- **Colours:** 66 schemes, a base16 file of your own, or the colours of the cover. Change one colour and everything painted with it follows.
- **Animations:** more than 40 ready-made, and your own from any number of moments. Every widget, button, song row, page, message and menu can have them, when it shows up, when you point at it, with every line of the lyrics and so on.
- **The app itself:** the plus, the first screen, the editor and its tabs, the right click menu, messages, dots, the overview and every word.
- **Widgets:** 19 kinds, dragged and resized anywhere. Each piece of text, button and bar in them has its own colours, font, size and symbol.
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
insomniac rice kosmos
insomniac scheme nord
insomniac --help
```

## Build it yourself

```
cd pc
cargo build --release
```

It also builds on Linux with WebKitGTK 4.1, but the songs do not play there yet: the toolkit blocks the players' pages.

Symbols by [Lucide](https://lucide.dev), font [Nunito](https://github.com/googlefonts/nunito). Colour schemes by [tinted-theming](https://github.com/tinted-theming/schemes), more fonts: JetBrains Mono, Oswald, Russo One, Pixelify Sans and [DSEG](https://github.com/keshikan/DSEG). Their licences are in `assets`.
