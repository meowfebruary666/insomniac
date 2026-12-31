// The window manager: how pages hang together, how widgets tile, and what gestures and events do. No views in here.
import Foundation

/// How the pages hang together.
enum Flow: String, Codable, CaseIterable, Identifiable {
    case sideways, upDown, canvas
    var id: Self { self }
    var name: String { ["sideways": "pages, side by side", "upDown": "pages, up and down", "canvas": "one endless canvas"][rawValue]! }
}

struct Desk: Codable, Equatable {
    var flow = Flow.sideways
    /// Endless canvas: settle on the nearest page after moving.
    var settles = false
    var glide = 1.0
    var farthest = 0.2
    var closest = 2.5
    var map = true
    /// Keep the map on the screen after moving stops.
    var mapStays = false
    var mapX = 0.14, mapY = 0.07
    var mapSize = 84.0
    var mapFill: RGBA?
    var mapWidgets: RGBA?
    var mapView: RGBA?
    /// A ready-made desktop put its own buttons in place of the plus and the dots.
    var tidied = false
    /// The drawer that slides over everything.
    var drawerDim = 0.45
    var drawerFrom = Edge.bottom
    /// Widgets land on a grid this fine while they are dragged.
    var snap = 8.0
    var grid = 24.0
    /// Where the video floats when no cover can hold it.
    var video = 200.0
}
extension Edge: Worded { var name: String { self == .none ? "nowhere, it fades in" : "the " + rawValue } }

struct Tile: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case free, stack, main, columns, grid, spiral, strip, single, centre, rows, whirl, deck, tabs, zoom
        var id: Self { self }
        var name: String {
            ["free": "off, I place them", "stack": "one stack", "main": "one big, the rest beside it", "columns": "columns", "grid": "grid",
             "spiral": "spiral", "strip": "endless strip", "single": "one at a time", "centre": "big one in the middle", "rows": "rows",
             "whirl": "spiral that turns", "deck": "one big, the rest a pile of cards", "tabs": "tabs", "zoom": "chosen one on top of a grid"][rawValue]!
        }
        var icon: String {
            ["free": "hand.draw", "stack": "rectangle.split.1x2", "main": "rectangle.leadinghalf.inset.filled", "columns": "rectangle.split.2x1",
             "grid": "square.grid.2x2", "spiral": "rectangle.split.2x2", "strip": "rectangle.split.3x1", "single": "rectangle", "centre": "rectangle.center.inset.filled", "rows": "rectangle.grid.1x2", "whirl": "tornado",
             "deck": "square.stack", "tabs": "rectangle.topthird.inset.filled", "zoom": "plus.rectangle.on.rectangle"][rawValue]!
        }
    }
    var kind = Kind.free
    var gap = 12.0
    var margin = 16.0
    var top = 48.0
    var bottom = 24.0
    /// How much the big one gets, and where each split of a spiral falls.
    var ratio = 0.5
    var columns = 2
    /// The big one sits on the left instead of on top.
    var beside = false
    /// How many big ones.
    var masters = 1
    var flipX = false, flipY = false
    /// No gaps around a single widget.
    var smart = false
    /// How far the cards of a pile stick out.
    var cards = 30.0
}

/// The side of the screen a widget is stuck to, like a panel or a dock.
enum Edge: String, Codable, CaseIterable, Identifiable {
    case none, top, bottom, left, right
    var id: Self { self }
}

extension Tile.Kind {
    /// Which of the settings do something in this tiling.
    var settings: [String] {
        let own: [String] = switch self {
        case .main, .spiral, .whirl: ["ratio", "beside"] + (self == .main ? ["masters"] : [])
        case .centre: ["ratio", "masters", "beside"]
        case .deck: ["ratio", "beside", "cards"]
        case .columns, .rows: ["columns"]
        default: []
        }
        return own + ["gap", "margin", "top", "bottom", "smart", "flipX", "flipY"]
    }
}

enum Tiler {
    /// How tall the row of tabs is.
    static let tabs = 36.0
    static func taken(_ tile: Tile) -> Double { tile.kind == .tabs ? tabs + tile.gap : 0 }

