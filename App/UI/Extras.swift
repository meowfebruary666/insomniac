import AVFoundation
import SwiftUI
import WebKit

// Widgets that come from the terminals and desktops people decorate.

// MARK: - Dancing bars

/// iPhones do not let an app listen to what a web player plays, so these make their own moves while music is on.
struct SoundBars: View {
    let options: Options
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let first = options.soundColor?.color ?? style.accent.color, second = options.soundColor2?.color ?? first
        let plays = music.playing && !still
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !plays)) { context in
            let time = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 36000) * max(0.05, options.soundSpeed)
            Canvas { canvas, size in draw(&canvas, size, plays ? time : nil, first, second) }
        }
        .accessibilityHidden(true).allowsHitTesting(false)
    }

    private func level(_ n: Int, _ many: Int, _ time: Double?) -> Double {
        let x = Double(n)
        guard let time else { return 0.08 + 0.05 * abs(sin(x * 0.9)) }
        let beat = pow(abs(sin(time * 3.1)), 4), low = 1 - x / Double(max(1, many)) * 0.55
        let dance = abs(sin(time * (2.1 + sin(x * 1.7) * 0.9) + x * 0.8)) * 0.55 + abs(sin(time * 5.3 + x * 2.4)) * 0.25
        return min(1, (0.08 + dance * low + beat * 0.3 * low) * max(0.05, options.soundHigh))
    }
    private func draw(_ canvas: inout GraphicsContext, _ size: CGSize, _ time: Double?, _ first: Color, _ second: Color) {
        let many = min(64, max(1, options.soundCount)), w = Double(size.width), h = Double(size.height)
        guard w > 1, h > 1 else { return }
        let step = w / Double(many), wide = max(1, step * (1 - min(0.95, max(0, options.soundGap))))
        var path = Path()
        func piece(_ rect: CGRect) { path.addRoundedRect(in: rect, cornerSize: CGSize(width: min(rect.width, rect.height) / 2 * min(1, max(0, options.soundRound)), height: min(rect.width, rect.height) / 2 * min(1, max(0, options.soundRound)))) }
        let paint = GraphicsContext.Shading.linearGradient(Gradient(colors: [second, first]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h))
        switch options.soundStyle {
        case .bars, .mirror:
            for n in 0..<many {
                let high = max(min(wide, h), level(n, many, time) * h), x = Double(n) * step + (step - wide) / 2
                piece(CGRect(x: x, y: options.soundStyle == .bars ? h - high : (h - high) / 2, width: wide, height: high))
            }
        case .blocks, .dots:
            let side = options.soundStyle == .dots ? wide : max(3, wide * 0.45), rows = max(1, Int(h / (side + 2)))
            for n in 0..<many {
                let x = Double(n) * step + (step - wide) / 2
                for row in 0..<max(1, Int((level(n, many, time) * Double(rows)).rounded())) {
                    let rect = CGRect(x: x, y: h - Double(row + 1) * (side + 2), width: wide, height: side)
                    if options.soundStyle == .dots { path.addEllipse(in: rect) } else { piece(rect) }
                }
            }
        case .wave:
            var points = (0..<many).map { n in CGPoint(x: Double(n) / Double(max(1, many - 1)) * w, y: h / 2 + (n % 2 == 0 ? -1 : 1) * level(n, many, time) * h * 0.46) }
            if points.count < 2 { points = [CGPoint(x: 0, y: h / 2), CGPoint(x: w, y: h / 2)] }
            path.move(to: points[0])
            for n in 1..<points.count {
                let (a, b) = (points[n - 1], points[n]), middle = (a.x + b.x) / 2
                path.addCurve(to: b, control1: CGPoint(x: middle, y: a.y), control2: CGPoint(x: middle, y: b.y))
            }
            canvas.stroke(path, with: paint, style: StrokeStyle(lineWidth: max(1.5, min(8, wide * 0.4)), lineCap: .round))
            return
        case .ring:
            let radius = min(w, h) / 2
            for n in 0..<many {
                let angle = Double(n) / Double(many) * 2 * Double.pi - Double.pi / 2, near = radius * 0.55, far = near + level(n, many, time) * radius * 0.43
                path.move(to: CGPoint(x: w / 2 + cos(angle) * near, y: h / 2 + sin(angle) * near))
                path.addLine(to: CGPoint(x: w / 2 + cos(angle) * far, y: h / 2 + sin(angle) * far))
            }
            let line = max(1, 2 * Double.pi * radius * 0.55 / Double(many) * (1 - min(0.95, max(0, options.soundGap))))
            canvas.stroke(path, with: paint, style: StrokeStyle(lineWidth: line, lineCap: options.soundRound > 0.5 ? .round : .butt))
            return
        }
        canvas.fill(path, with: paint)
    }
}

