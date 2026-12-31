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
    /// What is said for all text, buttons and progress bars of this sort of widget.
    var words = TextLook()
    var keys = ButtonLook()
    /// Never stands still, so nothing can sit on it.
    var restless = false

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

@MainActor
enum Fonts {
    static let designs = ["system", "rounded", "serif", "mono", "iosevka"]
    static let families = UIFont.familyNames.sorted()
    private static let known = Set(families)

    static func label(_ name: String) -> String {
        name.hasPrefix("file:") ? (Files.family(ofFont: String(name.dropFirst(5))) ?? "my font") : name
    }
    /// The terminal's font, for everything else. Its letters come in three files, which stand in for each other.
    private static let iosevka: UIFontDescriptor? = {
        let parts = ["iosevka-latin", "iosevka-cyrillic", "iosevka-extra"].compactMap { name -> UIFontDescriptor? in
            guard let url = Bundle.main.url(forResource: name, withExtension: "woff2"), let data = try? Data(contentsOf: url),
                  let found = CTFontManagerCreateFontDescriptorFromData(data as CFData) else { return nil }
            return found as UIFontDescriptor
        }
        return parts.first?.addingAttributes([.cascadeList: Array(parts.dropFirst())])
    }()
    /// `weight` runs from -0.8 (thin) to 0.62 (black), 0 is regular.
    static func make(_ name: String, _ size: Double, _ weight: Double) -> Font {
        let weight = UIFont.Weight(min(0.62, max(-0.8, weight)))
        let plain = UIFont.systemFont(ofSize: size, weight: weight)
        let design: UIFontDescriptor.SystemDesign? = switch name {
        case "system": .default
        case "rounded": .rounded
        case "serif": .serif
        case "mono", "monospaced": .monospaced
        default: nil
        }
        if let design { return Font(plain.fontDescriptor.withDesign(design).map { UIFont(descriptor: $0, size: size) } ?? plain) }
        if name == "iosevka" { return iosevka.map { Font(UIFont(descriptor: $0, size: size)) } ?? make("mono", size, Double(weight.rawValue)) }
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
            .onChange(of: configuration.isPressed) { _, down in if down { Speaker.heard(.click) } }
            .scaleEffect(configuration.isPressed ? motion.press : 1)
            .animation(.spring(duration: 0.25, bounce: 0.4), value: configuration.isPressed)
    }
}

