#if !hasFeature(Embedded)
    extension Fingerprint {
        protocol Contiguous {
            func write(into structure: Fingerprint.Writer) -> Bool
        }
    }

    extension Swift.Array: Fingerprint.Contiguous {
        func write(into structure: Fingerprint.Writer) -> Bool {
            withUnsafeBufferPointer { unsafe structure.run($0, of: self, as: Self.self) }
        }
    }

    extension Swift.ContiguousArray: Fingerprint.Contiguous {
        func write(into structure: Fingerprint.Writer) -> Bool {
            withUnsafeBufferPointer { unsafe structure.run($0, of: self, as: Self.self) }
        }
    }

    extension Swift.ArraySlice: Fingerprint.Contiguous {
        func write(into structure: Fingerprint.Writer) -> Bool {
            withUnsafeBufferPointer { unsafe structure.run($0, of: self, as: Self.self) }
        }
    }
#endif
