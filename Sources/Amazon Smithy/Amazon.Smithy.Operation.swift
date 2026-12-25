extension Amazon.Smithy {

    public struct Operation: Sendable, Hashable {

        public var input: Amazon.Smithy.ID

        public var output: Amazon.Smithy.ID

        public var errors: [Amazon.Smithy.ID]

        public init(
            input: Amazon.Smithy.ID = .unit,
            output: Amazon.Smithy.ID = .unit,
            errors: [Amazon.Smithy.ID] = []
        ) {
            self.input = input
            self.output = output
            self.errors = errors
        }
    }
}

extension Amazon.Smithy.Operation {

    init(_ fields: Amazon.Smithy.Fields) throws(Amazon.Smithy.Error) {
        self.init(
            input: try fields.target("input") ?? .unit,
            output: try fields.target("output") ?? .unit,
            errors: try fields.targets("errors")
        )
    }
}
