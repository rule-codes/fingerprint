#if !hasFeature(Embedded)
    extension Fingerprint {
        public final class Writer {
            var bytes: [UInt8] = []
            let sink: ((borrowing Swift.RawSpan) -> Void)?
            var types: [ObjectIdentifier: Int] = [:]
            var plans: [ObjectIdentifier: Known]
            var runs: [Run: Int] = [:]
            var blocks: [[UInt8]] = []
            var contents: [Int: [Int]] = [:]
            var kept: [Any] = []
            var objects: [ObjectIdentifier]
            var lowest: Int = .max

            init(
                objects: [ObjectIdentifier] = [],
                plans: [ObjectIdentifier: Known] = [:],
                sink: ((borrowing Swift.RawSpan) -> Void)? = nil,
                capacity: Int = 1 << 16
            ) {
                self.objects = objects
                self.plans = plans
                self.sink = sink
                bytes.reserveCapacity(capacity)
            }
        }
    }

    extension Fingerprint.Writer {
        func flush() {
            guard let sink, !bytes.isEmpty else { return }
            sink(bytes.span.bytes)
            bytes.removeAll(keepingCapacity: true)
        }

        public func number(_ value: UInt64) {
            withUnsafeBytes(of: value.littleEndian) { unsafe bytes.append(contentsOf: $0) }
        }

        func number(_ value: Int) {
            number(UInt64(value))
        }

        func kind(_ kind: Kind) {
            bytes.append(kind.byte)
        }

        func text(_ text: String) {
            let utf8 = text.utf8
            number(utf8.count)
            bytes.append(contentsOf: utf8)
        }

        func type(_ type: Any.Type) {
            let identifier = ObjectIdentifier(type)
            if let seen = types[identifier] {
                bytes.append(0)
                number(seen)
            } else {
                types[identifier] = types.count
                bytes.append(1)
                text(_typeName(type, qualified: true))
            }
        }

        func memory<Value>(_ value: Value) {
            number(MemoryLayout<Value>.size)
            withUnsafeBytes(of: value) { unsafe bytes.append(contentsOf: $0) }
            if bytes.count >= 1 << 16 { flush() }
        }

        func write(any value: Any) -> Bool {
            func opened<Value>(_ value: Value) -> Bool { write(value) }
            return _openExistential(value, do: opened)
        }

        func plan<Value>(for value: Value) -> Plan {
            let identifier = ObjectIdentifier(Value.self)
            if let known = plans[identifier] { return known.plan }
            let plan: Plan
            if _isPOD(Value.self) {
                plan = plain(value) ? .memory : .reflected
            } else if Value.self == String.self || Value.self == Substring.self || Value.self == Character.self {
                plan = .text
            } else if Mirror(reflecting: value).subjectType != Value.self {
                plan = .reflected
            } else if value is any Fingerprint.Written {
                plan = .written
            } else if value is any Fingerprint.Canonical {
                plan = .canonical
            } else if value is any Fingerprint.Contiguous {
                plan = .run
            } else if value is any CustomReflectable, !_typeName(Value.self, qualified: true).hasPrefix("Swift.") {
                plan = .refused
            } else {
                plan = .reflected
            }
            plans[identifier] = Known(plan: plan, order: nil)
            return plan
        }

        func type<Value>(of value: Value) {
            let identifier = ObjectIdentifier(Value.self)
            if let order = plans[identifier]?.order {
                bytes.append(0)
                number(order)
                return
            }
            type(Value.self)
            if let order = types[identifier], let plan = plans[identifier]?.plan {
                plans[identifier] = Known(plan: plan, order: order)
            }
        }

        public func float(_ value: Double) {
            withUnsafeBytes(of: value.bitPattern.littleEndian) { unsafe bytes.append(contentsOf: $0) }
            if bytes.count >= 1 << 16 { flush() }
        }

        public func again<Element>(_ array: [Element]) -> Bool {
            false
        }

        public func shared<Element>(_ array: [Element], _ contents: (Fingerprint.Writer) -> Bool) -> Bool {
            guard !Self.small(array.count, of: Element.self) else {
                kind(.inline)
                return contents(self)
            }
            let run = array.withUnsafeBufferPointer {
                unsafe Self.run(address: $0.baseAddress, count: $0.count, of: Element.self, as: [Element].self, own: true)
            }
            return block(run, keeping: array, contents)
        }

        func plain<Value>(_ value: Value) -> Bool {
            guard _isPOD(Value.self) else { return false }
            if let known = plans[ObjectIdentifier(Value.self)] { return known.plan == .memory }
            if MemoryLayout<Value>.size <= 1 { return true }
            if Value.self is any BinaryInteger.Type || Value.self is any BinaryFloatingPoint.Type || Value.self == Bool.self {
                return true
            }
            let mirror = Mirror(reflecting: value)
            guard mirror.subjectType == Value.self else { return false }
            switch mirror.displayStyle {
            case .struct, .tuple, nil:
                var size = 0
                for child in mirror.children {
                    func opened<Field>(_ field: Field) -> Bool {
                        size += MemoryLayout<Field>.size
                        return plain(field)
                    }
                    guard _openExistential(child.value, do: opened) else { return false }
                }
                return size == MemoryLayout<Value>.size || mirror.children.isEmpty

            default:
                return false
            }
        }

        public func write<Value>(_ value: Value) -> Bool {
            switch plan(for: value) {
            case .memory:
                type(of: value)
                kind(.memory)
                memory(value)
                return true

            case .text:
                type(of: value)
                kind(.text)
                text(String(describing: value))
                return true

            case .run:
                type(of: value)
                guard let run = value as? any Fingerprint.Contiguous else { return false }
                return run.write(into: self)

            case .refused:
                return false

            case .reflected:
                return reflect(value)

            case .written:
                guard let written = value as? any Fingerprint.Written else { return false }
                type(of: value)
                kind(.written)
                return written.write(into: self)

            case .canonical:
                guard let canonical = value as? any Fingerprint.Canonical else { return false }
                type(of: value)
                return write(any: canonical.canonical)
            }
        }

        func run<Element>(_ elements: UnsafeBufferPointer<Element>, of array: Any, as type: Any.Type) -> Bool {
            let memory: Bool
            if let first = unsafe elements.first {
                memory = plain(first) && MemoryLayout<Element>.size == MemoryLayout<Element>.stride
            } else {
                memory = false
            }
            func contents(_ writer: Fingerprint.Writer) -> Bool {
                writer.kind(.run)
                writer.number(elements.count)
                if memory {
                    writer.number(MemoryLayout<Element>.stride)
                    unsafe writer.bytes.append(contentsOf: UnsafeRawBufferPointer(elements))
                    return true
                }
                for index in elements.indices {
                    guard writer.write(unsafe elements[index]) else { return false }
                }
                return true
            }
            guard !Self.small(elements.count, of: Element.self) else { return contents(self) }
            let run = unsafe Self.run(address: elements.baseAddress, count: elements.count, of: Element.self, as: type, own: false)
            return block(run, keeping: array, contents)
        }

        static func small<Element>(_ count: Int, of element: Element.Type) -> Bool {
            count * MemoryLayout<Element>.stride < 256
        }

        static func run<Element>(address: UnsafePointer<Element>?, count: Int, of element: Element.Type, as type: Any.Type, own: Bool) -> Run? {
            #if _runtime(_ObjC)
                guard !_isBridgedVerbatimToObjectiveC(Element.self) else { return nil }
            #endif
            return Run(address: UInt(bitPattern: address), count: count, type: ObjectIdentifier(type), own: own)
        }

        func apart() -> Fingerprint.Writer {
            Fingerprint.Writer(
                objects: objects,
                plans: plans.mapValues { Known(plan: $0.plan, order: nil) },
                capacity: 0
            )
        }

        func block(_ run: Run?, keeping array: Any, _ contents: (Fingerprint.Writer) -> Bool) -> Bool {
            if let run, let index = runs[run] {
                kind(.again)
                number(index)
                return true
            }
            let part = apart()
            guard contents(part) else { return false }
            lowest = min(lowest, part.lowest)
            let block = part.bytes
            let print = Self.print(of: block)
            let index: Int
            if let earlier = self.contents[print]?.first(where: { Self.same(blocks[$0], block) }) {
                index = earlier
                kind(.again)
                number(index)
            } else {
                index = blocks.count
                blocks.append(block)
                self.contents[print, default: []].append(index)
                kind(.block)
                number(block.count)
                if let sink {
                    flush()
                    sink(block.span.bytes)
                } else {
                    bytes.append(contentsOf: block)
                }
            }
            if let run, part.lowest >= objects.count {
                runs[run] = index
                kept.append(array)
            }
            return true
        }

        static func same(_ first: [UInt8], _ second: [UInt8]) -> Bool {
            guard first.count == second.count else { return false }
            return first.withUnsafeBytes { first in
                second.withUnsafeBytes { second in
                    var offset = 0
                    while offset + 8 <= first.count {
                        let left = unsafe first.loadUnaligned(fromByteOffset: offset, as: UInt64.self)
                        let right = unsafe second.loadUnaligned(fromByteOffset: offset, as: UInt64.self)
                        guard left == right else { return false }
                        offset += 8
                    }
                    while offset < first.count {
                        guard unsafe first[offset] == second[offset] else { return false }
                        offset += 1
                    }
                    return true
                }
            }
        }

        static func print(of block: [UInt8]) -> Int {
            var hasher = Hasher()
            hasher.combine(block.count)
            let step = Swift.max(1, block.count / 64)
            var index = 0
            while index < block.count {
                hasher.combine(block[index])
                index += step
            }
            hasher.combine(block.last)
            return hasher.finalize()
        }

        func reflect<Value>(_ value: Value) -> Bool {
            let mirror = Mirror(reflecting: value)
            let subject = mirror.subjectType
            if subject != Value.self, mirror.children.isEmpty, mirror.displayStyle != .collection {
                return false
            }
            type(subject)
            switch mirror.displayStyle {
            case .optional:
                kind(.optional)
                guard let child = mirror.children.first else {
                    number(0)
                    return true
                }
                number(1)
                return write(any: child.value)

            case .enum:
                kind(.choice)
                guard let child = mirror.children.first else {
                    guard subject == Value.self else { return false }
                    if MemoryLayout<Value>.size <= 1 {
                        number(0)
                        memory(value)
                        return true
                    }
                    if let raw = value as? any RawRepresentable {
                        number(1)
                        return raw.written(by: self)
                    }
                    guard !(value is any CustomStringConvertible), !(value is any CustomDebugStringConvertible),
                        !(value is any TextOutputStreamable)
                    else { return false }
                    number(2)
                    text(String(describing: value))
                    return true
                }
                guard let label = child.label else { return false }
                number(3)
                text(label)
                return write(any: child.value)

            case .dictionary, .set:
                kind(.unordered)
                var members: [[UInt8]] = []
                for child in mirror.children {
                    let member = apart()
                    guard member.write(any: child.value) else { return false }
                    lowest = min(lowest, member.lowest)
                    members.append(member.bytes)
                }
                members.sort { $0.lexicographicallyPrecedes($1) }
                number(members.count)
                for member in members {
                    number(member.count)
                    bytes.append(contentsOf: member)
                }
                return true

            case .class:
                let identifier = ObjectIdentifier(value as AnyObject)
                if let depth = objects.lastIndex(of: identifier) {
                    lowest = min(lowest, depth)
                    kind(.cycle)
                    number(objects.count - depth)
                    return true
                }
                var children: [Mirror.Child] = []
                var level: Mirror? = mirror
                while let current = level {
                    children.append(contentsOf: current.children)
                    level = current.superclassMirror
                }
                guard !children.isEmpty else { return false }
                objects.append(identifier)
                defer { objects.removeLast() }
                kind(.object)
                number(children.count)
                for child in children {
                    guard write(any: child.value) else { return false }
                }
                return true

            default:
                let children = mirror.children
                let count = children.count
                guard count > 0 || mirror.displayStyle == .collection else { return false }
                kind(mirror.displayStyle == .collection ? .run : .fields)
                number(count)
                for child in children {
                    guard write(any: child.value) else { return false }
                }
                return true
            }
        }
    }
#endif
#if !hasFeature(Embedded)
    extension Fingerprint.Writer {
        static func isLeaf<Value>(_ type: Value.Type) -> Bool {
            guard _isPOD(Value.self) else { return false }
            return MemoryLayout<Value>.size <= 1 || Value.self is any BinaryInteger.Type || Value.self is any BinaryFloatingPoint.Type
                || Value.self == Bool.self
        }

        static func leafCount<Value>(_ type: Value.Type) -> Int {
            1 + 8 + _typeName(Value.self, qualified: true).utf8.count + 1 + 8 + MemoryLayout<Value>.size
        }

        static func leaf<Value>(_ value: Value, _ write: (UInt8) -> Void) {
            func number(_ number: Int) {
                var rest = UInt64(number)
                for _ in 0..<8 {
                    write(UInt8(truncatingIfNeeded: rest))
                    rest >>= 8
                }
            }
            write(1)
            let name = _typeName(Value.self, qualified: true)
            number(name.utf8.count)
            for byte in name.utf8 { write(byte) }
            write(Kind.memory.byte)
            number(MemoryLayout<Value>.size)
            withUnsafeBytes(of: value) { bytes in
                for unsafe byte in unsafe bytes { write(byte) }
            }
        }
    }
#endif
