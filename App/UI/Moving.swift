import SwiftUI

extension EnvironmentValues {
    /// The animations the user made.
    @Entry var clips: [Clip] = []
}

/// Puts animations on anything, at the moments the user picked.
struct Moves: ViewModifier {
    let plays: [Play]
    /// Which one it is in a row of many, for coming in one after another.
    var place = 0
    /// Counts touches when something else listens for them. Otherwise this does.
    var taps: Int?

    @Environment(\.motion) private var motion
    @Environment(\.accessibilityReduceMotion) private var still

    func body(content: Content) -> some View {
        if plays.isEmpty || motion.off || still { content } else { content.modifier(Moving(plays: plays, place: place, taps: taps)) }
    }

    private struct Moving: ViewModifier {
        let plays: [Play]
        let place: Int
        let taps: Int?
        @Environment(\.motion) private var motion
        @Environment(\.clips) private var own
        @Environment(Music.self) private var music
        @State private var began: [UUID: Date] = [:]
        @State private var running = true

        func body(content: Content) -> some View {
            let clips = plays.map { Clips.find($0.play, own: own) }
            let dyes = clips.contains { $0?.poses.contains { $0.blur != 0 || $0.hue != 0 || $0.bright != 0 } ?? false }
            let line = plays.contains { $0.when == .line } ? music.line : nil
            TimelineView(.animation(minimumInterval: 1 / 60, paused: !running)) { context in
                let pose = pose(clips, context.date)
                content.modifier(Posed(pose: pose, anchor: clips.compactMap { $0?.origin.point }.first ?? .center, dyes: dyes))
            }
            .simultaneousGesture(TapGesture().onEnded { start(.tap) }, isEnabled: taps == nil && plays.contains { $0.when == .tap })
            .onAppear {
                start(.shows, after: Double(min(place, 40)) * max(0, motion.stagger))
                start(.always)
                if music.playing { start(.playing) }
            }
            .onChange(of: plays) { _, _ in
                began = [:]
                for cue in Cue.allCases where cue != .playing || music.playing { start(cue) }
            }
            .onChange(of: taps) { start(.tap) }
            .onChange(of: music.queue.current?.id) { start(.song) }
            .onChange(of: music.playing) { _, plays in
                if plays { start(.playing) } else { stop(.playing) }
                start(plays ? .plays : .pauses)
            }
            .onChange(of: line) { start(.line) }
            .task(id: began) {
                running = true
                guard let end = ends(clips) else { return }
                try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow) + 0.1))
                if !Task.isCancelled { running = false }
            }
        }
        private func start(_ cue: Cue, after wait: Double = 0) { for play in plays where play.when == cue { began[play.id] = .now + wait } }
        private func stop(_ cue: Cue) { for play in plays where play.when == cue { began[play.id] = nil } }
        private func pose(_ clips: [Clip?], _ now: Date) -> Pose {
            var out = Pose()
            for (play, clip) in zip(plays, clips) {
                guard let clip else { continue }
                if let from = began[play.id] {
                    let time = now.timeIntervalSince(from)
                    if time < 0, play.when == .shows { out = out.with(clip.pose(at: 0)) } else if let next = play.pose(clip, after: time, speed: motion.speed) { out = out.with(next) }
                } else if play.when == .shows { out = out.with(clip.pose(at: 0)) }
            }
            return out
        }
        /// When the last of them is over, or nil while one goes on for good.
        private func ends(_ clips: [Clip?]) -> Date? {
            var last = Date.now
            for (play, clip) in zip(plays, clips) {
                guard let clip, let from = began[play.id] else { continue }
                guard let length = play.ends(clip, speed: motion.speed) else { return nil }
                last = max(last, from + length)
            }
            return last
        }
    }
}

struct Posed: ViewModifier {
    let pose: Pose
    let anchor: UnitPoint
    /// Colour changes flatten glass, so they are only there when an animation needs them.
    let dyes: Bool
    func body(content: Content) -> some View {
        let moved = content
            .scaleEffect(x: max(0.001, pose.size * pose.wide), y: max(0.001, pose.size * pose.tall), anchor: anchor)
            .rotationEffect(.degrees(pose.turn), anchor: anchor)
            .rotation3DEffect(.degrees(pose.tiltX), axis: (x: 1, y: 0, z: 0), anchor: anchor, perspective: 0.6)
            .rotation3DEffect(.degrees(pose.tiltY), axis: (x: 0, y: 1, z: 0), anchor: anchor, perspective: 0.6)
            .offset(x: pose.x, y: pose.y)
            .opacity(pose.show)
        if dyes { moved.blur(radius: pose.blur).hueRotation(.degrees(pose.hue)).brightness(min(1, max(-1, pose.bright))) } else { moved }
    }
}
extension Clip.Origin {
    var point: UnitPoint {
        switch self {
        case .middle: .center
        case .top: .top
        case .bottom: .bottom
        case .left: .leading
        case .right: .trailing
        }
    }
}
extension Array where Element == Play {
    /// These, and whatever is said for all where these say nothing.
    func over(_ all: [Play]) -> [Play] { self + all.filter { other in !contains { $0.when == other.when } } }
    /// Whether something here never stands still.
    var lasts: Bool { contains { $0.when.lasts } }
}

extension Motion {
    /// Nil means things jump into place.
    var animation: Animation? {
        guard !UIAccessibility.isReduceMotionEnabled, !off else { return nil }
        let speed = min(10, max(0.1, speed)), own = moveSeconds.map { max(0.01, $0) }
        let length = own ?? 0.45 / speed
        switch curve {
        case .smooth: return .smooth(duration: length)
        case .snappy: return .snappy(duration: own ?? length * 0.7)
        case .bouncy: return .bouncy(duration: own ?? length * 1.1, extraBounce: 0.15)
        case .even: return .linear(duration: own ?? length * 0.7)
        case .own:
            guard let c = Ease.points(bezier) else { return .smooth(duration: length) }
            return .timingCurve(c[0], c[1], c[2], c[3], duration: length)
        case .still: return nil
        }
    }
}