/// An SF Symbol when there is one by that name, otherwise the text or emoji itself.
struct Glyph: View {
    let name: String
    let size: Double
    var thick = 0.0
    var solid = false
    @Environment(\.symbols) private var symbols
    var body: some View {
        let name = symbols.shown(name), size = size * min(3, max(0.2, symbols.size)), solid = solid || symbols.filled
        let weight = Font.Weight.near(0.3 + thick + (symbols.thick - 2) * 0.35)
        if UIImage(systemName: name) != nil {
            Image(systemName: name).font(.system(size: size, weight: weight)).symbolVariant(solid ? .fill : .none).contentTransition(.symbolEffect(.replace))
        } else {
            Text(name).font(.system(size: size, weight: weight)).lineLimit(1).minimumScaleFactor(0.4)
        }
    }
}
extension Font.Weight {
    static func near(_ value: Double) -> Font.Weight {
        let all: [(Double, Font.Weight)] = [(-0.8, .ultraLight), (-0.6, .thin), (-0.4, .light), (0, .regular), (0.23, .medium), (0.3, .semibold), (0.4, .bold), (0.56, .heavy), (0.62, .black)]
        return all.min { abs($0.0 - value) < abs($1.0 - value) }?.1 ?? .regular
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
    /// How much of it has been sung.
    var sung: Double?
    @Environment(\.style) private var style
    @Environment(\.motion) private var motion
    @Environment(\.accessibilityReduceMotion) private var still
    /// How small it may get, as the view around it said.
    @Environment(\.minimumScaleFactor) private var least

    init(own: TextLook, text: String, size: Double = 15, weight: Double = 0, titled: Bool = false, color: Color? = nil, lines: Int? = 1, sung: Double? = nil) {
        (self.own, self.text, self.size, self.weight, self.titled, self.color, self.lines, self.sung) = (own, text, size, weight, titled, color, lines, sung)
    }
    init(widget: Widget, part: String, text: String, size: Double = 15, weight: Double = 0, titled: Bool = false, color: Color? = nil, lines: Int? = 1, sung: Double? = nil) {
        self.init(own: widget.options.texts[part] ?? TextLook(), text: text, size: size, weight: weight, titled: titled, color: color, lines: lines, sung: sung)
    }

    var body: some View {
        let look = own.over(style.words)
        if !look.hidden {
            let room = lines == 1 && look.long == .scroll && look.scroll > 0 && !still
            Group {
                if room { Marquee(speed: look.scroll) { painted(look, 1) } } else { painted(look, look.long == .wrap ? nil : lines) }
            }
            .modifier(Plate(look: look))
            .modifier(Moves(plays: look.animate.over(motion.forText)))
        }
    }
    private func said(_ look: TextLook) -> String {
        var shown = look.most > 0 && text.count > look.most ? String(text.prefix(look.most)) + "…" : text
        if !shown.isEmpty { shown = look.before + shown + look.after }
        return switch look.letters {
        case .normal: shown
        case .lowercase: shown.lowercased()
        case .uppercase: shown.uppercased()
        }
    }
    private func plain(_ look: TextLook) -> Text {
        let shown = said(look)
        var words = Text(shown)
        if let sung {
            var parts = AttributedString(shown)
            let end = parts.index(parts.startIndex, offsetByCharacters: Int((Double(shown.count) * min(1, max(0, sung))).rounded()))
            parts[parts.startIndex..<end].foregroundColor = style.accent.color
            words = Text(parts)
        }
        words = words.font(Fonts.make(look.font ?? (titled ? style.titleFont : style.bodyFont), size * style.scale * look.size, weight + style.bold + look.bold))
            .italic(look.italic).kerning(look.spacing)
        let ink = look.lineColor?.color
        switch look.line {
        case .none: return words.underline(look.underline)
        case .under: return words.underline(true, color: ink)
        case .dotted: return words.underline(true, pattern: .dot, color: ink)
        case .dashed: return words.underline(true, pattern: .dash, color: ink)
        case .through: return words.strikethrough(true, color: ink)
        }
    }
    @ViewBuilder private func painted(_ look: TextLook, _ lines: Int?) -> some View {
        let words = plain(look).lineLimit(lines).lineSpacing(max(0, look.tall)).minimumScaleFactor(look.long == .shrink ? 0.3 : least)
        let first = look.color?.color ?? color ?? style.text
        let dark: Color = look.shadow?.color ?? .clear, light: Color = look.glow?.color ?? .clear
        let soft: Double = look.shadow == nil ? 0 : max(0, look.shadowBlur), far: Double = look.glow == nil ? 0 : 8 * max(0, look.glowSize)
        let sideways: Double = look.shadow == nil ? 0 : look.shadowX, down: Double = look.shadow == nil ? 0 : look.shadowY
        let filled = Group {
            if let second = look.color2 {
                let moves = look.shine > 0.2 && !still
                TimelineView(.animation(minimumInterval: 1 / 30, paused: !moves)) { context in
                    let part = moves ? context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: look.shine) / look.shine : 0
                    let turn = look.angle * Double.pi / 180, x: Double = cos(turn), y: Double = sin(turn)
                    let from: Double = moves ? -part : 0.5, to: Double = moves ? 2 - part : 0.5
                    let start = moves ? UnitPoint(x: x * from, y: y * from) : UnitPoint(x: 0.5 - x / 2, y: 0.5 - y / 2)
                    let end = moves ? UnitPoint(x: x * to, y: y * to) : UnitPoint(x: 0.5 + x / 2, y: 0.5 + y / 2)
                    let colors: [Color] = moves ? [first, second.color, first, second.color, first] : [first, second.color]
                    // Twice as long as the words and the same at both ends, so it can go round without a jump.
                    words.foregroundStyle(LinearGradient(colors: colors, startPoint: start, endPoint: end))
                }
            } else { words.foregroundStyle(first) }
        }
        Group {
            if let outline = look.outline ?? (look.hollow ? RGBA(first) : nil) {
                let w = max(0.3, look.outlineWidth)
                ZStack {
                    words.foregroundStyle(outline.color)
                        .shadow(color: outline.color, radius: 0.3, x: w).shadow(color: outline.color, radius: 0.3, x: -w)
                        .shadow(color: outline.color, radius: 0.3, y: w).shadow(color: outline.color, radius: 0.3, y: -w)
                        .accessibilityHidden(true)
                    if look.hollow { words.blendMode(.destinationOut) } else { filled }
                }
                .compositingGroup()
            } else { filled }
        }
        .shadow(color: dark, radius: soft, x: sideways, y: down)
        .shadow(color: light, radius: far)
    }

    /// The colour behind the words, and how the whole thing sits.
    private struct Plate: ViewModifier {
        let look: TextLook
        func body(content: Content) -> some View {
            if look.fill == nil, look.solid == 1, look.wide == 1, look.turn == 0 { content } else {
                content
                    .padding(.horizontal, look.fill == nil ? 0 : look.fillSpace).padding(.vertical, look.fill == nil ? 0 : look.fillSpace / 2)
                    .background { if let fill = look.fill { RoundedRectangle(cornerRadius: max(0, look.fillCorners)).fill(fill.color) } }
                    .scaleEffect(x: max(0.05, look.wide)).rotationEffect(.degrees(look.turn)).opacity(look.solid)
            }
        }
    }
}

