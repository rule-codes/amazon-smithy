#if OpenAPI
    import Testing

    import Amazon_Smithy_OpenAPI
    import OpenAPI_Interface

    @Suite
    struct `Amazon.Smithy.Reading Tests` {
        typealias Value = IETF.RFC.`8259`.Value

        static func reading(
            _ protocols: [String],
            _ operations: [String],
            _ shapes: Value
        ) throws -> Amazon.Smithy.Reading {
            var traits = IETF.RFC.`8259`.Object()
            for name in protocols { traits[name] = [:] }
            traits["aws.api#service"] = ["sdkId": "Shop", "endpointPrefix": "shop"]
            traits["aws.auth#sigv4"] = ["name": "shopping"]
            var all = shapes.object ?? IETF.RFC.`8259`.Object()
            all["shop#Shop_2026"] = [
                "type": "service", "version": "2026-01-01", "traits": .object(traits),
                "operations": .array(.init(operations.map { ["target": .string("shop#\($0)")] })),
            ]
            return try Amazon.Smithy.Reading(try Amazon.Smithy.Document(["smithy": "2.0", "shapes": .object(all)]))
        }

        static func text(_ reading: Amazon.Smithy.Reading) throws -> (operations: OpenAPI.Map<String>, text: String) {
            let output = try OpenAPI.Generator(reading.document, profile: .init(namespace: "Shop")).output()
            return (output.record.operations, (output.types.map(\.element) + output.contracts.map(\.element)).joined())
        }

        static let calls: Value = [
            "shop#GetItem": ["type": "operation", "input": ["target": "shop#GetItemInput"], "output": ["target": "shop#GetItemOutput"]],
            "shop#DescribeLimits": ["type": "operation", "output": ["target": "shop#DescribeLimitsOutput"]],
            "shop#GetItemInput": [
                "type": "structure",
                "members": [
                    "Key": ["target": "shop#Key", "traits": ["smithy.api#required": [:]]],
                    "Limit": ["target": "smithy.api#Integer"],
                ],
            ],
            "shop#GetItemOutput": [
                "type": "structure",
                "members": ["Item": ["target": "shop#Key"], "At": ["target": "smithy.api#Timestamp"]],
            ],
            "shop#DescribeLimitsOutput": ["type": "structure", "members": [:]],
            "shop#Key": ["type": "map", "key": ["target": "smithy.api#String"], "value": ["target": "shop#Attribute"]],
            "shop#Attribute": [
                "type": "union",
                "members": ["S": ["target": "smithy.api#String"], "L": ["target": "shop#Attributes"], "B": ["target": "smithy.api#Blob"]],
            ],
            "shop#Attributes": ["type": "list", "member": ["target": "shop#Attribute"]],
        ]

        @Test(arguments: [("awsJson1_0", "1.0"), ("awsJson1_1", "1.1")])
        func `an operation of a JSON protocol is a POST told apart by its target header`(name: String, version: String) throws {
            let reading = try Self.reading(["aws.protocols#\(name)"], ["GetItem", "DescribeLimits"], Self.calls)
            #expect(reading.operations == ["DescribeLimits", "GetItem"])
            #expect(reading.unread.isEmpty)
            #expect(reading.protocol?.description == "aws.protocols#\(name)")

            let (operations, text) = try Self.text(reading)
            #expect(operations["POST /#X-Amz-Target=Shop_2026.GetItem"] == "getItem(_:)")
            #expect(text.contains("public func getItem(key: [String: Shop.Attribute], limit: Int64? = nil)"))
            #expect(text.contains("public func describeLimits() async throws(Shop.Failure) {"))
            #expect(text.contains(#"(.init(unchecked: "X-Amz-Target"), .init(unchecked: "Shop_2026.GetItem"))"#))
            #expect(text.contains(#"type: "application", subtype: "x-amz-json-\#(version)")"#))
            #expect(text.contains("indirect case s(String)"))
            #expect(text.contains("public var at: Double?"))
        }

        @Test
        func `the service states its address and the name its requests are signed for`() throws {
            let value = try Self.reading(["aws.protocols#awsJson1_0"], ["GetItem"], Self.calls).document.value
            #expect(value["servers"]?.array?.first?["url"] == "https://shop.{region}.amazonaws.com")
            #expect(value["components"]?["securitySchemes"]?["sigv4"]?["x-signing-name"] == "shopping")
        }

        static let rest: Value = [
            "shop#GetOrder": [
                "type": "operation", "input": ["target": "shop#GetOrderInput"], "output": ["target": "shop#GetOrderOutput"],
                "traits": ["smithy.api#http": ["method": "GET", "uri": "/2026-01-01/orders/{OrderARN}", "code": 200]],
            ],
            "shop#FindOrder": [
                "type": "operation", "output": ["target": "shop#GetOrderOutput"],
                "traits": ["smithy.api#http": ["method": "GET", "uri": "/2026-01-01/orders/{OrderARN}?find=Order", "code": 200]],
                "input": ["target": "shop#GetOrderInput"],
            ],
            "shop#PutPhoto": [
                "type": "operation", "input": ["target": "shop#PutPhotoInput"],
                "traits": ["smithy.api#http": ["method": "PUT", "uri": "/2026-01-01/orders/{OrderARN}/photo", "code": 204]],
            ],
            "shop#GetOrderInput": [
                "type": "structure",
                "members": [
                    "OrderARN": ["target": "smithy.api#String", "traits": ["smithy.api#httpLabel": [:], "smithy.api#required": [:]]],
                    "Since": ["target": "smithy.api#Timestamp", "traits": ["smithy.api#httpQuery": "since"]],
                ],
            ],
            "shop#GetOrderOutput": [
                "type": "structure",
                "members": [
                    "Total": ["target": "smithy.api#Long", "traits": ["smithy.api#jsonName": "total"]],
                    "Tag": ["target": "smithy.api#String", "traits": ["smithy.api#httpHeader": "ETag"]],
                ],
            ],
            "shop#PutPhotoInput": [
                "type": "structure",
                "members": [
                    "OrderARN": ["target": "smithy.api#String", "traits": ["smithy.api#httpLabel": [:], "smithy.api#required": [:]]],
                    "Photo": ["target": "smithy.api#Blob", "traits": ["smithy.api#httpPayload": [:], "smithy.api#required": [:]]],
                    "Kind": ["target": "smithy.api#String", "traits": ["smithy.api#httpHeader": "X-Kind"]],
                ],
            ],
        ]

        @Test
        func `an operation of the REST protocol keeps its bindings, and its place leaves out the date`() throws {
            let reading = try Self.reading(["aws.protocols#restJson1"], ["GetOrder", "FindOrder", "PutPhoto"], Self.rest)
            #expect(reading.operations.count == 3)
            #expect(reading.omitted.isEmpty)
            let output = Self.schema(reading, "GetOrderOutput")
            #expect(output?["properties"]?["total"]?["format"] == "int64")
            #expect(output?["properties"]?["Tag"] == nil)

            let (operations, text) = try Self.text(reading)
            #expect(operations["GET /2026-01-01/orders/{order_arn}"] == "orders.get(orderArn:_:)")
            #expect(operations["GET /2026-01-01/orders/{order_arn}?find=Order"] == "orders.getFindOrder(orderArn:_:)")
            #expect(operations["PUT /2026-01-01/orders/{order_arn}/photo"] == "orders.photo.replace(orderArn:_:_:)")
            #expect(text.contains(#""2026-01-01/orders""#))
            #expect(text.contains(#"HTTP.Query.Pair("find", "Order")"#))
            #expect(text.contains("HTTP.Body.Octets()"))
            #expect(text.contains("HTTP.Header.reply(Shop.API.Orders.Reply.GetHeaders.self)"))
            #expect(text.contains("public var eTag: String?"))
        }

        @Test
        func `a reply's status and headers are read, and its media type is named`() throws {
            let reading = try Self.reading(
                ["aws.protocols#restJson1"],
                ["Invoke"],
                [
                    "shop#Invoke": [
                        "type": "operation", "output": ["target": "shop#InvokeOutput"],
                        "traits": ["smithy.api#http": ["method": "POST", "uri": "/invoke", "code": 200]],
                    ],
                    "shop#InvokeOutput": [
                        "type": "structure",
                        "members": [
                            "StatusCode": ["target": "smithy.api#Integer", "traits": ["smithy.api#httpResponseCode": [:]]],
                            "FunctionError": ["target": "smithy.api#String", "traits": ["smithy.api#httpHeader": "X-Error"]],
                            "Meta": ["target": "shop#Texts", "traits": ["smithy.api#httpPrefixHeaders": "X-Meta-"]],
                            "Kind": ["target": "smithy.api#String", "traits": ["smithy.api#httpHeader": "Content-Type"]],
                            "Payload": ["target": "smithy.api#Blob", "traits": ["smithy.api#httpPayload": [:]]],
                        ],
                    ],
                    "shop#Texts": ["type": "map", "key": ["target": "smithy.api#String"], "value": ["target": "smithy.api#String"]],
                ]
            )
            #expect(reading.omitted == ["Invoke.Kind (header Content-Type)"])
            let responses = reading.document.value["paths"]?["/invoke"]?["post"]?["responses"]
            #expect(responses?["200"]?["headers"]?["X-Error"]?["schema"]?["type"] == "string")
            #expect(responses?["200"] == responses?["2XX"])
            let text = try Self.text(reading).text
            #expect(text.contains("public func create() async throws(Shop.Failure) -> [Byte]"))
            #expect(text.contains("-> HTTP.Reply.Message<Shop.API.Invoke.Reply.CreateHeaders, [Byte]>"))
            #expect(text.contains("public var xError: String?"))
            #expect(text.contains("public var xMeta: [String: String]"))
        }

        static func schema(_ reading: Amazon.Smithy.Reading, _ name: String) -> Value? {
            reading.document.value["components"]?["schemas"]?[name]
        }

        @Test
        func `a body with a stated type is offered as each type its header may name`() throws {
            let reading = try Self.reading(
                ["aws.protocols#restJson1"],
                ["Invoke"],
                [
                    "shop#Invoke": [
                        "type": "operation", "input": ["target": "shop#InvokeInput"],
                        "traits": ["smithy.api#http": ["method": "POST", "uri": "/invoke", "code": 200]],
                    ],
                    "shop#InvokeInput": [
                        "type": "structure",
                        "members": [
                            "body": ["target": "smithy.api#Blob", "traits": ["smithy.api#httpPayload": [:]]],
                            "contentType": ["target": "smithy.api#String", "traits": ["smithy.api#httpHeader": "Content-Type"]],
                        ],
                    ],
                ]
            )
            #expect(try Self.text(reading).text.contains("(_ request: HTTP.Body.Media)"))
        }

        @Test
        func `an event stream is named and not read`() throws {
            let reading = try Self.reading(
                ["aws.protocols#awsJson1_1"],
                ["Tail"],
                [
                    "shop#Tail": ["type": "operation", "output": ["target": "shop#TailOutput"]],
                    "shop#TailOutput": ["type": "structure", "members": ["events": ["target": "shop#Events"]]],
                    "shop#Events": ["type": "union", "members": [:], "traits": ["smithy.api#streaming": [:]]],
                ]
            )
            #expect(reading.operations.isEmpty)
            #expect(reading.unread == [.init("Tail", .stream(member: "events"))])
        }

        @Test
        func `every operation of a protocol without a reader is named with it`() throws {
            let reading = try Self.reading(["aws.protocols#awsQuery"], ["GetItem", "DescribeLimits"], Self.calls)
            #expect(reading.operations.isEmpty)
            #expect(reading.protocol == nil)
            #expect(
                reading.unread.map(\.description) == [
                    "DescribeLimits: no reader for aws.protocols#awsQuery", "GetItem: no reader for aws.protocols#awsQuery",
                ]
            )
        }

        @Test
        func `a target the model does not define is refused`() throws {
            #expect(throws: Amazon.Smithy.Reading.Error.self) {
                try Self.reading(["aws.protocols#awsJson1_0"], ["Gone"], [:])
            }
        }
    }
#endif
