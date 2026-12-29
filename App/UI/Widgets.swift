import SwiftUI
import WebKit

struct WidgetBody: View {
    let widget: Widget
    var body: some View {
        switch widget.kind {
        case .search: SearchWidget(widget: widget)
        case .songs: SongsWidget(widget: widget)
        case .player: PlayerWidget(widget: widget)
        case .cover: CoverWidget(widget: widget)
        case .title: TitleWidget(widget: widget)
        case .lyrics: LyricsWidget(widget: widget)
        case .controls: ControlsWidget(widget: widget)
        case .button: ButtonWidget(widget: widget)
        case .seek: SeekWidget(widget: widget)
        case .volume: VolumeBar(look: widget.options.bar).padding(.horizontal, 14 * widget.look.padding)
        case .shelf: ShelfWidget(widget: widget)
        case .text: TextWidget(widget: widget)
        case .picture: PictureWidget(widget: widget)
        case .clock: ClockWidget(widget: widget)
        case .cat: CatWidget(widget: widget)
        case .panel: PanelWidget(widget: widget)
        case .code: CodeWidget(code: widget.options.code).id(widget.options.code)
        }
    }
}

private extension Options {
    var alignment: Alignment { align == .leading ? .leading : align == .center ? .center : .trailing }
    var side: HorizontalAlignment { align == .leading ? .leading : align == .center ? .center : .trailing }
    var lines: TextAlignment { align == .leading ? .leading : align == .center ? .center : .trailing }
}

func clock(_ seconds: Double) -> String {
    let all = Int(max(0, seconds.isFinite ? seconds : 0))
    return all >= 3600 ? String(format: "%d:%02d:%02d", all / 3600, all / 60 % 60, all % 60) : String(format: "%d:%02d", all / 60, all % 60)
}

