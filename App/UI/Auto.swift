import SwiftUI

// Rows built from the settings themselves, so whatever a part of the app can do can be changed.

/// One setting, with whatever suits it: a slider, a switch, a list or a colour.
struct AutoField: View {
    let entry: Config.Entry
    let set: (Config.Value) -> Void

    private var key: String { entry.path.split(separator: ".").last.map(String.init) ?? entry.path }
    /// What nothing chosen means.
    private var nothing: String { key == "list" ? "what the library bar picks" : "as usual" }

    var body: some View {
        switch entry.value {
        case .color(let color):
            if entry.optional { OwnColorField(entry.name, Binding(get: { color }, set: { set(.color($0)) })) } else {
                ColorField(entry.name, Binding(get: { color ?? RGBA(0x808080) }, set: { set(.color($0)) }))
            }
        case .flag(let on):
            if entry.optional {
                Picker(entry.name, selection: Binding(get: { on }, set: { set(.flag($0)) })) {
                    Text(nothing).tag(Bool?.none)
                    Text("yes").tag(Bool?.some(true))
                    Text("no").tag(Bool?.some(false))
                }
            } else { Toggle(entry.name, isOn: Binding(get: { on ?? false }, set: { set(.flag($0)) })) }
        case .choice(let name, let all):
            Picker(entry.name, selection: Binding(get: { name ?? "" }, set: { set(.choice($0.isEmpty ? nil : $0, all)) })) {
                if entry.optional { Text(nothing).tag("") }
                ForEach(Array(all.enumerated()), id: \.element) { at, one in Text(entry.says.indices.contains(at) ? entry.says[at] : one).tag(one) }
            }
        case .number(let number): NumberField(entry: entry, key: key, value: number, set: set)
        case .text(let text): words(text)
        }
    }
    @ViewBuilder private func words(_ text: String?) -> some View {
        let own = Binding<String?>(get: { text }, set: { set(.text($0)) })
        if ["font", "titleFont", "bodyFont", "editorFont"].contains(key) {
            if entry.optional { FontField(entry.name, own) } else { FontField(entry.name, Binding(get: { text ?? "system" }, set: { set(.text($0)) })) }
        } else if key == "symbol" { SymbolField(value: own, normal: "circle.dashed") } else if ["art", "facts", "gaugeText", "myWords", "greeting"].contains(key) {
            VStack(alignment: .leading, spacing: 6) {
                Text(entry.name)
                Typed(name: entry.name, value: text ?? "", many: true) { set(.text($0)) }
            }
        } else {
            LabeledContent(entry.name) { Typed(name: entry.name, value: text ?? "") { set(.text($0.isEmpty && entry.optional ? nil : $0)) } }
        }
    }
}

/// Keeps what is being typed until it is done, so "1." on the way to "1.5" survives.
struct Typed: View {
    let name: String
    let value: String
    var numbers = false
    var many = false
    let done: (String) -> Void
    @State private var text = ""
    @FocusState private var typing: Bool
    var body: some View {
        Group {
            if many {
                TextField(name, text: $text, axis: .vertical).lineLimit(3...12).font(.system(size: 13, design: .monospaced))
            } else { TextField("as usual", text: $text).multilineTextAlignment(.trailing) }
        }
        .focused($typing).keyboardType(numbers ? .numbersAndPunctuation : .default).autocorrectionDisabled().textInputAutocapitalization(.never)
        .accessibilityLabel(name)
        .onSubmit { finish() }
        .onChange(of: typing) { _, on in if !on { finish() } }
        .onChange(of: value, initial: true) { _, new in if !typing { text = new } }
        .onDisappear { finish() }
    }
    private func finish() { if text != value { done(text) } }
}

/// A slider with its number, which can also be typed. The number may go further than the slider.
private struct NumberField: View {
    let entry: Config.Entry
    let key: String
    let value: Double?
    let set: (Config.Value) -> Void

