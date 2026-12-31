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
        case .bars: SoundBars(options: widget.options).padding(10 * widget.look.padding)
        case .fetch: FetchWidget(widget: widget)
        case .shape: Color.clear
        case .calendar: CalendarWidget(widget: widget)
        case .gauge: GaugeWidget(widget: widget)
        case .terminal: TerminalWidget(widget: widget)
        }
    }
}

extension Options {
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
            if widget.options.heading {
                HStack {
                    Words(widget: widget, part: "heading", text: widget.word(list.rawValue), size: 20, weight: 0.3, titled: true)
                    Spacer(minLength: 8)
                    if list == .search, widget.options.showFilter, !music.found.isEmpty { filter }
                }
                .padding(.horizontal, pad + 4)
            }
            if let note = note(list, empty: rows.isEmpty) {
                Words(widget: widget, part: "note", text: note, color: style.dim, lines: nil).padding(.horizontal, pad + 4)
            }
            ScrollView {
                Group {
                    if widget.options.rows == .list {
                        LazyVStack(spacing: widget.options.rowGap) { ForEach(Array(rows.enumerated()), id: \.element.id) { SongRow(widget: widget, row: $1, list: list, place: $0) } }
                    } else {
                        let columns = Array(repeating: GridItem(.flexible(), spacing: widget.options.rowGap + 6), count: min(8, max(1, widget.options.columns)))
                        LazyVGrid(columns: columns, spacing: widget.options.rowGap + 6) { ForEach(Array(rows.enumerated()), id: \.element.id) { SongCard(widget: widget, row: $1, list: list, place: $0) } }
                    }
                }
                .padding(.horizontal, max(0, pad - 6)).padding(.bottom, 12)
                if list == .search, !rows.isEmpty, !music.rest.isEmpty { more.padding(.bottom, 14) }
            }
            .scrollIndicators(.hidden)
            // A list that fits lets the swipe through to the pages.
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.top, 14 * widget.look.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var more: some View {
        let look = widget.options.buttons["more"] ?? ButtonLook()
        return Group {
            if !look.hidden {
                Button { Task { await music.searchMore() } } label: {
                    HStack(spacing: 8) {
                        if music.searching { ProgressView().tint(style.icon) } else { Glyph(name: look.symbol ?? "plus.magnifyingglass", size: 15) }
                        Words(widget: widget, part: "more", text: music.words(music.searching ? .searching : .searchMore), size: 15, color: look.color?.color ?? style.icon).fixedSize()
                    }
                    .foregroundStyle(look.color?.color ?? style.icon)
                    .padding(.horizontal, 18).frame(minHeight: 40 * look.size)
                    .modifier(Backing(material: look.finish ?? .none, tint: look.fill?.color ?? .clear, shape: AnyShape(.capsule)))
                    .overlay { if let border = look.border { Capsule().strokeBorder(border.color, lineWidth: look.borderWidth) } }
                    .contentShape(.capsule)
                }
                .buttonStyle(Press()).disabled(music.searching)
            }
        }
        .frame(maxWidth: .infinity)
    }
    private var filter: some View {
        Menu {
            ForEach(Only.allCases) { one in Button(one.name) { music.only = one } }
        } label: {
            HStack(spacing: 4) {
                Words(widget: widget, part: "filter", text: music.only.name, size: 14, color: style.dim)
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
    let place: Int
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    @Environment(\.motion) private var motion

    var body: some View {
        let options = widget.options
        let track = row.track
        let on = music.track?.id == track.id && list != .queue
        let side = 46 * options.rowSize * style.scale
        let liked = music.isLiked(track)
        let color = on ? options.rowOn.text?.color ?? style.accent.color : nil
        HStack(spacing: 4) {
            Button { music.play(row, in: list) } label: {
                HStack(spacing: 12) {
                    if options.numbers { Text(String(place + 1)).font(style.body(13)).foregroundStyle(style.dim).monospacedDigit().frame(minWidth: 18, alignment: .trailing) }
                    if on { Sign(options: options) }
                    if options.showArt, !options.artRight { art(side) }
                    VStack(alignment: .leading, spacing: 2) {
                        Words(widget: widget, part: "title", text: track.title, size: 16, weight: 0.23, titled: true, color: color)
                        Words(widget: widget, part: "artist", text: track.byline, size: 14, color: style.dim)
                    }
                    Spacer(minLength: 0)
                    Words(widget: widget, part: "time", text: track.preview ? "preview" : clock(track.duration), size: 13, color: style.dim).monospacedDigit()
                    if options.showArt, options.artRight { art(side) }
                }
                .padding(6 * options.rowSize).contentShape(.rect)
            }
            .buttonStyle(Press())
            .accessibilityHint(track.preview ? "SoundCloud only plays 30 seconds of this song in other apps" : track.source.name)
            Key(widget, "like", normal: liked ? "heart.fill" : "heart", active: liked, size: 34) { music.toggleLike(track) }
        }
        .padding(.trailing, 6)
        .modifier(RowBack(options: options, on: on, place: place))
        .modifier(SongMenu(row: row, track: track, liked: liked))
        .modifier(Moves(plays: motion.forRows, place: place))
    }
    private func art(_ side: Double) -> some View { Art(address: row.track.thumb).frame(width: side, height: side).clipShape(.rect(cornerRadius: widget.options.artRadius ?? 10)) }
}

/// What a row or card stands on.
private struct RowBack: ViewModifier {
    let options: Options
    let on: Bool
    let place: Int
    @Environment(\.style) private var style
    func body(content: Content) -> some View {
        // The song that plays has its own look, every other row has none.
        let feel = on ? options.rowOn : Feel()
        let shape = RoundedRectangle(cornerRadius: max(0, feel.corners ?? options.rowCorners))
        let light: Color = feel.glow?.color ?? .clear, far: Double = feel.glow == nil ? 0 : feel.glowSize ?? 10
        content
            .modifier(Boxed(box: options.rowBox, padding: 0, radius: options.rowCorners))
            .background { if let ground { shape.fill(ground) } }
            .overlay { if let border { shape.stroke(border.color, lineWidth: feel.borderWidth ?? 1.5) } }
            .overlay(alignment: .bottom) { line }
            .shadow(color: light, radius: far)
            .scaleEffect(feel.size ?? 1).rotationEffect(.degrees(feel.turn ?? 0))
            .offset(y: -(feel.lift ?? 0)).opacity(feel.solid ?? 1)
    }
    private var ground: Color? {
        if on { return (options.rowOn.fill ?? options.highlight)?.color ?? style.text.opacity(0.1) }
        return place % 2 == 1 ? options.stripe?.color : nil
    }
    private var border: RGBA? {
        guard on else { return nil }
        if let own = options.rowOn.border { return own }
        return options.mark == .frame ? options.markColor ?? style.accent : nil
    }
    @ViewBuilder private var line: some View {
        if on, options.mark == .under { Capsule().fill((options.markColor ?? style.accent).color).frame(height: 2) }
        else if let line = options.rowLine { Rectangle().fill(line.color).frame(height: 1).offset(y: options.rowGap / 2) }
    }
}
/// Points out the song that is on.
private struct Sign: View {
    let options: Options
    @Environment(\.style) private var style
    var body: some View {
        let color = (options.markColor ?? style.accent).color
        switch options.mark {
        case .bar: Capsule().fill(color).frame(width: 3, height: 30 * options.rowSize)
        case .arrow: Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(color)
        case .dot: Circle().fill(color).frame(width: 7, height: 7)
        case .dance: SoundBars(options: Options(soundCount: 3, soundColor: options.markColor ?? style.accent)).frame(width: 16, height: 16)
        case .none, .under, .frame: EmptyView()
        }
    }
}
private struct SongMenu: ViewModifier {
    let row: Music.Row
    let track: Track
    let liked: Bool
    @Environment(Music.self) private var music
    func body(content: Content) -> some View {
        content.contextMenu {
            Button("Add to up next", systemImage: "text.append") { music.add(track) }
            Button(liked ? "Remove from liked" : "Like", systemImage: liked ? "heart.slash" : "heart") { music.toggleLike(track) }
            if let entry = row.entry { Button("Remove from up next", systemImage: "trash", role: .destructive) { music.remove(entry) } }
            if let url = URL(string: track.url) { ShareLink(item: url) }
        }
    }
}
/// A song as a card, or only its cover.
private struct SongCard: View {
    let widget: Widget
    let row: Music.Row
    let list: Library
    let place: Int
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    @Environment(\.motion) private var motion
    var body: some View {
        let options = widget.options, track = row.track
        let on = music.track?.id == track.id && list != .queue
        Button { music.play(row, in: list) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Art(address: track.art).aspectRatio(1, contentMode: .fit).clipShape(.rect(cornerRadius: options.artRadius ?? 10))
                if options.rows == .cards {
                    Words(widget: widget, part: "title", text: track.title, size: 14, weight: 0.23, titled: true, color: on ? style.accent.color : nil)
                    Words(widget: widget, part: "artist", text: track.byline, size: 12, color: style.dim)
                }
            }
            .padding(options.rows == .cards || on ? 5 : 0).contentShape(.rect)
        }
        .buttonStyle(Press())
        .accessibilityLabel("\(track.title), \(track.artist)")
        .modifier(RowBack(options: options, on: on, place: place))
        .modifier(SongMenu(row: row, track: track, liked: music.isLiked(track)))
        .modifier(Moves(plays: motion.forRows, place: place))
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
    @Environment(\.style) private var style

    var body: some View {
        GeometryReader { geometry in
            let looks = widget.options.buttons
            // Sized so every button that shows fits, whatever shape the widget is dragged to.
            let parts = ["shuffle", "back", "play", "next", "repeat"].filter { looks[$0]?.hidden != true }
            // A button's own size counts before the one said for all of them, like in Key.
            let sizes: [(high: Double, wide: Double)] = parts.map { part in
                let look = (looks[part] ?? ButtonLook()).over(style.keys), high: Double = (part == "play" ? 1.35 : 1) * look.size
                return (high, high * look.wide)
            }
            let widths: Double = sizes.reduce(0) { $0 + $1.wide }, tallest: Double = max(0.1, sizes.map(\.high).max() ?? 1)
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
    var held: [Step] = []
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
        Key(own: own, symbol: own.symbol ?? symbol, label: action.name, active: on, primary: action == .play, size: size, action: { studio.run(steps, music) }, hold: held.isEmpty ? nil : { studio.run(held, music) })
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
    @Environment(\.style) private var style
    var body: some View {
        GeometryReader { geometry in
            let upright = geometry.size.height > geometry.size.width
            let short = Double(min(geometry.size.width, geometry.size.height)), long = Double(max(geometry.size.width, geometry.size.height))
            let thick = min(max(8, short - 12), 60, fitting(long))
            let options = widget.options
            (upright ? AnyLayout(VStackLayout(spacing: options.moduleGap)) : AnyLayout(HStackLayout(spacing: options.moduleGap))) {
                if options.islands == .groups { groups(options, thick, upright) } else { pieces(options.modules, options, thick, upright) }
            }
            .padding(upright ? .vertical : .horizontal, options.islands == .none ? 12 * widget.look.padding : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .task(id: music.queue.current?.id) { if widget.options.modules.contains(where: { $0.kind == .lyric }) { await music.wantLyrics() } }
    }
}

private extension PanelWidget {
    @ViewBuilder func pieces(_ modules: [Module], _ options: Options, _ thick: Double, _ upright: Bool) -> some View {
        ForEach(Array(modules.enumerated()), id: \.element.id) { index, module in
            if index > 0, !options.between.isEmpty, module.kind != .gap, modules[index - 1].kind != .gap { Words(own: options.betweenLook, text: options.between, color: style.dim).fixedSize() }
            let one = ModuleView(widget: widget, module: module, thick: thick, upright: upright).modifier(Boxed(box: module.surface, padding: 6, radius: 10))
            if options.islands == .pieces, module.kind != .gap { one.padding(.horizontal, upright ? 0 : 10).frame(minWidth: upright ? thick + 8 : 0, minHeight: upright ? 0 : thick + 8).modifier(Island(box: options.island)) } else { one }
        }
    }
    /// Every stretch between two gaps on ground of its own.
    @ViewBuilder func groups(_ options: Options, _ thick: Double, _ upright: Bool) -> some View {
        let parts = options.modules.split(omittingEmptySubsequences: false) { $0.kind == .gap }
        ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
            if index > 0 { Spacer(minLength: 0).layoutPriority(-2) }
            if !part.isEmpty {
                (upright ? AnyLayout(VStackLayout(spacing: options.moduleGap)) : AnyLayout(HStackLayout(spacing: options.moduleGap))) { pieces(Array(part), options, thick, upright) }
                    .padding(upright ? .vertical : .horizontal, 10)
                    .frame(minWidth: upright ? thick + 8 : 0, minHeight: upright ? 0 : thick + 8).modifier(Island(box: options.island))
            }
        }
    }
    struct Island: ViewModifier {
        let box: Surface
        @Environment(\.style) private var style
        func body(content: Content) -> some View {
            if box.isPlain { content.modifier(Backing(material: style.material == .none ? .regular : style.material, tint: style.glass, shape: AnyShape(.rect(cornerRadius: max(0, style.radius))))) } else {
                content.modifier(Boxed(box: box, padding: 0, radius: style.radius))
            }
        }
    }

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
        case .button: StepKey(own: module.button, steps: module.steps, size: thick * 0.82, held: module.holdSteps)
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
        case .cover: press { Art(address: music.track?.thumb).frame(width: thick * 0.82 * module.look.size, height: thick * 0.82 * module.look.size).clipShape(.rect(cornerRadius: widget.options.artRadius ?? 8)) }
        case .bars: press { SoundBars(options: Options(soundStyle: widget.options.soundStyle, soundCount: 12, soundColor: module.look.color, soundColor2: module.look.color2)).frame(width: min(400, max(10, module.width)), height: thick * 0.6) }
        case .gauge:
            press {
                let wide = [.line, .blocks].contains(module.gauge)
                GaugeView(of: module.of, style: module.gauge, width: 4, color: module.look.color, color2: module.look.color2, track: nil, text: module.format, look: module.look)
                    .frame(width: wide ? min(400, max(10, module.width)) : thick, height: thick * 0.8)
            }
        case .line:
            Rectangle().fill(module.look.color?.color ?? style.text.opacity(0.25)).frame(width: upright ? thick * 0.6 : max(1, module.look.size), height: upright ? max(1, module.look.size) : thick * 0.6)
        default: press { words(text(.now)) }
        }
    }
    @ViewBuilder private func press<Inside: View>(@ViewBuilder _ content: () -> Inside) -> some View {
        if module.steps.isEmpty, module.holdSteps.isEmpty { content() } else {
            Button { studio.run(module.steps, music) } label: { content().frame(minHeight: 32).contentShape(.rect) }.buttonStyle(Press())
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in studio.run(module.holdSteps, music) }, isEnabled: !module.holdSteps.isEmpty)
        }
    }
    private func words(_ text: String) -> some View {
        let long = [.song, .artist, .lyric, .upNext].contains(module.kind)
        return Words(own: module.look, text: text, size: 15, weight: 0.23).monospacedDigit().minimumScaleFactor(long ? 1 : 0.6)
            // Long titles give way to the buttons, and empty space gives way to both.
            .layoutPriority(long ? -1 : 0)
    }
    private func text(_ date: Date) -> String {
        let format = module.format
        switch module.kind {
        case .clock:
            let usual = date.formatted(widget.options.day24 ? Date.FormatStyle().hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(Locale(identifier: "en_GB")) : Date.FormatStyle().hour().minute().locale(Locale(identifier: "en_US")))
            return Facts.write(date, format, usual: usual)
        case .date: return Facts.write(date, format, usual: date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
        default:
            let said = plain
            return format.contains("{}") && !said.isEmpty ? format.replacingOccurrences(of: "{}", with: said) : said
        }
    }
    private var plain: String {
        switch module.kind {
        case .song: music.track?.title ?? widget.word("empty")
        case .artist: music.track?.artist ?? ""
        case .lyric: music.line.map { music.lines[$0].text } ?? ""
        case .played: clock(music.time)
        case .left: "-" + clock(music.duration - music.time)
        case .upNext: music.queue.upcoming.first?.track.title ?? ""
        case .tiling: studio.layout.pages[studio.deskIndex].tile.kind.name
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
                    sign(page, (shown.firstIndex { $0.offset == index } ?? 0) + 1, on).contentShape(.rect)
                }
                .buttonStyle(Press()).accessibilityLabel(page.name).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

private extension ModuleView {
    @ViewBuilder func sign(_ page: Page, _ number: Int, _ on: Bool) -> some View {
        let color: Color = on ? style.accent.color : style.text.opacity(0.6)
        switch module.pagesShow {
        case .dots: Capsule().fill(color).frame(width: on && !upright ? 20 : 8, height: on && upright ? 20 : 8).frame(minWidth: 24, minHeight: 28)
        case .lines: Rectangle().fill(color).frame(width: upright ? 3 : 20, height: upright ? 20 : 3).frame(minWidth: 26, minHeight: 28)
        case .own:
            let own = module.pagesOwn.split(separator: " ").map(String.init)
            Words(own: module.look, text: (on ? own.first : own.dropFirst().first ?? own.first) ?? "●", size: 14, color: color).frame(minWidth: 24, minHeight: 28)
        case .numbers, .names, .roman, .kanji:
            let text = module.pagesShow == .names ? page.name : module.pagesShow == .roman ? Facts.roman(number) : module.pagesShow == .kanji ? Facts.kanji(number) : String(number)
            Words(own: module.look, text: text, size: 14, weight: 0.3, color: on ? style.accent.ink.color : style.text).fixedSize()
                .padding(.horizontal, module.pagesShow == .names ? 8 : 0).frame(minWidth: 28, minHeight: 28).background { if on { Capsule().fill(style.accent.color) } }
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
            let options = widget.options, pile = min(5, max(0, options.pileUp)), reflects = options.reflect > 0
            let high = Double(geometry.size.height) / (reflects ? 1.32 : 1), whole: Double = min(Double(geometry.size.width), high)
            let side: Double = whole / (1 + Double(pile) * 0.07)
            let moves = (options.spin || options.beat > 0) && music.playing && !still
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !moves)) { context in
                let time = context.date.timeIntervalSinceReferenceDate, round = max(0.3, options.spinSeconds)
                let wave: Double = pow(abs(sin(time.truncatingRemainder(dividingBy: 1000) * Double.pi)), 6)
                let beat: Double = options.beat > 0 && music.playing ? 1 + options.beat * 0.06 * wave : 1
                let turn: Double = options.spin ? time.truncatingRemainder(dividingBy: round) / round * 360 : 0
                VStack(spacing: 4) {
                    ZStack {
                        ForEach(Array(music.queue.upcoming.prefix(pile).enumerated().reversed()), id: \.element.id) { n, entry in
                            Art(address: entry.track.thumb).frame(width: side, height: side).clipShape(.rect(cornerRadius: min(style.radius, side / 2)))
                                .opacity(0.8 - Double(n) * 0.13).offset(x: side * 0.07 * Double(n + 1)).scaleEffect(1 - Double(n + 1) * 0.06, anchor: .trailing)
                        }
                        disc(side, turn)
                        if options.arm { Arm(color: style.text, down: music.playing).frame(width: side, height: side).animation(.smooth(duration: 0.8), value: music.playing) }
                    }
                    .offset(x: pile == 0 ? 0 : -side * 0.035 * Double(pile))
                    if reflects {
                        Art(address: music.track?.art).frame(width: side, height: side).clipShape(.rect(cornerRadius: min(style.radius, side / 2))).scaleEffect(y: -1)
                            .frame(height: side * 0.3, alignment: .top).clipped()
                            .mask { LinearGradient(colors: [.black.opacity(min(1, options.reflect)), .clear], startPoint: .top, endPoint: .bottom) }
                    }
                }
                .scaleEffect(beat)
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("board")) } action: { rect in
                // A turned, see-through or moving cover is no place for the video.
                dock.covers[widget.id] = widget.look.turn == 0 && widget.look.opacity == 1 && !style.restless && pile == 0 && !reflects ? rect : nil
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onDisappear { dock.covers[widget.id] = nil }
    }
    private func disc(_ side: Double, _ turn: Double) -> some View {
        let options = widget.options, hole = side * min(45, max(0, options.hole)) / 100
        return Art(address: music.track?.art)
            .frame(width: side, height: side)
            .overlay {
                if options.grooves > 0 {
                    Canvas { context, size in
                        var rings = Path()
                        for r in stride(from: size.width * 0.16, to: size.width / 2, by: 4) { rings.addEllipse(in: CGRect(x: size.width / 2 - r, y: size.height / 2 - r, width: r * 2, height: r * 2)) }
                        context.stroke(rings, with: .color(.black.opacity(min(1, options.grooves) * 0.6)), lineWidth: 1.2)
                    }
                }
            }
            .clipShape(.rect(cornerRadius: min(style.radius, side / 2)))
            .mask { ZStack { Rectangle(); if hole > 0 { Circle().frame(width: hole, height: hole).blendMode(.destinationOut) } }.compositingGroup() }
            .rotationEffect(.degrees(turn))
    }

    /// The arm of a record player, which lifts off when the music stops.
    private struct Arm: View {
        let color: Color
        let down: Bool
        var body: some View {
            GeometryReader { room in
                let side = room.size.width
                ZStack(alignment: .top) {
                    Capsule().fill(color.opacity(0.85)).frame(width: max(2, side * 0.018), height: side * 0.5)
                    Circle().fill(color).frame(width: side * 0.075, height: side * 0.075).offset(y: -side * 0.035)
                    RoundedRectangle(cornerRadius: 2).fill(color).frame(width: side * 0.045, height: side * 0.08).offset(y: side * 0.46)
                }
                .rotationEffect(.degrees(down ? 24 : 2), anchor: .top)
                .position(x: side * 0.95, y: side * 0.29)
            }
            .allowsHitTesting(false).accessibilityHidden(true)
        }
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
        let options = widget.options, guessed = music.lyrics?.synced.isEmpty ?? true
        let lines = guessed && !options.lyricsGuess ? [] : music.lines
        Group {
            if !lines.isEmpty {
                // The time only decides which line it is, so the list itself is not built again every moment.
                let now = Lyrics.line(in: lines, at: music.time - options.lyricsShift)
                if options.oneLine { single(lines, now) } else { SungLines(widget: widget, lines: lines, now: now) }
            } else if let plain = music.lyrics?.plain, !plain.isEmpty {
                ScrollView { Words(widget: widget, part: "rest", text: plain, size: 17, lines: nil).multilineTextAlignment(options.lines).frame(maxWidth: .infinity, alignment: options.alignment).padding(.vertical, 12) }
                    .scrollIndicators(.hidden)
            } else {
                Words(widget: widget, part: "rest", text: music.track == nil ? widget.word("empty") : music.words(music.lyrics?.missing ?? .lyricsLoading), size: 16, color: style.dim, lines: nil)
                    .multilineTextAlignment(options.lines)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: options.alignment)
            }
        }
        .padding(.horizontal, 14 * widget.look.padding)
        .task(id: music.queue.current?.id) { await music.wantLyrics() }
    }
    private func single(_ lines: [Lyrics.Line], _ now: Int?) -> some View {
        let line = now.map { lines[$0].text } ?? ""
        return SungWords(widget: widget, lines: lines, at: now, size: 26, fallback: "♪")
            .minimumScaleFactor(0.4).multilineTextAlignment(widget.options.lines)
            .id(now ?? -1).transition(.opacity.combined(with: .offset(y: 10)))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: widget.options.alignment)
            .animation(.smooth(duration: min(5, max(0.05, widget.options.lyricsSeconds))), value: line)
    }
}

/// The line being sung, which can fill with colour word by word.
private struct SungWords: View {
    let widget: Widget
    let lines: [Lyrics.Line]
    let at: Int?
    let size: Double
    let fallback: String
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    var body: some View {
        let text = at.flatMap { lines.indices.contains($0) ? lines[$0].text : nil } ?? "", shown = text.isEmpty ? fallback : text
        if widget.options.lyricsFill, let at, !text.isEmpty {
            TimelineView(.animation(minimumInterval: 1 / 20, paused: !music.playing)) { context in
                let part = Lyrics.part(at, of: lines, time: music.moment(context.date) - widget.options.lyricsShift, length: music.duration)
                Words(widget: widget, part: "now", text: shown, size: size, weight: 0.4, titled: true, lines: nil, sung: part)
            }
        } else { Words(widget: widget, part: "now", text: shown, size: size, weight: 0.4, titled: true, lines: nil) }
    }
}

/// All the lines, moving along with the song.
private struct SungLines: View {
    let widget: Widget
    let lines: [Lyrics.Line]
    let now: Int?
    @Environment(Music.self) private var music
    @Environment(\.style) private var style
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var spot = ScrollPosition()
    @State private var places = Places()

    /// Where every line is. Nothing is drawn from it.
    private final class Places {
        var middle: [Int: Double] = [:]
        /// Until when the user's own scrolling counts.
        var held = Date.distantPast
        var fingers = false
    }

    var body: some View {
        let options = widget.options, seconds = min(5, max(0.05, options.lyricsSeconds))
        GeometryReader { room in
            let high = Double(room.size.height), at = min(1, max(0, options.lyricsAt))
            ScrollView {
                VStack(alignment: options.side, spacing: max(0, options.lyricsGap)) {
                    ForEach(lines.indices, id: \.self) { index in
                        row(index).onGeometryChange(for: Double.self) { Double($0.frame(in: .named("lines")).midY) } action: { places.middle[index] = $0 }
                    }
                }
                // Room for the first and the last line to reach their place.
                .padding(.top, max(20, high * at)).padding(.bottom, max(20, high * (1 - at)))
                .coordinateSpace(.named("lines"))
                .animation(.smooth(duration: seconds), value: now)
            }
            .scrollIndicators(.hidden)
            .scrollPosition($spot)
            .mask {
                let soft: Double = options.lyricsFade ? 0.16 : 0, end: Color = options.lyricsFade ? .clear : .black
                let stops: [Gradient.Stop] = [.init(color: end, location: 0), .init(color: .black, location: soft), .init(color: .black, location: 1 - soft), .init(color: end, location: 1)]
                LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
            }
            .onScrollPhaseChange { _, new in
                if [.tracking, .interacting, .decelerating].contains(new) { places.fingers = true } else if places.fingers {
                    places.fingers = false
                    places.held = .now + 3
                }
            }
            .onChange(of: now) { if options.lyricsMove == .lines { follow(high * at, .smooth(duration: seconds)) } }
            .onChange(of: music.time) { if options.lyricsMove == .flow, music.playing { follow(high * at, .linear(duration: 0.55), ahead: 0.5) } }
            .task(id: "\(music.queue.current?.id.uuidString ?? "") \(lines.count) \(Int(high)) \(options.lyricsMove) \(options.lyricsAt)") {
                // The lines have to be laid out before anything can be found.
                try? await Task.sleep(for: .seconds(0.15))
                if !Task.isCancelled, options.lyricsMove != .still { follow(high * at, nil) }
            }
        }
    }
    private func follow(_ line: Double, _ how: Animation?, ahead: Double = 0) {
        guard !places.fingers, places.held < .now, !lines.isEmpty else { return }
        let time = music.moment() + ahead - widget.options.lyricsShift
        let index = Lyrics.line(in: lines, at: time) ?? 0
        guard var middle = places.middle[index] else { return }
        if widget.options.lyricsMove == .flow, let next = places.middle[index + 1], index + 1 < lines.count {
            let length = lines[index + 1].at - lines[index].at
            if length > 0 { middle += (next - middle) * min(1, max(0, (time - lines[index].at) / length)) }
        }
        let to = max(0, middle - line)
        if let how, !still { withAnimation(how) { spot.scrollTo(y: to) } } else { spot.scrollTo(y: to) }
    }
    private func row(_ index: Int) -> some View {
        let options = widget.options, on = index == now, far = Double(abs(index - (now ?? 0)))
        let anchor: UnitPoint = options.align == .leading ? .leading : options.align == .center ? .center : .trailing
        return Button { music.seek(max(0, lines[index].at + options.lyricsShift)) } label: {
            Group {
                if on { SungWords(widget: widget, lines: lines, at: index, size: 22, fallback: "♪") } else {
                    Words(widget: widget, part: "rest", text: lines[index].text.isEmpty ? "♪" : lines[index].text, size: 22, weight: 0.4, titled: true, lines: nil)
                }
            }
            .multilineTextAlignment(options.lines)
            .frame(maxWidth: .infinity, alignment: options.alignment)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .scaleEffect(on ? max(0.3, options.lyricsBig) : 1, anchor: anchor)
        .opacity(on ? 1 : min(1, max(0, options.lyricsShow)))
        .blur(radius: on ? 0 : min(20, options.lyricsBlur * far))
        .rotation3DEffect(.degrees(on ? 0 : min(80, options.lyricsTilt * far) * (index < (now ?? 0) ? 1 : -1)), axis: (x: 1, y: 0, z: 0))
        .accessibilityAddTraits(on ? .isSelected : [])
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
                if widget.options.clockStyle != .digits { ClockFace(widget: widget, date: context.date).frame(maxWidth: .infinity, maxHeight: .infinity) } else {
                let size = min(geometry.size.height * 0.5, geometry.size.width * (widget.options.seconds ? 0.21 : 0.3))
                VStack(alignment: widget.options.side, spacing: 0) {
                    Words(widget: widget, part: "time", text: time(context.date), size: size, weight: 0.3, titled: true).monospacedDigit().minimumScaleFactor(0.4)
                    if widget.options.date {
                        Words(widget: widget, part: "date", text: Facts.write(context.date, widget.options.dateFormat, usual: context.date.formatted(.dateTime.weekday(.wide).day().month(.wide))), size: max(11, size * 0.28), color: style.dim).minimumScaleFactor(0.5)
                    }
                }
                .padding(.horizontal, 8 * widget.look.padding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: widget.options.alignment)
                }
            }
        }
    }
    private func time(_ date: Date) -> String {
        guard widget.options.timeFormat.isEmpty else { return Facts.write(date, widget.options.timeFormat, usual: "") }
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
