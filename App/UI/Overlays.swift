import Combine
import AVFoundation
import SwiftUI

// What lies on top of the pages: the start-up screen, the lock screen, the launcher, pop-ups and the user's own menus.

/// Makes the sounds the user picked. Nothing is heard until there is one.
@MainActor
enum Speaker {
    static var sounds = Sounds()
    private static var made: [String: Data] = [:]
    private static var playing: [AVAudioPlayer] = []

    static func heard(_ when: Heard) {
        guard sounds.on else { return }
        for sound in sounds.list where sound.on && sound.when == when { play(sound) }
    }
    /// One that a button asks for by its name.
    static func asked(_ name: String) {
        guard sounds.on else { return }
        for sound in sounds.list where sound.on && !name.isEmpty && sound.name == name { play(sound) }
    }
    static func play(_ sound: Sound) {
        playing.removeAll { !$0.isPlaying }
        guard playing.count < 12 else { return }
        let player: AVAudioPlayer?
        if sound.tone == .file {
            player = sound.soundFile.isEmpty ? nil : try? AVAudioPlayer(contentsOf: Files.url(sound.soundFile))
        } else {
            let key = "\(sound.tone.rawValue) \(sound.pitch) \(sound.long)"
            if made.count > 40 { made = [:] }
            let data = made[key] ?? sound.tone.wave(pitch: sound.pitch, long: sound.long)
            made[key] = data
            player = try? AVAudioPlayer(data: data)
        }
        guard let player else { return }
        player.enableRate = true
        let varies = 1 + Double.random(in: -0.5...0.5) * min(1, max(0, sound.varies))
        player.rate = Float(min(2, max(0.5, (sound.tone == .file ? sound.pitch : 1) * varies)))
        player.volume = Float(min(1, max(0, sound.loud * sounds.loud)))
        player.play()
        playing.append(player)
    }
}

extension EnvironmentValues { @Entry var symbols = Symbols() }

extension Layout {
    func page(called name: String) -> Page? { pages.first { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame } }
}

/// A whole page of the user's, only to look at.
private struct ShownPage: View {
    let page: Page
    @Environment(Studio.self) private var studio
    var body: some View {
        let size = studio.canvas, places = studio.places(on: page)
        ZStack(alignment: .topLeading) {
            ForEach(page.widgets) { widget in
                if let rect = places[widget.id] { WidgetFrame(widget: widget, canvas: size, rect: rect, place: .page) }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading).allowsHitTesting(false)
    }
}

private extension View {
    /// Its middle goes to a part of the screen.
    func at(_ x: Double, _ y: Double, in size: CGSize) -> some View { position(x: size.width * min(1, max(0, x)), y: size.height * min(1, max(0, y))) }
}

/// What is behind something that lies on top.
private struct Shade: View {
    let dim: Double, blur: Double
    var body: some View {
        ZStack {
            // Apple's blur has one strength, so less of it is less of its colour too.
            if blur > 0 { Rectangle().fill(.ultraThinMaterial).opacity(min(1, blur / 24)) }
            Color.black.opacity(min(1, max(0, dim)))
        }
        .ignoresSafeArea()
    }
}

// MARK: - Start-up screen

struct BootScreen: View {
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    @Environment(\.motion) private var motion
    @State private var began = Date.now

