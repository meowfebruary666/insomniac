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
        let knob = look.knobText.isEmpty ? max(0, look.knobSize) : max(8, look.knobSize) * 1.4
        GeometryReader { geometry in
            let run = max(1, Double(geometry.size.width) - knob), part = min(1, max(0, value))
            let x = knob / 2 + run * part
            ZStack(alignment: .leading) {
                strip(Double(geometry.size.width), x, part)
                handle(knob).offset(x: x - knob / 2)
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
        .frame(height: max(32, knob, look.thickness))
    }

    @ViewBuilder private func strip(_ width: Double, _ x: Double, _ part: Double) -> some View {
        let first = look.fill?.color ?? style.text, empty = look.track?.color ?? style.text.opacity(0.22)
        let paint = LinearGradient(colors: [first, look.fill2?.color ?? first], startPoint: .leading, endPoint: .trailing)
        let thick = max(1, look.thickness), round = min(1, max(0, look.round))
        if look.style == .letters {
            let many = min(120, max(4, look.pieces)), signs = Array(look.letters.isEmpty ? "=>-" : look.letters).map(String.init), done = min(many - 1, Int(part * Double(many)))
            let full = String(repeating: signs[0], count: done) + (signs.count > 2 ? signs[1] : signs[0]), rest = String(repeating: signs[signs.count - 1], count: many - done - 1)
            (Text(full).foregroundStyle(first) + Text(rest).foregroundStyle(empty))
                .font(.system(size: width / (Double(many) * 0.602), design: .monospaced)).lineLimit(1).minimumScaleFactor(0.3).frame(width: width, alignment: .leading)
                .shadow(color: look.glow?.color ?? .clear, radius: look.glow == nil ? 0 : 6)
        } else {
            let shape = BarShape(style: look.style, thick: thick, pieces: look.pieces, gap: look.gap, round: round)
            ZStack(alignment: .leading) {
                if look.style == .line {
                    let low = max(0, look.trackThickness ?? thick)
                    RoundedRectangle(cornerRadius: low / 2 * round).fill(empty).frame(height: low)
                    RoundedRectangle(cornerRadius: thick / 2 * round).fill(paint).frame(width: max(thick, x), height: thick)
                        .shadow(color: look.glow?.color ?? .clear, radius: look.glow == nil ? 0 : 8)
                } else {
                    shape.fill(empty).mask(alignment: .trailing) { Rectangle().frame(width: max(0, width - x)) }
                    shape.fill(paint).mask(alignment: .leading) { Rectangle().frame(width: x) }.shadow(color: look.glow?.color ?? .clear, radius: look.glow == nil ? 0 : 8)
                }
            }
            .frame(width: width)
        }
    }
    @ViewBuilder private func handle(_ size: Double) -> some View {
        if !look.knobText.isEmpty { Glyph(name: look.knobText, size: size * 0.72).foregroundStyle(look.knob?.color ?? style.text).frame(width: size, height: size) } else if size > 0 {
            look.knobShape.shape(size).fill(look.knob?.color ?? look.fill?.color ?? style.text)
                .overlay { if let border = look.border { look.knobShape.shape(size).stroke(border.color, lineWidth: 2) } }
                .frame(width: size, height: size)
        }
    }
}

/// The run of a progress bar that is not one plain line.
private struct BarShape: Shape {
    let style: BarLook.Style
    let thick: Double
    let pieces: Int
    let gap: Double
    let round: Double
    func path(in rect: CGRect) -> Path {
        let w = Double(rect.width), middle = Double(rect.midY), many = min(120, max(2, pieces)), step = w / Double(many), wide = max(1, step * (1 - min(0.95, max(0, gap))))
        var path = Path()
        func piece(_ x: Double, _ y: Double, _ high: Double) {
            let r = min(wide, high) / 2 * round
            path.addRoundedRect(in: CGRect(x: x, y: y, width: wide, height: high), cornerSize: CGSize(width: r, height: r))
        }
        switch style {
        case .wave:
            let high = thick * 1.4, length = max(8, w / Double(many) * 2)
            path.move(to: CGPoint(x: 0, y: middle))
            for x in stride(from: 0.0, through: w, by: 2) { path.addLine(to: CGPoint(x: x, y: middle + sin(x / length * 2 * Double.pi) * high)) }
            return path.strokedPath(StrokeStyle(lineWidth: max(1, thick * 0.7), lineCap: round > 0.5 ? .round : .butt, lineJoin: .round))
        case .dots: for n in 0..<many { let d = min(thick * 1.4, step * 0.9); path.addEllipse(in: CGRect(x: (Double(n) + 0.5) * step - d / 2, y: middle - d / 2, width: d, height: d)) }
        case .steps:
            let tall = max(thick * 2, min(Double(rect.height), 30))
            for n in 0..<many { let high = max(2, tall * Double(n + 1) / Double(many)); piece(Double(n) * step, middle + tall / 2 - high, high) }
        case .dashes: for n in 0..<many { piece(Double(n) * step, middle - thick / 2, thick) }
        default: for n in 0..<many { piece(Double(n) * step, middle - thick * 0.9, thick * 1.8) }
        }
        return path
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
