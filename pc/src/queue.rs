use crate::search::Track;
use rand::seq::SliceRandom;

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub enum Repeat {
    #[default]
    Off,
    All,
    One,
}
/// The same song twice in a queue is two entries.
#[derive(Clone, Debug, PartialEq)]
pub struct Entry {
    pub id: u64,
    pub track: Track,
}
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Queue {
    entries: Vec<Entry>,
    ordered: Vec<Entry>,
    index: Option<usize>,
    count: u64,
    pub shuffled: bool,
    pub repeat: Repeat,
}
impl Queue {
    pub fn current(&self) -> Option<&Entry> {
        self.entries.get(self.index?)
    }
    pub fn upcoming(&self) -> &[Entry] {
        self.index.map_or(&[], |at| &self.entries[(at + 1).min(self.entries.len())..])
    }
    pub fn is_first(&self) -> bool {
        self.index.is_none_or(|at| at == 0)
    }
    fn entry(&mut self, track: Track) -> Entry {
        self.count += 1;
        Entry { id: self.count, track }
    }
    pub fn play(&mut self, tracks: Vec<Track>, start: usize) {
        if start >= tracks.len() {
            return;
        }
        self.entries = tracks.into_iter().map(|t| self.entry(t)).collect();
        self.ordered = self.entries.clone();
        self.index = Some(start);
        if self.shuffled {
            let first = self.entries.remove(start);
            self.entries.insert(0, first);
            self.index = Some(0);
            self.shuffle_rest();
        }
    }
    /// True when nothing was queued before, so this one should start now.
    pub fn add(&mut self, track: Track) -> bool {
        let entry = self.entry(track);
        self.entries.push(entry.clone());
        self.ordered.push(entry);
        if self.index.is_some() {
            return false;
        }
        self.index = Some(0);
        true
    }
    pub fn remove(&mut self, id: u64) {
        let (Some(at), Some(index)) = (self.entries.iter().position(|e| e.id == id), self.index) else { return };
        if at == index {
            return;
        }
        self.entries.remove(at);
        self.ordered.retain(|e| e.id != id);
        self.index = Some(if at < index { index - 1 } else { index });
    }
    pub fn empty(&mut self) {
        let gone: Vec<u64> = self.upcoming().iter().map(|e| e.id).collect();
        gone.into_iter().for_each(|id| self.remove(id));
    }
    pub fn jump(&mut self, id: u64) {
        self.index = self.entries.iter().position(|e| e.id == id).or(self.index);
    }
    pub fn step(&mut self, by: isize) -> bool {
        let Some(mut to) = self.index.map(|at| at as isize + by) else { return false };
        if to >= self.entries.len() as isize && self.repeat == Repeat::All {
            to = 0;
        }
        let ok = to >= 0 && to < self.entries.len() as isize;
        if ok {
            self.index = Some(to as usize);
        }
        ok
    }
    pub fn toggle_shuffle(&mut self) {
        self.shuffled = !self.shuffled;
        let Some(id) = self.current().map(|e| e.id) else { return };
        if self.shuffled {
            return self.shuffle_rest();
        }
        self.entries = self.ordered.clone();
        self.jump(id);
    }
    pub fn cycle_repeat(&mut self) {
        self.repeat = match self.repeat {
            Repeat::Off => Repeat::All,
            Repeat::All => Repeat::One,
            Repeat::One => Repeat::Off,
        };
    }
    fn shuffle_rest(&mut self) {
        if let Some(rest) = self.index.and_then(|at| self.entries.get_mut(at + 1..)) {
            rest.shuffle(&mut rand::rng());
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::search::tests::track;

    #[test]
    fn keeps_its_place() {
        let songs = |names: &str| names.chars().map(|c| track(&c.to_string(), "", "", 0.0)).collect::<Vec<_>>();
        let ids = |q: &Queue| q.upcoming().iter().map(|e| e.track.id.clone()).collect::<String>();
        let mut queue = Queue::default();
        assert!(!queue.step(1) && queue.add(songs("z").remove(0)));
        queue.play(songs("abcde"), 1);
        assert_eq!(ids(&queue), "cde");
        queue.toggle_shuffle();
        assert_eq!((queue.current().unwrap().track.id.as_str(), queue.upcoming().len()), ("b", 3));
        queue.toggle_shuffle();
        assert_eq!(ids(&queue), "cde");
        let d = queue.upcoming()[1].id;
        queue.remove(d);
        assert!(queue.step(1) && queue.step(1) && !queue.step(1));
        queue.cycle_repeat();
        assert!(queue.step(1) && queue.is_first());
        queue.empty();
        assert!(queue.upcoming().is_empty() && queue.current().is_some());
    }
}
