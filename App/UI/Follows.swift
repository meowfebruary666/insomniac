import SwiftUI

// Settings that follow something, and looks for a moment.

/// The setting a link or a change is about, as it is without anything moving it.
@MainActor private func entry(_ path: String, _ studio: Studio) -> Config.Entry? {
    let path = path.trimmingCharacters(in: .whitespaces)
    return path.isEmpty ? nil : Config.entries(studio.layout).first { $0.path == path }
}

/// Which setting. Tapping it opens the list of them all.
private struct SettingButton: View {
    let path: String
    let chosen: (Config.Entry) -> Void
    @Environment(Studio.self) private var studio
    @State private var choosing = false
    var body: some View {
        let now = entry(path, studio)
        Button { choosing = true } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(now?.name ?? "Choose the setting")
                    if let now { Text(Config.title(now.section, studio.layout)).font(.system(size: 12)).foregroundStyle(.secondary) } else if !path.isEmpty { Text("\(path) is gone").font(.system(size: 12)).foregroundStyle(.secondary) }
                }
                Spacer()
                Image(systemName: "magnifyingglass").foregroundStyle(.tint)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $choosing) { NavigationStack { SettingPicker { if Plan.canFollow($0.path) { chosen($0) } } } }
    }
}

/// Holding a row lets that setting follow something. One that does has a small wave.
struct Following: ViewModifier {
    let path: String?
    @Environment(Studio.self) private var studio
    @State private var open: UUID?
    func body(content: Content) -> some View {
        if let path, Plan.canFollow(path) {
            let link = studio.layout.links.first { $0.setting == path }
            content
                .overlay(alignment: .topLeading) { if link != nil { Image(systemName: "waveform.path").font(.system(size: 10, weight: .bold)).foregroundStyle(.tint).offset(x: -13, y: 4).accessibilityLabel("follows something") } }
                .contextMenu {
                    Button(link == nil ? "Let this follow something" : "What it follows", systemImage: "waveform.path") {
                        if let link { open = link.id } else if let entry = entry(path, studio) {
                            let new = Ideas.link(for: entry, accent: studio.layout.theme.accent)
                            studio.layout.links.append(new)
                            open = new.id
                        }
                    }
                }
                .sheet(isPresented: Binding(get: { open != nil }, set: { if !$0 { open = nil } })) { if let open { NavigationStack { LinkForm(id: open) } } }
        } else { content }
    }
}

struct LinkForm: View {
    let id: UUID
    @Environment(Studio.self) private var studio
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        if let link = studio.layout.links.first(where: { $0.id == id }) {
            let own = Binding<Link>(get: { studio.layout.links.first { $0.id == id } ?? link }, set: { new in
                if let at = studio.layout.links.firstIndex(where: { $0.id == id }) { studio.layout.links[at] = new }
            })
            let target = entry(link.setting, studio)
            Form {
                Section("this setting") {
                    SettingButton(path: link.setting) { entry in
                        var new = Ideas.link(for: entry, accent: studio.layout.theme.accent)
                        (new.id, new.follows, new.seconds, new.calm) = (link.id, link.follows, link.seconds, link.calm)
                        own.wrappedValue = new
                    }
                }
                Section("follows") {
                    AutoRows(part: own, only: ["follows"] + (link.follows == .sway ? ["seconds"] : []) + ends(target))
                }
                Section("how it gets there") { AutoRows(part: own, only: ["calm", "low", "high", "bend", "steps"] + (ends(target).contains("among") ? [] : ["among"]) + ["on"]) }
                Section { Button("Let it stay as it is", systemImage: "trash", role: .destructive) { dismiss(); studio.layout.links.removeAll { $0.id == id } } }
            }
            .plainForm("follow something")
        } else { Text("This setting stays as it is.") }
    }
    /// What there is to say about where it goes, which depends on the sort of setting.
    private func ends(_ target: Config.Entry?) -> [String] {
        switch target?.value {
        case .number: ["from", "to"]
        case .color: ["color", "color2"]
        case .choice, .text: ["among"]
        default: []
        }
    }
}

struct LinkRows: View {
    @Environment(Studio.self) private var studio
    var body: some View {
        @Bindable var studio = studio
        Section {
            ForEach(studio.layout.links) { link in
                NavigationLink { LinkForm(id: link.id) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry(link.setting, studio)?.name ?? "choose a setting")
                        Text("follows " + link.follows.name).font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    .opacity(link.on ? 1 : 0.5)
                }
            }
            .onDelete { studio.layout.links.remove(atOffsets: $0) }
            Button("Let a setting follow something", systemImage: "waveform.path") { studio.layout.links.append(Link()) }
            Menu {
                ForEach(Array(Ideas.links.enumerated()), id: \.element.name) { at, idea in Button(idea.name) { Ideas.add(at, to: &studio.layout) } }
            } label: { Label("Ideas", systemImage: "lightbulb") }
        } header: { Text("settings that follow something") } footer: {
            Text("Any setting can move by itself: with the song, the time, your finger and more. Apps on an iPhone cannot hear the music, so how loud it is and the bass are made up. Hold a row under everything to start from there.")
        }
    }
}

