import SwiftUI

// The parts of the editor for the desktop, gestures, rules, panels and the config.

struct DeskTab: View {
    @Binding var layout: Layout
    @Environment(Studio.self) private var studio

    var body: some View {
        Section {
            ForEach(Desktop.all) { desktop in
                Button { studio.use(desktop) } label: {
                    HStack(spacing: 14) {
                        Image(systemName: desktop.icon).font(.system(size: 20)).foregroundStyle(.tint).frame(width: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(desktop.like)
                            Text(desktop.about).font(.system(size: 13)).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        } header: { Text("ready-made desktops") } footer: { Text("Your widgets, colours and own gestures stay. Everything these do can be changed below, and undo takes you back.") }

        Section("pages") {
            ChoiceField(label: "layout", value: $layout.desk.flow, name: \.name)
            if layout.desk.flow == .canvas {
                Toggle("settle on the nearest page", isOn: $layout.desk.settles)
                SliderField(label: "glide", value: $layout.desk.glide, range: 0...3, step: 0.05, shown: 100, unit: "%")
                SliderField(label: "furthest zoom", value: $layout.desk.farthest, range: 0.05...1, step: 0.05, shown: 100, unit: "%")
                SliderField(label: "closest zoom", value: $layout.desk.closest, range: 1...6, step: 0.1, shown: 100, unit: "%")
            } else { ChoiceField(label: "a leaving page", value: $layout.motion.pages, name: \.rawValue) }
        }
        if layout.desk.flow == .canvas {
            Section("map") {
                Toggle("show it", isOn: $layout.desk.map)
                Toggle("keep it there after moving", isOn: $layout.desk.mapStays)
                SliderField(label: "size", value: $layout.desk.mapSize, range: 40...240)
                SliderField(label: "across the screen", value: $layout.desk.mapX, range: 0...1, step: 0.01, shown: 100, unit: "%")
                SliderField(label: "down the screen", value: $layout.desk.mapY, range: 0...1, step: 0.01, shown: 100, unit: "%")
                OwnColorField("tint", $layout.desk.mapFill, normal: layout.theme.glass)
                OwnColorField("widgets", $layout.desk.mapWidgets, normal: layout.theme.text)
                OwnColorField("where you are", $layout.desk.mapView, normal: layout.theme.accent)
            }
        }
        TileRows(page: $layout.pages[studio.pageIndex])
        Section("animation") {
            ChoiceField(label: "feel", value: $layout.motion.curve, name: \.name)
            SliderField(label: "speed", value: $layout.motion.speed, range: 0.2...4, step: 0.1, shown: 100, unit: "%")
            SliderField(label: "wobbly widgets", value: $layout.motion.wobble, range: 0...4, step: 0.1, shown: 100, unit: "%")
            SliderField(label: "pressed button size", value: $layout.motion.press, range: 0.5...1.3, step: 0.01, shown: 100, unit: "%")
        }
        Section("arranging") {
            SliderField(label: "widgets snap to", value: $layout.desk.snap, range: 1...48, unit: " pt")
            SliderField(label: "dot grid", value: $layout.desk.grid, range: 12...80, unit: " pt")
            SliderField(label: "darkness behind a drawer", value: $layout.desk.drawerDim, range: 0...1, step: 0.01, shown: 100, unit: "%")
            SliderField(label: "floating video", value: $layout.desk.video, range: 200...360, unit: " pt")
        }
    }
}

private struct TileRows: View {
    @Binding var page: Page
    @Environment(Studio.self) private var studio
    var body: some View {
        Section {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(Tile.Kind.allCases) { kind in
                        let on = page.tile.kind == kind
                        Button { withAnimation(studio.animation) { page.tile.kind = kind } } label: {
                            VStack(spacing: 6) {
                                Image(systemName: kind.icon).font(.system(size: 20)).frame(height: 24)
                                Text(kind.name).font(.system(size: 12)).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true)
                            }
                            .frame(width: 92).padding(.vertical, 10)
                            .background(.tint.opacity(on ? 0.3 : 0.08), in: .rect(cornerRadius: 14)).contentShape(.rect)
                        }
                        .buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
            if page.tile.kind != .free {
                SliderField(label: "space between", value: $page.tile.gap, range: 0...60)
                SliderField(label: "space at the sides", value: $page.tile.margin, range: 0...80)
                SliderField(label: "space on top", value: $page.tile.top, range: 0...200)
                SliderField(label: "space below", value: $page.tile.bottom, range: 0...200)
            }
            if [.main, .spiral].contains(page.tile.kind) { SliderField(label: "size of the first one", value: $page.tile.ratio, range: 0.1...0.9, step: 0.01, shown: 100, unit: "%") }
            if page.tile.kind == .main { Toggle("the big one on the left", isOn: $page.tile.beside) }
            if page.tile.kind == .columns { Stepper("columns: \(page.tile.columns)", value: $page.tile.columns, in: 1...6) }
            if studio.layout.pages.count > 1 {
                Button("Tile every page like this", systemImage: "rectangle.on.rectangle") {
                    let tile = page.tile
                    for at in studio.layout.pages.indices { studio.layout.pages[at].tile = tile }
                }
            }
        } header: { Text("tiling on \"\(page.name)\"") } footer: { Text("Tiled widgets arrange themselves. Drag one onto another to trade places.") }
    }
}

/// Where a widget sticks, how it tiles and when it shows.
struct PlaceRows: View {
    @Binding var widget: Widget
    @Environment(Studio.self) private var studio
    var body: some View {
        Section {
            ChoiceField(label: "stick to a side", value: $widget.edge) { $0 == .none ? "no" : $0.rawValue }
            if widget.edge != .none { SliderField(label: "space around it", value: $widget.edgeGap, range: 0...40) } else { Toggle("show on every page", isOn: $widget.pinned) }
            ChoiceField(label: "show", value: $widget.shown, name: \.name)
            if !widget.onEveryPage, studio.layout.pages[studio.pageIndex].tile.kind != .free {
                Toggle("float above the tiles", isOn: $widget.floats)
                if !widget.floats {
                    Toggle("stretch in tilings", isOn: Binding(get: { widget.tileHeight == nil }, set: { widget.height = $0 ? 0 : Double(widget.kind.size.height) }))
                    if let height = widget.tileHeight {
                        SliderField(label: "height", value: Binding(get: { height }, set: { widget.height = $0 }), range: 24...500)
                    } else { SliderField(label: "share of the space", value: $widget.share, range: 0.1...5, step: 0.1, shown: 100, unit: "%") }
                }
            }
        } header: { Text("place") } footer: { Text("A widget on a side works like a panel: tiles make room for it.") }
    }
}

struct HabitRows: View {
    @Binding var habits: Habits
    var body: some View {
        Section("player") {
            ChoiceField(label: "tapping a song", value: $habits.tap, name: \.name)
            Toggle("search YouTube Music", isOn: $habits.youtube)
            Toggle("search SoundCloud", isOn: $habits.soundcloud)
            Toggle("play the next song by itself", isOn: $habits.goOn)
            Toggle("skip songs that do not work", isOn: $habits.skipBroken)
            Toggle("look for another upload of a blocked song", isOn: $habits.otherUploads)
            SliderField(label: "\"previous\" restarts the song after", value: $habits.restartAfter, range: 0...30, unit: " s")
            Stepper("remember \(habits.remember) played songs", value: $habits.remember, in: 5...500, step: 5)
            Toggle("keep the screen on", isOn: $habits.awake)
        }
    }
}

// MARK: - Doing things

/// The list of things a button, gesture or rule does, one after the other.
struct StepRows: View {
    @Binding var steps: [Step]
    let title: String
    var body: some View {
        Section(title) {
            ForEach(steps) { step in
                StepRow(step: Binding(get: { steps.first { $0.id == step.id } ?? step }, set: { new in
                    if let at = steps.firstIndex(where: { $0.id == step.id }) { steps[at] = new }
                }))
            }
            .onDelete { steps.remove(atOffsets: $0) }
            .onMove { steps.move(fromOffsets: $0, toOffset: $1) }
            Button(steps.isEmpty ? "Add something to do" : "Then also", systemImage: "plus") { steps.append(Step()) }
        }
    }
}

private struct StepRow: View {
    @Binding var step: Step
    @Environment(Studio.self) private var studio
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(selection: $step.action) {
                ForEach(ButtonAction.allCases) { Label($0.name, systemImage: $0.icon).tag($0) }
            } label: { Image(systemName: step.action.icon).foregroundStyle(.tint).frame(width: 28, alignment: .leading) }
            switch step.action.need {
            case .nothing: EmptyView()
            case .page:
                Picker("page", selection: $step.page) {
                    ForEach(Array(studio.layout.pages.enumerated()).filter { step.action != .drawer || $0.element.drawer }, id: \.offset) { Text($0.element.name).tag($0.offset) }
                }
            case .amount: SliderField(label: step.action == .sleep ? "minutes" : "seconds", value: $step.amount, range: 5...120, step: 5)
            case .theme:
                Picker("theme", selection: $step.name) {
                    Text("the next one").tag("")
                    ForEach(Preset.all) { Text($0.name).tag($0.name) }
                }
            case .setup:
                Picker("setup", selection: $step.name) {
                    Text(studio.setups.isEmpty ? "save one first" : "choose").tag("")
                    ForEach(studio.setups) { Text($0.name).tag($0.name) }
                }
            case .widget:
                Picker("widget", selection: $step.target) {
                    Text("choose").tag(UUID?.none)
                    ForEach(studio.layout.pages) { page in
                        ForEach(page.widgets) { Text("\(page.name): \($0.kind.name)").tag(UUID?.some($0.id)) }
                    }
                }
            case .text: TextField("what it says", text: $step.name)
            }
        }
    }
}

private func summary(_ steps: [Step]) -> String { steps.isEmpty ? "nothing yet" : steps.map(\.action.name).joined(separator: ", then ") }

struct BindRows: View {
    @Binding var binds: [Bind]
    let choices: [Bind.Touch]
    let title: String
    let note: String
    var body: some View {
        Section {
            ForEach(binds) { bind in
                NavigationLink {
                    let own = Binding<Bind>(get: { binds.first { $0.id == bind.id } ?? bind }, set: { new in
                        if let at = binds.firstIndex(where: { $0.id == bind.id }) { binds[at] = new; binds[at].extra = false }
                    })
                    Form {
                        Section { Picker("when you", selection: own.touch) { ForEach(choices) { Text($0.name).tag($0) } } }
                        StepRows(steps: own.steps, title: "it does")
                    }
                    .scrollContentBackground(.hidden).navigationTitle("gesture")
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(bind.touch.name)
                        Text(summary(bind.steps)).font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                }
            }
            .onDelete { binds.remove(atOffsets: $0) }
            Button("Add a gesture", systemImage: "plus") {
                binds.append(Bind(touch: choices.first { touch in !binds.contains { $0.touch == touch } } ?? choices[0]))
            }
        } header: { Text(title) } footer: { Text(note.isEmpty ? "Swipe a row left to remove it." : note + " Swipe a row left to remove it.") }
    }
}

struct RulesTab: View {
    @Binding var rules: [Rule]
    var body: some View {
        Section {
            ForEach(rules) { rule in
                NavigationLink {
                    let own = Binding<Rule>(get: { rules.first { $0.id == rule.id } ?? rule }, set: { new in
                        if let at = rules.firstIndex(where: { $0.id == rule.id }) { rules[at] = new }
                    })
                    Form {
                        Section {
                            Toggle("on", isOn: own.on)
                            ChoiceField(label: "when", value: own.when, name: \.name)
                            if own.wrappedValue.when == .clock {
                                DatePicker("time", selection: Binding(
                                    get: { Calendar.current.date(bySettingHour: min(23, max(0, own.wrappedValue.hour)), minute: min(59, max(0, own.wrappedValue.minute)), second: 0, of: .now) ?? .now },
                                    set: { date in
                                        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                                        own.wrappedValue.hour = parts.hour ?? 0
                                        own.wrappedValue.minute = parts.minute ?? 0
                                    }), displayedComponents: .hourAndMinute)
                            }
                        }
                        StepRows(steps: own.steps, title: "do this")
                    }
                    .scrollContentBackground(.hidden).navigationTitle("rule")
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("when " + rule.when.name + (rule.when == .clock ? String(format: " %02d:%02d", rule.hour, rule.minute) : ""))
                        Text(summary(rule.steps)).font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    .opacity(rule.on ? 1 : 0.5)
                }
            }
            .onDelete { rules.remove(atOffsets: $0) }
            Button("Add a rule", systemImage: "plus") { rules.append(Rule()) }
        } header: { Text("when this, do that") } footer: { Text("For example: at 22:00 change the theme, or show the cat when music plays. Rules run while the app is open. Swipe a row left to remove it.") }
    }
}

struct ModuleRows: View {
    @Binding var modules: [Module]
    @Environment(Studio.self) private var studio
    var body: some View {
        Section {
            ForEach(modules) { module in
                NavigationLink {
                    let own = Binding<Module>(get: { modules.first { $0.id == module.id } ?? module }, set: { new in
                        if let at = modules.firstIndex(where: { $0.id == module.id }) { modules[at] = new }
                    })
                    Form { rows(own) }.scrollContentBackground(.hidden).navigationTitle(module.kind.name)
                } label: {
                    Label { Text(module.kind == .button ? summary(module.steps) : module.kind == .text ? module.text : module.kind.name) } icon: {
                        Glyph(name: module.button.symbol ?? (module.kind == .button ? module.steps.first?.action.icon : nil) ?? module.kind.icon, size: 15)
                    }
                }
            }
            .onDelete { modules.remove(atOffsets: $0) }
            .onMove { modules.move(fromOffsets: $0, toOffset: $1) }
            Menu {
                ForEach(Module.Kind.allCases) { kind in
                    Button(kind.name, systemImage: kind.icon) { modules.append(Module(kind: kind, steps: kind == .button ? [Step()] : [])) }
                }
            } label: { Label("Add a piece", systemImage: "plus") }
        } header: { Text("pieces, in order") } footer: { Text("Hold a row to move it, swipe it left to remove it.") }
    }
    @ViewBuilder private func rows(_ module: Binding<Module>) -> some View {
        let kind = module.wrappedValue.kind, theme = studio.layout.theme
        Section {
            ChoiceField(label: "shows", value: module.kind, name: \.name)
            if kind == .text { TextField("text", text: module.text) }
            if kind == .progress { SliderField(label: "length", value: module.width, range: 10...400) }
        }
        if kind != .gap, kind != .progress { StepRows(steps: module.steps, title: kind == .button ? "what it does" : "when tapped") }
        if kind == .button {
            Section("look") { ButtonRows(look: module.button, symbol: module.wrappedValue.steps.first?.action.icon ?? "circle", hides: true) }
        } else if kind != .gap { TextRows(look: module.look, theme: theme) }
    }
}

// MARK: - Every setting

/// Built from the layout itself, so whatever the app can do has a row here.
struct AllTab: View {
    @Environment(Studio.self) private var studio
    @State private var find = ""

    var body: some View {
        let layout = studio.layout
        let entries = Config.entries(layout)
        let sections = entries.reduce(into: [String]()) { if $0.last != $1.section { $0.append($1.section) } }
        Section {
            TextField("find a setting", text: $find).autocorrectionDisabled().textInputAutocapitalization(.never)
            NavigationLink { ConfigText() } label: { Label("Edit it all as text", systemImage: "terminal") }
        } footer: { Text("\(entries.count) settings in your setup right now.") }
        if find.isEmpty {
            Section {
                ForEach(sections, id: \.self) { section in
                    NavigationLink(Config.title(section, layout)) { SectionRows(section: section).navigationTitle(Config.title(section, layout)) }
                }
            }
        } else {
            let words = find.lowercased().split(separator: " ")
            let hits = entries.filter { entry in
                let text = (Config.title(entry.section, layout) + " " + entry.name + " " + entry.path).lowercased()
                return words.allSatisfy { text.contains($0) }
            }
            Section(hits.isEmpty ? "nothing by that name" : hits.count > 60 ? "the first 60 of \(hits.count)" : "found") {
                ForEach(hits.prefix(60)) { entry in EntryRow(entry: entry, about: Config.title(entry.section, layout)) }
            }
        }
    }

    private struct SectionRows: View {
        let section: String
        @Environment(Studio.self) private var studio
        var body: some View {
            Form { ForEach(Config.entries(studio.layout).filter { $0.section == section }) { EntryRow(entry: $0) } }.scrollContentBackground(.hidden)
        }
    }
}

private struct EntryRow: View {
    let entry: Config.Entry
    var about = ""
    @Environment(Studio.self) private var studio

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            field
            if !about.isEmpty { Text(about).font(.system(size: 12)).foregroundStyle(.secondary) }
        }
    }
    @ViewBuilder private var field: some View {
        switch entry.value {
        case .color(let color):
            if entry.optional { OwnColorField(entry.name, Binding(get: { color }, set: { set(.color($0)) }), normal: RGBA(0x808080)) } else {
                ColorField(entry.name, Binding(get: { color ?? RGBA(0x808080) }, set: { set(.color($0)) }))
            }
        case .flag(let on): Toggle(entry.name, isOn: Binding(get: { on ?? false }, set: { set(.flag($0)) }))
        case .choice(let name, let all):
            Picker(entry.name, selection: Binding(get: { name ?? "" }, set: { set(.choice($0.isEmpty ? nil : $0, all)) })) {
                if entry.optional { Text("same as theme").tag("") }
                ForEach(all, id: \.self) { Text($0).tag($0) }
            }
        case .number(let number): Typed(name: entry.name, value: number.map(Config.short) ?? "", numbers: true) { text in
            if text.isEmpty, entry.optional { set(.number(nil)) } else if let new = Double(text.replacingOccurrences(of: ",", with: ".")) { set(.number(new)) }
        }
        case .text(let text): Typed(name: entry.name, value: text ?? "", numbers: false) { set(.text($0.isEmpty && entry.optional ? nil : $0)) }
        }
    }
    private func set(_ value: Config.Value) {
        if let new = try? Config.set(entry.path, Config.write(value), in: studio.layout) { studio.layout = new }
    }

