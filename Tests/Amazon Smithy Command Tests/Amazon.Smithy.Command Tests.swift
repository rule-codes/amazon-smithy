#if Command
    import Testing

    import Amazon_Smithy_Command
    import File_System
    import File_System_Test_Support

    @Suite
    struct `Amazon.Smithy.Command Tests` {
        @Test
        func `writes the description of a model`() async throws {
            try await File.Directory.temporary { (directory: File.Directory) async throws(any Swift.Error) in
                let root = String(directory.path)
                try File(try File.Path(root + "/smithy.json")).write.atomic(
                    """
                    {"smithy": "2.0", "shapes": {
                     "shop#Shop": {"type": "service", "version": "1", "operations": [{"target": "shop#Ping"}],
                      "traits": {"aws.protocols#awsJson1_0": {}}},
                     "shop#Ping": {"type": "operation"}}}
                    """
                )
                #expect(try Amazon.Smithy.Command.reading(of: root + "/smithy.json").operations == ["Ping"])
                var command = Amazon.Smithy.Command(model: root + "/smithy.json", description: root + "/openapi.json")
                try await command.run()
                #expect(File(try File.Path(root + "/openapi.json")).stat.exists)
            }
        }
    }
#endif