    /// Which way round and how close to the sides, on top of where everything goes.
    static func rects(_ items: [Widget], _ tile: Tile, in area: CGRect, front: UUID? = nil, whole: CGRect? = nil) -> [UUID: CGRect] {
        var area = area
        if tile.smart, items.count == 1, let whole { area = whole }
        var out = place(items, tile, in: area, front: front)
        guard tile.flipX || tile.flipY else { return out }
        for (id, rect) in out {
            if tile.flipX { out[id]!.origin.x = area.minX + area.maxX - rect.maxX }
            if tile.flipY { out[id]!.origin.y = area.minY + area.maxY - rect.maxY }
        }
        return out
    }
    /// What is left for tiles once the panels have taken their side.
    static func area(_ tile: Tile, canvas: CGSize, panels: [Widget]) -> CGRect {
        var top = tile.top, bottom = tile.bottom, left = tile.margin, right = tile.margin
        if tile.kind == .tabs { top += Tiler.tabs + tile.gap }
        for panel in panels {
            let rect = panel.rect(in: canvas)
            switch panel.edge {
            case .none: break
            case .top: top = max(top, Double(rect.maxY) + tile.gap)
            case .bottom: bottom = max(bottom, Double(canvas.height - rect.minY) + tile.gap)
            case .left: left = max(left, Double(rect.maxX) + tile.gap)
            case .right: right = max(right, Double(canvas.width - rect.minX) + tile.gap)
            }
        }
        return CGRect(x: left, y: top, width: max(40, Double(canvas.width) - left - right), height: max(40, Double(canvas.height) - top - bottom))
    }

