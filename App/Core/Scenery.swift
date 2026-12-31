// Drawn backgrounds. Every line comes from three colours and a number, so any scheme fits and each number is another place. No views in here.
import Foundation

enum Scenery {
    /// Something to paint: lines through points, filled or drawn along, on a sheet that is 900 tall.
    struct Mark {
        var lines: [[CGPoint]]
        var fill: RGBA?
        /// The colour at the bottom, for a gradient.
        var fill2: RGBA?
        var stroke: RGBA?
        var width = 1.0
        var opacity = 1.0
        var round = false
    }
    static let height = 900.0

    /// The same number always draws the same place.
    struct Dice {
        private var state: UInt64
        init(_ seed: Double) {
            state = UInt64(min(1e6, abs(seed.isFinite ? seed : 0))) &* 7919 &+ 17
            // The first few throws of neighbouring numbers look alike.
            for _ in 0..<8 { _ = part() }
        }
        mutating func part() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double(state >> 33) / Double(1 << 31)
        }
        mutating func from(_ low: Double, _ high: Double) -> Double { low + part() * (high - low) }
        mutating func whole(_ low: Int, _ high: Int) -> Int { min(high, Int(from(Double(low), Double(high) + 0.999))) }
        mutating func says(_ chance: Double) -> Bool { part() < chance }
    }

    /// The three colours of a scheme that suit a place.
    static func colors(_ scene: Backdrop.Scene, _ p: Palette) -> (RGBA, RGBA, RGBA) {
        switch scene {
        case .blocks: (p.back, p.chosen, p.yellow)
        case .stairwell: (p.back, p.teal, p.light)
        case .carpet: (p.raised, p.red, p.yellow)
        case .space: (p.back, p.chosen, p.orange)
        case .poster: (p.back, p.red, p.text)
        case .kitchen: (p.back, p.teal, p.yellow)
        case .busStop: (p.back, p.blue, p.orange)
        case .courtyard: (p.back, p.blue, p.orange)
        }
    }

    static func draw(_ back: Backdrop, width: Double) -> [Mark] {
        var dice = Dice(back.seed)
        let wide = min(2400, max(300, width)), (a, b, c) = (back.color.faint(1), back.color2, back.color3)
        switch back.scene {
        case .blocks: return blocks(&dice, wide, a, b, c, back.lights)
        case .stairwell: return stairwell(&dice, wide, a, b, c)
        case .carpet: return carpet(&dice, wide, a, b, c)
        case .space: return space(&dice, wide, a, b, c)
        case .poster: return poster(&dice, wide, a, b, c)
        case .kitchen: return kitchen(&dice, wide, a, b, c, back.lights)
        case .busStop: return busStop(&dice, wide, a, b, c)
        case .courtyard: return courtyard(&dice, wide, a, b, c, back.lights)
        }
    }

    // MARK: Shapes

    private static let black = RGBA(0x000000), white = RGBA(0xffffff)
    private static func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
    private static func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> [CGPoint] { [p(x, y), p(x + w, y), p(x + w, y + h), p(x, y + h), p(x, y)] }
    private static func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, turn: Double = 0) -> [CGPoint] {
        (0...48).map { n in
            let angle = Double(n) / 48 * 2 * .pi, dx = cos(angle) * rx, dy = sin(angle) * ry
            return p(x + dx * cos(turn) - dy * sin(turn), y + dx * sin(turn) + dy * cos(turn))
        }
    }
    private static func gem(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> [CGPoint] { [p(x, y - h), p(x + w, y), p(x, y + h), p(x - w, y), p(x, y - h)] }

    // MARK: Places

    /// Panel blocks on a winter evening, with somebody still awake.
    private static func blocks(_ dice: inout Dice, _ wide: Double, _ a: RGBA, _ b: RGBA, _ c: RGBA, _ lights: Double) -> [Mark] {
        var out = [Mark(lines: [box(0, 0, wide, height)], fill: a, fill2: b)]
        for _ in 0..<70 { out.append(Mark(lines: [oval(dice.from(0, wide), dice.from(0, 380), 0.9, 0.9)], fill: white, opacity: dice.from(0.1, 0.5))) }
        let cold = c.mixed(RGBA(0x9fd0ff), 0.7), warm = c.mixed(RGBA(0xff8a3c), 0.45)
        for layer in 0..<3 {
            let near = Double(layer) / 2, cell = [13.0, 20, 31][layer], ground = [690.0, 765, 850][layer]
            let wall = a.mixed(b, 0.72 - near * 0.42).mixed(black, near * 0.28)
            let seam = wall.mixed(black, 0.24), glass = wall.mixed(black, 0.42), balcony = wall.mixed(white, 0.07)
            var x = dice.from(-120, -20)
            while x < wide + 10 {
                // Five floors without a lift, nine with one, or a tower.
                var floors = 9, columns = 5
                switch dice.whole(0, 5) {
                case 0: (floors, columns) = (5, dice.whole(9, 13))
                case 1, 2: (floors, columns) = (9, dice.whole(7, 10))
                case 3: (floors, columns) = (14, dice.whole(5, 6))
                case 4: (floors, columns) = (18, dice.whole(4, 5))
                default: (floors, columns) = (9, dice.whole(4, 6))
                }
                if layer == 2 { floors = min(12, floors) }
                let w = Double(columns) * cell, h = Double(floors) * cell * 1.12, y = ground - h
                let shade = wall.mixed(dice.says(0.5) ? white : black, dice.from(0, 0.05))
                out.append(Mark(lines: [box(x, y, w, height - y)], fill: shade))
                out.append(Mark(lines: [box(x, y - cell * 0.22, w, cell * 0.22)], fill: seam))
                // The lift's little house, and an aerial nobody took down.
                if floors > 5 {
                    let at = x + w * dice.from(0.2, 0.6), mast = at + cell * 0.4, top = y - cell * 0.9
                    out.append(Mark(lines: [box(at, top, cell * 1.6, cell * 0.8)], fill: seam))
                    out.append(Mark(lines: [[p(mast, top), p(mast, top - cell * 1.5)], [p(mast - cell * 0.4, top - cell * 1.3), p(mast + cell * 0.4, top - cell * 1.3)], [p(mast - cell * 0.25, top - cell), p(mast + cell * 0.25, top - cell)]], stroke: seam, width: 0.9 + near))
                }
                var seams: [[CGPoint]] = [], dark: [[CGPoint]] = [], rails: [[CGPoint]] = [], lit: [[[CGPoint]]] = Array(repeating: [], count: 4)
                for floor in 1..<floors { let at = y + Double(floor) * cell * 1.12; seams.append([p(x, at), p(x + w, at)]) }
                for column in 1..<columns { let at = x + Double(column) * cell; seams.append([p(at, y), p(at, y + h)]) }
                let stairs = dice.whole(1, 3)
                for column in 0..<columns {
                    let stair = column % 5 == stairs, hanging = !stair && (column + stairs) % 3 == 0
                    for floor in 0..<floors where !(stair && floor + 1 == floors) {
                        let left = x + Double(column) * cell, top = y + Double(floor) * cell * 1.12
                        // Stairs have their windows between the floors.
                        let ww = cell * (stair ? 0.3 : 0.56), wh = cell * (stair ? 0.5 : 0.54)
                        let window = box(left + (cell - ww) / 2, top + cell * (stair ? 0.62 : 0.26), ww, wh)
                        if dice.says(stair ? lights * 1.3 : lights) {
                            let throwing = dice.whole(0, 19)
                            lit[stair ? 1 : throwing < 11 ? 0 : throwing < 16 ? 1 : throwing < 18 ? 2 : 3].append(window)
                        } else { dark.append(window) }
                        if hanging { rails.append(box(left + cell * 0.08, top + cell * 0.62, cell * 0.84, cell * 0.4)) }
                    }
                }
                out.append(Mark(lines: seams, stroke: seam, width: 0.5 + near * 0.8))
                out.append(Mark(lines: dark, fill: glass))
                for (kind, windows) in lit.enumerated() where !windows.isEmpty {
                    out.append(Mark(lines: windows, fill: [c, warm, cold, c.mixed(white, 0.5)][kind], opacity: 0.62 + near * 0.33))
                }
                out.append(Mark(lines: rails, fill: balcony))
                x += w + cell * dice.from(0.6, 4)
            }
            // Air between the rows.
            out.append(Mark(lines: [box(0, ground - 300, wide, 420)], fill: b, opacity: 0.16 - near * 0.12))
        }
        let snow = b.mixed(white, 0.3).mixed(a, 0.35)
        out.append(Mark(lines: [[p(0, 846)] + (0...12).map { p(Double($0) / 12 * wide, 838 + sin(Double($0) * 0.9) * 6) } + [p(wide, height), p(0, height)]], fill: snow))
        out.append(Mark(lines: [[p(0, 872)] + (0...12).map { p(Double($0) / 12 * wide, 868 + sin(Double($0) * 0.7 + 2) * 5) } + [p(wide, height), p(0, height)]], fill: snow.mixed(a, 0.3)))
        let night = a.mixed(black, 0.45)
        for _ in 0..<max(2, Int(wide / 180)) {
            var twigs: [[CGPoint]] = []
            branch(&dice, &twigs, p(dice.from(10, wide - 10), 876), -90, dice.from(26, 42), 5)
            out.append(Mark(lines: twigs, stroke: night, width: 1.8, round: true))
        }
        let apart = 270.0, first = dice.from(40, 110)
        for n in 0..<Int(ceil(wide / apart)) {
            let x = first + Double(n) * apart
            for sag in [0.0, 12] { out.append(Mark(lines: [(0...12).map { let t = Double($0) / 12; return p(x + t * apart, 648 + sag + sin(t * .pi) * 24) }], stroke: night, width: 1.5)) }
            for ring in 0..<9 { out.append(Mark(lines: [oval(x + 58, 628, 150 - Double(ring) * 16, 150 - Double(ring) * 16)], fill: c, opacity: 0.035)) }
            out.append(Mark(lines: [oval(x + 58, 880, 120, 13)], fill: c, opacity: 0.16))
            out.append(Mark(lines: [[p(x, 890), p(x, 640), p(x + 5, 627), p(x + 18, 622), p(x + 56, 622)]], stroke: night, width: 4.5, round: true))
            out.append(Mark(lines: [box(x + 45, 620, 26, 6)], fill: c.mixed(white, 0.3)))
        }
        return out
    }
    private static func branch(_ dice: inout Dice, _ out: inout [[CGPoint]], _ from: CGPoint, _ angle: Double, _ size: Double, _ left: Int) {
        let to = p(from.x + cos(angle * .pi / 180) * size, from.y + sin(angle * .pi / 180) * size)
        out.append([from, to])
        guard left > 0 else { return }
        for side in [-1.0, 1] {
            let turn = side * dice.from(12, 34), shrink = dice.from(0.66, 0.84)
            branch(&dice, &out, to, angle + turn, size * shrink, left - 1)
        }
    }

    /// Whitewash above, oil paint below, and the line somebody drew between them by hand.
    private static func stairwell(_ dice: inout Dice, _ wide: Double, _ a: RGBA, _ b: RGBA, _ c: RGBA) -> [Mark] {
        let wall = c.mixed(white, 0.12)
        var out = [Mark(lines: [box(0, 0, wide, height)], fill: wall, fill2: c.mixed(black, 0.2))]
        // Where the plaster came off.
        for _ in 0..<dice.whole(3, 6) {
            let x = dice.from(0, wide), y = dice.from(20, 380)
            var patch: [CGPoint] = []
            for n in 0..<13 { let angle = Double(n) / 13 * 2 * .pi, far = dice.from(12, 46); patch.append(p(x + cos(angle) * far * 1.4, y + sin(angle) * far)) }
            out.append(Mark(lines: [patch + [patch[0]]], fill: c.mixed(black, 0.3), opacity: 0.5))
        }
        var edge: [CGPoint] = []
        for n in 0...12 { edge.append(p(Double(n) / 12 * wide, 452 + dice.from(-3, 3))) }
        out.append(Mark(lines: [edge + [p(wide, height), p(0, height)]], fill: b.mixed(white, 0.08), fill2: b.mixed(black, 0.18)))
        out.append(Mark(lines: [edge], stroke: b.mixed(black, 0.45), width: 9))
        for _ in 0..<6 {
            var at = p(dice.from(0, wide), dice.from(0, 500)), crack = [at]
            for _ in 0..<dice.whole(5, 11) { at = p(at.x + dice.from(-18, 18), at.y + dice.from(8, 36)); crack.append(at) }
            out.append(Mark(lines: [crack], stroke: a, width: 1.3, opacity: 0.4))
        }
        // The window half a floor up, with the evening behind it.
        let side = dice.says(0.5), wx = side ? 40.0 : wide - 200
        out.append(Mark(lines: [box(wx - 10, 90, 180, 250)], fill: b.mixed(black, 0.3)))
        out.append(Mark(lines: [box(wx, 100, 160, 230)], fill: a.mixed(b, 0.4), fill2: a.mixed(c, 0.35)))
        out.append(Mark(lines: [[p(wx + 104, 100), p(wx + 104, 330)], [p(wx, 170), p(wx + 104, 170)]], stroke: b.mixed(black, 0.3), width: 8))
        out.append(Mark(lines: [box(wx - 18, 338, 196, 12)], fill: wall.mixed(black, 0.25)))
        // Letter boxes, one of them always open.
        let left = side ? max(16, wide - 260) : 28.0, metal = b.mixed(a, 0.35), open = dice.whole(0, 7)
        for n in 0..<8 {
            let x = left + Double(n % 4) * 58, y = 500 + Double(n / 4) * 84
            out.append(Mark(lines: [box(x, y, 54, 80)], fill: n == open ? a : metal, stroke: a, width: 2))
            if n == open { out.append(Mark(lines: [[p(x, y), p(x - 16, y + 8), p(x - 16, y + 88), p(x, y + 80), p(x, y)]], fill: metal.mixed(white, 0.1), stroke: a, width: 1.5)) } else {
                out.append(Mark(lines: [46.0, 54, 62].map { [p(x + 11, y + $0), p(x + 43, y + $0)] }, stroke: a, width: 2.4, opacity: 0.7))
                out.append(Mark(lines: [box(x + 18, y + 12, 18, 13)], fill: c.mixed(white, 0.2), opacity: 0.8))
            }
        }
        // A radiator that is either off or far too hot.
        let ribs = side ? 40.0 : wide - 170
        for n in 0..<9 { out.append(Mark(lines: [box(ribs + Double(n) * 15, 690, 12, 104)], fill: wall.mixed(black, 0.08), stroke: b.mixed(black, 0.4), width: 1.4)) }
        out.append(Mark(lines: [[p(ribs - 24, 706), p(ribs + 136, 706)], [p(ribs - 24, 780), p(ribs + 136, 780)]], stroke: wall.mixed(black, 0.2), width: 5))
        // The floor, tiled twice and never the same.
        out.append(Mark(lines: [box(0, 820, wide, 80)], fill: c.mixed(a, 0.35)))
        var tiles: [[CGPoint]] = []
        for n in 0...Int(wide / 44) { for row in 0..<2 where (n + row) % 2 == 0 { tiles.append(box(Double(n) * 44, 820 + Double(row) * 40, 44, 40)) } }
        out.append(Mark(lines: tiles, fill: b.mixed(a, 0.55)))
        out.append(Mark(lines: [box(0, 813, wide, 8)], fill: a.mixed(black, 0.2)))
        return out
    }

    /// The one that hung over the sofa and kept the wall warm.
    private static func carpet(_ dice: inout Dice, _ wide: Double, _ a: RGBA, _ b: RGBA, _ c: RGBA) -> [Mark] {
        var out = [Mark(lines: [box(0, 0, wide, height)], fill: a)]
        let deep = a.mixed(black, 0.5), soft = a.mixed(c, 0.35)
        // Frames inside frames, each with its own little pattern.
        for (inset, width, color) in [(0.0, 16.0, deep), (16, 5, c), (21, 40, b), (61, 5, c), (66, 14, deep), (80, 4, soft)] {
            let i = inset + width / 2
            out.append(Mark(lines: [box(i, i, wide - i * 2, height - i * 2)], stroke: color, width: width))
        }
        var edge: [[CGPoint]] = [], hearts: [[CGPoint]] = []
        func along(_ x: Double, _ y: Double) { edge.append(gem(x, y, 14, 14)); hearts.append(gem(x, y, 6, 6)) }
        let over = max(4, Int((wide - 82) / 41)), down = Int((height - 82) / 41)
        for n in 0...over { let x = 41 + Double(n) / Double(over) * (wide - 82); along(x, 41); along(x, height - 41) }
        for n in 1..<down { let y = 41 + Double(n) / Double(down) * (height - 82); along(41, y); along(wide - 41, y) }
        out.append(Mark(lines: edge, fill: c))
        out.append(Mark(lines: hearts, fill: a))
        let rings = dice.whole(5, 8), middle = wide / 2, colors = [deep, c, b, a, soft, deep, c, a]
        // Woven, so every slope is a staircase.
        func stepped(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> [CGPoint] {
            let n = 9, dx = w / Double(n), dy = h / Double(n)
            var at = p(x, y - h), all = [at]
            for (sx, sy, flat) in [(1.0, 1.0, true), (-1, 1, false), (-1, -1, true), (1, -1, false)] {
                for _ in 0..<n {
                    if flat { at.x += dx * sx; all.append(at); at.y += dy * sy } else { at.y += dy * sy; all.append(at); at.x += dx * sx }
                    all.append(at)
                }
            }
            return all
        }
        let half = min(300, middle - 100)
        let places = [(height / 2, 1.0), (height / 2 - 268, 0.5), (height / 2 + 268, 0.5)]
        for (at, place) in places.enumerated() {
            for ring in 0..<rings {
                let part = place.1 * (1 - Double(ring) / Double(rings))
                out.append(Mark(lines: [stepped(middle, place.0, half * part, 176 * part)], fill: colors[(ring + min(at, 1)) % colors.count]))
            }
        }
        var stars: [[CGPoint]] = []
        let chance = dice.from(0.55, 0.95), columns = max(3, Int((wide - 180) / 62)), rows = 11
        for column in 0..<columns {
            for row in 0..<rows {
                let x = 118 + Double(column) / Double(max(1, columns - 1)) * (wide - 236), y = 122 + Double(row) / Double(rows - 1) * (height - 244)
                let free = places.allSatisfy { abs(x - middle) / (half * $0.1) + abs(y - $0.0) / (176 * $0.1) > 1.2 }
                // Mirrored, like everything on a carpet.
                let pick = (min(column, columns - 1 - column) * 7 + min(row, rows - 1 - row) * 3) % 5
                if free, Double(pick) / 5 < chance { stars += [gem(x, y, 5, 17), gem(x, y, 17, 5)] }
            }
        }
        out.append(Mark(lines: stars, fill: c, opacity: 0.8))
        out.append(Mark(lines: stride(from: 0.0, to: height, by: 3).map { [p(0, $0), p(wide, $0)] }, stroke: black, width: 0.9, opacity: 0.22))
        return out
    }

    /// The future as it was promised.
    private static func space(_ dice: inout Dice, _ wide: Double, _ a: RGBA, _ b: RGBA, _ c: RGBA) -> [Mark] {
        let light = c.mixed(white, 0.7)
        var out = [Mark(lines: [box(0, 0, wide, height)], fill: a, fill2: b)]
        for (size, count) in [(0.7, 110), (1.2, 45), (1.8, 14)] {
            var stars: [[CGPoint]] = []
            for _ in 0..<count { stars.append(gem(dice.from(0, wide), dice.from(0, 780), size * 1.3, size * 1.3)) }
            out.append(Mark(lines: stars, fill: light))
        }
        let r = dice.from(90, 125), x = wide * dice.from(0.55, 0.7), y = dice.from(300, 400)
        out.append(Mark(lines: [oval(x, y, r, r)], fill: c, fill2: b.mixed(a, 0.6)))
        for n in 1..<6 {
            let up = y - r + r * 2 * Double(n) / 6 + dice.from(-5, 5), half = sqrt(max(0, r * r - (up - y) * (up - y)))
            out.append(Mark(lines: [[p(x - half, up), p(x + half, up)]], stroke: a, width: dice.from(2, 9), opacity: 0.35))
        }
        for n in 0..<4 {
            let far = r * (1.5 + Double(n) * 0.42)
            out.append(Mark(lines: [oval(x, y, far, far * 0.3, turn: -0.31)], stroke: light, width: n == 0 ? 3 : 0.9, opacity: 0.75 - Double(n) * 0.15))
        }
        // Beep, beep.
        let sx = wide * dice.from(0.24, 0.36), sy = dice.from(130, 200)
        func turned(_ dx: Double, _ dy: Double) -> CGPoint { p(sx + dx * cos(0.42) - dy * sin(0.42), sy + dx * sin(0.42) + dy * cos(0.42)) }
        out.append(Mark(lines: [[turned(-8, -10), turned(-90, -36)], [turned(-10, -3), turned(-96, -11)], [turned(-10, 5), turned(-96, 16)], [turned(-7, 11), turned(-88, 42)]], stroke: light, width: 2))
        out.append(Mark(lines: [oval(sx, sy, 15, 15)], fill: light))
        out.append(Mark(lines: [oval(sx + 4, sy - 4, 5, 5)], fill: c))
        var hills = [p(0, height)]
        for n in 0...8 { hills.append(p(Double(n) / 8 * wide, dice.from(735, 805))) }
        out.append(Mark(lines: [hills + [p(wide, height)]], fill: a.mixed(b, 0.35)))
        out.append(Mark(lines: [[p(0, height)] + (0...16).map { p(Double($0) / 16 * wide, 846 + sin(Double($0) * 0.5) * 14) } + [p(wide, height)]], fill: a.mixed(black, 0.35)))
        // A mast listening to all of it.
        let mast = wide * dice.from(0.16, 0.4), steel = a.mixed(black, 0.5)
        out.append(Mark(lines: [[p(mast - 46, 850), p(mast, 560), p(mast + 46, 850)], [p(mast - 33, 780), p(mast + 33, 780)], [p(mast - 22, 710), p(mast + 22, 710)], [p(mast - 11, 640), p(mast + 11, 640)]], stroke: steel, width: 5))
        let dish = (0...16).map { n -> CGPoint in let t = Double(n) / 16 * .pi - 0.75; return p(mast + 8 + cos(t + .pi / 2) * -52, 556 + sin(t + .pi / 2) * 52) }
        out.append(Mark(lines: [dish], fill: light.mixed(a, 0.45)))
        out.append(Mark(lines: [oval(mast + 34, 540, 5, 5)], fill: c))
        return out
    }

    /// Flat colour, hard corners, everything leaning forward.
    private static func poster(_ dice: inout Dice, _ wide: Double, _ a: RGBA, _ b: RGBA, _ c: RGBA) -> [Mark] {
        var out = [Mark(lines: [box(0, 0, wide, height)], fill: a)]
        let x = wide * dice.from(0.58, 0.8), y = dice.from(300, 420), turn = dice.from(0, 20), r = dice.from(105, 145)
        for n in stride(from: 0, to: 18, by: 2) {
            func point(_ angle: Double) -> CGPoint { p(x + cos((angle + turn) * .pi / 180) * 2400, y + sin((angle + turn) * .pi / 180) * 2400) }
            out.append(Mark(lines: [[p(x, y), point(Double(n) * 20), point(Double(n) * 20 + 20), p(x, y)]], fill: a.mixed(b, 0.2), opacity: 0.6))
        }
        out.append(Mark(lines: [oval(x, y, r, r)], fill: b))
        out.append(Mark(lines: [oval(x, y, r + 24, r + 24)], stroke: c, width: 9))
        func leaning(_ left: Double, _ top: Double, _ w: Double, _ h: Double) -> [CGPoint] {
            box(left, top, w, h).map { q in
                let dx = q.x - wide / 2, dy = q.y - 450, t = -0.42
                return p(wide / 2 + dx * cos(t) - dy * sin(t), 450 + dx * sin(t) + dy * cos(t))
            }
        }
        let bar = dice.from(500, 570)
        out.append(Mark(lines: [leaning(-500, bar, wide + 1000, 62)], fill: c))
        out.append(Mark(lines: [leaning(-500, bar + 78, wide + 380, 18)], fill: b))
        out.append(Mark(lines: [leaning(wide * 0.2, -400, 40, 400 + bar)], fill: c))
        // Chimneys, and what comes out of them.
        for n in 0..<4 {
            let left = 26 + Double(n) * 80, top = dice.from(600, 710)
            out.append(Mark(lines: [[p(left, height), p(left + 9, top), p(left + 33, top), p(left + 42, height)]], fill: c))
            out.append(Mark(lines: [[p(left + 9, top + 22), p(left + 34, top + 22)]], stroke: b, width: 12))
            for puff in 0..<3 { out.append(Mark(lines: [oval(left + 24 + Double(puff) * 24, top - 20 - Double(puff) * 26, 13 + Double(puff) * 8, 13 + Double(puff) * 8)], fill: a.mixed(c, 0.24 - Double(puff) * 0.06))) }
        }
        return out
    }

    /// Two in the morning, the kettle is on.
    private static func kitchen(_ dice: inout Dice, _ wide: Double, _ a: RGBA, _ b: RGBA, _ c: RGBA, _ lights: Double) -> [Mark] {
        let wall = b.mixed(a, 0.35), wood = c.mixed(black, 0.62), frame = c.mixed(white, 0.35).mixed(a, 0.3)
        var out = [Mark(lines: [box(0, 0, wide, height)], fill: wall.mixed(a, 0.3), fill2: wall)]
        // Wallpaper with the same little flower a thousand times.
        var stems: [[CGPoint]] = [], petals: [[CGPoint]] = []
        for column in 0...Int(wide / 46) { for row in 0..<16 {
            let x = Double(column) * 46 + (row % 2 == 0 ? 10 : 33), y = 24 + Double(row) * 46
            stems.append([p(x, y), p(x - 3, y + 14)])
            petals.append(gem(x, y - 3, 5, 7))
        } }
        out.append(Mark(lines: stems, stroke: c, width: 1.2, opacity: 0.14))
        out.append(Mark(lines: petals, fill: c, opacity: 0.16))
        // The window, and everybody else who is awake.
        let w = min(330 + max(0, wide - 500) * 0.25, wide * 0.7), x = (wide - w) / 2 + dice.from(-20, 20), y = 120.0, h = 330.0
        out.append(Mark(lines: [box(x - 14, y - 14, w + 28, h + 28)], fill: frame))
        out.append(Mark(lines: [box(x, y, w, h)], fill: a.mixed(black, 0.3), fill2: b.mixed(a, 0.35)))
        var at = x
        while at < x + w - 4 {
            let bw = min(dice.from(60, 120), x + w - at), top = y + dice.from(70, 190)
            out.append(Mark(lines: [box(at, top, bw, y + h - top)], fill: a.mixed(black, dice.from(0.3, 0.5))))
            var lit: [[CGPoint]] = [], dark: [[CGPoint]] = []
            for column in 0..<max(1, Int((bw - 8) / 14)) { for row in 0..<Int((y + h - top - 10) / 17) {
                let pane = box(at + 7 + Double(column) * 14, top + 9 + Double(row) * 17, 7, 8)
                if dice.says(lights) { lit.append(pane) } else { dark.append(pane) }
            } }
            out.append(Mark(lines: dark, fill: a.mixed(black, 0.6)))
            if !lit.isEmpty { out.append(Mark(lines: lit, fill: c, opacity: 0.85)) }
            at += bw
        }
        out.append(Mark(lines: [[p(x + w * 0.64, y), p(x + w * 0.64, y + h)], [p(x, y + 84), p(x + w * 0.64, y + 84)]], stroke: frame, width: 11))
        out.append(Mark(lines: [box(x - 30, y + h + 12, w + 60, 16)], fill: frame.mixed(white, 0.12)))
        // Lace curtains, pulled aside.
        for side in [-1.0, 1] {
            let edge = side < 0 ? x - 24 : x + w + 24, inner = edge - side * w * 0.32
            out.append(Mark(lines: [[p(edge, y - 30), p(inner, y - 30)] + (0...8).map { let t = Double($0) / 8; return p(inner + (edge - side * 34 - inner) * t * t, y - 30 + t * (h + 10)) } + [p(edge, y + h - 20)]], fill: c.mixed(white, 0.7), opacity: 0.22))
        }
        out.append(Mark(lines: [[p(x - 46, y - 32), p(x + w + 46, y - 32)]], stroke: wood, width: 7, round: true))
        // A plant that lives on tea leaves.
        let pot = x + w * dice.from(0.72, 0.86), sill = y + h + 12
        var leaves: [[CGPoint]] = []
        for _ in 0..<11 { let angle = dice.from(-2.7, -0.4), far = dice.from(26, 62); leaves.append(oval(pot + cos(angle) * far * 0.7, sill - 38 + sin(angle) * far, 13, 6, turn: angle)) }
        out.append(Mark(lines: leaves, fill: RGBA(0x6f9a6a).mixed(b, 0.4)))
        out.append(Mark(lines: [[p(pot - 22, sill - 38), p(pot + 22, sill - 38), p(pot + 15, sill), p(pot - 15, sill), p(pot - 22, sill - 38)]], fill: wood.mixed(c, 0.3)))
        // The lamp under its cloth shade, and its circle of light.
        let lamp = wide * dice.from(0.42, 0.58)
        for ring in 0..<10 { out.append(Mark(lines: [oval(lamp, 640, 400 - Double(ring) * 36, 260 - Double(ring) * 23)], fill: c, opacity: 0.034)) }
        out.append(Mark(lines: [[p(lamp, 0), p(lamp, 520)]], stroke: a.mixed(black, 0.5), width: 3))
        out.append(Mark(lines: [[p(lamp - 26, 520), p(lamp + 26, 520), p(lamp + 92, 588), p(lamp - 92, 588), p(lamp - 26, 520)]], fill: c, fill2: c.mixed(white, 0.4)))
        out.append(Mark(lines: (0...22).map { let fx = lamp - 90 + Double($0) * 180 / 22; return [p(fx, 588), p(fx, 602)] }, stroke: c.mixed(black, 0.2), width: 2))
        // The table, in its oilcloth.
        out.append(Mark(lines: [[p(0, 770), p(wide, 770), p(wide, height), p(0, height)]], fill: c.mixed(white, 0.45).mixed(b, 0.35)))
        var checks: [[CGPoint]] = []
        for n in 0...Int(wide / 34) { for row in 0..<4 where (n + row) % 2 == 0 { checks.append(box(Double(n) * 34, 770 + Double(row) * 34, 34, 34)) } }
        out.append(Mark(lines: checks, fill: b.mixed(c, 0.2), opacity: 0.5))
        out.append(Mark(lines: [box(0, 764, wide, 9)], fill: c.mixed(white, 0.6).mixed(b, 0.25)))
        // Tea in a glass with a metal holder. The spoon stays in.
        let tea = lamp - 78
        out.append(Mark(lines: [[p(tea + 9, 768), p(tea + 25, 676)]], stroke: white.mixed(b, 0.25), width: 3.5, round: true))
        out.append(Mark(lines: [box(tea - 19, 700, 38, 92)], fill: white, opacity: 0.2))
        out.append(Mark(lines: [box(tea - 17, 716, 34, 74)], fill: RGBA(0xb4501e).mixed(c, 0.25), opacity: 0.92))
        out.append(Mark(lines: [box(tea - 22, 742, 44, 52), oval(tea + 32, 766, 13, 17)], stroke: white.mixed(b, 0.35), width: 5))
        out.append(Mark(lines: (0..<4).map { gem(tea - 13.5 + Double($0) * 9, 768, 4, 15) }, fill: white.mixed(b, 0.35)))
        for n in 0..<2 { out.append(Mark(lines: [(0...12).map { let t = Double($0) / 12; return p(tea - 8 + Double(n) * 13 + sin(t * 6 + Double(n)) * 6, 690 - t * 62) }], stroke: white, width: 3, opacity: 0.13, round: true)) }
        // The kettle, enamelled, with a poppy on it.
        let pan = lamp + 82, enamel = b.mixed(white, 0.35)
        out.append(Mark(lines: [[p(pan - 46, 742), p(pan - 86, 706), p(pan - 76, 700), p(pan - 38, 722)]], fill: enamel.mixed(black, 0.12)))
        out.append(Mark(lines: [(0...16).map { let t = Double($0) / 16 * .pi; return p(pan - cos(t) * 44, 716 - sin(t) * 62) }], stroke: a.mixed(black, 0.4), width: 7, round: true))
        out.append(Mark(lines: [[p(pan - 40, 704), p(pan + 40, 704), p(pan + 60, 796), p(pan - 60, 796), p(pan - 40, 704)]], fill: enamel, fill2: enamel.mixed(black, 0.25)))
        out.append(Mark(lines: [box(pan - 42, 698, 84, 8), oval(pan, 691, 8, 8)], fill: a.mixed(black, 0.4)))
        out.append(Mark(lines: [oval(pan - 9, 748, 13, 12), oval(pan + 10, 746, 13, 12), oval(pan, 758, 13, 11)], fill: RGBA(0xd2453a).mixed(c, 0.2)))
        out.append(Mark(lines: [oval(pan, 750, 5, 5)], fill: a.mixed(black, 0.5)))
        return out
    }

    /// The last one went at 23:40, says a woman who is also waiting.
    private static func busStop(_ dice: inout Dice, _ wide: Double, _ a: RGBA, _ b: RGBA, _ c: RGBA) -> [Mark] {
        var out = [Mark(lines: [box(0, 0, wide, height)], fill: a, fill2: b.mixed(c, 0.22))]
        for _ in 0..<60 { out.append(Mark(lines: [oval(dice.from(0, wide), dice.from(0, 420), 0.9, 0.9)], fill: white, opacity: dice.from(0.1, 0.5))) }
        for (base, up, part) in [(640.0, 40.0, 0.35), (668, 22, 0.55)] {
            var hills = [p(0, 760)]
            for n in 0...10 { hills.append(p(Double(n) / 10 * wide, base - dice.from(0, up))) }
            out.append(Mark(lines: [hills + [p(wide, 760)]], fill: b.mixed(a, part)))
        }
        // Wires on their way to somewhere else.
        let steel = a.mixed(black, 0.35), apart = 260.0, first = dice.from(20, 90)
        for n in -1...Int(wide / apart) + 1 {
            let x = first + Double(n) * apart
            out.append(Mark(lines: [[p(x - 17, 676), p(x, 470), p(x + 17, 676)], [p(x - 11, 610), p(x + 11, 610)], [p(x - 34, 500), p(x + 34, 500)], [p(x - 26, 524), p(x + 26, 524)]], stroke: steel, width: 2.2))
            for (arm, up) in [(-34.0, 500.0), (34, 500), (-26, 524), (26, 524)] { out.append(Mark(lines: [(0...12).map { let t = Double($0) / 12; return p(x + arm + t * apart, up + sin(t * .pi) * 34) }], stroke: steel, width: 0.9)) }
        }
        let ground = b.mixed(a, 0.6)
        out.append(Mark(lines: [box(0, 676, wide, 224)], fill: ground, fill2: ground.mixed(black, 0.3)))
        out.append(Mark(lines: [[p(0, 822), p(wide, 806), p(wide, 868), p(0, 888)]], fill: a.mixed(black, 0.4)))
        out.append(Mark(lines: stride(from: 10.0, to: wide, by: 90).map { [p($0, 855 - $0 / wide * 18), p($0 + 44, 855 - ($0 + 44) / wide * 18)] }, stroke: c.mixed(white, 0.3), width: 4, opacity: 0.55))
        // Concrete that wanted to be a wave, with a mosaic nobody ordered twice.
        let w = min(330, wide - 60), x = (wide - w) / 2 + dice.from(-14, 14), floor = 796.0, roof = 560.0, stone = c.mixed(white, 0.4).mixed(b, 0.42)
        out.append(Mark(lines: [box(x - 14, floor, w + 28, 16)], fill: stone.mixed(black, 0.4)))
        out.append(Mark(lines: [box(x + 14, roof, w - 28, floor - roof)], fill: stone.mixed(black, 0.34)))
        let size = 11.0, columns = Int((w - 36) / size), rows = Int((floor - roof - 60) / size), middle = Double(columns) / 2, sun = dice.from(0.42, 0.6) * Double(rows)
        let tones = [c, c.mixed(RGBA(0xe04a34), 0.6), b.mixed(white, 0.35), b.mixed(RGBA(0x3f8fd0), 0.55), stone.mixed(white, 0.4)]
        var tiles: [[[CGPoint]]] = Array(repeating: [], count: tones.count)
        for column in 0..<columns { for row in 0..<rows {
            let dx = Double(column) + 0.5 - middle, dy = Double(row) + 0.5 - sun, far = sqrt(dx * dx + dy * dy)
            let ray = Int((atan2(dy, dx) + .pi) / (2 * .pi) * 24) % 2 == 0
            var tone = far < 3.4 ? 0 : far < 4.6 ? 1 : ray && far < 11 ? 0 : 3
            if Double(row) > Double(rows) - 3 + sin(Double(column) * 0.8) * 1.2 { tone = 2 }
            if dice.says(0.07) { tone = 4 }
            // Some of them fell off.
            if !dice.says(0.05) { tiles[tone].append(box(x + 18 + Double(column) * size, roof + 26 + Double(row) * size, size - 1.4, size - 1.4)) }
        } }
        for (tone, all) in tiles.enumerated() where !all.isEmpty { out.append(Mark(lines: all, fill: tones[tone])) }
        for side in [x, x + w - 22] { out.append(Mark(lines: [box(side, roof - 6, 22, floor - roof + 6)], fill: stone, fill2: stone.mixed(black, 0.3))) }
        let waves = (0...30).map { let t = Double($0) / 30; return p(x - 26 + t * (w + 52), roof - 14 - abs(sin(t * .pi * 3)) * 40) }
        out.append(Mark(lines: [waves + [p(x + w + 26, roof + 6), p(x - 26, roof + 6)]], fill: stone.mixed(white, 0.15), fill2: stone.mixed(black, 0.1)))
        out.append(Mark(lines: [box(x + 34, 752, w - 68, 9)] + [0.2, 0.5, 0.8].map { box(x + w * $0 - 5, 760, 10, 36) }, fill: a.mixed(black, 0.45)))
        // The sign, and one lamp for the whole road.
        let sign = x + w + 14 < wide - 40 ? x + w + 30 : x + w - 46
        out.append(Mark(lines: [[p(sign, 812), p(sign, 610)]], stroke: steel, width: 5))
        out.append(Mark(lines: [box(sign - 19, 596, 38, 48)], fill: c, stroke: a, width: 2))
        out.append(Mark(lines: [box(sign - 11, 606, 22, 17), box(sign - 9, 623, 5, 5), box(sign + 4, 623, 5, 5)], fill: a))
        let pole = max(26, x - 24)
        for ring in 0..<10 { out.append(Mark(lines: [oval(pole + 62, 470, 230 - Double(ring) * 22, 230 - Double(ring) * 22)], fill: c, opacity: 0.032)) }
        out.append(Mark(lines: [oval(pole + 62, 806, 170, 15)], fill: c, opacity: 0.18))
        out.append(Mark(lines: [[p(pole, 816), p(pole, 480), p(pole + 5, 466), p(pole + 20, 460), p(pole + 58, 460)]], stroke: steel, width: 5, round: true))
        out.append(Mark(lines: [box(pole + 46, 458, 30, 7)], fill: c.mixed(white, 0.4)))
        // Grass that comes through everything.
        var grass: [[CGPoint]] = []
        for _ in 0..<Int(wide / 5) { let gx = dice.from(0, wide), gy = dice.from(884, 902), tall = dice.from(10, 40); grass.append([p(gx, gy), p(gx + dice.from(-9, 9), gy - tall)]) }
        out.append(Mark(lines: grass, stroke: a.mixed(black, 0.55), width: 1.7, round: true))
        return out
    }

    /// Every child in this yard has been to space and is back for dinner.
    private static func courtyard(_ dice: inout Dice, _ wide: Double, _ a: RGBA, _ b: RGBA, _ c: RGBA, _ lights: Double) -> [Mark] {
        var out = [Mark(lines: [box(0, 0, wide, height)], fill: a.mixed(b, 0.2), fill2: c.mixed(b, 0.45))]
        // Two blocks close to the eye, so the sky is only a piece.
        func block(_ x: Double, _ w: Double, _ top: Double, _ cell: Double, _ wall: RGBA) {
            let columns = max(1, Int(w / cell)), floors = Int((770 - top) / (cell * 1.15)), one = w / Double(columns)
            out.append(Mark(lines: [box(x, top, w, 780 - top)], fill: wall, fill2: wall.mixed(black, 0.18)))
            out.append(Mark(lines: [box(x, top - 9, w, 9)], fill: wall.mixed(black, 0.35)))
            var seams: [[CGPoint]] = [], dark: [[CGPoint]] = [], lit: [[CGPoint]] = [], rails: [[CGPoint]] = []
            for floor in 0..<floors {
                let y = top + Double(floor) * cell * 1.15
                seams.append([p(x, y), p(x + w, y)])
                for column in 0..<columns {
                    let left = x + Double(column) * one, pane = box(left + one * 0.22, y + cell * 0.26, one * 0.56, cell * 0.56)
                    if dice.says(lights) { lit.append(pane) } else { dark.append(pane) }
                    if column % 3 == 1 { rails.append(box(left + one * 0.06, y + cell * 0.64, one * 0.88, cell * 0.42)) }
                }
            }
            for column in 1..<max(2, columns) { seams.append([p(x + Double(column) * one, top), p(x + Double(column) * one, 780)]) }
            out.append(Mark(lines: seams, stroke: wall.mixed(black, 0.25), width: 1.2))
            out.append(Mark(lines: dark, fill: a.mixed(black, 0.25)))
            if !lit.isEmpty { out.append(Mark(lines: lit, fill: c.mixed(white, 0.25))) }
            out.append(Mark(lines: rails, fill: wall.mixed(white, 0.1)))
        }
        block(-10, wide + 20, dice.from(400, 450), 30, b.mixed(a, 0.35))
        block(-10, wide * 0.3, dice.from(150, 220), 44, b.mixed(a, 0.55))
        block(wide * 0.76, wide * 0.24 + 10, dice.from(190, 270), 44, b.mixed(a, 0.62))
        // Poplars older than the houses.
        for at in [0.34, 0.7] {
            let x = wide * at + dice.from(-12, 12), tall = dice.from(300, 380)
            out.append(Mark(lines: [box(x - 5, 720, 10, 70)], fill: a.mixed(black, 0.5)))
            var crown: [[CGPoint]] = []
            for n in 0..<26 { let t = Double(n) / 26; crown.append(oval(x + dice.from(-14, 14), 740 - t * tall, 30 * sin((t * 0.86 + 0.12) * .pi) + 5, 25)) }
            out.append(Mark(lines: crown, fill: RGBA(0x4f7350).mixed(a, 0.5)))
        }
        let sand = c.mixed(b, 0.5)
        out.append(Mark(lines: [box(0, 772, wide, 128)], fill: sand.mixed(a, 0.35), fill2: sand.mixed(a, 0.6)))
        out.append(Mark(lines: [oval(wide / 2, 836, min(250, wide * 0.46), 32)], fill: sand.mixed(white, 0.12)))
        // The rocket. Climb inside, mind the paint.
        let x = wide / 2 + dice.from(-24, 24), red = RGBA(0xd8432f).mixed(c, 0.12), blue = RGBA(0x3d78b8).mixed(b, 0.2), yellow = c.mixed(RGBA(0xffd24a), 0.6)
        func half(_ y: Double) -> Double { y < 420 ? max(0, y - 330) * 0.5 : y < 560 ? 45 + (y - 420) * 0.13 : y < 690 ? 63 - (y - 560) * 0.08 : 52.6 }
        out.append(Mark(lines: [oval(x, 838, 130, 13)], fill: black, opacity: 0.25))
        for side in [-1.0, 1] {
            out.append(Mark(lines: [[p(x + side * 50, 660), p(x + side * 112, 780), p(x + side * 112, 836)], [p(x + side * 54, 740), p(x + side * 112, 800)], [p(x + side * 80, 718), p(x + side * 80, 764)]], stroke: red, width: 7, round: true))
        }
        let ribs = [-1.0, -0.62, 0, 0.62, 1]
        for (n, rib) in ribs.enumerated() { out.append(Mark(lines: [stride(from: 330.0, through: 832, by: 12).map { p(x + half($0) * rib, $0) }], stroke: n % 2 == 0 ? blue : yellow, width: 5.5, round: true)) }
        for (n, y) in stride(from: 384.0, through: 820, by: 48).enumerated() { out.append(Mark(lines: [(0...12).map { let t = Double($0) / 12 * .pi; return p(x - cos(t) * half(y), y + sin(t) * 7) }], stroke: [red, yellow, blue][n % 3], width: 5, round: true)) }
        out.append(Mark(lines: [gem(x, 322, 9, 22)], fill: red))
        out.append(Mark(lines: [oval(x, 500, 19, 19)], stroke: white.mixed(c, 0.3), width: 6))
        // Where carpets are beaten, and two halves of tyres as swans.
        let rack = x > wide / 2 ? wide * 0.12 : wide * 0.76, bar = min(90, wide * 0.18)
        out.append(Mark(lines: [[p(rack, 830), p(rack, 716), p(rack + bar, 716), p(rack + bar, 830)]], stroke: a.mixed(black, 0.4), width: 6, round: true))
        out.append(Mark(lines: [[p(rack + bar * 0.16, 713), p(rack + bar * 0.84, 713), p(rack + bar * 0.84, 792), p(rack + bar * 0.16, 792)]], fill: red.mixed(a, 0.25)))
        out.append(Mark(lines: [gem(rack + bar / 2, 752, bar * 0.22, 26)], fill: yellow))
        for n in 0..<max(3, Int(wide / 74)) {
            let tyre = 34 + Double(n) * 74
            out.append(Mark(lines: [(0...12).map { let t = Double($0) / 12 * .pi; return p(tyre - cos(t) * 22, 884 - sin(t) * 22) }], stroke: [white.mixed(b, 0.2), red.mixed(a, 0.2), yellow.mixed(a, 0.2)][n % 3], width: 9))
        }
        return out
    }

    /// For looking at a place without a phone.
    static func svg(_ marks: [Mark], width: Double) -> String {
        func name(_ c: RGBA) -> String { Config.hex(c.faint(1)) }
        var out = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 \(width) 900'>"
        for (n, m) in marks.enumerated() {
            let d = m.lines.map { "M" + $0.map { String(format: "%.1f %.1f", $0.x, $0.y) }.joined(separator: "L") }.joined()
            var fill = m.fill.map(name) ?? "none"
            if let two = m.fill2, let one = m.fill {
                out += "<linearGradient id='g\(n)' x2='0' y2='1'><stop stop-color='\(name(one))'/><stop offset='1' stop-color='\(name(two))'/></linearGradient>"
                fill = "url(#g\(n))"
            }
            out += "<path d='\(d)' fill='\(fill)' stroke='\(m.stroke.map(name) ?? "none")' stroke-width='\(m.width)' opacity='\(m.opacity)'/>"
        }
        return out + "</svg>"
    }
}