    var body: some View {
        let boot = studio.layout.boot, seconds = min(20, max(0.3, boot.seconds)), page = studio.layout.page(called: boot.page)
        GeometryReader { room in
            ZStack {
                Background(back: (boot.back ?? (boot.show == .page ? page?.back : nil) ?? studio.layout.back).painted(with: studio.coverColor))
                if boot.show == .page, let page { ShownPage(page: page) } else if boot.show != .scene, boot.show != .page {
                    TimelineView(.animation(minimumInterval: 1 / 30)) { context in inside(boot, min(1, context.date.timeIntervalSince(began) / seconds / 0.86)) }
                        .modifier(Boxed(box: boot.surface))
                        .modifier(Moves(plays: motion.boot))
                        .at(boot.x, boot.y, in: room.size)
                }
            }
        }
        .contentShape(.rect)
        .onTapGesture { if boot.skips { studio.booted() } }
        .task {
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { studio.booted() }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(boot.name)
    }
    @ViewBuilder private func inside(_ boot: Boot, _ part: Double) -> some View {
        let text = Facts.fill(boot.text, studio.facts(music)), wide = min(boot.width, max(40, studio.canvas.width - 32))
        switch boot.show {
        case .log:
            let lines = text.components(separatedBy: "\n"), shown = Int((part * Double(lines.count)).rounded(.up))
            VStack(alignment: boot.align == .center ? .center : boot.align == .leading ? .leading : .trailing, spacing: 4) {
                ForEach(Array(lines.enumerated()), id: \.offset) { at, line in
                    HStack(spacing: 6) {
                        // "[ ok ]" is green and anything else in there is not.
                        if line.hasPrefix("["), let end = line.firstIndex(of: "]") {
                            let sign = String(line[...end])
                            Text(sign).font(Fonts.make("iosevka", 14 * boot.look.size, 0.2)).foregroundStyle((sign.contains("ok") ? studio.layout.palette.green : studio.layout.palette.red).color)
                            said(boot, String(line[line.index(after: end)...]).trimmingCharacters(in: .whitespaces))
                        } else { said(boot, line) }
                    }
                    .opacity(at < shown ? 1 : 0)
                }
            }
            .frame(width: wide, alignment: boot.align == .center ? .center : boot.align == .leading ? .leading : .trailing)
        case .logo: said(boot, boot.art.isEmpty ? Self.cat : boot.art, lines: nil).fixedSize().opacity(min(1, part * 3))
        case .bar:
            VStack(spacing: 18) {
                if !boot.name.isEmpty { Words(own: boot.look, text: boot.name, size: 26, weight: 0.3, titled: true) }
                Bar(look: boot.barLook, value: part, enabled: false).frame(width: wide)
            }
        case .typed: said(boot, String(text.prefix(Int(part * Double(text.count)))) + (part < 1 ? "▌" : ""), lines: nil).frame(width: wide, alignment: .leading)
        default: EmptyView()
        }
    }
    private func said(_ boot: Boot, _ text: String, lines: Int? = 1) -> some View {
        var look = boot.look
        look.font = look.font ?? "iosevka"
        return Words(own: look, text: text, size: 14, lines: lines)
    }
    private static let cat = " /\\_/\\\n( o.o )\n > ^ <"
}

// MARK: - Lock screen

/// Lies under YouTube's picture, which has to stay in view while it plays.
struct LockScreen: View {
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    @Environment(\.motion) private var motion
    @State private var typed = ""
    @State private var wrong = 0
    @State private var pushed = 0.0
    @State private var size = CGSize(width: 200, height: 100)
    @FocusState private var typing: Bool

