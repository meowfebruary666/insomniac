import SwiftUI

/// The outline of a frame, cut the way the user said.
struct Cut: Shape {
    let trim: Trim
    let radius: Double

    /// How far a leaning side leans. Tall widgets lean no further than a finger's width.
    static func lean(_ size: CGSize) -> Double { min(Double(size.height) * 0.45, Double(size.width) * 0.22, 34) }

    func path(in rect: CGRect) -> Path {
        let w = Double(rect.width), h = Double(rect.height)
        guard w > 0, h > 0 else { return Path() }
        let k = Cut.lean(rect.size)
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: Double(rect.minX) + x, y: Double(rect.minY) + y) }
        switch trim.shape ?? .none {
        case .none: return corners(rect)
        case .circle: return Path(ellipseIn: rect)
        case .slant: return soft([at(k, 0), at(w, 0), at(w - k, h), at(0, h)])
        case .slantBack: return soft([at(0, 0), at(w - k, 0), at(w, h), at(k, h)])
        case .arrow: return soft([at(0, 0), at(w - k, 0), at(w, h / 2), at(w - k, h), at(0, h)])
        case .arrowBack: return soft([at(k, 0), at(w, 0), at(w, h), at(k, h), at(0, h / 2)])
        case .chevron: return soft([at(0, 0), at(w - k, 0), at(w, h / 2), at(w - k, h), at(0, h), at(k, h / 2)])
        case .tab: return soft([at(k, 0), at(w - k, 0), at(w, h), at(0, h)])
        case .bowl: return soft([at(0, 0), at(w, 0), at(w - k, h), at(k, h)])
        case .hexagon: return soft([at(k, 0), at(w - k, 0), at(w, h / 2), at(w - k, h), at(k, h), at(0, h / 2)])
        case .diamond: return soft([at(w / 2, 0), at(w, h / 2), at(w / 2, h), at(0, h / 2)])
        case .ticket:
            let bite = min(h * 0.16, 14)
            var all = [at(0, 0), at(w, 0)]
            for n in 0...12 { let turn = Double(n) / 12 * Double.pi; all.append(at(w - sin(turn) * bite, h / 2 - cos(turn) * bite)) }
            all += [at(w, h), at(0, h)]
            for n in 0...12 { let turn = Double(n) / 12 * Double.pi; all.append(at(sin(turn) * bite, h / 2 + cos(turn) * bite)) }
            return line(all)
        case .torn:
            let teeth = max(4, Int(w / 11)), deep = min(7, h * 0.1)
            var all = [at(0, 0), at(w, 0)]
            for n in 0...teeth {
                // Uneven, but always the same.
                let rough = abs(sin(Double(n) * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1)
                all.append(at(w - Double(n) / Double(teeth) * w, h - (n % 2 == 0 ? rough * deep * 0.5 : deep * (0.6 + rough * 0.6))))
            }
            return line(all)
        }
    }
    private func line(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }
    /// A polygon with its corners a little rounded.
    private func soft(_ points: [CGPoint]) -> Path {
        let r = min(max(0, radius), 12)
        guard r > 0.5, let first = points.first, let last = points.last else { return line(points) }
        var path = Path()
        path.move(to: CGPoint(x: (first.x + last.x) / 2, y: (first.y + last.y) / 2))
        for (n, point) in points.enumerated() { path.addArc(tangent1End: point, tangent2End: points[(n + 1) % points.count], radius: r) }
        path.closeSubpath()
        return path
    }
    private func corners(_ rect: CGRect) -> Path {
        let most = Double(min(rect.width, rect.height)) / 2
        func fit(_ own: Double?) -> Double { min(most, max(0, own ?? radius)) }
        let a = fit(trim.topLeft), b = fit(trim.topRight), c = fit(trim.bottomRight), d = fit(trim.bottomLeft)
        let style = trim.corner ?? .round
        if style == .round {
            if a == b, b == c, c == d { return RoundedRectangle(cornerRadius: a, style: .continuous).path(in: rect) }
            return UnevenRoundedRectangle(topLeadingRadius: a, bottomLeadingRadius: d, bottomTrailingRadius: c, topTrailingRadius: b).path(in: rect)
        }
        var all: [CGPoint] = []
        // Every corner from the side before it to the side after it, clockwise.
        func corner(_ point: CGPoint, _ r: Double, _ before: CGVector, _ after: CGVector) {
            func off(_ x: Double, _ y: Double) -> CGPoint {
                CGPoint(x: Double(point.x) + Double(before.dx) * x + Double(after.dx) * y, y: Double(point.y) + Double(before.dy) * x + Double(after.dy) * y)
            }
            guard r > 0.5 else { all.append(point); return }
            switch style {
            case .notch: all += [off(r, 0), off(r, r), off(0, r)]
            case .scoop: for n in 0...8 { let turn = Double(n) / 8 * Double.pi / 2; all.append(off(cos(turn) * r, sin(turn) * r)) }
            default: all += [off(r, 0), off(0, r)]
            }
        }
        corner(CGPoint(x: rect.minX, y: rect.minY), a, CGVector(dx: 0, dy: 1), CGVector(dx: 1, dy: 0))
        corner(CGPoint(x: rect.maxX, y: rect.minY), b, CGVector(dx: -1, dy: 0), CGVector(dx: 0, dy: 1))
        corner(CGPoint(x: rect.maxX, y: rect.maxY), c, CGVector(dx: 0, dy: -1), CGVector(dx: -1, dy: 0))
        corner(CGPoint(x: rect.minX, y: rect.maxY), d, CGVector(dx: 1, dy: 0), CGVector(dx: 0, dy: -1))
        return line(all)
    }
}
extension Trim {
    /// Whether the outline is anything but plain round corners.
    var cuts: Bool { corner != nil || (shape ?? .none) != .none || topLeft != nil || topRight != nil || bottomLeft != nil || bottomRight != nil }
    /// Room at the sides, so a leaning outline does not cut through words.
    func room(_ size: CGSize) -> (left: Double, right: Double) {
        let k = Cut.lean(size) * 0.7
        return switch shape ?? .none {
        case .slant, .slantBack, .tab, .bowl, .hexagon, .chevron: (k, k)
        case .arrow: (0, k)
        case .arrowBack: (k, 0)
        default: (0, 0)
        }
    }
    func outline(_ radius: Double) -> AnyShape { cuts ? AnyShape(Cut(trim: self, radius: radius)) : AnyShape(.rect(cornerRadius: max(0, radius))) }
}

