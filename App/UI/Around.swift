import SwiftUI
import UniformTypeIdentifiers

// The parts of the editor for what lies on top of the pages. They are in the app tab, the symbols in the theme tab.

struct AroundRows: View {
    @Binding var layout: Layout
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music

    var body: some View {
        Section {
            NavigationLink { Form { BootRows(boot: $layout.boot, plays: $layout.motion.boot) }.plainForm("start-up screen") } label: { LabeledContent { Text(layout.boot.show.name) } label: { Label("start-up screen", systemImage: "power") } }
            NavigationLink { Form { LockRows(lock: $layout.lock, plays: $layout.motion.lock) }.plainForm("lock screen") } label: { Label("lock screen and screensaver", systemImage: "lock") }
            NavigationLink { Form { launcher }.plainForm("launcher") } label: { Label("launcher", systemImage: "text.magnifyingglass") }
            NavigationLink { Form { popups }.plainForm("pop-ups") } label: { Label("pop-ups", systemImage: "bell") }
            NavigationLink { Form { MenuRows(menus: $layout.menus, plays: $layout.motion.ownMenu) }.plainForm("my menus") } label: { LabeledContent { Text(layout.menus.isEmpty ? "" : String(layout.menus.count)) } label: { Label("menus of my own", systemImage: "circle.grid.2x2") } }
            NavigationLink { Form { SoundRows(sounds: $layout.sounds) }.plainForm("sounds") } label: { LabeledContent { Text(layout.sounds.list.isEmpty ? "none" : String(layout.sounds.list.count)) } label: { Label("sounds", systemImage: "speaker.wave.2") } }
        } header: { Text("around the pages") } footer: { Text("What a desktop has around its windows. Buttons, gestures and rules can open all of them.") }
    }
    @ViewBuilder private var launcher: some View {
        Section { Button("Open it", systemImage: "text.magnifyingglass") { studio.arranging = false; studio.run([Step(action: .launcher)], music) } } footer: { Text("One box that finds songs, pages, colours, settings and things to do. A setting with its new value works too, like theme.radius = 4. Give a gesture or button \"find anything\" to open it.") }
        AutoSections(part: $layout.launcher, groups: Groups.launcher, place: "launcher.")
        Section { PlaysLink(plays: $layout.motion.launcher) }
    }
    @ViewBuilder private var popups: some View {
        AutoSections(part: $layout.popups, groups: Groups.popups, place: "popups.")
        Section { PlaysLink(plays: $layout.motion.popup) } footer: { Text("In these words {song}, {artist}, {page}, {colours}, {time} and more are filled in for you.") }
    }
}

/// A background that something only has when it is asked for.
private struct OwnBackRows: View {
    @Binding var back: Backdrop?
    let place: String
    var body: some View {
        Section { Toggle("its own background", isOn: Binding(get: { back != nil }, set: { back = $0 ? Backdrop() : nil })) }
        if let now = back {
            let own = $back.or(now)
            if now.kind == .file { Section { FileField(file: own.file) } }
            ForEach(Groups.back(now.kind), id: \.title) { group in Section(group.title) { AutoRows(part: own, only: group.keys, place: place) } }
        }
    }
}
private struct PagePicker: View {
    @Binding var name: String
    @Environment(Studio.self) private var studio
    var body: some View {
        Picker("the page", selection: $name) {
            if studio.layout.page(called: name) == nil { Text("choose").tag(name) }
            ForEach(studio.layout.pages) { Text($0.name).tag($0.name) }
        }
    }
}