    var body: some View {
        let lock = studio.seen.lock, page = studio.seen.page(called: lock.page)
        let back = lock.back ?? (lock.show == .page ? page?.back ?? studio.seen.back : nil)
        GeometryReader { room in
            ZStack {
                if let back { Background(back: back.painted(with: studio.coverColor)) }
                Shade(dim: lock.dim, blur: back == nil ? lock.blur : 0)
                if lock.show == .page, let page { ShownPage(page: page) }
                TimelineView(.animation(minimumInterval: lock.show == .bounce ? 1 / 60 : 1)) { context in
                    let box = words(lock, context.date).modifier(Boxed(box: lock.surface)).modifier(Moves(plays: motion.lock))
                    if lock.show == .bounce {
                        box.onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
                            .position(bounced(context.date, room.size, lock.bounce))
                    } else if lock.show == .clock || lock.show == .cover { box.at(lock.x, lock.y, in: room.size) }
                }
                foot(lock).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 48)
            }
        }
        .offset(y: -pushed)
        .contentShape(.rect)
        .onTapGesture { if lock.with == .touch { studio.unlock() } else { typing = lock.with == .word } }
        .gesture(LongPressGesture(minimumDuration: 0.7).onEnded { _ in studio.unlock() }, isEnabled: lock.with == .hold)
        .gesture(DragGesture().onChanged { pushed = max(0, -$0.translation.height) }.onEnded { drag in
            if -drag.predictedEndTranslation.height > studio.canvas.height * 0.3 { studio.unlock() } else { withAnimation(.smooth) { pushed = 0 } }
        }, isEnabled: lock.with == .slide)
        .accessibilityAction(.escape) { studio.unlock() }
        .accessibilityAction(named: "Unlock") { studio.unlock() }
    }
    @ViewBuilder private func words(_ lock: Lock, _ date: Date) -> some View {
        let facts = studio.facts(music, date)
        VStack(spacing: 6) {
            if lock.show == .cover, let art = music.track?.art { Art(address: art).frame(width: 220, height: 220).clipShape(.rect(cornerRadius: style.radius)).padding(.bottom, 10) }
            if !lock.big.isEmpty { Words(own: lock.bigLook, text: Facts.fill(lock.big, facts), size: 17, weight: 0.3, titled: true).minimumScaleFactor(0.4) }
            if !lock.small.isEmpty { Words(own: lock.smallLook, text: Facts.fill(lock.small, facts), size: 17, lines: nil) }
            if lock.song, let track = music.track { Words(own: lock.songLook, text: "\(track.title) – \(track.artist)", size: 15, color: style.dim, lines: 2).padding(.top, 8) }
        }
        .multilineTextAlignment(.center).frame(maxWidth: max(80, studio.canvas.width - 40)).fixedSize(horizontal: lock.show == .bounce, vertical: true)
    }
    @ViewBuilder private func foot(_ lock: Lock) -> some View {
        VStack(spacing: 12) {
            if lock.with == .word {
                TextField("", text: $typed).focused($typing).multilineTextAlignment(.center).autocorrectionDisabled().textInputAutocapitalization(.never).submitLabel(.go)
                    .font(style.body(17)).foregroundStyle(style.text).padding(.vertical, 12).padding(.horizontal, 18).frame(width: 220)
                    .background { if lock.field.isPlain { Capsule().fill(style.text.opacity(0.14)) } }
                    .modifier(Boxed(box: lock.field, padding: 0, radius: 24))
                    .modifier(Shaken(times: Double(wrong))).animation(.linear(duration: 0.4), value: wrong)
                    .onSubmit { if lock.opens(with: typed) { studio.unlock() } else { (typed, wrong, typing) = ("", wrong + 1, true) } }
                    .accessibilityLabel("The word")
            }
            let said = wrong > 0 && !lock.wrong.isEmpty ? lock.wrong : lock.hint
            if !said.isEmpty { Words(own: lock.hintLook, text: said, size: 15, lines: nil).multilineTextAlignment(.center) }
        }
        .padding(.horizontal, 24)
    }
    /// Like the logo on old DVD players.
    private func bounced(_ date: Date, _ room: CGSize, _ speed: Double) -> CGPoint {
        let time = date.timeIntervalSinceReferenceDate * 40 * min(6, max(0.1, speed))
        func there(_ length: Double, _ own: Double, _ by: Double) -> Double {
            let way = max(1, length - own), at = (time * by).truncatingRemainder(dividingBy: way * 2)
            return own / 2 + (at < way ? at : way * 2 - at)
        }
        return CGPoint(x: there(room.width, size.width, 1), y: there(room.height, size.height, 0.83))
    }
    private struct Shaken: GeometryEffect {
        var times: Double
        var animatableData: Double { get { times } set { times = newValue } }
        func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: sin(times * .pi * 4) * 9, y: 0)) }
    }
}

// MARK: - Launcher

struct LauncherBox: View {
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    @Environment(\.motion) private var motion
    @State private var text = ""
    @FocusState private var typing: Bool

    fileprivate struct Hit: Identifiable {
        let id: String
        let symbol: String, name: String, kind: String
        let go: @MainActor () -> Void
    }

