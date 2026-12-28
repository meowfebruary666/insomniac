import SwiftUI

extension RGBA {
    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }
    init(_ color: Color) {
        var (r, g, b, a) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        func unit(_ v: CGFloat) -> Double { Double(min(1, max(0, v))) }
        self.init(unit(r), unit(g), unit(b), unit(a))
    }
}

/// The theme with one widget's own choices on top.
struct Style {
    var text = Color.white
    var accent = RGBA(0xf2b59a)
    var glass = Color.clear
    var material = Finish.regular
    var button = Color.white.opacity(0.12)
    var icon = Color.white
    var buttonMaterial = Finish.regular
    var buttonShape = ButtonShape.circle
    var titleFont = "rounded"
    var bodyFont = "system"
    var radius = 26.0
    var scale = 1.0
    var bold = 0.0

    init() {}
    init(_ theme: Theme, _ look: Look = Look(), cover: RGBA? = nil) {
        text = (look.text ?? theme.text).color
        accent = look.accent ?? (theme.accentFromCover ? cover : nil) ?? theme.accent
        glass = (look.glass ?? theme.glass).color
        material = look.material ?? theme.material
        button = (look.button ?? theme.button).color
        icon = (look.icon ?? look.text ?? theme.icon).color
        // Glass on top of glass turns muddy, so buttons on a glass widget are plain colour.
        buttonMaterial = [.regular, .clear].contains(material) && [.regular, .clear].contains(theme.buttonMaterial) ? .solid : theme.buttonMaterial
        buttonShape = theme.buttonShape
        titleFont = look.font ?? theme.titleFont
        bodyFont = look.font ?? theme.bodyFont
        radius = look.radius ?? theme.radius
        scale = look.scale
        bold = look.bold
    }

    var dim: Color { text.opacity(0.66) }
    @MainActor func title(_ size: Double, _ weight: Double = 0.3) -> Font { Fonts.make(titleFont, size * scale, weight + bold) }
    @MainActor func body(_ size: Double, _ weight: Double = 0) -> Font { Fonts.make(bodyFont, size * scale, weight + bold) }
}

extension EnvironmentValues {
    @Entry var style = Style()
    @Entry var motion = Motion()
}

extension Motion {
    /// Nil means things jump into place.
    var animation: Animation? {
        guard !UIAccessibility.isReduceMotionEnabled else { return nil }
        let length = 0.45 / min(10, max(0.1, speed))
        return switch curve {
        case .smooth: .smooth(duration: length)
        case .snappy: .snappy(duration: length * 0.7)
        case .bouncy: .bouncy(duration: length * 1.1, extraBounce: 0.15)
        case .even: .linear(duration: length * 0.7)
        case .still: nil
        }
    }
}

/// A border of one colour, or a gradient that can travel around its widget.
struct Rim: View {
    let shape: AnyShape
    let color: RGBA
    let color2: RGBA?
    let width: Double
    /// Seconds for one round. Zero stands still.
    let spin: Double
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        if let color2 {
            let moves = spin > 0.2 && !still
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !moves)) { context in
                let turn = moves ? context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: spin) / spin * 360 : 45
                shape.stroke(AngularGradient(colors: [color.color, color2.color, color.color], center: .center, angle: .degrees(turn)), lineWidth: width)
            }
            .allowsHitTesting(false)
        } else {
            shape.stroke(color.color, lineWidth: width).allowsHitTesting(false)
        }
    }
}

@MainActor
enum Fonts {
    static let designs = ["system", "rounded", "serif", "mono"]
    static let families = UIFont.familyNames.sorted()
    private static let known = Set(families)

    static func label(_ name: String) -> String {
        name.hasPrefix("file:") ? (Files.family(ofFont: String(name.dropFirst(5))) ?? "my font") : name
    }
    /// `weight` runs from -0.8 (thin) to 0.62 (black), 0 is regular.
    static func make(_ name: String, _ size: Double, _ weight: Double) -> Font {
        let weight = UIFont.Weight(min(0.62, max(-0.8, weight)))
        let plain = UIFont.systemFont(ofSize: size, weight: weight)
        let design: UIFontDescriptor.SystemDesign? = switch name {
        case "system": .default
        case "rounded": .rounded
        case "serif": .serif
        case "mono": .monospaced
        default: nil
        }
        if let design { return Font(plain.fontDescriptor.withDesign(design).map { UIFont(descriptor: $0, size: size) } ?? plain) }
        let family = label(name)
        guard known.contains(family) || name.hasPrefix("file:") else { return Font(plain) }
        let descriptor = UIFontDescriptor(fontAttributes: [.family: family, .traits: [UIFontDescriptor.TraitKey.weight: weight]])
        return Font(UIFont(descriptor: descriptor, size: size))
    }
}