// MARK: - Gauges

struct GaugeWidget: View {
    let widget: Widget
    var body: some View {
        let o = widget.options
        GaugeView(of: o.gaugeOf, style: o.gauge, width: o.gaugeWidth, color: o.gaugeColor, color2: o.gaugeColor2, track: o.gaugeTrack, text: o.gaugeText, look: o.texts["text"] ?? TextLook())
            .padding(12 * widget.look.padding)
    }
}
struct GaugeView: View {
    let of: GaugeOf
    let style: GaugeStyle
    let width: Double
    let color: RGBA?
    let color2: RGBA?
    let track: RGBA?
    let text: String
    let look: TextLook
    @Environment(Music.self) private var music
    @Environment(\.style) private var looks

    var body: some View {
        TimelineView(.periodic(from: .now, by: 2)) { context in
            let part = min(1, max(0, value(context.date)))
            let said = Facts.fill(text, ["name": of == .light ? "light" : of.rawValue, "value": "\(Int((part * 100).rounded()))%"])
            GeometryReader { room in drawn(part, said, room.size).frame(width: room.size.width, height: room.size.height) }
                .animation(.smooth, value: part)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(of.name)
    }
    private func value(_ date: Date) -> Double {
        switch of {
        case .battery: return max(0, Double(UIDevice.current.batteryLevel))
        case .song: return music.duration > 0 ? music.time / music.duration : 0
        case .volume: return Double(AVAudioSession.sharedInstance().outputVolume)
        case .light: return Double(UIScreen.main.brightness)
        case .disk:
            let known = try? URL.homeDirectory.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
            guard let all = known?.volumeTotalCapacity, all > 0, let free = known?.volumeAvailableCapacityForImportantUsage else { return 0 }
            return 1 - Double(free) / Double(all)
        case .day, .week, .year: return Facts.gone(of, date)
        }
    }
    @ViewBuilder private func drawn(_ part: Double, _ said: String, _ size: CGSize) -> some View {
        let one = color?.color ?? looks.accent.color, two = color2?.color ?? one, empty = track?.color ?? looks.text.opacity(0.18)
        let side = Double(min(size.width, size.height)), line = max(1, min(width, side / 2))
        let paint = LinearGradient(colors: [one, two], startPoint: .leading, endPoint: .trailing)
        let words = Words(own: look, text: said, size: max(9, min(22, side * 0.15)), weight: 0.3, lines: nil).multilineTextAlignment(.center).minimumScaleFactor(0.35)
        switch style {
        case .ring, .arc:
            let whole = style == .ring ? 1.0 : 0.75, from = style == .ring ? -90.0 : 135.0
            ZStack {
                Circle().trim(from: 0, to: whole).stroke(empty, style: StrokeStyle(lineWidth: line, lineCap: .round)).rotationEffect(.degrees(from))
                Circle().trim(from: 0, to: whole * part).stroke(paint, style: StrokeStyle(lineWidth: line, lineCap: .round)).rotationEffect(.degrees(from))
                if side > 50 { words.padding(line * 1.6) }
            }
            .padding(line / 2)
        case .pie:
            ZStack {
                Circle().fill(empty)
                Slice(part: part).fill(paint)
            }
        case .line:
            VStack(spacing: 6) {
                if size.height > 34 { words }
                GeometryReader { room in
                    ZStack(alignment: .leading) {
                        Capsule().fill(empty)
                        Capsule().fill(paint).frame(width: max(line, Double(room.size.width) * part))
                    }
                }
                .frame(height: line)
            }
        case .column:
            VStack(spacing: 6) {
                GeometryReader { room in
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 6).fill(empty)
                        RoundedRectangle(cornerRadius: 6).fill(LinearGradient(colors: [one, two], startPoint: .bottom, endPoint: .top)).frame(height: max(4, Double(room.size.height) * part))
                    }
                }
                if size.height > 80 { words }
            }
        case .blocks:
            VStack(spacing: 6) {
                if size.height > 34 { words }
                HStack(spacing: 3) {
                    ForEach(0..<10, id: \.self) { n in RoundedRectangle(cornerRadius: 2).fill(Double(n) < (part * 10).rounded() ? AnyShapeStyle(n < 5 ? one : two) : AnyShapeStyle(empty)) }
                }
                .frame(height: max(6, min(line * 1.6, Double(size.height))))
            }
        case .number: words
        }
    }
    private struct Slice: Shape {
        var part: Double
        var animatableData: Double { get { part } set { part = newValue } }
        func path(in rect: CGRect) -> Path {
            var path = Path()
            let middle = CGPoint(x: rect.midX, y: rect.midY)
            path.move(to: middle)
            path.addArc(center: middle, radius: min(rect.width, rect.height) / 2, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * part), clockwise: false)
            path.closeSubpath()
            return path
        }
    }
}

