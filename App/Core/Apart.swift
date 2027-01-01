// The main thread of an iPhone has one megabyte to work in, a simulator eight. A whole setup held in one piece is so big that a few
// copies of it in functions that call each other are too much, so its big parts are kept apart and only pointed to.

/// Behaves like the value it holds. Copies share it until one of them is changed.
@propertyWrapper
struct Apart<Value> {
    fileprivate final class Box {
        var value: Value
        init(_ value: Value) { self.value = value }
    }
    fileprivate var box: Box

    init(wrappedValue: Value) { box = Box(wrappedValue) }
    var wrappedValue: Value {
        get { box.value }
        set { if isKnownUniquelyReferenced(&box) { box.value = newValue } else { box = Box(newValue) } }
        _modify {
            if !isKnownUniquelyReferenced(&box) { box = Box(box.value) }
            yield &box.value
        }
    }
}
extension Apart: Equatable where Value: Equatable {
    static func == (one: Apart, other: Apart) -> Bool { one.box === other.box || one.box.value == other.box.value }
}
extension Apart: Encodable where Value: Encodable {
    func encode(to encoder: Encoder) throws { try box.value.encode(to: encoder) }
}
extension Apart: Decodable where Value: Decodable {
    init(from decoder: Decoder) throws { box = Box(try Value(from: decoder)) }
}
extension Apart: @unchecked Sendable where Value: Sendable {}

/// What is inside, for looking through a setup without knowing its parts.
protocol Inside { var inside: Any { get } }
extension Apart: Inside { var inside: Any { box.value } }