    var body: some View {
        let look = studio.seen.launcher, hits = found(look)
        ZStack {
            Shade(dim: look.dim, blur: look.blur).onTapGesture { studio.launching = false }.accessibilityLabel("Close").accessibilityAddTraits(.isButton)
            GeometryReader { room in
                let wide = min(max(160, look.width), Double(room.size.width) - 24)
                VStack(spacing: 8) {
                    if look.below { list(hits, look, high: room.size.height * 0.5) }
                    field(look, hits)
                    if !look.below { list(hits, look, high: room.size.height * 0.5) }
                }
                .modifier(Panelled(box: look.surface, padding: 10, radius: 22))
                .frame(width: wide)
                .modifier(Moves(plays: motion.launcher))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .offset(x: (look.x - 0.5) * (Double(room.size.width) - wide), y: look.y * Double(room.size.height))
            }
        }
        .onAppear { typing = true }
        .accessibilityAction(.escape) { studio.launching = false }
    }
    private func field(_ look: Launcher, _ hits: [Hit]) -> some View {
        HStack(spacing: 10) {
            if !look.prompt.isEmpty { Text(look.prompt).foregroundStyle(style.accent.color) } else { Image(systemName: "magnifyingglass").foregroundStyle(style.dim).accessibilityHidden(true) }
            TextField(look.empty, text: $text, prompt: Text(look.empty).foregroundStyle(style.dim)).focused($typing).autocorrectionDisabled().textInputAutocapitalization(.never).submitLabel(.go)
                .onSubmit { if let hit = hits.first { go(hit) } }
        }
        .font(style.body(17)).foregroundStyle(style.text).padding(.horizontal, 13).frame(minHeight: 46)
        .background { if look.field.isPlain { RoundedRectangle(cornerRadius: 13).fill(style.text.opacity(0.08)) } }
        .modifier(Boxed(box: look.field, padding: 0))
    }
    private func list(_ hits: [Hit], _ look: Launcher, high: Double) -> some View {
        ScrollView {
            VStack(spacing: 2) {
                ForEach(hits) { hit in
                    Button { go(hit) } label: {
                        HStack(spacing: 12) {
                            if look.symbols { Glyph(name: hit.symbol, size: 16).frame(width: 24).accessibilityHidden(true) }
                            Text(hit.name).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                            if look.kinds { Words(own: look.kindLook, text: hit.kind, size: 12.5) }
                        }
                        .font(style.body(16)).foregroundStyle(style.text).padding(.horizontal, 13).frame(minHeight: 44)
                        .background { if hit.id == hits.first?.id, !text.isEmpty { RoundedRectangle(cornerRadius: 11).fill(style.accent.color.opacity(0.22)) } }
                        .modifier(Boxed(box: look.row, padding: 0)).contentShape(.rect)
                    }
                    .buttonStyle(Press())
                }
            }
        }
        .frame(maxHeight: high).fixedSize(horizontal: false, vertical: true).scrollBounceBehavior(.basedOnSize)
    }
    private func go(_ hit: Hit) {
        studio.launching = false
        hit.go()
    }

