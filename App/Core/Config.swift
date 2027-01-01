// Every setting as a line of text, like a config file, and loading what was saved.
import Foundation

private protocol Maybe {
    static var inner: Any.Type { get }
    var some: Any? { get }
}
extension Optional: Maybe {
    static var inner: Any.Type { Wrapped.self }
    var some: Any? { map { $0 as Any } }
}

enum Config {
    enum Value: Equatable {
        case color(RGBA?), number(Double?), flag(Bool?), text(String?), choice(String?, [String])
    }
    struct Entry: Identifiable, Equatable {
        let section: String
        let key: String
        let value: Value
        /// Whether it may be left to follow the theme.
        let optional: Bool
        /// What people call it, and how far it goes.
        var label = ""
        var range: ClosedRange<Double>?
        /// The choices in words, in the same order.
        var says: [String] = []
        var path: String { section.isEmpty ? key : section + "." + key }
        var id: String { path }
        /// "edgeGap" and "look.radius" as words.
        var name: String { label.isEmpty ? plainName : label }
        var plainName: String {
            key.replacingOccurrences(of: ".", with: " · ").replacingOccurrences(of: "([a-z])([A-Z0-9])", with: "$1 $2", options: .regularExpression).lowercased()
        }
    }
    struct Problem: Error, Equatable, Identifiable {
        let line: Int
        let text: String
        var id: Int { line }
    }

    // MARK: Reading

    /// Every setting there is, found by looking through the layout itself, so nothing can be forgotten here.
    static func entries(_ layout: Layout) -> [Entry] {
        var out: [Entry] = []
        walk(layout, [], cut: 0, &out)
        return out
    }
    /// The settings of one part, for its own page in the editor.
    static func parts(of any: Any) -> [Entry] {
        var out: [Entry] = []
        walk(any, [], cut: 0, single: true, &out)
        return out
    }
    private static func walk(_ any: Any, _ path: [String], cut: Int, optional: Bool = false, owner: String = "", single: Bool = false, _ out: inout [Entry]) {
        func leaf(_ value: Value, _ says: [String] = []) {
            let field = Labels.find(owner, path.last ?? "")
            out.append(Entry(section: path[..<cut].joined(separator: "."), key: path[cut...].joined(separator: "."), value: value, optional: optional, label: field?.label ?? "", range: field?.range, says: says))
        }
        if let maybe = any as? Maybe {
            if let some = maybe.some { return walk(some, path, cut: cut, optional: true, owner: owner, single: single, &out) }
            let type = type(of: maybe).inner, field = Labels.find(owner, path.last ?? "")
            func open(_ value: Value, _ says: [String] = []) {
                out.append(Entry(section: path[..<cut].joined(separator: "."), key: path[cut...].joined(separator: "."), value: value, optional: true, label: field?.label ?? "", range: field?.range, says: says))
            }
            if type == RGBA.self { open(.color(nil)) }
            else if type == Double.self || type == Int.self { open(.number(nil)) }
            else if type == String.self || type == UUID.self { open(.text(nil)) }
            else if type == Bool.self { open(.flag(nil)) }
            else if let choices = choices(type) { open(.choice(nil, choices.names), choices.says) }
            return
        }
        switch any {
        case let color as RGBA: return leaf(.color(color))
        case let number as Double: return leaf(.number(number))
        case let number as Int: return leaf(.number(Double(number)))
        case let flag as Bool: return leaf(.flag(flag))
        case let text as String: return leaf(.text(text))
        case let id as UUID: return leaf(.text(id.uuidString))
        case let all as [String: String]: return all.sorted { $0.key < $1.key }.forEach { walk($0.value, path + [$0.key], cut: cut, &out) }
        case let all as [String: ButtonLook]: return all.sorted { $0.key < $1.key }.forEach { walk($0.value, path + [$0.key], cut: cut, &out) }
        case let all as [String: TextLook]: return all.sorted { $0.key < $1.key }.forEach { walk($0.value, path + [$0.key], cut: cut, &out) }
        case let all as [String: Sort]: return all.sorted { $0.key < $1.key }.forEach { walk($0.value, path + [$0.key], cut: single ? cut : path.count + 1, &out) }
        case let all as [String: TabLook]: return all.sorted { $0.key < $1.key }.forEach { walk($0.value, path + [$0.key], cut: cut, &out) }
        default: break
        }
        if let choices = choices(type(of: any)) { return leaf(.choice(String(describing: any), choices.names), choices.says) }
        let mirror = Mirror(reflecting: any)
        if mirror.displayStyle == .collection {
            // Lists have pages of their own in the editor.
            if single { return }
            for (at, child) in mirror.children.enumerated() { walk(child.value, path + [String(at + 1)], cut: path.count + 1, &out) }
            return
        }
        let owner = String(describing: type(of: any))
        for child in mirror.children {
            guard var name = child.label, name != "id" else { continue }
            var value = child.value
            if let apart = value as? Inside { (name, value) = (String(name.dropFirst()), apart.inside) }
            walk(value, path + [name], cut: single ? 0 : path.isEmpty ? 1 : cut, owner: owner, single: single, &out)
        }
    }
    private static func choices(_ type: Any.Type) -> (names: [String], says: [String])? {
        func names<T: CaseIterable>(_ type: T.Type) -> (names: [String], says: [String]) {
            (type.allCases.map { String(describing: $0) }, type.allCases.map { ($0 as? any Worded)?.name ?? String(describing: $0) })
        }
        if let known = known[ObjectIdentifier(type)] { return known }
        let found = (type as? any CaseIterable.Type).map { names($0) }
        known[ObjectIdentifier(type)] = .some(found)
        return found
    }

