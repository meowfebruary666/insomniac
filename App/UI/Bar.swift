import MediaPlayer
import SwiftUI

/// The progress bar. Apple's slider cannot change its knob, so this one is drawn.
struct Bar: View {
    let look: BarLook
    let value: Double
    var enabled = true
    var moved: (Double) -> Void = { _ in }
    var ended: (Double) -> Void = { _ in }
    @Environment(\.style) private var style

    var body: some View {
        GeometryReader { geometry in
            let knob = look.knobSize
            let run = max(1, geometry.size.width - knob)
            let x = knob / 2 + run * min(1, max(0, value))
            ZStack(alignment: .leading) {
                Capsule().fill(look.track?.color ?? style.text.opacity(0.22)).frame(height: look.thickness)
                Capsule().fill(look.fill?.color ?? style.text).frame(width: max(look.thickness, x), height: look.thickness)
                Circle().fill(look.knob?.color ?? look.fill?.color ?? style.text).frame(width: knob, height: knob).offset(x: x - knob / 2)
            }
            .frame(maxHeight: .infinity)
            .overlay {
                if enabled {
                    Scrub { x, done in
                        let part = min(1, max(0, (x - knob / 2) / run))
                        if done { ended(part) } else { moved(part) }
                    }
                }
            }
        }
        .frame(height: max(32, look.knobSize))
    }
}

/// Follows a finger along the bar. The pages behind also scroll sideways, so they have to wait for this one.
private struct Scrub: UIViewRepresentable {
    let moved: (Double, Bool) -> Void

    func makeUIView(context: Context) -> Pad { Pad() }
    func updateUIView(_ view: Pad, context: Context) { view.moved = moved }

    final class Pad: UIView, UIGestureRecognizerDelegate, KeepsDrags {
        var moved: (Double, Bool) -> Void = { _, _ in }
        init() {
            super.init(frame: .zero)
            let pan = UIPanGestureRecognizer(target: self, action: #selector(follow(_:)))
            pan.delegate = self
            addGestureRecognizer(pan)
            addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(follow(_:))))
        }
        required init?(coder: NSCoder) { nil }
        @objc private func follow(_ gesture: UIGestureRecognizer) {
            moved(gesture.location(in: self).x, [.ended, .cancelled, .failed].contains(gesture.state))
        }
        func gestureRecognizer(_ one: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool { other.view is UIScrollView }
    }
}

/// iPhone apps may only change the volume through Apple's own slider. Its colours and knob can be replaced.
struct VolumeBar: UIViewRepresentable {
    let look: BarLook
    @Environment(\.style) private var style

    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView()
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return view
    }
    func updateUIView(_ view: MPVolumeView, context: Context) {
        let fill = UIColor(look.fill?.color ?? style.text)
        view.setMinimumVolumeSliderImage(line(fill), for: .normal)
        view.setMaximumVolumeSliderImage(line(UIColor(look.track?.color ?? style.text.opacity(0.22))), for: .normal)
        view.setVolumeThumbImage(dot(look.knob.map { UIColor($0.color) } ?? fill), for: .normal)
    }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: MPVolumeView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 200, height: 34)
    }
    private func line(_ color: UIColor) -> UIImage {
        let height = max(2, look.thickness)
        let image = UIGraphicsImageRenderer(size: CGSize(width: height + 1, height: height)).image { _ in
            color.setFill()
            UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: height + 1, height: height), cornerRadius: height / 2).fill()
        }
        return image.resizableImage(withCapInsets: UIEdgeInsets(top: 0, left: height / 2, bottom: 0, right: height / 2))
    }
    private func dot(_ color: UIColor) -> UIImage {
        let size = max(1, look.knobSize)
        return UIGraphicsImageRenderer(size: CGSize(width: size, height: size)).image { _ in
            color.setFill()
            UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: size, height: size)).fill()
        }
    }
}
