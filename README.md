# insomniac for iPhone

A music player you build yourself, in Apple's Liquid Glass. It starts as a black screen with a plus. Songs come from YouTube Music and SoundCloud.

There is also a [version for PC](pc/README.md), written in Rust.

## Customising

Tap the plus, or hold two fingers anywhere. Drag widgets to move them, drag the corner to resize, tap one to change it.

- **Widgets:** search bar, song list, library bar, mini player, cover, title, lyrics, play buttons, single buttons, progress, volume, text, pictures and videos, clock, calendar, gauges, dancing bars, a neofetch-style page, a terminal (songs, lyrics, covers and settings as text, and the usual Unix tools), a cat, empty boxes, panels and docks, your own HTML.
- **Every widget, or all at once, or one sort at a time:** colours, glass, gradients, patterns, corners, outlines like arrows and tickets, up to three borders in ten styles, shadows, glow, title bar, tilt, slant, font, size, and another look while music plays.
- **Every button:** symbol (or emoji) and words, colours, glass, shape, border, size, and other looks while pressed or on.
- **Every piece of text:** wording, colour, gradient, outline, glow, font, size, boldness, spacing, box, and what happens when it is too long.
- **Colours:** 66 schemes, 16 colours that change everywhere at once, your own pasted ones, or those of the song's cover.
- **Animations:** 41 ready-made ones, or your own from as many moments as you like, for widgets, buttons, text, songs, messages, the plus and the page dots.
- **Lyrics:** move with the song line by line or all the time, fill with colour while sung, and guess the timing when nobody wrote it down.
- **Background:** colour, gradient, moving aurora, the song's cover, your photos and videos in turns, patterns, or a drawn place: panel blocks in winter, a courtyard with a climbing-frame rocket, a kitchen at night, a bus stop, a stairwell, a carpet, space, a poster. Each page can have its own. Snow, rain, petals, scanlines, grain and more go over it.
- **The desktop:** pages side by side or up and down, or one endless canvas you drag and zoom (the idea is vxwm's). Thirteen kinds of tiling, gaps, panels, islands and docks on any side, drawers, an overview, page and widget animations.
- **Around the pages:** a start-up screen, a lock screen and screensaver, a launcher that finds songs, pages, colours and settings, menus of your own (lists, grids, rings), pop-ups for volume and songs, and sounds. All of them start switched off or empty.
- **Symbols and colours of everything:** swap any symbol for another or an emoji, say how colours are made out of a cover, or show the whole app in two colours.
- **Gestures:** taps, holds and swipes on any widget, and multi-finger gestures, corners and shaking anywhere. Each runs a list of actions.
- **Rules:** when something happens (a song starts, it is 22:00, the battery is low), do a list of actions.
- **Every setting:** one searchable list built from the layout itself, and the same as a text config to edit, share and paste.
- **The app itself:** plus button, page dots, messages and their wording, the editor, touch effects, status bar, six app icons.

## Config

Under "every setting" the whole setup is text. Lines you leave out stay as they are, so a few lines from a friend are enough:

```
[theme]
border = #f2b59a
border2 = #7a3b78
borderSpin = 8

[desk]
flow = canvas
```

`same` follows the theme. Anything after a # that is not a colour is a comment.

## Limits

- Needs iOS 26 or newer.
- YouTube only allows its own visible player, so its video sits on the cover, or floats when a page has no cover of at least 200 points. Its look cannot be changed.
- Labels block many songs from YouTube's player in other apps. The app then plays another upload of the same recording, the artist's own first.
- Many label songs on SoundCloud only play 30 seconds in other apps. They say "preview".
- Search uses the private addresses of both websites, so a change on their side can break it.
- iPhones do not let an app hear what its web players play, so the dancing bars make up their own moves.
- Lyrics come from lrclib.net, only while a lyrics widget exists.

## Building

`bash scripts/ios.sh build` on a Mac with Xcode 26 or newer and `xcodegen` makes `build/insomniac-unsigned.ipa`. GitHub Actions does the same on every push, on two kinds of Mac because one of them is often taken, and then photographs the app, plays songs and turns pages in the simulator.
