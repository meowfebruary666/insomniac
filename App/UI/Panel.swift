import PhotosUI
import SwiftUI

/// The editor. It is a sheet, so it is Liquid Glass too, and its own look can be changed under "app".
struct Panel: View {
    @Environment(Studio.self) private var studio
    @State private var clearing = false

    var body: some View {
        @Bindable var studio = studio
        let chrome = studio.layout.chrome
        let theme = studio.layout.theme
        NavigationStack {
            VStack(spacing: 0) {
                if studio.pickedWidget == nil { tabs }
                Form { content }.scrollContentBackground(.hidden)
            }
            .navigationTitle(studio.pickedWidget?.kind.name ?? studio.tab.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    if studio.picked != nil { Button("Back to everything", systemImage: "chevron.left") { studio.picked = nil } }
                    Button("Undo", systemImage: "arrow.uturn.backward") { studio.undo() }.disabled(studio.past.isEmpty)
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { studio.arranging = false } }
            }
        }
        .font(Fonts.make(chrome.editorFont, 16, 0))
        .foregroundStyle(chrome.editorText?.color ?? Color.primary)
        .tint(chrome.editorAccent?.color ?? theme.accent.color)
        .presentationDetents([Studio.small, .medium, .large], selection: $studio.detent)
        .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        .presentationDragIndicator(.visible)
        .presentationContentInteraction(.scrolls)
        .modifier(SheetFill(color: chrome.editorFill?.color))
    }

    private struct SheetFill: ViewModifier {
        let color: Color?
        func body(content: Content) -> some View {
            // Without a colour of its own the sheet stays Apple's glass.
            if let color { content.presentationBackground(color) } else { content }
        }
    }

    private var tabs: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(Studio.Tab.allCases) { tab in
                        let on = studio.tab == tab
                        Button { studio.tab = tab } label: {
                            Label(tab.name, systemImage: tab.icon).padding(.horizontal, 14).frame(height: 40)
                                .background(.tint.opacity(on ? 0.3 : 0), in: .capsule).contentShape(.capsule)
                        }
                        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                        .id(tab)
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
            .onAppear { reader.scrollTo(studio.tab, anchor: .center) }
            .onChange(of: studio.tab) { _, tab in withAnimation(.smooth) { reader.scrollTo(tab, anchor: .center) } }
        }
    }

    @ViewBuilder private var content: some View {
        @Bindable var studio = studio
        if let id = studio.picked, let widget = studio.pickedWidget {
            WidgetEditor(widget: Binding(get: { studio.pickedWidget ?? widget }, set: { new in studio.edit(id) { $0 = new } }))
        } else {
            switch studio.tab {
            case .add: AddTab(clearing: $clearing)
            case .theme: ThemeTab(theme: $studio.layout.theme)
            case .back: BackTab()
            case .pages: PagesTab()
            case .app: AppTab(chrome: $studio.layout.chrome)
            case .touch: TouchTab(touch: $studio.layout.touch)
            case .desk: DeskTab(layout: $studio.layout)
            case .rules: RulesTab(rules: $studio.layout.rules)
            case .all: AllTab()
            case .setups: SetupsTab()
            }
        }
    }
}

private struct AddTab: View {
    @Binding var clearing: Bool
    @Environment(Studio.self) private var studio
    var body: some View {
        if studio.layout.isEmpty {
            Section { Button("Start with a full player", systemImage: "sparkles") { studio.fill() } }
        }
        group("music", WidgetKind.allCases.filter(\.isMusic))
        group("everything else", WidgetKind.allCases.filter { !$0.isMusic })
        if !studio.layout.isEmpty {
            Section {
                Button("Clear everything", systemImage: "trash", role: .destructive) { clearing = true }
                    .confirmationDialog("Clear everything?", isPresented: $clearing, titleVisibility: .visible) {
                        Button("Clear everything", role: .destructive) { studio.clear() }
                    } message: { Text("Undo brings it back until you close the app.") }
            }
        }
    }
    private func group(_ title: String, _ kinds: [WidgetKind]) -> some View {
        Section(title) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 136), spacing: 8)], spacing: 8) {
                ForEach(kinds) { kind in
                    Button { studio.add(kind) } label: {
                        Label(kind.name, systemImage: kind.icon).lineLimit(2).padding(.horizontal, 12)
                            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                            .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 14)).contentShape(.rect)
                    }
                    .buttonStyle(Press())
                }
            }
            .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
        }
    }
}

