import SwiftUI
import UIKit

/// Pops a paw, note or anything else up under the finger, and opens the editor on a two-finger hold.
struct TouchLayer: View {
    let effect: TouchEffect
    @Environment(Studio.self) private var studio
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var marks: [Mark] = []

    struct Mark: Identifiable {
        let id = UUID()
        let at: CGPoint
        let turn: Double
    }

    var body: some View {
        ZStack {
            Watcher(touched: add, held: { studio.arranging = true })
            ForEach(marks) { mark in
                Pop(effect: effect, still: still).rotationEffect(.degrees(mark.turn)).position(mark.at)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func add(_ point: CGPoint) {
        guard effect.kind != .none else { return }
        let mark = Mark(at: point, turn: effect.kind == .ripple ? 0 : .random(in: -24...24))
        marks.append(mark)
        Task {
            try? await Task.sleep(for: .seconds(0.8))
            marks.removeAll { $0.id == mark.id }
        }
    }

    private struct Pop: View {
        let effect: TouchEffect
        let still: Bool
        @State private var gone = false
        var body: some View {
            let ripple = effect.kind == .ripple
            shape
                .foregroundStyle(effect.color.color)
                .scaleEffect(still ? 1 : gone ? (ripple ? 2.4 : 1.15) : 0.5)
                .offset(y: still || ripple || !gone ? 0 : -18)
                .opacity(gone ? 0 : 1)
                .onAppear { withAnimation(.easeOut(duration: 0.7)) { gone = true } }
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

/// Listens on the whole window without taking touches away from anything.
private struct Watcher: UIViewRepresentable {
    let touched: (CGPoint) -> Void
    let held: () -> Void

    func makeUIView(context: Context) -> Probe { Probe() }
    func updateUIView(_ view: Probe, context: Context) {
        view.touched = touched
        view.held = held
    }

    final class Probe: UIView, UIGestureRecognizerDelegate {
        var touched: (CGPoint) -> Void = { _ in }
        var held: () -> Void = {}
        private var added: [UIGestureRecognizer] = []

        override func didMoveToWindow() {
            super.didMoveToWindow()
            for old in added { old.view?.removeGestureRecognizer(old) }
            added = []
            guard let window else { return }
            let taps = Finger()
            taps.began = { [weak self] in self?.touched($0) }
            let hold = UILongPressGestureRecognizer(target: self, action: #selector(hold(_:)))
            hold.numberOfTouchesRequired = 2
            hold.minimumPressDuration = 0.45
            for one in [taps, hold] {
                one.cancelsTouchesInView = false
                one.delaysTouchesEnded = false
                one.delegate = self
                window.addGestureRecognizer(one)
                added.append(one)
            }
        }
        @objc private func hold(_ press: UILongPressGestureRecognizer) { if press.state == .began { held() } }
        func gestureRecognizer(_ one: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }

    private final class Finger: UIGestureRecognizer {
        var began: (CGPoint) -> Void = { _ in }
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            if let touch = touches.first { began(touch.location(in: nil)) }
            state = .failed
        }
    }
}
