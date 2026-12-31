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
            AutoRows(part: $layout.desk, only: ["flow"] + (layout.desk.flow == .canvas ? ["settles", "glide", "farthest", "closest"] : []))
            if layout.desk.flow != .canvas { AutoRows(part: $layout.motion, only: ["pages"]) }
        }
        TileRows(page: $layout.pages[studio.pageIndex])
        if layout.desk.flow == .canvas { Section("map") { AutoRows(part: $layout.desk, only: Self.map) } }
        Section("drawers, grid and floating video") { AutoRows(part: $layout.desk, except: ["flow", "settles", "glide", "farthest", "closest", "tidied"] + Self.map) }
    }
    private static let map = ["map", "mapStays", "mapSize", "mapX", "mapY", "mapFill", "mapWidgets", "mapView"]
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
            if page.tile.kind != .free { AutoRows(part: $page.tile, only: page.tile.kind.settings) }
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
            ChoiceField(label: "stick to", value: $widget.edge) { $0 == .none ? "no side" : "the " + $0.rawValue }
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
        Section("player") { AutoRows(part: $habits) }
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
    @State private var choosing = false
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
            case .scheme:
                Picker("colours", selection: $step.name) {
                    Text("the next ones").tag("")
                    ForEach(Schemes.all, id: \.name) { Text($0.name.replacingOccurrences(of: "-", with: " ")).tag($0.name) }
                }
            case .desktop:
                Picker("desktop", selection: $step.name) {
                    Text("a random one").tag("")
                    ForEach(Desktop.all) { Text($0.like).tag($0.id) }
                }
            case .moves:
                Picker("animations", selection: $step.name) {
                    Text("on or off").tag("")
                    ForEach(Clips.sets, id: \.name) { Text($0.name).tag($0.name) }
                }
            case .mood:
                Picker("look", selection: $step.name) {
                    Text(studio.layout.moods.isEmpty ? "make one under rules first" : "choose").tag("")
                    ForEach(studio.layout.moods) { Text($0.name).tag($0.name) }
                }
            case .menu:
                Picker("menu", selection: $step.name) {
                    Text(studio.layout.menus.isEmpty ? "make one under app first" : "choose").tag("")
                    ForEach(studio.layout.menus) { Text($0.name).tag($0.name) }
                }
            case .sound:
                Picker("sound", selection: $step.name) {
                    Text("choose").tag("")
                    ForEach(studio.layout.sounds.list.filter { !$0.name.isEmpty }) { Text($0.name).tag($0.name) }
                }
            case .set, .swap:
                // A link would take over the whole row, picker and all.
                Button("Choose the setting", systemImage: "magnifyingglass") { choosing = true }.buttonStyle(.borderless)
                    .sheet(isPresented: $choosing) {
                        NavigationStack {
                            SettingPicker { entry in
                                let now = Config.write(entry.value)
                                step.name = entry.path + " = " + now + (step.action == .swap ? " | " + other(entry) : "")
                            }
                        }
                    }
                TextField(step.action == .swap ? "theme.radius = 12 | 40" : "theme.radius = 12", text: $step.name, axis: .vertical)
                    .font(.system(size: 13, design: .monospaced)).autocorrectionDisabled().textInputAutocapitalization(.never)
            }
        }
    }
}

/// Something else the setting could be, to go back and forth with.
private func other(_ entry: Config.Entry) -> String {
    switch entry.value {
    case .flag(let on): on ?? false ? "off" : "on"
    case .choice(let name, let all): all.first { $0 != name } ?? "same"
    case .number(let number): Config.short(number == entry.range?.upperBound ? entry.range?.lowerBound ?? 0 : entry.range?.upperBound ?? 1)
    case .color: "#f2b59a"
    case .text: "\"\""
    }
}

func summary(_ steps: [Step]) -> String { steps.isEmpty ? "nothing yet" : steps.map(\.action.name).joined(separator: ", then ") }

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
        MoodRows()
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
                            if [.starts, .plays, .youtube, .soundcloud, .liked, .page].contains(own.wrappedValue.when) {
                                LabeledContent(own.wrappedValue.when == .page ? "only the page" : "only songs with") { TextField("any", text: own.about).multilineTextAlignment(.trailing) }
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
        let kind = module.wrappedValue.kind
        Section { AutoRows(part: module, only: ["kind"] + kind.settings + (kind == .gap ? [] : ["surface"])) } footer: {
            if [.clock, .date].contains(kind) { Text("Like HH:mm or EEEE d MMMM. Empty is the usual way.") } else if kind.settings.contains("format") { Text("{} is where it goes, like ♪ {}. Empty is the usual way.") }
        }
        if kind != .gap, kind != .progress {
            StepRows(steps: module.steps, title: kind == .button ? "what it does" : "when tapped")
            StepRows(steps: module.holdSteps, title: "when held")
        }
        if kind == .button { ButtonSections(look: module.button) } else if kind != .gap { TextRows(look: module.look) }
    }
}

// MARK: - Every setting

/// Built from the layout itself, so whatever the app can do has a row here.
struct AllTab: View {
    @Environment(Studio.self) private var studio
    var body: some View {
        @Bindable var studio = studio
        let layout = studio.layout
        // The launcher can send someone here for one setting.
        let find = studio.finding
        let entries = Config.entries(layout)
        let sections = entries.reduce(into: [String]()) { if $0.last != $1.section { $0.append($1.section) } }
        Section {
            TextField("find a setting", text: $studio.finding).autocorrectionDisabled().textInputAutocapitalization(.never)
            NavigationLink { ConfigText() } label: { Label("Edit it all as text", systemImage: "terminal") }
        } footer: { Text("\(entries.count) settings in your setup right now.") }
        if find.isEmpty {
            Section {
                ForEach(sections, id: \.self) { section in
                    NavigationLink(Config.title(section, layout)) { SectionRows(section: section).navigationTitle(Config.title(section, layout)) }
                }
            }
        } else {
            let hits = Config.find(find, in: layout)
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
            AutoField(entry: entry) { value in if let new = Config.set(entry, to: value, in: studio.layout) { studio.layout = new } }.modifier(Following(path: entry.path))
            if !about.isEmpty { Text(about).font(.system(size: 12)).foregroundStyle(.secondary) }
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
