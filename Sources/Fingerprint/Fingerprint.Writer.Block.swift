#if !hasFeature(Embedded)
    internal import Byte

    extension Fingerprint.Writer {
        struct Block: Hashable {
            let bytes: [Byte]
        }
    }

    extension Fingerprint.Writer.Block {
        static func == (first: Self, second: Self) -> Bool {
            guard first.bytes.count == second.bytes.count else { return false }
            return first.bytes.withUnsafeBytes { first in
                second.bytes.withUnsafeBytes { second in
                    var offset = 0
                    while offset + 8 <= first.count, offset + 8 <= second.count {
                        guard unsafe word(first, at: offset) == word(second, at: offset) else { return false }
                        offset += 8
                    }
                    while offset < first.count, offset < second.count {
                        guard unsafe first[offset] == second[offset] else { return false }
                        offset += 1
                    }
                    return true
                }
            }
        }

        static func word(_ bytes: UnsafeRawBufferPointer, at offset: Int) -> UInt64 {
            unsafe bytes.loadUnaligned(fromByteOffset: offset, as: UInt64.self)
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(bytes.count)
            let step = Swift.max(1, bytes.count / 64)
            var index = 0
            while index >= 0, index < bytes.count {
                hasher.combine(bytes[index])
                index &+= step
            }
            hasher.combine(bytes.last)
        }
    }
#endif