private struct ThemeTab: View {
    @Binding var theme: Theme
    @Environment(Studio.self) private var studio
    var body: some View {
        Section("start from") {
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(Preset.all) { preset in
                        Button { studio.apply(preset) } label: {
                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(LinearGradient(colors: [preset.back.color.color, preset.back.color2.color, preset.back.color3.color], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .overlay { Circle().fill(preset.theme.accent.color).frame(width: 18) }
                                    .overlay { RoundedRectangle(cornerRadius: 16).stroke(.tint, lineWidth: theme.name == preset.name ? 3 : 0) }
                                    .frame(width: 72, height: 56)
                                Text(preset.name)
                            }
                        }
                        .buttonStyle(Press()).accessibilityAddTraits(theme.name == preset.name ? .isSelected : [])
                    }
                }
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
        }
        Section("text") {
            ColorField("text colour", $theme.text)
            FontField("title font", $theme.titleFont)
            FontField("text font", $theme.bodyFont)
        }
        Section("accent") {
            ColorField("accent", $theme.accent)
            Toggle("take it from the cover", isOn: $theme.accentFromCover)
        }
        Section("widgets") {
            ChoiceField(label: "made of", value: $theme.material, name: \.name)
            ColorField("tint", $theme.glass)
            SliderField(label: "corners", value: $theme.radius, range: 0...60)
        }
        Section {
            OwnColorField("border", $theme.border, normal: RGBA(theme.accent.r, theme.accent.g, theme.accent.b, 0))
            if theme.border != nil {
                OwnColorField("second border colour", $theme.border2, normal: theme.accent)
                SliderField(label: "border width", value: $theme.borderWidth, range: 0.5...12, step: 0.5)
                if theme.border2 != nil { SliderField(label: "seconds for one trip around", value: $theme.borderSpin, range: 0...30) }
            }
            OwnColorField("shadow or glow", $theme.shadow, normal: RGBA(0x000000, 0))
            if theme.shadow != nil { SliderField(label: "shadow size", value: $theme.shadowSize, range: 1...60) }
        } header: { Text("around widgets") } footer: { Text("Two border colours make a gradient that can travel around each widget. At 0 seconds it stands still.") }
        Section("buttons") {
            ChoiceField(label: "made of", value: $theme.buttonMaterial, name: \.name)
            ChoiceField(label: "shape", value: $theme.buttonShape, name: \.rawValue)
            ColorField("button colour", $theme.button)
            ColorField("symbol colour", $theme.icon)
        }
    }
}

private struct BackTab: View {
    @Environment(Studio.self) private var studio
    var body: some View {
        @Bindable var studio = studio
        let page = studio.layout.pages[studio.pageIndex]
        if studio.layout.pages.count > 1 {
            Section {
                Toggle("only for the page \"\(page.name)\"", isOn: Binding(
                    get: { page.back != nil },
                    set: { studio.layout.pages[studio.pageIndex].back = $0 ? studio.back : nil }))
            }
        }
        Section {
            ChoiceField(label: "show", value: $studio.back.kind, name: \.name)
            if studio.back.kind == .file { FileField(file: $studio.back.file) }
            if studio.back.kind != .file, studio.back.kind != .cover { ColorField("colour", $studio.back.color) }
            if [.gradient, .aurora].contains(studio.back.kind) {
                ColorField("second colour", $studio.back.color2)
                ColorField("third colour", $studio.back.color3)
            }
            if [.color, .gradient, .aurora].contains(studio.back.kind) { Toggle("take the colours from the cover", isOn: $studio.back.fromCover) }
            if studio.back.kind == .gradient { SliderField(label: "direction", value: $studio.back.angle, range: 0...360, unit: "°") }
        }
        Section {
            SliderField(label: "darken", value: $studio.back.dim, range: 0...0.9, step: 0.01, shown: 100, unit: "%")
            if studio.back.kind != .color { SliderField(label: "blur", value: $studio.back.blur, range: 0...60) }
        } footer: { Text("Your pictures and videos stay on this iPhone.") }
    }
}