// MARK: - Clocks

struct ClockFace: View {
    let widget: Widget
    let date: Date
    @Environment(\.style) private var style

    var body: some View {
        let o = widget.options, now = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        let hour = now.hour ?? 0, minute = now.minute ?? 0, second = now.second ?? 0
        let shown = o.day24 ? hour : (hour + 11) % 12 + 1
        GeometryReader { room in
            let side = Double(min(room.size.width, room.size.height))
            VStack(spacing: 4) {
                Group {
                    switch o.clockStyle {
                    case .hands: hands(hour, minute, second, o)
                    case .rings: rings(hour, minute, second, o)
                    case .binary: binary(shown, minute, second, o)
                    case .words: Words(widget: widget, part: "time", text: Facts.words(hour, minute), size: side * 0.24, weight: 0.4, titled: true, lines: nil).multilineTextAlignment(o.lines).minimumScaleFactor(0.4)
                    default:
                        VStack(alignment: o.side, spacing: -side * 0.08) {
                            Words(widget: widget, part: "time", text: String(format: "%02d", shown), size: side * 0.44, weight: 0.4, titled: true).monospacedDigit()
                            Words(widget: widget, part: "time", text: String(format: "%02d", minute), size: side * 0.44, weight: 0.4, titled: true, color: o.handColor?.color ?? style.accent.color).monospacedDigit()
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: [.hands, .rings, .binary].contains(o.clockStyle) ? .center : o.alignment)
                if o.date {
                    Words(widget: widget, part: "date", text: Facts.write(date, o.dateFormat, usual: date.formatted(.dateTime.weekday(.wide).day().month(.wide))), size: max(11, side * 0.1), color: style.dim).minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity, alignment: [.hands, .rings, .binary].contains(o.clockStyle) ? .center : o.alignment)
                }
            }
        }
        .padding(8 * widget.look.padding)
        .accessibilityElement(children: .ignore).accessibilityLabel(date.formatted(date: .omitted, time: .shortened))
    }
    private func hands(_ hour: Int, _ minute: Int, _ second: Int, _ o: Options) -> some View {
        let ink = o.handColor?.color ?? style.text, fast = o.secondColor?.color ?? style.accent.color, face = o.faceColor?.color
        return Canvas { canvas, size in
            let r = Double(min(size.width, size.height)) / 2 - 2, middle = CGPoint(x: size.width / 2, y: size.height / 2)
            guard r > 4 else { return }
            if let face { canvas.fill(Path(ellipseIn: CGRect(x: middle.x - r, y: middle.y - r, width: r * 2, height: r * 2)), with: .color(face)) }
            func line(_ turn: Double, _ from: Double, _ to: Double, _ width: Double, _ color: Color) {
                let angle = turn * 2 * Double.pi - Double.pi / 2
                var path = Path()
                path.move(to: CGPoint(x: middle.x + cos(angle) * r * from, y: middle.y + sin(angle) * r * from))
                path.addLine(to: CGPoint(x: middle.x + cos(angle) * r * to, y: middle.y + sin(angle) * r * to))
                canvas.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: max(0.5, width), lineCap: .round))
            }
            let marks = min(60, max(0, o.ticks)), wide = max(0.1, o.handWidth)
            for n in 0..<marks { line(Double(n) / Double(marks), n * 4 % marks == 0 ? 0.86 : 0.91, 0.96, r * 0.018, ink.opacity(0.6)) }
            line((Double(hour % 12) + Double(minute) / 60) / 12, -0.08, 0.5, r * 0.07 * wide, ink)
            line((Double(minute) + Double(second) / 60) / 60, -0.08, 0.76, r * 0.05 * wide, ink)
            if o.seconds { line(Double(second) / 60, -0.14, 0.84, r * 0.02 * wide, fast) }
            let dot = r * 0.05
            canvas.fill(Path(ellipseIn: CGRect(x: middle.x - dot, y: middle.y - dot, width: dot * 2, height: dot * 2)), with: .color(o.seconds ? fast : ink))
        }
    }
    private func rings(_ hour: Int, _ minute: Int, _ second: Int, _ o: Options) -> some View {
        let one = o.handColor?.color ?? style.accent.color, two = o.secondColor?.color ?? style.text, empty = o.faceColor?.color ?? style.text.opacity(0.14)
        var all: [(part: Double, color: Color)] = [(Double(hour % 12) / 12 + Double(minute) / 720, one), (Double(minute) / 60, one.opacity(0.75))]
        if o.seconds { all.append((Double(second) / 60, two)) }
        return GeometryReader { room in
            let side = Double(min(room.size.width, room.size.height)), line = side * 0.07 * max(0.2, o.handWidth)
            ZStack {
                ForEach(all.indices, id: \.self) { n in
                    let small = side - line - Double(n) * line * 2.6
                    ZStack {
                        Circle().stroke(empty, lineWidth: line)
                        Circle().trim(from: 0, to: all[n].part).stroke(all[n].color, style: StrokeStyle(lineWidth: line, lineCap: .round)).rotationEffect(.degrees(-90))
                    }
                    .frame(width: max(1, small), height: max(1, small))
                }
            }
            .frame(width: room.size.width, height: room.size.height)
        }
    }
    private func binary(_ hour: Int, _ minute: Int, _ second: Int, _ o: Options) -> some View {
        let numbers = o.seconds ? [hour, minute, second] : [hour, minute], digits = numbers.flatMap { [$0 / 10, $0 % 10] }
        let on = o.handColor?.color ?? style.accent.color, off = o.faceColor?.color ?? style.text.opacity(0.15)
        return Canvas { canvas, size in
            let step = min(Double(size.width) / Double(digits.count), Double(size.height) / 4), dot = step * 0.7
            let left = (Double(size.width) - step * Double(digits.count)) / 2, top = (Double(size.height) - step * 4) / 2
            for (x, digit) in digits.enumerated() {
                for bit in 0..<4 {
                    let rect = CGRect(x: left + Double(x) * step + step * 0.15, y: top + Double(3 - bit) * step + step * 0.15, width: dot, height: dot)
                    canvas.fill(Path(ellipseIn: rect), with: .color(digit >> bit & 1 == 1 ? on : off))
                }
            }
        }
    }
}

