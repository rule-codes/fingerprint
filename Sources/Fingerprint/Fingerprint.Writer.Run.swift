#if !hasFeature(Embedded)
    extension Fingerprint.Writer {
        struct Run: Hashable {
            let address: UInt
            let count: Int
            let type: ObjectIdentifier
            let own: Bool
        }
    }
#endif