    /// What a section is about, in words.
    static func title(_ section: String, _ layout: Layout) -> String {
        let parts = section.split(separator: ".").map(String.init)
        guard parts.count > 1, parts[0] == "pages", let page = Int(parts[1]), layout.pages.indices.contains(page - 1) else {
            let names = ["back": "background", "chrome": "app", "desk": "desktop", "motion": "animation", "habits": "player", "binds": "gesture", "rules": "rule", "links": "setting that follows", "moods": "look for a moment", "changes": "change", "steps": "step", "all": "every widget", "kinds": "every", "effects": "weather and screen", "palette": "colour scheme",
                         "animations": "my animation", "poses": "moment", "forWidgets": "of widgets", "forButtons": "of buttons", "forRows": "of songs in lists", "forText": "of text", "forMessages": "of messages", "forPlus": "of the plus", "forDots": "of the page dots",
                         "boot": "start-up screen", "lock": "lock screen", "popups": "pop-ups", "menus": "my menu", "items": "entry", "sounds": "sounds", "list": "sound", "swaps": "symbol swapped"]
            if parts.count > 1, parts[0] == "kinds" { return "every " + (WidgetKind(rawValue: parts[1])?.name ?? parts[1]) }
            return parts.map { names[$0] ?? $0 }.joined(separator: " ")
        }
        var title = layout.pages[page - 1].name
        if parts.count > 3, let at = Int(parts[3]), layout.pages[page - 1].widgets.indices.contains(at - 1) {
            title += " · " + layout.pages[page - 1].widgets[at - 1].kind.name
            if parts.count > 4 { title += " · " + parts[4...].filter { $0 != "options" }.joined(separator: " ") }
        }
        return title
    }

