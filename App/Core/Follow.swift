// Settings that move by themselves. A link lets any setting follow something, like the music or the time, and a mood changes any
// number of settings for as long as something is so. What the user saved is never touched: this makes the layout that is shown
// out of the layout that is kept. The names are those of the computer app, so a setup works in both.
import Foundation

enum Follow: String, Choice {
    case loud, bass, song, chance, sway, day, light, hour, year, volume, mouseX, mouseY, battery, cpu, memory
    static let said = ["loud": "how loud the music is (made up)", "bass": "the bass (made up)", "song": "how far the song is", "chance": "chance, new with every song", "sway": "nothing, it goes there and back by itself",
                       "day": "the time of day, midnight to midnight", "light": "daylight, most at noon", "hour": "how far the hour is", "year": "how far the year is", "volume": "the volume",
                       "mouseX": "your finger, left to right", "mouseY": "your finger, top to bottom", "battery": "the battery", "cpu": "the processor", "memory": "the memory"]
    /// Changes many times a second, so it has to be looked at just as often.
    var fast: Bool { [.loud, .bass, .sway, .mouseX, .mouseY].contains(self) }
}
/// How long a mood lasts.
enum While: String, Choice {
    case playing, paused, hours, weekend, page, song, youtube, soundcloud, liked, light, away, narrow, battery, called
    static let said = ["playing": "music plays", "paused": "no music plays", "hours": "it is between two times", "weekend": "it is the weekend", "page": "you are on the page called", "song": "the song or artist has",
                       "youtube": "the song is from YouTube", "soundcloud": "the song is from SoundCloud", "liked": "you like the song", "light": "the song's cover is light", "away": "something else lies over the app",
                       "narrow": "the screen is narrower than", "battery": "the battery is below (%)", "called": "a button or gesture switched it on"]
}
/// One setting that follows something, instead of staying as it is.
struct Link: Codable, Equatable, Identifiable {
    var id = UUID()
    var on = true
    var setting = ""
    var follows = Follow.loud
    var from = 0.0
    var to = 1.0
    var color = RGBA(0xffffff)
    var color2 = RGBA(0xf2b59a)
    var among = ""
    var seconds = 6.0
    var calm = 0.15
    var low = 0.0
    var high = 100.0
    var bend = 1.0
    var steps = 0.0
}
struct Tweak: Codable, Equatable, Identifiable {
    var id = UUID()
    var setting = ""
    var becomes = ""
    static func == (a: Tweak, b: Tweak) -> Bool { a.setting == b.setting && a.becomes == b.becomes }
}
/// Other settings for as long as something is so. Everything goes back afterwards.
struct Mood: Codable, Equatable, Identifiable {
    var id = UUID()
    var on = true
    var name = "for a moment"
    var when = While.playing
    var not = false
    var from = 22.0
    var until = 7.0
    var about = ""
    var below = 700.0
    var seconds = 0.8
    var changes: [Tweak] = []
}

/// Everything a link can follow and a mood can wait for, at this moment.
struct Moment: Equatable {
    var playing = false
    /// Counted in hours, so half past nine is 9.5.
    var hour = 0.0
    var weekend = false
    var year = 0.0
    var page = ""
    /// Title and artist, in small letters.
    var song = ""
    /// Different for every song.
    var number: UInt64 = 0
    var youtube = false
    var liked = false
    var away = false
    var width = 0.0
    var battery: Double?
    var cover: RGBA?
    var loud = 0.0, bass = 0.0, position = 0.0, volume = 0.0, cpu = 0.0, memory = 0.0
    var finger = (x: 0.5, y: 0.5)
    /// Seconds since the app was opened.
    var since = 0.0
    /// Moods that a button or gesture switched to the other side.
    var called: Set<String> = []

