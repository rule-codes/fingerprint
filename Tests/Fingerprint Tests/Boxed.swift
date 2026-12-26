struct Boxed: BinaryInteger {
    var digits: [Int]
    var value: Int { digits[0] }

    init(_ value: Int) { digits = [value] }
    init(integerLiteral value: Int) { self.init(value) }
    init(_ source: some BinaryInteger) { self.init(Int(source)) }
    init(truncatingIfNeeded source: some BinaryInteger) { self.init(Int(truncatingIfNeeded: source)) }
    init(clamping source: some BinaryInteger) { self.init(Int(clamping: source)) }
    init(_ source: some BinaryFloatingPoint) { self.init(Int(source)) }
    init?(exactly source: some BinaryInteger) {
        guard let value = Int(exactly: source) else { return nil }
        self.init(value)
    }
    init?(exactly source: some BinaryFloatingPoint) {
        guard let value = Int(exactly: source) else { return nil }
        self.init(value)
    }

    static var isSigned: Bool { true }
    var words: Int.Words { value.words }
    var bitWidth: Int { value.bitWidth }
    var trailingZeroBitCount: Int { value.trailingZeroBitCount }
    var magnitude: UInt { value.magnitude }

    static func + (first: Self, second: Self) -> Self { Self(first.value + second.value) }
    static func - (first: Self, second: Self) -> Self { Self(first.value - second.value) }
    static func * (first: Self, second: Self) -> Self { Self(first.value * second.value) }
    static func / (first: Self, second: Self) -> Self { Self(first.value / second.value) }
    static func % (first: Self, second: Self) -> Self { Self(first.value % second.value) }
    static func *= (first: inout Self, second: Self) { first = first * second }
    static func /= (first: inout Self, second: Self) { first = first / second }
    static func %= (first: inout Self, second: Self) { first = first % second }
    static func &= (first: inout Self, second: Self) { first = Self(first.value & second.value) }
    static func |= (first: inout Self, second: Self) { first = Self(first.value | second.value) }
    static func ^= (first: inout Self, second: Self) { first = Self(first.value ^ second.value) }
    static func <<= (first: inout Self, places: some BinaryInteger) { first = Self(first.value << places) }
    static func >>= (first: inout Self, places: some BinaryInteger) { first = Self(first.value >> places) }
    static prefix func ~ (operand: Self) -> Self { Self(~operand.value) }
}
