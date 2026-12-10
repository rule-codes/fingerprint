#if !hasFeature(Embedded)
    extension Fingerprint {
        public protocol Written {
            func write(into writer: Fingerprint.Writer) -> Bool
        }
    }
#endif