    static func == (a: Moment, b: Moment) -> Bool { a.since == b.since && a.song == b.song }
    /// The same for the same song every time, also after the app was closed.
    static func number(of text: String) -> UInt64 { text.utf8.reduce(7) { $0 &* 31 &+ UInt64($1) } }
    /// Always the same for the same number, and different for its neighbours.
    static func chance(_ number: UInt64) -> Double {
        var n = number &+ 0x9e3779b97f4a7c15
        n = (n ^ (n >> 30)) &* 0xbf58476d1ce4e5b9
        n = (n ^ (n >> 27)) &* 0x94d049bb133111eb
        return Double((n ^ (n >> 31)) >> 11) / Double(UInt64(1) << 53)
    }
}
extension Link {
    private func place(_ at: Int, _ now: Moment) -> Double {
        switch follows {
        case .loud: now.loud
        case .bass: now.bass
        case .song: now.position
        case .volume: now.volume
        case .sway: 0.5 - 0.5 * cos(now.since / max(0.2, seconds) * 2 * .pi)
        case .mouseX: now.finger.x
        case .mouseY: now.finger.y
        case .day: now.hour / 24
        case .light: 0.5 - 0.5 * cos(now.hour / 24 * 2 * .pi)
        case .hour: now.hour.truncatingRemainder(dividingBy: 1)
        case .year: now.year
        // Every link throws its own dice.
        case .chance: Moment.chance(now.number &* 31 &+ UInt64(at + 1))
        case .battery: (now.battery ?? 100) / 100
        case .cpu: now.cpu
        case .memory: now.memory
        }
    }
    /// Where between "the least" and "the most" this puts the setting.
    func part(_ at: Int, _ now: Moment) -> Double {
        let place = place(at, now), low = low / 100, high = high / 100
        let part = abs(high - low) < 1e-6 ? (place >= low ? 1 : 0) : min(1, max(0, (place - low) / (high - low)))
        let bent = pow(part, min(20, max(0.05, bend)))
        return steps >= 1 ? (bent * steps.rounded()).rounded() / steps.rounded() : bent
    }
    /// What the setting becomes.
    func value(_ part: Double, _ normal: Config.Value) -> Config.Value? {
        func one(_ all: [String]) -> String? { all.isEmpty ? nil : all[min(all.count - 1, max(0, Int(part * Double(all.count))))] }
        if !among.trimmingCharacters(in: .whitespaces).isEmpty {
            return one(among.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }).flatMap { Plan.read(normal, $0) }
        }
        switch normal {
        case .number: return .number(from + (to - from) * part)
        case .color: return .color(color.toward(color2, part))
        case .flag: return .flag(part >= 0.5)
        case .choice(_, let all): return .choice(one(all), all)
        case .text: return nil
        }
    }
}
extension RGBA {
    func toward(_ o: RGBA, _ part: Double) -> RGBA { RGBA(r + (o.r - r) * part, g + (o.g - g) * part, b + (o.b - b) * part, a + (o.a - a) * part) }
}
extension Mood {
    func holds(_ now: Moment) -> Bool {
        let about = about.trimmingCharacters(in: .whitespaces).lowercased()
        let so = switch when {
        case .playing: now.playing
        case .paused: !now.playing
        // From ten in the evening until seven goes past midnight.
        case .hours: from <= until ? now.hour >= from && now.hour < until : now.hour >= from || now.hour < until
        case .weekend: now.weekend
        case .page: !about.isEmpty && now.page.lowercased() == about
        // More than one can be named, with a | between them.
        case .song: about.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }.contains { !$0.isEmpty && now.song.contains($0) }
        case .youtube: !now.song.isEmpty && now.youtube
        case .soundcloud: !now.song.isEmpty && !now.youtube
        case .liked: now.liked
        case .light: now.cover.map { $0.luminance > 0.3 } ?? false
        case .away: now.away
        case .narrow: now.width < below
        case .battery: now.battery.map { $0 < below } ?? false
        case .called: now.called.contains(name)
        }
        return on && so != not
    }
}

/// How far every link and mood is. This is all that changes while the app moves.
struct Live: Equatable {
    var links: [Double] = []
    var moods: [Double] = []
    /// Whether anybody could see the difference. Both ends always count, or something would stop just before them.
    func differs(_ o: Live) -> Bool {
        func far(_ a: [Double], _ b: [Double]) -> Bool {
            guard a.count == b.count else { return true }
            return a.indices.contains { n in
                let atAnEnd: Bool = b[n].rounded() == b[n]
                return abs(a[n] - b[n]) > 0.004 || (a[n] != b[n] && atAnEnd)
            }
        }
        return far(links, o.links) || far(moods, o.moods)
    }
}

