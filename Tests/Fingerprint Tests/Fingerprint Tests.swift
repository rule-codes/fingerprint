import Byte
import Testing

@testable import Fingerprint

enum `Fingerprint Tests` {}

extension `Fingerprint Tests` {
    @Suite struct Test {
        @Suite struct Unit {}
    }
}

extension `Fingerprint Tests`.Test.Unit {
    struct Point: Equatable {
        var x: Double
        var y: Double
    }

    struct Named {
        var name: String
        var points: [Point]
        var tags: Set<String>
        var weights: [String: Int]
        var shape: Shape?
    }

    indirect enum Shape {
        case nothing
        case empty
        case circle(Double)
        case square(Double)
        case group([Shape], String)
    }

    protocol Mark {}
    struct Dot: Mark { var size: Double }

    struct Dash: Mark { var size: Double }

    struct Marked { var mark: any Mark }

    struct Holding { var action: @Sendable () -> Void }

    struct Hidden: CustomReflectable {
        var secret: String
        var customMirror: Mirror { Mirror(self, children: []) }
    }

    final class Node {
        var value: Int
        var next: Node?
        init(_ value: Int) { self.value = value }
    }

    static func named(_ shape: Shape?) -> Named {
        Named(
            name: "piece",
            points: [Point(x: 1, y: 2), Point(x: 3, y: 4)],
            tags: ["a", "b", "c"],
            weights: ["one": 1, "two": 2],
            shape: shape
        )
    }

    struct Pair {
        var first: [Point]
        var second: [Point]
    }

    struct Cached: Fingerprint.Canonical {
        var name: String
        var hash: Int
        var canonical: Any { name }
    }

    struct Padded {
        var a: UInt8
        var b: UInt64
    }

    struct Packed {
        var a: UInt64
        var b: UInt8
    }

    enum Choice {
        case small(UInt8)
        case large(UInt64, UInt64)
        case none
    }

    enum Mode: CustomStringConvertible {
        case first, second
        var description: String { "mode" }
    }

    enum Wrapped {
        case value(Mode)
        case other(UInt64)
        case nothing
    }

    enum Stroke: Fingerprint.Written {
        case line([Point], Double)
        case none

        func write(into writer: Fingerprint.Writer) -> Bool {
            switch self {
            case .line(let points, let width):
                writer.number(0)
                writer.float(width)
                return writer.shared(points) { writer in
                    writer.number(points.count)
                    for point in points {
                        guard writer.write(point) else { return false }
                    }
                    return true
                }

            case .none:
                writer.number(1)
                return true
            }
        }
    }

    struct Sprite {
        var x: Double
        var y: Double
        var radius: Double
    }

    struct Picture {
        var elements: [Element]
    }

    indirect enum Element {
        case sprites([Sprite])
        case group(Picture)
    }

    struct Drawn: Fingerprint.Written {
        var elements: [Sprite]

        func write(into writer: Fingerprint.Writer) -> Bool {
            writer.shared(elements) { writer in
                writer.number(UInt64(elements.count))
                for sprite in elements {
                    writer.float(sprite.x)
                    writer.float(sprite.y)
                    writer.float(sprite.radius)
                }
                return true
            }
        }
    }

    static let sprites = (0..<100).map { Sprite(x: Double($0) / 2, y: 40 - Double($0) / 4, radius: 2) }

    struct Fresh: Fingerprint.Written {
        var values: [Int]

        func write(into writer: Fingerprint.Writer) -> Bool {
            for value in values {
                guard Self.write(Array(repeating: value, count: 64), into: writer) else { return false }
            }
            return true
        }

        static func write(_ array: [Int], into writer: Fingerprint.Writer) -> Bool {
            writer.shared(array) { writer in
                for value in array { writer.number(UInt64(value)) }
                return true
            }
        }
    }

    @Test
    func `Equal values give equal bytes`() {
        let first = Fingerprint.octets(of: Self.named(.group([.circle(1), .empty], "g")))
        let second = Fingerprint.octets(of: Self.named(.group([.circle(1), .empty], "g")))
        #expect(first != nil)
        #expect(first == second)
    }

    @Test
    func `A change anywhere changes the bytes`() {
        let base = Self.named(.circle(1))
        var moved = base
        moved.points[1].y = 4.5
        var renamed = base
        renamed.name = "piecf"
        var tagged = base
        tagged.tags.insert("d")
        var weighed = base
        weighed.weights["two"] = 3
        let all = [base, moved, renamed, tagged, weighed].map { Fingerprint.octets(of: $0) }
        #expect(Set(all.compactMap { $0 }).count == all.count)
    }

