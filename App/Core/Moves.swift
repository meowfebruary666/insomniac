// Animations: the ready-made ones, the user's own, and how they look at any moment. No views in here.
import Foundation

enum Cue: String, Choice {
    case shows, always, playing, tap, song, plays, pauses, line
    static let said = ["shows": "when it shows up", "always": "all the time", "playing": "while music plays", "tap": "when touched", "song": "when a new song starts",
                        "plays": "when music starts", "pauses": "when music stops", "line": "with every line of the lyrics"]
    /// Goes on until something stops it.
    var lasts: Bool { self == .always || self == .playing }
}
enum Ease: String, Choice {
    case smooth, soft, snappy, bouncy, springy, hurry, even, jumps, own
    static let said = ["smooth": "quick, then gentle", "soft": "gentle at both ends", "bouncy": "a little too far", "springy": "like a spring", "hurry": "slow, then fast", "even": "steady", "jumps": "in jumps", "own": "my own curve"]

    /// How far along something is after this part of its time.
    func at(_ t: Double, own: String = "") -> Double {
        let t = min(1, max(0, t))
        switch self {
        case .even: return t
        case .jumps: return (t * 3).rounded(.down) / 3
        case .springy: return t >= 1 ? 1 : 1 - exp(-6 * t) * cos(t * 13)
        case .smooth: return Self.bezier(t, 0.2, 0.8, 0.3, 1)
        case .soft: return Self.bezier(t, 0.45, 0.05, 0.55, 0.95)
        case .snappy: return Self.bezier(t, 0.1, 1, 0.2, 1)
        case .bouncy: return Self.bezier(t, 0.3, 1.7, 0.5, 1)
        case .hurry: return Self.bezier(t, 0.6, 0, 0.9, 0.3)
        case .own:
            guard let c = Self.points(own) else { return t }
            return Self.bezier(t, c[0], c[1], c[2], c[3])
        }
    }
    /// Four numbers, the way Hyprland and every curve editor write them.
    static func points(_ text: String) -> [Double]? {
        let all = text.split { !($0.isNumber || $0 == "." || $0 == "-") }.compactMap { Double($0) }
        guard all.count == 4 else { return nil }
        return [min(1, max(0, all[0])), min(5, max(-5, all[1])), min(1, max(0, all[2])), min(5, max(-5, all[3]))]
    }
    static func bezier(_ t: Double, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> Double {
        if t <= 0 || t >= 1 { return t }
        func along(_ s: Double, _ a: Double, _ b: Double) -> Double { let u = 1 - s; return 3 * u * u * s * a + 3 * u * s * s * b + s * s * s }
        var low = 0.0, high = 1.0
        for _ in 0..<22 { let middle = (low + high) / 2; if along(middle, x1, x2) < t { low = middle } else { high = middle } }
        return along((low + high) / 2, y1, y2)
    }
}

/// One moment of an animation. Nothing changed means the way the thing looks anyway.
struct Pose: Codable, Equatable, Identifiable {
    var id = UUID()
    /// How far into it, in percent.
    var at = 0.0
    var x = 0.0, y = 0.0
    var size = 1.0, wide = 1.0, tall = 1.0
    var turn = 0.0, tiltX = 0.0, tiltY = 0.0
    var show = 1.0, blur = 0.0, hue = 0.0, bright = 0.0

    /// Somewhere between two moments.
    func toward(_ o: Pose, _ part: Double) -> Pose {
        func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * part }
        return Pose(id: id, at: mix(at, o.at), x: mix(x, o.x), y: mix(y, o.y), size: mix(size, o.size), wide: mix(wide, o.wide), tall: mix(tall, o.tall),
                    turn: mix(turn, o.turn), tiltX: mix(tiltX, o.tiltX), tiltY: mix(tiltY, o.tiltY),
                    show: min(1, max(0, mix(show, o.show))), blur: max(0, mix(blur, o.blur)), hue: mix(hue, o.hue), bright: mix(bright, o.bright))
    }
    /// Two animations at once: moves add up, sizes multiply.
    func with(_ o: Pose) -> Pose {
        Pose(id: id, at: at, x: x + o.x, y: y + o.y, size: size * o.size, wide: wide * o.wide, tall: tall * o.tall, turn: turn + o.turn, tiltX: tiltX + o.tiltX, tiltY: tiltY + o.tiltY,
             show: show * o.show, blur: blur + o.blur, hue: hue + o.hue, bright: bright + o.bright)
    }
    static func == (a: Pose, b: Pose) -> Bool {
        [a.at, a.x, a.y, a.size, a.wide, a.tall, a.turn, a.tiltX, a.tiltY, a.show, a.blur, a.hue, a.bright] == [b.at, b.x, b.y, b.size, b.wide, b.tall, b.turn, b.tiltX, b.tiltY, b.show, b.blur, b.hue, b.bright]
    }
}