// MARK: - Borders

/// A border of one colour, or a gradient that can travel around its widget.
struct Rim: View {
    let shape: AnyShape
    let color: RGBA
    let color2: RGBA?
    let width: Double
    /// Seconds for one round. Zero stands still.
    let spin: Double
    var dash: [CGFloat] = []
    var cap = CGLineCap.butt
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let pen = StrokeStyle(lineWidth: max(0, width), lineCap: cap, lineJoin: .round, dash: dash)
        if let color2 {
            let moves = spin > 0.2 && !still
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !moves)) { context in
                let turn = moves ? context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: spin) / spin * 360 : 45
                shape.stroke(AngularGradient(colors: [color.color, color2.color, color.color], center: .center, angle: .degrees(turn)), style: pen)
            }
            .allowsHitTesting(false)
        } else {
            shape.stroke(color.color, style: pen).allowsHitTesting(false)
        }
    }
}

/// The border in the style the user picked, on the sides they picked.
struct Edging: View {
    let shape: AnyShape
    let trim: Trim
    let color: RGBA
    let color2: RGBA?
    let width: Double
    let spin: Double

    var body: some View {
        let sides = trim.sides ?? .all
        if sides == .all { line } else { line.mask { Strips(sides: sides, reach: width + 1).fill(.black) } }
    }
    private func rim(_ width: Double, dash: [CGFloat] = [], cap: CGLineCap = .butt) -> Rim { Rim(shape: shape, color: color, color2: color2, width: width, spin: spin, dash: dash, cap: cap) }
    private func carved(_ first: RGBA, _ second: RGBA, _ width: Double) -> some View {
        ZStack {
            shape.stroke(first.color, lineWidth: width).mask { Half(top: true).fill(.black) }
            shape.stroke(second.color, lineWidth: width).mask { Half(top: false).fill(.black) }
        }
        .allowsHitTesting(false)
    }
    @ViewBuilder private var line: some View {
        let light = color.mixed(RGBA(0xffffff), 0.45), dark = color.mixed(RGBA(0x000000), 0.5)
        switch trim.line ?? .solid {
        case .solid: rim(width)
        case .dashed: rim(width, dash: [width * 4, width * 3])
        case .dotted: rim(width, dash: [0.01, max(2, width * 2.2)], cap: .round)
        case .double:
            ZStack {
                rim(max(0.5, width / 3))
                rim(max(0.5, width / 3)).padding(max(1.5, width))
            }
        case .brackets: rim(width).mask { Brackets().fill(.black) }
        case .neon:
            ZStack {
                rim(width * 2.5).blur(radius: width * 3)
                rim(width).blur(radius: 0.6)
                shape.stroke(Color.white.opacity(0.85), lineWidth: max(0.5, width * 0.35))
            }
            .allowsHitTesting(false)
        case .inset: carved(dark, light, width)
        case .outset: carved(light, dark, width)
        case .groove:
            ZStack {
                carved(dark, light, width)
                carved(light, dark, width / 2).padding(width / 2)
            }
        case .ridge:
            ZStack {
                carved(light, dark, width)
                carved(dark, light, width / 2).padding(width / 2)
            }
        }
    }

