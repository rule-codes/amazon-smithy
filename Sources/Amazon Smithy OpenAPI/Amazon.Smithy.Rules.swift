#if OpenAPI
    import Amazon_Smithy
    import OpenAPI

    extension Amazon.Smithy {

        struct Rules {

            let parameters: IETF.RFC.`8259`.Object

            let rules: [IETF.RFC.`8259`.Value]
        }
    }

    extension Amazon.Smithy.Rules {

        typealias Value = IETF.RFC.`8259`.Value

        init?(_ traits: Amazon.Smithy.Traits) {
            guard let trait = traits["smithy.rules#endpointRuleSet"], let rules = trait["rules"]?.array else { return nil }
            self.parameters = trait["parameters"]?.object ?? IETF.RFC.`8259`.Object()
            self.rules = Array(rules)
        }

        func endpoint(_ given: [String: Value]) throws(Unknown) -> Value? {
            var scope: [String: Value] = [:]
            for (name, parameter) in parameters { scope[name] = given[name] ?? parameter["default"] }
            return try endpoint(rules, scope)
        }

        private func endpoint(_ rules: [Value], _ scope: [String: Value]) throws(Unknown) -> Value? {
            for rule in rules {
                guard let scope = try meets(rule["conditions"]?.array.map { Array($0) } ?? [], scope) else { continue }
                if let nested = rule["rules"]?.array { return try endpoint(Array(nested), scope) }
                guard let endpoint = rule["endpoint"] else { return nil }
                return try resolved(endpoint, scope)
            }
            return nil
        }

        private func meets(_ conditions: [Value], _ scope: [String: Value]) throws(Unknown) -> [String: Value]? {
            var scope = scope
            for condition in conditions {
                guard let value = try value(condition, scope), value != false else { return nil }
                if let name = condition["assign"]?.string { scope[name] = value }
            }
            return scope
        }

        private func resolved(_ value: Value, _ scope: [String: Value]) throws(Unknown) -> Value? {
            if value["ref"] != nil || value["fn"] != nil { return try self.value(value, scope) }
            if let object = value.object {
                var written = IETF.RFC.`8259`.Object()
                for (key, value) in object { written[key] = try resolved(value, scope) }
                return .object(written)
            }
            if let array = value.array {
                var written: [Value] = []
                for value in array { if let value = try resolved(value, scope) { written.append(value) } }
                return .array(.init(written))
            }
            return try self.value(value, scope)
        }

        private func value(_ expression: Value, _ scope: [String: Value]) throws(Unknown) -> Value? {
            if let name = expression["ref"]?.string { return scope[name] }
            if let text = expression.string { return Self.filled(text, scope).map { .string($0) } }
            guard let function = expression["fn"]?.string else { return expression }
            var arguments: [Value?] = []
            for argument in expression["argv"]?.array ?? [] { arguments.append(try value(argument, scope)) }
            return try Self.call(function, arguments)
        }
    }

    extension Amazon.Smithy.Rules {

        private static let partition: Value = [
            "name": "aws", "dnsSuffix": "amazonaws.com", "dualStackDnsSuffix": "api.aws",
            "supportsFIPS": true, "supportsDualStack": true, "implicitGlobalRegion": "us-east-1",
        ]

        private static func call(_ function: String, _ arguments: [Value?]) throws(Unknown) -> Value? {
            let first = arguments.isEmpty ? nil : arguments[0]
            let second = arguments.count > 1 ? arguments[1] : nil
            switch function {
            case "isSet": return .bool(first != nil)
            case "not": return .bool(first != true)
            case "booleanEquals", "stringEquals": return .bool(first != nil && first == second)
            case "getAttr": return first.flatMap { first in second?.string.flatMap { attribute($0, of: first) } }
            case "aws.partition": return first.map { _ in partition }
            case "isValidHostLabel", "aws.isVirtualHostableS3Bucket": return first.map { _ in true }
            case "substring", "parseURL", "aws.parseArn", "uriEncode": return nil
            default: throw Unknown(function: function)
            }
        }

        private static func attribute(_ name: String, of value: Value) -> Value? {
            var value = value
            for part in name.split(whereSeparator: { ".[]".contains($0) }) {
                if let index = Int(part) {
                    guard let array = value.array.map({ Array($0) }), array.indices.contains(index) else { return nil }
                    value = array[index]
                } else {
                    guard let next = value[String(part)] else { return nil }
                    value = next
                }
            }
            return value
        }

        private static func filled(_ text: String, _ scope: [String: Value]) -> String? {
            var written = ""
            var rest = Substring(text)
            while let start = rest.firstIndex(of: "{"), let end = rest[start...].firstIndex(of: "}") {
                written += rest[..<start]
                let parts = rest[rest.index(after: start)..<end].split(separator: "#", maxSplits: 1).map(String.init)
                guard let name = parts.first, let held = scope[name],
                    let value = parts.count > 1 ? attribute(parts[1], of: held) : held, let value = value.string
                else { return nil }
                written += value
                rest = rest[rest.index(after: end)...]
            }
            return written + rest
        }
    }
#endif
