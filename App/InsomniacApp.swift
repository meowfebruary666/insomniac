import SwiftUI

@main
struct InsomniacApp: App {
    @State private var studio = Studio()
    @State private var music = Music()

    var body: some Scene {
        WindowGroup {
            Root()
                .environment(studio)
                .environment(music)
                .onAppear { demo() }
        }
    }

    /// Lets the build server photograph and try the app: `-demo dusk -page 1 -arrange YES -tab theme`, or `-find "a song" -from yt`.
    private func demo() {
        Watch.start()
        let wish = UserDefaults.standard
        guard let name = wish.string(forKey: "demo"), let preset = Preset.all.first(where: { $0.name == name }) else { return }
        Task {
            try? await Task.sleep(for: .seconds(1))
            studio.clear()
            studio.fill()
            if wish.bool(forKey: "more") {
                // Four pages, to see one with neighbours on both sides.
                let first = studio.layout.pages
                studio.clear()
                studio.fill()
                studio.layout.pages += first
            }
            if let kinds = wish.string(forKey: "widgets") {
                studio.clear()
                studio.layout.pages[0].widgets = kinds.split(separator: ",").compactMap { WidgetKind(rawValue: String($0)) }.map { kind in
                    var widget = Widget(kind: kind)
                    widget.look.material = kind.material
                    return widget
                }
            }
            studio.apply(preset)
            if let desktop = Desktop.all.first(where: { $0.id == wish.string(forKey: "desktop") }) { studio.use(desktop) }
            try? await Task.sleep(for: .seconds(0.5))
            studio.go(to: wish.integer(forKey: "page"))
            if let name = wish.string(forKey: "do"), let action = ButtonAction(rawValue: name) { studio.run([Step(action: action)], music) }
            if let query = wish.string(forKey: "find") { await listen(to: query, from: Source(rawValue: wish.string(forKey: "from") ?? "")) }
            // Any lines of the config, to photograph settings that no ready-made look uses.
            if let lines = wish.string(forKey: "config") { studio.layout = Config.apply(lines.replacingOccurrences(of: ";", with: "\n"), to: studio.layout).layout }
            if let name = wish.string(forKey: "scheme"), let scheme = Schemes.all.first(where: { $0.name == name }) { studio.layout.wear(scheme) }
            // What is done after all that, like "menu power".
            if let words = wish.string(forKey: "then") { _ = studio.ordered(words.components(separatedBy: " "), music) }
            // Lines for the terminal, one after the other, and what it said to them.
            if let lines = wish.string(forKey: "type") {
                try? await Task.sleep(for: .seconds(4))
                for line in lines.components(separatedBy: ";;") {
                    Term.type(line)
                    try? await Task.sleep(for: .seconds(line.hasPrefix("search") || line.hasPrefix("more") || line.hasPrefix("play") ? 9 : 3))
                }
                try? await Term.said().write(to: Files.home.appending(path: "report.txt"), atomically: true, encoding: .utf8)
            }
            guard wish.bool(forKey: "arrange") else { return }
            studio.arranging = true
            if let tab = wish.string(forKey: "tab").flatMap(Studio.Tab.init) { studio.tab = tab }
            if let kind = wish.string(forKey: "pick") { studio.picked = studio.layout.widgets.first { $0.kind.rawValue == kind }?.id }
        }
    }
    /// Plays the first full song found and writes down how it went.
    private func listen(to query: String, from source: Source?) async {
        await music.search(query)
        var report = "found \(Source.allCases.map { source in "\(source.rawValue) \(music.found.filter { $0.source == source }.count)" }) \(music.note)\n"
        music.only = Only(source)
        if let row = music.rows(in: .search).first(where: { !$0.track.preview }) {
            music.play(row, in: .search)
            for second in stride(from: 2, through: 40, by: 2) {
                try? await Task.sleep(for: .seconds(2))
                report += "\(second)s \(music.state) \(music.time) of \(music.duration) \(music.track?.title ?? "-") from \(music.source?.rawValue ?? "-") \(music.message ?? "")\n"
                if music.time > 6 { break }
            }
        }
        report += music.engine.log.joined(separator: "\n") + "\n"
        try? report.write(to: Files.home.appending(path: "report.txt"), atomically: true, encoding: .utf8)
    }
}

struct Root: View {
    @Environment(\.scenePhase) private var phase
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music

