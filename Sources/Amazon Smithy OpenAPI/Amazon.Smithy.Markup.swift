#if OpenAPI
    import Amazon_Smithy
    import OpenAPI

    extension Amazon.Smithy {

        struct Markup {

            private let namespace: String?

            private let namespaces: [String: String]
        }
    }

    extension Amazon.Smithy.Markup {

        typealias Object = IETF.RFC.`8259`.Object

        init(_ model: Amazon.Smithy.Document, _ service: Amazon.Smithy.Traits) {
            var namespaces: [String: String] = [:]
            for shape in model.names.compactMap({ model[$0] }) {
                for traits in shape.kind.members.map(\.traits) + [shape.traits] {
                    guard let stated = traits["smithy.api#xmlNamespace"], let prefix = stated["prefix"]?.string else { continue }
                    namespaces[prefix] = stated["uri"]?.string
                }
            }
            self.init(namespace: service["smithy.api#xmlNamespace"]?["uri"]?.string, namespaces: namespaces)
        }

        func root(_ name: String, within outer: String? = nil) -> Object {
            var written = Object()
            written["name"] = .string(name)
            if let namespace { written["namespace"] = .string(namespace) }
            if let outer { written["x-within"] = .string(outer) }
            return written
        }

        func property(_ member: Amazon.Smithy.Member, _ target: Amazon.Smithy.Shape) -> Object? {
            var written = Object()
            let stated = Self.name(member.traits)
            if stated != nil || Self.name(target.traits) != nil {
                let parts = (stated ?? member.name).split(separator: ":", maxSplits: 1).map(String.init)
                written["name"] = .string(parts.last ?? member.name)
                if parts.count == 2 {
                    written["prefix"] = .string(parts[0])
                    if let namespace = namespaces[parts[0]] { written["namespace"] = .string(namespace) }
                }
            }
            if member.traits.has("smithy.api#xmlAttribute") { written["attribute"] = true }
            return written.isEmpty ? nil : written
        }

        static let flattened = "smithy.api#xmlFlattened"

        static func isFlattened(_ member: Amazon.Smithy.Member) -> Bool { member.traits.has(flattened) }

        static func name(_ traits: Amazon.Smithy.Traits) -> String? { traits.text("smithy.api#xmlName") }

        static func item(_ member: Amazon.Smithy.Member) -> Object { Object([(key: "name", value: .string(name(member.traits) ?? "member"))]) }

        static let wrapped = Object([(key: "wrapped", value: true)])

        static func entries(_ key: Amazon.Smithy.Member, _ value: Amazon.Smithy.Member, isFlattened: Bool) -> Object {
            var entries = Object()
            if !isFlattened { entries["name"] = "entry" }
            entries["key"] = .string(name(key.traits) ?? "key")
            entries["value"] = .string(name(value.traits) ?? "value")
            return Object([(key: "x-entries", value: .object(entries))])
        }
    }
#endif
