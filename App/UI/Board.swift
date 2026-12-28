import SwiftUI

/// Where the cover widgets are, so the video can sit on one.
@MainActor @Observable
final class Dock { var covers: [UUID: CGRect] = [:] }

struct Board: View {
    @Environment(Studio.self) private var studio
    @State private var dock = Dock()

    var body: some View {
        @Bindable var studio = studio
        GeometryReader { geometry in
            let size = geometry.size
            ZStack(alignment: .topLeading) {
                if studio.arranging { Dots(color: studio.layout.chrome.gridColor?.color).allowsHitTesting(false) }

                ScrollView(.horizontal) {
                    HStack(spacing: 0) {
                        ForEach(studio.layout.pages) { page in
                            ZStack(alignment: .topLeading) {
                                // Reachable by a long press wherever the page is empty.
                                Color.clear.contentShape(.rect)
                                    .onTapGesture { studio.picked = nil }
                                    .onLongPressGesture { studio.arranging = true }
                                    .accessibilityHidden(true)
                                ForEach(page.widgets.filter { !$0.pinned }) { WidgetFrame(widget: $0, canvas: size) }
                            }
                            .frame(width: size.width, height: size.height)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $studio.pageID)
                .scrollIndicators(.hidden)
                .scrollDisabled(studio.arranging || studio.layout.pages.count < 2)
                .scrollClipDisabled()

                ForEach(studio.layout.widgets.filter(\.pinned)) { WidgetFrame(widget: $0, canvas: size) }
                VideoDock(canvas: size)
                if studio.layout.isEmpty, !studio.arranging { Welcome() }
                PageDots(canvas: size)
                Plus(canvas: size)
            }
            .coordinateSpace(.named("board"))
            .onChange(of: size, initial: true) { studio.canvas = size }
        }
        .environment(dock)
    }
}

/// The button that opens the editor. It moves like a widget while arranging.
private struct Plus: View {
    let canvas: CGSize
    @Environment(Studio.self) private var studio
    @State private var start: CGPoint?

    var body: some View {
        let chrome = studio.layout.chrome
        if chrome.plus, !studio.layout.isEmpty {
            let side = 40 * chrome.plusLook.size
            let at = CGPoint(x: min(max(side / 2, chrome.plusX * canvas.width), max(side / 2, canvas.width - side / 2)),
                             y: min(max(side / 2, chrome.plusY * canvas.height), max(side / 2, canvas.height - side / 2)))
            Key(own: shown(chrome.plusLook), symbol: chrome.plusLook.symbol ?? "plus", label: "Customise", size: 40) { studio.arranging = true }
                .allowsHitTesting(!studio.arranging)
                .overlay {
                    if studio.arranging {
                        Circle().stroke(Color(uiColor: .label).opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 4])).contentShape(.circle)
                            .onTapGesture {
                                studio.picked = nil
                                studio.tab = .app
                            }
                            .gesture(DragGesture(minimumDistance: 3, coordinateSpace: .named("board"))
                                .onChanged { value in
                                    let from = start ?? at
                                    start = from
                                    studio.layout.chrome.plusX = min(1, max(0, (from.x + value.translation.width) / canvas.width))
                                    studio.layout.chrome.plusY = min(1, max(0, (from.y + value.translation.height) / canvas.height))
                                }
                                .onEnded { _ in start = nil })
                            .accessibilityLabel("The plus button")
                    }
                }
                .position(at)
        }
    }
    /// Whether it shows has its own switch, so the button look's cannot hide it by accident.
    private func shown(_ look: ButtonLook) -> ButtonLook {
        var look = look
        look.hidden = false
        return look
    }
}

private struct PageDots: View {
    let canvas: CGSize
    @Environment(Studio.self) private var studio
    @Environment(\.style) private var style

