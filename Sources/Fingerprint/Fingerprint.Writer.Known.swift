#if !hasFeature(Embedded)
    extension Fingerprint.Writer {
        struct Known {
            let plan: Plan
            var order: Int?
        }
    }
#endif