    /// A place for every widget. Bars keep their own height, everything else shares what is left.
    private static func place(_ items: [Widget], _ tile: Tile, in area: CGRect, front: UUID?) -> [UUID: CGRect] {
        guard let first = items.first else { return [:] }
        let gap = tile.gap
        let ratio = min(0.9, max(0.1, tile.ratio))
        switch tile.kind {
        case .free: return [:]
        case .stack: return stack(items, in: area, gap)
        case .main:
            let count = min(max(1, tile.masters), items.count)
            guard items.count > count else { return stack(items, in: area, gap) }
            let (big, rest) = split(area, ratio, gap, down: !tile.beside)
            return stack(Array(items.dropFirst(count)), in: rest, gap).merging(stack(Array(items.prefix(count)), in: big, gap)) { $1 }
        case .centre:
            // Bars above and below, the big one between them.
            let count = min(max(1, tile.masters), items.count)
            let others = Array(items.dropFirst(count)), half = (others.count + 1) / 2
            guard !others.isEmpty else { return stack(items, in: area, gap) }
            let big = Array(items.prefix(count))
            guard others.count > 1 else {
                let (one, two) = split(area, ratio, gap, down: !tile.beside)
                return stack(big, in: one, gap).merging(stack(others, in: two, gap)) { $1 }
            }
            let size = (tile.beside ? area.width : area.height) - gap * 2, middle = size * ratio, side = (size - middle) / 2
            func strip(_ from: Double, _ long: Double) -> CGRect {
                tile.beside ? CGRect(x: area.minX + from, y: area.minY, width: long, height: area.height) : CGRect(x: area.minX, y: area.minY + from, width: area.width, height: long)
            }
            var out = stack(Array(others.prefix(half)), in: strip(0, side), gap)
            out.merge(stack(big, in: strip(side + gap, middle), gap)) { $1 }
            out.merge(stack(Array(others.dropFirst(half)), in: strip(side + middle + gap * 2, side), gap)) { $1 }
            return out
        case .rows:
            let rows = chunks(items, max(1, min(tile.columns, items.count)))
            let height = max(1, (area.height - gap * Double(rows.count - 1)) / Double(rows.count))
            var out: [UUID: CGRect] = [:]
            for (at, row) in rows.enumerated() {
                let width = max(1, (area.width - gap * Double(row.count - 1)) / Double(max(1, row.count)))
                for (n, item) in row.enumerated() { out[item.id] = CGRect(x: area.minX + Double(n) * (width + gap), y: area.minY + Double(at) * (height + gap), width: width, height: height) }
            }
            return out
        case .whirl:
            // Every split goes to the next side, so it winds inwards.
            var out: [UUID: CGRect] = [:], left = area
            for (at, item) in items.enumerated() {
                if at == items.count - 1 { out[item.id] = left; break }
                let down = at % 2 == 0, late = at % 4 >= 2
                let (one, two) = split(left, late ? 1 - ratio : ratio, gap, down: down)
                (out[item.id], left) = late ? (two, one) : (one, two)
            }
            return out
        case .deck:
            let big = items.first { $0.id == front } ?? first
            let others = items.filter { $0.id != big.id }
            guard !others.isEmpty else { return [big.id: area] }
            let stick = min(tile.cards, max(4, area.height * 0.5 / Double(others.count)))
            let height = max(40, area.height - stick * Double(others.count))
            var out = [big.id: CGRect(x: area.minX, y: area.minY, width: area.width, height: height)]
            for (at, item) in others.enumerated() {
                let inset = Double(at + 1) * 5
                out[item.id] = CGRect(x: area.minX + inset, y: area.minY + stick * Double(at + 1), width: max(20, area.width - inset * 2), height: height)
            }
            return out
        case .zoom:
            let big = items.first { $0.id == front } ?? first
            let others = items.filter { $0.id != big.id }
            var grid = tile
            (grid.kind, grid.smart) = (.grid, false)
            var out = place(others, grid, in: area, front: nil)
            let part = others.isEmpty ? 1 : max(0.5, ratio + 0.2)
            out[big.id] = area.insetBy(dx: area.width * (1 - min(1, part)) / 2, dy: area.height * (1 - min(1, part)) / 2)
            return out
        case .columns: return across(chunks(items, max(1, min(tile.columns, items.count))), in: area, gap)
        case .grid:
            let wide = Int(Double(items.count).squareRoot().rounded(.up)), rows = (items.count + wide - 1) / wide
            let height = max(1, (area.height - gap * Double(rows - 1)) / Double(rows))
            var out: [UUID: CGRect] = [:]
            for row in 0..<rows {
                let line = items[(row * wide)..<min(items.count, (row + 1) * wide)]
                let width = max(1, (area.width - gap * Double(line.count - 1)) / Double(line.count))
                for (at, item) in line.enumerated() {
                    out[item.id] = CGRect(x: area.minX + Double(at) * (width + gap), y: area.minY + Double(row) * (height + gap), width: width, height: height)
                }
            }
            return out
        case .spiral:
            var out: [UUID: CGRect] = [:], left = area
            for (at, item) in items.enumerated() {
                if at == items.count - 1 { out[item.id] = left; break }
                let down = left.height >= left.width
                var part = ratio
                if down, let own = item.tileHeight { part = min(0.8, own / max(1, left.height - gap)) }
                (out[item.id], left) = split(left, part, gap, down: down)
            }
            return out
        case .strip:
            var out: [UUID: CGRect] = [:], x = area.minX
            for column in stripColumns(items) {
                let share = column.filter { $0.tileHeight == nil }.map(\.w).max() ?? 1
                let width = area.width * min(1, max(0.3, share))
                out.merge(stack(column, in: CGRect(x: x, y: area.minY, width: width, height: area.height), gap)) { $1 }
                x += width + gap
            }
            return out
        case .single, .tabs:
            // The bars stay where they are and the big widgets take turns in the space between them.
            guard let big = items.first(where: { $0.tileHeight == nil }) else { return stack(items, in: area, gap) }
            var out = stack(items.filter { $0.tileHeight != nil || $0.id == big.id }, in: area, gap)
            for item in items where item.tileHeight == nil { out[item.id] = out[big.id] }
            return out
        }
    }

    /// Bars join the next big widget, so a strip is made of whole columns.
    static func stripColumns(_ items: [Widget]) -> [[Widget]] {
        var columns: [[Widget]] = [], bars: [Widget] = []
        for item in items {
            bars.append(item)
            if item.tileHeight == nil { columns.append(bars); bars = [] }
        }
        if columns.isEmpty { return bars.isEmpty ? [] : [bars] }
        columns[columns.count - 1] += bars
        return columns
    }