/// A song's picture.
struct Art: View {
    let address: String?
    var body: some View {
        // Laid over a clear view, so a wide thumbnail keeps the square.
        Color.clear.overlay {
            AsyncImage(url: address.flatMap { URL(string: $0) }) { $0.resizable().scaledToFill() } placeholder: {
                ZStack {
                    Rectangle().fill(.quaternary)
                    Image(systemName: "music.note").foregroundStyle(.secondary)
                }
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

// MARK: - Finding songs

private struct SearchWidget: View {
    let widget: Widget
    @Environment(Music.self) private var music
    @Environment(Studio.self) private var studio
    @Environment(\.style) private var style
    @State private var query = ""
    @FocusState private var typing: Bool

    var body: some View {
        let typed = widget.options.texts["typed"] ?? TextLook()
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(style.icon.opacity(0.7))
            ZStack(alignment: .leading) {
                if query.isEmpty { Words(widget: widget, part: "placeholder", text: widget.word("placeholder"), size: 17, color: style.dim).allowsHitTesting(false) }
                TextField("", text: $query)
                    .font(Fonts.make(typed.font ?? style.bodyFont, 17 * style.scale * typed.size, style.bold + typed.bold))
                    .foregroundStyle(typed.color?.color ?? style.text)
                    .focused($typing).submitLabel(.search).autocorrectionDisabled()
                    .onSubmit(go)
                    .accessibilityLabel(widget.word("placeholder"))
            }
            if music.searching { ProgressView().tint(style.icon) } else if !query.isEmpty {
                Button { query = ""; typing = true } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(style.icon.opacity(0.6)).frame(width: 32, height: 44).contentShape(.rect) }
                    .buttonStyle(.plain).accessibilityLabel("Clear")
            }
        }
        .font(.system(size: 17 * style.scale, weight: .medium))
        .padding(.horizontal, 18 * widget.look.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(.rect)
        .onTapGesture { typing = true }
    }
    private func go() {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        if !studio.layout.widgets.contains(where: { $0.kind == .songs }) { music.say(.needList) }
        studio.show(.songs)
        Task { await music.search(query) }
    }
}

private struct SongsWidget: View {
    let widget: Widget
    @Environment(Music.self) private var music
    @Environment(\.style) private var style

    var body: some View {
        let list = widget.options.list ?? music.shelf
        let rows = music.rows(in: list)
        let pad = 14 * widget.look.padding
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Words(widget: widget, part: "heading", text: widget.word(list.rawValue), size: 20, weight: 0.3, titled: true)
                Spacer(minLength: 8)
                if list == .search, widget.options.showFilter, !music.found.isEmpty { filter }
            }
            .padding(.horizontal, pad + 4)
            if let note = note(list, empty: rows.isEmpty) {
                Words(widget: widget, part: "note", text: note, color: style.dim, lines: nil).padding(.horizontal, pad + 4)
            }
            ScrollView {
                LazyVStack(spacing: widget.options.rowGap) { ForEach(rows) { SongRow(widget: widget, row: $0, list: list) } }
                    .padding(.horizontal, pad - 6).padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
            // A list that fits lets the swipe through to the pages.
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.top, 14 * widget.look.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var filter: some View {
        Menu {
            Button("both") { music.only = nil }
            ForEach(Source.allCases) { source in Button(source.name) { music.only = source } }
        } label: {
            HStack(spacing: 4) {
                Words(widget: widget, part: "filter", text: music.only?.name ?? "both", size: 14, color: style.dim)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(style.icon.opacity(0.7))
            }
            .frame(minHeight: 32).contentShape(.rect)
        }
        .accessibilityLabel("Source")
    }
    private func note(_ list: Library, empty: Bool) -> String? {
        if list == .search {
            if music.searching { return music.words(.searching) }
            if !music.note.isEmpty { return music.note }
            return empty ? music.words(.searchFirst) : nil
        }
        guard empty else { return nil }
        return music.words(list == .liked ? .noLiked : list == .recent ? .noRecent : .noQueue)
    }
}

private struct SongRow: View {
    let widget: Widget
    let row: Music.Row
    let list: Library
    @Environment(Music.self) private var music
    @Environment(\.style) private var style

    var body: some View {
        let options = widget.options
        let track = row.track
        let on = music.track?.id == track.id && list != .queue
        let side = 46 * options.rowSize * style.scale
        let liked = music.isLiked(track)
        HStack(spacing: 4) {
            Button { music.play(row, in: list) } label: {
                HStack(spacing: 12) {
                    if options.showArt { Art(address: track.thumb).frame(width: side, height: side).clipShape(.rect(cornerRadius: options.artRadius ?? 10)) }
                    VStack(alignment: .leading, spacing: 2) {
                        Words(widget: widget, part: "title", text: track.title, size: 16, weight: 0.23, titled: true, color: on ? style.accent.color : nil)
                        Words(widget: widget, part: "artist", text: track.artist, size: 14, color: style.dim)
                    }
                    Spacer(minLength: 0)
                    Words(widget: widget, part: "time", text: track.preview ? "preview" : clock(track.duration), size: 13, color: style.dim).monospacedDigit()
                }
                .padding(6 * options.rowSize).contentShape(.rect)
            }
            .buttonStyle(Press())
            .accessibilityHint(track.preview ? "SoundCloud only plays 30 seconds of this song in other apps" : track.source.name)
            Key(widget, "like", normal: liked ? "heart.fill" : "heart", active: liked, size: 34) { music.toggleLike(track) }
        }
        .padding(.trailing, 6)
        .background { if on { RoundedRectangle(cornerRadius: max(0, options.rowCorners)).fill(options.highlight?.color ?? style.text.opacity(0.1)) } }
        .contextMenu {
            Button("Add to up next", systemImage: "text.append") { music.add(track) }
            Button(liked ? "Remove from liked" : "Like", systemImage: liked ? "heart.slash" : "heart") { music.toggleLike(track) }
            if let entry = row.entry { Button("Remove from up next", systemImage: "trash", role: .destructive) { music.remove(entry) } }
            if let url = URL(string: track.url) { ShareLink(item: url) }
        }
    }
}

private struct ShelfWidget: View {
    let widget: Widget
    @Environment(Music.self) private var music
    @Environment(Studio.self) private var studio
    @Environment(\.style) private var style

    var body: some View {
        let shown = Library.allCases.filter { widget.options.buttons[$0.rawValue]?.hidden != true }
        HStack(spacing: 4) {
            ForEach(shown) { item in
                let own = widget.options.buttons[item.rawValue] ?? ButtonLook()
                let on = music.shelf == item
                let shape = AnyShape(.rect(cornerRadius: max(6, style.radius - 5)))
                let normal = on ? style.accent.color : style.icon.opacity(0.75)
                Button {
                    music.shelf = item
                    studio.show(.songs)
                } label: {
                    VStack(spacing: 2) {
                        Glyph(name: own.symbol ?? item.icon, size: 16 * style.scale * own.size).foregroundStyle(own.color?.color ?? normal).frame(height: 20 * style.scale * own.size)
                        Words(widget: widget, part: on ? "on" : "off", text: widget.word(item.rawValue), size: 11, weight: 0.23, color: own.color?.color ?? normal).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(Press())
                .background { if let fill = own.fill?.color ?? (on ? widget.options.highlight?.color ?? style.text.opacity(0.12) : nil) { shape.fill(fill) } }
                .overlay { if let border = own.border { shape.stroke(border.color, lineWidth: own.borderWidth).allowsHitTesting(false) } }
                .accessibilityLabel(widget.word(item.rawValue)).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(5 * widget.look.padding)
    }
}

// MARK: - The song that is on

private struct PlayerWidget: View {
    let widget: Widget
    @Environment(Music.self) private var music
    @Environment(\.style) private var style

    var body: some View {
        GeometryReader { geometry in
            let height = geometry.size.height
            let key = min(44, height * 0.6) * style.scale
            let liked = music.track.map(music.isLiked) ?? false
            HStack(spacing: 10) {
                if widget.options.showArt { Art(address: music.track?.thumb).frame(width: height * 0.7, height: height * 0.7).clipShape(.rect(cornerRadius: widget.options.artRadius ?? 12)) }
                VStack(alignment: .leading, spacing: 2) {
                    Words(widget: widget, part: "title", text: music.track?.title ?? widget.word("empty"), size: 16, weight: 0.23, titled: true)
                    if let artist = music.track?.artist { Words(widget: widget, part: "artist", text: artist, size: 13, color: style.dim) }
                }
                Spacer(minLength: 0)
                if let track = music.track { Key(widget, "like", normal: liked ? "heart.fill" : "heart", active: liked, size: key * 0.85) { music.toggleLike(track) } }
                if geometry.size.width > 380 { Key(widget, "back", size: key * 0.85) { music.back() } }
                PlayKey(widget: widget, size: key)
                Key(widget, "next", size: key * 0.85) { music.next() }
            }
            .padding(.horizontal, 12 * widget.look.padding)
            .frame(maxHeight: .infinity)
            .overlay(alignment: .bottom) {
                if music.duration > 0 {
                    let bar = widget.options.bar
                    ZStack(alignment: .leading) {
                        Rectangle().fill(bar.track?.color ?? .clear)
                        Rectangle().fill(bar.fill?.color ?? style.accent.color).frame(width: geometry.size.width * min(1, music.time / music.duration))
                    }
                    .frame(height: bar.thickness / 2)
                }
            }
        }
    }
}

private struct PlayKey: View {
    let widget: Widget
    let size: Double
    @Environment(Music.self) private var music
    var body: some View {
        Key(widget, "play", face: music.state == .paused ? "play" : "pause", primary: true, size: size) { music.toggle() }
            .opacity(music.state == .loading ? 0.6 : 1)
    }
}

private struct ControlsWidget: View {
    let widget: Widget
    @Environment(Music.self) private var music

    var body: some View {
        GeometryReader { geometry in
            let looks = widget.options.buttons
            // Sized so every button that shows fits, whatever shape the widget is dragged to.
            let parts = ["shuffle", "back", "play", "next", "repeat"].filter { looks[$0]?.hidden != true }
            let widths = parts.reduce(0.0) { $0 + ($1 == "play" ? 1.35 : 1) * (looks[$1]?.size ?? 1) }
            let tallest = parts.map { ($0 == "play" ? 1.35 : 1) * (looks[$0]?.size ?? 1) }.max() ?? 1
            let gaps = Double(max(0, parts.count - 1)) * 8
            let size = max(12, min((geometry.size.width - gaps - 8) / max(1, widths), (geometry.size.height - 4) / tallest, 56 * widget.look.scale))
            let repeating = music.queue.repeating
            HStack(spacing: 0) {
                ForEach(parts, id: \.self) { part in
                    switch part {
                    case "shuffle": Key(widget, part, active: music.queue.shuffled, size: size) { music.toggleShuffle() }
                    case "back": Key(widget, part, size: size) { music.back() }
                    case "play": PlayKey(widget: widget, size: size * 1.35)
                    case "next": Key(widget, part, size: size) { music.next() }
                    default: Key(widget, part, normal: repeating == .one ? "repeat.1" : "repeat", active: repeating != .off, size: size) { music.cycleRepeat() }
                    }
                    if part != parts.last { Spacer(minLength: 0) }
                }
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// A button that does whatever the user listed. Its face shows how the first thing stands.
private struct StepKey: View {
    let own: ButtonLook
    let steps: [Step]
    let size: Double
    @Environment(Music.self) private var music
    @Environment(Studio.self) private var studio

    var body: some View {
        let action = steps.first?.action ?? .play
        let liked = music.track.map(music.isLiked) ?? false
        let on = switch action {
        case .shuffle: music.queue.shuffled
        case .repeat: music.queue.repeating != .off
        case .like: liked
        case .sleep: music.sleepsAt != nil
        case .drawer: studio.drawer != nil
        default: false
        }
        let symbol = switch action {
        case .play: music.state == .paused ? "play.fill" : "pause.fill"
        case .like: liked ? "heart.fill" : "heart"
        case .repeat: music.queue.repeating == .one ? "repeat.1" : "repeat"
        default: action.icon
        }
        Key(own: own, symbol: own.symbol ?? symbol, label: action.name, active: on, primary: action == .play, size: size) { studio.run(steps, music) }
    }
}

private struct ButtonWidget: View {
    let widget: Widget
    var body: some View {
        GeometryReader { geometry in
            StepKey(own: widget.options.buttons["button"] ?? ButtonLook(), steps: widget.options.steps, size: min(geometry.size.width, geometry.size.height) - 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// A bar made of any pieces in any order. It lies down or stands up, whichever way it is longer.
private struct PanelWidget: View {
    let widget: Widget
    @Environment(Music.self) private var music
    var body: some View {
        GeometryReader { geometry in
            let upright = geometry.size.height > geometry.size.width
            let short = Double(min(geometry.size.width, geometry.size.height)), long = Double(max(geometry.size.width, geometry.size.height))
            let thick = min(max(8, short - 12), 60, fitting(long))
            (upright ? AnyLayout(VStackLayout(spacing: widget.options.moduleGap)) : AnyLayout(HStackLayout(spacing: widget.options.moduleGap))) {
                ForEach(widget.options.modules) { ModuleView(widget: widget, module: $0, thick: thick, upright: upright) }
            }
            .padding(upright ? .vertical : .horizontal, 12 * widget.look.padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .task(id: music.queue.current?.id) { if widget.options.modules.contains(where: { $0.kind == .lyric }) { await music.wantLyrics() } }
    }
}

private extension PanelWidget {
    /// How thick the pieces may be before the buttons no longer fit side by side.
    func fitting(_ length: Double) -> Double {
        let modules = widget.options.modules
        var buttons = 0.0, others = 0.0
        for module in modules {
            switch module.kind {
            case .button: buttons += module.button.size
            case .gap: break
            case .progress: others += min(400, max(10, module.width))
            default: others += 48
            }
        }
        guard buttons > 0 else { return .infinity }
        let room = length - 24 * widget.look.padding - widget.options.moduleGap * Double(max(0, modules.count - 1)) - others
        return max(24, room / buttons / 0.82)
    }
}

private struct ModuleView: View {
    let widget: Widget
    let module: Module
    let thick: Double
    let upright: Bool
    @Environment(Music.self) private var music
    @Environment(Studio.self) private var studio
    @Environment(\.style) private var style

    var body: some View {
        switch module.kind {
        case .gap: Spacer(minLength: 0).layoutPriority(-2)
        case .button: StepKey(own: module.button, steps: module.steps, size: thick * 0.82)
        case .pages: press { pages }
        case .progress:
            let part = music.duration > 0 ? min(1, max(0, music.time / music.duration)) : 0, long = min(400, max(10, module.width)), wide = 4 * module.look.size
            ZStack(alignment: upright ? .bottom : .leading) {
                Capsule().fill(style.text.opacity(0.2))
                Capsule().fill(module.look.color?.color ?? style.accent.color).frame(width: upright ? nil : long * part, height: upright ? long * part : nil)
            }
            .frame(width: upright ? wide : long, height: upright ? long : wide)
        case .clock, .date, .battery:
            TimelineView(.periodic(from: .now, by: 1)) { now in press { words(text(now.date)) } }
        default: press { words(text(.now)) }
        }
    }
    @ViewBuilder private func press<Inside: View>(@ViewBuilder _ content: () -> Inside) -> some View {
        if module.steps.isEmpty { content() } else {
            Button { studio.run(module.steps, music) } label: { content().frame(minHeight: 32).contentShape(.rect) }.buttonStyle(Press())
        }
    }
    private func words(_ text: String) -> some View {
        let long = [.song, .artist, .lyric].contains(module.kind)
        return Words(own: module.look, text: text, size: 15, weight: 0.23).monospacedDigit().minimumScaleFactor(long ? 1 : 0.6)
            // Long titles give way to the buttons, and empty space gives way to both.
            .layoutPriority(long ? -1 : 0)
    }
    private func text(_ date: Date) -> String {
        switch module.kind {
        case .song: music.track?.title ?? widget.word("empty")
        case .artist: music.track?.artist ?? ""
        case .lyric: music.lyrics.flatMap { lyrics in lyrics.line(at: music.time).map { lyrics.synced[$0].text } } ?? ""
        case .played: clock(music.time)
        case .left: "-" + clock(music.duration - music.time)
        case .clock: date.formatted(widget.options.day24 ? Date.FormatStyle().hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(Locale(identifier: "en_GB")) : Date.FormatStyle().hour().minute().locale(Locale(identifier: "en_US")))
        case .date: date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        case .battery: UIDevice.current.batteryLevel < 0 ? "–%" : "\(Int(UIDevice.current.batteryLevel * 100))%"
        default: module.text
        }
    }
    private var pages: some View {
        let shown = Array(studio.layout.pages.enumerated()).filter { !$0.element.drawer }
        return (upright ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout(spacing: 2))) {
            ForEach(shown, id: \.element.id) { index, page in
                let on = index == studio.deskIndex
                Button { studio.go(to: index) } label: {
                    Words(own: module.look, text: String((shown.firstIndex { $0.offset == index } ?? 0) + 1), size: 14, weight: 0.3, color: on ? style.accent.ink.color : style.text)
                        .frame(width: 28, height: 28).background { if on { Circle().fill(style.accent.color) } }.contentShape(.circle)
                }
                .buttonStyle(Press()).accessibilityLabel(page.name).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

private struct CoverWidget: View {
    let widget: Widget
    @Environment(Music.self) private var music
    @Environment(Dock.self) private var dock
    @Environment(\.style) private var style
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let spinning = widget.options.spin && music.playing && !still
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !spinning)) { context in
                Art(address: music.track?.art)
                    .frame(width: side, height: side)
                    .clipShape(.rect(cornerRadius: min(style.radius, side / 2)))
                    .rotationEffect(.degrees(widget.options.spin ? context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 20) * 18 : 0))
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("board")) } action: { rect in
                // A turned or see-through cover is no place for the video.
                dock.covers[widget.id] = widget.look.turn == 0 && widget.look.opacity == 1 ? rect : nil
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onDisappear { dock.covers[widget.id] = nil }
    }
}

private struct TitleWidget: View {
    let widget: Widget
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    var body: some View {
        VStack(alignment: widget.options.side, spacing: 2) {
            Words(widget: widget, part: "title", text: music.track?.title ?? widget.word("empty"), size: 26, weight: 0.4, titled: true).minimumScaleFactor(0.6)
            Words(widget: widget, part: "artist", text: music.track?.artist ?? widget.word("emptyArtist"), size: 17, color: style.dim)
        }
        .padding(.horizontal, 8 * widget.look.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: widget.options.alignment)
    }
}

private struct SeekWidget: View {
    let widget: Widget
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    @State private var held: Double?
    var body: some View {
        let length = max(1, music.duration)
        VStack(spacing: 0) {
            Bar(look: widget.options.bar, value: held ?? music.time / length, enabled: music.track != nil, moved: { held = $0 }) { part in
                music.seek(part * length)
                held = nil
            }
            .accessibilityElement()
            .accessibilityLabel("Progress")
            .accessibilityValue("\(clock(music.time)) of \(clock(music.duration))")
            .accessibilityAdjustableAction { music.seek(min(length, max(0, music.time + ($0 == .increment ? 10 : -10)))) }
            HStack {
                Words(widget: widget, part: "now", text: clock(held.map { $0 * length } ?? music.time), size: 13, color: style.dim)
                Spacer()
                Words(widget: widget, part: "left", text: clock(music.duration), size: 13, color: style.dim)
            }
            .monospacedDigit()
        }
        .padding(.horizontal, 8 * widget.look.padding)
        .frame(maxHeight: .infinity)
    }
}

private struct LyricsWidget: View {
    let widget: Widget
    @Environment(Music.self) private var music
    @Environment(\.style) private var style

    var body: some View {
        let lyrics = music.lyrics
        let now = lyrics?.line(at: music.time)
        Group {
            if let lyrics, !lyrics.synced.isEmpty {
                if widget.options.oneLine { single(now.map { lyrics.synced[$0].text } ?? "♪") } else { scroll(lyrics.synced, now) }
            } else if let lyrics, !lyrics.plain.isEmpty {
                ScrollView { Words(widget: widget, part: "rest", text: lyrics.plain, size: 17, lines: nil).multilineTextAlignment(widget.options.lines).frame(maxWidth: .infinity, alignment: widget.options.alignment).padding(.vertical, 12) }
                    .scrollIndicators(.hidden)
            } else {
                Words(widget: widget, part: "rest", text: music.track == nil ? widget.word("empty") : music.words(lyrics?.missing ?? .lyricsLoading), size: 16, color: style.dim, lines: nil)
                    .multilineTextAlignment(widget.options.lines)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: widget.options.alignment)
            }
        }
        .padding(.horizontal, 14 * widget.look.padding)
        .task(id: music.queue.current?.id) { await music.wantLyrics() }
    }
    private func single(_ line: String) -> some View {
        Words(widget: widget, part: "now", text: line.isEmpty ? "♪" : line, size: 26, weight: 0.4, titled: true, lines: nil)
            .minimumScaleFactor(0.4).multilineTextAlignment(widget.options.lines)
            .id(line).transition(.opacity.combined(with: .offset(y: 10)))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: widget.options.alignment)
            .animation(.smooth(duration: 0.35), value: line)
    }
    private func scroll(_ lines: [Lyrics.Line], _ now: Int?) -> some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: widget.options.side, spacing: 12) {
                    ForEach(lines.indices, id: \.self) { index in
                        Button { music.seek(lines[index].at) } label: {
                            Words(widget: widget, part: index == now ? "now" : "rest", text: lines[index].text.isEmpty ? "♪" : lines[index].text, size: 22, weight: 0.4, titled: true,
                                  color: index == now ? style.text : style.text.opacity(0.4), lines: nil)
                                .multilineTextAlignment(widget.options.lines)
                                .frame(maxWidth: .infinity, alignment: widget.options.alignment)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 40)
            }
            .scrollIndicators(.hidden)
            .onChange(of: now, initial: true) { _, new in
                if let new { withAnimation(.smooth) { reader.scrollTo(new, anchor: .center) } }
            }
        }
    }
}

// MARK: - Everything else

private struct TextWidget: View {
    let widget: Widget
    var body: some View {
        Words(widget: widget, part: "text", text: widget.options.text, size: 26, weight: 0.3, titled: true, lines: nil)
            .multilineTextAlignment(widget.options.lines).minimumScaleFactor(0.3)
            .padding(8 * widget.look.padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: widget.options.alignment)
    }
}

private struct PictureWidget: View {
    let widget: Widget
    @Environment(\.style) private var style
    var body: some View {
        if let file = widget.options.file { Media(file: file, fill: widget.options.fill) } else {
            Image(systemName: "photo.badge.plus").font(.system(size: 34)).foregroundStyle(style.icon.opacity(0.7))
                .frame(maxWidth: .infinity, maxHeight: .infinity).background(style.text.opacity(0.08))
                .accessibilityLabel("No picture chosen yet")
        }
    }
}

private struct ClockWidget: View {
    let widget: Widget
    @Environment(\.style) private var style
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            GeometryReader { geometry in
                let size = min(geometry.size.height * 0.5, geometry.size.width * (widget.options.seconds ? 0.21 : 0.3))
                VStack(alignment: widget.options.side, spacing: 0) {
                    Words(widget: widget, part: "time", text: time(context.date), size: size, weight: 0.3, titled: true).monospacedDigit().minimumScaleFactor(0.4)
                    if widget.options.date {
                        Words(widget: widget, part: "date", text: context.date.formatted(.dateTime.weekday(.wide).day().month(.wide)), size: max(11, size * 0.28), color: style.dim).minimumScaleFactor(0.5)
                    }
                }
                .padding(.horizontal, 8 * widget.look.padding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: widget.options.alignment)
            }
        }
    }
    private func time(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        let hour = parts.hour ?? 0
        let shown = widget.options.day24 ? hour : (hour + 11) % 12 + 1
        return String(format: widget.options.day24 ? "%02d:%02d" : "%d:%02d", shown, parts.minute ?? 0) + (widget.options.seconds ? String(format: ":%02d", parts.second ?? 0) : "")
    }
}

/// Nods to the music, sleeps when it stops.
private struct CatWidget: View {
    let widget: Widget
    @Environment(Music.self) private var music
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let awake = music.playing
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !awake || still)) { context in
            let beat = awake && !still ? sin(context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 600) * .pi * 2) : 0
            Canvas { context, size in draw(&context, size, awake: awake, beat: beat) }
        }
        .accessibilityElement()
        .accessibilityLabel(awake ? "A cat nodding to the music" : "A sleeping cat")
    }

    private func draw(_ context: inout GraphicsContext, _ size: CGSize, awake: Bool, beat: Double) {
        let unit = min(size.width, size.height) / 120
        context.translateBy(x: (size.width - 120 * unit) / 2, y: (size.height - 120 * unit) / 2)
        context.scaleBy(x: unit, y: unit)
        let fur = GraphicsContext.Shading.color(widget.options.fur.color)
        let line = GraphicsContext.Shading.color(widget.options.catLines.color)
        let pen = StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)

        var tail = Path()
        tail.move(to: CGPoint(x: 88, y: 102))
        tail.addCurve(to: CGPoint(x: 106, y: 66 + beat * 4), control1: CGPoint(x: 114, y: 104), control2: CGPoint(x: 116, y: 80))
        context.stroke(tail, with: line, style: StrokeStyle(lineWidth: 13, lineCap: .round))
        context.stroke(tail, with: fur, style: StrokeStyle(lineWidth: 8, lineCap: .round))
        let body = Path(ellipseIn: CGRect(x: 24, y: 62, width: 72, height: 50))
        context.fill(body, with: fur)
        context.stroke(body, with: line, style: pen)

        context.translateBy(x: 60, y: awake ? 74 : 82)
        context.rotate(by: .degrees(beat * 4))
        var head = Path()
        head.move(to: CGPoint(x: -30, y: -46))
        head.addLine(to: CGPoint(x: -12, y: -36))
        head.addQuadCurve(to: CGPoint(x: 12, y: -36), control: CGPoint(x: 0, y: -39))
        head.addLine(to: CGPoint(x: 30, y: -46))
        head.addLine(to: CGPoint(x: 32, y: -14))
        head.addCurve(to: CGPoint(x: -32, y: -14), control1: CGPoint(x: 30, y: 14), control2: CGPoint(x: -30, y: 14))
        head.closeSubpath()
        context.fill(head, with: fur)
        context.stroke(head, with: line, style: pen)
        for x in [-14.0, 14.0] {
            if awake { context.fill(Path(ellipseIn: CGRect(x: x - 3.5, y: -20, width: 7, height: 8)), with: line) } else {
                var lid = Path()
                lid.move(to: CGPoint(x: x - 5, y: -16))
                lid.addQuadCurve(to: CGPoint(x: x + 5, y: -16), control: CGPoint(x: x, y: -11))
                context.stroke(lid, with: line, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
        }
        var mouth = Path()
        mouth.move(to: CGPoint(x: -6, y: -7))
        mouth.addQuadCurve(to: CGPoint(x: 0, y: -8), control: CGPoint(x: -3, y: -2))
        mouth.addQuadCurve(to: CGPoint(x: 6, y: -7), control: CGPoint(x: 3, y: -2))
        context.stroke(mouth, with: line, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
    }
}

/// The user's own HTML. It runs apart from the app and cannot reach the music, the layout or saved files.
private struct CodeWidget: UIViewRepresentable {
    let code: String
    func makeCoordinator() -> Guard { Guard() }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.allowsInlineMediaPlayback = true
        let view = WKWebView(frame: .zero, configuration: config)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.navigationDelegate = context.coordinator
        view.loadHTMLString("<!doctype html><meta name=viewport content=\"width=device-width,initial-scale=1\"><style>body{margin:0}</style>" + code, baseURL: nil)
        return view
    }
    func updateUIView(_ view: WKWebView, context: Context) {}

    final class Guard: NSObject, WKNavigationDelegate {
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            // Links inside the widget would replace it with a website.
            decisionHandler(action.navigationType == .linkActivated ? .cancel : .allow)
        }
    }
}
