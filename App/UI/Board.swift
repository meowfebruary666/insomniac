import SwiftUI

/// Where the cover widgets are, so the video can sit on one.
@MainActor @Observable
final class Dock { var covers: [UUID: CGRect] = [:] }

struct Board: View {
    @Environment(Studio.self) private var studio
    @State private var dock = Dock()

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let desk = studio.layout.desk
            ZStack(alignment: .topLeading) {
                if studio.arranging { Dots(color: studio.layout.chrome.gridColor?.color, step: desk.grid, camera: studio.endless ? studio.camera : nil).allowsHitTesting(false) }
                if studio.endless { Endless(canvas: size) } else { Pages(canvas: size, bars: geometry.safeAreaInsets).id(desk.flow) }

                ForEach(studio.everywhere.filter { studio.arranging || !studio.hiddenNow.contains($0.id) }) {
                    WidgetFrame(widget: $0, canvas: size, rect: $0.rect(in: size), place: $0.edge == .none ? .page : .edge)
                }
                VideoDock(canvas: size)
                if studio.layout.isEmpty, !studio.arranging { Welcome() }
                if studio.endless { if desk.map, !studio.layout.isEmpty { MiniMap(canvas: size) } } else { PageDots(canvas: size) }
                if let page = studio.layout.pages.first(where: { $0.id == studio.drawer }) { Drawer(page: page, canvas: size).transition(.move(edge: .bottom).combined(with: .opacity)) }
                Plus(canvas: size)
                if studio.overview { Overview(canvas: size).transition(.opacity) }
            }
            .coordinateSpace(.named("board"))
            .onChange(of: size, initial: true) {
                studio.canvas = size
                studio.recentre()
            }
            .onChange(of: desk.flow) { studio.recentre() }
            .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { studio.corner = $0 }
        }
        .environment(dock)
    }
}

/// Pages you swipe between, sideways or up and down.
private struct Pages: View {
    let canvas: CGSize
    /// How much of the screen lies above and below the canvas, where the page before or after would otherwise peek in.
    let bars: EdgeInsets
    @Environment(Studio.self) private var studio
    @State private var now = Now()

    /// Where the pages are at this moment. Nothing is drawn from it, so changing it does not redraw anything.
    private final class Now {
        var offset: CGFloat = 0
        var phase = ScrollPhase.idle
        var tries = 0
        var placed = false
        var held: Bool { [.tracking, .interacting, .decelerating].contains(phase) }
    }
    private var down: Bool { studio.layout.desk.flow == .upDown }
    private var length: CGFloat { max(1, down ? canvas.height + bars.top + bars.bottom : canvas.width) }