// MARK: - Calendar

struct CalendarWidget: View {
    let widget: Widget
    @Environment(\.style) private var style
    var body: some View {
        TimelineView(.everyMinute) { context in
            GeometryReader { room in
                let o = widget.options, calendar = Calendar.current, days = Facts.month(context.date, monday: o.weekStarts)
                let size = min(Double(room.size.height) / 11, Double(room.size.width) / 15), columns = o.weekNumbers ? 8 : 7
                VStack(spacing: size * 0.3) {
                    Words(widget: widget, part: "month", text: context.date.formatted(.dateTime.month(.wide).year()), size: size * 1.3, weight: 0.3, titled: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: columns), spacing: size * 0.25) {
                        if o.weekNumbers { Color.clear.frame(height: 1) }
                        ForEach(0..<7, id: \.self) { n in
                            Words(widget: widget, part: "week", text: days.indices.contains(n) ? days[n].formatted(.dateTime.weekday(.narrow)) : "", size: size * 0.85, color: style.dim)
                        }
                        ForEach(days.indices, id: \.self) { n in
                            if o.weekNumbers, n % 7 == 0 { Words(widget: widget, part: "week", text: String(calendar.component(.weekOfYear, from: days[n])), size: size * 0.75, color: style.dim) }
                            day(days[n], context.date, size)
                        }
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .padding(14 * widget.look.padding)
    }
    @ViewBuilder private func day(_ day: Date, _ now: Date, _ size: Double) -> some View {
        let today = Calendar.current.isDate(day, inSameDayAs: now), here = Calendar.current.isDate(day, equalTo: now, toGranularity: .month)
        Words(widget: widget, part: today ? "today" : here ? "day" : "away", text: String(Calendar.current.component(.day, from: day)), size: size, weight: today ? 0.4 : 0,
              color: today ? style.accent.ink.color : here ? nil : style.text.opacity(0.3))
            .frame(maxWidth: .infinity).frame(height: size * 1.25)
            .background { if today { Capsule().fill(style.accent.color).frame(width: size * 1.8) } }
    }
}

// MARK: - The page every terminal greets with

struct FetchWidget: View {
    let widget: Widget
    @Environment(Music.self) private var music
    @Environment(Studio.self) private var studio
    @Environment(\.style) private var style

    var body: some View {
        TimelineView(.everyMinute) { context in
            GeometryReader { room in
                let lines = Facts.fill(widget.options.facts, parts(context.date)).components(separatedBy: "\n")
                let picture = widget.options.art.isEmpty ? [] : widget.options.art.components(separatedBy: "\n")
                let upright = room.size.height > room.size.width * 1.1 && !picture.isEmpty
                // As big as fits, counted in letters, which are all as wide as each other.
                let art = Double(picture.map(\.count).max() ?? 0) * 0.62, facts = Double(min(22, max(10, lines.map(\.count).max() ?? 0))) * 0.62 + 3
                let wide = upright ? max(art, facts) : art + facts + 1.4
                let rows = Double(lines.count) + 2, high = upright ? rows + Double(picture.count) + 1.4 : max(rows, Double(picture.count))
                let size = min(22, max(6, min(Double(room.size.width) / wide, Double(room.size.height) / high / 1.3)))
                (upright ? AnyLayout(VStackLayout(alignment: .leading, spacing: size * 1.4)) : AnyLayout(HStackLayout(alignment: .top, spacing: size * 1.4))) {
                    if !widget.options.art.isEmpty { Words(own: mono("art"), text: widget.options.art, size: size, weight: 0.3, color: style.accent.color, lines: nil).fixedSize() }
                    VStack(alignment: .leading, spacing: size * 0.25) {
                        ForEach(lines.indices, id: \.self) { n in line(lines[n], first: n == 0, size) }
                        if widget.options.swatches {
                            HStack(spacing: 0) {
                                ForEach(Array(studio.layout.palette.colors.suffix(8).enumerated()), id: \.offset) { Rectangle().fill($1.color).frame(width: size * 1.5, height: size) }
                            }
                            .padding(.top, size * 0.6).accessibilityHidden(true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
        .padding(14 * widget.look.padding)
    }
    @ViewBuilder private func line(_ line: String, first: Bool, _ size: Double) -> some View {
        // Two spaces split a line into its name and what it says.
        if let cut = line.range(of: "  ") {
            HStack(spacing: size * 0.8) {
                Words(own: mono("name"), text: String(line[..<cut.lowerBound]), size: size, weight: 0.4, color: style.accent.color).frame(width: size * 5.2, alignment: .leading)
                Words(own: mono("fact"), text: line[cut.upperBound...].trimmingCharacters(in: .whitespaces), size: size)
            }
        } else { Words(own: mono(first ? "name" : "fact"), text: line, size: size, weight: first ? 0.4 : 0, color: first ? style.accent.color : style.dim) }
    }
    private func mono(_ part: String) -> TextLook {
        var look = widget.options.texts[part] ?? TextLook()
        if look.font == nil, widget.look.font == nil { look.font = "monospaced" }
        return look
    }
    private func parts(_ date: Date) -> [String: String] {
        let layout = studio.layout, level = UIDevice.current.batteryLevel
        return ["colours": layout.palette.name, "tiling": layout.pages[studio.deskIndex].tile.kind.name, "font": Fonts.label(layout.theme.titleFont), "song": music.track?.title ?? "nothing",
                "artist": music.track?.artist ?? "nobody", "liked": String(music.liked.count), "battery": level < 0 ? "–" : "\(Int(level * 100))%", "time": date.formatted(date: .omitted, time: .shortened),
                "widgets": String(layout.widgets.count), "ios": UIDevice.current.systemVersion, "page": layout.pages[studio.deskIndex].name]
    }
}

// MARK: - Toys

/// Falling letters, pipes, a bonsai and the rest. The same drawings as in the computer app.
struct ToyWidget: View {
    let widget: Widget
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let o = widget.options
        let text = o.toyText.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "\"", with: "&quot;").replacingOccurrences(of: "<", with: "&lt;")
        let first = Config.hex(o.toyColor ?? style.accent), second = Config.hex(o.toyColor2 ?? RGBA(style.text))
        ToyView(page: """
        <!doctype html><meta name=viewport content="width=device-width,initial-scale=1"><style>html,body,canvas,#app{margin:0;width:100%;height:100%;display:block;overflow:hidden}</style>
        <div id=app style="--beat: \(music.playing ? "running" : "paused")"><canvas class=toy style="color:\(first);caret-color:\(second)" data-kind="\(o.toy.rawValue)" data-size="\(o.toySize)" data-speed="\(still ? 0 : o.toySpeed)" data-text="\(text)" data-music="\(o.toyMusic)"></canvas></div>
        """, plays: music.playing)
        .padding(6 * widget.look.padding).accessibilityHidden(true).allowsHitTesting(false)
    }
}
private struct ToyView: UIViewRepresentable {
    let page: String
    let plays: Bool
    private static let script = Bundle.main.url(forResource: "toys", withExtension: "js").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""

    final class Known { var page = "" }
    func makeCoordinator() -> Known { Known() }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: .zero, configuration: config)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        return view
    }
    func updateUIView(_ view: WKWebView, context: Context) {
        // Whether music plays only changes one property, so the drawing does not start over.
        let same = page.replacingOccurrences(of: "--beat: running", with: "--beat: paused")
        if context.coordinator.page != same {
            context.coordinator.page = same
            view.loadHTMLString(page + "<script>" + Self.script + "</script>", baseURL: nil)
        } else { view.evaluateJavaScript("document.getElementById('app')?.style.setProperty('--beat', '\(plays ? "running" : "paused")')") }
    }
}