    var body: some View {
        @Bindable var studio = studio
        let layout = studio.seen
        let style = Style(layout.theme, cover: studio.coverColor)
        ZStack {
            Background(back: (layout.pages[studio.deskIndex].back ?? layout.back).painted(with: studio.coverColor)).modifier(Screened(effects: layout.effects))
            if !layout.effects.fallsFront { Falling(effects: layout.effects) }
            Board()
                .ignoresSafeArea(.keyboard)
                .ignoresSafeArea(.container, edges: layout.chrome.wholeScreen ? .all : [])
            TouchLayer(effect: layout.touch).ignoresSafeArea()
            if let menu = layout.menus.first(where: { $0.id == studio.menu }) { OwnMenuBox(menu: menu).transition(.opacity) }
            if studio.launching { LauncherBox().transition(.opacity) }
            if let popup = studio.popup { PopupBox(popup: popup).transition(.opacity) }
            Toast(chrome: layout.chrome)
            if studio.booting { BootScreen().ignoresSafeArea().transition(.opacity) }
        }
        .animation(.smooth(duration: 0.18), value: studio.launching).animation(.smooth(duration: 0.18), value: studio.menu)
        .environment(\.style, style)
        .environment(\.motion, layout.motion)
        .environment(\.symbols, layout.symbols)
        .environment(\.clips, layout.animations)
        .modifier(RuleRunner())
        .modifier(Around())
        .onAppear { studio.boot() }
        .tint(style.accent.color)
        .statusBarHidden(!layout.chrome.statusBar)
        // Glass picks its light or dark look from this.
        .preferredColorScheme(layout.theme.text.luminance > 0.4 ? .dark : .light)
        .sheet(isPresented: $studio.arranging) { Panel() }
        .onChange(of: studio.layout, initial: true) {
            studio.changed()
            studio.hide(playing: music.playing)
        }
        .onChange(of: layout.widgets.filter { $0.kind == .terminal }.map(\.id)) { _, ids in Term.keep(Set(ids)) }
        .onChange(of: music.playing) { _, playing in studio.hide(playing: playing) }
        .onChange(of: layout.habits, initial: true) { _, new in
            music.habits = new
            UIApplication.shared.isIdleTimerDisabled = new.awake
        }
        .onChange(of: layout.chrome.words, initial: true) { _, new in music.wording = new }
        .task {
            if studio.recovered { music.say(.recovered) }
            try? await Task.sleep(for: .seconds(5))
            studio.opened()
        }
        .onChange(of: phase) {
            studio.away = phase == .inactive
            if phase == .background { studio.opened() }
        }
        .task { await studio.follow(music) }
        .task(id: music.track?.art) { studio.coverColor = await CoverColor.read(music.track?.art) }
    }
}

struct Toast: View {
    let chrome: Chrome
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    @Environment(\.motion) private var motion
    var body: some View {
        let edge = max(0, chrome.messageY)
        GeometryReader { room in
            ZStack {
                if let message = music.message {
                    said(message).id(message)
                        .padding(.horizontal, 24)
                        .offset(x: (chrome.messageX - 0.5) * Double(room.size.width))
                        .transition(motion.forMessages.isEmpty ? .opacity.combined(with: .scale(scale: 0.95)) : .opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: chrome.messageAtBottom ? .bottom : .top)
            .padding(chrome.messageAtBottom ? .bottom : .top, edge)
        }
        .animation(.smooth, value: music.message)
        .allowsHitTesting(false)
        .onChange(of: music.message) { _, new in
            if let new { AccessibilityNotification.Announcement(new).post() }
        }
    }
    private func said(_ message: String) -> some View {
        let box = chrome.messageBox, corners = box.corners ?? chrome.messageCorners
        return Text(message)
            .font(style.body(chrome.messageSize)).foregroundStyle(chrome.messageText?.color ?? style.text).multilineTextAlignment(.center)
            .padding(.horizontal, 18).padding(.vertical, box.padding ?? 12)
            .modifier(Dressed(shape: box.trim.outline(corners), trim: box.trim, material: box.finish ?? chrome.messageFinish, tint: (box.fill ?? chrome.messageFill)?.color ?? style.glass,
                              border: box.border, borderWidth: box.borderWidth, shadow: box.shadow, shadowSize: box.shadowSize))
            .opacity(box.solid)
            .modifier(Moves(plays: motion.forMessages))
    }
}
