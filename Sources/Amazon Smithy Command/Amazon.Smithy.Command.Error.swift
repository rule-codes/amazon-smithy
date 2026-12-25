#if Command
    public import Amazon_Smithy_OpenAPI

    extension Amazon.Smithy.Command {

        public enum Error: Swift.Error {

            case file(String, any Swift.Error)

            case model(String, Amazon.Smithy.Error)

            case reading(String, Amazon.Smithy.Reading.Error)
        }
    }

    extension Amazon.Smithy.Command.Error: CustomStringConvertible {

        public var description: String {
            switch self {
            case .file(let path, let error): "\(path): \(error)"
            case .model(let path, let error): "\(path): \(error)"
            case .reading(let path, let error): "\(path): \(error)"
            }
        }
    }
#endif
