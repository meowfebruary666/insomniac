# insomniac for PC

A music player for Windows where you can customise everything, written in Rust. It searches YouTube Music and SoundCloud, also what fans uploaded, and plays them through their own official players.

## Start

1. Download `insomniac.exe` and open it. Nothing has to be installed.
2. Windows does not know the program yet and may warn you. Choose **More info**, then **Run anyway**.
3. Click the plus, or "start with a full player".

`Ctrl+E` opens the editor, and a right click works on anything. `Ctrl+Z` takes back whatever you did.

## Customise

- **Everything at once, everything of one sort, or just one:** the theme tab changes every widget, every text, every button and every line together. Below that, every song list or every clock can have its own rules, and a single widget has the last word.
- **Frames:** each corner by itself, ten shapes, double, dashed, neon and bracket lines, three borders at once, hard or inner shadows, glow, gradients, patterns, blur and colour filters, tilt. The same again for "under the mouse", "while pressed" and "while on".
- **Title bars** on any side of a widget, with buttons, or a window bar made of pieces like polybar and waybar: pages, tiling, song, clock, gauges, your own commands. Panels can fall apart into islands or powerline arrows, hide themselves and grow under the mouse.
- **Backgrounds:** pictures that take turns with a transition, patterns, movement with the mouse or the music, or repainted in your colours. Petals, leaves, embers and more fall over it, and old screens bend.
- **Ready-made looks** are in the saved tab, only as a place to start from.
- **Colours:** 66 schemes, a base16 file of your own, or the colours of the cover. Change one colour and everything painted with it follows.
- **Animations:** more than 40 ready-made, and your own from any number of moments. Every widget, button, song row, page, message and menu can have them, when it shows up, when you point at it, with every line of the lyrics and so on.
- **The app itself:** the plus, the first screen, the editor and its tabs, the right click menu, messages, dots, the overview and every word.
- **Follow something:** any number, colour or switch can follow the music, the mouse, the time of day, the volume and more, and a whole look can come on for a moment: at night, while music is paused, for one song.
- **Widgets:** 24 kinds, dragged and resized anywhere. Each piece of text, button and bar in them has its own colours, font, size and symbol.
- **Desktops:** 13 ways to tile, and one click makes the app behave like vxwm, Hyprland, niri, dwm, GNOME or KDE Plasma.
- **Keys, mouse and rules:** any key, click, flick or screen corner can run any list of actions. Keys can also work while another app is in front.
- **Your own CSS:** for one widget, or for the whole app.

- **Around the windows:** a start-up screen, a lock screen that comes by itself, a launcher for everything (`ctrl+k`), pop-ups for the volume and new songs, menus of your own as a list, a grid or a ring, and sounds. Symbols, switches, sliders and hints can be swapped for others.
- **Keys like in i3:** several keys one after the other (`ctrl+x s`) and modes where other keys work. What can come next is shown.
- **The same colours elsewhere:** insomniac writes them for Windows Terminal, VS Code, kitty, komorebi, Rainmeter and more into the folder `colours`, or fills in a text of your own.

## The terminal

Add a **terminal** and the plus, the dots and the other widgets make room for it. It is a real one: PowerShell (or any other shell you choose) with your own prompt, history and programs. The player is in there as words you type:

| | |
|---|---|
| `search`, `more`, `play 3`, `add 3`, `like 3` | songs, in a list drawn in Iosevka with the cover out of letters |
| `queue`, `liked`, `recent`, `now`, `lyrics`, `cover` | what plays and what comes |
| `player` | everything at once, with keys, like ncmpcpp |
| `conf corners`, `conf theme.radius 4` | finds and changes any setting there is |
| `theme`, `scheme`, `desktop`, `moves`, `setup` | looks, by name |
| `matrix`, `pipes`, `bonsai`, `fetch`, `bars` … | the ones everybody runs |
| `alone` | hides the rest of the app, or brings it back |
| `customise` or `Ctrl+Shift+E` | the editor |

They also work in pipes: `queue | sls kino`. The words are there in PowerShell; other shells run as they are. Font, 16 colours, cursor, glow, prompt, frames, the letters covers are made of and your own words are all in the terminal's settings.

Everything is kept in `%APPDATA%\insomniac`:

| | |
|---|---|
| `insomniac.conf` | the whole look. Save it in any text editor and the app follows at once |
| `style.css` | your own CSS |
| `setups/` | the looks you saved |
| `files/` | your pictures, videos and fonts |

A widget, a piece of a panel or a key can run a command of yours. It never runs before you allow it in a window of the system, also not in a setup you got from somebody else.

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
