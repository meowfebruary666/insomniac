import SwiftUI

/// Where the cover widgets are, so the video can sit on one.
@MainActor @Observable
final class Dock { var covers: [UUID: CGRect] = [:] }

struct Board: View {
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    @State private var dock = Dock()

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let desk = studio.seen.desk
            let stage = studio.stage(size, video: music.source == .youtube && music.state != .paused)
            ZStack(alignment: .topLeading) {
                if studio.arranging { Dots(color: studio.seen.chrome.gridColor?.color, step: desk.grid, camera: studio.endless ? studio.camera : nil).allowsHitTesting(false) }
                Group {
                    if let stage {
                        // Everything else is still there, only out of sight.
                        WidgetFrame(widget: stage.widget, canvas: size, rect: stage.rect, place: .edge).animation(studio.animation, value: stage.rect).transition(.opacity)
                    } else if studio.endless { Endless(canvas: size) } else { Pages(canvas: size, bars: geometry.safeAreaInsets).id(desk.flow) }

                    if stage == nil { ForEach(studio.everywhere.filter { studio.arranging || !studio.hiddenNow.contains($0.id) }) {
                        WidgetFrame(widget: $0, canvas: size, rect: $0.rect(in: size), place: $0.edge == .none ? .page : .edge)
                    } }
                }
                .modifier(Screened(effects: studio.seen.effects))
                // Weather and old screens go over the widgets, but never over YouTube's player.
                if studio.seen.effects.fallsFront { Falling(effects: studio.seen.effects) }
                Glassware(effects: studio.seen.effects)
                // Under the video too: YouTube wants its picture seen while it plays.
                if studio.locked { LockScreen().ignoresSafeArea().transition(.opacity).zIndex(0.5) }
                VideoDock(canvas: size, beside: stage?.video).zIndex(1)
                if !studio.locked { Group {
                if studio.seen.isEmpty, !studio.arranging { Welcome() }
                if studio.endless { if desk.map, !studio.seen.isEmpty, stage == nil { MiniMap(canvas: size) } } else { PageDots(canvas: size) }
                if let page = studio.seen.pages.first(where: { $0.id == studio.drawer }) { Drawer(page: page, canvas: size).transition(desk.drawerFrom.side.map { .move(edge: $0).combined(with: .opacity) } ?? .opacity) }
                Plus(canvas: size)
                if studio.overview { Overview(canvas: size).transition(.opacity) }
                }.zIndex(2) }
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

private extension Edge {
    var side: SwiftUI.Edge? { self == .none ? nil : self == .top ? .top : self == .bottom ? .bottom : self == .left ? .leading : .trailing }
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
    private var down: Bool { studio.seen.desk.flow == .upDown }
    private var length: CGFloat { max(1, down ? canvas.height + bars.top + bars.bottom : canvas.width) }

    var body: some View {
        let down = self.down, length = self.length, pages = studio.deskPages
        ScrollViewReader { reader in
            ScrollView(down ? .vertical : .horizontal) {
                (down ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))) {
                    ForEach(pages) { page in
                        PageView(page: page, canvas: canvas)
                            .modifier(Leaving(turn: studio.seen.motion.pages, down: down))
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
                try? await Task.sleep(for: .seconds(0.7))
                if Task.isCancelled { return }
                if now.phase == .idle { settle(reader) }
                // An interrupted animation can go on counting as one, and the place last heard of can be an old one.
                // So in the end the open page is put where it belongs without asking, unless a finger holds the pages.
                for _ in 0..<3 {
                    try? await Task.sleep(for: .seconds(1))
                    if Task.isCancelled { return }
                    if !now.held, let page = studio.deskPages.first(where: { $0.id == studio.pageID }) { reader.scrollTo(page.id, anchor: .topLeading) }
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
                    let size: Double = turn == .shrink ? 1 - away * 0.3 : turn == .grow ? 1 + away * 0.35 : turn == .cards && phase.value < 0 ? 1 - away * 0.12 : 1
                    let swing: Double = turn == .cube ? 75 : turn == .flip ? 180 : turn == .door ? -88 : 0
                    let gone: Double = [.fade, .blur, .grow].contains(turn) || turn == .flip && away > 0.5 ? 1 - away : 1 - away * 0.3
                    let edge: UnitPoint = turn == .flip ? .center : down ? (phase.value < 0 ? .bottom : .top) : (phase.value < 0) == (turn != .door) ? .trailing : .leading
                    let fall: Double = turn == .drop ? away * 260 : 0
                    return view
                        .opacity(gone)
                        .blur(radius: turn == .blur ? away * 22 : 0)
                        .scaleEffect(size)
                        .rotation3DEffect(.degrees(phase.value * (down ? -swing : swing)), axis: down ? (x: 1, y: 0, z: 0) : (x: 0, y: 1, z: 0), anchor: edge, perspective: 0.5)
                        .rotationEffect(.degrees(turn == .tilt ? phase.value * 12 : 0), anchor: .bottom)
                        .offset(x: down ? fall : 0, y: down ? 0 : fall)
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
        for bind in studio.seen.binds where bind.touch == touch { studio.run(bind.steps, music) }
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
                if page.tile.kind == .tabs { TabRow(page: page, canvas: canvas) }
            }
            .frame(width: canvas.width, height: canvas.height)
        }
    }

    /// The names of the widgets that take turns.
    private struct TabRow: View {
        let page: Page
        let canvas: CGSize
        @Environment(Studio.self) private var studio
        @Environment(\.style) private var style
        var body: some View {
            let big = page.widgets.filter { !$0.onEveryPage && !$0.floats && $0.tileHeight == nil && (studio.arranging || !studio.hiddenNow.contains($0.id)) }
            let now = big.first { $0.id == studio.front[page.id] }?.id ?? big.first?.id
            let panels = studio.endless || page.drawer ? [] : studio.everywhere
            let area = Tiler.area(page.tile, canvas: canvas, panels: panels)
            HStack(spacing: max(2, page.tile.gap / 2)) {
                ForEach(big) { widget in
                    let on = widget.id == now
                    Button { withAnimation(studio.animation) { studio.front[page.id] = widget.id } } label: {
                        Text(widget.kind.name).font(style.body(14, 0.23)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(on ? style.accent.ink.color : style.text)
                            .padding(.horizontal, 6).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(.rect)
                    }
                    .buttonStyle(Press())
                    .background { RoundedRectangle(cornerRadius: min(Tiler.tabs / 2, max(0, style.radius))).fill(on ? style.accent.color : style.button) }
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .frame(width: max(0, area.width), height: Tiler.tabs)
            .offset(x: area.minX, y: area.minY - Tiler.taken(page.tile))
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
        let piled = [.deck, .zoom].contains(page.tile.kind)
        let tiles = piled ? page.widgets.filter { !$0.onEveryPage && !$0.floats && places[$0.id] != nil }.map(\.id) : []
        let top = tiles.first { $0 == studio.front[page.id] } ?? tiles.first
        let shown = page.widgets.filter { !$0.onEveryPage && places[$0.id] != nil && (studio.arranging || !studio.hiddenNow.contains($0.id)) }
        ForEach(Array(shown.enumerated()), id: \.element.id) { index, widget in
            let under = piled && !widget.floats && widget.id != top
            WidgetFrame(widget: widget, canvas: canvas, rect: places[widget.id] ?? .zero,
                        place: page.tile.kind != .free && !widget.floats ? .tile : endless ? .endless : .page,
                        index: index, under: under ? page.id : nil, level: under ? -Double(tiles.firstIndex(of: widget.id) ?? 0) - 1 : 0, card: piled && !widget.floats)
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
                if let back = page.back { Background(back: back.painted(with: studio.coverColor)) } else { Color.black.opacity(studio.seen.desk.drawerDim).ignoresSafeArea() }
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
        let back = page.back ?? studio.seen.back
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
        let chrome = studio.seen.chrome, corners = max(0, chrome.overviewCorners)
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: min(max(60, chrome.overviewSize), max(60, canvas.width - 48))), spacing: 16)], spacing: 20) {
                ForEach(Array(studio.seen.pages.enumerated()), id: \.element.id) { index, page in
                    let on = index == studio.deskIndex
                    Button { studio.go(to: index) } label: {
                        VStack(spacing: 8) {
                            Sketch(page: page, canvas: canvas)
                                .aspectRatio(canvas.width / max(1, canvas.height), contentMode: .fit)
                                .clipShape(.rect(cornerRadius: corners))
                                .overlay { RoundedRectangle(cornerRadius: corners).stroke(on ? style.accent.color : style.text.opacity(0.25), lineWidth: on ? 3 : 1) }
                            if chrome.overviewNames { Label(page.name, systemImage: page.drawer ? "tray" : "rectangle").font(style.body(15)).foregroundStyle(style.text) }
                        }
                    }
                    .buttonStyle(Press()).accessibilityLabel(page.name).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(24)
        }
        .frame(width: canvas.width, height: canvas.height)
        .background { Rectangle().fill(chrome.overviewFill.map { AnyShapeStyle($0.color) } ?? AnyShapeStyle(.ultraThinMaterial)).ignoresSafeArea().onTapGesture { withAnimation(studio.animation) { studio.overview = false } } }
    }
}

/// The whole canvas in a corner. Tap it to jump.
private struct MiniMap: View {
    let canvas: CGSize
    @Environment(Studio.self) private var studio
    @Environment(\.style) private var style
    @State private var resting = false

    var body: some View {
        let desk = studio.seen.desk, camera = studio.camera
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
    @Environment(Music.self) private var music
    @Environment(\.motion) private var motion
    @State private var start: CGPoint?

    var body: some View {
        let chrome = studio.seen.chrome
        if chrome.plus, !studio.seen.isEmpty, !studio.quiet {
            let side = 40 * chrome.plusLook.size
            let at = CGPoint(x: min(max(side / 2, chrome.plusX * canvas.width), max(side / 2, canvas.width - side / 2)),
                             y: min(max(side / 2, chrome.plusY * canvas.height), max(side / 2, canvas.height - side / 2)))
            Key(own: shown(chrome.plusLook), symbol: chrome.plusLook.symbol ?? "plus", label: "Customise", size: 40, action: { if chrome.plusSteps.isEmpty { studio.arranging = true } else { studio.run(chrome.plusSteps, music) } },
                hold: chrome.plusSteps.isEmpty ? nil : { studio.arranging = true })
                .modifier(Moves(plays: motion.forPlus))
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
    @Environment(\.motion) private var motion

    var body: some View {
        let chrome = studio.seen.chrome
        if chrome.dots, studio.deskPages.count > 1, !studio.quiet {
            let size = chrome.dotSize, down = chrome.dotsDown, shown = Array(studio.seen.pages.enumerated()).filter { !$0.element.drawer }
            (down ? AnyLayout(VStackLayout(spacing: chrome.dotGap)) : AnyLayout(HStackLayout(spacing: chrome.dotGap))) {
                ForEach(shown, id: \.element.id) { index, page in
                    let on = index == studio.deskIndex
                    dot(chrome, page, (shown.firstIndex { $0.offset == index } ?? 0) + 1, on)
                        .padding(down ? .horizontal : .vertical, 8).contentShape(.rect)
                        .onTapGesture { studio.go(to: index) }
                        .accessibilityLabel(page.name).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                }
            }
            .animation(studio.animation, value: studio.deskIndex)
            .modifier(Boxed(box: chrome.dotBox, padding: 4, radius: 16))
            .modifier(Moves(plays: motion.forDots))
            .position(x: min(canvas.width - size, max(size, chrome.dotsX * canvas.width)), y: min(canvas.height - size / 2, max(size, chrome.dotsY * canvas.height)))
        }
    }
    @ViewBuilder private func dot(_ chrome: Chrome, _ page: Page, _ number: Int, _ on: Bool) -> some View {
        let color = on ? chrome.dotOn?.color ?? style.text.opacity(0.9) : chrome.dotOff?.color ?? style.text.opacity(0.35)
        let size = max(1, chrome.dotSize), long = on ? size * max(0.2, chrome.dotLong) : size, down = chrome.dotsDown
        switch chrome.dotStyle {
        case .dots: Capsule().fill(color).frame(width: down ? size : long, height: down ? long : size)
        case .squares: Rectangle().fill(color).frame(width: down ? size : long, height: down ? long : size)
        case .lines: Rectangle().fill(color).frame(width: down ? max(1, size / 3) : long * 2, height: down ? long * 2 : max(1, size / 3))
        case .numbers, .roman, .names:
            let words = chrome.dotStyle == .numbers ? String(number) : chrome.dotStyle == .roman ? Facts.roman(number) : page.name
            Text(words).font(style.body(size * 2, on ? 0.4 : 0)).foregroundStyle(color)
        }
    }
}

/// First run: a black screen and a plus.
private struct Welcome: View {
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    @Environment(\.motion) private var motion
    var body: some View {
        let chrome = studio.seen.chrome
        GeometryReader { room in
        VStack(spacing: 24) {
            Key(own: chrome.welcomeLook, symbol: chrome.welcomeLook.symbol ?? "plus", label: "Add something", size: 84) { studio.arranging = true }
                .modifier(Moves(plays: motion.forPlus))
            Words(own: chrome.welcomeText, text: music.words(.welcome), size: 22, weight: 0.3, titled: true, lines: nil).multilineTextAlignment(.center)
            if chrome.starter {
                Button(music.words(.starter)) { withAnimation(.smooth) { studio.fill() } }
                    .font(style.body(16)).foregroundStyle(style.dim).underline().frame(minHeight: 44)
            }
        }
        .padding(24)
        .position(x: chrome.welcomeX * room.size.width, y: chrome.welcomeY * room.size.height)
        }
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
    /// Which one it is on its page.
    var index = 0
    /// The page whose pile it lies in, under the chosen one.
    var under: UUID?
    var level = 0.0
    /// Lies in a pile, so what is under it must not shine through.
    var card = false
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    @State private var start: CGRect?
    @State private var startShare = 1.0
    /// How far a tiled widget has been pulled out of its place.
    @State private var pulled = CGSize.zero
    @State private var swing = CGSize.zero

    var body: some View {
        let layout = studio.seen, theme = layout.theme, sort = layout.sort(widget.kind)
        let calm = widget.look.over(sort.look), plays = music.playing && !calm.playing.isPlain
        let look = plays ? calm.feeling(calm.playing) : calm
        let moves = look.animate.over(layout.motion.forWidgets)
        // A panel split into islands has no body of its own.
        let split = widget.kind == .panel && widget.options.islands != .none
        let style = dressed(Style(theme, look, cover: studio.coverColor), sort, restless: moves.lasts)
        let shape = look.trim.outline(min(max(0, style.radius), min(rect.width, rect.height) / 2))
        let ground: Finish = theme.material == .none ? .regular : theme.material
        let material: Finish = split ? .none : card && style.material == .none ? ground : style.material
        let bare = split || material == .none && look.border == nil && look.trim.fill2 == nil
        // The theme's border goes around widgets that have a body, not around loose words and buttons.
        let border = split ? nil : look.border ?? (bare ? nil : theme.border)
        let head = look.head, tall = max(8, head.height ?? 30)
        // A bar would leave nothing of a widget this low.
        let kind: Head.Kind = head.kind == .bar && Double(rect.height) < tall + 40 ? .none : head.kind ?? .none
        let filled: Bool = [.cover, .picture, .shape, .code, .terminal].contains(widget.kind)
        let sides: (left: Double, right: Double) = filled ? (0, 0) : look.trim.room(rect.size)
        let title = Facts.fill(head.says ?? "{widget}", ["widget": widget.kind.name, "song": music.track?.title ?? "", "artist": music.track?.artist ?? ""])
        // Loose glass buttons cast a shadow past their widget, which would otherwise end in a straight line.
        let loose = bare && [.controls, .button, .panel].contains(widget.kind)
        let frame = Dressed(shape: shape, trim: split ? Trim() : look.trim, material: material, tint: style.glass, border: border, border2: look.border2 ?? (look.border == nil ? theme.border2 : nil),
                            borderWidth: look.borderWidth ?? theme.borderWidth, borderSpin: look.borderSpin ?? theme.borderSpin, shadow: look.shadow ?? theme.shadow, shadowSize: look.shadowSize ?? theme.shadowSize,
                            clip: loose ? AnyShape(Rectangle().inset(by: -40)) : shape)
        VStack(spacing: 0) {
            if kind == .bar, !(head.below ?? false) { HeadBar(head: head, title: title) }
            WidgetBody(widget: worn(look, sort)).frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(EdgeInsets(top: look.trim.padTop ?? 0, leading: look.trim.padLeft ?? sides.left, bottom: look.trim.padBottom ?? 0, trailing: look.trim.padRight ?? sides.right))
            if kind == .bar, head.below ?? false { HeadBar(head: head, title: title) }
        }
            .environment(\.style, style)
            .tint(style.accent.color)
            .frame(width: rect.width, height: rect.height)
            .modifier(frame)
            .overlay(alignment: head.below ?? false ? .bottom : .top) { if kind == .name { named(head, title, style) } }
            .scaleEffect(plays ? calm.playing.size ?? 1 : 1)
            .animation(.smooth(duration: 0.4), value: plays)
            .modifier(WidgetTouches(binds: studio.arranging ? [] : widget.binds))
            .allowsHitTesting(!studio.arranging)
            .overlay {
                if let page = under, !studio.arranging {
                    Color.clear.contentShape(.rect).onTapGesture { withAnimation(studio.animation) { studio.front[page] = widget.id } }
                        .accessibilityLabel(widget.kind.name).accessibilityAddTraits(.isButton)
                }
            }
            .modifier(Moves(plays: moves, place: index))
            .opacity(look.opacity * (studio.arranging && studio.hiddenNow.contains(widget.id) ? 0.4 : 1))
            .overlay { if studio.arranging { handles(shape, picked: studio.picked == widget.id) } }
            .rotationEffect(.degrees(look.turn))
            .rotation3DEffect(.degrees(swing.width), axis: (x: 0, y: 1, z: 0.3))
            .rotation3DEffect(.degrees(-swing.height), axis: (x: 1, y: 0, z: 0))
            .position(x: rect.midX + pulled.width, y: rect.midY + pulled.height - (studio.lift?.id == widget.id ? studio.lift?.by ?? 0 : 0))
            .zIndex(pulled == .zero ? level : 100)
            .animation(place == .tile || place == .edge ? studio.animation : nil, value: rect)
            .sensoryFeedback(.selection, trigger: rect) { _, _ in start != nil && studio.seen.chrome.haptics }
    }

    private func named(_ head: Head, _ title: String, _ style: Style) -> some View {
        let align = head.align ?? .leading
        return HeadBar(head: head, title: title).environment(\.style, style)
            .background { if let fill = head.fill { Capsule().fill(fill.color) } }
            .frame(maxWidth: .infinity, alignment: align == .leading ? .leading : align == .center ? .center : .trailing).padding(.horizontal, 14)
            .alignmentGuide(.top) { $0[VerticalAlignment.center] }.alignmentGuide(.bottom) { $0[VerticalAlignment.center] }
            .allowsHitTesting(false)
    }
    private func dressed(_ style: Style, _ sort: Sort, restless: Bool) -> Style {
        var style = style
        (style.words, style.keys, style.restless) = (sort.text, sort.button, restless)
        return style
    }
    /// The widget with everything that is said for all of its sort filled in.
    private func worn(_ look: Look, _ sort: Sort) -> Widget {
        var worn = widget
        worn.look = look
        worn.options.bar = widget.options.bar.over(sort.bar)
        return worn
    }

    private func handles(_ shape: AnyShape, picked: Bool) -> some View {
        let chrome = studio.seen.chrome, color = chrome.pickColor?.color ?? Color(uiColor: .label), grip = min(60, max(12, chrome.handleSize))
        let pen = StrokeStyle(lineWidth: picked ? max(0.5, chrome.pickLine) : 1, dash: picked ? [] : [4, 4])
        let ink: Color = (chrome.handleFill ?? chrome.pickColor)?.ink.color ?? Color(uiColor: .systemBackground), fill: Color = chrome.handleFill?.color ?? color
        let out: CGFloat = place == .page || place == .endless ? 18 : 0
        return shape.stroke(color.opacity(picked ? 0.95 : 0.4), style: pen)
            .contentShape(.rect)
            .onTapGesture { pick() }
            .gesture(drag(moved: move, ended: drop))
            .overlay(alignment: .bottomTrailing) {
                if picked, place != .tile || widget.tileHeight == nil {
                    Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: grip * 0.42, weight: .bold))
                        .foregroundStyle(ink).frame(width: grip, height: grip).background(fill, in: .circle)
                        .padding(9).contentShape(.rect)
                        .highPriorityGesture(drag(moved: stretch, ended: { _ in }))
                        .offset(x: out, y: out)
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
            guard let page = studio.seen.pages.first(where: { $0.widgets.contains { $0.id == widget.id } }) else { return }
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
            case .main, .spiral, .whirl, .centre, .deck:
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
                    let page = studio.seen.pages.first { $0.widgets.contains { $0.id == widget.id } }
                    startShare = [.main, .spiral, .whirl, .centre, .deck].contains(page?.tile.kind) ? page?.tile.ratio ?? 0.5 : widget.share
                    studio.picked = widget.id
                    // Out of the way of the thing being moved.
                    studio.detent = Studio.small
                }
                // A widget seen from far away moves as far as the finger does.
                let zoom = studio.endless && studio.drawer == nil && (place == .endless || place == .tile) ? studio.camera.zoom : 1
                moved(start ?? rect, CGSize(width: value.translation.width / zoom, height: value.translation.height / zoom))
                let wobble = min(5, max(0, studio.seen.motion.wobble))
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
    /// Next to a terminal that is the whole app.
    var beside: CGRect?
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    @Environment(Dock.self) private var dock
    @Environment(\.style) private var style
    @State private var start: CGPoint?

    var body: some View {
        let on = music.source == .youtube && music.state != .paused && !studio.arranging
        let bounds = CGRect(origin: .zero, size: canvas).insetBy(dx: -2, dy: -2)
        let spot = beside ?? dock.covers.values.first { bounds.contains($0) && min($0.width, $0.height) >= 200 }
        // YouTube asks for at least 200 points each way.
        let side: CGFloat = min(max(200, CGFloat(studio.seen.desk.video)), max(200, canvas.width - 32))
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