/// Picks a photo, GIF or video from the photo library.
private struct FileField: View {
    @Binding var file: String?
    @State private var item: PhotosPickerItem?
    @State private var loading = false
    @Environment(Music.self) private var music
    var body: some View {
        PhotosPicker(selection: $item, matching: .any(of: [.images, .videos]), preferredItemEncoding: .current) {
            HStack {
                Label(file == nil ? "Choose a photo or video" : "Choose another", systemImage: "photo.on.rectangle")
                if loading { Spacer(); ProgressView() }
            }
        }
        .onChange(of: item) { _, new in
            guard let new else { return }
            loading = true
            Task {
                if let media = try? await new.loadTransferable(type: PickedMedia.self) { file = media.name } else { music.say(.badFile) }
                loading = false
                item = nil
            }
        }
    }
}

private struct PagesTab: View {
    @Environment(Studio.self) private var studio
    var body: some View {
        @Bindable var studio = studio
        Section {
            ForEach($studio.layout.pages) { $page in
                HStack {
                    Button { studio.go(to: studio.layout.pages.firstIndex { $0.id == page.id } ?? 0) } label: {
                        Image(systemName: page.id == studio.layout.pages[studio.pageIndex].id ? "circle.inset.filled" : "circle").frame(width: 32, height: 32)
                    }
                    .buttonStyle(.borderless).accessibilityLabel("Show \(page.name)")
                    TextField("name", text: $page.name)
                    if page.drawer { Image(systemName: "tray").foregroundStyle(.secondary).accessibilityLabel("Drawer") }
                    if studio.layout.pages.count > 1 {
                        Button("Remove \(page.name)", systemImage: "trash") { studio.removePage(page.id) }.labelStyle(.iconOnly).buttonStyle(.borderless).foregroundStyle(.red)
                    }
                }
            }
            .onMove { studio.layout.pages.move(fromOffsets: $0, toOffset: $1) }
            Button("Add a page", systemImage: "plus") { studio.addPage() }
        } footer: { Text("Hold a page's row to reorder it.") }
        let at = studio.pageIndex
        Section {
            Toggle("keep it in a drawer", isOn: Binding(get: { studio.layout.pages[at].drawer }, set: { on in
                let id = studio.layout.pages[at].id
                studio.layout.pages[at].drawer = on
                if on { studio.drawer = id } else { studio.drawer = nil; studio.pageID = id }
            }))
            .disabled(!studio.layout.pages[at].drawer && studio.deskPages.count < 2)
            if studio.endless, !studio.layout.pages[at].drawer {
                let origin = studio.origins[studio.layout.pages[at].id] ?? .zero
                Stepper("across: \(Config.short(origin.x / max(1, studio.canvas.width)))", value: Binding(get: { studio.layout.pages[at].across ?? origin.x / max(1, studio.canvas.width) }, set: { studio.layout.pages[at].across = $0 }), step: 0.5)
                Stepper("down: \(Config.short(studio.layout.pages[at].down))", value: $studio.layout.pages[at].down, step: 0.5)
            }
        } header: { Text(studio.layout.pages[at].name) } footer: { Text("A drawer stays hidden until a button or gesture opens it over the page you are on.") }
    }
}

