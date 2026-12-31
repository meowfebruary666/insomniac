import SwiftUI

/// What falls through the screen: snow, rain, petals or the user's own emoji.
struct Falling: View {
    let effects: Effects
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let rains = effects.falls != .nothing || effects.snow > 0 || effects.rain > 0
        if rains, !still {
            TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                let time = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 36000)
                Canvas { context, size in draw(&context, size, time) }
            }
            .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    /// Everything's place follows from its number and the time, so nothing has to be remembered.
    private func draw(_ context: inout GraphicsContext, _ size: CGSize, _ time: Double) {
        let w = Double(size.width), h = Double(size.height)
        func rough(_ n: Int, _ salt: Double) -> Double { abs(sin(Double(n) * 12.9898 + salt * 78.233) * 43758.5453).truncatingRemainder(dividingBy: 1) }
        func wrap(_ value: Double, _ length: Double) -> Double { let rest = value.truncatingRemainder(dividingBy: length); return rest < 0 ? rest + length : rest }
        let wind = effects.fallsWind
        if effects.rain > 0 {
            var drops = Path()
            for n in 0..<Int(min(1, effects.rain) * 170) {
                let speed = 620 + rough(n, 1) * 420, long = 12 + rough(n, 2) * 16
                let y = wrap(rough(n, 3) * (h + 60) + time * speed, h + 60) - 30
                let x = wrap(rough(n, 4) * w + y * wind * 0.25, w)
                drops.move(to: CGPoint(x: x, y: y))
                drops.addLine(to: CGPoint(x: x + wind * long * 0.25, y: y + long))
            }
            context.stroke(drops, with: .color(effects.weatherColor.faint(0.4).color), lineWidth: 1)
        }
        if effects.snow > 0 {
            for n in 0..<Int(min(1, effects.snow) * 150) {
                let far = rough(n, 5), r = 1 + far * 2.6
                let y = wrap(rough(n, 6) * (h + 20) + time * (24 + far * 46), h + 20) - 10
                let x = wrap(rough(n, 7) * w + sin(time * (0.4 + far * 0.6) + Double(n)) * 18 + time * wind * 20 * (0.4 + far), w)
                context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(effects.weatherColor.faint(0.35 + far * 0.6).color))
            }
        }
        guard effects.falls != .nothing else { return }
        let big = max(2, effects.fallsSize), quick = effects.fallsSpeed, color = effects.fallsColor
        let up = [.embers, .bubbles].contains(effects.falls), roams = [.fireflies, .dust].contains(effects.falls)
        let letters = Array(effects.fallsText.isEmpty ? "🍂" : effects.fallsText).map(String.init)
        for n in 0..<Int(min(300, max(1, effects.fallsMany))) {
            let far = 0.55 + rough(n, 8) * 0.75, r = big * far, phase = rough(n, 9) * 6.283
            let edge = big * 3, tall = h + edge * 2
            var x = rough(n, 10) * w, y = rough(n, 11) * tall
            if roams {
                x += sin(time * 0.35 * quick * far + phase) * 60 + time * wind * 8
                y += cos(time * 0.28 * quick * far + phase * 2) * 50
            } else {
                y += (up ? -1 : 1) * time * 58 * quick * far
                x += sin(time * far + phase) * 16 + time * wind * 44 * far
            }
            let point = CGPoint(x: wrap(x, w + edge) - edge / 2, y: wrap(y, tall) - edge)
            var one = context
            one.translateBy(x: point.x, y: point.y)
            let turn = Angle(radians: phase + time * 1.1 * far * quick), flat = 0.4 + 0.6 * abs(sin(time * far + phase))
            func oval(_ wide: Double, _ high: Double) -> Path { Path(ellipseIn: CGRect(x: -wide / 2, y: -high / 2, width: wide, height: high)) }
            switch effects.falls {
            case .petals:
                one.rotate(by: turn)
                one.scaleBy(x: 1, y: flat)
                one.fill(oval(r, r * 0.6), with: .color(color.faint(0.85).color))
            case .leaves:
                one.rotate(by: turn)
                one.scaleBy(x: 1, y: flat)
                var leaf = Path()
                leaf.move(to: CGPoint(x: -r / 2, y: 0))
                leaf.addQuadCurve(to: CGPoint(x: r / 2, y: 0), control: CGPoint(x: 0, y: -r * 0.55))
                leaf.addQuadCurve(to: CGPoint(x: -r / 2, y: 0), control: CGPoint(x: 0, y: r * 0.55))
                one.fill(leaf, with: .color(color.faint(0.9).color))
            case .confetti:
                one.rotate(by: turn)
                one.scaleBy(x: 1, y: flat)
                one.fill(Path(CGRect(x: -r / 4, y: -r / 2, width: r / 2, height: r)), with: .color(Color(hue: rough(n, 12), saturation: 0.7, brightness: 1)))
            case .bubbles: one.stroke(oval(r, r), with: .color(color.faint(0.7).color), lineWidth: 1.2)
            case .embers, .fireflies:
                let light = 0.25 + 0.75 * abs(sin(time * far * 1.4 + phase))
                one.fill(oval(r, r), with: .color(color.faint(light * 0.22).color))
                one.fill(oval(r * 0.36, r * 0.36), with: .color(color.faint(light).color))
            case .dust: one.fill(oval(r * 0.2, r * 0.2), with: .color(color.faint(0.5).color))
            case .own:
                one.rotate(by: Angle(radians: sin(time * far + phase) * 0.6))
                one.draw(Text(letters[n % letters.count]).font(.system(size: r * 1.3)).foregroundStyle(color.color), at: .zero)
            case .nothing: break
            }
        }
    }
}

