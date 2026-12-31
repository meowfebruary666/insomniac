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
                if studio.showing != nil { ShowingBar() }
                if studio.pickedWidget == nil { tabs }
                Form { content.listRowBackground(chrome.editorRow.map { AnyView($0.color) }) }.scrollContentBackground(.hidden)
            }
            .onAppear { studio.finding = studio.tab == .all ? studio.finding : "" }
            .navigationTitle(studio.pickedWidget?.kind.name ?? name(studio.tab))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    if studio.picked != nil { Button("Back to everything", systemImage: "chevron.left") { studio.picked = nil } }
                    Button("Undo", systemImage: "arrow.uturn.backward") { studio.undo() }.disabled(studio.past.isEmpty)
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { studio.arranging = false } }
            }
        }
        .font(Fonts.make(chrome.editorFont, min(30, max(8, chrome.editorSize)), 0))
        .foregroundStyle(chrome.editorText?.color ?? Color.primary)
        .tint(chrome.editorAccent?.color ?? theme.accent.color)
        .presentationDetents([Studio.small, .medium, .large], selection: $studio.detent)
        .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        .presentationDragIndicator(.visible)
        .presentationContentInteraction(.scrolls)
        .modifier(SheetFill(color: chrome.editorFill?.color, corners: chrome.editorCorners))
    }

    private struct SheetFill: ViewModifier {
        let color: Color?
        let corners: Double?
        func body(content: Content) -> some View {
            // Without a colour of its own the sheet stays Apple's glass.
            if let color { content.presentationBackground(color).presentationCornerRadius(corners.map { CGFloat($0) }) } else { content.presentationCornerRadius(corners.map { CGFloat($0) }) }
        }
    }

    private var tabs: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(shown) { tab in
                        let on = studio.tab == tab, style = studio.layout.chrome.editorTabs
                        Button { studio.tab = tab } label: {
                            HStack(spacing: 8) {
                                if style != .words { Glyph(name: studio.layout.chrome.tabs[tab.rawValue]?.symbol ?? tab.icon, size: 16) }
                                if style != .symbols { Text(name(tab)) }
                            }
                            .padding(.horizontal, 14).frame(height: 40)
                                .background(.tint.opacity(on ? 0.3 : 0), in: .capsule).contentShape(.capsule)
                        }
                        .buttonStyle(.plain).accessibilityLabel(name(tab)).accessibilityAddTraits(on ? .isSelected : [])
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

    private func name(_ tab: Studio.Tab) -> String { studio.layout.chrome.tabs[tab.rawValue].flatMap { $0.name.isEmpty ? nil : $0.name } ?? tab.name }
    /// The tabs in the user's order. "App" always stays, because hidden ones are brought back there.
    private var shown: [Studio.Tab] {
        let own = studio.layout.chrome.tabs
        return Array(Studio.Tab.allCases.enumerated()).filter { $0.element == .app || !(own[$0.element.rawValue]?.hidden ?? false) }
            .sorted { (own[$0.element.rawValue]?.place ?? Double($0.offset + 1), $0.offset) < (own[$1.element.rawValue]?.place ?? Double($1.offset + 1), $1.offset) }.map(\.element)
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
            case .moves: MovesTab(layout: $studio.layout)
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
        @Bindable var studio = studio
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
        Section {
            NavigationLink { Form { SchemeRows() }.plainForm("colour scheme") } label: { LabeledContent("colour scheme") { Text(studio.layout.palette.name.replacingOccurrences(of: "-", with: " ")) } }
        } footer: { Text("Sixteen colours for the whole app, like the ones people use in Linux terminals.") }
        AutoSections(part: $theme, groups: Groups.theme, except: ["name"], place: "theme.")
        SymbolRows(symbols: $studio.layout.symbols)
        Section {
            NavigationLink("every widget") { Form { SortRows(sort: $studio.layout.all, kind: nil, place: "all.") }.plainForm("every widget") }
            NavigationLink("only one sort of widget") {
                Form {
                    ForEach(WidgetKind.allCases) { kind in
                        NavigationLink { Form { SortRows(sort: $studio.layout.kinds.item(kind.rawValue, or: Sort()), kind: kind) }.plainForm("every " + kind.name) } label: {
                            LabeledContent { Text(studio.layout.kinds[kind.rawValue].map { $0 == Sort() ? "" : "changed" } ?? "") } label: { Label(kind.name, systemImage: kind.icon) }
                        }
                    }
                }
                .plainForm("one sort of widget")
            }
        } header: { Text("change many at once") } footer: { Text("Frames, title bars, tilt, patterns, text and buttons, said once for all of them.") }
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
        if studio.back.kind == .file {
            Section {
                FileField(file: $studio.back.file)
                ForEach(studio.back.pictures) { shot in
                    HStack {
                        if let file = shot.file { Media(file: file, fill: true).frame(width: 56, height: 40).clipShape(.rect(cornerRadius: 8)) }
                        FileField(file: Binding(get: { studio.back.pictures.first { $0.id == shot.id }?.file }, set: { new in if let at = studio.back.pictures.firstIndex(where: { $0.id == shot.id }) { studio.back.pictures[at].file = new } }))
                    }
                }
                .onDelete { studio.back.pictures.remove(atOffsets: $0) }
                Button("Add another picture", systemImage: "plus") { studio.back.pictures.append(Shot()) }
                if !studio.back.pictures.isEmpty { AutoRows(part: $studio.back, only: ["every", "mixed", "swapSeconds"]) }
            } header: { Text("pictures") } footer: { Text("Several pictures take turns. They stay on this iPhone.") }
        }
        ForEach(Groups.back(studio.back.kind), id: \.title) { group in Section(group.title) { AutoRows(part: $studio.back, only: group.keys, place: studio.layout.pages[studio.pageIndex].back == nil ? "back." : "pages.\(studio.pageIndex + 1).back.") } }
        AutoSections(part: $studio.layout.effects, groups: Groups.effects, place: "effects.")
    }
}