private struct AppTab: View {
    @Binding var chrome: Chrome
    @Environment(Studio.self) private var studio
    var body: some View {
        @Bindable var studio = studio
        let theme = studio.layout.theme
        Section {
            Toggle("show the plus button", isOn: $chrome.plus)
            if chrome.plus { ButtonRows(look: $chrome.plusLook, symbol: "plus", hides: false) }
        } header: { Text("plus button") } footer: { Text("Drag it anywhere. Holding two fingers on the screen always opens this editor, even when the button is hidden.") }
        HabitRows(habits: $studio.layout.habits)
        Section("page dots") {
            Toggle("show them", isOn: $chrome.dots)
            if chrome.dots {
                OwnColorField("this page", $chrome.dotOn, normal: theme.text)
                OwnColorField("other pages", $chrome.dotOff, normal: theme.text)
                SliderField(label: "size", value: $chrome.dotSize, range: 3...20)
                SliderField(label: "height on the screen", value: $chrome.dotsY, range: 0...1, step: 0.005, shown: 100, unit: "%")
            }
        }
        Section("pop-up messages") {
            OwnColorField("text", $chrome.messageText, normal: theme.text)
            OwnColorField("tint", $chrome.messageFill, normal: theme.glass)
            ChoiceField(label: "made of", value: $chrome.messageFinish, name: \.name)
            Toggle("show at the bottom", isOn: $chrome.messageAtBottom)
            SliderField(label: "text size", value: $chrome.messageSize, range: 8...40)
            SliderField(label: "corners", value: $chrome.messageCorners, range: 0...40)
            Toggle("show messages", isOn: $studio.layout.habits.messages)
            SliderField(label: "seconds on screen", value: $studio.layout.habits.messageSeconds, range: 1...15)
        }
        Section {
            OwnColorField("text", $chrome.editorText, normal: theme.text)
            OwnColorField("accent", $chrome.editorAccent, normal: theme.accent)
            OwnColorField("background", $chrome.editorFill, normal: RGBA(0x1f1f22))
            OwnColorField("dot grid", $chrome.gridColor, normal: theme.text)
            FontField("font", $chrome.editorFont)
        } header: { Text("this editor") }
        Section { IconPicker() } header: { Text("app icon") } footer: { Text("iPhones only let an app switch between icons it came with.") }
        Section {
            NavigationLink("reword the app's messages") {
                Form {
                    Section {
                        ForEach(Notice.allCases) { notice in
                            TextField(notice.normal, text: $chrome.words.item(notice.rawValue, or: ""), axis: .vertical).accessibilityLabel(notice.normal)
                        }
                    } footer: { Text("Leave a line empty to keep the normal words. Parts in braces, like {song}, are filled in for you.") }
                }
                .scrollContentBackground(.hidden).navigationTitle("messages")
            }
        }
        Section("screen") {
            Toggle("use the whole screen, edge to edge", isOn: $chrome.wholeScreen)
            Toggle("show the time and battery", isOn: $chrome.statusBar)
            Toggle("feel widgets click into place", isOn: $chrome.haptics)
        }
    }
}

private struct IconPicker: View {
    /// The first one is the app's main icon, which has no name of its own.
    static let icons = ["dusk", "midnight", "tide", "cherry", "moss", "cat"]
    @State private var current = UIApplication.shared.alternateIconName ?? "dusk"
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72))], spacing: 12) {
            ForEach(Self.icons, id: \.self) { name in
                Button {
                    Task {
                        try? await UIApplication.shared.setAlternateIconName(name == "dusk" ? nil : name)
                        current = UIApplication.shared.alternateIconName ?? "dusk"
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image("icon-\(name)").resizable().frame(width: 60, height: 60).clipShape(.rect(cornerRadius: 14))
                            .overlay { RoundedRectangle(cornerRadius: 14).stroke(.tint, lineWidth: current == name ? 3 : 0) }
                        Text(name)
                    }
                }
                .buttonStyle(Press()).accessibilityAddTraits(current == name ? .isSelected : [])
            }
        }
    }
}