    private func found(_ look: Launcher) -> [Hit] {
        let layout = studio.layout, studio = studio, music = music
        let text = text.trimmingCharacters(in: .whitespaces), words = text.lowercased().split(separator: " ").map(String.init), most = Int(min(40, max(1, look.rows)))
        var first: [Hit] = [], all: [Hit] = []
        func add(_ symbol: String, _ name: String, _ kind: String, _ go: @escaping @MainActor () -> Void) { all.append(Hit(id: "\(all.count) \(kind) \(name)", symbol: symbol, name: name, kind: kind, go: go)) }
        func does(_ action: ButtonAction, _ name: String = "") -> @MainActor () -> Void { { studio.run([Step(action: action, name: name)], music) } }
        // "theme.radius = 4"
        if look.settings, text.contains("="), let path = text.split(separator: "=").first?.trimmingCharacters(in: .whitespaces), path.contains(".") {
            first.append(Hit(id: "set", symbol: "slider.horizontal.3", name: text, kind: "set it", go: does(.set, text)))
        }
        if look.pages {
            for (at, page) in layout.pages.enumerated() { add(page.drawer ? "tray" : "rectangle.portrait", page.name, page.drawer ? "drawer" : "page") { studio.go(to: at) } }
            for menu in layout.menus { add("circle.grid.2x2", menu.name, "menu", does(.menu, menu.name)) }
        }
        if look.actions { for action in ButtonAction.allCases where [.nothing, .amount].contains(action.need) && action != .launcher { add(action.icon, action.name, "do it", does(action)) } }
        guard !words.isEmpty else { return Array(all.prefix(most)) }
        if look.songs {
            var known: Set<String> = []
            for library in [Library.queue, .liked, .recent, .search] {
                for row in music.rows(in: library) where known.insert("\(row.track.title) \(row.track.artist)").inserted { add("music.note", "\(row.track.title) – \(row.track.artist)", "song") { music.play(row, in: library) } }
            }
        }
        if look.looks {
            for scheme in Schemes.all { add("swatchpalette", scheme.name, "colours", does(.scheme, scheme.name)) }
            for preset in Preset.all { add("paintpalette", preset.name, "theme", does(.theme, preset.name)) }
            for desktop in Desktop.all { add("macwindow", desktop.like, "desktop", does(.desktop, desktop.id)) }
            for set in Clips.sets { add("wand.and.stars", set.name, "animations", does(.moves, set.name)) }
            for setup in studio.setups { add("bookmark", setup.name, "my setup", does(.setup, setup.name)) }
            for mood in layout.moods { add("moon.stars", mood.name, "for a moment", does(.mood, mood.name)) }
        }
        var scored = all.compactMap { hit in Finding.fits(hit.name, words).map { ($0, hit) } }
        if look.settings, text.count > 2 {
            for entry in Config.entries(layout) where !entry.label.isEmpty && !entry.section.hasPrefix("pages.") {
                let name = Config.title(entry.section, layout) + " · " + entry.label
                guard let fits = Finding.fits(name, words) else { continue }
                scored.append((fits + 1500, Hit(id: entry.path, symbol: "slider.horizontal.3", name: name, kind: "setting") {
                    studio.finding = entry.path
                    studio.tab = .all
                    studio.arranging = true
                }))
            }
        }
        let best = scored.sorted { $0.0 < $1.0 }.map(\.1)
        var out = Array((first + best).prefix(max(1, most - (look.songs ? 1 : 0))))
        if look.songs {
            out.append(Hit(id: "search", symbol: "magnifyingglass", name: text, kind: "search for songs") {
                studio.run([Step(action: .search)], music)
                Task { await music.search(text) }
            })
        }
        return out
    }
}
/// Glass, unless the user gave it something else.
private struct Panelled: ViewModifier {
    let box: Surface
    var padding = 14.0
    var radius = 22.0
    @Environment(\.style) private var style
    func body(content: Content) -> some View {
        if box.isPlain { content.padding(padding).glassEffect(.regular.tint(style.glass), in: .rect(cornerRadius: radius)) } else { content.modifier(Boxed(box: box, padding: padding, radius: radius)) }
    }
}

// MARK: - The user's own menus

struct OwnMenuBox: View {
    let menu: OwnMenu
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    @Environment(\.motion) private var motion

