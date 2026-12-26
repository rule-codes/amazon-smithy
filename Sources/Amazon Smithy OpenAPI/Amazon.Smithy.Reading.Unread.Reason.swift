#if OpenAPI
    public import Amazon_Smithy

    extension Amazon.Smithy.Reading.Unread {

        public enum Reason: Sendable, Hashable {

            case stream(member: String)

            case protocols([Amazon.Smithy.`Protocol`])
        }
    }

    extension Amazon.Smithy.Reading.Unread.Reason: CustomStringConvertible {

        public var description: String {
            switch self {
            case .stream(let member): "\(member) of the request is an event stream"
            case .protocols(let names): names.isEmpty ? "the service names no protocol" : "no reader for \(names.map(\.description).joined(separator: ", "))"
            }
        }
    }
#endif