    var body: some View {
        let down = self.down, length = self.length, pages = studio.deskPages
        ScrollViewReader { reader in
            ScrollView(down ? .vertical : .horizontal) {
                (down ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))) {
                    ForEach(pages) { page in
                        PageView(page: page, canvas: canvas)
                            .modifier(Leaving(turn: studio.layout.motion.pages, down: down))
                            // Up and down, every page is as tall as the whole screen.
                            .padding(.top, down ? bars.top : 0).padding(.bottom, down ? bars.bottom : 0)
                            .id(page.id)
                            // Holding the pages still must not hold the lists inside them.
                            .environment(\.isScrollEnabled, !studio.arranging)
                    }
                }
            }
            .scrollTargetBehavior(.paging)
            .scrollIndicators(.hidden)
            .scrollDisabled(studio.arranging || pages.count < 2)
            .scrollClipDisabled()
            .onScrollGeometryChange(for: CGFloat.self) { down ? $0.contentOffset.y + $0.contentInsets.top : $0.contentOffset.x + $0.contentInsets.leading } action: { _, offset in
                now.offset = offset
                if now.held { follow() }
            }
            .onScrollPhaseChange { old, new in
                now.phase = new
                guard new == .idle else { return }
                if old != .animating { follow() }
                settle(reader)
            }
            .onChange(of: studio.pageID) {
                now.tries = 0
                if !now.held { settle(reader) }
            }
            // A change of layout can stop the pages halfway, so look again once everything has calmed down.
            .task(id: [studio.pageID?.uuidString ?? "", "\(length)"] + pages.map(\.id.uuidString)) {
                now.tries = 0
                if !now.placed {
                    now.placed = true
                    settle(reader, animated: false)
                }
                for wait in [0.7, 1.0] {
                    try? await Task.sleep(for: .seconds(wait))
                    if Task.isCancelled { return }
                    if now.phase == .idle { settle(reader) }
                }
            }
            .ignoresSafeArea(edges: down ? .vertical : [])
        }
    }

    /// The fingers moved the pages: the one that fills most of the screen is the open one.
    private func follow() {
        let pages = studio.deskPages, at = Int((now.offset / length).rounded())
        if pages.indices.contains(at), studio.pageID != pages[at].id { studio.pageID = pages[at].id }
    }
    /// Brings the open page exactly onto the screen.
    private func settle(_ reader: ScrollViewProxy, animated: Bool = true) {
        guard let at = studio.deskPages.firstIndex(where: { $0.id == studio.pageID }), abs(now.offset - CGFloat(at) * length) > 1, now.tries < 5 else { return }
        now.tries += 1
        let id = studio.deskPages[at].id
        if animated { withAnimation(studio.animation) { reader.scrollTo(id, anchor: .topLeading) } } else { reader.scrollTo(id, anchor: .topLeading) }
    }

    private struct Leaving: ViewModifier {
        let turn: Motion.Turn
        let down: Bool
        @Environment(\.accessibilityReduceMotion) private var still
        func body(content: Content) -> some View {
            if turn == .slide || still { content } else {
                let turn = self.turn, down = self.down
                content.scrollTransition(.interactive, axis: down ? .vertical : .horizontal) { view, phase in
                    let away = min(1, abs(phase.value))
                    return view
                        .opacity(turn == .fade ? 1 - away : 1 - away * 0.3)
                        .scaleEffect(turn == .shrink ? 1 - away * 0.3 : 1)
                        .rotation3DEffect(.degrees(turn == .cube ? phase.value * (down ? -75 : 75) : 0), axis: down ? (x: 1, y: 0, z: 0) : (x: 0, y: 1, z: 0),
                                          anchor: down ? (phase.value < 0 ? .bottom : .top) : (phase.value < 0 ? .trailing : .leading), perspective: 0.5)
                        .rotationEffect(.degrees(turn == .tilt ? phase.value * 12 : 0), anchor: .bottom)
                }
            }
        }
    }
}

/// One surface without edges. Fingers move the camera, not the widgets.
private struct Endless: View {
    let canvas: CGSize
    @Environment(Studio.self) private var studio

    var body: some View {
        let camera = studio.camera, origins = studio.origins
        ZStack(alignment: .topLeading) {
            Emptiness()
            ZStack(alignment: .topLeading) {
                ForEach(studio.deskPages) { page in
                    let origin = origins[page.id] ?? .zero
                    PageView(page: page, canvas: canvas, endless: true).offset(x: origin.x, y: origin.y)
                }
            }
            .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
            .scaleEffect(camera.zoom, anchor: .topLeading)
            .offset(x: canvas.width / 2 - camera.x * camera.zoom, y: canvas.height / 2 - camera.y * camera.zoom)
        }
        .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
    }
}

/// The places with no widget on them, which can be tapped and held too.
private struct Emptiness: View {
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    var body: some View {
        Color.clear.contentShape(.rect)
            .onTapGesture(count: 2) { run(.doubleTap) }
            .onTapGesture { studio.picked = nil }
            .onLongPressGesture { run(.hold) }
            .accessibilityHidden(true)
    }
    private func run(_ touch: Bind.Touch) {
        for bind in studio.layout.binds where bind.touch == touch { studio.run(bind.steps, music) }
    }
}

struct PageView: View {
    let page: Page
    let canvas: CGSize
    var endless = false
    @Environment(Studio.self) private var studio

