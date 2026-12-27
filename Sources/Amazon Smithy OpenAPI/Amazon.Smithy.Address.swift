#if OpenAPI
    import Amazon_Smithy

    extension Amazon.Smithy {

        struct Address {

            let key: String

            let place: String?

            let labels: [String: Label]
        }
    }

    extension Amazon.Smithy.Address {

        init(_ pattern: String) {
            let parts = pattern.split(separator: "?", maxSplits: 1)
            var labels: [String: Label] = [:]
            let segments = (parts.first ?? "/").split(separator: "/").map { segment in
                guard segment.hasPrefix("{"), segment.hasSuffix("}") else { return String(segment) }
                let name = segment.dropFirst().dropLast()
                let label = Label(name)
                labels[name.hasSuffix("+") ? String(name.dropLast()) : String(name)] = label
                return "{\(label.name)}"
            }
            let query = parts.count > 1 ? "?\(parts[1])" : ""
            self.init(
                key: "/" + segments.joined(separator: "/") + query,
                place: segments.first.map(Self.isDate) == true ? "/" + segments.dropFirst().joined(separator: "/") : nil,
                labels: labels
            )
        }

        private static func isDate(_ text: String) -> Bool {
            let parts = text.split(separator: "-", omittingEmptySubsequences: false)
            return parts.map(\.count) == [4, 2, 2] && parts.allSatisfy { $0.allSatisfy { "0123456789".contains($0) } }
        }
    }
#endif
