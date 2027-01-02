internal import Byte_Test_Support
public import Fingerprint

extension Fingerprint {

    public enum Laws {}
}

#if !hasFeature(Embedded)
    extension Fingerprint.Laws {

        public static func copy<Subject>(_ subject: Subject) -> Bool {
            let copy = subject
            return Fingerprint.bytes(of: subject) == Fingerprint.bytes(of: copy)
        }

        public static func equal<Subject: Equatable>(_ first: Subject, _ second: Subject) -> Bool {
            guard let one = Fingerprint.bytes(of: first), let other = Fingerprint.bytes(of: second) else {
                return true
            }
            return one != other || first == second
        }

        public static func pieces<Subject>(_ subject: Subject) -> Bool {
            var gathered: [Byte] = []
            let whole = Fingerprint.bytes(of: subject) { piece in
                for index in 0..<piece.byteCount {
                    // SAFETY: every offset below the piece's byte count lies in the piece.
                    gathered.append(Byte(bitPattern: unsafe piece.unsafeLoad(fromByteOffset: index, as: UInt8.self)))
                }
            }
            guard let bytes = Fingerprint.bytes(of: subject) else { return !whole }
            return whole && gathered == bytes
        }

        public static func written<Subject: Fingerprint.Written & Equatable>(
            _ first: Subject,
            _ second: Subject,
            properties: [String]
        ) -> Bool {
            let labels = Mirror(reflecting: first).children.map(\.label)
            return labels == properties.map(Optional.some)
                && (first == second) == (Fingerprint.bytes(of: first) == Fingerprint.bytes(of: second))
        }

        public static func canonical<Subject: Fingerprint.Canonical>(
            _ first: Subject,
            _ second: Subject,
            properties: [String]
        ) -> Bool {
            let labels = Mirror(reflecting: first).children.map(\.label)
            let same = Fingerprint.bytes(of: first.canonical) == Fingerprint.bytes(of: second.canonical)
            return labels == properties.map(Optional.some)
                && same == (Fingerprint.bytes(of: first) == Fingerprint.bytes(of: second))
        }
    }
#endif
