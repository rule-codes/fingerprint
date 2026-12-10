#if !hasFeature(Embedded)
    extension Fingerprint {
        public protocol Canonical {
            var canonical: Any { get }
        }
    }
#endif
