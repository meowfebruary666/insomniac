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

    /// Lets the build server photograph the app: `-demo dusk -page 1 -arrange YES`.
    private func demo() {
        let wish = UserDefaults.standard
        guard let name = wish.string(forKey: "demo"), let preset = Preset.all.first(where: { $0.name == name }) else { return }
        Task {
            try? await Task.sleep(for: .seconds(1))
            studio.fill()
            studio.apply(preset)
            studio.go(to: wish.integer(forKey: "page"))
            studio.arranging = wish.bool(forKey: "arrange")
        }
    }
}

struct Root: View {
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music

    var body: some View {
        @Bindable var studio = studio
        let layout = studio.layout
        let style = Style(layout.theme, cover: studio.coverColor)
        ZStack {
            Background(back: studio.back)
            Board()
                .ignoresSafeArea(.keyboard)
                .ignoresSafeArea(.container, edges: layout.chrome.wholeScreen ? .all : [])
            TouchLayer(effect: layout.touch).ignoresSafeArea()
            Toast(chrome: layout.chrome)
        }
        .environment(\.style, style)
        .tint(style.accent.color)
        .statusBarHidden(!layout.chrome.statusBar)
        // Glass picks its light or dark look from this.
        .preferredColorScheme(layout.theme.text.luminance > 0.4 ? .dark : .light)
        .sheet(isPresented: $studio.arranging) { Panel() }
        .onChange(of: layout) { studio.changed() }
        .onChange(of: layout.chrome.words, initial: true) { _, new in music.wording = new }
        .task(id: music.track?.art) { studio.coverColor = await CoverColor.read(music.track?.art) }
    }
}

struct Toast: View {
    let chrome: Chrome
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    var body: some View {
        ZStack {
            if let message = music.message {
                Text(message)
                    .font(style.body(15)).foregroundStyle(chrome.messageText?.color ?? style.text).multilineTextAlignment(.center)
                    .padding(.horizontal, 18).padding(.vertical, 12)
                    .modifier(Backing(material: chrome.messageFinish, tint: chrome.messageFill?.color ?? style.glass, shape: AnyShape(.rect(cornerRadius: 22))))
                    .padding(.horizontal, 24)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: chrome.messageAtBottom ? .bottom : .top)
        .padding(.vertical, 10)
        .animation(.smooth, value: music.message)
        .allowsHitTesting(false)
        .onChange(of: music.message) { _, new in
            if let new { AccessibilityNotification.Announcement(new).post() }
        }
    }
}
