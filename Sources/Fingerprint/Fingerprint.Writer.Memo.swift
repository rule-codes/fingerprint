#if !hasFeature(Embedded)
    internal import Synchronization

    extension Fingerprint.Writer {
        struct Memo: ~Copyable {
            private let slots = InlineArray<64, Atomic<UInt>> { _ in Atomic(0) }
        }
    }

    extension Fingerprint.Writer.Memo {
        private static func key(_ type: Any.Type) -> UInt {
            UInt(bitPattern: ObjectIdentifier(type))
        }

        private static func slot(_ key: UInt) -> Int {
            Int(truncatingIfNeeded: (key >> 4) ^ (key >> 10)) & 63
        }

        borrowing func contains(_ type: Any.Type) -> Bool {
            let key = Self.key(type)
            return slots[Self.slot(key)].load(ordering: .relaxed) == key
        }

        borrowing func insert(_ type: Any.Type) {
            let key = Self.key(type)
            slots[Self.slot(key)].store(key, ordering: .relaxed)
        }
    }
#endif