    private static func chunks(_ items: [Widget], _ count: Int) -> [[Widget]] {
        (0..<count).map { Array(items[(items.count * $0 / count)..<(items.count * ($0 + 1) / count)]) }
    }
    private static func across(_ columns: [[Widget]], in area: CGRect, _ gap: Double) -> [UUID: CGRect] {
        let width = max(1, (area.width - gap * Double(columns.count - 1)) / Double(columns.count))
        return columns.enumerated().reduce(into: [:]) { out, column in
            out.merge(stack(column.element, in: CGRect(x: area.minX + Double(column.offset) * (width + gap), y: area.minY, width: width, height: area.height), gap)) { $1 }
        }
    }
    private static func split(_ rect: CGRect, _ ratio: Double, _ gap: Double, down: Bool) -> (CGRect, CGRect) {
        let whole = max(2, (down ? rect.height : rect.width) - gap), one = whole * ratio, two = whole - one
        return down
            ? (CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: one), CGRect(x: rect.minX, y: rect.minY + one + gap, width: rect.width, height: two))
            : (CGRect(x: rect.minX, y: rect.minY, width: one, height: rect.height), CGRect(x: rect.minX + one + gap, y: rect.minY, width: two, height: rect.height))
    }
    private static func stack(_ items: [Widget], in area: CGRect, _ gap: Double) -> [UUID: CGRect] {
        guard !items.isEmpty else { return [:] }
        let room = max(Double(items.count), area.height - gap * Double(items.count - 1))
        let fixed = items.reduce(0) { $0 + ($1.tileHeight ?? 0) }
        let loose = items.filter { $0.tileHeight == nil }
        let shares = max(0.01, loose.reduce(0) { $0 + max(0.05, $1.share) })
        // Big widgets keep a quarter of the space however many bars there are.
        let most = loose.isEmpty ? room : room * 0.75
        let shrink = fixed > most ? most / fixed : 1
        let left = max(0, room - fixed * shrink)
        var y = area.minY + (loose.isEmpty ? left / 2 : 0)
        return items.reduce(into: [:]) { out, item in
            let height = max(1, item.tileHeight.map { $0 * shrink } ?? left * max(0.05, item.share) / shares)
            out[item.id] = CGRect(x: area.minX, y: y, width: area.width, height: height)
            y += height + gap
        }
    }
}

/// Where you are looking on the endless canvas. `x` and `y` are the point in the middle of the screen.
struct Camera: Equatable {
    var x = 0.0, y = 0.0, zoom = 1.0

    func onScreen(_ point: CGPoint, _ screen: CGSize) -> CGPoint {
        CGPoint(x: (point.x - x) * zoom + screen.width / 2, y: (point.y - y) * zoom + screen.height / 2)
    }
    func onCanvas(_ point: CGPoint, _ screen: CGSize) -> CGPoint {
        CGPoint(x: (point.x - screen.width / 2) / zoom + x, y: (point.y - screen.height / 2) / zoom + y)
    }
    /// Zooms while the point under the fingers stays under the fingers.
    mutating func zoom(to new: Double, around point: CGPoint, _ screen: CGSize) {
        let held = onCanvas(point, screen)
        zoom = new
        x = held.x - (point.x - screen.width / 2) / new
        y = held.y - (point.y - screen.height / 2) / new
    }
    static func showing(_ rect: CGRect, _ screen: CGSize, most: Double = 1, least: Double = 0.02) -> Camera {
        let fit = min(screen.width / max(1, rect.width), screen.height / max(1, rect.height))
        return Camera(x: rect.midX, y: rect.midY, zoom: min(most, max(least, fit)))
    }
}

