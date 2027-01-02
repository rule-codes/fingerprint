import Fingerprint
import Testing

#if !hasFeature(Embedded)
    @Suite struct `Fingerprint.Writer.Kind Tests` {}

    extension `Fingerprint.Writer.Kind Tests` {
        enum Shape {
            case circle(Double)
            case empty
        }

        struct Point {
            var x: Double
            var y: Double
        }

        struct Segment {
            var start: Point
            var end: Point
        }

        struct Named {
            var name: String
            var point: Point
            var segment: Segment
        }

        final class Node {
            var value: Int
            var next: Node?
            init(_ value: Int, next: Node? = nil) {
                self.value = value
                self.next = next
            }
        }

        struct Two {
            var first: Node
            var second: Node
        }

        struct Tagged: Fingerprint.Written {
            var name = "t"
            func write(into writer: Fingerprint.Writer) -> Bool {
                writer.number(9)
                return true
            }
        }

        struct Alias: Fingerprint.Canonical {
            var name: String
            var canonical: Any { name }
        }

        struct Shared: Fingerprint.Written {
            var array: [Int]
            func write(into writer: Fingerprint.Writer) -> Bool {
                writer.shared(array) { writer in
                    writer.number(UInt64(array.count))
                    return true
                }
            }
        }

        struct Listed: CustomReflectable {
            var name = "l"
            var customMirror: Mirror { Mirror(Point(x: 1, y: 2), unlabeledChildren: [5], displayStyle: .collection) }
        }

        static func number(_ value: Int) -> [UInt8] {
            withUnsafeBytes(of: value.littleEndian) { unsafe Array($0) }
        }

        static func text(_ text: String) -> [UInt8] { number(text.utf8.count) + Array(text.utf8) }

        static func new(_ type: Any.Type) -> [UInt8] { [1] + text(_typeName(type, qualified: true)) }

        static func seen(_ order: Int) -> [UInt8] { [0] + number(order) }

        static func memory(_ value: Int) -> [UInt8] { [0] + number(8) + number(value) }

        static func doubles(_ values: Double...) -> [UInt8] {
            [0] + number(8 * values.count) + values.flatMap { number(Int(bitPattern: UInt($0.bitPattern))) }
        }
    }

    extension `Fingerprint.Writer.Kind Tests` {
        @Test
        func `an optional says whether it holds a value, then the value`() {
            #expect(Fingerprint.octets(of: Int?.some(5)) == Self.new(Int?.self) + [3] + Self.number(1) + Self.new(Int.self) + Self.memory(5))
            #expect(Fingerprint.octets(of: Int?.none) == Self.new(Int?.self) + [3] + Self.number(0))
        }

        @Test
        func `a case is written by its label and payload, its raw value, or its name`() {
            let circle = Self.new(Shape.self) + [4] + Self.number(3) + Self.text("circle") + Self.new(Double.self) + Self.doubles(1.5)
            #expect(Fingerprint.octets(of: Shape.circle(1.5)) == circle)
            #expect(Fingerprint.octets(of: Shape.empty) == Self.new(Shape.self) + [4] + Self.number(2) + Self.text("empty"))
            typealias Many = `Fingerprint.Writer Tests`.Test.Unit.Many
            #expect(Fingerprint.octets(of: Many.c256) == Self.new(Many.self) + [4] + Self.number(1) + Self.new(Int.self) + Self.memory(256))
        }

        @Test
        func `fields follow their number, and a type met again is written as its order`() {
            let point = Point(x: 1, y: 2)
            let bytes = Fingerprint.octets(of: Named(name: "n", point: point, segment: Segment(start: point, end: point)))
            var expected = Self.new(Named.self) + [8] + Self.number(3)
            expected += Self.new(String.self) + [1] + Self.text("n")
            expected += Self.new(Point.self) + Self.doubles(1, 2)
            expected += Self.new(Segment.self) + Self.doubles(1, 2, 1, 2)
            #expect(bytes == expected)
        }

        @Test
        func `a value of a type met before is written with the order of that type`() {
            let one = Shape.circle(1)
            let bytes = Fingerprint.octets(of: (one, one))
            var expected = Self.new((Shape, Shape).self) + [8] + Self.number(2)
            expected += Self.new(Shape.self) + [4] + Self.number(3) + Self.text("circle") + Self.new(Double.self) + Self.doubles(1)
            expected += Self.seen(1) + [4] + Self.number(3) + Self.text("circle") + Self.seen(2) + Self.doubles(1)
            #expect(bytes == expected)
        }

        @Test
        func `an object lists its fields, and a cycle says how far up it closes`() {
            let node = Node(1)
            node.next = node
            defer { node.next = nil }
            var expected = Self.new(Node.self) + [6] + Self.number(2) + Self.new(Int.self) + Self.memory(1)
            expected += Self.new(Node?.self) + [3] + Self.number(1) + Self.seen(0) + [7] + Self.number(1)
            #expect(Fingerprint.octets(of: node) == expected)
        }

        @Test
        func `an object held twice side by side is no cycle`() {
            let node = Node(1)
            let field = [6] + Self.number(2)
            var expected = Self.new(Two.self) + [8] + Self.number(2)
            expected += Self.new(Node.self) + field + Self.new(Int.self) + Self.memory(1) + Self.new(Node?.self) + [3] + Self.number(0)
            expected += Self.seen(1) + field + Self.seen(2) + Self.memory(1) + Self.seen(3) + [3] + Self.number(0)
            #expect(Fingerprint.octets(of: Two(first: node, second: node)) == expected)
        }

        @Test
        func `a written and a canonical value name their type first`() {
            #expect(Fingerprint.octets(of: Tagged()) == Self.new(Tagged.self) + [10] + Self.number(9))
            #expect(Fingerprint.octets(of: Alias(name: "a")) == Self.new(Alias.self) + Self.new(String.self) + [1] + Self.text("a"))
        }

        @Test
        func `a small array stands in place and a large one is a block, met again by its number`() {
            #expect(Fingerprint.octets(of: Shared(array: [1])) == Self.new(Shared.self) + [10, 11] + Self.number(1))
            let large = Shared(array: Array(0..<64))
            var expected = Self.new((Shared, Shared).self) + [8] + Self.number(2)
            expected += Self.new(Shared.self) + [10, 12] + Self.number(8) + Self.number(64)
            expected += Self.seen(1) + [10, 9] + Self.number(0)
            #expect(Fingerprint.octets(of: (large, large)) == expected)
        }

        @Test
        func `a mirror of a collection is a run`() {
            #expect(Fingerprint.octets(of: Listed()) == Self.new(Point.self) + [2] + Self.number(1) + Self.new(Int.self) + Self.memory(5))
        }
    }
#endif