    @Test
    func `Cases are told apart with and without a payload`() {
        let cases: [Shape?] = [nil, .nothing, .empty, .circle(2), .square(2), .group([], ""), .group([.empty], "")]
        let bytes = cases.map { Fingerprint.octets(of: $0) }
        #expect(Set(bytes.compactMap { $0 }).count == cases.count)
    }

    @Test
    func `Members of a set or dictionary are written in their own order, not the hashing's`() {
        let forward = Dictionary(uniqueKeysWithValues: (0..<64).map { ("key \($0)", $0) })
        let backward = Dictionary(uniqueKeysWithValues: (0..<64).reversed().map { ("key \($0)", $0) })
        #expect(Fingerprint.octets(of: forward) == Fingerprint.octets(of: backward))
        let up = Set((0..<64).map { "member \($0)" })
        let down = Set((0..<64).reversed().map { "member \($0)" })
        #expect(Fingerprint.octets(of: up) == Fingerprint.octets(of: down))
    }

    @Test
    func `The bytes are those of another process`() {
        let bytes = Fingerprint.octets(of: (Set(["b", "a"]), [UInt16(1), 2]))
        let expected: [UInt8] = [
            1, 52, 0, 0, 0, 0, 0, 0, 0, 40, 83, 119, 105, 102, 116, 46, 83, 101, 116, 60, 83, 119, 105, 102, 116, 46,
            83, 116, 114, 105, 110, 103, 62, 44, 32, 83, 119, 105, 102, 116, 46, 65, 114, 114, 97, 121, 60, 83, 119,
            105, 102, 116, 46, 85, 73, 110, 116, 49, 54, 62, 41, 8, 2, 0, 0, 0, 0, 0, 0, 0, 1, 23, 0, 0, 0, 0, 0, 0,
            0, 83, 119, 105, 102, 116, 46, 83, 101, 116, 60, 83, 119, 105, 102, 116, 46, 83, 116, 114, 105, 110, 103,
            62, 5, 2, 0, 0, 0, 0, 0, 0, 0, 31, 0, 0, 0, 0, 0, 0, 0, 1, 12, 0, 0, 0, 0, 0, 0, 0, 83, 119, 105, 102,
            116, 46, 83, 116, 114, 105, 110, 103, 1, 1, 0, 0, 0, 0, 0, 0, 0, 97, 31, 0, 0, 0, 0, 0, 0, 0, 1, 12, 0, 0,
            0, 0, 0, 0, 0, 83, 119, 105, 102, 116, 46, 83, 116, 114, 105, 110, 103, 1, 1, 0, 0, 0, 0, 0, 0, 0, 98, 1,
            25, 0, 0, 0, 0, 0, 0, 0, 83, 119, 105, 102, 116, 46, 65, 114, 114, 97, 121, 60, 83, 119, 105, 102, 116,
            46, 85, 73, 110, 116, 49, 54, 62, 2, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 1, 0, 2, 0,
        ]
        #expect(bytes == expected)
    }

    @Test
    func `Values of different types holding the same fields differ`() {
        #expect(Fingerprint.octets(of: Marked(mark: Dot(size: 1))) != Fingerprint.octets(of: Marked(mark: Dash(size: 1))))
        #expect(Fingerprint.octets(of: Marked(mark: Dot(size: 1))) == Fingerprint.octets(of: Marked(mark: Dot(size: 1))))
    }

    @Test
    func `A function or a mirror of its own gives nil`() {
        #expect(Fingerprint.octets(of: Holding(action: {})) == nil)
        #expect(Fingerprint.octets(of: Hidden(secret: "one")) == nil)
    }

    @Test
    func `A cycle of references ends`() {
        let first = Node(1)
        let second = Node(2)
        first.next = second
        second.next = first
        let bytes = Fingerprint.octets(of: first)
        #expect(bytes != nil)
        second.value = 3
        #expect(Fingerprint.octets(of: first) != bytes)
        first.next = nil
        second.next = nil
    }