struct Clip: Codable, Equatable, Identifiable {
    enum Origin: String, Choice {
        case middle, top, bottom, left, right
        static let said = ["middle": "its middle", "top": "its top", "bottom": "its bottom", "left": "its left", "right": "its right"]
    }
    var id = UUID()
    var name = "my animation"
    var seconds = 0.8
    var ease = Ease.soft
    var curve = Clip.hyprland
    var origin = Origin.middle
    var poses: [Pose] = []
    /// The curve everybody copies from the Hyprland wiki.
    static let hyprland = "0.05, 0.9, 0.1, 1.05"

    /// How it looks after this part of its time. Each stretch between two moments is eased on its own, like on the web.
    func pose(at part: Double, ease other: Ease? = nil, curve own: String? = nil) -> Pose {
        var all = poses.sorted { $0.at < $1.at }
        if all.first.map({ $0.at > 0 }) ?? true { all.insert(Pose(at: 0), at: 0) }
        if all.last!.at < 100 { all.append(Pose(at: 100)) }
        let now = min(100, max(0, part * 100))
        guard let next = all.firstIndex(where: { $0.at >= now }) else { return all.last! }
        guard next > 0 else { return all[0] }
        let (a, b) = (all[next - 1], all[next])
        let length = b.at - a.at
        guard length > 0.0001 else { return b }
        return a.toward(b, (other ?? ease).at((now - a.at) / length, own: other == .own ? own ?? curve : curve))
    }
}

/// An animation at work: which one, when, and how it differs from how it was made.
struct Play: Codable, Equatable, Identifiable {
    var id = UUID()
    var when = Cue.shows
    var play = "rise"
    var seconds: Double?
    var delay = 0.0
    /// Zero goes on forever.
    var times: Double?
    var ease: Ease?
    /// Every second time backwards.
    var back = false

    /// How it looks this long after it started, or nil once it is over.
    func pose(_ clip: Clip, after time: Double, speed: Double = 1) -> Pose? {
        let speed = min(10, max(0.05, speed)), length = max(0.05, seconds ?? clip.seconds) / speed
        let time = time - delay / speed
        let times = times ?? (when.lasts ? 0 : 1)
        // Something that only happens now and then has to end, or it could never happen again.
        let rounds = times <= 0 && (when.lasts || when == .shows) ? Double.infinity : max(1, times.rounded())
        if time < 0 { return when == .shows ? clip.pose(at: 0, ease: ease) : Pose() }
        let round = (time / length).rounded(.down)
        guard round < rounds else { return nil }
        let part = time / length - round
        return clip.pose(at: back && round.truncatingRemainder(dividingBy: 2) == 1 ? 1 - part : part, ease: ease)
    }
    /// When it is over, or nil when it never is.
    func ends(_ clip: Clip, speed: Double = 1) -> Double? {
        let times = times ?? (when.lasts ? 0 : 1)
        if times <= 0 && (when.lasts || when == .shows) { return nil }
        return (delay + max(0.05, seconds ?? clip.seconds) * max(1, times.rounded())) / min(10, max(0.05, speed))
    }
}