struct Motion: Codable, Equatable {
    enum Curve: String, Codable, CaseIterable, Identifiable {
        case smooth, snappy, bouncy, even, still, own
        var id: Self { self }
        var name: String { ["even": "steady", "still": "none", "own": "my own curve"][rawValue] ?? rawValue }
    }
    enum Turn: String, Codable, CaseIterable, Identifiable {
        case slide, fade, shrink, cube, tilt, blur, flip, grow, drop, door, cards
        var id: Self { self }
        var name: String { ["flip": "flip over", "drop": "fall away", "door": "like a door", "cards": "like a pile of cards"][rawValue] ?? rawValue }
    }
    var curve = Curve.smooth
    var speed = 1.0
    /// What a page does while it leaves.
    var pages = Turn.slide
    /// How far a button sinks when pressed.
    var press = 0.92
    /// Wobbly windows, for dragging widgets around.
    var wobble = 0.0
    /// Settings that follow something, times a second.
    var often = 15.0
    var bezier = Clip.hyprland
    /// Overrides how long the feel takes by itself.
    var moveSeconds: Double?
    /// One after another.
    var stagger = 0.0
    var off = false
    var forWidgets: [Play] = []
    var forButtons: [Play] = []
    var forRows: [Play] = []
    var forText: [Play] = []
    var forMessages: [Play] = []
    var forPlus: [Play] = []
    var forDots: [Play] = []
    var launcher: [Play] = [], lock: [Play] = [], popup: [Play] = [], ownMenu: [Play] = [], boot: [Play] = []
}

// MARK: - Doing things

enum ButtonAction: String, Codable, CaseIterable, Identifiable {
    case play, next, back, forward, rewind, shuffle, `repeat`, like, surprise, sleep
    case search, more, liked, recent, queue, emptyQueue
    case page, nextPage, previousPage, home, overview, drawer, nextWidget, previousWidget, zoomIn, zoomOut
    case tiling, theme, scheme, paint, desktop, moves, picture, setup, widget, mood, set, swap, undo, message, launcher, menu, lock, sound, customise
    var id: Self { self }

    enum Need { case nothing, page, amount, theme, setup, widget, text, scheme, desktop, moves, mood, set, swap, menu, sound }
    var need: Need {
        switch self {
        case .page, .drawer: .page
        case .forward, .rewind, .sleep: .amount
        case .theme: .theme
        case .setup: .setup
        case .widget: .widget
        case .message: .text
        case .scheme: .scheme
        case .desktop: .desktop
        case .moves: .moves
        case .mood: .mood
        case .set: .set
        case .swap: .swap
        case .menu: .menu
        case .sound: .sound
        default: .nothing
        }
    }
    var name: String {
        switch self {
        case .play: "play or pause"
        case .next: "next song"
        case .back: "previous song"
        case .forward: "skip ahead"
        case .rewind: "skip back"
        case .like: "like this song"
        case .surprise: "play a random liked song"
        case .sleep: "stop the music after a while"
        case .search: "show search results"
        case .more: "search more"
        case .liked: "show liked songs"
        case .recent: "show recently played"
        case .queue: "show up next"
        case .emptyQueue: "empty up next"
        case .page: "go to a page"
        case .nextPage: "next page"
        case .previousPage: "previous page"
        case .home: "go home"
        case .overview: "overview"
        case .drawer: "open or close a drawer"
        case .nextWidget: "next widget"
        case .previousWidget: "previous widget"
        case .zoomIn: "zoom in"
        case .zoomOut: "zoom out"
        case .tiling: "next tiling"
        case .theme: "change the theme"
        case .setup: "switch to a saved setup"
        case .scheme: "change the colours"
        case .paint: "colours from the song's cover"
        case .desktop: "change the desktop"
        case .moves: "change the animations"
        case .mood: "switch a look for a moment"
        case .picture: "next background picture"
        case .set: "change any setting"
        case .swap: "switch a setting back and forth"
        case .widget: "show or hide a widget"
        case .message: "show a message"
        case .launcher: "find anything"
        case .menu: "open a menu of mine"
        case .lock: "lock the screen"
        case .sound: "make a sound"
        default: rawValue
        }
    }
    var icon: String {
        switch self {
        case .play: "play.fill"
        case .next: "forward.fill"
        case .back: "backward.fill"
        case .forward: "goforward"
        case .rewind: "gobackward"
        case .shuffle: "shuffle"
        case .repeat: "repeat"
        case .like: "heart"
        case .surprise: "dice.fill"
        case .sleep: "moon.zzz.fill"
        case .more: "plus.magnifyingglass"
        case .emptyQueue: "text.badge.minus"
        case .page: "arrow.right"
        case .nextPage: "chevron.right"
        case .previousPage: "chevron.left"
        case .home: "house.fill"
        case .overview: "square.grid.3x3.fill"
        case .drawer: "tray.fill"
        case .nextWidget: "arrow.right.square"
        case .previousWidget: "arrow.left.square"
        case .zoomIn: "plus.magnifyingglass"
        case .zoomOut: "minus.magnifyingglass"
        case .tiling: "rectangle.split.2x2"
        case .theme: "paintpalette.fill"
        case .setup: "bookmark.fill"
        case .scheme: "swatchpalette.fill"
        case .paint: "eyedropper.halffull"
        case .desktop: "macwindow.on.rectangle"
        case .moves: "wand.and.stars"
        case .mood: "moon.stars"
        case .picture: "photo.on.rectangle.angled"
        case .set: "slider.horizontal.3"
        case .swap: "switch.2"
        case .widget: "eye"
        case .undo: "arrow.uturn.backward"
        case .message: "text.bubble.fill"
        case .customise: "paintbrush.fill"
        case .launcher: "text.magnifyingglass"
        case .menu: "circle.grid.2x2"
        case .lock: "lock.fill"
        case .sound: "bell.fill"
        case .search, .liked, .recent, .queue: Library(rawValue: rawValue)!.icon
        }
    }
}

