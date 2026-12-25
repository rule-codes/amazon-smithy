#if OpenAPI
    import Amazon_Smithy
    import OpenAPI

    extension Amazon.Smithy.Rules {

        struct Unknown: Swift.Error {

            let function: String
        }
    }
#endif