    /// Where the slider stands while nothing is chosen.
    private var usual: Double { ["size", "solid", "bright", "contrast", "colorful"].contains(key) ? 1 : ["outerWidth", "innerWidth", "borderWidth"].contains(key) ? 1.5 : 0 }
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(entry.name)
                Spacer(minLength: 8)
                Typed(name: entry.name, value: value.map(Config.short) ?? "", numbers: true) { text in
                    if text.isEmpty, entry.optional { set(.number(nil)) } else if let new = Double(text.replacingOccurrences(of: ",", with: ".")), new.isFinite { set(.number(new)) }
                }
                .foregroundStyle(.secondary).monospacedDigit().frame(width: 84)
                if entry.optional, value != nil {
                    Button("Reset \(entry.name)", systemImage: "arrow.uturn.backward.circle.fill") { set(.number(nil)) }.labelStyle(.iconOnly).buttonStyle(.borderless).foregroundStyle(.secondary)
                }
            }
            if let range = entry.range {
                let now = value ?? min(range.upperBound, max(range.lowerBound, usual))
                let wide = min(range.lowerBound, now)...max(range.upperBound, now), span = range.upperBound - range.lowerBound
                let step = span <= 3 ? 0.01 : span <= 12 ? 0.05 : span <= 40 ? 0.5 : 1
                // Rounded here, because a slider with steps refuses numbers between them.
                Slider(value: Binding(get: { now }, set: { set(.number(($0 / step).rounded() * step)) }), in: wide).accessibilityLabel(entry.name)
            }
        }
    }
}

/// The settings of one part. Parts within it open on a page of their own.
struct AutoRows<Part: Codable>: View {
    @Binding var part: Part
    /// Only these, in this order.
    var only: [String]?
    var except: [String] = []
    var under = ""
    /// Where this part is in the whole setup, like "theme.", so its settings can follow something.
    var place: String?

    @Environment(Studio.self) private var studio
    private struct Row: Identifiable {
        let id: String
        var entry: Config.Entry?
    }
    private var rows: [Row] {
        var out: [Row] = []
        for entry in Config.parts(of: part) where entry.path.hasPrefix(under) {
            let rest = entry.path.dropFirst(under.count), first = String(rest.prefix { $0 != "." })
            if first.count == rest.count { out.append(Row(id: first, entry: entry)) } else if out.last?.id != first { out.append(Row(id: first)) }
        }
        out.removeAll { except.contains($0.id) }
        if let only { out = only.compactMap { key in out.first { $0.id == key } } }
        return out
    }
    var body: some View {
        ForEach(rows) { row in
            if let entry = row.entry {
                AutoField(entry: entry) { value in if let new = Config.changed(part, entry.path, to: value) { part = new } }.modifier(Following(path: place.map { $0 + entry.path }))
            } else {
                NavigationLink(Groups.name(row.id)) {
                    Form {
                        if row.id == "trim" { AutoSections(part: $part, groups: Groups.trim, under: under + "trim.", place: place) } else { AutoRows(part: $part, under: under + row.id + ".", place: place) }
                    }
                    .plainForm(Groups.name(row.id))
                }
            }
        }
        .listRowBackground(studio.layout.chrome.editorRow.map { AnyView($0.color) })
    }
}

/// The same with headings, and whatever has none under "more".
struct AutoSections<Part: Codable>: View {
    @Binding var part: Part
    let groups: [Groups.Group]
    var except: [String] = []
    var under = ""
    var place: String?
    var body: some View {
        ForEach(groups, id: \.title) { group in Section(group.title) { AutoRows(part: $part, only: group.keys, under: under, place: place) } }
        let known = Set(groups.flatMap(\.keys)).union(except)
        let rest = Config.parts(of: part).map(\.path).filter { $0.hasPrefix(under) }.map { String($0.dropFirst(under.count).prefix { $0 != "." }) }.filter { !known.contains($0) }
        if !rest.isEmpty { Section("more") { AutoRows(part: $part, except: Array(known), under: under, place: place) } }
    }
}

extension View {
    /// A page of the editor.
    func plainForm(_ title: String) -> some View { scrollContentBackground(.hidden).navigationTitle(title).navigationBarTitleDisplayMode(.inline) }
}

// MARK: - Everything at once

/// What is said for every widget, or for every widget of one sort.
struct SortRows: View {
    @Binding var sort: Sort
    let kind: WidgetKind?
    var place: String?
    var body: some View {
        Section {
            NavigationLink("its frame and colours") { Form { LookSections(look: $sort.look, place: place.map { $0 + "look." }) }.plainForm("frame and colours") }
            NavigationLink("its text") { Form { TextRows(look: $sort.text) }.plainForm("text") }
            NavigationLink("its buttons") { Form { ButtonSections(look: $sort.button) }.plainForm("buttons") }
            if kind?.hasBar ?? true { NavigationLink("its progress bars") { Form { AutoSections(part: $sort.bar, groups: Groups.bar) }.plainForm("progress bars") } }
            if sort != Sort() { Button("Back to normal", systemImage: "arrow.uturn.backward") { sort = Sort() } }
        } footer: { Text("A widget's own settings still win. Then comes its sort, then every widget, then the theme.") }
    }
}
struct LookSections: View {
    @Binding var look: Look
    var place: String?
    var body: some View {
        AutoSections(part: $look, groups: Groups.look, place: place)
        Section("animations") { PlaysLink(plays: $look.animate) }
    }
}
struct ButtonSections: View {
    @Binding var look: ButtonLook
    var except: [String] = []
    var body: some View {
        AutoSections(part: $look, groups: Groups.button.map { group in (group.title, group.keys.filter { !except.contains($0) }) }, except: except)
        Section("animations") { PlaysLink(plays: $look.animate) }
    }
}

