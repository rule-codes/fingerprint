@frozen public enum Fingerprint {}

#if !hasFeature(Embedded)
    extension Fingerprint {
        public static func bytes<Subject>(of subject: Subject) -> [UInt8]? {
            if Writer.isLeaf(Subject.self) {
                var bytes: [UInt8] = []
                bytes.reserveCapacity(Writer.leafCount(Subject.self))
                Writer.leaf(subject) { bytes.append($0) }
                return bytes
            }
            let structure = Writer()
            guard structure.write(subject) else { return nil }
            return structure.bytes
        }

        public static func bytes<Subject>(of subject: Subject, into sink: (borrowing Swift.RawSpan) -> Void) -> Bool {
            if Writer.isLeaf(Subject.self), case let count = Writer.leafCount(Subject.self), count <= 64 {
                var buffer = InlineArray<64, UInt8>(repeating: 0)
                var index = 0
                Writer.leaf(subject) { byte in
                    buffer[index] = byte
                    index += 1
                }
                sink(buffer.span.extracting(0..<count).bytes)
                return true
            }
            return withoutActuallyEscaping(sink) { sink in
                let structure = Writer(sink: sink)
                guard structure.write(subject) else { return false }
                structure.flush()
                return true
            }
        }
    }
#endif