    var body: some View {
        let chrome = studio.layout.chrome
        if chrome.dots, studio.layout.pages.count > 1 {
            let size = chrome.dotSize
            HStack(spacing: size) {
                ForEach(Array(studio.layout.pages.enumerated()), id: \.element.id) { index, page in
                    let on = index == studio.pageIndex
                    Capsule()
                        .fill(on ? chrome.dotOn?.color ?? style.text.opacity(0.9) : chrome.dotOff?.color ?? style.text.opacity(0.35))
                        .frame(width: on ? size * 2.6 : size, height: size)
                        .padding(.vertical, 8).contentShape(.rect)
                        .onTapGesture { studio.go(to: index) }
                        .accessibilityLabel(page.name).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                }
            }
            .animation(.smooth, value: studio.pageIndex)
            .position(x: canvas.width / 2, y: min(canvas.height - size / 2, max(size, chrome.dotsY * canvas.height)))
        }
    }
}

/// First run: a black screen and a plus.
private struct Welcome: View {
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    var body: some View {
        VStack(spacing: 24) {
            Button { studio.arranging = true } label: {
                Image(systemName: "plus").font(.system(size: 30, weight: .medium)).foregroundStyle(style.text).frame(width: 84, height: 84).contentShape(.circle)
            }
            .buttonStyle(Press())
            .glassEffect(.regular.tint(style.glass).interactive(), in: .circle)
            .accessibilityLabel("Add something")
            Text(music.words(.welcome)).font(style.title(22)).foregroundStyle(style.text).multilineTextAlignment(.center)
            Button(music.words(.starter)) { withAnimation(.smooth) { studio.fill() } }
                .font(style.body(16)).foregroundStyle(style.dim).underline().frame(minHeight: 44)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The notebook's dot grid, only there while arranging.
private struct Dots: View {
    let color: Color?
    @Environment(\.style) private var style
    var body: some View {
        let color = color ?? style.text.opacity(0.28)
        Canvas { context, size in
            var dots = Path()
            for x in stride(from: 0, through: size.width, by: 24) {
                for y in stride(from: 0, through: size.height, by: 24) { dots.addEllipse(in: CGRect(x: x - 1, y: y - 1, width: 2, height: 2)) }
            }
            context.fill(dots, with: .color(color))
        }
    }
}

struct WidgetFrame: View {
    let widget: Widget
    let canvas: CGSize
    @Environment(Studio.self) private var studio
    @State private var start: CGRect?

    var body: some View {
        let rect = widget.rect(in: canvas)
        let look = widget.look
        let style = Style(studio.layout.theme, look, cover: studio.coverColor)
        let shape = AnyShape(.rect(cornerRadius: min(style.radius, min(rect.width, rect.height) / 2)))
        WidgetBody(widget: widget)
            .environment(\.style, style)
            .tint(style.accent.color)
            .frame(width: rect.width, height: rect.height)
            .clipShape(shape)
            .modifier(Backing(material: style.material, tint: style.glass, shape: shape))
            .overlay { if let border = look.border { shape.stroke(border.color, lineWidth: look.borderWidth).allowsHitTesting(false) } }
            .shadow(color: look.shadow?.color ?? .clear, radius: look.shadow == nil ? 0 : look.shadowSize)
            .allowsHitTesting(!studio.arranging)
            .opacity(look.opacity)
            .overlay { if studio.arranging { handles(rect, shape, picked: studio.picked == widget.id) } }
            .rotationEffect(.degrees(look.turn))
            .position(x: rect.midX, y: rect.midY)
            .sensoryFeedback(.selection, trigger: rect) { _, _ in start != nil && studio.layout.chrome.haptics }
    }

    private func handles(_ rect: CGRect, _ shape: AnyShape, picked: Bool) -> some View {
        let color = Color(uiColor: .label)
        return shape.stroke(color.opacity(picked ? 0.95 : 0.4), style: StrokeStyle(lineWidth: picked ? 2 : 1, dash: picked ? [] : [4, 4]))
            .contentShape(.rect)
            .onTapGesture { pick() }
            .gesture(drag(rect) { box, by in
                box.origin.x = snap(box.minX + by.width, middle: (canvas.width - box.width) / 2)
                box.origin.y = snap(box.minY + by.height)
                box.origin.x = min(max(0, box.minX), canvas.width - box.width)
                box.origin.y = min(max(0, box.minY), canvas.height - box.height)
            })
            .overlay(alignment: .bottomTrailing) {
                if picked {
                    Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(uiColor: .systemBackground)).frame(width: 26, height: 26).background(color, in: .circle)
                        .padding(9).contentShape(.rect)
                        .highPriorityGesture(drag(rect) { box, by in
                            let least = widget.kind.smallest
                            box.size.width = min(canvas.width - box.minX, max(least.width, snap(box.maxX + by.width) - box.minX))
                            box.size.height = min(canvas.height - box.minY, max(least.height, snap(box.maxY + by.height) - box.minY))
                        })
                        .offset(x: 18, y: 18)
                        .accessibilityLabel("Resize")
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(widget.kind.name)
            .accessibilityAction { pick() }
            .accessibilityAction(named: "Move up") { nudge(0, -16) }
            .accessibilityAction(named: "Move down") { nudge(0, 16) }
            .accessibilityAction(named: "Move left") { nudge(-16, 0) }
            .accessibilityAction(named: "Move right") { nudge(16, 0) }
            .accessibilityAction(named: "Remove") { studio.remove(widget.id) }
    }

    private func pick() {
        studio.picked = widget.id
        if studio.detent == .large { studio.detent = .medium }
    }
    private func nudge(_ x: Double, _ y: Double) {
        studio.edit(widget.id) { $0.set(widget.rect(in: canvas).offsetBy(dx: x, dy: y), in: canvas) }
    }
    /// Lands on the 8-point grid, and on the middle of the screen when close.
    private func snap(_ value: Double, middle: Double? = nil) -> Double {
        if let middle, abs(value - middle) < 6 { return middle }
        return (value / 8).rounded() * 8
    }
    private func drag(_ rect: CGRect, _ change: @escaping (inout CGRect, CGSize) -> Void) -> some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .named("board"))
            .onChanged { value in
                if start == nil {
                    start = rect
                    studio.picked = widget.id
                    // Out of the way of the thing being moved.
                    studio.detent = Studio.small
                }
                var box = start ?? rect
                change(&box, value.translation)
                studio.edit(widget.id) { $0.set(box, in: canvas) }
            }
            .onEnded { _ in start = nil }
    }
}

/// YouTube songs play in YouTube's own player, which has to stay visible and at least 200 points wide and tall.
/// It sits on a cover that is big enough, or floats when there is none on this page.
private struct VideoDock: View {
    let canvas: CGSize
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    @Environment(Dock.self) private var dock
    @Environment(\.style) private var style
    @State private var start: CGPoint?

    var body: some View {
        let on = music.track?.source == .youtube && music.state != .paused && !studio.arranging
        let bounds = CGRect(origin: .zero, size: canvas).insetBy(dx: -2, dy: -2)
        let spot = dock.covers.values.first { bounds.contains($0) && min($0.width, $0.height) >= 200 }
        let room = CGSize(width: max(0, canvas.width - 232), height: max(0, canvas.height - 240))
        let rect = spot ?? CGRect(x: 16 + studio.float.x * room.width, y: 8 + studio.float.y * room.height, width: 200, height: 200)
        Surface(engine: music.engine)
            .frame(width: rect.width, height: rect.height)
            .clipShape(.rect(cornerRadius: min(style.radius, 40)))
            .overlay(alignment: .bottom) { if spot == nil { handle(room) } }
            .position(x: rect.midX, y: rect.midY)
            .opacity(on ? 1 : 0)
            .allowsHitTesting(on)
            .animation(.smooth(duration: 0.3), value: on)
            .accessibilityHidden(!on)
    }

    private func handle(_ room: CGSize) -> some View {
        Capsule().fill(style.text.opacity(0.7)).frame(width: 48, height: 5).padding(12).contentShape(.rect)
            .gesture(DragGesture(coordinateSpace: .named("board"))
                .onChanged { value in
                    let from = start ?? studio.float
                    start = from
                    studio.float = CGPoint(x: min(1, max(0, from.x + value.translation.width / max(1, room.width))),
                                           y: min(1, max(0, from.y + value.translation.height / max(1, room.height))))
                }
                .onEnded { _ in start = nil })
            .offset(y: 29)
            .accessibilityLabel("Move the video")
    }

    private struct Surface: UIViewRepresentable {
        let engine: Engine
        func makeUIView(context: Context) -> UIView { engine.web }
        func updateUIView(_ view: UIView, context: Context) {}
    }
}