/// Old screens, over everything but the video.
struct Glassware: View {
    let effects: Effects
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ZStack {
            if effects.duo > 0 {
                // First without any colour, then the light one over what is light and the dark one over what is dark.
                let part = min(1, effects.duo)
                Color.gray.opacity(part).blendMode(.saturation)
                effects.duoLight.color.opacity(part).blendMode(.multiply)
                effects.duoDark.color.opacity(part).blendMode(.screen)
            }
            if effects.warm > 0 { Color(red: 1, green: 0.55, blue: 0.16).opacity(min(1, effects.warm) * 0.34).blendMode(.multiply) }
            if effects.scanlines > 0 {
                Canvas { context, size in
                    let step = CGFloat(max(2, effects.scanSize))
                    var lines = Path()
                    for y in stride(from: 0, to: size.height, by: step) { lines.addRect(CGRect(x: 0, y: y, width: size.width, height: step / 2)) }
                    context.fill(lines, with: .color(.black.opacity(min(1, effects.scanlines) * 0.5)))
                }
            }
            if effects.grain > 0 {
                TimelineView(.animation(minimumInterval: 1 / 12, paused: still)) { context in
                    let step = Int(context.date.timeIntervalSinceReferenceDate * 12) % 7
                    PatternView(pattern: .noise, color: RGBA(1, 1, 1, min(1, effects.grain) * 0.55), size: 8)
                        .scaleEffect(x: step % 2 == 0 ? 1.2 : -1.2, y: step % 3 == 0 ? 1.2 : -1.2).offset(x: Double(step) * 5 - 15, y: Double(step * 3 % 7) * 6 - 18)
                }
                .blendMode(.overlay)
            }
            if effects.vignette > 0 {
                GeometryReader { area in
                    let far = hypot(area.size.width, area.size.height) / 2
                    RadialGradient(colors: [.clear, .black.opacity(min(1, effects.vignette) * 0.9)], center: .center, startRadius: far * 0.42, endRadius: far * 1.02)
                }
            }
            if effects.flicker > 0, !still {
                // Slow and never bright, so it cannot flash.
                TimelineView(.animation(minimumInterval: 1 / 10)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000)
                    Color.black.opacity(min(1, effects.flicker) * 0.3 * max(0, sin(t * 1.7) * sin(t * 2.9) * sin(t * 0.6)))
                }
            }
        }
        .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Changes every colour on the screen. Not used on the video.
struct Screened: ViewModifier {
    let effects: Effects
    func body(content: Content) -> some View {
        if effects.filters { content.modifier(Filters(bright: effects.bright, contrast: effects.contrast, colorful: effects.colorful, hue: effects.hue, sepia: effects.sepia, invert: effects.invert)) } else { content }
    }
}
