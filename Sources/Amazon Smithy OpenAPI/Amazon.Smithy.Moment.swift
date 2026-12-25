#if OpenAPI
    import Amazon_Smithy

    extension Amazon.Smithy {

        enum Moment: String {

            case number = "epoch-seconds"

            case text = "date-time"

            case header = "http-date"
        }
    }

    extension Amazon.Smithy.Moment {

        init?(_ traits: Amazon.Smithy.Traits) {
            guard let format = traits.text("smithy.api#timestampFormat") else { return nil }
            self.init(rawValue: format)
        }
    }
#endif
