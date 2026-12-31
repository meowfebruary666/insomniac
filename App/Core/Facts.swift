// Numbers and words that widgets show about the phone and the day. No views in here.
import Foundation

enum Facts {
    /// How much of the day, week or year has gone by.
    static func gone(_ of: GaugeOf, _ date: Date, _ calendar: Calendar = .current) -> Double {
        let span: Calendar.Component = of == .day ? .day : of == .week ? .weekOfYear : .year
        guard let all = calendar.dateInterval(of: span, for: date), all.duration > 0 else { return 0 }
        return min(1, max(0, date.timeIntervalSince(all.start) / all.duration))
    }
    /// The user's own way of writing a date, like HH:mm, or the usual one when it is empty.
    static func write(_ date: Date, _ format: String, usual: String) -> String {
        guard !format.isEmpty else { return usual }
        let writer = DateFormatter()
        writer.dateFormat = format
        return writer.string(from: date)
    }
    /// Fills {these} in.
    static func fill(_ text: String, _ parts: [String: String]) -> String {
        guard text.contains("{") else { return text }
        return parts.reduce(text) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value) }
    }
    static func roman(_ number: Int) -> String {
        var left = max(0, number), out = ""
        for (value, sign) in [(10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")] { while left >= value { out += sign; left -= value } }
        return out
    }
    static func kanji(_ number: Int) -> String {
        let signs = ["〇", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
        return signs.indices.contains(number) ? signs[number] : String(number)
    }
    /// "twenty past nine", more or less.
    static func words(_ hour: Int, _ minute: Int) -> String {
        let numbers = ["twelve", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven"]
        let parts = ["", "five past ", "ten past ", "quarter past ", "twenty past ", "twenty-five past ", "half past ", "twenty-five to ", "twenty to ", "quarter to ", "ten to ", "five to "]
        let near = Int((Double(minute) / 5).rounded()), next = hour + (near > 6 ? 1 : 0)
        let name = numbers[((next % 12) + 12) % 12]
        return near % 12 == 0 ? name + " o'clock" : parts[near % 12] + name
    }
    /// Six weeks of days, starting on the first day of a week.
    static func month(_ date: Date, monday: Bool, _ calendar: Calendar = .current) -> [Date] {
        var calendar = calendar
        calendar.firstWeekday = monday ? 2 : 1
        guard let month = calendar.dateInterval(of: .month, for: date), let first = calendar.dateInterval(of: .weekOfYear, for: month.start)?.start else { return [] }
        return (0..<42).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
    }
}

extension Look {
    /// The same for as long as something is going on.
    func feeling(_ feel: Feel) -> Look {
        guard !feel.isPlain else { return self }
        var l = self
        l.glass = feel.fill ?? glass
        l.text = feel.text ?? text
        l.icon = feel.text ?? icon
        if let border = feel.border { (l.border, l.border2) = (border, nil) }
        l.borderWidth = feel.borderWidth ?? borderWidth
        l.trim.glow = feel.glow ?? trim.glow
        l.trim.glowSize = feel.glowSize ?? trim.glowSize
        l.radius = feel.corners ?? radius
        l.opacity = opacity * (feel.solid ?? 1)
        l.turn = turn + (feel.turn ?? 0)
        if let lift = feel.lift { l.trim.moveY = (trim.moveY ?? 0) - lift }
        return l
    }
}

extension Palette {
    /// Sixteen colours that suit one, like the ones people make from their wallpaper. `how` says in which way.
    init(from color: RGBA, how: Palette = Palette()) {
        self.init()
        name = "from the cover"
        (maker, strength, darkness, turned) = (how.maker, how.strength, how.darkness, how.turned)
        let high = max(color.r, color.g, color.b), low = min(color.r, color.g, color.b), range = high - low, own = (high + low) / 2
        var hue = 0.0
        if range > 0 {
            if high == color.r { hue = ((color.g - color.b) / range).truncatingRemainder(dividingBy: 6) } else if high == color.g { hue = (color.b - color.r) / range + 2 } else { hue = (color.r - color.g) / range + 4 }
            hue *= 60
        }
        hue += how.turned
        let much = range == 0 ? 0 : min(1, range / max(0.001, 1 - abs(2 * own - 1))), strong = max(0, how.strength)
        // How strong the background and the bright colours are, and how far those lean towards the picture.
        let (ground, bright, lean): (Double, Double, Double) = switch how.maker {
        case .calm: (1, 0.32 + much * 0.38, 0.22)
        case .vivid: (1.5, 0.75 + much * 0.25, 0.1)
        case .pastel: (0.7, 0.45 + much * 0.2, 0.3)
        case .grey: (0.15, 0.08 + much * 0.14, 0.3)
        case .opposite: (1, 0.45 + much * 0.35, 0)
        case .neighbours: (1.1, 0.4 + much * 0.4, 0.86)
        case .rainbow: (0.8, 0.7 + much * 0.2, 0)
        case .ink: (0, 0.5 + much * 0.4, 1)
        }
        let pale = how.maker == .pastel ? 0.82 : how.maker == .vivid ? 0.62 : 0.7
        func make(_ hue: Double, _ much: Double, _ light: Double) -> RGBA {
            let turn = (hue.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360), much = min(1, max(0, much))
            func part(_ n: Double) -> Double {
                let k = (n + turn / 30).truncatingRemainder(dividingBy: 12)
                let value = light - much * min(light, 1 - light) * min(1, max(-1, min(k - 3, 9 - k)))
                return (value * 255).rounded() / 255
            }
            return RGBA(part(0), part(8), part(4))
        }
        func base(_ light: Double, _ part: Double) -> RGBA { make(hue, much * part * ground * strong, light < 0.5 ? min(0.45, light * max(0, how.darkness)) : light) }
        func named(_ own: Double) -> RGBA {
            // Leans towards the picture, and stays the colour it is called.
            let away = ((hue - own + 540).truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) - 180
            return make(own + away * lean, bright * strong, pale)
        }
        func first(_ hue: Double) -> RGBA { make(hue, max(much, 0.25) * strong * (how.maker == .grey ? 0.3 : 1), pale) }
        (back, raised, chosen, faded) = (base(0.075, 0.42), base(0.125, 0.4), base(0.19, 0.38), base(0.42, 0.26))
        (soft, text, light, self.bright) = (base(0.66, 0.22), base(0.88, 0.3), base(0.93, 0.3), base(0.97, 0.3))
        (red, orange, yellow, green) = (named(4), named(26), named(46), named(110))
        (teal, blue, purple, brown) = (named(175), first(hue), named(280), make(20, 0.25, 0.42))
        if how.maker == .opposite { (orange, purple) = (first(hue + 180), first(hue + 150)) }
    }
}
