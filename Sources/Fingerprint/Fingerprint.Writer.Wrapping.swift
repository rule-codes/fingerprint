#if !hasFeature(Embedded)
    extension Fingerprint.Writer {
        protocol Wrapping {
            static var wrapped: Any.Type { get }
        }
    }

    extension Swift.Optional: Fingerprint.Writer.Wrapping {
        static var wrapped: Any.Type { Wrapped.self }
    }
#endif