/// The links and moods of a setup with everything looked up, so that following them costs next to nothing.
struct Plan {
    /// By their place in the layout, with what the setting is without them.
    private(set) var links: [(at: Int, link: Link, normal: Config.Value)] = []
    private(set) var moods: [(mood: Mood, changes: [(path: String, normal: Config.Value, there: Config.Value)])] = []

    init() {}
    init(_ layout: Layout) {
        guard layout.links.contains(where: { $0.on && Self.canFollow($0.setting) }) || layout.moods.contains(where: { $0.on && !$0.changes.isEmpty }) else { return }
        let all = Dictionary(Config.entries(layout).map { ($0.path, $0.value) }) { $1 }
        func clean(_ path: String) -> String { path.trimmingCharacters(in: .whitespaces) }
        for (at, link) in layout.links.enumerated() where link.on && Self.canFollow(link.setting) {
            if let normal = all[clean(link.setting)] { links.append((at, link, normal)) }
        }
        for mood in layout.moods where mood.on {
            let changes = mood.changes.compactMap { change -> (path: String, normal: Config.Value, there: Config.Value)? in
                guard Self.canFollow(change.setting), let normal = all[clean(change.setting)], let there = Self.read(normal, change.becomes) else { return nil }
                return (clean(change.setting), normal, there)
            }
            moods.append((mood, changes))
        }
    }
    var isEmpty: Bool { links.isEmpty && moods.isEmpty }
    var fast: Bool { links.contains { $0.link.follows.fast } }

    /// One step closer to how it should be.
    func step(_ live: Live, _ now: Moment, _ passed: Double) -> Live {
        var out = Live()
        out.links = links.enumerated().map { n, one in
            let to = one.link.part(one.at, now)
            guard live.links.indices.contains(n) else { return to }
            let next = live.links[n] + (to - live.links[n]) * (one.link.calm <= 0 ? 1 : 1 - exp(-passed / one.link.calm))
            // The last bit nobody can see would go on forever.
            return abs(to - next) < 0.002 ? to : next
        }
        out.moods = moods.enumerated().map { n, one in
            let to: Double = one.mood.holds(now) ? 1 : 0
            guard live.moods.indices.contains(n) else { return to }
            let from = live.moods[n], step = one.mood.seconds <= 0 ? 1 : passed / one.mood.seconds
            return to > from ? min(to, from + step) : max(to, from - step)
        }
        return out
    }
    /// The layout as it looks right now. Moods come first, and later ones win over earlier ones.
    func dress(_ layout: Layout, _ live: Live) -> Layout {
        var lines: [(path: String, value: Config.Value)] = [], now: [String: Config.Value] = [:]
        for (one, strength) in zip(moods, live.moods) where strength > 0 {
            // Gentle at both ends.
            let part = strength * strength * (3 - 2 * strength)
            for change in one.changes {
                let between = Self.blend(now[change.path] ?? change.normal, change.there, part)
                lines.append((change.path, between))
                now[change.path] = between
            }
        }
        for (one, part) in zip(links, live.links) {
            if let value = one.link.value(part, one.normal) { lines.append((one.link.setting.trimmingCharacters(in: .whitespaces), value)) }
        }
        guard !lines.isEmpty else { return layout }
        // A colour of the scheme is one colour everywhere, so those go first and take the others along.
        let colors = lines.filter { $0.path.hasPrefix("palette.") }
        var out = layout
        if !colors.isEmpty {
            let painted = Config.dressed(layout, colors)
            out = layout.recoloured(zip(layout.palette.colors, painted.palette.colors).map { ($0, $1) })
            out.palette = painted.palette
        }
        return Config.dressed(out, lines.filter { !$0.path.hasPrefix("palette.") })
    }