    private struct Strips: Shape {
        let sides: Sides
        let reach: Double
        func path(in rect: CGRect) -> Path {
            var path = Path()
            let out = rect.insetBy(dx: -reach, dy: -reach), thick = reach * 2
            if [.top, .topBottom].contains(sides) { path.addRect(CGRect(x: out.minX, y: out.minY, width: out.width, height: thick)) }
            if [.bottom, .topBottom].contains(sides) { path.addRect(CGRect(x: out.minX, y: out.maxY - thick, width: out.width, height: thick)) }
            if [.left, .leftRight].contains(sides) { path.addRect(CGRect(x: out.minX, y: out.minY, width: thick, height: out.height)) }
            if [.right, .leftRight].contains(sides) { path.addRect(CGRect(x: out.maxX - thick, y: out.minY, width: thick, height: out.height)) }
            return path
        }
    }
    private struct Brackets: Shape {
        func path(in rect: CGRect) -> Path {
            let size = min(rect.width, rect.height) * 0.28 + 12
            var path = Path()
            for x in [rect.minX - 12, rect.maxX + 12 - size] { for y in [rect.minY - 12, rect.maxY + 12 - size] { path.addRect(CGRect(x: x, y: y, width: size, height: size)) } }
            return path
        }
    }
    /// The half of the frame that light from the top left falls on, or the other.
    private struct Half: Shape {
        let top: Bool
        func path(in rect: CGRect) -> Path {
            let r = rect.insetBy(dx: -20, dy: -20), k = min(r.width, r.height) / 2
            var path = Path()
            if top { path.addLines([CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX - k, y: r.minY + k), CGPoint(x: r.minX + k, y: r.maxY - k), CGPoint(x: r.minX, y: r.maxY)]) }
            else { path.addLines([CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.minX + k, y: r.maxY - k), CGPoint(x: r.maxX - k, y: r.minY + k), CGPoint(x: r.maxX, y: r.minY)]) }
            path.closeSubpath()
            return path
        }
    }
}

// MARK: - Patterns

struct PatternView: View {
    let pattern: Pattern
    let color: RGBA
    let size: Double
    var angle = 0.0

