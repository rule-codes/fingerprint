#if !hasFeature(Embedded)
    internal import Byte

    extension Fingerprint.Writer {
        enum Kind: UInt8 {
            case memory = 0
            case text = 1
            case run = 2
            case optional = 3
            case choice = 4
            case unordered = 5
            case object = 6
            case cycle = 7
            case fields = 8
            case again = 9
            case written = 10
            case inline = 11
            case block = 12
        }
    }

    extension Fingerprint.Writer.Kind {
        var byte: Byte { Byte(self.rawValue) }
    }
#endif