    var body: some View {
        let places = studio.places(on: page)
        if page.tile.kind == .strip, !endless { Strip(page: page, canvas: canvas, places: places) } else {
            ZStack(alignment: .topLeading) {
                if !endless { Emptiness() }
                PageWidgets(page: page, canvas: canvas, places: places, endless: endless)
            }
            .frame(width: canvas.width, height: canvas.height)
        }
    }

    /// Columns that go on sideways for as long as there are widgets.
    private struct Strip: View {
        let page: Page
        let canvas: CGSize
        let places: [UUID: CGRect]
        @Environment(Studio.self) private var studio
        @State private var spot = ScrollPosition()

        var body: some View {
            let margin = page.tile.margin
            let tiled = page.widgets.filter { !$0.floats }.compactMap { places[$0.id] }
            let width = max(canvas.width, (tiled.map(\.maxX).max() ?? 0) + margin)
            ScrollView(.horizontal) {
                ZStack(alignment: .topLeading) {
                    Emptiness()
                    PageWidgets(page: page, canvas: canvas, places: places, endless: false)
                }
                .frame(width: width, height: canvas.height)
            }
            .scrollTargetBehavior(Columns(stops: Set(tiled.map { max(0, $0.midX - canvas.width / 2) }).sorted()))
            .scrollPosition($spot)
            .scrollIndicators(.hidden)
            .scrollDisabled(width <= canvas.width)
            .scrollClipDisabled()
            .frame(width: canvas.width, height: canvas.height)
            .onChange(of: studio.front[page.id]) { _, id in
                guard let rect = id.flatMap({ places[$0] }) else { return }
                withAnimation(studio.animation) { spot.scrollTo(x: min(width - canvas.width, max(0, rect.midX - canvas.width / 2))) }
            }
        }
    }
    /// Settles with a column in the middle.
    private struct Columns: ScrollTargetBehavior {
        let stops: [Double]
        func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
            let now = target.rect.minX
            if let near = stops.min(by: { abs($0 - now) < abs($1 - now) }) { target.rect.origin.x = near }
        }
    }
}

/// A page's own widgets, without the ones that stay on the screen. It reads the studio itself, so it has to be a view and not a function of another one.
private struct PageWidgets: View {
    let page: Page
    let canvas: CGSize
    let places: [UUID: CGRect]
    let endless: Bool
    @Environment(Studio.self) private var studio

    var body: some View {
        ForEach(page.widgets.filter { !$0.onEveryPage && places[$0.id] != nil && (studio.arranging || !studio.hiddenNow.contains($0.id)) }) { widget in
            WidgetFrame(widget: widget, canvas: canvas, rect: places[widget.id] ?? .zero,
                        place: page.tile.kind != .free && !widget.floats ? .tile : endless ? .endless : .page)
                .environment(\.isScrollEnabled, true)
                .transition(.scale(scale: 0.9).combined(with: .opacity))
        }
    }
}

/// A page that waits out of sight, like a scratchpad.
private struct Drawer: View {
    let page: Page
    let canvas: CGSize
    @Environment(Studio.self) private var studio
    var body: some View {
        ZStack {
            Group {
                if let back = page.back { Background(back: back.painted(with: studio.coverColor)) } else { Color.black.opacity(studio.layout.desk.drawerDim).ignoresSafeArea() }
            }
            .contentShape(.rect)
            .onTapGesture { if !studio.arranging { withAnimation(studio.animation) { studio.drawer = nil } } }
            .accessibilityLabel("Close the drawer").accessibilityAddTraits(.isButton)
            // Its own empty places let the tap through to close it.
            ZStack(alignment: .topLeading) { PageView(page: page, canvas: canvas, endless: true) }
        }
        .frame(width: canvas.width, height: canvas.height)
    }
}

