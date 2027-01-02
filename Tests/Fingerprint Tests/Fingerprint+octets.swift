import Byte
import Fingerprint

extension Fingerprint {
    static func octets<Subject>(of subject: Subject) -> [UInt8]? {
        bytes(of: subject)?.map(\.bitPattern)
    }
}
