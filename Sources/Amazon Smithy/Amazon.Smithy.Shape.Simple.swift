extension Amazon.Smithy.Shape {

    public enum Simple: String, Sendable, Hashable, CaseIterable {

        case blob

        case boolean

        case string

        case byte

        case short

        case integer

        case long

        case float

        case double

        case bigInteger

        case bigDecimal

        case timestamp

        case document
    }
}

extension Amazon.Smithy.Shape.Simple {

    init?(prelude name: String) {
        let name = name.hasPrefix("Primitive") ? name.dropFirst("Primitive".count) : name[...]
        self.init(rawValue: name.prefix(1).lowercased() + name.dropFirst())
    }
}
