import AVFoundation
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
        case add, theme, back, moves, desk, pages, touch, rules, app, all, setups
        var id: Self { self }
        var name: String { ["desk": "desktop", "moves": "animations", "back": "background", "touch": "gestures", "all": "every setting", "setups": "saved"][rawValue] ?? rawValue }
        var icon: String {
            ["add": "plus", "desk": "macwindow.on.rectangle", "rules": "wand.and.rays", "moves": "wand.and.stars", "all": "terminal", "theme": "paintpalette", "back": "photo.on.rectangle", "pages": "rectangle.on.rectangle", "app": "iphone", "touch": "hand.tap", "setups": "bookmark"][rawValue]!
        }
    }

    /// What the user made, and what the editor changes.
    var layout = Layout() {
        didSet {
            changedAt = .now
            // What moves by itself goes on from where it is, so a drag is seen at once.
            if dressed != nil, let planned { dressed = planned.dress(layout, shownLive) }
        }
    }
    @ObservationIgnored private var changedAt: Date? = .now
    /// The same with everything that follows something in its place. This is what is on the screen.
    var seen: Layout { dressed ?? layout }
    private var dressed: Layout?
    /// The mood whose look the app is being shown right now.
    private(set) var showing: UUID?
    @ObservationIgnored private var before: (layout: Layout, past: [Layout])?
    @ObservationIgnored private var planned: Plan?
    @ObservationIgnored private var live = Live()
    /// Moods that a button or gesture switched to the other side.
    var calledMoods: Set<String> = []
    /// Where a finger was last, as a part of the screen.
    @ObservationIgnored var finger = (x: 0.5, y: 0.5)
    /// Something else lies over the app, like the Control Centre.
    @ObservationIgnored var away = false
    var arranging = false {
        didSet {
            guard arranging != oldValue else { return }
            picked = nil
            // The editor always opens, so nobody can lock themselves out.
            if arranging { (locked, launching, menu) = (false, false, nil) }
            if !arranging, showing != nil { stopShowing(keep: true) }
            detent = layout.chrome.editorOpens == .small ? Self.small : layout.chrome.editorOpens == .full ? .large : .medium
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
    /// Where you are on the endless canvas.
    var camera = Camera()
    /// The drawer that is open.
    var drawer: UUID?
    /// The widget each page last moved to, for strips and pages that show one at a time.
    var front: [UUID: UUID] = [:]
    /// Widgets a button or gesture switched to the other of shown and hidden.
    var called: Set<UUID> = []
    var overview = false

    // What lies on top of the pages.
    enum Popup: Equatable { case volume(Double), song, page, look }
    private(set) var booting = false
    private(set) var locked = false
    var launching = false { didSet { if launching, !oldValue { Speaker.heard(.menu) } } }
    var menu: UUID?
    private(set) var popup: Popup?
    @ObservationIgnored private var popping: Task<Void, Never>?
    /// When somebody last did something.
    @ObservationIgnored var touched = Date.now
    /// The setting the launcher sent someone to.
    var finding = ""
    var covered: Bool { locked || booting }

    func boot() {
        guard layout.boot.show != .none else { return booted() }
        booting = true
    }
    func booted() {
        if booting { withAnimation(.smooth(duration: min(5, max(0, layout.boot.fades)))) { booting = false } }
        if layout.lock.opens { lock() }
    }
    func lock() {
        guard !locked, !arranging else { return }
        (launching, menu, overview) = (false, nil, false)
        withAnimation(.smooth(duration: 0.35)) { locked = true }
        Speaker.heard(.locks)
    }
    func unlock() {
        guard locked else { return }
        touched = .now
        withAnimation(.smooth(duration: 0.35)) { locked = false }
        Speaker.heard(.unlocks)
    }
    func pop(_ what: Popup) {
        guard !covered else { return }
        popping?.cancel()
        withAnimation(.smooth(duration: 0.2)) { popup = what }
        let seconds = min(15, max(0.3, seen.popups.seconds))
        popping = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { withAnimation(.smooth(duration: 0.3)) { self?.popup = nil } }
        }
    }
    /// How often a button asked for the next background picture.
    var pictureStep = 0

    @ObservationIgnored var canvas = CGSize(width: 390, height: 760)
    /// The board's top left corner on the screen.
    @ObservationIgnored var corner = CGPoint.zero
    @ObservationIgnored private var settled = Layout()
    @ObservationIgnored private var settling: Task<Void, Never>?

    private static let file = Files.home.appending(path: "layout.json")
    /// Counts openings that did not last, and the last setup that did.
    private static let opening = Files.home.appending(path: "opening")
    private static let good = Files.home.appending(path: "good.json")
    private(set) var recovered = false
    private static let setupsFolder = Files.home.appending(path: "setups")

    static let small = PresentationDetent.height(150)

    init() {
        if let data = try? Data(contentsOf: Self.file), let saved = Saved.layout(from: data) { layout = saved }
        let tries = (try? String(contentsOf: Self.opening, encoding: .utf8)).flatMap { Int($0) } ?? 0
        let broken = tries >= 2 ? layout : nil
        if broken != nil {
            if let data = try? Data(contentsOf: Self.good), let saved = Saved.layout(from: data) { layout = saved } else {
                layout.desk.flow = .sideways
                for at in layout.pages.indices { layout.pages[at].tile = Tile() }
            }
            recovered = true
        }
        try? "\(broken == nil ? tries + 1 : 1)".write(to: Self.opening, atomically: true, encoding: .utf8)
        settled = layout
        try? FileManager.default.createDirectory(at: Self.setupsFolder, withIntermediateDirectories: true)
        for file in (try? FileManager.default.contentsOfDirectory(at: Self.setupsFolder, includingPropertiesForKeys: nil)) ?? [] {
            guard let id = UUID(uuidString: file.deletingPathExtension().lastPathComponent), let data = try? Data(contentsOf: file),
                  let whole = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let name = whole["name"] as? String,
                  let inner = whole["layout"], let part = try? JSONSerialization.data(withJSONObject: inner), let layout = Saved.layout(from: part) else { continue }
            setups.append(Setup(id: id, name: name, layout: layout))
        }
        setups.sort { $0.name < $1.name }
        if let broken { keep(broken, named: "the one that crashed") }
        if recovered { store() }
        Files.sweep(keeping: setups.reduce(into: layout.files) { $0.formUnion($1.layout.files) })
    }

    /// The app has been open long enough, so this setup works.
    func opened() {
        settle()
        try? FileManager.default.removeItem(at: Self.opening)
        if showing == nil { try? JSONEncoder().encode(layout).write(to: Self.good, options: .atomic) }
    }

    // MARK: Settings that move by themselves

    /// Goes on for as long as the app is open, and only as often as it has to.
    func follow(_ music: Music) async {
        let opened = Date.now
        var last = opened, moving = false
        while !Task.isCancelled {
            let often = min(60, max(1, layout.motion.often))
            try? await Task.sleep(for: .seconds(moving || planned?.fast ?? false ? 1 / often : 0.25))
            let passed = min(1, -last.timeIntervalSinceNow)
            last = .now
            if showing != nil { moving = false; continue }
            // Looking everything up takes a moment, so it waits until the finger is still.
            let fresh = planned == nil || changedAt.map { $0.timeIntervalSinceNow < -0.2 } ?? false
            if fresh { (planned, changedAt) = (Plan(layout), nil) }
            let plan = planned ?? Plan()
            guard !plan.isEmpty else {
                if dressed != nil { dressed = nil }
                (live, moving) = (Live(), false)
                continue
            }
            let next = plan.step(live, moment(music, since: -opened.timeIntervalSinceNow), passed)
            moving = next != live
            if fresh || dressed == nil || next.differs(shownLive) {
                dressed = plan.dress(layout, next)
                shownLive = next
            }
            live = next
        }
    }
    @ObservationIgnored private var shownLive = Live()
    private func moment(_ music: Music, since: Double) -> Moment {
        let date = Date.now, parts = Calendar.current.dateComponents([.hour, .minute, .second, .weekday], from: date), track = music.track
        let level = UIDevice.current.batteryLevel, length = music.duration
        // Apps cannot hear what their web players play, so it dances to a song of its own.
        let loud = music.playing ? 0.45 + 0.3 * sin(since * 2.3) * cos(since * 0.7) : 0, beat = 1 - (since * 1.9).truncatingRemainder(dividingBy: 1)
        return Moment(playing: music.playing, hour: Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600, weekend: Calendar.current.isDateInWeekend(date),
                      year: Double((Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1) - 1) / 365, page: layout.pages[deskIndex].name,
                      song: track.map { "\($0.title) \($0.artist)".lowercased() } ?? "", number: track.map { Moment.number(of: $0.title + $0.artist) } ?? 0, youtube: track?.source == .youtube, liked: track.map(music.isLiked) ?? false,
                      away: away, width: canvas.width, battery: level < 0 ? nil : Double(level) * 100, cover: coverColor, loud: loud, bass: music.playing ? beat * beat * 0.9 : 0,
                      position: length > 0 ? min(1, max(0, music.moment() / length)) : 0, volume: Double(AVAudioSession.sharedInstance().outputVolume), cpu: System.busy, memory: System.filled, finger: finger, since: since, called: calledMoods)
    }
    /// From here on, everything that is changed becomes part of one mood instead of the setup.
    func show(mood id: UUID) {
        settle()
        settling?.cancel()
        guard let mood = layout.moods.first(where: { $0.id == id }), showing == nil else { return }
        before = (layout, past)
        past = []
        showing = id
        dressed = nil
        var with = mood
        // It has to be seen in full, whatever it waits for.
        (with.on, with.when, with.not) = (true, .paused, false)
        var alone = layout
        (alone.links, alone.moods) = ([], [with])
        layout = Plan(alone).dress(layout, Live(moods: [1]))
        settled = layout
        picked = nil
    }
    func stopShowing(keep: Bool) {
        guard let id = showing, let before else { return }
        settling?.cancel()
        let (after, changes) = Plan.differences(before.layout, layout)
        showing = nil
        self.before = nil
        (layout, settled, past) = (before.layout, before.layout, before.past)
        if keep {
            layout = after
            if let at = layout.moods.firstIndex(where: { $0.id == id }) { layout.moods[at].changes = changes }
        }
        land()
        settle()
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
        // Links and moods go on meaning the same widget after it was moved.
        let kept = Plan.keepPlaces(settled, layout)
        if kept != layout { layout = kept }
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
        land()
        store()
    }
    private func store() { if showing == nil { try? JSONEncoder().encode(layout).write(to: Self.file, options: .atomic) } }

    // MARK: Pages

    /// The page being looked at or edited. An open drawer counts.
    var pageIndex: Int { drawer.flatMap { id in layout.pages.firstIndex { $0.id == id } } ?? deskIndex }
    /// The page under any drawer.
    var deskIndex: Int { layout.pages.firstIndex { $0.id == pageID && !$0.drawer } ?? layout.pages.firstIndex { !$0.drawer } ?? 0 }
    var deskPages: [Page] {
        let pages = seen.pages.filter { !$0.drawer }
        return pages.isEmpty ? Array(seen.pages.prefix(1)) : pages
    }
    var endless: Bool { seen.desk.flow == .canvas }
    var animation: Animation? { seen.motion.animation }

    func go(to index: Int) {
        guard layout.pages.indices.contains(index) else { return }
        withAnimation(animation) {
            let page = layout.pages[index]
            overview = false
            drawer = page.drawer ? page.id : nil
            guard !page.drawer else { return }
            pageID = page.id
            if endless { camera = home(of: page.id) }
        }
    }
    private func step(_ by: Int) {
        let pages = deskPages
        guard let at = pages.firstIndex(where: { $0.id == layout.pages[deskIndex].id }), let to = layout.pages.firstIndex(where: { $0.id == pages[(at + by + pages.count) % pages.count].id }) else { return }
        go(to: to)
    }
    /// After pages came or went: stay on one that exists.
    func land() {
        if !layout.pages.contains(where: { $0.id == pageID && !$0.drawer }) { pageID = deskPages.first?.id }
        if !layout.pages.contains(where: { $0.id == drawer && $0.drawer }) { drawer = nil }
        if let picked, find(picked) == nil { self.picked = nil }
    }

    // MARK: The endless canvas

    /// The top left corner of every page on the canvas.
    var origins: [UUID: CGPoint] {
        var next = 0.0
        return deskPages.reduce(into: [:]) { out, page in
            let across = page.across ?? next
            out[page.id] = CGPoint(x: across * canvas.width, y: page.down * canvas.height)
            next = across + 1
        }
    }
    private func home(of page: UUID?) -> Camera {
        let origin = page.flatMap { origins[$0] } ?? .zero
        return Camera(x: origin.x + canvas.width / 2, y: origin.y + canvas.height / 2)
    }
    /// Every widget on the canvas and where it is.
    var spread: [(id: UUID, rect: CGRect)] {
        let origins = self.origins
        return deskPages.flatMap { page in
            let rects = places(on: page), origin = origins[page.id] ?? .zero
            return page.widgets.compactMap { widget in rects[widget.id].map { (widget.id, $0.offsetBy(dx: origin.x, dy: origin.y)) } }
        }
    }
    func recentre() { camera = home(of: layout.pages[deskIndex].id) }
    func pan(_ x: Double, _ y: Double) {
        camera.x -= x / camera.zoom
        camera.y -= y / camera.zoom
    }
    func pinch(_ by: Double, around point: CGPoint) {
        let desk = seen.desk
        let least = min(1, max(0.05, desk.farthest)), most = max(1, min(6, desk.closest))
        camera.zoom(to: min(most, max(least, camera.zoom * by)), around: point, canvas)
    }
    func letGo(_ speed: CGPoint) {
        var to = camera
        let glide = min(4, max(0, layout.desk.glide)) * 0.22
        to.x -= speed.x / camera.zoom * glide
        to.y -= speed.y / camera.zoom * glide
        if abs(to.zoom - 1) < 0.08 { to.zoom = 1 }
        let near = nearest(to)
        if layout.desk.settles, to.zoom > 0.75 { to = home(of: near) }
        withAnimation(.smooth(duration: 0.5)) { camera = to }
        if let near, near != pageID { pageID = near }
    }
    private func nearest(_ camera: Camera) -> UUID? {
        let middle = CGPoint(x: camera.x - canvas.width / 2, y: camera.y - canvas.height / 2)
        return origins.min { hypot($0.value.x - middle.x, $0.value.y - middle.y) < hypot($1.value.x - middle.x, $1.value.y - middle.y) }?.key
    }
    private func toggleOverview() {
        guard endless else { return withAnimation(animation) { overview.toggle() } }
        let all = spread.map(\.rect)
        guard let first = all.first else { return }
        let whole = all.dropFirst().reduce(first) { $0.union($1) }.insetBy(dx: -32, dy: -48)
        let far = Camera.showing(whole, canvas)
        withAnimation(animation) { camera = camera == far ? home(of: layout.pages[deskIndex].id) : far }
    }
    /// Whether nothing is under this point, so a finger there may move the canvas.
    func isFree(_ point: CGPoint) -> Bool {
        let at = camera.onCanvas(point, canvas)
        if spread.contains(where: { $0.rect.insetBy(dx: -20, dy: -20).contains(at) }) { return false }
        if everywhere.contains(where: { $0.rect(in: canvas).contains(point) }) { return false }
        let chrome = layout.chrome
        return !chrome.plus || hypot(chrome.plusX * canvas.width - point.x, chrome.plusY * canvas.height - point.y) > 40
    }

    // MARK: Tiling

    /// Widgets that stay on the screen whichever page is in view.
    var everywhere: [Widget] { seen.widgets.filter(\.onEveryPage) }
    /// Where a page's widgets go. One that is missing is waiting for its turn.
    func places(on page: Page) -> [UUID: CGRect] {
        let items = page.widgets.filter { !$0.onEveryPage }
        let loose = page.tile.kind == .free ? items : items.filter(\.floats)
        var out: [UUID: CGRect] = [:]
        for item in loose { out[item.id] = endless && !page.drawer ? item.freeRect(in: canvas) : item.rect(in: canvas) }
        guard page.tile.kind != .free else { return out }
        let tiled = items.filter { !$0.floats && (arranging || !hiddenNow.contains($0.id)) }
        let area = Tiler.area(page.tile, canvas: canvas, panels: endless || page.drawer ? [] : everywhere)
        out.merge(Tiler.rects(tiled, page.tile, in: area, front: front[page.id], whole: CGRect(origin: .zero, size: canvas))) { $1 }
        if [.single, .tabs].contains(page.tile.kind) {
            let big = tiled.filter { $0.tileHeight == nil }.map(\.id)
            let turn = big.first { $0 == self.front[page.id] } ?? big.first
            for id in big where id != turn { out[id] = nil }
        }
        return out
    }
    /// Widgets out of sight because of the music or because something hid them.
    private(set) var hiddenNow: Set<UUID> = []
    func hide(playing: Bool) {
        let hidden = Set(layout.widgets.filter { widget in
            let shown = switch widget.shown {
            case .always: true
            case .playing: playing
            case .paused: !playing
            case .called: false
            }
            return shown == called.contains(widget.id)
        }.map(\.id))
        if hidden != hiddenNow { withAnimation(animation) { hiddenNow = hidden } }
    }
    func swap(_ id: UUID, with other: UUID) {
        guard let a = find(id), let b = find(other), a.page == b.page else { return }
        withAnimation(animation) { layout.pages[a.page].widgets.swapAt(a.at, b.at) }
    }
    private func stepWidget(_ by: Int) {
        let page = layout.pages[pageIndex]
        if endless, drawer == nil {
            let all = spread
            guard !all.isEmpty else { return }
            let now = all.indices.min { hypot(all[$0].rect.midX - camera.x, all[$0].rect.midY - camera.y) < hypot(all[$1].rect.midX - camera.x, all[$1].rect.midY - camera.y) } ?? 0
            let to = all[(now + by + all.count) % all.count]
            withAnimation(animation) { camera = .showing(to.rect.insetBy(dx: -16, dy: -16), canvas) }
            pageID = nearest(camera)
            return
        }
        let big = page.widgets.filter { !$0.onEveryPage && !$0.floats && $0.tileHeight == nil }.map(\.id)
        guard [.single, .strip, .tabs, .deck, .zoom].contains(page.tile.kind), big.count > 1 else { return step(by) }
        let now = big.firstIndex { $0 == front[page.id] } ?? 0
        withAnimation(animation) { front[page.id] = big[(now + by + big.count) % big.count] }
    }

    // MARK: Doing things

    /// What buttons, gestures and rules ask for, in order.
    func run(_ steps: [Step], _ music: Music) { for step in steps { run(step, music) } }
    private func run(_ step: Step, _ music: Music) {
        switch step.action {
        case .play: music.toggle()
        case .next: music.next()
        case .back: music.back()
        case .forward: music.seek(min(max(0, music.duration - 1), music.time + step.amount))
        case .rewind: music.seek(max(0, music.time - step.amount))
        case .shuffle: music.toggleShuffle()
        case .repeat: music.cycleRepeat()
        case .like: if let track = music.track { music.toggleLike(track) }
        case .surprise: music.surprise()
        case .sleep: music.sleep(after: step.amount)
        case .search, .liked, .recent, .queue:
            music.shelf = Library(rawValue: step.action.rawValue)!
            show(.songs)
        case .more: Task { await music.searchMore() }
        case .emptyQueue: music.emptyQueue()
        case .page: go(to: step.page)
        case .nextPage: self.step(1)
        case .previousPage: self.step(-1)
        case .home: go(to: layout.pages.firstIndex { !$0.drawer } ?? 0)
        case .overview: toggleOverview()
        case .drawer:
            if drawer != nil { return withAnimation(animation) { drawer = nil } }
            let chosen = layout.pages.indices.contains(step.page) && layout.pages[step.page].drawer ? step.page : layout.pages.firstIndex(where: \.drawer)
            if let chosen { go(to: chosen) } else { music.say(.noDrawer) }
        case .nextWidget: stepWidget(1)
        case .previousWidget: stepWidget(-1)
        case .zoomIn, .zoomOut:
            let middle = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
            if endless { withAnimation(animation) { pinch(step.action == .zoomIn ? 1.35 : 1 / 1.35, around: middle) } }
        case .tiling:
            let all = Tile.Kind.allCases, now = all.firstIndex(of: layout.pages[pageIndex].tile.kind) ?? 0
            withAnimation(animation) { layout.pages[pageIndex].tile.kind = all[(now + 1) % all.count] }
        case .theme:
            let now = Preset.all.firstIndex { $0.name == layout.theme.name } ?? -1
            let chosen = step.name.isEmpty ? Preset.all[(now + 1) % Preset.all.count] : Preset.all.first { $0.name == step.name }
            if let chosen { withAnimation(animation) { apply(chosen) } } else { music.say(.noTheme, ["name": step.name]) }
        case .setup: if let setup = setups.first(where: { $0.name == step.name }) { use(setup) } else { music.say(.noSetup, ["name": step.name]) }
        case .widget:
            guard let target = step.target else { return }
            called.formSymmetricDifference([target])
            hide(playing: music.playing)
        case .scheme:
            let all = Schemes.all, now = all.firstIndex { $0.name == layout.palette.name } ?? -1
            if let new = step.name.isEmpty ? all[(now + 1) % all.count] : all.first(where: { $0.name == step.name }) { withAnimation(animation) { layout.wear(new) } }
        case .paint: if let coverColor { withAnimation(animation) { layout.wear(Palette(from: coverColor, how: layout.palette)) } }
        case .desktop:
            let all = Desktop.all
            if let new = step.name.isEmpty ? all.randomElement() : all.first(where: { $0.id == step.name }) { use(new) }
        case .moves:
            if step.name.isEmpty { layout.motion.off.toggle() } else { _ = layout.motion.wear(step.name) }
        case .picture: withAnimation(animation) { pictureStep += 1 }
        case .mood:
            guard let at = layout.moods.firstIndex(where: { $0.name == step.name }) else { return music.say(.noMood, ["name": step.name]) }
            // One that waits for something is switched off and on as a whole.
            if layout.moods[at].when == .called { calledMoods.formSymmetricDifference([step.name]) } else { layout.moods[at].on.toggle() }
        case .set, .swap:
            // "theme.radius = 12", or "theme.radius = 12 | 40" to go back and forth.
            let parts = step.name.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2 else { return }
            let values = parts[1].components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            let now = Config.entries(layout).first { $0.path == parts[0] }.map { Config.write($0.value) }
            let at = values.firstIndex { $0 == now } ?? -1
            let next = values[(at + 1) % values.count]
            do { let new = try Config.set(parts[0], next, in: layout); withAnimation(animation) { layout = new } } catch { music.say((error as? Config.Problem)?.text ?? step.name) }
        case .undo: undo()
        case .message: music.say(step.name)
        case .launcher: (menu, launching) = (nil, true)
        case .menu:
            // Without a name it is the first one.
            guard let found = step.name.isEmpty ? layout.menus.first : layout.menus.first(where: { $0.name == step.name }) else { return music.say(.noMenu, ["name": step.name]) }
            (launching, menu) = (false, found.id)
            Speaker.heard(.menu)
        case .lock: lock()
        case .sound: Speaker.asked(step.name)
        case .customise: arranging = true
        }
    }

    /// An order written in the terminal, like "page 2" or "scheme nord". Says what went wrong, if anything did.
    func ordered(_ words: [String], _ music: Music) -> String {
        guard let word = words.first else { return "" }
        guard let action = ButtonAction(rawValue: word) else { return "there is no order called \(word)" }
        let rest = words.dropFirst().joined(separator: " "), number = Double(rest)
        var step = Step(action: action)
        step.name = action == .desktop ? Desktop.all.first { $0.like == rest }?.id ?? rest : rest
        step.page = max(0, min(999, Int(number.flatMap { $0.isFinite && abs($0) < 1000 ? $0 : nil } ?? 1)) - 1)
        step.amount = number ?? step.amount
        run(step, music)
        return ""
    }

    // MARK: The terminal

    /// A terminal in view, on this page or on all of them.
    func terminal(alone: Bool) -> Widget? {
        func fits(_ widget: Widget) -> Bool { widget.kind == .terminal && (!alone || widget.options.terminal.alone) && !hiddenNow.contains(widget.id) }
        return everywhere.first(where: fits) ?? seen.pages[pageIndex].widgets.first(where: fits)
    }
    /// The plus and the dots go while there is a terminal, which can do what they do.
    var quiet: Bool { seen.chrome.quiet && !arranging && terminal(alone: false) != nil }
    /// The one that is the whole app, and where YouTube's picture goes meanwhile. It wants to be seen, and the terminal wants to be read.
    func stage(_ canvas: CGSize, video: Bool) -> (widget: Widget, rect: CGRect, video: CGRect?)? {
        guard !arranging, let widget = terminal(alone: true) else { return nil }
        let term = widget.options.terminal, around = min(max(0, term.around), 200), side = min(max(200, CGFloat(seen.desk.video)), max(200, canvas.width - around * 2))
        var rect = CGRect(origin: .zero, size: canvas).insetBy(dx: min(around, canvas.width / 2 - 20), dy: min(around, canvas.height / 2 - 20))
        guard video, term.video != .over else { return (widget, rect, nil) }
        var place = term.video
        // A phone is too narrow for two things beside each other.
        if [.left, .right].contains(place), canvas.width < side + 320 { place = .above }
        guard [.left, .right].contains(place) || canvas.height > side + 160 else { return (widget, rect, nil) }
        let gap = max(8, around)
        let picture = CGRect(x: place == .left ? around : place == .right ? canvas.width - side - around : (canvas.width - side) / 2, y: place == .below ? canvas.height - side - around : around, width: side, height: side)
        switch place {
        case .left: (rect.origin.x, rect.size.width) = (rect.minX + side + gap, rect.width - side - gap)
        case .right: rect.size.width -= side + gap
        case .above: (rect.origin.y, rect.size.height) = (rect.minY + side + gap, rect.height - side - gap)
        default: rect.size.height -= side + gap
        }
        return (widget, rect, picture)
    }
    /// How far a widget moves up so the keyboard does not cover it.
    var lift: (id: UUID, by: CGFloat)?

    /// Swipes to the page that has such a widget, unless one is already in view.
    func show(_ kind: WidgetKind) {
        guard !layout.widgets.contains(where: { $0.onEveryPage && $0.kind == kind }) else { return }
        func has(_ page: Page) -> Bool { page.widgets.contains { $0.kind == kind } }
        if !has(layout.pages[pageIndex]), let index = layout.pages.firstIndex(where: has) { go(to: index) }
        let page = layout.pages[pageIndex]
        if let widget = page.widgets.first(where: { $0.kind == kind }) { withAnimation(animation) { front[page.id] = widget.id } }
    }
    /// The background in view: the page's own, or the shared one.
    var back: Backdrop {
        get { layout.pages[pageIndex].back ?? layout.back }
        set { if layout.pages[pageIndex].back == nil { layout.back = newValue } else { layout.pages[pageIndex].back = newValue } }
    }
    func addPage() {
        let page = Page(name: "page \(layout.pages.count + 1)")
        layout.pages.append(page)
        // The new page has to be on the screen before it can be scrolled to.
        Task { go(to: layout.pages.count - 1) }
    }
    func removePage(_ id: UUID) {
        guard layout.pages.count > 1 else { return }
        layout.pages.removeAll { $0.id == id }
        land()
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
        if endless, drawer == nil, let origin = origins[page.id] {
            spot.x += camera.x - canvas.width / 2 - origin.x
            spot.y += camera.y - canvas.height / 2 - origin.y
        }
        if kind == .panel {
            widget.edge = .bottom
            widget.options.modules = [Module(kind: .button, steps: [Step(action: .overview)]), Module(kind: .pages), Module(kind: .gap), Module(kind: .button), Module(kind: .clock)]
        }
        // A new terminal is the whole app. Everything else only hides, and the word "alone" brings it back.
        if kind == .terminal { widget.options.terminal.alone = true }
        widget.set(CGRect(origin: spot, size: CGSize(width: width, height: height)), in: canvas)
        layout.pages[pageIndex].widgets.append(widget)
        picked = widget.id
        detent = Self.small
    }
    /// Gives every widget this one's colours, font and glass, and keeps their own size and turn.
    func share(_ look: Look) {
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
        copy.y += 0.04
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
        arrive()
    }
    func apply(_ preset: Preset) {
        let old = layout.theme
        layout.theme = preset.theme
        // Borders and shadows belong to the desktop, not to the colours.
        (layout.theme.border, layout.theme.border2) = (old.border.map { _ in preset.theme.accent }, old.border2.map { _ in preset.back.color3 })
        (layout.theme.borderWidth, layout.theme.borderSpin, layout.theme.shadow, layout.theme.shadowSize) = (old.borderWidth, old.borderSpin, old.shadow, old.shadowSize)
        back = preset.back
    }
    func clear() {
        layout = Layout()
        arrive()
    }
    func use(_ desktop: Desktop) {
        withAnimation(animation) {
            desktop.apply(to: &layout, canvas: canvas)
            arrive()
        }
    }
    private func arrive() {
        (picked, drawer, overview) = (nil, nil, false)
        (front, called) = ([:], [])
        pageID = deskPages.first?.id
        recentre()
    }

    // MARK: Saved setups

    func keepSetup(named name: String) { keep(layout, named: name) }
    private func keep(_ layout: Layout, named name: String) {
        let setup = Setup(name: name.isEmpty ? "setup \(setups.count + 1)" : name, layout: layout)
        setups.append(setup)
        try? JSONEncoder().encode(setup).write(to: file(setup.id), options: .atomic)
    }
    func use(_ setup: Setup) {
        layout = setup.layout
        arrive()
    }
    func removeSetup(_ id: UUID) {
        setups.removeAll { $0.id == id }
        try? FileManager.default.removeItem(at: file(id))
    }
    private func file(_ id: UUID) -> URL { Self.setupsFolder.appending(path: "\(id.uuidString).json") }
}