private struct TouchTab: View {
    @Binding var touch: TouchEffect
    @Environment(Studio.self) private var studio
    var body: some View {
        @Bindable var studio = studio
        Section {
            ChoiceField(label: "pops up where you touch", value: $touch.kind, name: \.name)
            if touch.kind == .own { TextField("text or emoji", text: $touch.text) }
            if touch.kind != .none {
                ColorField("colour", $touch.color)
                SliderField(label: "size", value: $touch.size, range: 12...120)
            }
        } footer: { Text("The phone version of the cat cursor.") }
        BindRows(binds: $studio.layout.binds, choices: Bind.Touch.anywhere, title: "gestures that work anywhere",
                 note: "Double tap and hold work on empty places. Give a widget its own gestures in its settings. Holding two fingers always opens this editor.")
    }
}

private struct SetupsTab: View {
    @Environment(Studio.self) private var studio
    @State private var name = ""
    var body: some View {
        Section {
            HStack {
                TextField("name", text: $name)
                Button("Save this one") { studio.keepSetup(named: name); name = "" }.buttonStyle(.borderless).disabled(studio.layout.isEmpty)
            }
        } footer: { Text("Keeps the whole thing: widgets, pages, colours, fonts and background.") }
        if !studio.setups.isEmpty {
            Section("saved") {
                ForEach(studio.setups) { setup in Button(setup.name) { studio.use(setup) } }
                    .onDelete { offsets in offsets.map { studio.setups[$0].id }.forEach(studio.removeSetup) }
            }
        }
    }
}

// MARK: - One widget

private struct WidgetEditor: View {
    @Binding var widget: Widget
    @Environment(Studio.self) private var studio

    var body: some View {
        let theme = studio.layout.theme
        options
        if !widget.kind.texts.isEmpty {
            Section("text") {
                ForEach(widget.kind.texts, id: \.id) { part in
                    NavigationLink(part.name) {
                        Form { TextRows(look: $widget.options.texts.item(part.id, or: TextLook()), theme: theme) }
                            .scrollContentBackground(.hidden).navigationTitle(part.name)
                    }
                }
                ForEach(widget.kind.words, id: \.id) { word in
                    LabeledContent("\"\(word.normal)\"") {
                        TextField("reword", text: $widget.options.words.item(word.id, or: "")).multilineTextAlignment(.trailing)
                    }
                }
            }
        }
        if !widget.kind.pieces.isEmpty {
            Section("buttons") {
                ForEach(widget.kind.pieces) { piece in
                    NavigationLink {
                        Form {
                            let look = $widget.options.buttons.item(piece.id, or: ButtonLook())
                            if piece.faceOnly { SymbolField(value: look.symbol, normal: piece.symbol) } else { ButtonRows(look: look, symbol: piece.symbol, hides: true) }
                        }
                        .scrollContentBackground(.hidden).navigationTitle(piece.name)
                    } label: {
                        Label { Text(piece.name) } icon: { Glyph(name: widget.options.buttons[piece.id]?.symbol ?? piece.symbol, size: 16) }
                    }
                }
            }
        }
        if widget.kind.hasBar {
            Section("bar") {
                OwnColorField("filled part", $widget.options.bar.fill, normal: theme.text)
                OwnColorField("empty part", $widget.options.bar.track, normal: theme.text)
                SliderField(label: "thickness", value: $widget.options.bar.thickness, range: 1...30)
                if widget.kind != .player {
                    OwnColorField("knob", $widget.options.bar.knob, normal: theme.text)
                    SliderField(label: "knob size", value: $widget.options.bar.knobSize, range: 0...44)
                }
            }
        }
        Section("colours") {
            OwnColorField("text", $widget.look.text, normal: theme.text)
            OwnColorField("accent", $widget.look.accent, normal: theme.accent)
            OwnColorField("buttons", $widget.look.button, normal: theme.button)
            OwnColorField("symbols", $widget.look.icon, normal: theme.icon)
        }
        Section("behind it") {
            OwnChoiceField(label: "made of", value: $widget.look.material, name: \.name)
            OwnColorField("tint", $widget.look.glass, normal: theme.glass)
            SliderField(label: "corners", value: $widget.look.radius.or(theme.radius), range: 0...200)
            OwnColorField("border", $widget.look.border, normal: RGBA(theme.text.r, theme.text.g, theme.text.b, 0))
            if widget.look.border != nil {
                OwnColorField("second border colour", $widget.look.border2, normal: theme.accent)
                if widget.look.border2 != nil { SliderField(label: "seconds for one trip around", value: $widget.look.borderSpin.or(theme.borderSpin), range: 0...30) }
            }
            SliderField(label: "border width", value: $widget.look.borderWidth.or(theme.borderWidth), range: 0.5...12, step: 0.5)
            OwnColorField("shadow or glow", $widget.look.shadow, normal: RGBA(0x000000, 0))
            if widget.look.shadow != nil { SliderField(label: "shadow size", value: $widget.look.shadowSize.or(theme.shadowSize), range: 1...60) }
        }
        Section("shape") {
            FontField("font", $widget.look.font)
            SliderField(label: "content size", value: $widget.look.scale, range: 0.5...3, step: 0.05, shown: 100, unit: "%")
            SliderField(label: "boldness", value: $widget.look.bold, range: -0.8...0.6, step: 0.05, shown: 100)
            SliderField(label: "space inside", value: $widget.look.padding, range: 0...3, step: 0.05, shown: 100, unit: "%")
            SliderField(label: "opacity", value: $widget.look.opacity, range: 0.1...1, step: 0.01, shown: 100, unit: "%")
            SliderField(label: "turn", value: $widget.look.turn, range: -180...180, unit: "°")
        }
        PlaceRows(widget: $widget)
        BindRows(binds: $widget.binds, choices: Bind.Touch.onWidget, title: "gestures on this widget", note: "")
        Section {
            Button("Bring forward", systemImage: "square.2.layers.3d.top.filled") { studio.restack(widget.id, by: 1) }
            Button("Send back", systemImage: "square.2.layers.3d.bottom.filled") { studio.restack(widget.id, by: -1) }
            Button("Duplicate", systemImage: "plus.square.on.square") { studio.duplicate(widget.id) }
            Button("Give every widget this look", systemImage: "paintbrush") { studio.share(widget.look) }
            Button("Remove", systemImage: "trash", role: .destructive) { studio.remove(widget.id) }
        }
    }