/// Goes past when it is too long for its place.
struct Marquee<Inside: View>: View {
    let speed: Double
    @ViewBuilder let inside: () -> Inside
    @State private var length = 0.0
    var body: some View {
        inside().hidden().overlay {
            GeometryReader { room in
                let over = length > Double(room.size.width) + 1, gap = 36.0
                TimelineView(.animation(minimumInterval: 1 / 60, paused: !over)) { context in
                    let away = over ? (context.date.timeIntervalSinceReferenceDate * speed).truncatingRemainder(dividingBy: length + gap) : 0
                    HStack(spacing: gap) {
                        inside().fixedSize().onGeometryChange(for: Double.self) { Double($0.size.width) } action: { length = $0 }
                        if over { inside().fixedSize().accessibilityHidden(true) }
                    }
                    .offset(x: -away)
                }
            }
            .clipped()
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
    func radius(_ side: Double) -> Double { self == .circle ? side / 2 : self == .rounded ? side * 0.3 : 3 }
}

/// A button whose every part the user can change.
struct Key: View {
    let own: ButtonLook
    let symbol: String
    let label: String
    var active = false
    var primary = false
    var size = 44.0
    let action: () -> Void
    var hold: (() -> Void)?
    @Environment(\.style) private var style
    @Environment(\.motion) private var motion
    @State private var taps = 0

    var body: some View {
        let look = own.over(style.keys)
        if !look.hidden {
            Button {
                taps += 1
                action()
            } label: { Color.clear.frame(width: size * look.size * look.wide, height: size * look.size) }
            .buttonStyle(Face(look: look, symbol: symbol, active: active, primary: primary, side: size * look.size, style: style))
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in hold?() }, isEnabled: hold != nil)
            .modifier(Moves(plays: look.animate.over(motion.forButtons), taps: taps))
            .accessibilityLabel(label)
            .accessibilityAddTraits(active ? .isSelected : [])
        }
    }

    private struct Face: ButtonStyle {
        let look: ButtonLook
        let symbol: String
        let active: Bool
        let primary: Bool
        let side: Double
        let style: Style
        @Environment(\.motion) private var motion

        func makeBody(configuration: Configuration) -> some View {
            let down = configuration.isPressed
            let calm = active ? look.on : Feel(), feel = down ? look.pressed.over(calm) : calm
            let fill = feel.fill ?? look.fill
            let base = look.shape ?? style.buttonShape
            let own = look.trim.cuts || feel.corners != nil
            let shape: AnyShape = own ? look.trim.outline(feel.corners ?? base.radius(side)) : look.wide != 1 && base == .circle ? AnyShape(.capsule) : base.shape(side)
            let calmInk: Color = primary ? (fill ?? style.accent).ink.color : active ? style.accent.color : style.icon
            let ink: Color = (feel.text ?? look.color)?.color ?? calmInk
            let tint: Color = fill?.color ?? (primary ? style.accent.color : style.button)
            let size: Double = feel.size ?? (down ? motion.press : 1)
            let finish = look.finish ?? (primary && style.buttonMaterial == .none ? .solid : style.buttonMaterial)
            var trim = look.trim
            trim.glow = feel.glow ?? look.glow ?? trim.glow
            trim.glowSize = feel.glowSize ?? trim.glowSize
            return configuration.label
                .overlay {
                    HStack(spacing: side * 0.14) {
                        Glyph(name: symbol, size: side * 0.4 * look.symbolSize, thick: look.thick, solid: look.solidSymbol)
                        if !look.words.isEmpty { Text(look.words).font(Fonts.make(style.bodyFont, side * 0.3, 0.23)).lineLimit(1).minimumScaleFactor(0.4) }
                    }
                    .foregroundStyle(ink).padding(.horizontal, look.words.isEmpty ? 0 : side * 0.2)
                }
                .contentShape(shape)
                .modifier(Dressed(shape: shape, trim: trim, material: finish, tint: tint,
                                  border: feel.border ?? look.border, borderWidth: feel.borderWidth ?? look.borderWidth, shadow: look.shadow, shadowSize: look.shadowSize, interactive: true))
                .scaleEffect(size)
                .rotationEffect(.degrees(feel.turn ?? 0)).offset(y: -(feel.lift ?? 0)).opacity(feel.solid ?? 1)
                .onChange(of: down) { _, down in if down { Speaker.heard(.click) } }
                .animation(.spring(duration: 0.25, bounce: 0.4), value: down)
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