// MARK: - Colours

struct SchemeRows: View {
    @Environment(Studio.self) private var studio
    @State private var find = ""
    @State private var own = ""
    @State private var wrong = false
    var body: some View {
        @Bindable var studio = studio
        Section {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 10) {
                ForEach(Palette.slots, id: \.name) { slot in
                    VStack(spacing: 2) {
                        ColorPicker(slot.name, selection: Binding(get: { studio.layout.palette[keyPath: slot.path].color }, set: { studio.layout.change(slot.path, to: RGBA($0)) }), supportsOpacity: false).labelsHidden()
                        Text(slot.name).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7).accessibilityHidden(true)
                    }
                }
            }
        } header: { Text(studio.layout.palette.name) } footer: { Text("Change one and it changes everywhere it is used.") }
        Section {
            Button("Take the colours from the song's cover", systemImage: "opticaldisc") { if let cover = studio.coverColor { withAnimation(studio.animation) { studio.layout.wear(Palette(from: cover, how: studio.layout.palette)) } } }
                .disabled(studio.coverColor == nil)
            TextField("paste 16 colours, like 1e1e2e 181825 …", text: $own, axis: .vertical).font(.system(size: 13, design: .monospaced)).autocorrectionDisabled().textInputAutocapitalization(.never)
            if !own.isEmpty {
                Button("Use these") {
                    if let new = Palette(name: "my colours", text: own) { withAnimation(studio.animation) { studio.layout.wear(new) }; (own, wrong) = ("", false) } else { wrong = true }
                }
            }
        } footer: { Text(wrong ? "That has to be exactly 16 colours of six letters and numbers each." : "Any base16 scheme from the internet works.") }
        Section { AutoRows(part: $studio.layout.palette, only: Groups.maker, place: "palette.") } header: { Text("how colours are made out of a cover") }
        Section("ready-made") {
            TextField("find a scheme", text: $find).autocorrectionDisabled().textInputAutocapitalization(.never)
            ForEach(Schemes.all.filter { find.isEmpty || $0.name.localizedCaseInsensitiveContains(find) }, id: \.name) { scheme in
                Button { withAnimation(studio.animation) { studio.layout.wear(scheme) } } label: {
                    HStack {
                        Text(scheme.name.replacingOccurrences(of: "-", with: " "))
                        Spacer()
                        HStack(spacing: 0) { ForEach([0, 2, 5, 8, 9, 11, 13, 14], id: \.self) { n in Rectangle().fill(scheme.colors[n].color).frame(width: 14, height: 22) } }.clipShape(.rect(cornerRadius: 6)).accessibilityHidden(true)
                        Image(systemName: "checkmark").foregroundStyle(.tint).opacity(studio.layout.palette.name == scheme.name ? 1 : 0)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain).accessibilityAddTraits(studio.layout.palette.name == scheme.name ? .isSelected : [])
            }
        }
    }
}

// MARK: - Animations

struct PlaysLink: View {
    var title = "animations"
    @Binding var plays: [Play]
    var body: some View {
        NavigationLink { Form { PlayRows(plays: $plays) }.plainForm(title) } label: {
            LabeledContent(title) { Text(plays.isEmpty ? "as usual" : plays.map(\.play).joined(separator: ", ")).lineLimit(1) }
        }
    }
}

struct PlayRows: View {
    @Binding var plays: [Play]
    @Environment(Studio.self) private var studio
    var body: some View {
        Section {
            ForEach(plays) { play in
                NavigationLink {
                    let own = Binding<Play>(get: { plays.first { $0.id == play.id } ?? play }, set: { new in if let at = plays.firstIndex(where: { $0.id == play.id }) { plays[at] = new } })
                    Form {
                        Section { ClipPreview(clip: Clips.find(own.wrappedValue.play, own: studio.layout.animations), play: own.wrappedValue) }
                        Section {
                            Picker("animation", selection: own.play) {
                                if !studio.layout.animations.isEmpty { Section("mine") { ForEach(studio.layout.animations) { Text($0.name).tag($0.name) } } }
                                ForEach(Clips.sorts, id: \.0) { sort in
                                    Section(sort.1) { ForEach(Clips.all.filter { $0.sort == sort.0 }) { Text($0.clip.name).tag($0.clip.name) } }
                                }
                            }
                            .pickerStyle(.navigationLink)
                            AutoRows(part: own, except: ["play"])
                        } footer: { Text("Make your own under animations, in the main tabs.") }
                    }
                    .plainForm(play.play)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(play.play)
                        Text(play.when.name).font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                }
            }
            .onDelete { plays.remove(atOffsets: $0) }
            Button("Add an animation", systemImage: "plus") { plays.append(Play(when: Cue.allCases.first { cue in !plays.contains { $0.when == cue } } ?? .shows)) }
        } footer: { Text("Swipe a row left to remove it.") }
    }
}

