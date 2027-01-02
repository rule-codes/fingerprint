import Fingerprint
import Testing

#if !hasFeature(Embedded)
    @Suite struct `Fingerprint.Writer.Plan Tests` {}

    extension `Fingerprint.Writer.Plan Tests` {
        struct Identified: Fingerprint.Canonical {
            var id: Int
            var stored: Int
            var canonical: Any { id }
        }

        struct Numbered: Fingerprint.Written {
            var id: Int
            var stored: Int
            func write(into writer: Fingerprint.Writer) -> Bool {
                writer.number(UInt64(id))
                return true
            }
        }

        struct Flag: Fingerprint.Canonical {
            var stored: Bool
            var canonical: Any { "flag" }
        }

        struct Titled: Fingerprint.Written {
            var name = "n"
            func write(into writer: Fingerprint.Writer) -> Bool {
                writer.number(1)
                return true
            }
        }

        class Base {
            var id: Int
            init(_ id: Int) { self.id = id }
        }

        final class Derived: Base, Fingerprint.Written {
            var stored: Int
            init(_ id: Int, stored: Int) {
                self.stored = stored
                super.init(id)
            }
            func write(into writer: Fingerprint.Writer) -> Bool {
                writer.number(UInt64(id))
                return true
            }
        }

        struct Sealed {
            var flag: Flag
        }

        struct Holding<Value> {
            var value: Value
        }

        static func same(_ first: some Any, _ second: some Any) -> Bool {
            guard let bytes = Fingerprint.octets(of: first) else { return false }
            var pieces: [UInt8] = []
            let whole = Fingerprint.bytes(of: first) { piece in piece.withUnsafeBytes { unsafe pieces.append(contentsOf: $0) } }
            return whole && pieces == bytes && bytes == Fingerprint.octets(of: second)
        }

        @Test
        func `a value on its own is written as it says itself`() {
            #expect(Self.same(Identified(id: 1, stored: 2), Identified(id: 1, stored: 3)))
            #expect(Self.same(Numbered(id: 1, stored: 2), Numbered(id: 1, stored: 3)))
            #expect(Self.same(Flag(stored: true), Flag(stored: false)))
            #expect(!Self.same(Identified(id: 1, stored: 2), Identified(id: 4, stored: 2)))
            #expect(!Self.same(Numbered(id: 1, stored: 2), Numbered(id: 4, stored: 2)))
        }

        @Test
        func `an element of an array is written as it says itself`() {
            #expect(Self.same([Identified(id: 1, stored: 2)], [Identified(id: 1, stored: 3)]))
            #expect(Self.same([Numbered(id: 1, stored: 2)], [Numbered(id: 1, stored: 3)]))
            #expect(Self.same([Flag(stored: true)], [Flag(stored: false)]))
            #expect(Self.same(Array(repeating: Numbered(id: 1, stored: 2), count: 64), Array(repeating: Numbered(id: 1, stored: 3), count: 64)))
            let first: [any Fingerprint.Written] = [Numbered(id: 1, stored: 2)]
            let second: [any Fingerprint.Written] = [Numbered(id: 1, stored: 3)]
            #expect(Self.same(first, second))
        }

        @Test
        func `a field is written as it says itself`() {
            #expect(Self.same(Holding(value: Identified(id: 1, stored: 2)), Holding(value: Identified(id: 1, stored: 3))))
            #expect(Self.same(Holding(value: Numbered(id: 1, stored: 2)), Holding(value: Numbered(id: 1, stored: 3))))
            #expect(Self.same(Holding(value: Flag(stored: true)), Holding(value: Flag(stored: false))))
            #expect(Self.same(Holding(value: Flag?.some(Flag(stored: true))), Holding(value: Flag?.some(Flag(stored: false)))))
            #expect(Self.same((Numbered(id: 1, stored: 2), 5), (Numbered(id: 1, stored: 3), 5)))
        }

        @Test
        func `an optional is written whether or not one without a value came before`() {
            #expect(Self.same([nil, Titled(name: "a")], [nil, Titled(name: "b")]))
            #expect(Self.same([Titled(name: "a"), nil], [Titled(name: "b"), nil]))
        }

        @Test
        func `a value held as its superclass is written as it says itself`() {
            let first: [Base] = [Base(1), Derived(2, stored: 3)]
            let second: [Base] = [Base(1), Derived(2, stored: 4)]
            #expect(Self.same(first, second))
        }

        @Test
        func `an optional array is written wherever the one without a value stands`() {
            #expect(Fingerprint.octets(of: [[1], nil]) != nil)
            #expect(Fingerprint.octets(of: [nil, [1]]) != nil)
        }

        @Test
        func `a one-byte value that holds nothing that says itself is written as its memory`() {
            typealias Kinds = `Fingerprint.Writer.Kind Tests`
            func memory<Value>(_ type: Value.Type, _ bytes: [UInt8]) -> [UInt8] {
                Kinds.new(type) + [0] + Kinds.number(bytes.count) + bytes
            }
            #expect(Fingerprint.octets(of: Holding(value: true)) == memory(Holding<Bool>.self, [1]))
            #expect(Fingerprint.octets(of: Holding(value: Holding(value: true))) == memory(Holding<Holding<Bool>>.self, [1]))
            #expect(Fingerprint.octets(of: Bool?.some(true)) == memory(Bool?.self, [1]))
            #expect(Fingerprint.octets(of: Bool?.none) == memory(Bool?.self, [2]))
            #expect(Fingerprint.octets(of: Int128(1)) == memory(Int128.self, [1] + [UInt8](repeating: 0, count: 15)))
        }

        @Test
        func `an optional without a value does not decide how one with a value is written`() {
            #expect(Fingerprint.octets(of: Sealed?.none) != nil)
            #expect(Self.same(Sealed?.some(Sealed(flag: Flag(stored: true))), Sealed?.some(Sealed(flag: Flag(stored: false)))))
            typealias Kinds = `Fingerprint.Writer.Kind Tests`
            #expect(Fingerprint.octets(of: Flag?.none) == Kinds.new(Flag?.self) + [3] + Kinds.number(0))
            #expect(Self.same(Flag??.some(Flag(stored: true)), Flag??.some(Flag(stored: false))))
            #expect(Self.same(Holding(value: Flag??.some(nil)), Holding(value: Flag??.some(nil))))
        }
    }
#endif