    /// Keeps what is being typed until it is done, so "1." on the way to "1.5" survives.
    private struct Typed: View {
        let name: String
        let value: String
        let numbers: Bool
        let done: (String) -> Void
        @State private var text = ""
        @FocusState private var typing: Bool
        var body: some View {
            LabeledContent(name) {
                TextField("same", text: $text).multilineTextAlignment(.trailing).focused($typing)
                    .keyboardType(numbers ? .numbersAndPunctuation : .default).autocorrectionDisabled().textInputAutocapitalization(.never)
                    .onSubmit { done(text) }
                    .onChange(of: typing) { _, on in if !on, text != value { done(text) } }
                    .onChange(of: value, initial: true) { _, new in if !typing { text = new } }
            }
        }
    }
}

private struct ConfigText: View {
    @Environment(Studio.self) private var studio
    @State private var text = ""
    @State private var everything = false
    @State private var problems: [Config.Problem] = []
    @State private var result = ""

    var body: some View {
        VStack(spacing: 10) {
            Picker("show", selection: $everything) {
                Text("what I changed").tag(false)
                Text("everything").tag(true)
            }
            .pickerStyle(.segmented)
            TextEditor(text: $text)
                .font(.system(size: 13, design: .monospaced)).autocorrectionDisabled().textInputAutocapitalization(.never)
                .scrollContentBackground(.hidden).padding(8).background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16))
            if !problems.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) { ForEach(problems) { Text("line \($0.line): \($0.text)").font(.system(size: 13)).foregroundStyle(.red) } }.frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 96)
            }
            if !result.isEmpty { Text(result).font(.system(size: 14)).foregroundStyle(.secondary) }
            HStack(spacing: 10) {
                PasteButton(payloadType: String.self) { found in
                    let pasted = found.joined(separator: "\n")
                    Task { @MainActor in text = pasted }
                }
                .labelStyle(.iconOnly)
                ShareLink(item: text).labelStyle(.iconOnly).buttonStyle(.bordered)
                Button("Use this", action: use).buttonStyle(.borderedProminent).frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(16)
        .navigationTitle("config")
        .onChange(of: everything, initial: true) { fill() }
        .onAppear { studio.detent = .large }
    }
    private func fill() {
        text = Config.text(studio.layout, all: everything)
        (problems, result) = ([], "")
    }
    private func use() {
        let done = Config.apply(text, to: studio.layout)
        studio.layout = done.layout
        studio.land()
        problems = done.problems
        result = done.changed == 0 ? "nothing changed" : "changed \(done.changed) \(done.changed == 1 ? "setting" : "settings")"
    }
}
