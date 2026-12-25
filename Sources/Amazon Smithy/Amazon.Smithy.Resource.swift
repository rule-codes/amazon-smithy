extension Amazon.Smithy {

    public struct Resource: Sendable, Hashable {

        public var operations: [Amazon.Smithy.ID]

        public var resources: [Amazon.Smithy.ID]

        public init(operations: [Amazon.Smithy.ID] = [], resources: [Amazon.Smithy.ID] = []) {
            self.operations = operations
            self.resources = resources
        }
    }
}

extension Amazon.Smithy.Resource {

    private static let lifecycle = ["create", "put", "read", "update", "delete", "list"]

    init(_ fields: Amazon.Smithy.Fields) throws(Amazon.Smithy.Error) {
        var operations: [Amazon.Smithy.ID] = []
        for name in Self.lifecycle {
            if let target = try fields.target(name) { operations.append(target) }
        }
        operations += try fields.targets("operations")
        operations += try fields.targets("collectionOperations")
        self.init(operations: operations, resources: try fields.targets("resources"))
    }
}