    var body: some View {
        Canvas(rendersAsynchronously: true) { context, area in
            let step = CGFloat(min(400, max(4, size))), ink = GraphicsContext.Shading.color(color.color)
            // Larger than the area, so a turned pattern still covers it.
            let reach = hypot(area.width, area.height) / 2 + step
            context.translateBy(x: area.width / 2, y: area.height / 2)
            context.rotate(by: .degrees(angle))
            let many = min(160, Int(reach / step) + 1)
            let thin = max(0.75, step / 14)
            var filled = Path(), drawn = Path()
            switch pattern {
            case .none: return
            case .noise:
                var dice = Scenery.Dice(7)
                for _ in 0..<min(7000, Int(area.width * area.height / 30)) {
                    let x = CGFloat(dice.from(-0.5, 0.5)) * area.width, y = CGFloat(dice.from(-0.5, 0.5)) * area.height
                    filled.addRect(CGRect(x: x, y: y, width: 1, height: 1))
                }
            default:
                for row in -many...many {
                    let y = CGFloat(row) * step
                    switch pattern {
                    case .lines:
                        drawn.move(to: CGPoint(x: -reach, y: y))
                        drawn.addLine(to: CGPoint(x: reach, y: y))
                        continue
                    case .stripes:
                        filled.addRect(CGRect(x: -reach, y: y, width: reach * 2, height: step / 2))
                        continue
                    case .grid:
                        drawn.move(to: CGPoint(x: -reach, y: y))
                        drawn.addLine(to: CGPoint(x: reach, y: y))
                        drawn.move(to: CGPoint(x: y, y: -reach))
                        drawn.addLine(to: CGPoint(x: y, y: reach))
                        continue
                    case .zigzag, .waves:
                        for column in -many...many {
                            let x = CGFloat(column) * step
                            if column == -many { drawn.move(to: CGPoint(x: x, y: y)) }
                            if pattern == .zigzag {
                                drawn.addLine(to: CGPoint(x: x + step / 2, y: y - step / 2))
                                drawn.addLine(to: CGPoint(x: x + step, y: y))
                            } else {
                                drawn.addQuadCurve(to: CGPoint(x: x + step / 2, y: y), control: CGPoint(x: x + step / 4, y: y - step / 2))
                                drawn.addQuadCurve(to: CGPoint(x: x + step, y: y), control: CGPoint(x: x + step * 3 / 4, y: y + step / 2))
                            }
                        }
                        continue
                    default: break
                    }
                    let shifted = row % 2 == 0 ? CGFloat(0) : step / 2
                    for column in -many...many {
                        let x = CGFloat(column) * step
                        switch pattern {
                        case .dots: filled.addEllipse(in: CGRect(x: x - step / 10, y: y - step / 10, width: step / 5, height: step / 5))
                        case .checker: if (row + column) % 2 == 0 { filled.addRect(CGRect(x: x, y: y, width: step, height: step)) }
                        case .crosses:
                            filled.addRect(CGRect(x: x - step / 6, y: y - thin / 2, width: step / 3, height: thin))
                            filled.addRect(CGRect(x: x - thin / 2, y: y - step / 6, width: thin, height: step / 3))
                        case .scales: drawn.addEllipse(in: CGRect(x: x + shifted, y: y, width: step, height: step))
                        case .bricks: drawn.addRect(CGRect(x: x * 2 + shifted * 2, y: y, width: step * 2, height: step))
                        case .triangles:
                            filled.addLines([CGPoint(x: x + shifted, y: y + step), CGPoint(x: x + shifted + step / 2, y: y), CGPoint(x: x + shifted + step, y: y + step)])
                            filled.closeSubpath()
                        case .tiles:
                            drawn.addRect(CGRect(x: x, y: y, width: step, height: step))
                            filled.addLines([CGPoint(x: x, y: y - step / 5), CGPoint(x: x + step / 5, y: y), CGPoint(x: x, y: y + step / 5), CGPoint(x: x - step / 5, y: y)])
                            filled.closeSubpath()
                        default: break
                        }
                    }
                }
            }
            context.fill(filled, with: ink)
            context.stroke(drawn, with: ink, lineWidth: pattern == .zigzag || pattern == .waves ? thin * 2 : thin)
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

// MARK: - A whole frame

/// Everything around and behind a widget, a button or a part of the app.
struct Dressed: ViewModifier {
    let shape: AnyShape
    let trim: Trim
    let material: Finish
    let tint: Color
    var border: RGBA?
    var border2: RGBA?
    var borderWidth = 1.5
    var borderSpin = 0.0
    var shadow: RGBA?
    var shadowSize = 16.0
    /// Whether the content is cut off at the frame, or at something larger.
    var clip: AnyShape?
    var interactive = false

    func body(content: Content) -> some View {
        content
            .background { paint }
            .modifier(Clipped(shape: clip))
            .modifier(Backing(material: trim.fill2 != nil && material == .solid ? .none : material, tint: tint, shape: shape, interactive: interactive))
            .overlay { edges }
            .modifier(Shadows(shape: shape, trim: trim, shadow: shadow, size: shadowSize))
            .modifier(Tinted(trim: trim))
            .modifier(Bent(trim: trim))
    }
    @ViewBuilder private var paint: some View {
        if let second = trim.fill2 {
            let turn = (trim.fillAngle ?? 90) * Double.pi / 180, x = cos(turn) / 2, y = sin(turn) / 2
            shape.fill(LinearGradient(colors: [tint, second.color], startPoint: UnitPoint(x: 0.5 - x, y: 0.5 - y), endPoint: UnitPoint(x: 0.5 + x, y: 0.5 + y)))
        }
        if let pattern = trim.pattern, pattern != .none {
            PatternView(pattern: pattern, color: trim.patternColor ?? RGBA(0xffffff, 0.12), size: trim.patternSize ?? 16).clipShape(shape)
        }
    }
    @ViewBuilder private var edges: some View {
        let half: Double = border == nil ? 0 : borderWidth / 2
        ZStack {
            if let dark = trim.shadowIn {
                let size = max(1, trim.shadowInSize ?? 12)
                shape.stroke(dark.color, lineWidth: size).blur(radius: size / 2).clipShape(shape)
            }
            if let border { Edging(shape: shape, trim: trim, color: border, color2: border2, width: borderWidth, spin: borderSpin) }
            if let outer = trim.outer {
                let width = trim.outerWidth ?? 1.5
                let away: Double = (trim.outerGap ?? 4) + width / 2 + half
                shape.stroke(outer.color, lineWidth: width).padding(-away)
            }
            if let inner = trim.inner {
                let width = trim.innerWidth ?? 1
                let away: Double = 4 + width / 2 + half
                shape.stroke(inner.color, lineWidth: width).padding(away)
            }
        }
        .allowsHitTesting(false)
    }

    private struct Clipped: ViewModifier {
        let shape: AnyShape?
        func body(content: Content) -> some View { if let shape { content.clipShape(shape) } else { content } }
    }
    private struct Shadows: ViewModifier {
        let shape: AnyShape
        let trim: Trim
        let shadow: RGBA?
        let size: Double
        func body(content: Content) -> some View {
            let sharp = trim.shadowSharp ?? false, soft = shadow != nil && !sharp
            let x: Double = trim.shadowX ?? 0, y: Double = trim.shadowY ?? 0
            let blur: Double = soft ? min(100, max(0, size)) : 0, color: Color = soft ? shadow?.color ?? .clear : .clear
            let light: Color = trim.glow?.color ?? .clear, far: Double = trim.glow == nil ? 0 : min(100, max(0, trim.glowSize ?? 14))
            content
                .background { if sharp, let shadow { shape.fill(shadow.color).offset(x: x, y: y) } }
                .shadow(color: color, radius: blur, x: soft ? x : 0, y: soft ? y : 0)
                .shadow(color: light, radius: far)
        }
    }
    private struct Bent: ViewModifier {
        let trim: Trim
        func body(content: Content) -> some View {
            if trim.moveX == nil, trim.moveY == nil, trim.tiltX == nil, trim.tiltY == nil, trim.skew == nil { content } else {
                content
                    .modifier(Lean(degrees: trim.skew ?? 0))
                    .rotation3DEffect(.degrees(trim.tiltX ?? 0), axis: (x: 1, y: 0, z: 0))
                    .rotation3DEffect(.degrees(trim.tiltY ?? 0), axis: (x: 0, y: 1, z: 0))
                    .offset(x: trim.moveX ?? 0, y: trim.moveY ?? 0)
            }
        }
    }
    private struct Lean: GeometryEffect {
        var degrees: Double
        func effectValue(size: CGSize) -> ProjectionTransform {
            let slope = tan(-min(80, max(-80, degrees)) * Double.pi / 180)
            return ProjectionTransform(CGAffineTransform(a: 1, b: 0, c: slope, d: 1, tx: -slope * Double(size.height) / 2, ty: 0))
        }
    }
}

/// The colour changes a frame asks for. Left out when there are none, because they flatten glass.
struct Tinted: ViewModifier {
    let trim: Trim
    func body(content: Content) -> some View {
        if trim.bright == nil, trim.contrast == nil, trim.colorful == nil, trim.hue == nil, trim.sepia == nil, trim.blur == nil, trim.blend == nil { content } else {
            content.modifier(Filters(bright: trim.bright ?? 1, contrast: trim.contrast ?? 1, colorful: trim.colorful ?? 1, hue: trim.hue ?? 0, sepia: trim.sepia ?? 0))
                .blur(radius: max(0, trim.blur ?? 0)).blendMode((trim.blend ?? .normal).mode)
        }
    }
}
struct Filters: ViewModifier {
    let bright: Double, contrast: Double, colorful: Double, hue: Double, sepia: Double
    var invert = false
    func body(content: Content) -> some View {
        let old = min(1, max(0, sepia))
        let paper = RGBA(1, 1 - 0.08 * old, 1 - 0.32 * old)
        content.saturation(max(0, colorful) * (1 - old)).colorMultiply(paper.color)
            .hueRotation(.degrees(hue)).contrast(max(0, contrast)).brightness(min(1, max(-1, bright - 1)))
            .modifier(Inverted(on: invert))
    }
    private struct Inverted: ViewModifier {
        let on: Bool
        func body(content: Content) -> some View { if on { content.colorInvert() } else { content } }
    }
}
extension Mix {
    var mode: BlendMode {
        switch self {
        case .normal: .normal
        case .multiply: .multiply
        case .screen: .screen
        case .overlay: .overlay
        case .dodge: .colorDodge
        case .difference: .difference
        case .hue: .hue
        case .luminosity: .luminosity
        }
    }
}

/// A part of the app that can have a frame of its own. Without one it stays as it was.
struct Boxed: ViewModifier {
    let box: Surface
    var padding = 8.0
    var radius = 14.0
    @Environment(\.style) private var style
    func body(content: Content) -> some View {
        if box.isPlain { content } else {
            let finish = box.finish ?? (box.fill != nil || box.trim.fill2 != nil ? .solid : .none)
            content.padding(max(0, box.padding ?? padding))
                .modifier(Dressed(shape: box.trim.outline(box.corners ?? radius), trim: box.trim, material: finish, tint: box.fill?.color ?? (finish == .solid ? .clear : style.glass),
                                  border: box.border, borderWidth: box.borderWidth, shadow: box.shadow, shadowSize: box.shadowSize))
                .opacity(box.solid)
        }
    }
}

/// The title bar of a widget, or its name in the border.
struct HeadBar: View {
    let head: Head
    let title: String
    @Environment(\.style) private var style

    var body: some View {
        let size = head.size ?? 13, buttons = head.buttons ?? .none
        let words = Text(title).font(Fonts.make(head.font ?? style.titleFont, size, 0.23)).foregroundStyle(head.text?.color ?? style.text).lineLimit(1)
        if head.kind == .name { words.padding(.horizontal, 8) } else {
            let align = head.align ?? .center
            ZStack {
                words.frame(maxWidth: .infinity, alignment: align == .leading ? .leading : align == .center ? .center : .trailing)
                    .padding(.horizontal, buttons == .none ? 0 : align == .center || (align == .trailing) == (head.buttonsRight ?? false) ? 58 : 0)
                if buttons != .none { decoration(buttons).frame(maxWidth: .infinity, alignment: head.buttonsRight ?? false ? .trailing : .leading) }
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity).frame(height: max(8, head.height ?? 30))
            .background { if let fill = head.fill { LinearGradient(colors: [fill.color, (head.fill2 ?? fill).color], startPoint: .leading, endPoint: .trailing) } }
            .overlay(alignment: head.below ?? false ? .top : .bottom) { if let line = head.line { Rectangle().fill(line.color).frame(height: max(0.5, head.lineWidth ?? 1)) } }
        }
    }
    private func decoration(_ kind: Head.Buttons) -> some View {
        let colors = [head.color1 ?? RGBA(0xff5f57), head.color2 ?? RGBA(0xfebc2e), head.color3 ?? RGBA(0x28c840)]
        let signs = ["xmark", "minus", "square"]
        return HStack(spacing: 7) {
            if kind == .line { Capsule().fill((head.color1 ?? RGBA(0xffffff, 0.4)).color).frame(width: 32, height: 4) } else {
                ForEach(0..<3, id: \.self) { n in
                    switch kind {
                    case .dots: Circle().fill(colors[n].color).frame(width: 11, height: 11)
                    case .squares: Rectangle().fill(colors[n].color).frame(width: 10, height: 10)
                    default: Image(systemName: signs[n]).font(.system(size: 10, weight: .bold)).foregroundStyle(([head.color1, head.color2, head.color3][n])?.color ?? style.text)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}