/// Little drawings of a page: its background and a box for every widget.
struct Sketch: View {
    let page: Page
    let canvas: CGSize
    @Environment(Studio.self) private var studio
    @Environment(\.style) private var style
    var body: some View {
        let places = studio.places(on: page)
        let back = page.back ?? studio.layout.back
        GeometryReader { geometry in
            let scale = geometry.size.width / max(1, canvas.width)
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: back.kind == .color ? [back.color.color] : [back.color.color, back.color2.color, back.color3.color], startPoint: .topLeading, endPoint: .bottomTrailing)
                ForEach(page.widgets.filter { places[$0.id] != nil }) { widget in
                    let rect = places[widget.id] ?? .zero
                    RoundedRectangle(cornerRadius: 5).fill(style.text.opacity(0.2))
                        .overlay { Image(systemName: widget.kind.icon).font(.system(size: 11)).foregroundStyle(style.text) }
                        .frame(width: rect.width * scale, height: rect.height * scale)
                        .offset(x: rect.minX * scale, y: rect.minY * scale)
                }
            }
        }
        .clipped()
    }
}

/// Every page at once.
private struct Overview: View {
    let canvas: CGSize
    @Environment(Studio.self) private var studio
    @Environment(\.style) private var style
    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 16)], spacing: 20) {
                ForEach(Array(studio.layout.pages.enumerated()), id: \.element.id) { index, page in
                    let on = index == studio.deskIndex
                    Button { studio.go(to: index) } label: {
                        VStack(spacing: 8) {
                            Sketch(page: page, canvas: canvas)
                                .aspectRatio(canvas.width / max(1, canvas.height), contentMode: .fit)
                                .clipShape(.rect(cornerRadius: 20))
                                .overlay { RoundedRectangle(cornerRadius: 20).stroke(on ? style.accent.color : style.text.opacity(0.25), lineWidth: on ? 3 : 1) }
                            Label(page.name, systemImage: page.drawer ? "tray" : "rectangle").font(style.body(15)).foregroundStyle(style.text)
                        }
                    }
                    .buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(24)
        }
        .frame(width: canvas.width, height: canvas.height)
        .background { Rectangle().fill(.ultraThinMaterial).ignoresSafeArea().onTapGesture { withAnimation(studio.animation) { studio.overview = false } } }
    }
}

/// The whole canvas in a corner. Tap it to jump.
private struct MiniMap: View {
    let canvas: CGSize
    @Environment(Studio.self) private var studio
    @Environment(\.style) private var style
    @State private var resting = false