enum Clips {
    struct Ready: Identifiable {
        /// in, loop, once or out: what it is best at.
        let sort: String
        let clip: Clip
        var id: String { clip.name }
    }
    static let sorts = [("in", "for showing up"), ("loop", "for going on and on"), ("once", "for once in a while")]
    static let all: [Ready] = text.split(separator: "\n").compactMap { line in
        let parts = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 5, let seconds = Double(parts[2]), let ease = Ease(rawValue: parts[3]) else { return nil }
        var poses: [Pose] = []
        for moment in parts[4].split(separator: ";") {
            let words = moment.split(separator: " ")
            guard let first = words.first, let at = Double(first) else { return nil }
            var pose = Pose(at: at)
            for word in words.dropFirst() {
                let pair = word.split(separator: "=")
                guard pair.count == 2, let value = Double(pair[1]) else { return nil }
                switch pair[0] {
                case "x": pose.x = value
                case "y": pose.y = value
                case "size": pose.size = value
                case "wide": pose.wide = value
                case "tall": pose.tall = value
                case "turn": pose.turn = value
                case "tiltX": pose.tiltX = value
                case "tiltY": pose.tiltY = value
                case "show": pose.show = value
                case "blur": pose.blur = value
                case "hue": pose.hue = value
                case "bright": pose.bright = value
                default: return nil
                }
            }
            poses.append(pose)
        }
        return Ready(sort: parts[1], clip: Clip(name: parts[0], seconds: seconds, ease: ease, poses: poses))
    }
    /// The user's own come first, so a ready-made one can be replaced by one with the same name.
    static func find(_ name: String, own: [Clip]) -> Clip? { own.first { $0.name == name } ?? all.first { $0.clip.name == name }?.clip }

    static let lines = text.split(separator: "\n").count
    private static let text = """
    fade | in | 0.4 | smooth | 0 show=0 ; 100
    rise | in | 0.5 | smooth | 0 y=30 show=0 ; 100
    drop | in | 0.5 | smooth | 0 y=-50 show=0 ; 100
    from the left | in | 0.5 | smooth | 0 x=-160 show=0 ; 100
    from the right | in | 0.5 | smooth | 0 x=160 show=0 ; 100
    zoom | in | 0.45 | smooth | 0 size=0.6 show=0 ; 100
    shrink | in | 0.5 | smooth | 0 size=1.6 show=0 blur=8 ; 100
    pop | in | 0.5 | soft | 0 size=0.3 show=0 ; 60 size=1.12 ; 80 size=0.97 ; 100
    focus | in | 0.6 | smooth | 0 blur=22 show=0 ; 100
    flip | in | 0.7 | smooth | 0 tiltY=90 show=0 ; 100
    flip up | in | 0.7 | smooth | 0 tiltX=-90 show=0 ; 100
    unfold | in | 0.6 | springy | 0 tall=0.02 show=0 ; 100
    stretch | in | 0.6 | springy | 0 wide=0.05 show=0 ; 100
    swing in | in | 0.8 | soft | 0 turn=-28 y=-30 show=0 ; 45 turn=12 ; 70 turn=-6 ; 100
    spin in | in | 0.8 | smooth | 0 turn=-360 size=0.2 show=0 ; 100
    fall and bounce | in | 0.9 | soft | 0 y=-160 show=0 ; 45 y=0 ; 62 y=-34 ; 78 y=0 ; 89 y=-9 ; 100
    fly in | in | 0.8 | smooth | 0 y=420 size=0.5 turn=14 show=0 ; 100
    glitch | in | 0.5 | jumps | 0 x=-14 hue=120 show=0.2 ; 25 x=12 hue=-90 ; 50 x=-7 y=4 hue=200 show=0.5 ; 75 x=5 hue=40 ; 100
    pulse | loop | 1.6 | soft | 0 ; 50 size=1.06 ; 100
    heartbeat | loop | 1.2 | soft | 0 ; 14 size=1.14 ; 28 size=1 ; 42 size=1.1 ; 65 size=1 ; 100
    breathe | loop | 4 | soft | 0 ; 50 size=0.97 show=0.6 ; 100
    float | loop | 4 | soft | 0 ; 50 y=-12 ; 100
    drift about | loop | 12 | soft | 0 ; 25 x=14 y=-10 ; 50 x=-8 y=-16 ; 75 x=-14 y=6 ; 100
    sway | loop | 3 | soft | 0 turn=-3 ; 50 turn=3 ; 100 turn=-3
    nod | loop | 1.1 | soft | 0 ; 50 y=5 turn=3 ; 100
    wiggle | loop | 0.6 | soft | 0 ; 25 turn=-6 ; 75 turn=6 ; 100
    shake | loop | 0.5 | soft | 0 ; 20 x=-9 ; 40 x=9 ; 60 x=-6 ; 80 x=6 ; 100
    bounce | loop | 1.1 | soft | 0 ; 45 y=-26 ; 88 y=0 wide=1.06 tall=0.9 ; 100
    jelly | loop | 0.9 | soft | 0 ; 25 wide=1.16 tall=0.84 ; 45 wide=0.88 tall=1.12 ; 65 wide=1.06 tall=0.95 ; 100
    spin | loop | 6 | even | 0 ; 100 turn=360
    spin like a coin | loop | 4 | even | 0 ; 100 tiltY=360
    lean | loop | 6 | soft | 0 tiltY=-14 ; 50 tiltY=14 tiltX=6 ; 100 tiltY=-14
    rainbow | loop | 6 | even | 0 ; 100 hue=360
    glow | loop | 2.4 | soft | 0 ; 50 bright=0.25 ; 100
    blink | loop | 1.2 | jumps | 0 ; 50 show=0.15 ; 100
    dreamy | loop | 5 | soft | 0 ; 50 blur=4 bright=0.1 ; 100
    ta-da | once | 0.9 | soft | 0 ; 15 size=0.9 turn=-4 ; 35 size=1.15 turn=4 ; 50 size=1.15 turn=-4 ; 65 size=1.15 turn=4 ; 100
    squish | once | 0.4 | springy | 0 ; 35 size=0.85 ; 100
    jump | once | 0.6 | soft | 0 ; 20 wide=1.1 tall=0.85 ; 50 y=-44 tall=1.08 ; 100
    flash | once | 0.5 | soft | 0 ; 25 bright=0.6 ; 100
    full turn | once | 0.8 | smooth | 0 ; 100 turn=360
    """