/// One thing to do. Buttons, gestures and rules each hold a list of them.
struct Step: Codable, Equatable, Identifiable {
    var id = UUID()
    var action = ButtonAction.play
    var page = 0
    /// Seconds to skip, or minutes until the music stops.
    var amount = 15.0
    /// A theme, a saved setup or a message. An empty theme means the next one.
    var name = ""
    var target: UUID?
}

/// Like a key binding, for fingers.
struct Bind: Codable, Equatable, Identifiable {
    enum Touch: String, Codable, CaseIterable, Identifiable {
        case tap, doubleTap, hold, swipeLeft, swipeRight, swipeUp, swipeDown
        case twoTap, threeTap, threeLeft, threeRight, threeUp, threeDown
        case topLeft, topRight, bottomLeft, bottomRight, shake
        var id: Self { self }
        static let onWidget: [Touch] = [.tap, .doubleTap, .hold, .swipeLeft, .swipeRight, .swipeUp, .swipeDown]
        static let anywhere: [Touch] = allCases.filter { ![.tap, .swipeLeft, .swipeRight, .swipeUp, .swipeDown].contains($0) }
        var name: String {
            switch self {
            case .tap: "tap"
            case .doubleTap: "double tap"
            case .hold: "hold"
            case .swipeLeft: "swipe left"
            case .swipeRight: "swipe right"
            case .swipeUp: "swipe up"
            case .swipeDown: "swipe down"
            case .twoTap: "two-finger tap"
            case .threeTap: "three-finger tap"
            case .threeLeft: "three fingers left"
            case .threeRight: "three fingers right"
            case .threeUp: "three fingers up"
            case .threeDown: "three fingers down"
            case .topLeft: "tap the top left corner"
            case .topRight: "tap the top right corner"
            case .bottomLeft: "tap the bottom left corner"
            case .bottomRight: "tap the bottom right corner"
            case .shake: "shake the phone"
            }
        }
    }
    var id = UUID()
    var touch = Touch.doubleTap
    var steps = [Step()]
    /// Came with a ready-made desktop, and leaves with it.
    var extra = false
}

/// When this happens, do that.
struct Rule: Codable, Equatable, Identifiable {
    enum Moment: String, Codable, CaseIterable, Identifiable {
        case opens, starts, plays, pauses, youtube, soundcloud, liked, page, clock, charging, unplugged, lowBattery
        var id: Self { self }
        var name: String {
            switch self {
            case .opens: "the app opens"
            case .starts: "a new song starts"
            case .plays: "music plays"
            case .pauses: "music stops"
            case .youtube: "a YouTube song starts"
            case .soundcloud: "a SoundCloud song starts"
            case .clock: "the clock says"
            case .liked: "you like a song"
            case .page: "you go to a page"
            case .charging: "the phone is charging"
            case .unplugged: "the phone is unplugged"
            case .lowBattery: "the battery is under 20%"
            }
        }
    }
    var id = UUID()
    var on = true
    var when = Moment.starts
    var hour = 22, minute = 0
    /// Only for songs whose title or artist has this in it, or pages of this name.
    var about = ""
    var steps = [Step(action: .theme)]
}

