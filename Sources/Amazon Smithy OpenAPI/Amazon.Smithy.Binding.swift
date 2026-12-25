#if OpenAPI
    import Amazon_Smithy

    extension Amazon.Smithy {

        enum Binding: Hashable {

            case body

            case label

            case query(String)

            case fields

            case header(String)

            case prefix(String)

            case payload

            case status
        }
    }

    extension Amazon.Smithy.Binding {

        init(_ member: Amazon.Smithy.Member) {
            let traits = member.traits
            self =
                if traits.has("smithy.api#httpLabel") {
                    .label
                } else if let name = traits.text("smithy.api#httpQuery") {
                    .query(name)
                } else if traits.has("smithy.api#httpQueryParams") {
                    .fields
                } else if let name = traits.text("smithy.api#httpHeader") {
                    .header(name)
                } else if let name = traits.text("smithy.api#httpPrefixHeaders") {
                    .prefix(name)
                } else if traits.has("smithy.api#httpPayload") {
                    .payload
                } else if traits.has("smithy.api#httpResponseCode") {
                    .status
                } else {
                    .body
                }
        }
    }
#endif
