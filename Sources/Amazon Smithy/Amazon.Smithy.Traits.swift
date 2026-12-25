extension Amazon.Smithy {

    public struct Traits: Sendable, Hashable {

        public var values: IETF.RFC.`8259`.Object

        public init(_ values: IETF.RFC.`8259`.Object = IETF.RFC.`8259`.Object()) {
            self.values = values
        }
    }
}

extension Amazon.Smithy.Traits {

    public subscript(_ id: String) -> IETF.RFC.`8259`.Value? {
        get { values[id] }
        set { values[id] = newValue }
    }

    public func has(_ id: String) -> Bool { values[id] != nil }

    public func text(_ id: String) -> String? { values[id]?.string }

    public var protocols: [Amazon.Smithy.`Protocol`] { values.compactMap { .init(rawValue: $0.key) } }

    public var documentation: String? { text("smithy.api#documentation") }

    public func merged(over base: Self) -> Self {
        var merged = base
        for member in values { merged.values[member.key] = member.value }
        return merged
    }
}