/// One piece of a panel.
struct Module: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case button, song, artist, cover, lyric, played, left, progress, upNext, pages, tiling, clock, date, battery, gauge, bars, text, line, gap
        var id: Self { self }
        var name: String {
            ["song": "song title", "lyric": "line being sung", "played": "time played", "left": "time left", "progress": "progress line",
             "pages": "page switcher", "gap": "empty space that stretches", "upNext": "next song", "tiling": "name of the tiling", "bars": "dancing bars", "line": "a line between"][rawValue] ?? rawValue
        }
        var icon: String {
            ["button": "button.programmable", "song": "textformat", "artist": "person", "lyric": "quote.bubble", "played": "timer", "left": "timer",
             "progress": "minus", "pages": "rectangle.on.rectangle", "clock": "clock", "date": "calendar", "battery": "battery.75percent",
             "text": "character.cursor.ibeam", "gap": "arrow.left.and.right", "cover": "opticaldisc", "upNext": "text.line.last.and.arrowtriangle.forward",
             "tiling": "rectangle.split.2x2", "gauge": "gauge.with.needle", "bars": "waveform", "line": "line.diagonal"][rawValue]!
        }
    }
    var id = UUID()
    var kind = Kind.button
    var text = "text"
    var look = TextLook()
    var button = ButtonLook()
    var steps: [Step] = []
    var holdSteps: [Step] = []
    var width = 80.0
    /// Like ♪ {} or HH:mm. Empty is the usual way.
    var format = ""
    enum PagesShow: String, Choice {
        case numbers, dots, names, roman, kanji, lines, own
        static let said = ["names": "their names", "roman": "I II III", "kanji": "一 二 三", "own": "my own symbols"]
    }
    var pagesShow = PagesShow.numbers
    /// The open one, then the others.
    var pagesOwn = "● ○"
    var of = GaugeOf.battery
    var gauge = GaugeStyle.ring
    var surface = Surface()
}

extension Module.Kind {
    /// Which of the settings do something in this piece.
    var settings: [String] {
        switch self {
        case .text: ["text"]
        case .progress, .bars: ["width"]
        case .gauge: ["of", "gauge", "width", "format"]
        case .pages: ["pagesShow", "pagesOwn"]
        case .song, .artist, .lyric, .played, .left, .upNext, .tiling, .clock, .date, .battery: ["format"]
        case .button, .cover, .line, .gap: []
        }
    }
}

/// How the player itself behaves.
struct Habits: Codable, Equatable {
    enum Tap: String, Codable, CaseIterable, Identifiable {
        case from, only, add
        var id: Self { self }
        var name: String { ["from": "play it and the rest of the list", "only": "play only this song", "add": "add it to up next"][rawValue]! }
    }
    var tap = Tap.from
    var youtube = true
    var soundcloud = true
    /// Whose uploads SoundCloud is searched for.
    enum Uploads: String, Choice {
        case everyone, artists, fans
        static let said = ["artists": "artists only", "fans": "everybody else only"]
        func fits(_ track: Track) -> Bool { track.source == .youtube || self == .everyone || (self == .artists) == (track.by == nil) }
    }
    var uploads = Uploads.everyone
    /// Play another upload by the artist when a song cannot be played here.
    var otherUploads = true
    /// After those, anybody's upload of the very same recording.
    var anyUpload = true
    /// Seconds a song gets to start before something else is tried.
    var patience = 10.0
    var skipBroken = true
    /// Go on to the next song when one ends.
    var goOn = true
    /// "Previous" restarts the song once this many seconds have played.
    var restartAfter = 3.0
    var remember = 50
    var messages = true
    var messageSeconds = 4.0
    var awake = false
}