    /// A link that changes links would never come to rest, and widgets cannot become other widgets.
    static func canFollow(_ path: String) -> Bool {
        let path = path.trimmingCharacters(in: .whitespaces)
        guard !path.isEmpty, !["links.", "moods.", "rules.", "binds."].contains(where: path.hasPrefix) else { return false }
        return !path.hasSuffix(".kind") || ["back.kind", "tile.kind", "touch.kind"].contains(where: path.hasSuffix)
    }
    /// A written value as the same sort of thing as another one.
    static func read(_ like: Config.Value, _ text: String) -> Config.Value? {
        let text = text.trimmingCharacters(in: .whitespaces), same = text == "same"
        switch like {
        case .color:
            if same { return .color(nil) }
            return RGBA(written: text).map { .color($0) }
        case .number:
            if same { return .number(nil) }
            return Double(text).flatMap { $0.isFinite ? .number(min(10_000, max(-10_000, $0))) : nil }
        case .flag: return .flag(same ? nil : ["on", "true", "yes"].contains(text))
        case .choice(_, let all): return same ? .choice(nil, all) : all.contains(text) ? .choice(text, all) : nil
        case .text:
            if same { return .text(nil) }
            let inside = text.hasPrefix("\"") ? ((try? JSONSerialization.jsonObject(with: Data("[\(text)]".utf8))) as? [Any])?.first as? String : nil
            return .text(inside ?? text)
        }
    }
    /// Numbers and colours go there step by step, everything else changes halfway.
    private static func blend(_ from: Config.Value, _ to: Config.Value, _ part: Double) -> Config.Value {
        switch (from, to) {
        case (.number(let a?), .number(let b?)): .number(a + (b - a) * part)
        case (.color(let a?), .color(let b?)): .color(a.toward(b, part))
        default: part >= 0.5 ? to : from
        }
    }

    /// Takes what was changed while showing a mood out of the setup again and gives it back as a list. Widgets that were added or
    /// moved meanwhile stay.
    static func differences(_ before: Layout, _ after: Layout) -> (layout: Layout, changes: [Tweak]) {
        let places = Places(before, after)
        let old = Dictionary(Config.entries(before).map { (places.now($0.path), $0.value) }) { $1 }
        let new = Config.entries(after).filter { entry in canFollow(entry.path) && old[entry.path].map { $0 != entry.value } ?? false }
        let back = Config.dressed(after, new.compactMap { entry in old[entry.path].map { (entry.path, $0) } })
        return (back, new.map { Tweak(setting: $0.path, becomes: Config.write($0.value)) })
    }
    /// Lets links and moods go on meaning the same widget after it was moved.
    static func keepPlaces(_ before: Layout, _ after: Layout) -> Layout {
        guard !after.links.isEmpty || !after.moods.isEmpty else { return after }
        let places = Places(before, after)
        guard !places.same, !places.strangers else { return after }
        var out = after
        for at in out.links.indices { out.links[at].setting = places.now(out.links[at].setting) }
        for at in out.moods.indices { for n in out.moods[at].changes.indices { out.moods[at].changes[n].setting = places.now(out.moods[at].changes[n].setting) } }
        return out
    }
    /// Settings are called by their place, and places change when a widget or page is moved.
    private struct Places {
        let old: [(id: UUID, place: String)]
        let new: [UUID: String]
        init(_ before: Layout, _ after: Layout) {
            func all(_ layout: Layout) -> [(id: UUID, place: String)] {
                layout.pages.enumerated().flatMap { p, page in
                    [(page.id, "pages.\(p + 1).")] + page.widgets.enumerated().map { ($1.id, "pages.\(p + 1).widgets.\($0 + 1).") }
                }
            }
            old = all(before)
            new = Dictionary(all(after).map { ($0.id, $0.place) }) { $1 }
        }
        var same: Bool { old.count == new.count && old.allSatisfy { new[$0.id] == $0.place } }
        /// Nothing is left of what was there, so this is another setup, where the same places mean something else.
        var strangers: Bool { !old.contains { new[$0.id] != nil } }
        /// The same setting's new name, or nothing when it is gone.
        func now(_ path: String) -> String {
            // The widget first, because its page is a part of its place.
            guard let from = old.filter({ path.hasPrefix($0.place) }).max(by: { $0.place.count < $1.place.count }) else { return path }
            return new[from.id].map { $0 + path.dropFirst(from.place.count) } ?? ""
        }
    }
}
extension RGBA {
    init?(written text: String) {
        let digits = text.dropFirst()
        guard text.hasPrefix("#"), [6, 8].contains(digits.count), let number = UInt64(digits, radix: 16) else { return nil }
        self = digits.count == 6 ? RGBA(UInt32(number)) : RGBA(UInt32(number >> 8), Double(number & 255) / 255)
    }
}

