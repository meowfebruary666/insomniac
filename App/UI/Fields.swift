import SwiftUI
import UniformTypeIdentifiers

struct ColorField: View {
    let label: String
    @Binding var value: RGBA
    init(_ label: String, _ value: Binding<RGBA>) { (self.label, _value) = (label, value) }
    var body: some View {
        ColorPicker(label, selection: Binding(get: { value.color }, set: { value = RGBA($0) }), supportsOpacity: true)
    }
}

/// A colour that follows the theme until the user picks one.
struct OwnColorField: View {
    let label: String
    @Binding var value: RGBA?
    let normal: RGBA
    init(_ label: String, _ value: Binding<RGBA?>, normal: RGBA) { (self.label, _value, self.normal) = (label, value, normal) }
    var body: some View {
        HStack {
            ColorPicker(label, selection: Binding(get: { (value ?? normal).color }, set: { value = RGBA($0) }), supportsOpacity: true)
            if value != nil {
                Button("Reset \(label)", systemImage: "arrow.uturn.backward.circle.fill") { value = nil }
                    .labelStyle(.iconOnly).buttonStyle(.borderless).foregroundStyle(.secondary)
            }
        }
    }
}

struct SliderField: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step = 1.0
    /// Multiplies what is shown, so 0.5 can read as 50.
    var shown = 1.0
    var unit = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(label)
                Spacer()
                Text("\(Int((value * shown).rounded()))\(unit)").foregroundStyle(.secondary).monospacedDigit()
            }
            Slider(value: $value, in: range, step: step).accessibilityLabel(label)
        }
    }
}

struct ChoiceField<Value: Hashable & Identifiable & CaseIterable>: View where Value.AllCases: RandomAccessCollection {
    let label: String
    @Binding var value: Value
    let name: (Value) -> String
    var body: some View {
        Picker(label, selection: $value) { ForEach(Value.allCases) { Text(name($0)).tag($0) } }
    }
}

/// The same, with "follow the theme" on top.
struct OwnChoiceField<Value: Hashable & Identifiable & CaseIterable>: View where Value.AllCases: RandomAccessCollection {
    let label: String
    @Binding var value: Value?
    let name: (Value) -> String
    var body: some View {
        Picker(label, selection: $value) {
            Text("same as theme").tag(Value?.none)
            ForEach(Value.allCases) { Text(name($0)).tag(Value?.some($0)) }
        }
    }
}

struct FontField: View {
    let label: String
    @Binding var value: String?
    /// Whether nothing chosen is allowed.
    var optional = true
    init(_ label: String, _ value: Binding<String?>) { (self.label, _value) = (label, value) }
    init(_ label: String, _ value: Binding<String>) {
        (self.label, optional) = (label, false)
        _value = Binding(get: { value.wrappedValue }, set: { value.wrappedValue = $0 ?? "system" })
    }
    var body: some View {
        NavigationLink {
            FontList(value: $value, optional: optional).navigationTitle(label)
        } label: {
            LabeledContent(label) { Text(value.map(Fonts.label) ?? "same as theme").font(value.map { Fonts.make($0, 16, 0) } ?? .body) }
        }
    }
}

private struct FontList: View {
    @Binding var value: String?
    let optional: Bool
    @State private var find = ""
    @State private var importing = false
    @Environment(Music.self) private var music

    var body: some View {
        List {
            if optional { row(nil, "same as theme") }
            Button("Use my own font file", systemImage: "square.and.arrow.down") { importing = true }
            if let value, value.hasPrefix("file:") { row(value, Fonts.label(value)) }
            ForEach((Fonts.designs + Fonts.families).filter { find.isEmpty || $0.localizedCaseInsensitiveContains(find) }, id: \.self) { row($0, $0) }
        }
        .scrollContentBackground(.hidden)
        .searchable(text: $find, prompt: "find a font")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.font]) { result in
            guard case .success(let url) = result else { return }
            let open = url.startAccessingSecurityScopedResource()
            defer { if open { url.stopAccessingSecurityScopedResource() } }
            guard let name = try? Files.keep(url), Files.family(ofFont: name) != nil else { return music.say("that font could not be read") }
            value = "file:\(name)"
        }
    }
    private func row(_ name: String?, _ label: String) -> some View {
        Button { value = name } label: {
            HStack {
                Text(label).font(name.map { Fonts.make($0, 18, 0) } ?? .body)
                Spacer()
                if value == name { Image(systemName: "checkmark").foregroundStyle(.tint) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// Any SF Symbol, or any text or emoji.
struct SymbolField: View {
    @Binding var value: String?
    let normal: String
    private static let ideas = """
    play.fill pause.fill forward.fill backward.fill forward.end.fill backward.end.fill shuffle repeat repeat.1 heart heart.fill star star.fill \
    bolt.fill flame.fill moon.fill moon.stars.fill sun.max.fill cloud.fill snowflake drop.fill leaf.fill pawprint.fill cat.fill dog.fill bird.fill fish.fill \
    music.note music.quarternote.3 music.mic headphones guitars.fill pianokeys opticaldisc.fill hifispeaker.fill radio.fill waveform magnifyingglass \
    clock.arrow.circlepath list.bullet square.grid.2x2.fill plus paintbrush.fill wand.and.stars sparkles crown.fill gamecontroller.fill circle.fill \
    triangle.fill square.fill diamond.fill hexagon.fill arrow.right arrow.left chevron.right chevron.left house.fill person.fill eye.fill hand.thumbsup.fill gift.fill
    """.split(separator: " ").map(String.init)

    var body: some View {
        NavigationLink {
            Form {
                Section {
                    TextField("emoji, text or symbol name", text: Binding(get: { value ?? "" }, set: { value = $0.isEmpty ? nil : $0 }))
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                    if value != nil { Button("Back to normal") { value = nil } }
                } footer: { Text("Type any emoji or word, or the name of any SF Symbol.") }
                Section {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 48))], spacing: 8) {
                        ForEach(Self.ideas, id: \.self) { name in
                            Button { value = name } label: {
                                Image(systemName: name).font(.system(size: 20)).frame(width: 46, height: 46)
                                    .background(.tint.opacity(value == name ? 0.35 : 0), in: .rect(cornerRadius: 12))
                            }
                            .buttonStyle(.plain).accessibilityLabel(name)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle("symbol")
        } label: {
            LabeledContent("symbol") { Glyph(name: value ?? normal, size: 18) }
        }
    }
}
