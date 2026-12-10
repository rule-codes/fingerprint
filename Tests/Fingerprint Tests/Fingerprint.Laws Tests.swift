import Fingerprint_Test_Support
import Testing

#if !hasFeature(Embedded)
    enum `Fingerprint.Laws Tests` {}

    extension `Fingerprint.Laws Tests` {
        @Suite struct Test {
            @Suite struct Unit {}
        }
    }

    extension `Fingerprint.Laws Tests`.Test.Unit {
        struct Point: Equatable {
            var x: Double
            var y: Double
        }

        enum Shape: Equatable {
            case circle(Double)
            case empty
        }

        struct Line: Fingerprint.Written, Equatable {
            var points: [Point]
            var width: Double

            func write(into writer: Fingerprint.Writer) -> Bool {
                writer.float(width)
                writer.number(UInt64(points.count))
                for point in points {
                    writer.float(point.x)
                    writer.float(point.y)
                }
                return true
            }
        }

        struct Cached: Fingerprint.Canonical {
            var name: String
            var hash: Int
            var canonical: Any { name }
        }

        @Test
        func `equal values and copies give equal bytes`() {
            #expect(Fingerprint.Laws.copy(Point(x: 1, y: 2)))
            #expect(Fingerprint.Laws.copy([Shape.circle(1), .empty]))
            #expect(Fingerprint.Laws.copy(Array(repeating: 7, count: 300)))
            #expect(Fingerprint.Laws.copy(["a": [1, 2], "b": [3]]))
        }

        @Test
        func `equal bytes mean equal values`() {
            #expect(Fingerprint.Laws.equal(Point(x: 1, y: 2), Point(x: 1, y: 2)))
            #expect(Fingerprint.Laws.equal(Point(x: 1, y: 2), Point(x: 2, y: 1)))
            #expect(Fingerprint.Laws.equal(Shape.circle(1), Shape.empty))
            #expect(Fingerprint.Laws.equal("é", "e\u{301}"))
        }

        @Test
        func `the pieces handed on are the bytes`() {
            #expect(Fingerprint.Laws.pieces(5))
            #expect(Fingerprint.Laws.pieces([Point(x: 1, y: 2)]))
            #expect(Fingerprint.Laws.pieces(Array(repeating: Point(x: 1, y: 2), count: 100)))
            #expect(Fingerprint.Laws.pieces({ () in }))
        }

        @Test
        func `a written type tells its values apart`() {
            let line = Line(points: [Point(x: 1, y: 2)], width: 1)
            let wider = Line(points: [Point(x: 1, y: 2)], width: 2)
            #expect(Fingerprint.Laws.written(line, line, properties: ["points", "width"]))
            #expect(Fingerprint.Laws.written(line, wider, properties: ["points", "width"]))
        }

        @Test
        func `a canonical type is written as its canonical value`() {
            let first = Cached(name: "a", hash: 1)
            #expect(Fingerprint.Laws.canonical(first, Cached(name: "a", hash: 2), properties: ["name", "hash"]))
            #expect(Fingerprint.Laws.canonical(first, Cached(name: "b", hash: 1), properties: ["name", "hash"]))
        }
    }
#endif