    @ViewBuilder private var options: some View {
        switch widget.kind {
        case .text:
            Section { TextField("text", text: $widget.options.text, axis: .vertical).lineLimit(1...6); align }
        case .title: Section { align }
        case .lyrics:
            Section { Toggle("only the line being sung", isOn: $widget.options.oneLine); align }
        case .songs:
            Section {
                OwnListField(list: $widget.options.list)
                Toggle("show covers", isOn: $widget.options.showArt)
                Toggle("show the source filter", isOn: $widget.options.showFilter)
                SliderField(label: "row size", value: $widget.options.rowSize, range: 0.5...2, step: 0.05, shown: 100, unit: "%")
                SliderField(label: "space between rows", value: $widget.options.rowGap, range: 0...30)
                SliderField(label: "cover corners", value: $widget.options.artRadius.or(10), range: 0...50)
                SliderField(label: "row corners", value: $widget.options.rowCorners, range: 0...50)
                OwnColorField("row that is playing", $widget.options.highlight, normal: RGBA(0xffffff, 0.1))
            }
        case .player:
            Section {
                Toggle("show the cover", isOn: $widget.options.showArt)
                SliderField(label: "cover corners", value: $widget.options.artRadius.or(12), range: 0...50)
            }
        case .shelf: Section { OwnColorField("chosen tab", $widget.options.highlight, normal: RGBA(0xffffff, 0.12)) }
        case .cover: Section { Toggle("spin like a record", isOn: $widget.options.spin) } footer: {
            Text("YouTube's video covers this while a YouTube song plays, so spinning only shows with SoundCloud. Raise the corners for a round record.")
        }
        case .button:
            StepRows(steps: $widget.options.steps, title: "what it does")
        case .panel:
            ModuleRows(modules: $widget.options.modules)
            Section {
                SliderField(label: "space between pieces", value: $widget.options.moduleGap, range: 0...40)
                Toggle("24-hour clock", isOn: $widget.options.day24)
            }
        case .picture:
            Section { FileField(file: $widget.options.file); Toggle("fill the frame", isOn: $widget.options.fill) }
        case .clock:
            Section {
                Toggle("24-hour", isOn: $widget.options.day24)
                Toggle("seconds", isOn: $widget.options.seconds)
                Toggle("date", isOn: $widget.options.date)
                align
            }
        case .cat:
            Section { ColorField("fur", $widget.options.fur); ColorField("lines and eyes", $widget.options.catLines) }
        case .code:
            Section {
                TextField("HTML", text: $widget.options.code, axis: .vertical).lineLimit(4...14).font(.system(size: 14, design: .monospaced))
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
            } footer: { Text("HTML, CSS and JavaScript. It cannot reach your music or files, but only paste code you trust.") }
        case .search, .controls, .seek, .volume: EmptyView()
        }
    }
    private var align: some View {
        Picker("line up", selection: $widget.options.align) {
            ForEach(Options.Align.allCases) { Image(systemName: $0 == .leading ? "text.alignleft" : $0 == .center ? "text.aligncenter" : "text.alignright").tag($0) }
        }
        .pickerStyle(.segmented)
    }
}