private struct BootRows: View {
    @Binding var boot: Boot
    @Binding var plays: [Play]
    @Environment(Studio.self) private var studio
    var body: some View {
        Section {
            AutoRows(part: $boot, only: ["show"])
            if boot.show != .none {
                AutoRows(part: $boot, only: ["seconds", "fades", "skips"] + (boot.show == .bar ? ["name"] : boot.show == .logo ? ["art"] : []))
                if boot.show == .page { PagePicker(name: $boot.page) }
                if [.log, .typed].contains(boot.show) { Typed(name: "its lines", value: boot.text, many: true) { boot.text = $0 } }
                Button("Show it now", systemImage: "play") { studio.arranging = false; studio.boot() }
            }
        } footer: { Text("Shown while the app opens, like the lines of a Linux computer. {ios}, {memory}, {liked} and {colours} are filled in for you.") }
        if ![.none, .page, .scene].contains(boot.show) {
            Section("place and look") { AutoRows(part: $boot, only: ["x", "y", "width", "align", "look", "surface"] + (boot.show == .bar ? ["barLook"] : [])) }
        }
        if boot.show != .none {
            Section { PlaysLink(plays: $plays) }
            OwnBackRows(back: $boot.back, place: "boot.back.")
        }
    }
}

private struct LockRows: View {
    @Binding var lock: Lock
    @Binding var plays: [Play]
    @Environment(Studio.self) private var studio
    var body: some View {
        Section { Button("Lock now", systemImage: "lock") { studio.arranging = false; studio.lock() } } footer: { Text("It is there to look good and keeps nobody out: holding two fingers on the screen always opens it.") }
        Section("when") { AutoRows(part: $lock, only: ["after", "playing", "opens"]) }
        Section("how it opens") { AutoRows(part: $lock, only: ["with"] + (lock.with == .word ? ["word", "wrong"] : []) + ["hint"]) }
        Section {
            AutoRows(part: $lock, only: ["show"])
            if lock.show == .page { PagePicker(name: $lock.page) }
            AutoRows(part: $lock, only: ([.page, .nothing].contains(lock.show) ? [] : ["big", "small", "song"]) + (lock.show == .bounce ? ["bounce"] : [.clock, .cover].contains(lock.show) ? ["x", "y"] : []) + ["dim", "blur"], place: "lock.")
        } header: { Text("what it shows") } footer: { Text("{time}, {date}, {battery}, {song} and more are filled in for you.") }
        Section("looks") { AutoRows(part: $lock, only: ["bigLook", "smallLook", "songLook", "hintLook", "surface", "field"]) }
        Section { PlaysLink(plays: $plays) }
        OwnBackRows(back: $lock.back, place: "lock.back.")
    }
}

private struct MenuRows: View {
    @Binding var menus: [OwnMenu]
    @Binding var plays: [Play]
    var body: some View {
        Section {
            ForEach(menus) { menu in
                NavigationLink { Form { OneMenu(menu: Binding(get: { menus.first { $0.id == menu.id } ?? menu }, set: { new in if let at = menus.firstIndex(where: { $0.id == menu.id }) { menus[at] = new } })) }.plainForm(menu.name) } label: {
                    LabeledContent(menu.name) { Text("\(menu.items.count)") }
                }
            }
            .onDelete { menus.remove(atOffsets: $0) }
            Button("Make a new one", systemImage: "plus") {
                menus.append(OwnMenu(name: menus.isEmpty ? "my menu" : "my menu \(menus.count + 1)", items: [MenuItem(name: "play", steps: [Step(action: .play)]), MenuItem(name: "next", steps: [Step(action: .next)]), MenuItem(name: "like", steps: [Step(action: .like)])]))
            }
        } footer: { Text("A power menu, a wheel of songs, anything. A button, gesture or rule opens it with \"open a menu of mine\". Swipe one left to remove it.") }
        Section { PlaysLink(plays: $plays) }
    }
}
private struct OneMenu: View {
    @Binding var menu: OwnMenu
    @Environment(Studio.self) private var studio
    var body: some View {
        Section { Button("Open it", systemImage: "eye") { studio.arranging = false; studio.menu = menu.id } }
        Section {
            ForEach(menu.items) { item in
                NavigationLink {
                    let own = Binding<MenuItem>(get: { menu.items.first { $0.id == item.id } ?? item }, set: { new in if let at = menu.items.firstIndex(where: { $0.id == item.id }) { menu.items[at] = new } })
                    Form {
                        Section { AutoRows(part: own) }
                        StepRows(steps: own.steps, title: "it does")
                    }
                    .plainForm(item.name)
                } label: {
                    HStack(spacing: 12) {
                        Glyph(name: item.symbol ?? item.steps.first?.action.icon ?? "circle", size: 16).frame(width: 26)
                        VStack(alignment: .leading, spacing: 2) { Text(item.name); Text(summary(item.steps)).font(.system(size: 13)).foregroundStyle(.secondary) }
                    }
                }
            }
            .onDelete { menu.items.remove(atOffsets: $0) }
            .onMove { menu.items.move(fromOffsets: $0, toOffset: $1) }
            Button("Add an entry", systemImage: "plus") { menu.items.append(MenuItem()) }
        } header: { Text("what is in it") } footer: { Text("Hold one to move it, swipe it left to remove it.") }
        AutoSections(part: $menu, groups: Groups.menu(menu.shape), except: ["columns", "reach", "turned", "middle"])
    }
}

