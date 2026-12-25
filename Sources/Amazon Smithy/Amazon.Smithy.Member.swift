extension Amazon.Smithy {

    public struct Member: Sendable, Hashable {

        public var name: String

        public var target: Amazon.Smithy.ID

        public var traits: Amazon.Smithy.Traits

        public init(_ name: String, _ target: Amazon.Smithy.ID, traits: Amazon.Smithy.Traits = Amazon.Smithy.Traits()) {
            self.name = name
            self.target = target
            self.traits = traits
        }
    }
}

extension Amazon.Smithy.Member {

    public var isRequired: Bool { traits.has("smithy.api#required") }

    init(_ name: String, _ fields: Amazon.Smithy.Fields) throws(Amazon.Smithy.Error) {
        self.init(name, try fields.target(), traits: try fields.traits())
    }
}
