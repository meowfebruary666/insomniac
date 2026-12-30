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