struct MoodRows: View {
    @Environment(Studio.self) private var studio
    var body: some View {
        @Bindable var studio = studio
        Section {
            ForEach(studio.layout.moods) { mood in
                NavigationLink { MoodForm(id: mood.id) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(mood.name)
                        Text((mood.not ? "not while " : "while ") + mood.when.name + ", \(mood.changes.count) different").font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    .opacity(mood.on ? 1 : 0.5)
                }
            }
            .onDelete { studio.layout.moods.remove(atOffsets: $0) }
            Button("New look for a moment", systemImage: "plus") { studio.layout.moods.append(Mood()) }
            Menu { ForEach(Ideas.moods) { idea in Button(idea.name) { studio.layout.moods.append(fresh(idea)) } } } label: { Label("Ideas", systemImage: "lightbulb") }
        } header: { Text("looks for a moment") } footer: { Text("While something is so, any settings can be different. Afterwards everything goes back by itself.") }
    }
    private func fresh(_ idea: Mood) -> Mood {
        var new = idea
        new.id = UUID()
        new.changes = idea.changes.map { Tweak(setting: $0.setting, becomes: $0.becomes) }
        return new
    }
}

private struct MoodForm: View {
    let id: UUID
    @Environment(Studio.self) private var studio
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        if let mood = studio.layout.moods.first(where: { $0.id == id }) {
            let own = Binding<Mood>(get: { studio.layout.moods.first { $0.id == id } ?? mood }, set: { new in
                if let at = studio.layout.moods.firstIndex(where: { $0.id == id }) { studio.layout.moods[at] = new }
            })
            Form {
                Section {
                    AutoRows(part: own, only: ["name", "when"] + about(mood.when) + ["not", "seconds", "on"])
                    if mood.when == .page {
                        Picker("page", selection: own.about) {
                            if !studio.layout.pages.contains(where: { $0.name == mood.about }) { Text("which page…").tag(mood.about) }
                            ForEach(studio.layout.pages) { Text($0.name).tag($0.name) }
                        }
                    }
                } footer: { if mood.when == .called { Text("Give a button, gesture or rule “switch a look for a moment” and choose this one.") } }
                Section {
                    Button("Show insomniac how it looks", systemImage: "wand.and.stars") { dismiss(); withAnimation(studio.animation) { studio.show(mood: id) } }
                    ForEach(mood.changes) { change in
                        NavigationLink { TweakForm(mood: own, id: change.id).plainForm("what is different") } label: {
                            LabeledContent(entry(change.setting, studio)?.name ?? "choose a setting") { Text(change.becomes).lineLimit(1) }
                        }
                    }
                    .onDelete { own.wrappedValue.changes.remove(atOffsets: $0) }
                    Button("Or choose a setting", systemImage: "plus") { own.wrappedValue.changes.append(Tweak()) }
                } header: { Text("what is different then") } footer: { Text("Change anything you like in the editor, and it only counts for this moment.") }
                Section { Button("Remove it", systemImage: "trash", role: .destructive) { dismiss(); studio.layout.moods.removeAll { $0.id == id } } }
            }
            .plainForm(mood.name)
        } else { Text("This look is gone.") }
    }
    private func about(_ when: While) -> [String] {
        switch when {
        case .hours: ["from", "until"]
        case .song: ["about"]
        case .narrow, .battery: ["below"]
        default: []
        }
    }
}
private struct TweakForm: View {
    @Binding var mood: Mood
    let id: UUID
    @Environment(Studio.self) private var studio
    var body: some View {
        if let at = mood.changes.firstIndex(where: { $0.id == id }) {
            let change = mood.changes[at]
            Form {
                SettingButton(path: change.setting) { (mood.changes[at].setting, mood.changes[at].becomes) = ($0.path, Config.write($0.value)) }
                if let now = entry(change.setting, studio) {
                    AutoField(entry: Config.Entry(section: now.section, key: now.key, value: Plan.read(now.value, change.becomes) ?? now.value, optional: now.optional, label: "becomes", range: now.range, says: now.says)) {
                        mood.changes[at].becomes = Config.write($0)
                    }
                }
            }
        }
    }
}

/// While the app is being shown how a moment looks.
struct ShowingBar: View {
    @Environment(Studio.self) private var studio
    var body: some View {
        if let mood = studio.layout.moods.first(where: { $0.id == studio.showing }) {
            VStack(spacing: 8) {
                Text("Change anything. It only counts for “\(mood.name)”.").font(.system(size: 14)).multilineTextAlignment(.center)
                HStack {
                    Button("Never mind") { withAnimation(studio.animation) { studio.stopShowing(keep: false) } }.buttonStyle(.bordered)
                    Button("That is how it looks") { withAnimation(studio.animation) { studio.stopShowing(keep: true) } }.buttonStyle(.borderedProminent)
                }
            }
            .frame(maxWidth: .infinity).padding(12).background(.thinMaterial)
        }
    }
}
