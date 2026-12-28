import SwiftUI

/// The layout being shown and edited.
@MainActor @Observable
final class Studio {
    struct Setup: Codable, Identifiable, Equatable {
        var id = UUID()
        var name: String
        var layout: Layout
    }

    enum Tab: String, CaseIterable, Identifiable {
        case add, theme, back, pages, app, touch, setups
        var id: Self { self }
        var name: String { ["back": "background", "setups": "saved"][rawValue] ?? rawValue }
        var icon: String {
            ["add": "plus", "theme": "paintpalette", "back": "photo.on.rectangle", "pages": "rectangle.on.rectangle", "app": "iphone", "touch": "hand.tap", "setups": "bookmark"][rawValue]!
        }
    }

    var layout = Layout()
    var arranging = false {
        didSet {
            guard arranging != oldValue else { return }
            picked = nil
            detent = .medium
        }
    }
    var picked: UUID?
    var tab = Tab.add
    var pageID: UUID?
    var detent = PresentationDetent.medium
    /// Where the video floats when there is no cover to sit on, as fractions of the canvas.
    var float = CGPoint(x: 1, y: 0.72)
    private(set) var setups: [Setup] = []
    private(set) var past: [Layout] = []
    /// Average colour of the cover that is on.
    var coverColor: RGBA?

    @ObservationIgnored var canvas = CGSize(width: 390, height: 760)
    @ObservationIgnored private var settled = Layout()
    @ObservationIgnored private var settling: Task<Void, Never>?

    private static let file = Files.home.appending(path: "layout.json")
    private static let setupsFolder = Files.home.appending(path: "setups")

    static let small = PresentationDetent.height(150)

    init() {
        if let data = try? Data(contentsOf: Self.file), let saved = Saved.layout(from: data) { layout = saved }
        settled = layout
        try? FileManager.default.createDirectory(at: Self.setupsFolder, withIntermediateDirectories: true)
        for file in (try? FileManager.default.contentsOfDirectory(at: Self.setupsFolder, includingPropertiesForKeys: nil)) ?? [] {
            guard let id = UUID(uuidString: file.deletingPathExtension().lastPathComponent), let data = try? Data(contentsOf: file),
                  let whole = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let name = whole["name"] as? String,
                  let inner = whole["layout"], let part = try? JSONSerialization.data(withJSONObject: inner), let layout = Saved.layout(from: part) else { continue }
            setups.append(Setup(id: id, name: name, layout: layout))
        }
        setups.sort { $0.name < $1.name }
        Files.sweep(keeping: setups.reduce(into: layout.files) { $0.formUnion($1.layout.files) })
    }

    // MARK: Undo and saving

