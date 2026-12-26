#if OpenAPI
    import Amazon_Smithy
    import OpenAPI

    extension Amazon.Smithy {

        struct Writer {

            let model: Amazon.Smithy.Document

            let id: Amazon.Smithy.ID

            let service: Amazon.Smithy.Service

            let traits: Amazon.Smithy.Traits

            let `protocol`: Amazon.Smithy.`Protocol`?

            private let markup: Amazon.Smithy.Markup?

            private var paths = IETF.RFC.`8259`.Object()

            private var schemas = IETF.RFC.`8259`.Object()

            private var names: [String: Amazon.Smithy.ID] = [:]

            private var waiting: [Amazon.Smithy.ID] = []

            private var bound: Set<Amazon.Smithy.ID> = []

            private var servers: [IETF.RFC.`8259`.Value] = []

            private(set) var read: [String] = []

            private(set) var unread: [Amazon.Smithy.Reading.Unread] = []

            private(set) var omitted: [String] = []
        }
    }

    extension Amazon.Smithy.Writer {

        typealias Object = IETF.RFC.`8259`.Object

        private static let streaming = "smithy.api#streaming"

        private static let written: [Amazon.Smithy.`Protocol`] = [.restJSON, .json10, .json11, .restXML, .query]

        init(model: Amazon.Smithy.Document, id: Amazon.Smithy.ID, service: Amazon.Smithy.Service, traits: Amazon.Smithy.Traits) {
            self.model = model
            self.id = id
            self.service = service
            self.traits = traits
            let chosen = Self.written.first { traits.has("\($0)") }
            self.protocol = chosen
            self.markup = chosen == .restXML || chosen == .query ? Amazon.Smithy.Markup(model, traits) : nil
        }

        private mutating func locate(_ operations: [Amazon.Smithy.ID]) {
            do throws(Amazon.Smithy.Rules.Unknown) {
                if let rules = Amazon.Smithy.Rules(traits) {
                    servers = try Amazon.Smithy.Origins(rules).servers
                    if servers.isEmpty, let stated = prevailing(operations) {
                        servers = try Amazon.Smithy.Origins(rules, stating: stated).servers
                    }
                }
            } catch {
                omitted.append("endpointRuleSet (function \(error.function))")
            }
            guard servers.isEmpty, let prefix = traits["aws.api#service"]?["endpointPrefix"]?.string else { return }
            servers = [Amazon.Smithy.Origins.server("https://\(prefix).{region}.amazonaws.com", "origin")]
        }

        private func prevailing(_ operations: [Amazon.Smithy.ID]) -> [String: IETF.RFC.`8259`.Value]? {
            let all = operations.compactMap { model[$0].map { Self.stated($0.traits) } }.filter { !$0.isEmpty }
            let counts = all.reduce(into: [:]) { counts, stated in counts[stated, default: 0] += 1 }
            return all.max { counts[$0, default: 0] < counts[$1, default: 0] }
        }

        private static func stated(_ traits: Amazon.Smithy.Traits) -> [String: IETF.RFC.`8259`.Value] {
            var stated: [String: IETF.RFC.`8259`.Value] = [:]
            for (name, parameter) in traits["smithy.rules#staticContextParams"]?.object ?? Object() { stated[name] = parameter["value"] }
            return stated
        }

        mutating func write() throws(Amazon.Smithy.Reading.Error) {
            let operations = try operations()
            locate(operations)
            for id in operations {
                let shape = try shape(id, at: "\(self.id)")
                guard case .operation(let operation) = shape.kind else { throw .model(.unexpected(at: "\(id)")) }
                guard let `protocol` else {
                    unread.append(.init(id.name, .protocols(traits.protocols)))
                    continue
                }
                if let member = try stream(operation.input) {
                    unread.append(.init(id.name, .stream(member: member.name)))
                    continue
                }
                switch `protocol` {
                case .restJSON, .restXML: try rest(id, operation, shape.traits)
                case .query: try ask(id, operation, shape.traits)
                default: try call(id, operation, shape.traits, as: `protocol`)
                }
                read.append(id.name)
            }
            while let id = waiting.popLast() {
                let shape = try shape(id, at: "\(id)")
                schemas[name(id)] = .object(try schema(shape, of: id))
            }
        }

        private func operations() throws(Amazon.Smithy.Reading.Error) -> [Amazon.Smithy.ID] {
            do throws(Amazon.Smithy.Error) {
                return try model.operations(of: service)
            } catch {
                throw .model(error)
            }
        }

        private func shape(_ id: Amazon.Smithy.ID, at place: String) throws(Amazon.Smithy.Reading.Error) -> Amazon.Smithy.Shape {
            guard let shape = model[id] else { throw .model(.unresolved(id, at: place)) }
            return shape
        }

        private func members(_ id: Amazon.Smithy.ID, of operation: Amazon.Smithy.ID) throws(Amazon.Smithy.Reading.Error) -> [Amazon.Smithy.Member] {
            guard case .structure(let members) = try shape(id, at: "\(operation)").kind else {
                throw .model(.unexpected(at: "\(id)"))
            }
            return members
        }

        private func stream(_ side: Amazon.Smithy.ID) throws(Amazon.Smithy.Reading.Error) -> Amazon.Smithy.Member? {
            for member in try members(side, of: side) {
                let shape = try shape(member.target, at: "\(side)")
                if case .union = shape.kind, shape.traits.has(Self.streaming) { return member }
            }
            return nil
        }

        private func isError(_ member: Amazon.Smithy.Member, of id: Amazon.Smithy.ID) throws(Amazon.Smithy.Reading.Error) -> Bool {
            try shape(member.target, at: "\(id)").traits.has("smithy.api#error")
        }

        private func name(_ id: Amazon.Smithy.ID) -> String { service.renamed[id] ?? id.name }

        var description: IETF.RFC.`8259`.Value {
            var info = Object()
            info["title"] = .string(traits.text("smithy.api#title") ?? id.name)
            info["version"] = .string(service.version.value)
            if let text = traits.documentation { info["description"] = .string(text) }
            var components = Object()
            components["schemas"] = .object(schemas)
            var root = Object()
            root["openapi"] = "3.1.0"
            root["info"] = .object(info)
            if !servers.isEmpty { root["servers"] = .array(.init(servers)) }
            root["paths"] = .object(paths)
            if let signing = traits["aws.auth#sigv4"]?["name"] {
                components["securitySchemes"] = [
                    "sigv4": [
                        "type": "apiKey", "name": "Authorization", "in": "header",
                        "x-amazon-apigateway-authtype": "awsSigv4", "x-signing-name": signing,
                    ]
                ]
                root["security"] = [["sigv4": []]]
            }
            root["components"] = .object(components)
            if let `protocol` { root["x-protocol"] = .string("\(`protocol`)") }
            return .object(root)
        }
    }

    extension Amazon.Smithy.Writer {

        private mutating func call(
            _ id: Amazon.Smithy.ID,
            _ operation: Amazon.Smithy.Operation,
            _ traits: Amazon.Smithy.Traits,
            as `protocol`: Amazon.Smithy.`Protocol`
        ) throws(Amazon.Smithy.Reading.Error) {
            let type = "application/x-amz-json-\(`protocol` == .json10 ? "1.0" : "1.1")"
            let target = "\(self.id.name).\(id.name)"
            var written = try head(id, operation, traits)
            written["parameters"] = [
                ["name": "X-Amz-Target", "in": "header", "required": true, "schema": ["type": "string", "const": .string(target)]]
            ]
            let input = try members(operation.input, of: id).isEmpty ? Self.empty : try reference(operation.input, at: "\(id)")
            written["requestBody"] = .object(Self.body(type, input, required: true))
            if let stream = try stream(operation.output) {
                written["responses"] = .object(try events(stream, of: operation, "200", at: id))
                return try put(written, "post", at: "/#X-Amz-Target=\(target)")
            }
            let output = try members(operation.output, of: id).isEmpty ? nil : try reference(operation.output, at: "\(id)")
            written["responses"] = .object(Self.responses(["200"], output.map { (type, $0) }))
            try put(written, "post", at: "/#X-Amz-Target=\(target)")
        }

        private mutating func ask(
            _ id: Amazon.Smithy.ID,
            _ operation: Amazon.Smithy.Operation,
            _ traits: Amazon.Smithy.Traits
        ) throws(Amazon.Smithy.Reading.Error) {
            var written = try head(id, operation, traits)
            let marks = [("Action", id.name), ("Version", service.version.value)]
            let asked = try structure(try members(operation.input, of: id), of: operation.input)
            var properties = Object()
            var required: [IETF.RFC.`8259`.Value] = []
            for (name, value) in marks {
                properties[name] = ["type": "string", "const": .string(value)]
                required.append(.string(name))
            }
            for member in asked["properties"]?.object ?? Object() { properties[member.key] = member.value }
            for name in asked["required"]?.array ?? [] { required.append(name) }
            var form = Object()
            form["type"] = "object"
            form["properties"] = .object(properties)
            form["required"] = .array(.init(required))
            written["requestBody"] = [
                "required": true,
                "content": ["application/x-www-form-urlencoded": ["schema": .object(form), "x-style": "dotted"]],
            ]
            var reply: (String, Object)?
            if try !members(operation.output, of: id).isEmpty {
                var schema = try reference(operation.output, at: "\(id)")
                if let markup { schema["xml"] = .object(markup.root("\(id.name)Result", within: "\(id.name)Response")) }
                reply = ("text/xml", schema)
            }
            written["responses"] = .object(Self.responses(["200"], reply))
            try put(written, "post", at: "/?" + marks.map { "\($0.0)=\($0.1)" }.joined(separator: "&"))
        }

        private mutating func head(
            _ id: Amazon.Smithy.ID,
            _ operation: Amazon.Smithy.Operation,
            _ traits: Amazon.Smithy.Traits
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            var written = Object()
            written["operationId"] = .string(id.name)
            if let text = traits.documentation { written["description"] = .string(text) }
            if traits.has("smithy.api#deprecated") { written["deprecated"] = true }
            if id.name.hasPrefix("List") { written["x-lists"] = true }
            if let prefix = traits["smithy.api#endpoint"]?["hostPrefix"]?.string {
                let labels = try labels(of: operation.input, at: id)
                if let server = server(of: traits).flatMap({ Amazon.Smithy.Origins.prefixed($0, by: prefix, labels) }) {
                    written["servers"] = [server]
                } else {
                    omitted.append("\(id.name) (host prefix \(prefix))")
                }
            }
            var errors: [IETF.RFC.`8259`.Value] = []
            var thrown = operation.errors + service.errors
            if let stream = try stream(operation.output) {
                for member in try union(stream.target, at: id) where try isError(member, of: id) && !thrown.contains(member.target) {
                    thrown.append(member.target)
                }
            }
            for error in thrown {
                let shape = try shape(error, at: "\(id)")
                var refusal = Object()
                refusal["name"] = .string(name(error))
                if let status = shape.traits["smithy.api#httpError"] { refusal["status"] = status }
                if let text = shape.traits.documentation { refusal["description"] = .string(text) }
                errors.append(.object(refusal))
            }
            if !errors.isEmpty { written["x-errors"] = .array(.init(errors)) }
            return written
        }

        private func labels(of input: Amazon.Smithy.ID, at id: Amazon.Smithy.ID) throws(Amazon.Smithy.Reading.Error) -> [String: String] {
            var labels: [String: String] = [:]
            for member in try members(input, of: id) where member.traits.has("smithy.api#hostLabel") {
                if case .header(let name) = Amazon.Smithy.Binding(member), member.isRequired { labels[member.name] = name }
            }
            return labels
        }

        private func server(of traits: Amazon.Smithy.Traits) -> IETF.RFC.`8259`.Value? {
            let stated = Self.stated(traits)
            guard !stated.isEmpty, let rules = Amazon.Smithy.Rules(self.traits) else { return servers.first }
            do throws(Amazon.Smithy.Rules.Unknown) {
                guard let endpoint = try Amazon.Smithy.Origins.endpoint(rules, stated) else { return servers.first }
                let signing = endpoint.signing.flatMap { $0 == self.traits["aws.auth#sigv4"]?["name"]?.string ? nil : $0 }
                guard signing != nil || endpoint.url != servers.first?["url"]?.string else { return servers.first }
                return Amazon.Smithy.Origins.server(endpoint.url, "origin", signing: signing)
            } catch {
                return servers.first
            }
        }

        private func union(_ target: Amazon.Smithy.ID, at id: Amazon.Smithy.ID) throws(Amazon.Smithy.Reading.Error) -> [Amazon.Smithy.Member] {
            guard case .union(let members) = try shape(target, at: "\(id)").kind else { throw .model(.unexpected(at: "\(target)")) }
            return members
        }

        private mutating func events(
            _ stream: Amazon.Smithy.Member,
            of operation: Amazon.Smithy.Operation,
            _ status: String,
            at id: Amazon.Smithy.ID
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            var headers = Object()
            var statuses = [status]
            for member in try members(operation.output, of: id) where member.name != stream.name {
                switch Amazon.Smithy.Binding(member) {
                case .header(let name) where markup != nil || `protocol` == .restJSON: headers[name] = .object(try header(member, at: id))
                case .prefix(let name) where markup != nil || `protocol` == .restJSON: headers[name + "*"] = .object(try header(member, at: id))
                case .status where markup != nil || `protocol` == .restJSON: statuses.append("2XX")
                default: omitted.append("\(id.name).\(member.name) (beside an event stream)")
                }
            }
            var media = Object()
            media["schema"] = .object(try reference(stream.target, at: "\(id)"))
            if markup != nil { media["x-parts"] = "application/xml" }
            var response = Object()
            response["description"] = ""
            if !headers.isEmpty { response["headers"] = .object(headers) }
            response["content"] = ["application/vnd.amazon.eventstream": .object(media)]
            return Object(statuses.map { (key: $0, value: .object(response)) })
        }

        private static let empty: Object = {
            var object = Object()
            object["type"] = "object"
            object["additionalProperties"] = false
            return object
        }()

        private static func media(_ schema: Object) -> IETF.RFC.`8259`.Value { ["schema": .object(schema)] }

        private static func body(_ type: String, _ schema: Object, required: Bool) -> Object {
            var body = Object()
            body["required"] = .bool(required)
            body["content"] = .object(Object([(key: type, value: media(schema))]))
            return body
        }

        private static func responses(
            _ statuses: [String],
            _ content: (type: String, schema: Object)?,
            _ headers: Object = Object()
        ) -> Object {
            var response = Object()
            response["description"] = ""
            if !headers.isEmpty { response["headers"] = .object(headers) }
            if let content {
                response["content"] = .object(Object([(key: content.type, value: media(content.schema))]))
            }
            return Object(statuses.map { (key: $0, value: .object(response)) })
        }

        private mutating func put(_ operation: Object, _ method: String, at key: String, place: String? = nil) throws(Amazon.Smithy.Reading.Error) {
            var item = paths[key]?.object ?? Object()
            guard item[method] == nil else { throw .duplicate("\(method.uppercased()) \(key)") }
            item[method] = .object(operation)
            if let place { item["x-place"] = .string(place) }
            paths[key] = .object(item)
        }
    }

    extension Amazon.Smithy.Writer {

        private mutating func rest(
            _ id: Amazon.Smithy.ID,
            _ operation: Amazon.Smithy.Operation,
            _ traits: Amazon.Smithy.Traits
        ) throws(Amazon.Smithy.Reading.Error) {
            guard let http = traits["smithy.api#http"], let method = http["method"]?.string, let uri = http["uri"]?.string else {
                throw .binding("smithy.api#http", at: "\(id)")
            }
            let address = Amazon.Smithy.Address(uri)
            var parameters: [IETF.RFC.`8259`.Value] = []
            var rest: [Amazon.Smithy.Member] = []
            var payload: Amazon.Smithy.Member?
            var typed = false
            let input = try members(operation.input, of: id)
            for member in input {
                let binding = Amazon.Smithy.Binding(member)
                switch binding {
                case .body: rest.append(member)
                case .payload: payload = member

                case .label, .query, .fields, .header, .prefix:
                    if case .header(let name) = binding, name.lowercased() == "content-type" { typed = true }
                    parameters.append(.object(try parameter(member, binding, address, at: id)))

                case .status: throw .binding("smithy.api#httpResponseCode", at: "\(id)/\(member.name)")
                }
            }
            var written = try head(id, operation, traits)
            if !parameters.isEmpty { written["parameters"] = .array(.init(parameters)) }
            if let payload {
                var content = Object()
                for (type, schema) in try self.content(payload, at: id, typed: typed) {
                    content[type] = Self.media(schema)
                }
                written["requestBody"] = ["required": .bool(payload.isRequired), "content": .object(content)]
            } else if !rest.isEmpty {
                let required = rest.contains(where: \.isRequired)
                written["requestBody"] = .object(
                    Self.body(type, try part(operation.input, rest.count == input.count, at: id), required: required)
                )
            }
            let status = http["code"]?.number?.int ?? 200
            if let stream = try stream(operation.output) {
                written["responses"] = .object(try events(stream, of: operation, "\(status)", at: id))
            } else {
                let isUnwrapped = traits.has("aws.customizations#s3UnwrappedXmlOutput")
                written["responses"] = .object(try reply(id, operation, status, isUnwrapped: isUnwrapped))
            }
            try put(written, method.lowercased(), at: address.key, place: address.place)
        }

        private mutating func reply(
            _ id: Amazon.Smithy.ID,
            _ operation: Amazon.Smithy.Operation,
            _ status: Int,
            isUnwrapped: Bool
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            let output = try members(operation.output, of: id)
            var rest: [Amazon.Smithy.Member] = []
            var payload: Amazon.Smithy.Member?
            var headers = Object()
            var statuses = ["\(status)"]
            var typing: (name: String, member: Amazon.Smithy.Member)?
            for member in output {
                switch Amazon.Smithy.Binding(member) {
                case .payload: payload = member

                case .header(let name) where name.lowercased() == "content-type": typing = (name, member)
                case .header(let name): headers[name] = .object(try header(member, at: id))
                case .prefix(let name): headers[name + "*"] = .object(try header(member, at: id))
                case .status: statuses.append("2XX")
                case .body, .label, .query, .fields: rest.append(member)
                }
            }
            let isBytes = try payload.map { payload throws(Amazon.Smithy.Reading.Error) in
                if case .simple(.blob) = try shape(payload.target, at: "\(id)").kind { true } else { false }
            }
            if let typing {
                if isBytes ?? rest.isEmpty {
                    headers[typing.name] = .object(try header(typing.member, at: id))
                } else {
                    omitted.append("\(id.name).\(typing.member.name) (header \(typing.name))")
                }
            }
            if let payload {
                var content = try content(payload, at: id, typed: false).first
                if typing != nil, isBytes == true { content?.type = "*/*" }
                return Self.responses(statuses, content, headers)
            }
            guard !rest.isEmpty else { return Self.responses(statuses, nil, headers) }
            if isUnwrapped, let member = rest.first {
                var schema = try value(member, at: "\(id)")
                if let markup { schema["xml"] = .object(markup.root(Amazon.Smithy.Markup.name(member.traits) ?? member.name)) }
                return Self.responses(statuses, (type, schema), headers)
            }
            return Self.responses(
                statuses,
                (type, try part(operation.output, rest.count == output.count, at: id)),
                headers
            )
        }

        private mutating func header(
            _ member: Amazon.Smithy.Member,
            at id: Amazon.Smithy.ID
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            var written = Object()
            if let text = member.traits.documentation { written["description"] = .string(text) }
            if member.isRequired { written["required"] = true }
            written["schema"] = .object(try inline(member, .header, at: "\(id)"))
            return written
        }

        private mutating func part(
            _ target: Amazon.Smithy.ID,
            _ isWhole: Bool,
            at id: Amazon.Smithy.ID
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            if !isWhole { bound.insert(target) }
            return try root(target, Amazon.Smithy.Traits(), at: id)
        }

        private var type: String { markup == nil ? "application/json" : "application/xml" }

        private mutating func root(
            _ target: Amazon.Smithy.ID,
            _ traits: Amazon.Smithy.Traits,
            at id: Amazon.Smithy.ID
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            var written = try reference(target, at: "\(id)")
            guard let markup else { return written }
            let shape = try shape(target, at: "\(id)")
            let name = Amazon.Smithy.Markup.name(traits) ?? Amazon.Smithy.Markup.name(shape.traits) ?? target.name
            written["xml"] = .object(markup.root(name))
            return written
        }

        private mutating func content(
            _ member: Amazon.Smithy.Member,
            at id: Amazon.Smithy.ID,
            typed: Bool
        ) throws(Amazon.Smithy.Reading.Error) -> [(type: String, schema: Object)] {
            let shape = try shape(member.target, at: "\(id)")
            let media = shape.traits.text("smithy.api#mediaType")
            switch shape.kind {
            case .simple(.blob):
                let bytes = Object([(key: "type", value: "string"), (key: "format", value: "binary")])
                if typed { return ["application/octet-stream", "application/json", "text/plain"].map { ($0, bytes) } }
                return [(media ?? "application/octet-stream", bytes)]

            case .simple(.string), .texts:
                return [(media ?? "text/plain", Object([(key: "type", value: "string")]))]

            default:
                return [(type, try root(member.target, member.traits, at: id))]
            }
        }

        private mutating func parameter(
            _ member: Amazon.Smithy.Member,
            _ binding: Amazon.Smithy.Binding,
            _ address: Amazon.Smithy.Address,
            at id: Amazon.Smithy.ID
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            let format: Amazon.Smithy.Moment
            var written = Object()
            switch binding {
            case .label:
                guard let label = address.labels[member.name] else {
                    throw .binding("smithy.api#httpLabel", at: "\(id)/\(member.name)")
                }
                written["name"] = .string(label.name)
                written["in"] = "path"
                if label.isGreedy { written["allowReserved"] = true }
                format = .text

            case .query(let name):
                written["name"] = .string(name)
                written["in"] = "query"
                format = .text

            case .fields:
                written["name"] = .string(member.name)
                written["in"] = "query"
                written["style"] = "form"
                written["explode"] = true
                format = .text

            case .header(let name):
                written["name"] = .string(name)
                written["in"] = "header"
                format = .header

            case .prefix(let name):
                written["name"] = .string(name + "*")
                written["in"] = "header"
                format = .header

            case .body, .payload, .status:
                throw .binding(member.name, at: "\(id)")
            }
            written["required"] = .bool(member.isRequired)
            if let text = member.traits.documentation { written["description"] = .string(text) }
            written["schema"] = .object(try inline(member, format, at: "\(id)"))
            return written
        }
    }

    extension Amazon.Smithy.Writer {

        private mutating func reference(_ target: Amazon.Smithy.ID, at place: String) throws(Amazon.Smithy.Reading.Error) -> Object {
            let name = name(target)
            if let held = names[name] {
                guard held == target else { throw .duplicate(name) }
            } else {
                _ = try shape(target, at: place)
                names[name] = target
                waiting.append(target)
            }
            return Object([(key: "$ref", value: .string("#/components/schemas/\(name)"))])
        }

        private mutating func value(
            _ member: Amazon.Smithy.Member,
            at place: String
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            let shape = try shape(member.target, at: place)
            var written = try value(member, shape, at: place)
            if let xml = markup?.property(member, shape) {
                var held = written["xml"]?.object ?? Object()
                for part in xml { held[part.key] = part.value }
                written["xml"] = .object(held)
            }
            return written
        }

        private mutating func value(
            _ member: Amazon.Smithy.Member,
            _ shape: Amazon.Smithy.Shape,
            at place: String
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            if markup != nil, Amazon.Smithy.Markup.isFlattened(member) {
                switch shape.kind {
                case .list(var item):
                    let name = Amazon.Smithy.Markup.name(member.traits) ?? member.name
                    item.traits["smithy.api#xmlName"] = .string(name)
                    var written = Object()
                    written["type"] = "array"
                    written["items"] = .object(try self.item(item, at: place))
                    Self.constrain(&written, shape.traits, shape.kind)
                    Self.describe(&written, member.traits)
                    return written

                case .map(let key, let value):
                    var written = Object()
                    written["type"] = "object"
                    written["additionalProperties"] = .object(try self.value(value, at: place))
                    written["xml"] = .object(Amazon.Smithy.Markup.entries(key, value, isFlattened: true))
                    Self.describe(&written, member.traits)
                    return written

                default: break
                }
            }
            switch shape.kind {
            case .simple: return try inline(member, markup == nil ? .number : .text, at: place)

            case .texts, .numbers, .list, .map, .structure, .union:
                var written = try reference(member.target, at: place)
                Self.describe(&written, member.traits)
                return written

            case .operation, .resource, .service: throw .model(.unexpected(at: place))
            }
        }

        private mutating func item(_ member: Amazon.Smithy.Member, at place: String) throws(Amazon.Smithy.Reading.Error) -> Object {
            var written = try value(member, try shape(member.target, at: place), at: place)
            guard markup != nil else { return written }
            var xml = written["xml"]?.object ?? Object()
            for part in Amazon.Smithy.Markup.item(member) { xml[part.key] = part.value }
            written["xml"] = .object(xml)
            return written
        }

        private mutating func inline(
            _ member: Amazon.Smithy.Member,
            _ moment: Amazon.Smithy.Moment,
            at place: String
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            let shape = try shape(member.target, at: place)
            let traits = member.traits.merged(over: shape.traits)
            var written = Object()
            switch shape.kind {
            case .simple(let simple):
                written = Self.simple(simple, Amazon.Smithy.Moment(traits) ?? moment)

            case .list(let item):
                written["type"] = "array"
                written["items"] = .object(try inline(item, moment, at: "\(member.target)"))

            case .map(_, let value):
                written["type"] = "object"
                written["additionalProperties"] = .object(try inline(value, moment, at: "\(member.target)"))

            case .texts, .numbers, .structure, .union: return try reference(member.target, at: place)
            case .operation, .resource, .service: throw .model(.unexpected(at: place))
            }
            Self.constrain(&written, traits, shape.kind)
            Self.describe(&written, traits)
            return written
        }

        private mutating func schema(
            _ shape: Amazon.Smithy.Shape,
            of id: Amazon.Smithy.ID
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            var written = Object()
            switch shape.kind {
            case .simple(let simple): written = Self.simple(simple, Amazon.Smithy.Moment(shape.traits) ?? (markup == nil ? .number : .text))

            case .texts(let members), .numbers(let members):
                var values: [IETF.RFC.`8259`.Value] = []
                for member in members { values.append(member.traits["smithy.api#enumValue"] ?? .string(member.name)) }
                written["type"] = if case .texts = shape.kind { "string" } else { "integer" }
                written["enum"] = .array(.init(values))

            case .list(let member):
                written["type"] = "array"
                written["items"] = .object(try item(member, at: "\(id)"))
                if markup != nil { written["xml"] = .object(Amazon.Smithy.Markup.wrapped) }

            case .map(let key, let member):
                written["type"] = "object"
                written["additionalProperties"] = .object(try value(member, at: "\(id)"))
                if markup != nil { written["xml"] = .object(Amazon.Smithy.Markup.entries(key, member, isFlattened: false)) }

            case .structure(let members):
                written = try structure(members, of: id)

            case .union(let members):
                var choices: [IETF.RFC.`8259`.Value] = []
                let isStream = shape.traits.has(Self.streaming)
                for member in members {
                    if isStream, try isError(member, of: id) { continue }
                    choices.append(.object(try isStream ? event(member, of: id) : choice(member, of: id)))
                }
                written["oneOf"] = .array(.init(choices))

            case .operation, .resource, .service: throw .model(.unexpected(at: "\(id)"))
            }
            Self.constrain(&written, shape.traits, shape.kind)
            Self.describe(&written, shape.traits)
            return written
        }

        private mutating func structure(
            _ members: [Amazon.Smithy.Member],
            of id: Amazon.Smithy.ID
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            var properties = Object()
            var required: [IETF.RFC.`8259`.Value] = []
            for member in members where !bound.contains(id) || Amazon.Smithy.Binding(member) == .body {
                let key = key(member)
                properties[key] = .object(try placed(member, of: id))
                if member.isRequired { required.append(.string(key)) }
            }
            guard !properties.isEmpty else { return Self.empty }
            var written = Object()
            written["type"] = "object"
            written["properties"] = .object(properties)
            if !required.isEmpty { written["required"] = .array(.init(required)) }
            return written
        }

        private mutating func placed(
            _ member: Amazon.Smithy.Member,
            of id: Amazon.Smithy.ID
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            guard member.traits.has("smithy.api#eventPayload") || member.traits.has("smithy.api#eventHeader") else {
                return try value(member, at: "\(id)")
            }
            if member.traits.has("smithy.api#eventHeader") {
                var written = try inline(member, .number, at: "\(id)")
                written["x-event"] = "header"
                return written
            }
            var written = try value(member, at: "\(id)")
            written["x-event"] = "payload"
            let shape = try shape(member.target, at: "\(id)")
            if let markup, case .structure = shape.kind {
                written["xml"] = .object(markup.root(Amazon.Smithy.Markup.name(shape.traits) ?? member.target.name))
            }
            return written
        }

        private mutating func event(
            _ member: Amazon.Smithy.Member,
            of id: Amazon.Smithy.ID
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            Self.choice(member.name, try reference(member.target, at: "\(id)"))
        }

        private mutating func choice(
            _ member: Amazon.Smithy.Member,
            of id: Amazon.Smithy.ID
        ) throws(Amazon.Smithy.Reading.Error) -> Object {
            Self.choice(key(member), try value(member, at: "\(id)"))
        }

        private static func choice(_ key: String, _ value: Object) -> Object {
            var written = Object()
            written["type"] = "object"
            written["properties"] = .object(Object([(key: key, value: .object(value))]))
            written["required"] = .array([.string(key)])
            written["additionalProperties"] = false
            return written
        }

        private func key(_ member: Amazon.Smithy.Member) -> String {
            guard `protocol` == .restJSON else { return member.name }
            return member.traits.text("smithy.api#jsonName") ?? member.name
        }

        private static func simple(_ simple: Amazon.Smithy.Shape.Simple, _ moment: Amazon.Smithy.Moment) -> Object {
            let (type, format): (String?, String?) =
                switch simple {
                case .blob: ("string", "byte")
                case .boolean: ("boolean", nil)
                case .string: ("string", nil)
                case .byte: ("integer", "int8")
                case .short: ("integer", "int16")
                case .integer: ("integer", "int32")
                case .long: ("integer", "int64")
                case .bigInteger: ("integer", nil)
                case .float: ("number", "float")
                case .double: ("number", "double")
                case .bigDecimal: ("number", nil)
                case .timestamp: (moment == .number ? "number" : "string", moment.rawValue)
                case .document: (nil, nil)
                }
            var written = Object()
            if let type { written["type"] = .string(type) }
            if let format { written["format"] = .string(format) }
            return written
        }

        private static func describe(_ schema: inout Object, _ traits: Amazon.Smithy.Traits) {
            if let text = traits.documentation { schema["description"] = .string(text) }
            if traits.has("smithy.api#deprecated") { schema["deprecated"] = true }
            if let value = traits["smithy.api#default"], !value.isNull { schema["default"] = value }
        }

        private static func constrain(
            _ schema: inout Object,
            _ traits: Amazon.Smithy.Traits,
            _ kind: Amazon.Smithy.Shape.Kind
        ) {
            let suffix =
                switch kind {
                case .list: "Items"
                case .map: "Properties"
                default: "Length"
                }
            if case .simple(.blob) = kind {
            } else if let length = traits["smithy.api#length"] {
                if let value = length["min"] { schema["min\(suffix)"] = value }
                if let value = length["max"] { schema["max\(suffix)"] = value }
            }
            if let range = traits["smithy.api#range"] {
                if let value = range["min"] { schema["minimum"] = value }
                if let value = range["max"] { schema["maximum"] = value }
            }
            if let pattern = traits.text("smithy.api#pattern") { schema["pattern"] = .string(pattern) }
            if traits.has("smithy.api#uniqueItems") { schema["uniqueItems"] = true }
            if traits.has("smithy.api#sensitive") { schema["x-sensitive"] = true }
        }
    }
#endif
