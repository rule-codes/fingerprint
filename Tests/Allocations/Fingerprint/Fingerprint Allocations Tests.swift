#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Fingerprint
    import Testing

    extension Allocations {
        struct Kept: Fingerprint.Written {
            let label = "kept"

            func write(into writer: Fingerprint.Writer) -> Bool {
                Allocations.record("Fingerprint.Writer.number(_:)", expected: 0) { writer.number(UInt64(7)) }
                Allocations.record("Fingerprint.Writer.float(_:)", expected: 0) { writer.float(1.5) }
                Allocations.record("Fingerprint.Writer.again(_:)", expected: 0) { Benchmark.consume(writer.again(array)) }
                Allocations.record("Fingerprint.Writer.write(_:)", expected: 0) { Benchmark.consume(writer.write(7)) }
                Allocations.record("Fingerprint.Writer.shared(_:_:)", expected: 0) {
                    Benchmark.consume(writer.shared(array) { writer in writer.write(1) })
                }
                return true
            }
        }

        static let array = [1, 2, 3]

        @Test
        func `Fingerprint.Writer, the writer bytes(of:) hands a written value`() {
            #expect(Fingerprint.bytes(of: Kept()) != nil)
        }
    }
#endif