    /// Called on every change. A drag or a colour being mixed counts as one step once it settles.
    func changed() {
        settling?.cancel()
        settling = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            if !Task.isCancelled { self?.settle() }
        }
    }
    func settle() {
        guard layout != settled else { return }
        past.append(settled)
        if past.count > 100 { past.removeFirst() }
        settled = layout
        store()
    }
    func undo() {
        settle()
        guard let last = past.popLast() else { return }
        (layout, settled) = (last, last)
        if let picked, find(picked) == nil { self.picked = nil }
        if !layout.pages.contains(where: { $0.id == pageID }) { pageID = layout.pages.first?.id }
        store()
    }
    private func store() { try? JSONEncoder().encode(layout).write(to: Self.file, options: .atomic) }

    // MARK: Pages

    var pageIndex: Int { layout.pages.firstIndex { $0.id == pageID } ?? 0 }
    func go(to index: Int) {
        guard layout.pages.indices.contains(index) else { return }
        withAnimation(.smooth) { pageID = layout.pages[index].id }
    }
    /// Swipes to the page that has such a widget, unless one is already in view.
    func show(_ kind: WidgetKind) {
        guard !layout.widgets.contains(where: { $0.pinned && $0.kind == kind }) else { return }
        func has(_ page: Page) -> Bool { page.widgets.contains { $0.kind == kind } }
        guard !has(layout.pages[pageIndex]), let index = layout.pages.firstIndex(where: has) else { return }
        go(to: index)
    }
    /// The background in view: the page's own, or the shared one.
    var back: Backdrop {
        get { layout.pages[pageIndex].back ?? layout.back }
        set { if layout.pages[pageIndex].back == nil { layout.back = newValue } else { layout.pages[pageIndex].back = newValue } }
    }
    func addPage() {
        let page = Page(name: "page \(layout.pages.count + 1)")
        layout.pages.append(page)
        withAnimation(.smooth) { pageID = page.id }
    }
    func removePage(_ id: UUID) {
        guard layout.pages.count > 1 else { return }
        layout.pages.removeAll { $0.id == id }
        if pageID == id { pageID = layout.pages.first?.id }
    }

    // MARK: Widgets

    private func find(_ id: UUID) -> (page: Int, at: Int)? {
        for (page, content) in layout.pages.enumerated() {
            if let at = content.widgets.firstIndex(where: { $0.id == id }) { return (page, at) }
        }
        return nil
    }
    var pickedWidget: Widget? { picked.flatMap(find).map { layout.pages[$0.page].widgets[$0.at] } }

    func edit(_ id: UUID, _ change: (inout Widget) -> Void) {
        guard let spot = find(id) else { return }
        change(&layout.pages[spot.page].widgets[spot.at])
    }
    func add(_ kind: WidgetKind) {
        var widget = Widget(kind: kind)
        widget.look.material = kind.material
        let width = min(kind.size.width, canvas.width - 32), height = min(kind.size.height, canvas.height - 32)
        let snap = { (value: Double) in (value / 8).rounded() * 8 }
        var spot = CGPoint(x: snap((canvas.width - width) / 2), y: snap(max(24, canvas.height * 0.28 - height / 2)))
        let page = layout.pages[pageIndex]
        // Step aside when something already sits exactly there.
        while page.widgets.contains(where: { hypot($0.x * canvas.width - spot.x, $0.y * canvas.height - spot.y) < 8 }), spot.y < canvas.height - height {
            spot = CGPoint(x: spot.x + 16, y: spot.y + 24)
        }
        widget.set(CGRect(origin: spot, size: CGSize(width: width, height: height)), in: canvas)
        layout.pages[pageIndex].widgets.append(widget)
        picked = widget.id
        detent = Self.small
    }
    /// Gives every widget this one's colours, font and glass, and keeps their own size and turn.
    func spread(_ look: Look) {
        for page in layout.pages.indices {
            for at in layout.pages[page].widgets.indices {
                var new = look
                let old = layout.pages[page].widgets[at].look
                (new.turn, new.scale, new.padding) = (old.turn, old.scale, old.padding)
                layout.pages[page].widgets[at].look = new
            }
        }
    }
    func duplicate(_ id: UUID) {
        guard let spot = find(id) else { return }
        var copy = layout.pages[spot.page].widgets[spot.at]
        copy.id = UUID()
        copy.y = min(0.95, copy.y + 0.04)
        layout.pages[spot.page].widgets.append(copy)
        picked = copy.id
    }
    func remove(_ id: UUID) {
        guard let spot = find(id) else { return }
        picked = nil
        layout.pages[spot.page].widgets.remove(at: spot.at)
    }
    func restack(_ id: UUID, by step: Int) {
        guard let spot = find(id) else { return }
        let to = min(layout.pages[spot.page].widgets.count - 1, max(0, spot.at + step))
        layout.pages[spot.page].widgets.insert(layout.pages[spot.page].widgets.remove(at: spot.at), at: to)
    }
    func fill() {
        layout.pages = Layout.starter(in: canvas)
        pageID = layout.pages.first?.id
        picked = nil
    }
    func apply(_ preset: Preset) {
        layout.theme = preset.theme
        back = preset.back
    }
    func clear() {
        layout = Layout()
        pageID = layout.pages.first?.id
        picked = nil
    }

    // MARK: Saved setups

    func keepSetup(named name: String) {
        let setup = Setup(name: name.isEmpty ? "setup \(setups.count + 1)" : name, layout: layout)
        setups.append(setup)
        try? JSONEncoder().encode(setup).write(to: file(setup.id), options: .atomic)
    }
    func use(_ setup: Setup) {
        layout = setup.layout
        pageID = layout.pages.first?.id
        picked = nil
    }
    func removeSetup(_ id: UUID) {
        setups.removeAll { $0.id == id }
        try? FileManager.default.removeItem(at: file(id))
    }
    private func file(_ id: UUID) -> URL { Self.setupsFolder.appending(path: "\(id.uuidString).json") }
}
