#if OpenAPI
    public import Amazon_Smithy
    public import OpenAPI

    extension Amazon.Smithy.Reading {

        public enum Error: Swift.Error {

            case service(Amazon.Smithy.ID?)

            case model(Amazon.Smithy.Error)

            case binding(String, at: String)

            case duplicate(String)

            case description(OpenAPI.Error)
        }
    }

    extension Amazon.Smithy.Reading.Error: CustomStringConvertible {

        public var description: String {
            switch self {
            case .service(let id): id.map { "the model holds no service \($0)" } ?? "the model holds no service"
            case .model(let error): "\(error)"
            case .binding(let name, let place): "\(place): the binding \(name) cannot be read"
            case .duplicate(let name): "two shapes or addresses are written as \(name)"
            case .description(let error): "\(error)"
            }
        }
    }

    extension Amazon.Smithy.Reading.Error: Swift.Equatable {}
    extension Amazon.Smithy.Reading.Error: Swift.Hashable {}
#endif