    var body: some View {
        ZStack {
            Shade(dim: menu.dim, blur: menu.blur).onTapGesture { studio.menu = nil }.accessibilityLabel("Close").accessibilityAddTraits(.isButton)
            GeometryReader { room in
                let at = menu.atMouse ? studio.finger : (x: menu.x, y: menu.y)
                Held(spot: CGPoint(x: Double(room.size.width) * at.x, y: Double(room.size.height) * at.y)) { shape(room.size).modifier(Moves(plays: motion.ownMenu)) }
            }
            .padding(12)
        }
        .accessibilityAction(.escape) { studio.menu = nil }
    }
    @ViewBuilder private func shape(_ room: CGSize) -> some View {
        let gap = max(0, menu.gap), side = max(24, menu.size)
        switch menu.shape {
        case .ring:
            let wide = (menu.reach + side) * 2
            ZStack {
                if !menu.middle.isEmpty { Glyph(name: menu.middle, size: side * 0.6).foregroundStyle(style.text) }
                ForEach(Array(menu.items.enumerated()), id: \.element.id) { n, item in
                    let spot = menu.spot(n)
                    entry(item) { VStack(spacing: 2) { face(item, side * 0.34); name(item, side * 0.18) }.frame(width: side, height: side) }
                        .modifier(Entry(box: menu.each, round: true)).offset(x: spot.x, y: spot.y)
                }
            }
            .frame(width: wide, height: wide)
        case .list:
            VStack(alignment: .leading, spacing: gap / 2) {
                title
                ForEach(menu.items) { item in
                    entry(item) { HStack(spacing: 12) { face(item, side * 0.32).frame(width: side * 0.5); name(item, 16) }.frame(minWidth: 160, minHeight: max(44, side * 0.7), alignment: .leading).padding(.horizontal, 8) }
                        .modifier(Boxed(box: menu.each, padding: 0))
                }
            }
            .modifier(Panelled(box: menu.surface))
        case .row, .grid:
            let most = max(1, Int((Double(room.width) - 28 + gap) / (side + gap))), columns = min(most, menu.shape == .row ? max(1, menu.items.count) : Int(max(1, menu.columns)))
            VStack(spacing: gap) {
                title
                Grid(horizontalSpacing: gap, verticalSpacing: gap) {
                    ForEach(Array(stride(from: 0, to: menu.items.count, by: columns)), id: \.self) { start in
                        GridRow {
                            ForEach(menu.items[start..<min(menu.items.count, start + columns)]) { item in
                                entry(item) { VStack(spacing: 5) { face(item, side * 0.36); name(item, max(10, side * 0.2)) }.frame(width: side, height: max(44, side)) }
                                    .modifier(Boxed(box: menu.each, padding: 0))
                            }
                        }
                    }
                }
            }
            .modifier(Panelled(box: menu.surface))
        }
    }
    @ViewBuilder private var title: some View { if !menu.title.isEmpty { Text(menu.title).font(style.title(17)).foregroundStyle(style.text).padding(.horizontal, 8) } }
    @ViewBuilder private func face(_ item: MenuItem, _ size: Double) -> some View {
        if menu.symbols || item.name.isEmpty { Glyph(name: item.symbol ?? item.steps.first?.action.icon ?? "circle", size: size).accessibilityHidden(!item.name.isEmpty) }
    }
    @ViewBuilder private func name(_ item: MenuItem, _ size: Double) -> some View {
        if menu.names, !item.name.isEmpty { Text(item.name).font(Fonts.make(style.bodyFont, size, 0.2)).lineLimit(1).minimumScaleFactor(0.5) }
    }
    private func entry(_ item: MenuItem, @ViewBuilder _ inside: () -> some View) -> some View {
        Button {
            if !menu.stays { studio.menu = nil }
            studio.run(item.steps, music)
        } label: { inside().foregroundStyle(style.text).contentShape(.rect) }
        .buttonStyle(Press()).accessibilityLabel(item.name)
    }
    private struct Entry: ViewModifier {
        let box: Surface
        let round: Bool
        @Environment(\.style) private var style
        func body(content: Content) -> some View { if box.isPlain { content.glassEffect(.regular.tint(style.glass).interactive(), in: .circle) } else { content.modifier(Boxed(box: box, padding: 0, radius: 200)) } }
    }
    /// Around a spot, and never over the edge of the screen.
    private struct Held: SwiftUI.Layout {
        let spot: CGPoint
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { proposal.replacingUnspecifiedDimensions() }
        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            for view in subviews {
                let size = view.sizeThatFits(ProposedViewSize(bounds.size))
                func held(_ at: CGFloat, _ own: CGFloat, _ all: CGFloat) -> CGFloat { own >= all ? all / 2 : min(max(own / 2, at), all - own / 2) }
                view.place(at: CGPoint(x: bounds.minX + held(spot.x, size.width, bounds.width), y: bounds.minY + held(spot.y, size.height, bounds.height)), anchor: .center, proposal: ProposedViewSize(bounds.size))
            }
        }
    }
}

// MARK: - Pop-ups

struct PopupBox: View {
    let popup: Studio.Popup
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    @Environment(\.motion) private var motion

