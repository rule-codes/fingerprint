#if !hasFeature(Embedded)
    extension Fingerprint.Writer {
        enum Plan {
            case memory
            case text
            case run
            case refused
            case reflected
            case canonical
            case written
        }
    }
#endif
