//! Everything the app itself says. Each line can be reworded; the parts in braces are filled in.
#![allow(non_camel_case_types)]
use crate::choices;
use std::collections::BTreeMap;

choices! {
    pub enum Notice {
        welcome = "this is yours, add anything",
        starter = "or start with a full player",
        needList = "add a song list to see what is found",
        searching = "searching",
        searchFirst = "search for a song to start",
        nothingFound = "nothing found for \"{search}\"",
        sourceDown = "{source} did not answer, search again to retry",
        offline = "search did not work, check your internet connection",
        searchMore = "search more",
        noLiked = "songs you like show up here",
        noRecent = "songs you play show up here",
        noQueue = "nothing up next",
        added = "{song} added to up next",
        songFailed = "{song} {why}",
        skipping = "{song} {why}, playing the next song",
        otherVersion = "{from} won't play {song} here, playing the artist's upload on {source}",
        anyVersion = "{from} won't play {song} here, playing the upload by {who} on {source}",
        pressAgain = "press play once more to start the sound",
        noLyrics = "no lyrics for this song",
        lyricsLoading = "looking for lyrics",
        lyricsDown = "the lyrics service did not answer",
        storageFull = "this could not be saved, the disk may be full",
        badFile = "that file could not be opened",
        whyRefused = "is not allowed to play here",
        whyStuck = "did not start",
        whyLocked = "is copy-protected and cannot be unlocked here",
        whyBroken = "could not be loaded",
        sleepSet = "the music stops in {minutes} minutes",
        sleepOff = "sleep timer off",
        noTheme = "there is no theme called {name}",
        noRice = "there is no rice called {name}",
        noScheme = "there are no colours called {name}",
        noMoves = "there are no animations called {name}",
        noPicture = "there is no picture to take colours from",
        noDesktop = "there is no desktop called {name}",
        noSetup = "there is no saved setup called {name}",
        noDrawer = "make a page a drawer first, under pages",
        noWidget = "there is no widget called {name}",
        noMood = "there is no look for a moment called {name}",
        noMenu = "make a menu first, in the app tab",
        noMode = "no shortcut is in a mode called {name}",
        noWallpaper = "there is no picture to put on the desktop",
        wallpaperSet = "it is on your desktop now",
        ruleLoop = "a rule kept starting itself, so it was switched off",
        badKey = "{keys} is not a key, or another app has it",
        badConfig = "line {line} of insomniac.conf: {why}",
        badSwap = "that could not be switched: {why}",
        askFirst = "say yes to this command first, in the editor: {command}",
        waiting = "click to allow this command",
        reloaded = "insomniac.conf loaded",
    }
}
impl Notice {
    pub fn text(self, own: &BTreeMap<String, String>, parts: &[(&str, &str)]) -> String {
        let line = own.get(self.id()).filter(|w| !w.is_empty()).map_or(self.name(), String::as_str);
        // One pass, so a song called "{why}" stays as it is.
        let (mut out, mut rest) = (String::new(), line);
        while let Some((before, (key, after))) = rest.split_once('{').and_then(|(b, r)| Some((b, r.split_once('}')?))) {
            out += before;
            match parts.iter().find(|p| p.0 == key) {
                Some(part) => out += part.1,
                None => out += &format!("{{{key}}}"),
            }
            rest = after;
        }
        out + rest
    }
}
