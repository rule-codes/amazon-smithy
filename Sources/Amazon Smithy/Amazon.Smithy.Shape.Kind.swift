extension Amazon.Smithy.Shape {

    public enum Kind: Sendable, Hashable {

        case simple(Amazon.Smithy.Shape.Simple)

        case texts([Amazon.Smithy.Member])

        case numbers([Amazon.Smithy.Member])

        case list(Amazon.Smithy.Member)

        case map(key: Amazon.Smithy.Member, value: Amazon.Smithy.Member)

        case structure([Amazon.Smithy.Member])

        case union([Amazon.Smithy.Member])

        case operation(Amazon.Smithy.Operation)

        case resource(Amazon.Smithy.Resource)

        case service(Amazon.Smithy.Service)
    }
}

extension Amazon.Smithy.Shape.Kind {

    init(_ fields: Amazon.Smithy.Fields) throws(Amazon.Smithy.Error) {
        let type = try fields.required("type")
        switch type {
        case "enum": self = .texts(try fields.members())
        case "intEnum": self = .numbers(try fields.members())
        case "list", "set": self = .list(try fields.member("member"))
        case "map": self = .map(key: try fields.member("key"), value: try fields.member("value"))
        case "structure": self = .structure(try fields.members())
        case "union": self = .union(try fields.members())
        case "operation": self = .operation(try Amazon.Smithy.Operation(fields))
        case "resource": self = .resource(try Amazon.Smithy.Resource(fields))
        case "service": self = .service(try Amazon.Smithy.Service(fields))

        default:
            guard let simple = Amazon.Smithy.Shape.Simple(rawValue: type) else {
                throw .unsupported(type, at: fields.path("type"))
            }
            self = .simple(simple)
        }
    }

    public var members: [Amazon.Smithy.Member] {
        get {
            switch self {
            case .texts(let members), .numbers(let members), .structure(let members), .union(let members): members
            case .list(let member): [member]
            case .map(let key, let value): [key, value]
            case .simple, .operation, .resource, .service: []
            }
        }
        set {
            switch self {
            case .texts: self = .texts(newValue)
            case .numbers: self = .numbers(newValue)
            case .structure: self = .structure(newValue)
            case .union: self = .union(newValue)
            case .list: if let member = newValue.first { self = .list(member) }
            case .map: if newValue.count == 2 { self = .map(key: newValue[0], value: newValue[1]) }
            case .simple, .operation, .resource, .service: break
            }
        }
    }
}