/// Picks a photo, GIF or video from the photo library.
struct FileField: View {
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
        Section {
            AutoRows(part: $chrome, only: ["plus", "quiet", "plusX", "plusY"])
            NavigationLink("its look") { Form { ButtonSections(look: $chrome.plusLook, except: ["hidden"]) }.plainForm("plus button") }
            PlaysLink(plays: $studio.layout.motion.forPlus)
            NavigationLink { Form { StepRows(steps: $chrome.plusSteps, title: "tapping it does") }.plainForm("plus button") } label: { LabeledContent("tapping it") { Text(chrome.plusSteps.isEmpty ? "opens this editor" : summary(chrome.plusSteps)).lineLimit(1) } }
        } header: { Text("plus button") } footer: { Text("Drag it anywhere. When a tap does something else, holding it opens this editor. So does holding two fingers on the screen, even when the button is hidden.") }
        Section("first screen") {
            AutoRows(part: $chrome, only: ["welcomeX", "welcomeY", "starter"])
            NavigationLink("its button") { Form { ButtonSections(look: $chrome.welcomeLook, except: ["hidden"]) }.plainForm("first button") }
            NavigationLink("its words") { Form { TextRows(look: $chrome.welcomeText) }.plainForm("first words") }
        }
        AutoSections(part: $chrome, groups: Groups.app, except: Groups.appElsewhere, place: "chrome.")
        Section {
            NavigationLink("the tabs up there") {
                Form {
                    ForEach(Studio.Tab.allCases) { tab in
                        NavigationLink { Form { AutoRows(part: $chrome.tabs.item(tab.rawValue, or: TabLook()), except: tab == .app ? ["hidden"] : []) }.plainForm(tab.name) } label: { Label(tab.name, systemImage: tab.icon) }
                    }
                }
                .plainForm("tabs")
            }
        }
        AroundRows(layout: $studio.layout)
        HabitRows(habits: $studio.layout.habits)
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
            AutoRows(part: $touch, except: touch.kind == .none ? ["color", "size", "text", "many", "spread", "seconds", "turns", "rises"] : touch.kind == .own ? [] : ["text"])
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
    /// Like "pages.1.widgets.2.", for settings that follow something.
    private var place: String? {
        for (page, one) in studio.layout.pages.enumerated() {
            if let at = one.widgets.firstIndex(where: { $0.id == widget.id }) { return "pages.\(page + 1).widgets.\(at + 1)." }
        }
        return nil
    }

    var body: some View {
        own
        ForEach(widget.kind.settings, id: \.title) { group in Section(group.title) { AutoRows(part: $widget.options, only: group.keys, place: place.map { $0 + "options." }) } }
        if !widget.kind.texts.isEmpty {
            Section("text") {
                ForEach(widget.kind.texts, id: \.id) { part in
                    NavigationLink(part.name) { Form { TextRows(look: $widget.options.texts.item(part.id, or: TextLook())) }.plainForm(part.name) }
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
                            if piece.faceOnly { SymbolField(value: look.symbol, normal: piece.symbol) } else { ButtonSections(look: look) }
                        }
                        .plainForm(piece.name)
                    } label: {
                        Label { Text(piece.name) } icon: { Glyph(name: widget.options.buttons[piece.id]?.symbol ?? piece.symbol, size: 16) }
                    }
                }
            }
        }
        if widget.kind.hasBar { AutoSections(part: $widget.options.bar, groups: Groups.bar, place: place.map { $0 + "options.bar." }) }
        if widget.kind == .terminal { AutoSections(part: $widget.options.terminal, groups: Groups.terminal, place: place.map { $0 + "options.terminal." }) }
        LookSections(look: $widget.look, place: place.map { $0 + "look." })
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

    /// What this kind of widget needs besides plain settings.
    @ViewBuilder private var own: some View {
        switch widget.kind {
        case .button: StepRows(steps: $widget.options.steps, title: "what it does")
        case .panel: ModuleRows(modules: $widget.options.modules)
        case .picture: Section { FileField(file: $widget.options.file) }
        case .code:
            Section {
                TextField("HTML", text: $widget.options.code, axis: .vertical).lineLimit(4...14).font(.system(size: 14, design: .monospaced))
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
            } footer: { Text("HTML, CSS and JavaScript. It cannot reach your music or files, but only paste code you trust.") }
        case .cover: Section {} footer: { Text("YouTube's video covers this while a YouTube song plays, so most of these only show with SoundCloud. Raise the corners for a round record.") }
        case .terminal: Section {} footer: { Text("Type help in it for all the words. customise opens this editor, and alone brings the rest of the app back.") }
        case .bars: Section {} footer: { Text("iPhones do not let an app listen to the players inside it, so the bars make up their own dance while music plays.") }
        case .fetch: Section {} footer: { Text("Filled in for you: {colours}, {tiling}, {font}, {song}, {artist}, {liked}, {battery}, {time}, {widgets}, {page}, {cpu}, {memory}, {disk} and {ios}. Two spaces separate a name from what follows.") }
        default: EmptyView()
        }
    }
}

struct TextRows: View {
    @Binding var look: TextLook
    var body: some View {
        AutoSections(part: $look, groups: Groups.text)
        Section("animations") { PlaysLink(plays: $look.animate) }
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
