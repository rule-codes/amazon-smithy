import Product_Macro
public import Version

extension Amazon.Smithy {

    @Memberwise
    public struct Service: Sendable, Hashable {

        public var version: Version.Opaque = ""

        public var operations: [Amazon.Smithy.ID] = []

        public var resources: [Amazon.Smithy.ID] = []

        public var errors: [Amazon.Smithy.ID] = []

        public var renamed: [Amazon.Smithy.ID: String] = [:]
    }
}

extension Amazon.Smithy.Service {

    init(_ fields: Amazon.Smithy.Fields) throws(Amazon.Smithy.Error) {
        var renamed: [Amazon.Smithy.ID: String] = [:]
        if let names = try fields.fields("rename") {
            for (key, _) in names.object {
                guard let id = Amazon.Smithy.ID(key) else { throw .unexpected(at: names.path(key)) }
                renamed[id] = try names.required(key)
            }
        }
        self.init(
            version: Version.Opaque(try fields.text("version") ?? ""),
            operations: try fields.targets("operations"),
            resources: try fields.targets("resources"),
            errors: try fields.targets("errors"),
            renamed: renamed
        )
    }
}
