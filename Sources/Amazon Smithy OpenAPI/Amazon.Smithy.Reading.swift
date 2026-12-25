#if OpenAPI
    public import Amazon_Smithy
    public import OpenAPI

    extension Amazon.Smithy {

        public struct Reading: Sendable, Hashable {

            public var document: OpenAPI.Document

            public var `protocol`: Amazon.Smithy.`Protocol`?

            public var operations: [String]

            public var unread: [Amazon.Smithy.Reading.Unread]

            public var omitted: [String]

            public init(
                document: OpenAPI.Document,
                protocol: Amazon.Smithy.`Protocol`?,
                operations: [String],
                unread: [Amazon.Smithy.Reading.Unread] = [],
                omitted: [String] = []
            ) {
                self.document = document
                self.`protocol` = `protocol`
                self.operations = operations
                self.unread = unread
                self.omitted = omitted
            }
        }
    }

    extension Amazon.Smithy.Reading {

        public init(
            _ model: Amazon.Smithy.Document,
            service id: Amazon.Smithy.ID? = nil
        ) throws(Amazon.Smithy.Reading.Error) {
            let services = model.services
            guard let id = id ?? (services.count == 1 ? services[0] : nil), let shape = model[id],
                case .service(let service) = shape.kind
            else { throw .service(id) }
            var writer = Amazon.Smithy.Writer(model: model, id: id, service: service, traits: shape.traits)
            try writer.write()
            let document: OpenAPI.Document
            do throws(OpenAPI.Error) {
                document = try OpenAPI.Document(writer.description)
            } catch {
                throw .description(error)
            }
            self.init(
                document: document,
                protocol: writer.protocol,
                operations: writer.read,
                unread: writer.unread,
                omitted: writer.omitted
            )
        }
    }
#endif