/// Things to begin with, because an empty list says nothing.
enum Ideas {
    static let links: [(name: String, setting: String, follows: Follow, from: Double, to: Double)] = [
        ("borders beat with the bass", "theme.borderWidth", .bass, 1, 9), ("corners breathe", "theme.radius", .sway, 8, 44), ("colours turn with the song", "effects.hue", .song, 0, 360),
        ("the background gets close when it is loud", "back.zoom", .loud, 1, 1.25), ("the picture wakes up with the bass", "back.bright", .bass, 0.75, 1.35), ("other colours for every song", "effects.hue", .chance, 0, 360),
        ("evenings are warm", "effects.warm", .light, 0.6, 0), ("another drawn place for every song", "back.seed", .chance, 1, 200), ("shadows follow your finger", "all.look.trim.shadowX", .mouseX, 24, -24),
        ("everything leans to your finger", "all.look.trim.tiltY", .mouseX, -9, 9), ("the picture gets blurry when it is quiet", "back.blur", .loud, 18, 0), ("old screen lines beat with the bass", "effects.scanlines", .bass, 0, 0.8),
    ]
    static let moods: [Mood] = [
        mood("night", .hours, ["effects.bright": "0.7", "effects.warm": "0.5", "theme.shadowSize": "0"]),
        mood("asleep without music", .paused, ["effects.colorful": "0.25", "back.blur": "14", "back.dim": "0.4"]),
        mood("snow in the evening", .hours, ["effects.snow": "0.6"], from: 18, until: 23),
        mood("weekend", .weekend, ["effects.hue": "40", "effects.colorful": "1.3"]),
        mood("battery almost empty", .battery, ["effects.colorful": "0.3", "effects.bright": "0.75"], below: 20),
        mood("cinema", .called, ["effects.vignette": "0.8", "effects.grain": "0.2", "theme.glass": "#00000033", "back.dim": "0.55"]),
    ]
    private static func mood(_ name: String, _ when: While, _ changes: [String: String], from: Double = 22, until: Double = 7, below: Double = 700) -> Mood {
        Mood(name: name, when: when, from: from, until: until, below: below, changes: changes.sorted { $0.key < $1.key }.map { Tweak(setting: $0.key, becomes: $0.value) })
    }
    /// The layout with one of the links above. A border or shadow without a colour could not be seen moving.
    static func add(_ at: Int, to layout: inout Layout) {
        let idea = links[at]
        if idea.setting.hasSuffix("borderWidth"), layout.theme.border == nil { layout.theme.border = layout.theme.accent }
        if idea.setting.hasSuffix("shadowX"), layout.theme.shadow == nil { layout.theme.shadow = RGBA(0, 0.55) }
        let calm = idea.setting == "back.seed" ? 0 : [.chance, .loud].contains(idea.follows) ? 1 : 0.12
        layout.links.append(Link(setting: idea.setting, follows: idea.follows, from: idea.from, to: idea.to, calm: calm))
    }
    /// A link that does something sensible with this setting at once.
    static func link(for entry: Config.Entry, accent: RGBA) -> Link {
        var link = Link(setting: entry.path)
        switch entry.value {
        case .number(let now):
            let range = entry.range ?? 0...100, far = (range.upperBound - range.lowerBound) * 0.3
            link.from = now ?? range.lowerBound
            // Far enough to be seen, and not farther than the slider goes.
            link.to = link.from + far <= range.upperBound ? link.from + far : link.from - far
        case .color(let now): (link.color, link.color2) = (now ?? accent, now == accent ? accent.toward(RGBA(0xffffff), 0.6) : accent)
        default: break
        }
        return link
    }
}
