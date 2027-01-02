import Fingerprint
import Testing

#if !hasFeature(Embedded)
    enum `Fingerprint.Writer Tests` {}

    extension `Fingerprint.Writer Tests` {
        @Suite struct Test {
            @Suite struct Unit {}
        }
    }

    extension `Fingerprint.Writer Tests`.Test.Unit {
        enum Many: Int {
            case c0, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13, c14, c15, c16, c17, c18, c19, c20, c21, c22, c23, c24, c25, c26, c27, c28, c29, c30, c31, c32, c33, c34, c35, c36, c37,
                c38, c39, c40, c41, c42, c43, c44, c45, c46, c47, c48, c49, c50, c51, c52, c53, c54, c55, c56, c57, c58, c59, c60, c61, c62, c63, c64, c65, c66, c67, c68, c69, c70, c71, c72, c73, c74,
                c75, c76, c77, c78, c79, c80, c81, c82, c83, c84, c85, c86, c87, c88, c89, c90, c91, c92, c93, c94, c95, c96, c97, c98, c99, c100, c101, c102, c103, c104, c105, c106, c107, c108, c109,
                c110, c111, c112, c113, c114, c115, c116, c117, c118, c119, c120, c121, c122, c123, c124, c125, c126, c127, c128, c129, c130, c131, c132, c133, c134, c135, c136, c137, c138, c139,
                c140, c141, c142, c143, c144, c145, c146, c147, c148, c149, c150, c151, c152, c153, c154, c155, c156, c157, c158, c159, c160, c161, c162, c163, c164, c165, c166, c167, c168, c169,
                c170, c171, c172, c173, c174, c175, c176, c177, c178, c179, c180, c181, c182, c183, c184, c185, c186, c187, c188, c189, c190, c191, c192, c193, c194, c195, c196, c197, c198, c199,
                c200, c201, c202, c203, c204, c205, c206, c207, c208, c209, c210, c211, c212, c213, c214, c215, c216, c217, c218, c219, c220, c221, c222, c223, c224, c225, c226, c227, c228, c229,
                c230, c231, c232, c233, c234, c235, c236, c237, c238, c239, c240, c241, c242, c243, c244, c245, c246, c247, c248, c249, c250, c251, c252, c253, c254, c255, c256
        }

        enum Labelled: CustomStringConvertible {
            case first(UInt64)
            case second
            var description: String { "same" }
        }

        final class Nothing {}

        final class Holder {
            var action: () -> Void = {}
        }

        struct Loose: CustomReflectable {
            var name = "n"
            var customMirror: Mirror { Mirror(1, unlabeledChildren: [5], displayStyle: .enum) }
        }

        struct Posing: CustomReflectable {
            var first: UInt64 = 1
            var customMirror: Mirror { Mirror(1, unlabeledChildren: [5], displayStyle: .struct) }
        }

        struct Vacant: CustomReflectable {
            var name = "n"
            var customMirror: Mirror { Mirror(1, children: []) }
        }

        struct Key: Hashable {
            let id: Int
            let action: () -> Void = {}
            static func == (first: Self, second: Self) -> Bool { first.id == second.id }
            func hash(into hasher: inout Hasher) { hasher.combine(id) }
        }

        struct Sharing: Fingerprint.Written {
            var array: [Int]
            func write(into writer: Fingerprint.Writer) -> Bool {
                writer.shared(array) { $0.write({}) }
            }
        }

        struct Long: Fingerprint.Written {
            var name = "n"
            var count: Int
            func write(into writer: Fingerprint.Writer) -> Bool {
                for index in 0..<count {
                    writer.float(Double(index))
                    guard writer.write(index) else { return false }
                }
                return true
            }
        }

        final class Owner {
            var items: [Owner] = []
            var deeper: Below?
        }

        final class Below {
            var items: [Owner]
            init(_ items: [Owner]) { self.items = items }
        }

        static func pieces(of value: some Any) -> [[UInt8]] {
            var pieces: [[UInt8]] = []
            _ = Fingerprint.bytes(of: value) { piece in piece.withUnsafeBytes { unsafe pieces.append(Array($0)) } }
            return pieces
        }

        @Test
        func `a value whose state cannot be read whole gives nil, however deep it lies`() {
            #expect(Fingerprint.octets(of: Labelled.second) == nil)
            #expect(Fingerprint.octets(of: Nothing()) == nil)
            #expect(Fingerprint.octets(of: Holder()) == nil)
            #expect(Fingerprint.octets(of: Loose()) == nil)
            #expect(Fingerprint.octets(of: Vacant()) == nil)
            #expect(Fingerprint.octets(of: [Key(id: 1)] as Set) == nil)
            #expect(Fingerprint.octets(of: [{}]) == nil)
            #expect(Fingerprint.octets(of: Array(repeating: {}, count: 64)) == nil)
            #expect(Fingerprint.octets(of: Sharing(array: [1])) == nil)
            #expect(Fingerprint.octets(of: Sharing(array: Array(0..<64))) == nil)
        }

        @Test
        func `two large arrays that differ in one byte near the end differ`() {
            let first = [UInt8](repeating: 0, count: 310)
            for position in first.indices {
                var second = first
                second[position] = 1
                #expect(Fingerprint.octets(of: [first, second]) != Fingerprint.octets(of: [first, first]))
            }
        }

        @Test
        func `an integer that keeps its digits in a reference is not written as memory`() {
            #expect(Fingerprint.octets(of: Boxed(5)) != nil)
            #expect(Fingerprint.octets(of: Boxed(5)) == Fingerprint.octets(of: Boxed(5)))
            #expect(Fingerprint.octets(of: Boxed(5)) != Fingerprint.octets(of: Boxed(6)))
        }

        @Test
        func `memory that a mirror describes as another type is not written as memory`() {
            #expect(Fingerprint.octets(of: Posing(first: 1)) == Fingerprint.octets(of: Posing(first: 2)))
        }

        @Test
        func `bytes are handed on in one piece until they are many`() {
            #expect(Self.pieces(of: Long(count: 10)).count == 1)
            let many = Self.pieces(of: Long(count: 10_000))
            #expect(many.count > 1)
            #expect(many.dropLast().allSatisfy { $0.count >= 1 << 16 })
            #expect(Array(many.joined()) == Fingerprint.octets(of: Long(count: 10_000)))
        }

        @Test
        func `an array that closes a cycle is written anew at another depth, shared or copied`() {
            func bytes(copied: Bool) -> [UInt8]? {
                let owner = Owner()
                let items = Array(repeating: owner, count: 64)
                owner.items = items
                owner.deeper = Below(copied ? items.map { $0 } : items)
                defer {
                    owner.items = []
                    owner.deeper = nil
                }
                return Fingerprint.octets(of: owner)
            }
            #expect(bytes(copied: false) != nil)
            #expect(bytes(copied: false) == bytes(copied: true))
        }

        @Test
        func `a contiguous array and a slice are written as the array of their elements`() {
            let array = [1, 2, 3]
            #expect(Fingerprint.octets(of: ContiguousArray(array)) != nil)
            #expect(Fingerprint.octets(of: ContiguousArray(array)) == Fingerprint.octets(of: ContiguousArray(array)))
            #expect(Fingerprint.octets(of: array[1...]) != nil)
            #expect(Fingerprint.octets(of: array[1...]) == Fingerprint.octets(of: [0, 2, 3][1...]))
            #expect(Fingerprint.octets(of: array[1...]) != Fingerprint.octets(of: array[...1]))
        }

        @Test
        func `a case of more than one byte is written as its raw value`() {
            #expect(MemoryLayout<Many>.size > 1)
            #expect(Fingerprint.octets(of: Many.c0) != nil)
            #expect(Fingerprint.octets(of: Many.c0) != Fingerprint.octets(of: Many.c256))
            #expect(Fingerprint.octets(of: Many.c256) == Fingerprint.octets(of: Many(rawValue: 256) ?? .c0))
        }
    }
#endif
