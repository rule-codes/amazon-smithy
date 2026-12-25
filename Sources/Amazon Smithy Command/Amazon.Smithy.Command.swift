#if Command
    public import Amazon_Smithy_OpenAPI
    public import Command
    import File_System

    extension Amazon.Smithy {

        public struct Command: Sendable, Hashable, Command::Command.`Protocol` {

            public var model: String

            public var description: String

            public init(
                model: String = "Tests/Fixtures/smithy.json",
                description: String = "Tests/Fixtures/openapi.json"
            ) {
                self.model = model
                self.description = description
            }
        }
    }

    extension Amazon.Smithy.Command {

        public static func main() async -> Never {
            await Command::Command.main(Self.self, initial: Self())
        }

        public static var configuration: Command::Command.Configuration {
            .init(
                name: "smithy",
                abstract: "Write the OpenAPI description of a Smithy model, and name what it leaves unread."
            )
        }

        public static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.model,
                    name: .long(.literal("model")),
                    placeholder: "file",
                    help: .init(abstract: "The vendor's Smithy model in JSON, as published (default: Tests/Fixtures/smithy.json).")
                )
                Command::Command.Option(
                    \.description,
                    name: .long(.literal("description")),
                    placeholder: "file",
                    help: .init(abstract: "The description that is written (default: Tests/Fixtures/openapi.json).")
                )
            }
        }

        public mutating func run() async throws(Amazon.Smithy.Command.Error) {
            let reading = try Self.reading(of: model)
            let options = IETF.RFC.`8259`.Encode.Options(prettyPrint: true)
            let text = String(
                decoding: IETF.RFC.`8259`.Encode.encode(reading.document.value, options: options),
                as: UTF8.self
            )
            do {
                try File(try File.Path(description)).write.atomic(text + "\n")
            } catch {
                throw .file(description, error)
            }
            print("\(reading.operations.count) operations read, \(reading.unread.count) unread")
            for operation in reading.unread { print("unread: \(operation)") }
            for member in reading.omitted { print("not in the reply: \(member)") }
        }

        public static func reading(
            of path: String
        ) throws(Amazon.Smithy.Command.Error) -> Amazon.Smithy.Reading {
            let value: IETF.RFC.`8259`.Value
            do {
                value = try IETF.RFC.`8259`.Decode.parse(try File(try File.Path(path)).read.bytes())
            } catch {
                throw .file(path, error)
            }
            let document: Amazon.Smithy.Document
            do throws(Amazon.Smithy.Error) {
                document = try Amazon.Smithy.Document(value)
            } catch {
                throw .model(path, error)
            }
            do throws(Amazon.Smithy.Reading.Error) {
                return try Amazon.Smithy.Reading(document)
            } catch {
                throw .reading(path, error)
            }
        }
    }
#endif
