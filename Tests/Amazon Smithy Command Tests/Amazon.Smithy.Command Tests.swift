#if Command
    import Testing

    import Amazon_Smithy_Command
    import Command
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

        @Test
        func `takes the model and the description from the command line`() throws {
            let command = try Command::Command.parse(
                Amazon.Smithy.Command.self,
                from: ["--model", "smithy.json", "--description", "openapi.json"],
                initial: Amazon.Smithy.Command()
            )
            #expect(command == Amazon.Smithy.Command(model: "smithy.json", description: "openapi.json"))
            #expect(Amazon.Smithy.Command.configuration.name == "smithy")
        }

        @Test
        func `names the file it cannot read`() throws {
            let error = #expect(throws: Amazon.Smithy.Command.Error.self) {
                try Amazon.Smithy.Command.reading(of: "missing/smithy.json")
            }
            #expect(try #require(error).description.hasPrefix("missing/smithy.json: "))
        }

        @Test
        func `says how much it read, and names what it left`() async throws {
            try await File.Directory.temporary { (directory: File.Directory) async throws(any Swift.Error) in
                let root = String(directory.path)
                try File(try File.Path(root + "/smithy.json")).write.atomic(
                    """
                    {"smithy": "2.0", "shapes": {
                     "shop#Shop": {"type": "service", "operations": [{"target": "shop#Ping"}, {"target": "shop#Talk"}],
                      "traits": {"aws.protocols#restJson1": {}}},
                     "shop#Ping": {"type": "operation", "output": {"target": "shop#Pong"},
                      "traits": {"smithy.api#http": {"method": "GET", "uri": "/ping"}}},
                     "shop#Pong": {"type": "structure", "members": {
                      "Kind": {"target": "smithy.api#String", "traits": {"smithy.api#httpHeader": "Content-Type"}},
                      "Text": {"target": "smithy.api#String"}}},
                     "shop#Talk": {"type": "operation", "input": {"target": "shop#Words"}},
                     "shop#Words": {"type": "structure", "members": {"Events": {"target": "shop#Events"}}},
                     "shop#Events": {"type": "union", "traits": {"smithy.api#streaming": {}}}}}
                    """
                )
                let result = await #expect(processExitsWith: .success, observing: [\.standardOutputContent]) { [root = root as String] () async throws(any Swift.Error) in
                    var command = Amazon.Smithy.Command(model: root + "/smithy.json", description: root + "/openapi.json")
                    try await command.run()
                }
                #expect(
                    result.map { String(decoding: $0.standardOutputContent, as: UTF8.self) } == """
                        1 operations read, 1 unread
                        unread: Talk: Events of the request is an event stream
                        left out: Ping.Kind (header Content-Type)

                        """
                )
            }
        }

        @Test
        func `names the file whose model is wrong, and the one it cannot write`() async throws {
            try await File.Directory.temporary { (directory: File.Directory) async throws(any Swift.Error) in
                let root = String(directory.path)
                let path = root + "/smithy.json"
                for (model, reason) in [(#"{"shapes": {}}"#, "#: smithy is missing"), (#"{"smithy": "2.0"}"#, "the model holds no service")] {
                    try File(try File.Path(path)).write.atomic(model)
                    let error = #expect(throws: Amazon.Smithy.Command.Error.self) { try Amazon.Smithy.Command.reading(of: path) }
                    #expect(error?.description == "\(path): \(reason)")
                }
                try File(try File.Path(path)).write.atomic(#"{"smithy": "2.0", "shapes": {"shop#Shop": {"type": "service"}}}"#)
                var command = Amazon.Smithy.Command(model: path, description: root + "/missing/openapi.json")
                let error = await #expect(throws: Amazon.Smithy.Command.Error.self) { try await command.run() }
                #expect(try #require(error).description.hasPrefix(root + "/missing/openapi.json: "))
            }
        }
    }
#endif
