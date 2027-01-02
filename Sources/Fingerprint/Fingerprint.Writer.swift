#if !hasFeature(Embedded)
    internal import Byte

    extension Fingerprint {
        public final class Writer {
            var bytes: [Byte] = []
            let sink: ((borrowing Swift.RawSpan) -> Void)?
            var types: [ObjectIdentifier: Int] = [:]
            var plans: [ObjectIdentifier: Known]
            var runs: [Run: Int] = [:]
            var blocks: [Block: Int] = [:]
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
        func append(_ raw: UnsafeRawBufferPointer) {
            unsafe raw.withMemoryRebound(to: Byte.self) { unsafe bytes.append(contentsOf: $0) }
        }

        func flush() {
            guard let sink, !bytes.isEmpty else { return }
            unsafe sink(bytes.span.bytes)
            bytes.removeAll(keepingCapacity: true)
        }

        public func number(_ value: UInt64) {
            withUnsafeBytes(of: value.littleEndian) { unsafe append($0) }
        }

        func number(_ value: Int) {
            number(UInt64(truncatingIfNeeded: value))
        }

        func kind(_ kind: Kind) {
            bytes.append(kind.byte)
        }

        func text(_ text: String) {
            var text = text
            number(text.utf8.count)
            text.withUTF8 { unsafe append(UnsafeRawBufferPointer($0)) }
        }

        func type(_ type: Any.Type) {
            let identifier = ObjectIdentifier(type)
            if let seen = types[identifier] {
                bytes.append(Byte(0))
                number(seen)
            } else {
                types[identifier] = types.count
                bytes.append(Byte(1))
                text(Self.name(of: type))
            }
        }

        func memory<Value>(_ value: Value) {
            number(MemoryLayout<Value>.size)
            withUnsafeBytes(of: value) { unsafe append($0) }
            if bytes.count >= 1 << 16 { flush() }
        }

        func write(any value: Any) -> Bool {
            func opened<Value>(_ value: Value) -> Bool { write(value) }
            return _openExistential(value, do: opened)
        }

        func write<Value>(_ value: Value, as type: Any.Type) -> Bool {
            func opened<Held>(_: Held.Type) -> Bool {
                (value as? Held).map { write($0) } == true
            }
            return _openExistential(type, do: opened)
        }

        func plan<Value>(for value: Value) -> Plan {
            let identifier = ObjectIdentifier(Value.self)
            if let known = plans[identifier] { return known.plan }
            let plan: Plan
            let speaks = !Self.isScalar(Value.self) && Self.speaks(Value.self)
            if speaks, Value.self is any Fingerprint.Written.Type {
                plan = .written
            } else if speaks {
                plan = .canonical
            } else if Self.isBitwise(Value.self) {
                plan = plain(value) ? .memory : .reflected
            } else if Value.self == String.self || Value.self == Substring.self || Value.self == Character.self {
                plan = .text
            } else if Mirror(reflecting: value).subjectType != Value.self {
                plan = .reflected
            } else if Value.self is any Fingerprint.Contiguous.Type {
                plan = .run
            } else if value is any CustomReflectable, !Self.name(of: Value.self).hasPrefix("Swift.") {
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
                bytes.append(Byte(0))
                number(order)
                return
            }
            type(Value.self)
            if let order = types[identifier], let plan = plans[identifier]?.plan {
                plans[identifier] = Known(plan: plan, order: order)
            }
        }

        public func float(_ value: Double) {
            withUnsafeBytes(of: value.bitPattern.littleEndian) { unsafe append($0) }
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
            guard Self.isBitwise(Value.self) else { return false }
            if let known = plans[ObjectIdentifier(Value.self)] { return known.plan == .memory }
            if Self.isScalar(Value.self) { return true }
            if Self.speaks(Value.self) { return false }
            if MemoryLayout<Value>.size <= 1 { return Self.isBare(value) }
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
                        size &+= MemoryLayout<Field>.size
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
                return (value as? any Fingerprint.Contiguous)?.write(into: self) == true

            case .refused:
                return false

            case .reflected:
                return reflect(value)

            case .written:
                type(of: value)
                kind(.written)
                return (value as? any Fingerprint.Written)?.write(into: self) == true

            case .canonical:
                type(of: value)
                return (value as? any Fingerprint.Canonical).map { write(any: $0.canonical) } == true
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
                    unsafe writer.append(UnsafeRawBufferPointer(elements))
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
            count &* MemoryLayout<Element>.stride < 256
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
            let block = Block(bytes: part.bytes)
            let index: Int
            if let earlier = blocks[block] {
                index = earlier
                kind(.again)
                number(index)
            } else {
                index = blocks.count
                blocks[block] = index
                kind(.block)
                number(block.bytes.count)
                if let sink {
                    flush()
                    unsafe sink(block.bytes.span.bytes)
                } else {
                    bytes.append(contentsOf: block.bytes)
                }
            }
            if let run, part.lowest >= objects.count {
                runs[run] = index
                kept.append(array)
            }
            return true
        }

        func reflect<Value>(_ value: Value) -> Bool {
            let mirror = Mirror(reflecting: value)
            let subject = mirror.subjectType
            if subject != Value.self {
                let held = Swift.type(of: value as Any)
                if Self.speaks(held) { return write(value, as: held) }
            }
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
                var members: [[Byte]] = []
                for child in mirror.children {
                    let member = apart()
                    guard member.write(any: child.value) else { return false }
                    lowest = min(lowest, member.lowest)
                    members.append(member.bytes)
                }
                members.sort { $0.lexicographicallyPrecedes($1) { $0.bitPattern < $1.bitPattern } }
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
                defer { _ = objects.popLast() }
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
        static func isBitwise<Value>(_ type: Value.Type) -> Bool { _isPOD(type) }

        static func name(of type: Any.Type) -> String { _typeName(type, qualified: true) }

        static let silent = Memo()

        static let bare = Memo()

        static func isScalar<Value>(_ type: Value.Type) -> Bool {
            Value.self == Int.self || Value.self == UInt.self || Value.self == Bool.self || Value.self == UInt8.self
                || Value.self == Int8.self || Value.self == Int16.self || Value.self == UInt16.self || Value.self == Int32.self
                || Value.self == UInt32.self || Value.self == Int64.self || Value.self == UInt64.self || Value.self == Double.self
                || Value.self == Float.self
        }

        static func speaks(_ type: Any.Type) -> Bool {
            if silent.contains(type) { return false }
            if type is any Fingerprint.Written.Type || type is any Fingerprint.Canonical.Type { return true }
            silent.insert(type)
            return false
        }

        static func isBare<Value>(_ value: Value) -> Bool {
            if bare.contains(Value.self) { return true }
            let wrapping = Value.self as? any Wrapping.Type
            if var inner = wrapping {
                while let next = inner.wrapped as? any Wrapping.Type { inner = next }
                if speaks(inner.wrapped) { return false }
            }
            var children = 0
            for child in Mirror(reflecting: value).children {
                func opened<Field>(_ field: Field) -> Bool { isScalar(Field.self) || !speaks(Field.self) && isBare(field) }
                guard _openExistential(child.value, do: opened) else { return false }
                children &+= 1
            }
            if wrapping == nil || children > 0 { bare.insert(Value.self) }
            return true
        }

        static func isLeaf<Value>(_ value: Value) -> Bool {
            guard isBitwise(Value.self) else { return false }
            if isScalar(Value.self) { return true }
            if MemoryLayout<Value>.size <= 1, bare.contains(Value.self) { return true }
            guard !speaks(Value.self) else { return false }
            if Value.self is any BinaryInteger.Type || Value.self is any BinaryFloatingPoint.Type { return true }
            return MemoryLayout<Value>.size <= 1 && isBare(value)
        }

        static func leaf<Value>(_ value: Value, _ write: (Byte) -> Void) {
            func number(_ number: Int) {
                var rest = UInt64(truncatingIfNeeded: number)
                for _ in 0..<8 {
                    write(Byte(bitPattern: UInt8(truncatingIfNeeded: rest)))
                    rest >>= 8
                }
            }
            write(Byte(1))
            let name = name(of: Value.self)
            number(name.utf8.count)
            for byte in name.utf8 { write(Byte(bitPattern: byte)) }
            write(Kind.memory.byte)
            number(MemoryLayout<Value>.size)
            withUnsafeBytes(of: value) { bytes in
                for unsafe byte in unsafe bytes { write(Byte(bitPattern: byte)) }
            }
        }
    }
#endif
