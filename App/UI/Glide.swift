import SwiftUI

/// A slider that follows the finger by itself. Changing a setting draws the whole app again, so while the finger moves that happens 25
/// times a second at most, and once more with the last place when it lets go.
struct Glide: View {
    let label: String
    let value: Double
    let range: ClosedRange<Double>
    let step: Double
    let set: (Double) -> Void
    /// Where the finger is, only until the setting says the same.
    @State private var held: Double?
    @State private var waiting: Task<Void, Never>?

    var body: some View {
        Slider(value: Binding(get: { min(range.upperBound, max(range.lowerBound, held ?? value)) }, set: { new in
            // Rounded here, because a slider with steps refuses numbers between them.
            let new = min(range.upperBound, max(range.lowerBound, (new / step).rounded() * step))
            guard new != held ?? value else { return }
            held = new
            if waiting == nil {
                waiting = Task {
                    try? await Task.sleep(for: .milliseconds(40))
                    if !Task.isCancelled { settle() }
                }
            }
        }), in: range) { on in
            Watch.say("slider \(label) \(on ? "taken" : "let go") at \(held ?? value)")
            // It also says "taken" once more while it comes to rest, so nothing may depend on which was last.
            if !on { settle() }
        }
        .accessibilityLabel(label)
        .onDisappear { settle() }
    }
    private func settle() {
        waiting?.cancel()
        waiting = nil
        if let held { set(held) }
        held = nil
    }
}

/// Writes down when the app was too busy to answer, for the tests. Only with `-watch YES`.
@MainActor
enum Watch {
    private static let on = UserDefaults.standard.bool(forKey: "watch")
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
        let new = Beat()
        CADisplayLink(target: new, selector: #selector(Beat.tick)).add(to: .main, forMode: .common)
        beat = new
    }
    static func say(_ text: @autoclosure () -> String) {
        guard on else { return }
        lines.append("\(Date.now.formatted(.iso8601.time(includingFractionalSeconds: true))) \(text())")
        try? lines.joined(separator: "\n").write(to: Files.home.appending(path: "report.txt"), atomically: true, encoding: .utf8)
    }
}