    /// The whole setup as text. `all` also lists what was never changed.
    static func text(_ layout: Layout, all: Bool = false) -> String {
        var lines: [String] = [], section = ""
        // Compared with a fresh one of the same kind, so only the user's own choices are left.
        let normal = all ? [:] : Dictionary(entries(plainCopy(of: layout)).map { ($0.path, $0.value) }) { $1 }
        for entry in entries(layout) {
            // A background of its own that is still plain has to be written too, or it would be gone. So does the first line of every list.
            let must = ["name", "kind"].contains(entry.key) && entry.section.hasPrefix("pages") || entry.key == "back.kind" || ["name", "when", "action"].contains(entry.key) && ["menus.", "sounds.list.", "symbols.swaps."].contains { entry.section.hasPrefix($0) }
            guard all || must || normal[entry.path] != entry.value else { continue }
            if entry.section != section {
                section = entry.section
                if !lines.isEmpty { lines.append("") }
                lines.append("[\(section)]  # \(title(section, layout))")
            }
            var line = "\(entry.key) = \(write(entry.value))"
            if case .choice(_, let names) = entry.value, all || names.count <= 8 { line += "  # " + names.joined(separator: " ") }
            lines.append(line)
        }
        return lines.joined(separator: "\n") + "\n"
    }
    private static func plainCopy(of layout: Layout) -> Layout {
        var plain = Layout()
        plain.binds = layout.binds.map { Bind(steps: $0.steps.map { _ in Step() }) }
        plain.rules = layout.rules.map { Rule(steps: $0.steps.map { _ in Step() }) }
        plain.links = layout.links.map { _ in Link() }
        plain.moods = layout.moods.map { Mood(changes: $0.changes.map { _ in Tweak() }) }
        plain.menus = layout.menus.map { OwnMenu(items: $0.items.map { MenuItem(steps: $0.steps.map { _ in Step() }) }) }
        plain.sounds.list = layout.sounds.list.map { _ in Sound() }
        plain.symbols.swaps = layout.symbols.swaps.map { _ in Rename() }
        if layout.boot.back != nil { plain.boot.back = Backdrop() }
        if layout.lock.back != nil { plain.lock.back = Backdrop() }
        plain.pages = layout.pages.map { page in
            var copy = Page()
            if page.back != nil { copy.back = Backdrop() }
            copy.widgets = page.widgets.map { widget in
                var fresh = Widget(kind: widget.kind)
                fresh.options.steps = widget.options.steps.map { _ in Step() }
                fresh.options.modules = widget.options.modules.map { Module(steps: $0.steps.map { _ in Step() }) }
                fresh.options.buttons = widget.options.buttons.mapValues { _ in ButtonLook() }
                fresh.options.texts = widget.options.texts.mapValues { _ in TextLook() }
                fresh.binds = widget.binds.map { Bind(steps: $0.steps.map { _ in Step() }) }
                return fresh
            }
            return copy
        }
        return plain
    }
    static func write(_ value: Value) -> String {
        switch value {
        case .color(let color): return color.map(hex) ?? "same"
        case .number(let number): return number.map(short) ?? "same"
        case .flag(let flag): return flag.map { $0 ? "on" : "off" } ?? "same"
        case .choice(let name, _): return name ?? "same"
        case .text(let text):
            guard let text else { return "same" }
            let data = try? JSONEncoder().encode([text])
            return data.map { String(String(decoding: $0, as: UTF8.self).dropFirst().dropLast()).replacingOccurrences(of: "\\/", with: "/") } ?? "\"\""
        }
    }
    static func short(_ number: Double) -> String {
        let round = (number * 1000).rounded() / 1000
        return round == round.rounded() && abs(round) < 1e9 ? String(Int(round)) : String(round)
    }
    static func hex(_ color: RGBA) -> String {
        func two(_ part: Double) -> String { String(format: "%02x", Int((min(1, max(0, part)) * 255).rounded())) }
        return "#" + two(color.r) + two(color.g) + two(color.b) + (color.a < 0.999 ? two(color.a) : "")
    }

    nonisolated(unsafe) private static var known: [ObjectIdentifier: (names: [String], says: [String])?] = [:]

    // MARK: Writing