    @Test
    func `An array met again is written once, and pieces handed on are the bytes`() throws {
        let shared = (0..<1000).map { Point(x: Double($0), y: 1) }
        let copy = shared.map { $0 }
        let once = try #require(Fingerprint.octets(of: Pair(first: shared, second: shared)))
        #expect(once.count < 17_000)
        #expect(Fingerprint.octets(of: Pair(first: shared, second: copy)) == once)
        for value in [Self.named(.group([.circle(1), .empty], "g")), Self.named(.group(Array(repeating: .circle(1), count: 40), "g"))] {
            var pieces: [UInt8] = []
            let whole = Fingerprint.bytes(of: value) { piece in
                piece.withUnsafeBytes { unsafe pieces.append(contentsOf: $0) }
            }
            #expect(whole)
            #expect(pieces == Fingerprint.octets(of: value))
        }
        var pieces: [UInt8] = []
        #expect(Fingerprint.bytes(of: Pair(first: shared, second: copy)) { piece in piece.withUnsafeBytes { unsafe pieces.append(contentsOf: $0) } })
        #expect(pieces == once)
        #expect(!Fingerprint.bytes(of: Holding(action: {})) { _ in })
    }

    @Test
    func `A canonical type is written as the value it gives for itself`() {
        #expect(Fingerprint.octets(of: Cached(name: "a", hash: 1)) == Fingerprint.octets(of: Cached(name: "a", hash: 2)))
        #expect(Fingerprint.octets(of: Cached(name: "a", hash: 1)) != Fingerprint.octets(of: Cached(name: "b", hash: 1)))
        #expect(Mirror(reflecting: Cached(name: "a", hash: 1)).children.map(\.label) == ["name", "hash"])
    }

    @Test
    func `Only memory that holds exactly the state is written as memory`() {
        let structure = Fingerprint.Writer()
        #expect(structure.plain(Point(x: 1, y: 2)))
        #expect(structure.plain(Packed(a: 1, b: 2)))
        #expect(!structure.plain(Padded(a: 1, b: 2)))
        #expect(!structure.plain(Choice.small(1)))
        #expect(!structure.plain(Double?.some(1)))
        let choices: [Choice] = [.small(1), .large(2, 3), .none]
        #expect(Fingerprint.octets(of: choices) == Fingerprint.octets(of: [Choice.small(1), .large(2, 3), .none]))
        #expect(Fingerprint.octets(of: [Choice.none]) != Fingerprint.octets(of: [Choice.small(0)]))
    }

    @Test
    func `A case without a payload is told apart however it describes itself`() {
        #expect(Fingerprint.octets(of: Mode.first) != Fingerprint.octets(of: Mode.second))
        #expect(Fingerprint.octets(of: Wrapped.value(.first)) != Fingerprint.octets(of: Wrapped.value(.second)))
        #expect(Fingerprint.octets(of: Wrapped.nothing) != nil)
        #expect(Fingerprint.octets(of: Wrapped.nothing) != Fingerprint.octets(of: Wrapped.other(0)))
    }

    @Test
    func `A written type is written as it writes itself`() {
        let points = (0..<100).map { Point(x: Double($0), y: 2) }
        #expect(Fingerprint.octets(of: Stroke.line(points, 1)) == Fingerprint.octets(of: Stroke.line(points.map { $0 }, 1)))
        #expect(Fingerprint.octets(of: Stroke.line(points, 1)) != Fingerprint.octets(of: Stroke.line(points, 2)))
        #expect(Fingerprint.octets(of: Stroke.line(points, 1)) != Fingerprint.octets(of: Stroke.none))
        #expect(Fingerprint.octets(of: [Stroke.line(points, 1), .line(points, 1)]) == Fingerprint.octets(of: [Stroke.line(points, 1), .line(points.map { $0 }, 1)]))
        #expect(Fingerprint.octets(of: [Stroke.line(points, 1), .line(points, 1)])!.count < Fingerprint.octets(of: [Stroke.line(points, 1), .line(points.map { Point(x: $0.x, y: 3) }, 1)])!.count)
    }

    @Test
    func `Equal values give equal bytes whether an array is held twice or copied`() {
        let shared = Self.sprites
        let fresh = Self.sprites.map { $0 }
        let sharing = Picture(elements: [.sprites(shared), .sprites(shared)])
        let apart = Picture(elements: [.sprites(shared), .sprites(fresh)])
        #expect(Fingerprint.octets(of: sharing) != nil)
        #expect(Fingerprint.octets(of: sharing) == Fingerprint.octets(of: apart))
        #expect(Fingerprint.octets(of: [Drawn(elements: shared), Drawn(elements: shared)]) == Fingerprint.octets(of: [Drawn(elements: shared), Drawn(elements: fresh)]))
    }

