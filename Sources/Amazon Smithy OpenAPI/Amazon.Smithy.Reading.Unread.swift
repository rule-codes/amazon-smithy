#if OpenAPI
    public import Amazon_Smithy

    extension Amazon.Smithy.Reading {

        public struct Unread: Sendable, Hashable {

            public var operation: String

            public var reason: Reason

            public init(_ operation: String, _ reason: Reason) {
                self.operation = operation
                self.reason = reason
            }
        }
    }

    extension Amazon.Smithy.Reading.Unread: CustomStringConvertible {

        public var description: String { "\(operation): \(reason)" }
    }
#endif
