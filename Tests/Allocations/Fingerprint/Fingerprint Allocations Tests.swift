#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Fingerprint
    import Testing

    extension Allocations {
        struct Kept: Fingerprint.Written {
            let label = "kept"

            func write(into writer: Fingerprint.Writer) -> Bool {
                Allocations.handed = writer
                return true
            }
        }

        // SAFETY: set once, by the first read of `kept`, on the thread that reads it.
        nonisolated(unsafe) static var handed: Fingerprint.Writer?
        // SAFETY: set once, when first read, and used only by the serialized tests of this suite.
        nonisolated(unsafe) static let kept: Fingerprint.Writer = {
            _ = Fingerprint.bytes(of: Kept())
            return handed!
        }()

        static let array = [1, 2, 3]

        @Test
        func `Fingerprint.Writer, the writer bytes(of:) hands a written value`() {
            Self.record("Fingerprint.Writer.number(_:)", expected: 0) { Self.kept.number(UInt64(7)) }
            Self.record("Fingerprint.Writer.float(_:)", expected: 0) { Self.kept.float(1.5) }
            Self.record("Fingerprint.Writer.again(_:)", expected: 0) { Benchmark.consume(Self.kept.again(Self.array)) }
            Self.record("Fingerprint.Writer.write(_:)", expected: 0) { Benchmark.consume(Self.kept.write(7)) }
            Self.record("Fingerprint.Writer.shared(_:_:)", expected: 0) {
                Benchmark.consume(Self.kept.shared(Self.array) { writer in writer.write(1) })
            }
        }
    }
#endif