/// Plays it over and over, with a breath in between.
struct ClipPreview: View {
    let clip: Clip?
    var play: Play?
    /// Holds still at one moment, while that moment is being changed.
    var held: Pose?
    @Environment(Studio.self) private var studio
    /// Another page can lie on top of this one, and then nobody sees it move.
    @State private var covered = false
    var body: some View {
        TimelineView(.animation(paused: held != nil || covered)) { context in
            RoundedRectangle(cornerRadius: 18).fill(.tint).frame(width: 84, height: 84)
                .overlay { Image(systemName: "music.note").font(.system(size: 32, weight: .semibold)).foregroundStyle(.background) }
                .modifier(Posed(pose: held ?? pose(context.date), anchor: clip?.origin.point ?? .center, dyes: true))
        }
        .background {
            // Where it ends up, so a moment that cannot be seen still has a place.
            if held != nil { RoundedRectangle(cornerRadius: 18).strokeBorder(.secondary, style: StrokeStyle(lineWidth: 1.5, dash: [5, 5])).frame(width: 84, height: 84) }
        }
        .frame(maxWidth: .infinity).frame(height: 170).clipped().accessibilityHidden(true)
        .onAppear { covered = false }.onDisappear { covered = true }
    }
    private func pose(_ date: Date) -> Pose {
        guard let clip else { return Pose() }
        var play = play ?? Play(times: 1)
        play.delay = 0
        let speed = studio.layout.motion.speed, time = date.timeIntervalSinceReferenceDate
        guard let length = play.ends(clip, speed: speed) else { return play.pose(clip, after: time.truncatingRemainder(dividingBy: 3600), speed: speed) ?? Pose() }
        return play.pose(clip, after: time.truncatingRemainder(dividingBy: length + 0.8), speed: speed) ?? Pose()
    }
}

struct MovesTab: View {
    @Binding var layout: Layout
    @Environment(Studio.self) private var studio
    var body: some View {
        Section {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                ForEach(Clips.sets, id: \.name) { set in
                    Button { _ = layout.motion.wear(set.name) } label: {
                        VStack(spacing: 6) {
                            Image(systemName: set.icon).font(.system(size: 20)).frame(height: 24)
                            Text(set.name).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 12).background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 14)).contentShape(.rect)
                    }
                    .buttonStyle(Press())
                }
            }
            .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
        } header: { Text("start from") } footer: { Text("Your own animations and those of single widgets stay.") }
        Section("what moves") {
            PlaysLink(title: "every widget", plays: $layout.motion.forWidgets)
            PlaysLink(title: "every button", plays: $layout.motion.forButtons)
            PlaysLink(title: "songs in lists", plays: $layout.motion.forRows)
            PlaysLink(title: "every text", plays: $layout.motion.forText)
            PlaysLink(title: "messages", plays: $layout.motion.forMessages)
            PlaysLink(title: "the plus", plays: $layout.motion.forPlus)
            PlaysLink(title: "page dots", plays: $layout.motion.forDots)
        }
        Section {
            ForEach(layout.animations) { clip in
                NavigationLink(clip.name) { ClipEditor(id: clip.id).plainForm("my animation") }
            }
            .onDelete { layout.animations.remove(atOffsets: $0) }
            Button("Make a new one", systemImage: "plus") { add(Clip(poses: [Pose(at: 0, y: 40, show: 0), Pose(at: 60, y: -8), Pose(at: 100)])) }
            Menu {
                ForEach(Clips.sorts, id: \.0) { sort in
                    Section(sort.1) { ForEach(Clips.all.filter { $0.sort == sort.0 }) { ready in Button(ready.clip.name) { add(ready.clip) } } }
                }
            } label: { Label("Start from a ready-made one", systemImage: "doc.on.doc") }
        } header: { Text("my animations") } footer: { Text("Swipe one left to remove it.") }
        LinkRows()
        Section("how everything moves") { AutoRows(part: $layout.motion, except: layout.motion.curve == .own ? [] : ["bezier"], place: "motion.") }
    }
    private func add(_ clip: Clip) {
        var new = clip
        new.id = UUID()
        new.name = layout.free(clip: clip.name == "my animation" ? clip.name : "my " + clip.name)
        for at in new.poses.indices { new.poses[at].id = UUID() }
        layout.animations.append(new)
    }
}

