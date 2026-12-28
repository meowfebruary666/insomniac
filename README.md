# insomniac for iPhone

A music player you build yourself, in Apple's Liquid Glass. It starts as a black screen with a plus. Songs come from YouTube Music and SoundCloud.

## Customising

Tap the plus, or hold two fingers anywhere. Drag widgets to move them, drag the corner to resize, tap one to change it.

- **Widgets:** search bar, song list, library bar, mini player, cover, title, lyrics, play buttons, single buttons, progress, volume, text, pictures and videos, clock, a cat, your own HTML.
- **Every widget:** colours, glass, border, shadow, corners, font, size, boldness, spacing, opacity, angle.
- **Every button:** symbol (or emoji), colours, glass, shape, border, size, hidden or not.
- **Every piece of text:** wording, colour, font, size, boldness, italics, letter spacing, glow.
- **Background:** colour, gradient, moving aurora, the song's cover, your photo or video. Each page can have its own.
- **The app itself:** plus button, page dots, messages and their wording, the editor, touch effects, status bar, six app icons.

## Limits

- Needs iOS 26 or newer.
- YouTube only allows its own visible player, so its video sits on the cover, or floats when a page has no cover of at least 200 points. Its look cannot be changed.
- Labels block many songs from YouTube's player in other apps. The app then plays the artist's own upload elsewhere, when there is one.
- Many label songs on SoundCloud only play 30 seconds in other apps. They say "preview".
- Search uses the private addresses of both websites, so a change on their side can break it.
- Lyrics come from lrclib.net, only while a lyrics widget exists.

## Building

`bash scripts/ios.sh build` on a Mac with Xcode 26 or newer and `xcodegen` makes `build/insomniac-unsigned.ipa`. GitHub Actions does the same on every push.