/// Liquid Glass, plain colour or nothing behind a view.
struct Backing: ViewModifier {
    let material: Finish
    let tint: Color
    let shape: AnyShape
    var interactive = false

    func body(content: Content) -> some View {
        switch material {
        case .regular: content.glassEffect(.regular.tint(tint).interactive(interactive), in: shape)
        case .clear: content.glassEffect(.clear.tint(tint).interactive(interactive), in: shape)
        case .solid: content.background(tint, in: shape)
        case .none: content
        }
    }
}

struct Press: ButtonStyle {
    @Environment(\.motion) private var motion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? motion.press : 1)
            .animation(.spring(duration: 0.25, bounce: 0.4), value: configuration.isPressed)
    }
}

/// An SF Symbol when there is one by that name, otherwise the text or emoji itself.
struct Glyph: View {
    let name: String
    let size: Double
    var body: some View {
        if UIImage(systemName: name) != nil {
            Image(systemName: name).font(.system(size: size, weight: .semibold)).contentTransition(.symbolEffect(.replace))
        } else {
            Text(name).font(.system(size: size, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.4)
        }
    }
}

/// One piece of a widget's text, in the look the user gave it.
struct Words: View {
    let own: TextLook
    let text: String
    var size = 15.0
    var weight = 0.0
    var titled = false
    var color: Color?
    var lines: Int? = 1
    @Environment(\.style) private var style

    init(own: TextLook, text: String, size: Double = 15, weight: Double = 0, titled: Bool = false, color: Color? = nil, lines: Int? = 1) {
        (self.own, self.text, self.size, self.weight, self.titled, self.color, self.lines) = (own, text, size, weight, titled, color, lines)
    }
    init(widget: Widget, part: String, text: String, size: Double = 15, weight: Double = 0, titled: Bool = false, color: Color? = nil, lines: Int? = 1) {
        self.init(own: widget.options.texts[part] ?? TextLook(), text: text, size: size, weight: weight, titled: titled, color: color, lines: lines)
    }

    var body: some View {
        if !own.hidden {
            let shown = switch own.letters {
            case .normal: text
            case .lowercase: text.lowercased()
            case .uppercase: text.uppercased()
            }
            Text(shown)
                .font(Fonts.make(own.font ?? (titled ? style.titleFont : style.bodyFont), size * style.scale * own.size, weight + style.bold + own.bold))
                .italic(own.italic).underline(own.underline).kerning(own.spacing)
                .foregroundStyle(own.color?.color ?? color ?? style.text)
                .lineLimit(lines)
                .shadow(color: own.glow?.color ?? .clear, radius: own.glow == nil ? 0 : 8)
        }
    }
}

extension ButtonShape {
    func shape(_ side: Double) -> AnyShape {
        switch self {
        case .circle: AnyShape(.circle)
        case .rounded: AnyShape(.rect(cornerRadius: side * 0.3))
        case .square: AnyShape(.rect(cornerRadius: 3))
        }
    }
}

/// A button whose symbol, colours, shape, border and size the user can all change.
struct Key: View {
    let own: ButtonLook
    let symbol: String
    let label: String
    var active = false
    var primary = false
    var size = 44.0
    let action: () -> Void
    @Environment(\.style) private var style

    var body: some View {
        if !own.hidden {
            let side = size * own.size
            let shape = (own.shape ?? style.buttonShape).shape(side)
            let ink = own.color?.color ?? (primary ? (own.fill ?? style.accent).ink.color : active ? style.accent.color : style.icon)
            let finish = own.finish ?? (primary && style.buttonMaterial == .none ? .solid : style.buttonMaterial)
            Button(action: action) {
                Glyph(name: symbol, size: side * 0.4).foregroundStyle(ink).frame(width: side, height: side).contentShape(shape)
            }
            .buttonStyle(Press())
            .modifier(Backing(material: finish, tint: own.fill?.color ?? (primary ? style.accent.color : style.button), shape: shape, interactive: true))
            .overlay { if let border = own.border { shape.stroke(border.color, lineWidth: own.borderWidth).allowsHitTesting(false) } }
            .accessibilityLabel(label)
            .accessibilityAddTraits(active ? .isSelected : [])
        }
    }
}

extension Key {
    /// A widget's button. `face` picks the symbol for buttons that have two.
    init(_ widget: Widget, _ id: String, face: String? = nil, normal: String? = nil, active: Bool = false, primary: Bool = false, size: Double = 44, action: @escaping () -> Void) {
        let piece = widget.kind.pieces.first { $0.id == face ?? id }
        self.init(own: widget.options.buttons[id] ?? ButtonLook(),
                  symbol: widget.options.buttons[face ?? id]?.symbol ?? normal ?? piece?.symbol ?? "questionmark",
                  label: piece?.name ?? id, active: active, primary: primary, size: size, action: action)
    }
}