private struct ClipEditor: View {
    let id: UUID
    @Environment(Studio.self) private var studio
    var body: some View {
        @Bindable var studio = studio
        if let at = studio.layout.animations.firstIndex(where: { $0.id == id }) {
            let clip = studio.layout.animations[at]
            let own = Binding<Clip>(get: { studio.layout.animations.first { $0.id == id } ?? clip }, set: { new in
                guard let at = studio.layout.animations.firstIndex(where: { $0.id == id }) else { return }
                let old = studio.layout.animations[at].name
                var new = new
                if new.name != old {
                    new.name = studio.layout.free(clip: new.name)
                    studio.layout = studio.layout.renamed(clip: old, to: new.name)
                }
                studio.layout.animations[at] = new
            })
            Form {
                Section { ClipPreview(clip: clip) }
                Section { AutoRows(part: own, except: clip.ease == .own ? [] : ["curve"]) }
                Section {
                    ForEach(clip.poses.sorted { $0.at < $1.at }) { pose in
                        NavigationLink {
                            let mine = Binding<Pose>(get: { own.wrappedValue.poses.first { $0.id == pose.id } ?? pose }, set: { new in
                                var changed = own.wrappedValue
                                if let at = changed.poses.firstIndex(where: { $0.id == pose.id }) { changed.poses[at] = new }
                                own.wrappedValue = changed
                            })
                            Form {
                                Section { ClipPreview(clip: clip, held: mine.wrappedValue) }
                                Section { AutoRows(part: mine) }
                            }
                            .plainForm("moment")
                        } label: { LabeledContent("at \(Config.short(pose.at))%") { Text(said(pose)).lineLimit(1) } }
                    }
                    .onDelete { offsets in
                        let sorted = clip.poses.sorted { $0.at < $1.at }, gone = Set(offsets.map { sorted[$0].id })
                        var changed = clip
                        changed.poses.removeAll { gone.contains($0.id) }
                        own.wrappedValue = changed
                    }
                    Button("Add a moment", systemImage: "plus") {
                        var changed = clip
                        let last = clip.poses.map(\.at).max() ?? 0
                        changed.poses.append(Pose(at: last < 100 ? 100 : 50))
                        own.wrappedValue = changed
                    }
                } header: { Text("moments") } footer: { Text("Everything between two moments is filled in. A moment you leave alone looks the way the thing always looks.") }
            }
        } else { Text("This animation is gone.") }
    }
    private func said(_ pose: Pose) -> String {
        var parts: [String] = []
        if pose.x != 0 || pose.y != 0 { parts.append("moved") }
        if pose.size != 1 || pose.wide != 1 || pose.tall != 1 { parts.append("resized") }
        if pose.turn != 0 || pose.tiltX != 0 || pose.tiltY != 0 { parts.append("turned") }
        if pose.show != 1 { parts.append("faded") }
        if pose.blur != 0 || pose.hue != 0 || pose.bright != 0 { parts.append("coloured") }
        return parts.isEmpty ? "as it is" : parts.joined(separator: ", ")
    }
}

// MARK: - Finding one setting

/// Every setting by name. Used for the list of them all, and for buttons that change one.
struct SettingPicker: View {
    let done: (Config.Entry) -> Void
    @Environment(Studio.self) private var studio
    @Environment(\.dismiss) private var dismiss
    @State private var find = ""
    var body: some View {
        let hits = Config.find(find, in: studio.layout)
        Form {
            Section {
                TextField("find a setting", text: $find).autocorrectionDisabled().textInputAutocapitalization(.never)
                ForEach(hits.prefix(80)) { entry in
                    Button {
                        done(entry)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.name)
                            Text(Config.title(entry.section, studio.layout)).font(.system(size: 12)).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .plainForm("choose a setting")
    }
}
extension Config {
    static func find(_ text: String, in layout: Layout) -> [Entry] {
        let words = text.lowercased().split(separator: " "), all = entries(layout)
        guard !words.isEmpty else { return all }
        return all.filter { entry in
            let about = (title(entry.section, layout) + " " + entry.name + " " + entry.path).lowercased()
            return words.allSatisfy { about.contains($0) }
        }
    }
}