private struct SoundRows: View {
    @Binding var sounds: Sounds
    var body: some View {
        Section { AutoRows(part: $sounds) }
        Section("start from") {
            ForEach(Sounds.sets, id: \.name) { set in Button(set.name) { sounds.list = set.list.map { var new = $0; new.id = UUID(); return new } } }
        }
        Section {
            ForEach(sounds.list) { sound in
                NavigationLink { Form { OneSound(sound: Binding(get: { sounds.list.first { $0.id == sound.id } ?? sound }, set: { new in if let at = sounds.list.firstIndex(where: { $0.id == sound.id }) { sounds.list[at] = new } }), all: sounds.loud) }.plainForm("sound") } label: {
                    LabeledContent(sound.when.name) { Text(sound.tone.name) }
                }
            }
            .onDelete { sounds.list.remove(atOffsets: $0) }
            Button("Add a sound", systemImage: "plus") { sounds.list.append(Sound()) }
        } header: { Text("my sounds") } footer: { Text("Swipe one left to remove it.") }
    }
}
private struct OneSound: View {
    @Binding var sound: Sound
    let all: Double
    @State private var importing = false
    @Environment(Music.self) private var music
    var body: some View {
        Section {
            AutoRows(part: $sound, only: ["on", "when"] + (sound.when == .asked ? ["name"] : []) + ["tone"])
            if sound.tone == .file {
                Button(sound.soundFile.isEmpty ? "Choose a sound file" : "Choose another file", systemImage: "folder") { importing = true }
                    .fileImporter(isPresented: $importing, allowedContentTypes: [.audio]) { result in
                        guard case .success(let url) = result else { return }
                        let open = url.startAccessingSecurityScopedResource()
                        defer { if open { url.stopAccessingSecurityScopedResource() } }
                        if let name = try? Files.keep(url) { sound.soundFile = name } else { music.say(.badFile) }
                    }
            }
            AutoRows(part: $sound, only: ["pitch", "loud", "varies"] + (sound.tone == .file ? [] : ["long"]))
            Button("Hear it", systemImage: "play") { Speaker.play(sound) }
        }
    }
}

struct SymbolRows: View {
    @Binding var symbols: Symbols
    var body: some View {
        Section {
            NavigationLink("symbols on every button") {
                Form {
                    Section { AutoRows(part: $symbols, place: "symbols.") }
                    Section {
                        ForEach($symbols.swaps) { $swap in
                            HStack {
                                TextField("play", text: $swap.name)
                                Image(systemName: "arrow.right").foregroundStyle(.secondary).accessibilityLabel("becomes")
                                TextField("🐈", text: $swap.to).multilineTextAlignment(.trailing)
                            }
                            .autocorrectionDisabled().textInputAutocapitalization(.never)
                        }
                        .onDelete { symbols.swaps.remove(atOffsets: $0) }
                        Button("Swap a symbol", systemImage: "plus") { symbols.swaps.append(Rename()) }
                    } header: { Text("swapped") } footer: { Text("The name of any SF Symbol on the left. On the right another one, or any letter or emoji.") }
                }
                .plainForm("symbols")
            }
        }
    }
}
