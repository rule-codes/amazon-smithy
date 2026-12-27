extension Amazon.Smithy {

    public struct ID: Sendable, Hashable {

        public var namespace: String

        public var name: String

        public var member: String?

        public init(namespace: String, name: String, member: String? = nil) {
            self.namespace = namespace
            self.name = name
            self.member = member
        }
    }
}

extension Amazon.Smithy.ID: LosslessStringConvertible {

    public init?(_ description: String) {
        let parts = description.split(separator: "#", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty else { return nil }
        let names = parts[1].split(separator: "$", omittingEmptySubsequences: false)
        guard let name = names.first, names.count <= 2, names.allSatisfy({ !$0.isEmpty }) else { return nil }
        self.init(namespace: String(parts[0]), name: String(name), member: names.dropFirst().first.map(String.init))
    }

    public var description: String { "\(namespace)#\(name)" + (member.map { "$\($0)" } ?? "") }
}

extension Amazon.Smithy.ID {

    static let prelude = "smithy.api"

    public static let unit = Self(namespace: prelude, name: "Unit")

    var shape: Self { Self(namespace: namespace, name: name) }
}