    var body: some View {
        let desk = studio.layout.desk, camera = studio.camera
        let away = resting && !desk.mapStays && camera.zoom > 0.9
        let view = CGRect(x: camera.x - canvas.width / 2 / camera.zoom, y: camera.y - canvas.height / 2 / camera.zoom, width: canvas.width / camera.zoom, height: canvas.height / camera.zoom)
        let boxes = studio.spread.map(\.rect)
        let world = boxes.reduce(view) { $0.union($1) }.insetBy(dx: -40, dy: -40)
        let scale = min(desk.mapSize / world.width, desk.mapSize / world.height)
        let size = CGSize(width: max(24, world.width * scale), height: max(24, world.height * scale))
        let shape = AnyShape(.rect(cornerRadius: 12))
        Canvas { context, _ in
            func small(_ rect: CGRect) -> CGRect { CGRect(x: (rect.minX - world.minX) * scale, y: (rect.minY - world.minY) * scale, width: rect.width * scale, height: rect.height * scale) }
            for box in boxes { context.fill(Path(roundedRect: small(box), cornerRadius: 1.5), with: .color(desk.mapWidgets?.color ?? style.text.opacity(0.4))) }
            context.stroke(Path(roundedRect: small(view), cornerRadius: 2), with: .color(desk.mapView?.color ?? style.accent.color), lineWidth: 1.5)
        }
        .frame(width: size.width, height: size.height)
        .modifier(Backing(material: style.material == .none ? .regular : style.material, tint: desk.mapFill?.color ?? style.glass, shape: shape))
        .contentShape(.rect)
        .onTapGesture { point in
            withAnimation(studio.animation) {
                studio.camera.x = world.minX + point.x / scale
                studio.camera.y = world.minY + point.y / scale
            }
            studio.letGo(.zero)
        }
        .position(x: min(canvas.width - size.width / 2, max(size.width / 2, desk.mapX * canvas.width)),
                  y: min(canvas.height - size.height / 2, max(size.height / 2, desk.mapY * canvas.height)))
        .opacity(away ? 0 : 1).allowsHitTesting(!away)
        .animation(.smooth, value: away)
        .task(id: camera) {
            resting = false
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { resting = true }
        }
        .accessibilityElement().accessibilityLabel("Map of the canvas")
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
        if chrome.dots, studio.deskPages.count > 1 {
            let size = chrome.dotSize
            HStack(spacing: size) {
                ForEach(Array(studio.layout.pages.enumerated()).filter { !$0.element.drawer }, id: \.element.id) { index, page in
                    let on = index == studio.deskIndex
                    Capsule()
                        .fill(on ? chrome.dotOn?.color ?? style.text.opacity(0.9) : chrome.dotOff?.color ?? style.text.opacity(0.35))
                        .frame(width: on ? size * 2.6 : size, height: size)
                        .padding(.vertical, 8).contentShape(.rect)
                        .onTapGesture { studio.go(to: index) }
                        .accessibilityLabel(page.name).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                }
            }
            .animation(studio.animation, value: studio.deskIndex)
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
    let step: Double
    /// Moves along with the endless canvas.
    let camera: Camera?
    @Environment(\.style) private var style
    var body: some View {
        let color = color ?? style.text.opacity(0.28)
        Canvas { context, size in
            var dots = Path(), step = min(200, max(12, step)) * (camera?.zoom ?? 1), from = CGPoint.zero
            while step < 12 { step *= 2 }
            if let camera {
                let zero = camera.onScreen(.zero, size)
                from = CGPoint(x: zero.x.truncatingRemainder(dividingBy: step), y: zero.y.truncatingRemainder(dividingBy: step))
            }
            for x in stride(from: from.x, through: size.width, by: step) {
                for y in stride(from: from.y, through: size.height, by: step) { dots.addEllipse(in: CGRect(x: x - 1, y: y - 1, width: 2, height: 2)) }
            }
            context.fill(dots, with: .color(color))
        }
    }
}

struct WidgetFrame: View {
    enum Place { case page, endless, tile, edge }
    let widget: Widget
    let canvas: CGSize
    let rect: CGRect
    let place: Place
    @Environment(Studio.self) private var studio
    @State private var start: CGRect?
    @State private var startShare = 1.0
    /// How far a tiled widget has been pulled out of its place.
    @State private var pulled = CGSize.zero
    @State private var swing = CGSize.zero

    var body: some View {
        let look = widget.look, theme = studio.layout.theme
        let style = Style(theme, look, cover: studio.coverColor)
        let shape = AnyShape(.rect(cornerRadius: min(max(0, style.radius), min(rect.width, rect.height) / 2)))
        let shadow = look.shadow ?? theme.shadow
        let bare = style.material == .none && look.border == nil
        WidgetBody(widget: widget)
            .environment(\.style, style)
            .tint(style.accent.color)
            .frame(width: rect.width, height: rect.height)
            // Loose glass buttons cast a shadow past their widget, which would otherwise end in a straight line.
            .clipShape(bare && [.controls, .button].contains(widget.kind) ? AnyShape(Rectangle().inset(by: -40)) : shape)
            .modifier(Backing(material: style.material, tint: style.glass, shape: shape))
            .overlay {
                // The theme's border goes around widgets that have a body, not around loose words and buttons.
                if !bare, let border = look.border ?? theme.border {
                    Rim(shape: shape, color: border, color2: look.border2 ?? (look.border == nil ? theme.border2 : nil), width: look.borderWidth ?? theme.borderWidth, spin: look.borderSpin ?? theme.borderSpin)
                }
            }
            .shadow(color: shadow?.color ?? .clear, radius: shadow == nil ? 0 : min(100, max(0, look.shadowSize ?? theme.shadowSize)))
            .modifier(WidgetTouches(binds: studio.arranging ? [] : widget.binds))
            .allowsHitTesting(!studio.arranging)
            .opacity(look.opacity * (studio.arranging && studio.hiddenNow.contains(widget.id) ? 0.4 : 1))
            .overlay { if studio.arranging { handles(shape, picked: studio.picked == widget.id) } }
            .rotationEffect(.degrees(look.turn))
            .rotation3DEffect(.degrees(swing.width), axis: (x: 0, y: 1, z: 0.3))
            .rotation3DEffect(.degrees(-swing.height), axis: (x: 1, y: 0, z: 0))
            .position(x: rect.midX + pulled.width, y: rect.midY + pulled.height)
            .zIndex(pulled == .zero ? 0 : 1)
            .animation(place == .tile || place == .edge ? studio.animation : nil, value: rect)
            .sensoryFeedback(.selection, trigger: rect) { _, _ in start != nil && studio.layout.chrome.haptics }
    }

    private func handles(_ shape: AnyShape, picked: Bool) -> some View {
        let color = Color(uiColor: .label)
        return shape.stroke(color.opacity(picked ? 0.95 : 0.4), style: StrokeStyle(lineWidth: picked ? 2 : 1, dash: picked ? [] : [4, 4]))
            .contentShape(.rect)
            .onTapGesture { pick() }
            .gesture(drag(moved: move, ended: drop))
            .overlay(alignment: .bottomTrailing) {
                if picked, place != .tile || widget.tileHeight == nil {
                    Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(uiColor: .systemBackground)).frame(width: 26, height: 26).background(color, in: .circle)
                        .padding(9).contentShape(.rect)
                        .highPriorityGesture(drag(moved: stretch, ended: { _ in }))
                        .offset(x: place == .page || place == .endless ? 18 : 0, y: place == .page || place == .endless ? 18 : 0)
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
        studio.edit(widget.id) { $0.set(rect.offsetBy(dx: x, dy: y), in: canvas) }
    }
    /// Lands on the grid, and on the middle of the screen when close.
    private func snap(_ value: Double, middle: Double? = nil) -> Double {
        if let middle, abs(value - middle) < 6 { return middle }
        let grid = max(1, studio.layout.desk.snap)
        return (value / grid).rounded() * grid
    }

    private func move(_ from: CGRect, _ by: CGSize) {
        switch place {
        case .page, .endless:
            var box = from
            box.origin.x = snap(from.minX + by.width, middle: (canvas.width - box.width) / 2)
            box.origin.y = snap(from.minY + by.height)
            if place == .page {
                box.origin.x = min(max(0, box.minX), canvas.width - box.width)
                box.origin.y = min(max(0, box.minY), canvas.height - box.height)
            }
            studio.edit(widget.id) { $0.set(box, in: canvas) }
        case .tile, .edge: pulled = by
        }
    }
    /// A tile trades places with the one it is dropped on. A panel goes to the nearest side.
    private func drop(_ point: CGPoint) {
        let at = CGPoint(x: rect.midX + pulled.width, y: rect.midY + pulled.height)
        withAnimation(studio.animation) { pulled = .zero }
        if place == .edge, hypot(point.x, point.y) > 0 {
            let sides: [(Edge, Double)] = [(.top, at.y), (.bottom, canvas.height - at.y), (.left, at.x), (.right, canvas.width - at.x)]
            guard let side = sides.min(by: { $0.1 < $1.1 })?.0, side != widget.edge else { return }
            let thick = min(rect.width, rect.height), upright = side == .left || side == .right
            withAnimation(studio.animation) {
                studio.edit(widget.id) {
                    $0.edge = side
                    if upright { $0.w = thick / canvas.width } else { $0.h = thick / canvas.height }
                }
            }
        } else if place == .tile {
            guard let page = studio.layout.pages.first(where: { $0.widgets.contains { $0.id == widget.id } }) else { return }
            let tiles = page.widgets.filter { !$0.floats }.map(\.id)
            if let other = studio.places(on: page).first(where: { $0.key != widget.id && tiles.contains($0.key) && $0.value.contains(at) })?.key { studio.swap(widget.id, with: other) }
        }
    }
    private func stretch(_ from: CGRect, _ by: CGSize) {
        let least = widget.kind.smallest
        switch place {
        case .page, .endless:
            var box = from
            box.size.width = max(least.width, snap(from.maxX + by.width) - from.minX)
            box.size.height = max(least.height, snap(from.maxY + by.height) - from.minY)
            if place == .page { box.size = CGSize(width: min(canvas.width - box.minX, box.width), height: min(canvas.height - box.minY, box.height)) }
            studio.edit(widget.id) { $0.set(box, in: canvas) }
        case .edge:
            let upright = widget.edge == .left || widget.edge == .right
            let more = upright ? (widget.edge == .left ? by.width : -by.width) : (widget.edge == .top ? by.height : -by.height)
            studio.edit(widget.id) {
                if upright { $0.w = min(0.5, max(0.08, (from.width + more) / canvas.width)) } else { $0.h = min(0.5, max(0.04, (from.height + more) / canvas.height)) }
            }
        case .tile:
            guard let page = studio.layout.pages.firstIndex(where: { $0.widgets.contains { $0.id == widget.id } }) else { return }
            switch studio.layout.pages[page].tile.kind {
            case .strip: studio.edit(widget.id) { $0.w = min(1, max(0.3, (from.width + by.width) / canvas.width)) }
            case .main, .spiral:
                let beside = studio.layout.pages[page].tile.beside
                let part: Double = beside ? Double(by.width / canvas.width) : Double(by.height / canvas.height)
                studio.layout.pages[page].tile.ratio = min(0.9, max(0.1, startShare + part))
            default:
                let grown = Double(by.height) / max(40, Double(from.height))
                let share = min(10.0, max(0.1, startShare * (1.0 + grown)))
                studio.edit(widget.id) { $0.share = share }
            }
        }
    }

    private func drag(moved: @escaping (CGRect, CGSize) -> Void, ended: @escaping (CGPoint) -> Void) -> some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .named("board"))
            .onChanged { value in
                if start == nil {
                    start = rect
                    let page = studio.layout.pages.first { $0.widgets.contains { $0.id == widget.id } }
                    startShare = [.main, .spiral].contains(page?.tile.kind) ? page?.tile.ratio ?? 0.5 : widget.share
                    studio.picked = widget.id
                    // Out of the way of the thing being moved.
                    studio.detent = Studio.small
                }
                // A widget seen from far away moves as far as the finger does.
                let zoom = studio.endless && studio.drawer == nil && (place == .endless || place == .tile) ? studio.camera.zoom : 1
                moved(start ?? rect, CGSize(width: value.translation.width / zoom, height: value.translation.height / zoom))
                let wobble = min(5, max(0, studio.layout.motion.wobble))
                if wobble > 0 {
                    func lean(_ speed: Double) -> Double { min(35, max(-35, speed * 0.02 * wobble)) }
                    withAnimation(.interactiveSpring) { swing = CGSize(width: lean(value.velocity.width), height: lean(value.velocity.height)) }
                }
            }
            .onEnded { value in
                ended(value.location)
                start = nil
                withAnimation(.spring(duration: 0.7, bounce: 0.6)) { swing = .zero }
            }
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
        let on = music.source == .youtube && music.state != .paused && !studio.arranging
        let bounds = CGRect(origin: .zero, size: canvas).insetBy(dx: -2, dy: -2)
        let spot = dock.covers.values.first { bounds.contains($0) && min($0.width, $0.height) >= 200 }
        // YouTube asks for at least 200 points each way.
        let side: CGFloat = min(max(200, CGFloat(studio.layout.desk.video)), max(200, canvas.width - 32))
        let room = CGSize(width: max(0, canvas.width - side - 32), height: max(0, canvas.height - side - 40))
        let corner = CGPoint(x: 16 + studio.float.x * room.width, y: 8 + studio.float.y * room.height)
        let rect = spot ?? CGRect(origin: corner, size: CGSize(width: side, height: side))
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
