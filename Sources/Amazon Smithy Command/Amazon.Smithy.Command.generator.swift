#if Command
    internal import OpenAPI_Interface_Command

    extension Amazon.Smithy.Command {

        public static func generator() async throws(Amazon.Smithy.Command.Error) -> Never {
            if CommandLine.arguments.contains("generate") {
                var smithy = Self()
                try await smithy.run()
            }
            await OpenAPI.Generator.Command.main()
        }
    }
#endif