    var body: some View {
        let look = studio.seen.popups, wide = min(max(40, look.width), max(80, studio.canvas.width - 60))
        GeometryReader { room in
            (look.down ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 14))) { inside(look, wide) }
                .modifier(Panelled(box: look.surface))
                .modifier(Moves(plays: motion.popup))
                .frame(maxWidth: room.size.width - 24)
                .at(look.x, look.y, in: room.size)
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
    @ViewBuilder private func inside(_ look: Popups, _ wide: Double) -> some View {
        switch popup {
        case .volume(let part):
            let number = "\(Int((part * 100).rounded()))"
            if look.show == .ring {
                ZStack {
                    Circle().stroke((look.barLook.track?.color ?? style.text.opacity(0.2)), lineWidth: look.barLook.thickness)
                    Circle().trim(from: 0, to: part).stroke((look.barLook.fill ?? style.accent).color, style: StrokeStyle(lineWidth: look.barLook.thickness, lineCap: .round)).rotationEffect(.degrees(-90))
                    VStack(spacing: 4) { sign(look, part); Words(own: look.text, text: number, size: 17, weight: 0.3) }
                }
                .frame(width: wide * 0.5, height: wide * 0.5)
            } else {
                sign(look, part)
                switch look.show {
                case .number: Words(own: look.text, text: number, size: 30, weight: 0.4)
                case .column:
                    let bar = look.barLook, thick = max(6, bar.thickness * 2)
                    ZStack(alignment: .bottom) {
                        Capsule().fill(bar.track?.color ?? style.text.opacity(0.2))
                        Capsule().fill((bar.fill ?? style.accent).color).frame(height: max(thick, wide * 0.5 * part))
                    }
                    .frame(width: thick, height: wide * 0.5)
                default:
                    Bar(look: line(look), value: part, enabled: false).frame(width: wide * 0.7)
                    if look.words { Words(own: look.text, text: number, size: 15).frame(minWidth: 28) }
                }
            }
        case .song:
            if look.cover, let art = music.track?.art { Art(address: art).frame(width: 54, height: 54).clipShape(.rect(cornerRadius: 12)) }
            text(look, look.songText)
        case .page:
            if look.symbol { Glyph(name: "rectangle.portrait", size: look.symbolSize).foregroundStyle(style.text) }
            text(look, look.pageText)
        case .look:
            if look.symbol { Glyph(name: "paintpalette", size: look.symbolSize).foregroundStyle(style.text) }
            text(look, look.lookText)
        }
    }
    private func line(_ look: Popups) -> BarLook {
        var bar = look.barLook
        bar.knobSize = 0
        bar.knobText = ""
        bar.fill = bar.fill ?? style.accent
        if look.show == .blocks { bar.style = .blocks; bar.pieces = min(bar.pieces, 16) }
        if look.show == .letters { bar.style = .letters }
        return bar
    }
    @ViewBuilder private func sign(_ look: Popups, _ part: Double) -> some View {
        if look.symbol { Glyph(name: part == 0 ? "speaker.slash.fill" : part < 0.5 ? "speaker.wave.1.fill" : "speaker.wave.3.fill", size: look.symbolSize).foregroundStyle(style.text) }
    }
    private func text(_ look: Popups, _ words: String) -> some View { Words(own: look.text, text: Facts.fill(words, studio.facts(music)), size: 15, weight: 0.2, lines: 3) }
}

/// Watches for what pop-ups and sounds wait for, and for the moment the lock comes by itself.
struct Around: ViewModifier {
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    @State private var likes: Int?

    func body(content: Content) -> some View {
        content
            .onChange(of: studio.seen.sounds, initial: true) { _, new in Speaker.sounds = new }
            .onAppear { Speaker.heard(.opens) }
            .onChange(of: music.queue.current?.id) { _, id in
                guard id != nil else { return }
                Speaker.heard(.song)
                if studio.seen.popups.song { studio.pop(.song) }
            }
            .onChange(of: music.playing) { _, plays in
                Speaker.heard(plays ? .plays : .pauses)
                studio.touched = .now
            }
            .onChange(of: music.liked.count, initial: true) { _, count in
                if let likes, count > likes { Speaker.heard(.liked) }
                likes = count
            }
            .onChange(of: music.message) { _, new in if new != nil { Speaker.heard(.message) } }
            .onChange(of: studio.pageIndex) {
                Speaker.heard(.page)
                if studio.seen.popups.page { studio.pop(.page) }
            }
            .onChange(of: studio.layout.palette.name + studio.layout.theme.name) { if studio.seen.popups.look { studio.pop(.look) } }
            .onReceive(AVAudioSession.sharedInstance().publisher(for: \.outputVolume).dropFirst().receive(on: DispatchQueue.main)) { part in if studio.seen.popups.volume { studio.pop(.volume(Double(part))) } }
            .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidChangeNotification)) { _ in Speaker.heard(.key) }
            .onReceive(NotificationCenter.default.publisher(for: UITextView.textDidChangeNotification)) { _ in Speaker.heard(.key) }
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(2))
                    let lock = studio.seen.lock
                    guard lock.after > 0, !studio.locked, !studio.arranging, lock.playing || !music.playing, -studio.touched.timeIntervalSinceNow > lock.after * 60 else { continue }
                    studio.lock()
                }
            }
    }
}
