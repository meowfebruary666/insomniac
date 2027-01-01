import SwiftUI

/// Apple's slider, with two things changed. Whatever lies around it cannot take the finger away: since iOS 26 a swipe anywhere on a page
/// goes back, and that is what dragging a knob to the right looks like. And because changing a setting draws the whole app again, that
/// happens 25 times a second at most while the finger moves, and once more with the last place.
struct Glide: UIViewRepresentable {
    let label: String
    let value: Double
    let range: ClosedRange<Double>
    let step: Double
    let set: (Double) -> Void
    @Environment(Studio.self) private var studio

    func makeCoordinator() -> Hand { Hand(self) }
    func makeUIView(context: Context) -> Firm {
        let slider = Firm(), hand = context.coordinator
        slider.addTarget(hand, action: #selector(Hand.moved(_:)), for: .valueChanged)
        slider.addTarget(hand, action: #selector(Hand.rests(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        return slider
    }
    func updateUIView(_ slider: Firm, context: Context) {
        let hand = context.coordinator
        hand.glide = self
        slider.accessibilityLabel = label
        slider.minimumTrackTintColor = UIColor(studio.layout.chrome.editorAccent?.color ?? studio.layout.theme.accent.color)
        // While it is being moved the finger knows better.
        guard !slider.isTracking, hand.waiting == nil else { return }
        (slider.minimumValue, slider.maximumValue) = (Float(range.lowerBound), Float(range.upperBound))
        if slider.value != Float(value) { slider.value = Float(value) }
    }
    static func dismantleUIView(_ slider: Firm, coordinator: Hand) { coordinator.settle() }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Firm, context: Context) -> CGSize? {
        CGSize(width: proposal.width.map { $0.isFinite ? $0 : 200 } ?? 200, height: max(30, uiView.intrinsicContentSize.height))
    }

    @MainActor final class Hand: NSObject {
        var glide: Glide
        fileprivate var waiting: Task<Void, Never>?
        private var next: Double?
        init(_ glide: Glide) { self.glide = glide }

        @objc func moved(_ slider: UISlider) {
            let step = glide.step, range = glide.range
            next = min(range.upperBound, max(range.lowerBound, (Double(slider.value) / step).rounded() * step))
            guard waiting == nil else { return }
            waiting = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(40))
                if !Task.isCancelled { self?.settle() }
            }
        }
        @objc func rests(_ slider: UISlider) {
            Watch.say("\(glide.label): let go at \(next ?? glide.value)")
            settle()
        }
        func settle() {
            waiting?.cancel()
            waiting = nil
            guard let new = next else { return }
            next = nil
            if new != glide.value { glide.set(new) }
        }
    }

    /// Holds on to the finger.
    final class Firm: UISlider {
        /// Where the finger came down and what the slider said then.
        private var from: (x: Double, value: Float)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            var up: UIResponder? = self
            while let now = up, !(now is UINavigationController) { up = now.next }
            // Swiping from the edge and the button still go back.
            (up as? UINavigationController)?.interactiveContentPopGestureRecognizer?.isEnabled = false
        }
        override func gestureRecognizerShouldBegin(_ other: UIGestureRecognizer) -> Bool {
            guard let pan = other as? UIPanGestureRecognizer, pan.view !== self else { return super.gestureRecognizerShouldBegin(other) }
            // Up and down still scrolls the page.
            let way = pan.translation(in: self), ours = isTracking || abs(way.x) >= abs(way.y)
            Watch.say("\(accessibilityLabel ?? ""): \(type(of: other)) wants the finger, \(ours ? "no" : "yes")")
            return !ours
        }
        override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
            let before = value, takes = super.beginTracking(touch, with: event)
            from = takes ? (x: Double(touch.location(in: self).x), value: before) : nil
            Watch.say("\(accessibilityLabel ?? ""): touched at \(touch.location(in: self)) in \(bounds.size), \(takes ? "taken" : "not taken")")
            return takes
        }
        /// Now and then Apple's slider takes the finger and then stays where it was, whatever the finger does. Then this moves it.
        private var stuck = false
        private func place(_ touch: UITouch) -> (moved: Double, value: Float)? {
            guard let from else { return nil }
            let track = trackRect(forBounds: bounds), room = track.width - thumbRect(forBounds: bounds, trackRect: track, value: value).width
            let moved = (Double(touch.location(in: self).x) - from.x) * (effectiveUserInterfaceLayoutDirection == .rightToLeft ? -1 : 1)
            return (moved, min(maximumValue, max(minimumValue, from.value + Float(moved / max(1, Double(room))) * (maximumValue - minimumValue))))
        }
        private func go(to new: Float) {
            value = new
            sendActions(for: .valueChanged)
        }
        override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
            let goes = super.continueTracking(touch, with: event)
            if let from, let place = place(touch) {
                if !stuck, value == from.value, abs(place.moved) > 12, place.value != from.value {
                    Watch.say("\(accessibilityLabel ?? ""): stuck at \(value) with the finger at \(place.value)")
                    stuck = true
                }
                if stuck { go(to: place.value) }
            }
            return goes
        }
        override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
            if let touch, let place = place(touch), abs(place.moved) > 4, abs(place.value - value) > (maximumValue - minimumValue) * 0.03 {
                Watch.say("\(accessibilityLabel ?? ""): at \(value), but the finger left at \(place.value)")
                go(to: place.value)
            }
            (from, stuck) = (nil, false)
            super.endTracking(touch, with: event)
        }
        override func cancelTracking(with event: UIEvent?) {
            Watch.say("\(accessibilityLabel ?? ""): the finger was taken away")
            (from, stuck) = (nil, false)
            super.cancelTracking(with: event)
        }
    }
}

/// Writes down when the app was too busy to answer, for the tests. Only with `-watch YES`.
@MainActor
enum Watch {
    private static let on = UserDefaults.standard.bool(forKey: "watch")
    private static let file = Files.home.appending(path: "watch.txt")
    private static var lines: [String] = []
    private static var beat: Beat?
    @MainActor private final class Beat: NSObject {
        var last = CACurrentMediaTime()
        @objc func tick() {
            let now = CACurrentMediaTime()
            if now - last > 0.1 { Watch.say("nothing moved for \(Int((now - last) * 1000)) ms") }
            last = now
        }
    }
    static func start() {
        guard on, beat == nil else { return }
        lines = ((try? String(contentsOf: file, encoding: .utf8)) ?? "").components(separatedBy: "\n") + ["the app opens"]
        let new = Beat()
        CADisplayLink(target: new, selector: #selector(Beat.tick)).add(to: .main, forMode: .common)
        beat = new
    }
    static func say(_ text: @autoclosure () -> String) {
        guard on else { return }
        lines.append("\(Date.now.formatted(.iso8601.time(includingFractionalSeconds: true))) \(text())")
        try? lines.joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
    }
}