    /// Whole sets of animations. The widgets' own and everything made by the user stay.
    static let sets: [(name: String, icon: String, put: (inout Motion) -> Void)] = [
        ("calm", "moon", { m in
            m.forWidgets = [Play(play: "fade")]
            m.forMessages = [Play(play: "fade")]
            (m.stagger, m.pages) = (0.05, .fade)
        }),
        ("lively", "sparkles", { m in
            m.forWidgets = [Play(play: "rise")]
            m.forButtons = [Play(when: .tap, play: "squish")]
            m.forRows = [Play(play: "from the left")]
            m.forMessages = [Play(play: "rise")]
            m.stagger = 0.04
        }),
        ("bouncy", "circle.dotted.circle", { m in
            m.forWidgets = [Play(play: "fall and bounce"), Play(when: .song, play: "jelly")]
            m.forButtons = [Play(when: .tap, play: "jump")]
            m.forMessages = [Play(play: "fall and bounce")]
            (m.stagger, m.curve) = (0.07, .bouncy)
        }),
        ("party", "party.popper", { m in
            m.forWidgets = [Play(play: "spin in"), Play(when: .playing, play: "nod"), Play(when: .song, play: "ta-da")]
            m.forButtons = [Play(when: .playing, play: "rainbow"), Play(when: .tap, play: "full turn")]
            m.forRows = [Play(play: "flip up")]
            m.forMessages = [Play(play: "ta-da")]
            m.stagger = 0.06
        }),
        ("broken screen", "bolt", { m in
            m.forWidgets = [Play(play: "glitch"), Play(when: .song, play: "glitch")]
            m.forButtons = [Play(when: .tap, play: "glitch")]
            m.forMessages = [Play(play: "glitch")]
            m.stagger = 0.03
        }),
        ("none", "xmark", { _ in }),
    ]
}
extension Motion {
    mutating func wear(_ name: String) -> Bool {
        guard let set = Clips.sets.first(where: { $0.name == name }) else { return false }
        (forWidgets, forButtons, forRows, forText, forMessages, forPlus, forDots, stagger, off) = ([], [], [], [], [], [], [], 0, false)
        if pages == .fade { pages = .slide }
        set.put(&self)
        return true
    }
}
