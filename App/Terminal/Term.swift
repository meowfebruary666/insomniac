import MediaPlayer
import SwiftUI
import WebKit

/// The terminal as a widget. The page inside stays the same one wherever the widget goes.
struct TerminalWidget: View {
    let widget: Widget
    @Environment(Studio.self) private var studio
    @Environment(Music.self) private var music
    var body: some View {
        TermView(id: widget.id, look: Term.look(widget, studio.seen), plays: music.playing, studio: studio, music: music)
            .accessibilityLabel("Terminal")
    }
}

private struct TermView: UIViewRepresentable {
    let id: UUID
    let look: String
    let plays: Bool
    let studio: Studio
    let music: Music
    func makeUIView(context: Context) -> UIView {
        let place = UIView()
        place.clipsToBounds = true
        return place
    }
    func updateUIView(_ place: UIView, context: Context) {
        let term = Term.of(id, studio, music)
        if term.web.superview !== place {
            term.web.frame = place.bounds
            term.web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            place.addSubview(term.web)
        }
        term.wear(look)
        term.plays = plays
    }
}

/// One terminal: a page drawn by the same code as in the computer app, with insomniac's own words and the Unix tools behind it.
@MainActor
final class Term: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    private static var all: [UUID: Term] = [:]
    static func of(_ id: UUID, _ studio: Studio, _ music: Music) -> Term {
        if let known = all[id] { return known }
        let new = Term(id, studio, music)
        all[id] = new
        return new
    }
    /// Lets go of terminals that are nowhere any more.
    static func keep(_ ids: Set<UUID>) {
        for (id, term) in all where !ids.contains(id) {
            term.shell.stop()
            term.web.configuration.userContentController.removeAllScriptMessageHandlers()
            term.web.removeFromSuperview()
            all[id] = nil
        }
    }
    /// For the build server, which has no fingers.
    static func type(_ text: String) { all.values.first?.order(text) }
    static func said() async -> String { await all.values.first?.read() ?? "" }

    let web: WKWebView
    private let id: UUID
    private let studio: Studio
    private let music: Music
    private let shell: Shell
    private var ready = false
    private var opened = false
    private var worn = ""
    private var face = ""
    /// So that a tool that writes a lot waits until it can be seen.
    private let room = DispatchSemaphore(value: 48)
    var plays = false { didSet { if plays != oldValue { call("plays(\(plays))") } } }

    /// Without the bar iPhones put over the keyboard. The terminal has its own.
    private final class Page: WKWebView { override var inputAccessoryView: UIView? { nil } }

    private init(_ id: UUID, _ studio: Studio, _ music: Music) {
        (self.id, self.studio, self.music, shell) = (id, studio, music, Shell(id))
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        web = Page(frame: CGRect(x: 0, y: 0, width: 320, height: 320), configuration: config)
        super.init()
        config.userContentController.add(Weak(self), name: "term")
        web.navigationDelegate = self
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.isScrollEnabled = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.loadHTMLString(Self.page, baseURL: nil)
        shell.wrote = { [weak self] data in
            guard let self else { return }
            _ = room.wait(timeout: .now() + 3)
            let text = data.base64EncodedString()
            DispatchQueue.main.async { self.call("terminals.say(1, { data: '\(text)' })") }
        }
        shell.ended = { [weak self] status in
            DispatchQueue.main.async {
                guard let self else { return }
                self.call("terminals.say(1, { done: \(status), where: \(Self.json(self.shell.place)) })")
            }
        }
        for name in [UIResponder.keyboardWillChangeFrameNotification, UIResponder.keyboardWillHideNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(keyboard), name: name, object: nil)
        }
    }

    // MARK: The page

    private nonisolated static func file(_ name: String, _ end: String) -> Data { Bundle.main.url(forResource: name, withExtension: end).flatMap { try? Data(contentsOf: $0) } ?? Data() }
    /// Everything in one piece, so the page needs nothing from anywhere.
    private static let page: String = {
        func text(_ name: String, _ end: String) -> String { String(decoding: file(name, end), as: UTF8.self).replacingOccurrences(of: "</script", with: "<\\/script") }
        let cyrillic = "unicode-range: U+301, U+400-45F, U+490-491, U+4B0-4B1, U+2116;"
        let latin = "unicode-range: U+20-7E, U+A0-FF, U+131, U+152-153, U+2013-2014, U+2018-201A, U+201C-201E, U+2022, U+2026, U+20AC, U+2122, U+2191, U+2193, U+2212;"
        var style = text("xterm", "css")
        for (name, range) in [("extra", "unicode-range: U+100-1FBFF;"), ("latin", latin), ("cyrillic", cyrillic)] {
            for (end, weight) in [("", "100 550"), ("-bold", "551 900")] {
                style += "@font-face { font-family: Iosevka; font-weight: \(weight); src: url(data:font/woff2;base64,\(file("iosevka-\(name)\(end)", "woff2").base64EncodedString())) format('woff2'); \(range) }\n"
            }
        }
        // The styles go in last, because looking for the marks in half a megabyte of font takes a while.
        return String(decoding: file("phone", "html"), as: UTF8.self)
            .replacingOccurrences(of: "/*TERMINAL*/", with: text("terminal", "js")).replacingOccurrences(of: "/*TOYS*/", with: text("toys", "js"))
            .replacingOccurrences(of: "/*XTERM*/", with: text("xterm", "js")).replacingOccurrences(of: "/*STYLE*/", with: style)
    }()
    private static func json(_ value: Any?) -> String {
        guard let value, let data = try? JSONSerialization.data(withJSONObject: value, options: .fragmentsAllowed) else { return "null" }
        return String(decoding: data, as: UTF8.self)
    }
    private func call(_ script: String) { if ready { web.evaluateJavaScript(script) } }
    func wear(_ look: String) {
        guard look != worn else { return }
        worn = look
        dress()
    }
    private func dress() {
        guard ready, !worn.isEmpty else { return }
        // The user's own font file is given to the page as it is.
        let font = studio.layout.widgets.first { $0.id == id }?.options.terminal.font ?? ""
        if font.hasPrefix("file:"), font != face, let data = try? Data(contentsOf: Files.url(String(font.dropFirst(5)))) {
            face = font
            call("document.head.append(Object.assign(document.createElement('style'), { textContent: \"@font-face { font-family: Own; src: url(data:font/ttf;base64,\(data.base64EncodedString())) }\" }))")
        }
        call("wear(\(Self.json(worn)))")
    }
    /// Only the page itself is ever shown.
    func webView(_ view: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.request.url?.absoluteString == "about:blank" ? .allow : .cancel)
    }
    func webViewWebContentProcessDidTerminate(_ view: WKWebView) {
        // iPhones close pages when memory runs out. A new one starts over.
        (ready, opened) = (false, false)
        shell.stop()
        view.loadHTMLString(Self.page, baseURL: nil)
    }

    private final class Weak: NSObject, WKScriptMessageHandler {
        weak var term: Term?
        init(_ term: Term) { self.term = term }
        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) { term?.userContentController(controller, didReceive: message) }
    }
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let all = message.body as? [String: Any] else { return }
        func numbers(_ name: String) -> [Int] { (all[name] as? [NSNumber] ?? []).map { min(1000, max(1, $0.intValue)) } }
        if all["ready"] != nil {
            ready = true
            dress()
            call("plays(\(plays))")
        } else if let number = all["ask"] as? Int, let what = all["what"] as? String {
            let with = all["with"] as? [String: Any] ?? [:]
            Task { call("terminals.answer(1, \(number), \(Self.json(await answer(what, with))))") }
        } else if all["open"] != nil {
            if !opened { shell.open(in: studio.layout.widgets.first { $0.id == id }?.options.terminal.folder ?? "") }
            opened = true
            call("terminals.say(1, { own: true, where: \(Self.json(shell.place)) })")
        } else if let line = all["run"] as? String {
            let size = numbers("size")
            shell.run(line, columns: size.first ?? 80, rows: size.last ?? 24)
        } else if let text = all["typed"] as? String { shell.type(text) }
        else if all["drawn"] != nil { room.signal() }
        else if all["stop"] != nil { shell.stop() }
        else if all["end"] != nil { shell.end() }
        else if let text = all["copy"] as? String { if !text.isEmpty { UIPasteboard.general.string = text } }
        else if all["paste"] != nil { if let text = UIPasteboard.general.string { call("terminals.press(1, \(Self.json(text)))") } }
        // Only the computer app takes orders from what a program writes.
        else if let check = all["check"] as? Int { call("terminals.answer(1, \(check), false)") }
        else if let wrong = all["wrong"] as? String { print("terminal: \(wrong)") }
    }

    /// Enter is a key of its own, because pasted text never runs by itself.
    func order(_ line: String) { call("terminals.press(1, \(Self.json(line))); terminals.press(1, '\\r')") }
    private func read() async -> String { (try? await web.evaluateJavaScript("terminals.text(1)")) as? String ?? "" }

    // MARK: The keyboard

    @objc private func keyboard(_ note: Notification) {
        func typing(_ view: UIView) -> Bool { view.isFirstResponder || view.subviews.contains(where: typing) }
        let top = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect)?.minY ?? .infinity
        let mine = studio.lift?.id == id ? studio.lift?.by ?? 0 : 0
        guard note.name != UIResponder.keyboardWillHideNotification, typing(web), web.window != nil, studio.layout.widgets.first(where: { $0.id == id })?.options.terminal.alone == false else {
            if studio.lift?.id == id { withAnimation(.smooth(duration: 0.25)) { studio.lift = nil } }
            return
        }
        // Moves up as far as it has to, or can.
        let place = web.convert(web.bounds, to: nil).offsetBy(dx: 0, dy: mine), by = min(max(0, place.maxY - top + 8), max(0, place.minY - 60))
        withAnimation(.smooth(duration: 0.25)) { studio.lift = by > 0 ? (id, by) : nil }
    }

    // MARK: Answers

    private func json(_ track: Track) -> [String: Any] {
        ["id": track.id, "title": track.title, "artist": track.artist, "by": track.by ?? "", "time": track.duration, "from": track.source.rawValue, "preview": track.preview, "liked": music.isLiked(track), "art": track.art, "thumb": track.thumb]
    }
    private func rows(_ list: Library) -> [[String: Any]] { music.rows(in: list).map { json($0.track) } }
    private func library(_ name: Any?) -> Library { (name as? String).flatMap(Library.init) ?? .search }

    private func answer(_ what: String, _ with: [String: Any]) async -> Any? {
        func text(_ name: String) -> String { with[name] as? String ?? "" }
        func number(_ name: String) -> Double { (with[name] as? NSNumber)?.doubleValue ?? 0 }
        switch what {
        case "search":
            await music.search(text("text"))
            return ["rows": rows(.search), "note": music.note, "more": !music.rest.isEmpty]
        case "more":
            let before = music.rows(in: .search).count
            // A page can have nothing new in it, so a few are tried.
            for _ in 0..<3 where !music.rest.isEmpty { if await music.searchMore() > 0 { break } }
            return ["rows": rows(.search), "from": before, "more": !music.rest.isEmpty]
        case "list": return ["rows": rows(library(with["list"])), "more": !music.rest.isEmpty]
        case "song":
            let list = library(with["list"]), all = music.rows(in: list), at = Int(max(-1, min(100_000, number("at"))))
            guard all.indices.contains(at) else { return nil }
            let row = all[at], found = json(row.track)
            switch text("do") {
            case "add": music.add(row.track)
            case "like": music.toggleLike(row.track)
            default: music.play(row, in: list)
            }
            return found
        case "now":
            let repeats = music.queue.repeating
            return ["song": music.track.map(json) as Any? ?? NSNull(), "state": music.state == .playing ? "Playing" : music.state == .paused ? "Paused" : "Loading", "time": music.moment(), "length": music.duration.isFinite ? music.duration : 0,
                    "volume": Double(AVAudioSession.sharedInstance().outputVolume) * 100, "muted": false, "shuffle": music.queue.shuffled, "repeat": repeats.rawValue.capitalized, "playing": music.source?.rawValue ?? ""]
        case "lyrics":
            guard music.track != nil else { return nil }
            await music.wantLyrics()
            guard let lyrics = music.lyrics else { return nil }
            return ["lines": music.lines.map { [$0.at, $0.text] as [Any] }, "missing": lyrics.missing.map { music.words($0) } as Any? ?? NSNull()]
        case "picture":
            // Only the covers of songs, which are on the open web.
            guard let url = URL(string: text("address")), url.scheme == "https", let (data, _) = try? await URLSession.shared.data(from: url), data.count < 8 << 20 else { return nil }
            return "data:image/\(data.starts(with: [0x89, 0x50]) ? "png" : "jpeg");base64,\(data.base64EncodedString())"
        case "facts":
            let options = studio.layout.widgets.first { $0.id == id }?.options ?? Options()
            return ["facts": Facts.fill(options.facts, studio.facts(music)), "art": options.art]
        case "fill": return Facts.fill(text("text"), studio.facts(music))
        case "settings":
            let layout = studio.layout, words = text("find").lowercased().split(separator: " ")
            let found = Config.entries(layout).filter { entry in
                let whole = "\(Config.title(entry.section, layout)) \(entry.name) \(entry.path)".lowercased()
                return words.allSatisfy { whole.contains($0) }
            }
            return ["count": found.count, "rows": found.prefix(Int(max(1, min(10_000, number("most"))))).map { entry -> [String: Any] in
                var choices: [String] = []
                if case .choice(_, let all) = entry.value { choices = all }
                return ["path": entry.path, "label": entry.name, "of": Config.title(entry.section, layout), "value": Config.write(entry.value), "choices": choices, "range": entry.range.map { [$0.lowerBound, $0.upperBound] } as Any? ?? NSNull()]
            }]
        case "set":
            let path = text("path")
            func now() -> String { Config.entries(studio.layout).first { $0.path == path }.map { Config.write($0.value) } ?? "" }
            let before = now()
            do {
                let new = try Config.set(path, text("value"), in: studio.layout)
                withAnimation(studio.animation) { studio.layout = new }
                return ["path": path, "before": before, "value": now()]
            } catch { return ["wrong": (error as? Config.Problem)?.text ?? "that did not work"] }
        case "names":
            switch text("of") {
            case "theme": return Preset.all.map(\.name)
            case "scheme": return Schemes.all.map(\.name)
            case "desktop": return Desktop.all.map(\.like)
            case "moves": return Clips.sets.map(\.name)
            case "setup": return studio.setups.map(\.name)
            case "page": return studio.layout.pages.map(\.name)
            case "mood": return studio.layout.moods.map(\.name)
            case "widget": return WidgetKind.allCases.map(\.rawValue)
            default: return ButtonAction.allCases.map(\.rawValue)
            }
        case "act": return studio.ordered(with["words"] as? [String] ?? [], music)
        case "add":
            guard let kind = WidgetKind(rawValue: text("kind")) else { return nil }
            // There is only something to see next to a terminal that leaves some room.
            studio.edit(id) { $0.options.terminal.alone = false }
            studio.add(kind)
            return true
        case "customise":
            web.endEditing(true)
            studio.arranging = true
            studio.picked = id
            return nil
        case "alone":
            var on = false
            withAnimation(studio.animation) { studio.edit(id) { $0.options.terminal.alone.toggle(); on = $0.options.terminal.alone } }
            return on
        case "volume": await Loud.set(number("to") / 100)
        case "seek": music.seek(max(0, number("to")))
        case "keep": return shell.keep(text("text"))
        case "files": return shell.files(text("word"))
        default: break
        }
        return nil
    }

    /// Everything the page needs to know about how a terminal looks.
    static func look(_ widget: Widget, _ layout: Layout) -> String {
        let term = widget.options.terminal, base = layout.palette.colors
        var out: [String: Any] = [:]
        for entry in Config.parts(of: term) {
            out[entry.path] = switch entry.value {
            case .color(let color): color.map(Config.hex) as Any? ?? NSNull()
            case .number(let number): number as Any? ?? NSNull()
            case .flag(let flag): flag as Any? ?? NSNull()
            case .choice(let name, _): name as Any? ?? NSNull()
            case .text(let text): text as Any? ?? NSNull()
            }
        }
        let own = [term.color0, term.color1, term.color2, term.color3, term.color4, term.color5, term.color6, term.color7, term.color8, term.color9, term.color10, term.color11, term.color12, term.color13, term.color14, term.color15]
        let slots = [1, 8, 11, 10, 13, 14, 12, 5, 3, 8, 11, 10, 13, 14, 12, 7]
        out["colors"] = own.indices.map { n in
            let color = base[slots[n]]
            func up(_ part: Double) -> Double { part + (1 - part) * 0.25 }
            return Config.hex(own[n] ?? ((9..<15).contains(n) ? RGBA(up(color.r), up(color.g), up(color.b), color.a) : color))
        }
        out["ink"] = Config.hex(term.ink ?? widget.look.text ?? layout.theme.text)
        out["accent"] = Config.hex(term.accent ?? widget.look.accent ?? layout.theme.accent)
        out["family"] = family(term.font)
        out["computer"] = "iphone"
        out["tools"] = Shell.tools
        out["lacks"] = ["looks", "mute"]
        out["version"] = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        guard let data = try? JSONSerialization.data(withJSONObject: out, options: .sortedKeys) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }
    private static func family(_ name: String) -> String {
        switch name {
        case "iosevka", "": "Iosevka, Menlo, monospace"
        case "mono", "jetbrains", "monospaced": "ui-monospace, Menlo, monospace"
        case "system": "system-ui, sans-serif"
        case "rounded": "ui-rounded, system-ui, sans-serif"
        case "serif": "ui-serif, serif"
        default: name.hasPrefix("file:") ? "Own, Iosevka, monospace" : "'\(name.filter { !"'\"\\;{}<".contains($0) })', Iosevka, monospace"
        }
    }
}

/// The iPhone's volume. Apps may only change it through Apple's own slider.
@MainActor
private enum Loud {
    private static let view = MPVolumeView(frame: CGRect(x: -2000, y: -2000, width: 100, height: 40))
    static func set(_ to: Double) async {
        if view.superview == nil {
            UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.addSubview(view)
            try? await Task.sleep(for: .milliseconds(200))
        }
        guard let slider = view.subviews.lazy.compactMap({ $0 as? UISlider }).first else { return }
        slider.setValue(Float(min(1, max(0, to))), animated: false)
        slider.sendActions(for: .valueChanged)
        // The terminal asks for the new volume right away.
        try? await Task.sleep(for: .milliseconds(150))
    }
}
