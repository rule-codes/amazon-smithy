#if OpenAPI
    import Amazon_Smithy
    import OpenAPI

    extension Amazon.Smithy {

        struct Origins {

            private(set) var servers: [IETF.RFC.`8259`.Value] = []

            private let rules: Amazon.Smithy.Rules

            private let stated: [String: IETF.RFC.`8259`.Value]
        }
    }

    extension Amazon.Smithy.Origins {

        typealias Value = IETF.RFC.`8259`.Value

        init(_ rules: Amazon.Smithy.Rules, stating stated: [String: Value] = [:]) throws(Amazon.Smithy.Rules.Unknown) {
            self.rules = rules
            self.stated = stated
            try add(naming: nil)
            for (name, parameter) in rules.parameters
            where parameter["builtIn"] == nil && parameter["default"] == nil && parameter["type"]?.string?.lowercased() == "string" {
                try add(naming: name)
            }
        }

        private mutating func add(naming parameter: String?) throws(Amazon.Smithy.Rules.Unknown) {
            for (isFIPS, isDual) in [(false, false), (false, true), (true, false), (true, true)] {
                var given = stated
                for (name, parameter) in rules.parameters {
                    switch parameter["builtIn"]?.string {
                    case "AWS::Region": given[name] = "{region}"
                    case "AWS::UseFIPS": given[name] = .bool(isFIPS)
                    case "AWS::UseDualStack": given[name] = .bool(isDual)
                    default: break
                    }
                }
                let variable = parameter.map { $0.prefix(1).lowercased() + $0.dropFirst() }
                if let parameter, let variable { given[parameter] = .string("{\(variable)}") }
                guard let endpoint = try rules.endpoint(given), let url = endpoint["url"]?.string else { continue }
                if let variable, !url.contains("{\(variable)}") { continue }
                let schemes = endpoint["properties"]?["authSchemes"]?.array.map { Array($0) } ?? []
                let signing = schemes.first { $0["name"] == "sigv4" }
                guard schemes.isEmpty || signing != nil else { continue }
                let words = [variable, isFIPS ? "fips" : nil, isDual ? "dualStack" : nil, "origin"].compactMap(\.self)
                let name = words.reduce(into: "") { $0 += $0.isEmpty ? $1 : $1.prefix(1).uppercased() + $1.dropFirst() }
                let region = signing?["signingRegion"]?.string
                servers.append(Self.server(url, name, signed: region == "{region}" ? nil : region))
            }
        }

        static func endpoint(
            _ rules: Amazon.Smithy.Rules,
            _ stated: [String: Value]
        ) throws(Amazon.Smithy.Rules.Unknown) -> (url: String, signing: String?)? {
            var given = stated
            for (name, parameter) in rules.parameters {
                switch parameter["builtIn"]?.string {
                case "AWS::Region": given[name] = "{region}"
                case "AWS::UseFIPS", "AWS::UseDualStack": given[name] = false
                default: break
                }
            }
            guard let endpoint = try rules.endpoint(given), let url = endpoint["url"]?.string else { return nil }
            let schemes = endpoint["properties"]?["authSchemes"]?.array.map { Array($0) } ?? []
            return (url, schemes.first { $0["name"] == "sigv4" }?["signingName"]?.string)
        }

        static func prefixed(_ server: Value, by prefix: String, _ labels: [String: String]) -> Value? {
            guard var written = server.object, let url = server["url"]?.string, let scheme = url.firstRange(of: "://") else { return nil }
            var variables = server["variables"]?.object ?? IETF.RFC.`8259`.Object()
            var host = ""
            var rest = Substring(prefix)
            while let start = rest.firstIndex(of: "{"), let end = rest[start...].firstIndex(of: "}") {
                guard let header = labels[String(rest[start...].dropFirst().prefix { $0 != "}" })] else { return nil }
                host += "\(rest[..<start]){\(header)}"
                variables[header] = ["default": ""]
                rest = rest[rest.index(after: end)...]
            }
            written["url"] = .string(url[..<scheme.upperBound] + host + rest + url[scheme.upperBound...])
            written["x-name"] = nil
            if !variables.isEmpty { written["variables"] = .object(variables) }
            return .object(written)
        }

        static func server(_ template: String, _ name: String, signed region: String? = nil, signing: String? = nil) -> Value {
            var variables = IETF.RFC.`8259`.Object()
            for part in template.split(separator: "{").dropFirst() {
                let variable = String(part.prefix { $0 != "}" })
                variables[variable] = ["default": variable == "region" ? "us-east-1" : ""]
            }
            var server = IETF.RFC.`8259`.Object()
            server["url"] = .string(template)
            server["x-name"] = .string(name)
            if !variables.isEmpty { server["variables"] = .object(variables) }
            if let region { server["x-signing-region"] = .string(region) }
            if let signing { server["x-signing-name"] = .string(signing) }
            return .object(server)
        }
    }
#endif