    /// Reads a config on top of what is there. A few lines are enough: everything not mentioned stays as it is.
    static func apply(_ text: String, to layout: Layout) -> (layout: Layout, changed: Int, problems: [Problem]) {
        var problems: [Problem] = [], section = ""
        let before = Dictionary(entries(layout).map { ($0.path, $0) }) { $1 }
        var lines: [(at: Int, path: String, value: String)] = []
        for (at, raw) in text.components(separatedBy: .newlines).enumerated() {
            let line = uncommented(raw)
            guard !line.isEmpty else { continue }
            if line.hasPrefix("["), line.hasSuffix("]") {
                section = String(line.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
                continue
            }
            guard let equals = line.firstIndex(of: "=") else {
                problems.append(Problem(line: at + 1, text: "this needs a name, an = and a value"))
                continue
            }
            let key = line[..<equals].trimmingCharacters(in: .whitespaces), value = line[line.index(after: equals)...].trimmingCharacters(in: .whitespaces)
            let path = section.isEmpty ? key : section + "." + key
            if let old = before[path], write(old.value) == value { continue }
            lines.append((at + 1, path, value))
        }
        // All at once is quick. Only when something is wrong does it go line by line to find what.
        if let whole = try? set(lines.map { ($0.path, $0.value) }, in: layout, before) { return (whole, lines.count, problems) }
        var layout = layout, changed = 0
        for line in lines {
            do {
                layout = try set([(line.path, line.value)], in: layout, before)
                changed += 1
            } catch let problem as Problem { problems.append(Problem(line: line.at, text: problem.text)) } catch {}
        }
        return (layout, changed, problems.sorted { $0.line < $1.line })
    }
    /// Cuts off a comment, but not a colour or a # inside quotes.
    private static func uncommented(_ raw: String) -> String {
        var quoted = false, last: Character = " ", skip = false
        for index in raw.indices {
            let letter = raw[index]
            if skip { skip = false } else if letter == "\\", quoted { skip = true } else if letter == "\"" { quoted.toggle() }
            else if letter == "#", !quoted, last == " " || last == "\t" {
                let rest = raw[raw.index(after: index)...].prefix { !$0.isWhitespace }
                let color = [6, 8].contains(rest.count) && rest.allSatisfy(\.isHexDigit) && raw[..<index].trimmingCharacters(in: .whitespaces).hasSuffix("=")
                if !color { return raw[..<index].trimmingCharacters(in: .whitespaces) }
            }
            last = letter
        }
        return raw.trimmingCharacters(in: .whitespaces)
    }

    /// One setting of one part changed, or nil when it cannot be that.
    static func changed<Part: Codable>(_ part: Part, _ key: String, to value: Value) -> Part? {
        guard let data = try? JSONEncoder().encode(part), let tree = try? JSONSerialization.jsonObject(with: data) else { return nil }
        let json = plain(value)
        // Whole numbers do not take fractions.
        func decode(_ json: Any) -> Part? {
            put(json, at: key.split(separator: ".").map(String.init)[...], in: tree, under: "").flatMap { try? JSONSerialization.data(withJSONObject: $0) }.flatMap { try? JSONDecoder().decode(Part.self, from: $0) }
        }
        return decode(json) ?? { if case .number(let n?) = value { return decode(Int(min(10_000, max(-10_000, n)).rounded())) } else { return nil } }()
    }

    /// Many settings that are known to exist, changed at once. Only the parts they are in are taken apart, because this happens many
    /// times a second.
    static func dressed(_ layout: Layout, _ lines: [(path: String, value: Value)]) -> Layout {
        var out = layout, parts: [String: [(String, Value)]] = [:], order: [String] = []
        for line in lines {
            let keys = line.path.split(separator: ".").map(String.init)
            guard keys.count > 1 else { continue }
            let cut = keys[0] != "pages" ? 1 : keys.count > 4 && keys[2] == "widgets" ? 4 : 2, part = keys[..<cut].joined(separator: ".")
            if parts[part] == nil { order.append(part) }
            parts[part, default: []].append((keys[cut...].joined(separator: "."), line.value))
        }
        for part in order {
            let keys = part.split(separator: ".").map(String.init), lines = parts[part] ?? []
            func put<Part: Codable>(_ path: WritableKeyPath<Layout, Part>) { out[keyPath: path] = many(out[keyPath: path], lines) }
            switch keys[0] {
            case "palette": put(\.palette)
            case "theme": put(\.theme)
            case "all": put(\.all)
            case "effects": put(\.effects)
            case "back": put(\.back)
            case "touch": put(\.touch)
            case "chrome": put(\.chrome)
            case "desk": put(\.desk)
            case "motion": put(\.motion)
            case "symbols": put(\.symbols)
            case "boot": put(\.boot)
            case "lock": put(\.lock)
            case "launcher": put(\.launcher)
            case "popups": put(\.popups)
            case "sounds": put(\.sounds)
            case "habits": put(\.habits)
            case "pages":
                guard keys.count > 1, let page = Int(keys[1]).map({ $0 - 1 }), out.pages.indices.contains(page) else { continue }
                if keys.count == 4 {
                    guard let at = Int(keys[3]).map({ $0 - 1 }), out.pages[page].widgets.indices.contains(at) else { continue }
                    out.pages[page].widgets[at] = many(out.pages[page].widgets[at], lines)
                } else {
                    var bare = out.pages[page]
                    bare.widgets = []
                    bare = many(bare, lines)
                    bare.widgets = out.pages[page].widgets
                    out.pages[page] = bare
                }
            default: out = many(out, lines.map { (keys[0] + "." + $0.0, $0.1) })
            }
        }
        return out
    }
    private static func many<Part: Codable>(_ part: Part, _ lines: [(String, Value)]) -> Part {
        guard let data = try? JSONEncoder().encode(part), var tree = try? JSONSerialization.jsonObject(with: data) else { return part }
        for line in lines { tree = put(plain(line.1), at: line.0.split(separator: ".").map(String.init)[...], in: tree, under: "") ?? tree }
        if let data = try? JSONSerialization.data(withJSONObject: tree), let new = try? JSONDecoder().decode(Part.self, from: data) { return new }
        // One of them did not fit, like a fraction for a whole number, so they go one by one.
        return lines.reduce(part) { changed($0, $1.0, to: $1.1) ?? $0 }
    }
    private static func plain(_ value: Value) -> Any {
        switch value {
        case .color(let c): c.map { ["r": $0.r, "g": $0.g, "b": $0.b, "a": $0.a] as Any } ?? NSNull()
        case .number(let n): n.map { $0 as Any } ?? NSNull()
        case .flag(let f): f.map { $0 as Any } ?? NSNull()
        case .text(let t): t.map { $0 as Any } ?? NSNull()
        case .choice(let name, _): name.map { $0 as Any } ?? NSNull()
        }
    }

    /// For a setting that is known to exist, which saves looking for it.
    static func set(_ entry: Entry, to value: Value, in layout: Layout) -> Layout? { changed(layout, entry.path, to: value) }
    static func set(_ path: String, _ value: String, in layout: Layout) throws -> Layout {
        try set([(path, value)], in: layout, Dictionary(entries(layout).map { ($0.path, $0) }) { $1 })
    }
    private static func set(_ lines: [(path: String, value: String)], in layout: Layout, _ known: [String: Entry]) throws -> Layout {
        var whole: Any = Saved.plain(layout)
        let path = lines.last?.path ?? "", value = lines.last?.value ?? ""
        for line in lines {
            let keys = line.path.split(separator: ".").map(String.init)
            guard !keys.contains("id"), let json = read(line.value, known[line.path]?.value), let new = put(json, at: keys[...], in: whole, under: "") else {
                throw Problem(line: 0, text: "there is no setting called \(line.path)")
            }
            whole = new
        }
        guard let data = try? JSONSerialization.data(withJSONObject: whole), let result = try? JSONDecoder().decode(Layout.self, from: data) else {
            let name = path.split(separator: ".").last.map(String.init) ?? path
            if case .choice(_, let names) = known[path]?.value { throw Problem(line: 0, text: "\(name) can be: \(names.joined(separator: ", "))") }
            throw Problem(line: 0, text: known[path] == nil ? "there is no setting called \(path)" : "\(name) cannot be \(value)")
        }
        // The decoder skips names it does not know, so make sure they really arrived.
        let there = Set(entries(result).map(\.path))
        for line in lines where !there.contains(line.path) { throw Problem(line: 0, text: "there is no setting called \(line.path)") }
        return result
    }
    private static func read(_ raw: String, _ known: Value?) -> Any? {
        if raw == "same" { return NSNull() }
        if raw.hasPrefix("\"") {
            return ((try? JSONSerialization.jsonObject(with: Data("[\(raw)]".utf8))) as? [Any])?.first as? String ?? raw
        }
        if case .text = known { return raw }
        if raw.hasPrefix("#") {
            let digits = raw.dropFirst()
            guard [6, 8].contains(digits.count), let number = UInt64(digits, radix: 16) else { return raw }
            let color = digits.count == 6 ? RGBA(UInt32(number)) : RGBA(UInt32(number >> 8), Double(number & 255) / 255)
            return ["r": color.r, "g": color.g, "b": color.b, "a": color.a]
        }
        if ["on", "true", "yes"].contains(raw) { return true }
        if ["off", "false", "no"].contains(raw) { return false }
        // Past this nothing on a phone makes sense, and drawing it could take all the memory.
        if let number = Double(raw), number.isFinite { return min(10_000, max(-10_000, number)) }
        return raw
    }
    private static func put(_ value: Any, at keys: ArraySlice<String>, in node: Any, under name: String) -> Any? {
        guard let key = keys.first else { return value }
        let rest = keys.dropFirst()
        if var list = node as? [Any] {
            guard let at = Int(key), at >= 1, at <= list.count + 1, !rest.isEmpty else { return nil }
            // One past the end adds a new one.
            if at > list.count { guard let fresh = Saved.fresh(name) else { return nil }; list.append(fresh) }
            guard let new = put(value, at: rest, in: list[at - 1], under: key) else { return nil }
            list[at - 1] = new
            return list
        }
        guard var all = node as? [String: Any] else { return nil }
        if rest.isEmpty {
            if value is NSNull { all[key] = nil } else { all[key] = value }
            return all
        }
        guard let child = all[key] ?? Saved.fresh(["buttons", "texts", "kinds", "tabs"].contains(name) ? name : key), let new = put(value, at: rest, in: child, under: key) else { return nil }
        all[key] = new
        return all
    }
}

enum Saved {
    /// Fills in whatever an older version did not know about, so an update never throws a layout away.
    static func layout(from data: Data) -> Layout? {
        guard let found = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let whole = merge(plain(Layout()), heal(found, "") as? [String: Any] ?? [:]) as [String: Any]?,
              let data = try? JSONSerialization.data(withJSONObject: whole),
              var layout = try? JSONDecoder().decode(Layout.self, from: data) else { return nil }
        if layout.pages.isEmpty { layout.pages = [Page()] }
        return layout
    }
    /// A new one of whatever a list or dictionary by this name holds.
    fileprivate static func fresh(_ name: String) -> [String: Any]? {
        switch name {
        case "pages": plain(Page())
        case "widgets": plain(Widget(kind: .text))
        case "binds": plain(Bind())
        case "rules": plain(Rule())
        case "links": plain(Link())
        case "moods": plain(Mood())
        case "changes": plain(Tweak())
        case "steps": plain(Step())
        case "menus": plain(OwnMenu())
        case "items": plain(MenuItem())
        case "list": plain(Sound())
        case "swaps": plain(Rename())
        case "launcher", "lock", "popup", "ownMenu", "boot": plain(Play())
        case "modules": plain(Module())
        case "buttons": plain(ButtonLook())
        case "texts": plain(TextLook())
        case "back": plain(Backdrop())
        case "kinds": plain(Sort())
        case "tabs": plain(TabLook())
        case "pictures": plain(Shot())
        case "animations": plain(Clip())
        case "poses": plain(Pose())
        case "animate", "forWidgets", "forButtons", "forRows", "forText", "forMessages", "forPlus", "forDots": plain(Play())
        case "plusSteps", "holdSteps": plain(Step())
        default: nil
        }
    }
    /// Falling letters and the like used to be widgets of their own. Now the terminal does them.
    private static func terminal(from toy: [String: Any]) -> [String: Any] {
        var item = toy, options = toy["options"] as? [String: Any] ?? [:], new: [String: Any] = [:]
        for key in ["toyColor", "toyColor2", "toySize", "toySpeed", "toyText", "toyMusic"] { new[key] = options.removeValue(forKey: key) }
        let kind = options.removeValue(forKey: "toy") as? String ?? "letters"
        new["starts"] = kind == "letters" ? "matrix" : kind
        new["toyAscii"] = false
        options["terminal"] = new
        (item["kind"], item["options"]) = ("terminal", options)
        return item
    }
    private static func heal(_ node: Any, _ name: String) -> Any {
        if let list = node as? [Any] {
            guard let fresh = fresh(name) else { return list }
            return list.compactMap { item -> Any? in
                guard var item = item as? [String: Any] else { return nil }
                if name == "widgets", item["kind"] as? String == "toy" { item = terminal(from: item) }
                if name == "widgets" { guard let kind = item["kind"] as? String, WidgetKind(rawValue: kind) != nil else { return nil } }
                // The first version gave a button one action.
                if name == "widgets", var options = item["options"] as? [String: Any], let action = options["action"], options["steps"] == nil {
                    options["steps"] = [["action": action, "page": options["page"] ?? 0]]
                    item["options"] = options
                }
                return merge(fresh, heal(item, "") as? [String: Any] ?? item)
            }
        }
        guard let all = node as? [String: Any] else { return node }
        return all.reduce(into: [String: Any]()) { out, pair in
            var value = heal(pair.value, pair.key)
            if ["buttons", "texts", "kinds", "tabs"].contains(name), let fresh = fresh(name), let own = value as? [String: Any] { value = merge(fresh, own) }
            // Inside "buttons" this is the previous-song button.
            else if pair.key == "back", let own = value as? [String: Any] { value = merge(plain(Backdrop()), own) }
            out[pair.key] = value
        }
    }
    fileprivate static func plain(_ value: some Encodable) -> [String: Any] {
        guard let data = try? JSONEncoder().encode(value) else { return [:] }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }
    private static func merge(_ base: [String: Any], _ over: [String: Any]) -> [String: Any] {
        base.merging(over) { old, new in
            if let old = old as? [String: Any], let new = new as? [String: Any] { return merge(old, new) }
            return new
        }
    }
}