private struct OwnListField: View {
    @Binding var list: Library?
    var body: some View {
        Picker("shows", selection: $list) {
            Text("what the library bar picks").tag(Library?.none)
            ForEach(Library.allCases) { Text($0.name).tag(Library?.some($0)) }
        }
    }
}

struct TextRows: View {
    @Binding var look: TextLook
    let theme: Theme
    var body: some View {
        Section {
            Toggle("show it", isOn: Binding(get: { !look.hidden }, set: { look.hidden = !$0 }))
            OwnColorField("colour", $look.color, normal: theme.text)
            FontField("font", $look.font)
            SliderField(label: "size", value: $look.size, range: 0.4...4, step: 0.05, shown: 100, unit: "%")
            SliderField(label: "boldness", value: $look.bold, range: -0.8...0.6, step: 0.05, shown: 100)
        }
        Section {
            ChoiceField(label: "letters", value: $look.letters, name: \.rawValue)
            Toggle("italic", isOn: $look.italic)
            Toggle("underline", isOn: $look.underline)
            SliderField(label: "letter spacing", value: $look.spacing, range: -3...20, step: 0.5)
            OwnColorField("glow", $look.glow, normal: RGBA(0xffffff, 0))
        }
    }
}

struct ButtonRows: View {
    @Binding var look: ButtonLook
    let symbol: String
    let hides: Bool
    @Environment(Studio.self) private var studio
    var body: some View {
        let theme = studio.layout.theme
        if hides { Toggle("show it", isOn: Binding(get: { !look.hidden }, set: { look.hidden = !$0 })) }
        SymbolField(value: $look.symbol, normal: symbol)
        OwnColorField("symbol colour", $look.color, normal: theme.icon)
        OwnColorField("button colour", $look.fill, normal: theme.button)
        OwnChoiceField(label: "made of", value: $look.finish, name: \.name)
        OwnChoiceField(label: "button shape", value: $look.shape, name: \.rawValue)
        SliderField(label: "button size", value: $look.size, range: 0.4...3, step: 0.05, shown: 100, unit: "%")
        OwnColorField("border", $look.border, normal: RGBA(theme.text.r, theme.text.g, theme.text.b, 0))
        if look.border != nil { SliderField(label: "border width", value: $look.borderWidth, range: 0.5...8, step: 0.5) }
    }
}

extension Binding {
    /// One entry of a dictionary, made the first time it is changed.
    func item<Item>(_ key: String, or normal: Item) -> Binding<Item> where Value == [String: Item] {
        Binding<Item>(get: { wrappedValue[key] ?? normal }, set: { wrappedValue[key] = $0 })
    }
    func or<Item>(_ normal: Item) -> Binding<Item> where Value == Item? {
        Binding<Item>(get: { wrappedValue ?? normal }, set: { wrappedValue = $0 })
    }
}