    @Test
    func `Equal values give equal bytes whether a nested value is held twice or copied`() {
        let inner = Picture(elements: Self.sprites.map { Element.sprites([$0]) })
        let copy = Picture(elements: inner.elements.map { $0 })
        let nested = Picture(elements: [.group(inner), .group(inner)])
        let unshared = Picture(elements: [.group(inner), .group(copy)])
        #expect(Fingerprint.octets(of: nested) != nil)
        #expect(Fingerprint.octets(of: nested) == Fingerprint.octets(of: unshared))
        let deep = Picture(elements: Self.sprites.map { Element.sprites([$0].map { $0 }) })
        #expect(Fingerprint.octets(of: Picture(elements: [.group(inner), .group(deep)])) == Fingerprint.octets(of: nested))
    }

    @Test
    func `Unequal arrays give different bytes, held twice or not`() {
        let base = (0..<1000).map { Point(x: Double($0), y: 1) }
        var middle = base
        middle[517].y = 2
        let longer = base + [Point(x: 0, y: 0)]
        let values: [[[Point]]?] = [
            [base, base], [base, middle], [middle, base], [base, longer], [base], [base, [], base], [base, base, []],
            [], nil, [[]],
        ]
        let bytes = values.map { Fingerprint.octets(of: $0) }
        #expect(Set(bytes.compactMap { $0 }).count == values.count)
        let nestings: [[[Int]]] = [[[1, 2], [3]], [[1], [2, 3]], [[1, 2, 3]], [[1, 2, 3], []]]
        #expect(Set(nestings.compactMap { Fingerprint.octets(of: $0) }).count == nestings.count)
        let large = Array(0..<100)
        let deeper: [[[Int]]] = [[large, large], [large + large], [large, [], large], [large], [large, large.reversed()]]
        #expect(Set(deeper.compactMap { Fingerprint.octets(of: $0) }).count == deeper.count)
        let drawn = [Drawn(elements: Self.sprites), Drawn(elements: Self.sprites.dropLast() + [Sprite(x: 0, y: 0, radius: 3)])]
        #expect(Fingerprint.octets(of: [drawn[0], drawn[0]]) != Fingerprint.octets(of: drawn))
    }

    @Test
    func `A block does not depend on what was written before it`() {
        let marks: [Choice] = (0..<100).map { $0 % 2 == 0 ? .small(UInt8($0)) : .none }
        let alone = Fingerprint.Writer()
        #expect(alone.write(marks))
        let after = Fingerprint.Writer()
        #expect(after.write((0..<100).map { Choice.large(UInt64($0), 1) }))
        #expect(after.write(marks))
        #expect(alone.blocks.count == 1)
        #expect(after.blocks.count == 2)
        #expect(alone.blocks.keys.allSatisfy { after.blocks[$0] == 1 })
    }

    @Test
    func `Storage freed and reused while writing is not taken for an array met before`() {
        let fresh = Fingerprint.Writer()
        #expect(Fresh(values: [1, 2, 3, 1]).write(into: fresh))
        let arrays = [1, 2, 3, 1].map { Array(repeating: $0, count: 64) }
        let held = Fingerprint.Writer()
        for array in arrays {
            #expect(Fresh.write(array, into: held))
        }
        #expect(fresh.bytes == held.bytes)
        #expect(fresh.blocks.count == 3)
        #expect(!Fingerprint.Writer().again(arrays[0]))
    }
}

extension `Fingerprint Tests`.Test.Unit {
    enum Toggle {
        case on
        case off
    }

    static func written<Value>(_ value: Value) -> [UInt8] {
        let writer = Fingerprint.Writer()
        #expect(writer.write(value))
        return writer.bytes.map(\.bitPattern)
    }

    static func handed<Value>(_ value: Value) -> [UInt8] {
        var pieces: [UInt8] = []
        let whole = Fingerprint.bytes(of: value) { span in
            for index in 0..<span.byteCount { pieces.append(unsafe span.unsafeLoad(fromByteOffset: index, as: UInt8.self)) }
        }
        #expect(whole)
        return pieces
    }

    @Test
    func `Numbers, truth values and one-byte values give the bytes a writer gives`() {
        #expect(Fingerprint.octets(of: 5) == Self.written(5))
        #expect(Fingerprint.octets(of: UInt8(7)) == Self.written(UInt8(7)))
        #expect(Fingerprint.octets(of: -2.5) == Self.written(-2.5))
        #expect(Fingerprint.octets(of: true) == Self.written(true))
        #expect(Fingerprint.octets(of: Toggle.off) == Self.written(Toggle.off))
        #expect(Self.handed(5) == Self.written(5))
        #expect(Self.handed(Toggle.on) == Self.written(Toggle.on))
    }
}
