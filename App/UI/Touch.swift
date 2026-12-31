import Combine
import SwiftUI
import UIKit

/// Pops a paw, note or anything else up under the finger, and listens for gestures that work anywhere.
struct TouchLayer: View {
    let effect: TouchEffect
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var marks: [Mark] = []

    struct Mark: Identifiable {
        let id = UUID()
        let at: CGPoint
        let turn: Double
        var away = CGSize.zero
    }

    var body: some View {
        ZStack {
            Watcher(studio: studio, music: music, touched: add)
            ForEach(marks) { mark in
                Pop(effect: effect, still: still, turn: mark.turn, away: mark.away).position(mark.at)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func add(_ point: CGPoint) {
        studio.touched = .now
        studio.finger = (min(1, max(0, point.x / max(1, UIScreen.main.bounds.width))), min(1, max(0, point.y / max(1, UIScreen.main.bounds.height))))
        guard effect.kind != .none else { return }
        let many = min(12, max(1, Int(effect.many)))
        let new = (0..<many).map { n in
            let way = Double(n) / Double(many) * 2 * Double.pi + .random(in: -0.3...0.3)
            return Mark(at: point, turn: effect.kind == .ripple || !effect.turns ? 0 : .random(in: -24...24), away: CGSize(width: cos(way) * effect.spread, height: sin(way) * effect.spread))
        }
        marks.append(contentsOf: new)
        Task {
            try? await Task.sleep(for: .seconds(effect.seconds + 0.1))
            marks.removeAll { mark in new.contains { $0.id == mark.id } }
        }
    }

    private struct Pop: View {
        let effect: TouchEffect
        let still: Bool
        let turn: Double
        let away: CGSize
        @State private var gone = false
        var body: some View {
            let ripple = effect.kind == .ripple
            shape
                .foregroundStyle(effect.color.color)
                .scaleEffect(still ? 1 : gone ? (ripple ? 2.4 : 1.15) : 0.5)
                .rotationEffect(.degrees(turn))
                .offset(x: still || !gone ? 0 : away.width, y: still || !gone ? 0 : away.height - (ripple ? 0 : effect.rises))
                .opacity(gone ? 0 : 1)
                .onAppear { withAnimation(.easeOut(duration: max(0.05, effect.seconds))) { gone = true } }
        }
        @ViewBuilder private var shape: some View {
            switch effect.kind {
            case .none: EmptyView()
            case .ripple: Circle().stroke(lineWidth: 2.5).frame(width: effect.size, height: effect.size)
            case .own: Text(effect.text).font(.system(size: effect.size))
            case .paw: Image(systemName: "pawprint.fill").font(.system(size: effect.size))
            case .note: Image(systemName: "music.note").font(.system(size: effect.size))
            case .heart: Image(systemName: "heart.fill").font(.system(size: effect.size))
            case .star: Image(systemName: "sparkle").font(.system(size: effect.size))
            }
        }
    }
}

/// Views that follow a finger themselves, so the canvas must not move under them.
protocol KeepsDrags {}

/// Listens on the whole window without taking touches away from anything.
private struct Watcher: UIViewRepresentable {
    let studio: Studio
    let music: Music
    let touched: (CGPoint) -> Void

    func makeUIView(context: Context) -> Probe { Probe(studio: studio, music: music) }
    func updateUIView(_ view: Probe, context: Context) { view.touched = touched }

    final class Probe: UIView, UIGestureRecognizerDelegate {
        let studio: Studio
        let music: Music
        var touched: (CGPoint) -> Void = { _ in }
        private var added: [UIGestureRecognizer] = []
        private let oneFinger = UIPanGestureRecognizer(), twoFingers = UIPanGestureRecognizer(), pinch = UIPinchGestureRecognizer()
        private let corner = UITapGestureRecognizer()
        private var shaken: NSObjectProtocol?

        init(studio: Studio, music: Music) {
            (self.studio, self.music) = (studio, music)
            super.init(frame: .zero)
        }
        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            for old in added { old.view?.removeGestureRecognizer(old) }
            added = []
            shaken.map(NotificationCenter.default.removeObserver)
            shaken = nil
            guard let window else { return }
            shaken = NotificationCenter.default.addObserver(forName: .shaken, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.run(.shake) }
            }
            let taps = Finger()
            taps.began = { [weak self] in self?.touched($0) }
            add(taps, to: window)

            // The editor is a sheet beside this view, so its own scrolling never moves the canvas.
            let board: UIView = window.rootViewController?.view ?? window
            let hold = UILongPressGestureRecognizer(target: self, action: #selector(held(_:)))
            hold.numberOfTouchesRequired = 2
            hold.minimumPressDuration = 0.45
            add(hold, to: board)
            for (fingers, touch) in [(2, Bind.Touch.twoTap), (3, .threeTap)] {
                let tap = Named(touch, target: self, action: #selector(tapped(_:)))
                tap.numberOfTouchesRequired = fingers
                add(tap, to: board)
            }
            for (way, touch) in [(UISwipeGestureRecognizer.Direction.left, Bind.Touch.threeLeft), (.right, .threeRight), (.up, .threeUp), (.down, .threeDown)] {
                let swipe = Swiped(touch, target: self, action: #selector(swiped(_:)))
                swipe.numberOfTouchesRequired = 3
                swipe.direction = way
                add(swipe, to: board)
            }
            corner.addTarget(self, action: #selector(cornered(_:)))
            add(corner, to: board)
            oneFinger.maximumNumberOfTouches = 1
            twoFingers.minimumNumberOfTouches = 2
            twoFingers.maximumNumberOfTouches = 2
            for pan in [oneFinger, twoFingers] {
                pan.addTarget(self, action: #selector(panned(_:)))
                add(pan, to: board)
            }
            pinch.addTarget(self, action: #selector(pinched(_:)))
            add(pinch, to: board)
            // Moving the canvas is not pressing whatever the finger landed on.
            for one in [oneFinger, twoFingers, pinch] { one.cancelsTouchesInView = true }
        }
        private func add(_ one: UIGestureRecognizer, to view: UIView) {
            one.cancelsTouchesInView = false
            one.delaysTouchesEnded = false
            one.delegate = self
            view.addGestureRecognizer(one)
            added.append(one)
        }
        private func run(_ touch: Bind.Touch) {
            guard !studio.arranging, !studio.covered, !studio.launching, studio.menu == nil else { return }
            for bind in studio.layout.binds where bind.touch == touch { studio.run(bind.steps, music) }
        }
        private func onBoard(_ one: UIGestureRecognizer) -> CGPoint {
            let point = one.location(in: nil)
            return CGPoint(x: point.x - studio.corner.x, y: point.y - studio.corner.y)
        }

        /// Always opens the editor, so nobody can lock themselves out.
        @objc private func held(_ press: UILongPressGestureRecognizer) { if press.state == .began { studio.arranging = true } }
        @objc private func tapped(_ tap: Named) { run(tap.touch) }
        @objc private func swiped(_ swipe: Swiped) { run(swipe.touch) }
        @objc private func cornered(_ tap: UITapGestureRecognizer) {
            guard let size = window?.bounds.size else { return }
            let point = tap.location(in: nil), reach = 44.0
            let left = point.x < reach, right = point.x > size.width - reach, top = point.y < reach + 20, bottom = point.y > size.height - reach
            if left, top { run(.topLeft) } else if right, top { run(.topRight) } else if left, bottom { run(.bottomLeft) } else if right, bottom { run(.bottomRight) }
        }
        @objc private func panned(_ pan: UIPanGestureRecognizer) {
            switch pan.state {
            case .began, .changed:
                let by = pan.translation(in: nil)
                studio.pan(by.x, by.y)
                pan.setTranslation(.zero, in: nil)
            case .ended, .cancelled: studio.letGo(pan.state == .ended ? pan.velocity(in: nil) : .zero)
            default: break
            }
        }
        @objc private func pinched(_ pinch: UIPinchGestureRecognizer) {
            switch pinch.state {
            case .began, .changed:
                studio.pinch(pinch.scale, around: onBoard(pinch))
                pinch.scale = 1
            case .ended, .cancelled: studio.letGo(.zero)
            default: break
            }
        }

        override func gestureRecognizerShouldBegin(_ one: UIGestureRecognizer) -> Bool {
            guard [oneFinger, twoFingers, pinch].contains(one) else { return true }
            guard studio.endless, studio.drawer == nil, !studio.overview, !studio.layout.isEmpty else { return false }
            if one === oneFinger, studio.arranging {
                // Here a finger on a widget moves that widget. Look where it came down, not where it is now.
                let moved = oneFinger.translation(in: nil), now = onBoard(one)
                return studio.isFree(CGPoint(x: now.x - moved.x, y: now.y - moved.y))
            }
            return true
        }
        func gestureRecognizer(_ one: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard one === oneFinger else { return true }
            var view = touch.view
            while let now = view, now !== one.view {
                if now is UIScrollView || now is UIControl || now is UITextInput || now is KeepsDrags { return false }
                view = now.superview
            }
            return true
        }
        func gestureRecognizer(_ one: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }

    fileprivate final class Named: UITapGestureRecognizer {
        let touch: Bind.Touch
        init(_ touch: Bind.Touch, target: Any, action: Selector) {
            self.touch = touch
            super.init(target: target, action: action)
        }
    }
    fileprivate final class Swiped: UISwipeGestureRecognizer {
        let touch: Bind.Touch
        init(_ touch: Bind.Touch, target: Any, action: Selector) {
            self.touch = touch
            super.init(target: target, action: action)
        }
    }
    private final class Finger: UIGestureRecognizer {
        var began: (CGPoint) -> Void = { _ in }
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            if let touch = touches.first { began(touch.location(in: nil)) }
            state = .failed
        }
    }
}

extension Notification.Name { static let shaken = Notification.Name("shaken") }
extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        if motion == .motionShake { NotificationCenter.default.post(name: .shaken, object: nil) }
    }
}

/// The gestures one widget has of its own.
struct WidgetTouches: ViewModifier {
    let binds: [Bind]
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music

    func body(content: Content) -> some View {
        if binds.isEmpty { content } else {
            content.contentShape(.rect)
                .simultaneousGesture(TapGesture(count: 2).onEnded { run(.doubleTap) }, isEnabled: has(.doubleTap))
                .simultaneousGesture(TapGesture().onEnded { run(.tap) }, isEnabled: has(.tap))
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in run(.hold) }, isEnabled: has(.hold))
                .gesture(Flick(way: .left, on: has(.swipeLeft)) { run(.swipeLeft) })
                .gesture(Flick(way: .right, on: has(.swipeRight)) { run(.swipeRight) })
                .gesture(Flick(way: .up, on: has(.swipeUp)) { run(.swipeUp) })
                .gesture(Flick(way: .down, on: has(.swipeDown)) { run(.swipeDown) })
        }
    }
    private func has(_ touch: Bind.Touch) -> Bool { binds.contains { $0.touch == touch } }
    private func run(_ touch: Bind.Touch) { for bind in binds where bind.touch == touch { studio.run(bind.steps, music) } }

    /// A quick swipe. Pages and lists behind it wait to see whether it was one.
    private struct Flick: UIGestureRecognizerRepresentable {
        let way: UISwipeGestureRecognizer.Direction
        let on: Bool
        let done: () -> Void

        final class First: NSObject, UIGestureRecognizerDelegate {
            func gestureRecognizer(_ one: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool { other is UIPanGestureRecognizer }
        }
        func makeCoordinator(converter: CoordinateSpaceConverter) -> First { First() }
        func makeUIGestureRecognizer(context: Context) -> UISwipeGestureRecognizer {
            let swipe = UISwipeGestureRecognizer()
            swipe.direction = way
            swipe.isEnabled = on
            swipe.delegate = context.coordinator
            return swipe
        }
        func updateUIGestureRecognizer(_ swipe: UISwipeGestureRecognizer, context: Context) {
            swipe.direction = way
            swipe.isEnabled = on
        }
        func handleUIGestureRecognizerAction(_ swipe: UISwipeGestureRecognizer, context: Context) { if swipe.state == .ended { done() } }
    }
}

/// Runs the user's "when this, do that" rules.
struct RuleRunner: ViewModifier {
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    @State private var charging = false
    @State private var low = false
    @State private var minute = -1
    @State private var ran: [UUID: [Date]] = [:]
    @State private var likes = 0
    private let tick = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    func body(content: Content) -> some View {
        content
            .onAppear {
                UIDevice.current.isBatteryMonitoringEnabled = true
                (charging, low, minute, likes) = (plugged, weak, now, music.liked.count)
                run(.opens)
            }
            .onChange(of: music.playing) { _, plays in run(plays ? .plays : .pauses) }
            .onChange(of: music.queue.current?.id) { _, id in
                guard id != nil, let track = music.track else { return }
                run(.starts)
                run(track.source == .youtube ? .youtube : .soundcloud)
            }
            .onChange(of: music.liked.count) { _, count in
                if count > likes { run(.liked) }
                likes = count
            }
            .onChange(of: studio.deskIndex) { run(.page) }
            .onReceive(tick) { _ in
                if plugged != charging { charging = plugged; run(charging ? .charging : .unplugged) }
                if weak != low { low = weak; if low { run(.lowBattery) } }
                if now != minute { minute = now; run(.clock) }
            }
    }
    private var plugged: Bool { [.charging, .full].contains(UIDevice.current.batteryState) }
    private var weak: Bool { (0..<0.2).contains(UIDevice.current.batteryLevel) }
    private var now: Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: .now)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
    private func run(_ moment: Rule.Moment) {
        guard !studio.arranging else { return }
        for rule in studio.layout.rules where rule.on && rule.when == moment {
            if moment == .clock, rule.hour * 60 + rule.minute != minute { continue }
            if !rule.about.isEmpty {
                let page = studio.layout.pages[studio.deskIndex].name, song = (music.track?.title ?? "") + " " + (music.track?.artist ?? "")
                guard (moment == .page ? page : song).localizedCaseInsensitiveContains(rule.about) else { continue }
            }
            // "When a song starts, play the next one" would never end.
            let lately = (ran[rule.id] ?? []).filter { $0.timeIntervalSinceNow > -4 }
            guard lately.count < 4 else {
                if let at = studio.layout.rules.firstIndex(where: { $0.id == rule.id }) { studio.layout.rules[at].on = false }
                music.say(.ruleLoop)
                continue
            }
            ran[rule.id] = lately + [.now]
            studio.run(rule.steps, music)
        }
    }
}
