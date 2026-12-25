extension Amazon.Smithy {

    public enum Error: Swift.Error, Hashable {

        case missing(String, at: String)

        case unexpected(at: String)

        case unsupported(String, at: String)

        case unresolved(Amazon.Smithy.ID, at: String)
    }
}

extension Amazon.Smithy.Error: CustomStringConvertible {

    public var description: String {
        switch self {
        case .missing(let name, let place): "\(place): \(name) is missing"
        case .unexpected(let place): "\(place): a value of another kind stands here"
        case .unsupported(let name, let place): "\(place): \(name) is not one Smithy 2.0 defines"
        case .unresolved(let id, let place): "\(place): the model defines no shape \(id)"
        }
    }
}
