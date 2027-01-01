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
            _ shapes: Value,
            rules: Value? = nil
        ) throws -> Amazon.Smithy.Reading {
            var traits = IETF.RFC.`8259`.Object()
            for name in protocols { traits[name] = [:] }
            traits["aws.api#service"] = ["sdkId": "Shop", "endpointPrefix": "shop"]
            traits["aws.auth#sigv4"] = ["name": "shopping"]
            traits["smithy.api#xmlNamespace"] = ["uri": "http://shop.example/doc/"]
            if let rules { traits["smithy.rules#endpointRuleSet"] = rules }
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
            #expect(text.contains("public func getItem(key: [String: Shop.Attribute], limit: Int32? = nil)"))
            #expect(text.contains("public func describeLimits() async throws(Shop.Failure) {"))
            #expect(text.contains(#"(.init(unchecked: "X-Amz-Target"), .init(unchecked: "Shop_2026.GetItem"))"#))
            #expect(text.contains(#"type: "application", subtype: "x-amz-json-\#(version)")"#))
            #expect(text.contains("indirect case s(String)"))
            #expect(text.contains("public var at: Double?"))
        }

        @Test
        func `a value the model calls sensitive is marked, by its shape, and hidden by the type that holds it`() throws {
            let shapes: Value = [
                "shop#GetPassword": ["type": "operation", "output": ["target": "shop#Password"]],
                "shop#Password": [
                    "type": "structure",
                    "members": [
                        "Name": ["target": "smithy.api#String"], "Text": ["target": "shop#Text"], "Bytes": ["target": "shop#Bytes"],
                        "Earlier": ["target": "shop#Texts"], "Owner": ["target": "shop#Owner"],
                    ],
                ],
                "shop#Text": ["type": "string", "traits": ["smithy.api#sensitive": [:]]],
                "shop#Bytes": ["type": "blob", "traits": ["smithy.api#sensitive": [:]]],
                "shop#Texts": ["type": "list", "member": ["target": "shop#Text"]],
                "shop#Owner": ["type": "structure", "members": ["Mail": ["target": "smithy.api#String"]], "traits": ["smithy.api#sensitive": [:]]],
            ]
            let reading = try Self.reading(["aws.protocols#awsJson1_1"], ["GetPassword"], shapes)
            let schemas = reading.document.value["components"]?["schemas"]
            #expect(schemas?["Password"]?["properties"]?["Name"]?["x-sensitive"] == nil)
            #expect(schemas?["Password"]?["properties"]?["Text"]?["x-sensitive"] == true)
            #expect(schemas?["Password"]?["properties"]?["Bytes"]?["x-sensitive"] == true)
            #expect(schemas?["Texts"]?["items"]?["x-sensitive"] == true)
            #expect(schemas?["Owner"]?["x-sensitive"] == true)

            let text = try Self.text(reading).text
            #expect(text.contains(#""name": name as Any"#))
            for name in ["text", "bytes", "earlier", "owner", "mail"] {
                #expect(text.contains(#""\#(name)": \#(name).map { _ in "hidden" } as Any"#), "\(name)")
            }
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
        func `a reply's status and headers are read, its media type among them`() throws {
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
            #expect(reading.omitted.isEmpty)
            let responses = reading.document.value["paths"]?["/invoke"]?["post"]?["responses"]
            #expect(responses?["200"]?["content"]?["*/*"]?["schema"]?["format"] == "binary")
            #expect(responses?["200"]?["headers"]?["X-Error"]?["schema"]?["type"] == "string")
            #expect(responses?["200"] == responses?["2XX"])
            let text = try Self.text(reading).text
            #expect(text.contains("public func create() async throws(Shop.Failure) -> [Byte]"))
            #expect(text.contains("-> HTTP.Reply.Message<Shop.API.Invoke.Reply.CreateHeaders, [Byte]>"))
            #expect(text.contains("public var xError: String?"))
            #expect(text.contains("public var contentType: String?"))
            #expect(text.contains("public var xMeta: [String: String]"))
        }

        @Test(arguments: [("HEAD", nil as String?), ("GET", "smithy.api#String"), ("GET", "shop#Texts")])
        func `a reply without bytes keeps its media type only where it has no body`(method: String, body: String?) throws {
            var members: IETF.RFC.`8259`.Object = .init([
                (key: "Kind", value: ["target": "smithy.api#String", "traits": ["smithy.api#httpHeader": "Content-Type"]])
            ])
            if let body { members["Body"] = ["target": .string(body), "traits": ["smithy.api#httpPayload": [:]]] }
            let reading = try Self.reading(
                ["aws.protocols#restJson1"],
                ["Look"],
                [
                    "shop#Look": [
                        "type": "operation", "output": ["target": "shop#LookOutput"],
                        "traits": ["smithy.api#http": ["method": .string(method), "uri": "/look", "code": 200]],
                    ],
                    "shop#LookOutput": ["type": "structure", "members": .object(members)],
                    "shop#Texts": ["type": "map", "key": ["target": "smithy.api#String"], "value": ["target": "smithy.api#String"]],
                ]
            )
            #expect(reading.omitted == (body == nil ? [] : ["Look.Kind (header Content-Type)"]))
            #expect(try Self.text(reading).text.contains("public var contentType: String?") == (body == nil))
        }

        static let rules: Value = [
            "version": "1.0",
            "parameters": [
                "Region": ["builtIn": "AWS::Region", "type": "string"],
                "UseDualStack": ["builtIn": "AWS::UseDualStack", "type": "boolean", "default": false],
                "UseFIPS": ["builtIn": "AWS::UseFIPS", "type": "boolean", "default": false],
                "Endpoint": ["builtIn": "SDK::Endpoint", "type": "string"],
                "Shelf": ["type": "string"], "Key": ["type": "string"],
            ],
            "rules": [
                ["conditions": [["fn": "isSet", "argv": [["ref": "Endpoint"]]]], "endpoint": ["url": ["ref": "Endpoint"]], "type": "endpoint"],
                [
                    "conditions": [["fn": "aws.partition", "argv": [["ref": "Region"]], "assign": "Partition"]], "type": "tree",
                    "rules": [
                        ["conditions": [["fn": "booleanEquals", "argv": [["ref": "UseFIPS"], true]]], "error": "no FIPS", "type": "error"],
                        [
                            "conditions": [
                                ["fn": "isSet", "argv": [["ref": "Shelf"]]],
                                ["fn": "substring", "argv": [["ref": "Shelf"], 0, 6, true], "assign": "Suffix"],
                            ],
                            "endpoint": ["url": "https://never.example"], "type": "endpoint",
                        ],
                        [
                            "conditions": [["fn": "isValidHostLabel", "argv": [["ref": "Shelf"], false]]],
                            "endpoint": ["url": "https://{Shelf}.shop.{Region}.{Partition#dnsSuffix}"], "type": "endpoint",
                        ],
                        [
                            "conditions": [
                                [
                                    "fn": "booleanEquals",
                                    "argv": [true, ["fn": "getAttr", "argv": [["ref": "Partition"], "supportsDualStack"]]],
                                ],
                                ["fn": "booleanEquals", "argv": [["ref": "UseDualStack"], true]],
                            ],
                            "endpoint": ["url": "https://shop.{Region}.{Partition#dualStackDnsSuffix}"], "type": "endpoint",
                        ],
                        [
                            "conditions": [],
                            "endpoint": [
                                "url": "https://shop.{Partition#dnsSuffix}",
                                "properties": ["authSchemes": [["name": "sigv4", "signingRegion": "{Partition#implicitGlobalRegion}"]]],
                            ],
                            "type": "endpoint",
                        ],
                    ],
                ],
            ],
        ]

        @Test
        func `the addresses the rules of a model give are named functions, with what stays open as arguments`() throws {
            let reading = try Self.reading(["aws.protocols#awsJson1_0"], ["GetItem"], Self.calls, rules: Self.rules)
            #expect(reading.omitted.isEmpty)
            let servers = reading.document.value["servers"]?.array.map { Array($0) } ?? []
            #expect(
                servers.map { "\($0["x-name"]?.string ?? "") \($0["url"]?.string ?? "")" } == [
                    "origin https://shop.amazonaws.com", "dualStackOrigin https://shop.{region}.api.aws",
                    "shelfOrigin https://{shelf}.shop.{region}.amazonaws.com", "shelfDualStackOrigin https://{shelf}.shop.{region}.amazonaws.com",
                ]
            )
            #expect(servers.first?["x-signing-region"] == "us-east-1" && servers.last?["x-signing-region"] == nil)
            let text = try OpenAPI.Generator(reading.document, profile: .init(namespace: "Shop")).output().types.map(\.element).joined()
            #expect(text.contains("public static func origin() -> String {"))
            #expect(text.contains(#"public static func shelfOrigin(shelf: String, region: String = "us-east-1") -> String {"#))
            let pieces = [#""https://""#, "shelf", #"".shop.""#, "region", #"".amazonaws.com""#]
            #expect(text.contains(pieces.map { "        address += \($0)\n" }.joined()))
        }

        @Test
        func `rules with a function the reader does not know are named, and the prefix gives the address`() throws {
            let rules: Value = ["rules": [["conditions": [["fn": "aws.guess", "argv": []]], "endpoint": ["url": "https://x"], "type": "endpoint"]]]
            let reading = try Self.reading(["aws.protocols#awsJson1_0"], ["GetItem"], Self.calls, rules: rules)
            #expect(reading.omitted == ["endpointRuleSet (function aws.guess)"])
            #expect(reading.document.value["servers"]?.array?.first?["url"] == "https://shop.{region}.amazonaws.com")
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

        static let stream: Value = [
            "shop#Tail": [
                "type": "operation", "input": ["target": "shop#TailInput"], "output": ["target": "shop#TailOutput"],
                "errors": [["target": "shop#Closed"]],
                "traits": [
                    "smithy.api#http": ["method": "POST", "uri": "/tail", "code": 200], "smithy.api#endpoint": ["hostPrefix": "stream-"],
                ],
            ],
            "shop#Talk": [
                "type": "operation", "input": ["target": "shop#TailOutput"], "output": ["target": "shop#TailOutput"],
                "traits": ["smithy.api#http": ["method": "POST", "uri": "/talk", "code": 200]],
            ],
            "shop#TailInput": ["type": "structure", "members": ["Name": ["target": "smithy.api#String"]]],
            "shop#TailOutput": [
                "type": "structure",
                "members": [
                    "Events": ["target": "shop#Events", "traits": ["smithy.api#httpPayload": [:]]],
                    "Version": ["target": "smithy.api#String", "traits": ["smithy.api#httpHeader": "X-Version"]],
                    "Type": ["target": "smithy.api#String", "traits": ["smithy.api#httpHeader": "Content-Type"]],
                    "Status": ["target": "smithy.api#Integer", "traits": ["smithy.api#httpResponseCode": [:]]],
                    "Note": ["target": "smithy.api#String"],
                ],
            ],
            "shop#Events": [
                "type": "union", "traits": ["smithy.api#streaming": [:]],
                "members": [
                    "Lines": ["target": "shop#Lines"], "Photo": ["target": "shop#Photo"], "Stats": ["target": "shop#Stats"],
                    "closed": ["target": "shop#Closed"], "busy": ["target": "shop#Busy"],
                ],
            ],
            "shop#Lines": ["type": "structure", "members": ["Text": ["target": "smithy.api#String"]]],
            "shop#Photo": [
                "type": "structure",
                "members": [
                    "Body": ["target": "smithy.api#Blob", "traits": ["smithy.api#eventPayload": [:]]],
                    "At": ["target": "smithy.api#Timestamp", "traits": ["smithy.api#eventHeader": [:]]],
                ],
            ],
            "shop#Stats": ["type": "structure", "members": ["Details": ["target": "shop#Scan", "traits": ["smithy.api#eventPayload": [:]]]]],
            "shop#Scan": ["type": "structure", "members": ["Read": ["target": "smithy.api#Long"]]],
            "shop#Closed": ["type": "structure", "members": [:], "traits": ["smithy.api#error": "client"]],
            "shop#Busy": ["type": "structure", "members": [:], "traits": ["smithy.api#error": "server", "smithy.api#httpError": 503]],
        ]

        @Test(arguments: [("restJson1", "/tail"), ("restXml", "/tail"), ("awsJson1_1", "/#X-Amz-Target=Shop_2026.Tail")])
        func `a reply that is an event stream has its events as parts and its errors as refusals`(name: String, path: String) throws {
            let reading = try Self.reading(["aws.protocols#\(name)"], ["Tail"], Self.stream)
            #expect(reading.unread.isEmpty)
            let isBound = !name.hasPrefix("awsJson")
            let left = isBound ? ["Note"] : ["Note", "Status", "Type", "Version"]
            #expect(reading.omitted.sorted() == left.map { "Tail.\($0) (beside an event stream)" })
            let operation = reading.document.value["paths"]?[path]?["post"]
            let media = operation?["responses"]?["200"]?["content"]?["application/vnd.amazon.eventstream"]
            #expect(media?["schema"]?["$ref"] == "#/components/schemas/Events")
            #expect(media?["x-parts"] == (name == "restXml" ? "application/xml" : nil))
            #expect(operation?["x-errors"]?.array.map { $0.map { $0["name"]?.string } } == ["Closed", "Busy"])
            #expect(Self.schema(reading, "Events")?["oneOf"]?.array?.count == 3)

            let text = try Self.text(reading).text
            #expect(operation?["servers"]?[0]?["url"] == "https://stream-shop.{region}.amazonaws.com")
            #expect(text.contains(#"HTTP.Target.Prefix("stream-")"#))
            #expect(text.contains("-> Async.Sequence.Witness<Shop.Events, Shop.Failure>"))
            #expect(text.contains(".CreateHeaders, Async.Sequence.Witness<Shop.Events, Shop.Failure>>") == isBound)
            #expect(operation?["responses"]?.object?.map(\.key) == (isBound ? ["200", "2XX"] : ["200"]))
            for member in ["xVersion", "contentType"] { #expect(text.contains("public var \(member): String?") == isBound) }
            let details = name == "restXml" ? "Scan" : "Details"
            #expect(
                text.contains(#".messages(["Photo": .init(payload: .bytes("Body"), headers: ["At"]), "Stats": .init(payload: .value("\#(details)"))])"#)
            )
            #expect(text.contains("public var at: Double?"))
            #expect(text.contains(".markup(Part.markup)") == (name == "restXml"))
        }

        static func job(_ traits: Value) -> Value {
            [
                "shop#GetJob": [
                    "type": "operation", "input": ["target": "shop#GetJobInput"],
                    "traits": [
                        "smithy.api#http": ["method": "GET", "uri": "/job"], "smithy.api#endpoint": ["hostPrefix": "{Account}."],
                        "smithy.rules#staticContextParams": ["Plane": ["value": "data"]],
                    ],
                ],
                "shop#GetJobInput": ["type": "structure", "members": ["Account": ["target": "smithy.api#String", "traits": traits]]],
            ]
        }

        @Test
        func `a host prefix with a member of the request is that member's header, and one without a header is named`() throws {
            let bound = Self.job(["smithy.api#hostLabel": [:], "smithy.api#required": [:], "smithy.api#httpHeader": "x-account"])
            let reading = try Self.reading(["aws.protocols#restJson1"], ["GetJob"], bound)
            #expect(reading.omitted.isEmpty)
            let server = reading.document.value["paths"]?["/job"]?["get"]?["servers"]?[0]
            #expect(server?["url"] == "https://{x-account}.shop.{region}.amazonaws.com")
            #expect(server?["variables"]?["x-account"]?["default"]?.string?.isEmpty == true)
            #expect(server?["x-name"] == nil)
            #expect(try Self.text(reading).text.contains(#"HTTP.Target.Prefix("{x-account}.")"#))

            let query = Self.job(["smithy.api#hostLabel": [:], "smithy.api#required": [:], "smithy.api#httpQuery": "account"])
            #expect(try Self.reading(["aws.protocols#restJson1"], ["GetJob"], query).omitted == ["GetJob (host prefix {Account}.)"])
        }

        @Test
        func `an operation the rules send to a host of its own has that host and its signing name as its server`() throws {
            let isData: Value = ["fn": "stringEquals", "argv": [["ref": "Plane"], "data"]]
            let signed: Value = ["authSchemes": [["name": "sigv4", "signingName": "shop-data"]]]
            let rules: Value = [
                "version": "1.0", "parameters": ["Region": ["builtIn": "AWS::Region", "type": "string"], "Plane": ["type": "string", "default": "control"]],
                "rules": [
                    ["type": "endpoint", "conditions": [isData], "endpoint": ["url": "https://data.{Region}.shop.example", "properties": signed]],
                    ["type": "endpoint", "conditions": [], "endpoint": ["url": "https://shop.{Region}.shop.example"]],
                ],
            ]
            let shapes = Self.job(["smithy.api#hostLabel": [:], "smithy.api#required": [:], "smithy.api#httpHeader": "x-account"])
            let reading = try Self.reading(["aws.protocols#restJson1"], ["GetJob"], shapes, rules: rules)
            #expect(reading.omitted.isEmpty)
            let server = reading.document.value["paths"]?["/job"]?["get"]?["servers"]?[0]
            #expect(server?["url"] == "https://{x-account}.data.{region}.shop.example")
            #expect(server?["x-signing-name"] == "shop-data")
            let text = try Self.text(reading).text
            #expect(text.contains(#"HTTP.Target.Host("{x-account}.data.{region}.shop.example", from: "shop.{region}.shop.example")"#))
            #expect(text.contains(#"HTTP.Header.Exact<HTTP.Router.Request>(.init(unchecked: "x-amz-signing-name"), .init(unchecked: "shop-data"))"#))
        }

        @Test
        func `rules that need a parameter give the address of those most operations state`() throws {
            let isData: Value = ["fn": "stringEquals", "argv": [["ref": "Plane"], "data"]]
            let isControl: Value = ["fn": "stringEquals", "argv": [["ref": "Plane"], "control"]]
            let rules: Value = [
                "version": "1.0", "parameters": ["Region": ["builtIn": "AWS::Region", "type": "string"], "Plane": ["type": "string", "required": true]],
                "rules": [
                    ["type": "endpoint", "conditions": [isData], "endpoint": ["url": "https://{Region}.data.example"]],
                    ["type": "endpoint", "conditions": [isControl], "endpoint": ["url": "https://shop.{Region}.example"]],
                ],
            ]
            var shapes = Self.job(["smithy.api#hostLabel": [:], "smithy.api#required": [:], "smithy.api#httpHeader": "x-account"]).object ?? IETF.RFC.`8259`.Object()
            for (name, path) in [("GetPlan", "/plan"), ("GetRule", "/rule")] {
                shapes["shop#\(name)"] = [
                    "type": "operation", "input": ["target": "shop#Empty"], "output": ["target": "shop#Empty"],
                    "traits": [
                        "smithy.api#http": ["method": "GET", "uri": .string(path)],
                        "smithy.rules#staticContextParams": ["Plane": ["value": "control"]],
                    ],
                ]
            }
            shapes["shop#Empty"] = ["type": "structure", "members": [:]]
            let reading = try Self.reading(["aws.protocols#restJson1"], ["GetJob", "GetPlan", "GetRule"], .object(shapes), rules: rules)
            #expect(reading.omitted.isEmpty)
            #expect(reading.document.value["servers"]?[0]?["url"] == "https://shop.{region}.example")
            #expect(reading.document.value["paths"]?["/job"]?["get"]?["servers"]?[0]?["url"] == "https://{x-account}.{region}.data.example")
        }

        @Test
        func `an operation whose request is an event stream is named and not read`() throws {
            let reading = try Self.reading(["aws.protocols#restJson1"], ["Talk"], Self.stream)
            #expect(reading.operations.isEmpty)
            #expect(reading.unread == [.init("Talk", .stream(member: "Events"))])
        }

        static let grants: Value = [
            "shop#PutGrant": [
                "type": "operation", "input": ["target": "shop#PutGrantInput"],
                "traits": ["smithy.api#http": ["method": "PUT", "uri": "/{Bucket}?grant", "code": 200]],
            ],
            "shop#GetGrant": [
                "type": "operation", "input": ["target": "shop#GetGrantInput"], "output": ["target": "shop#Grant"],
                "traits": ["smithy.api#http": ["method": "GET", "uri": "/{Bucket}?grant&x-id=GetGrant", "code": 200]],
            ],
            "shop#GetPlace": [
                "type": "operation", "input": ["target": "shop#GetGrantInput"], "output": ["target": "shop#GetPlaceOutput"],
                "traits": [
                    "smithy.api#http": ["method": "GET", "uri": "/{Bucket}?place", "code": 200],
                    "aws.customizations#s3UnwrappedXmlOutput": [:],
                ],
            ],
            "shop#GetPlaceOutput": ["type": "structure", "members": ["Place": ["target": "shop#Place"]]],
            "shop#Place": ["type": "enum", "members": ["EU": ["target": "smithy.api#Unit"], "US": ["target": "smithy.api#Unit"]]],
            "shop#GetGrantInput": [
                "type": "structure",
                "members": ["Bucket": ["target": "smithy.api#String", "traits": ["smithy.api#httpLabel": [:], "smithy.api#required": [:]]]],
            ],
            "shop#PutGrantInput": [
                "type": "structure",
                "members": [
                    "Bucket": ["target": "smithy.api#String", "traits": ["smithy.api#httpLabel": [:], "smithy.api#required": [:]]],
                    "Grant": ["target": "shop#Grant", "traits": ["smithy.api#httpPayload": [:], "smithy.api#xmlName": "GrantBody"]],
                ],
            ],
            "shop#Grant": [
                "type": "structure", "traits": ["smithy.api#xmlName": "GrantResult"],
                "members": [
                    "Grantee": [
                        "target": "shop#Grantee",
                        "traits": ["smithy.api#xmlNamespace": ["uri": "http://www.w3.org/2001/XMLSchema-instance", "prefix": "xsi"]],
                    ],
                    "Tags": ["target": "shop#Tags", "traits": ["smithy.api#xmlName": "TagSet"]],
                    "Parts": ["target": "shop#Tags", "traits": ["smithy.api#xmlFlattened": [:], "smithy.api#xmlName": "Part"]],
                    "Labels": ["target": "shop#Labels"],
                    "At": ["target": "smithy.api#Timestamp"],
                ],
            ],
            "shop#Grantee": [
                "type": "structure",
                "members": ["Type": ["target": "smithy.api#String", "traits": ["smithy.api#xmlAttribute": [:], "smithy.api#xmlName": "xsi:type"]]],
            ],
            "shop#Tags": ["type": "list", "member": ["target": "smithy.api#String", "traits": ["smithy.api#xmlName": "Tag"]]],
            "shop#Labels": ["type": "map", "key": ["target": "smithy.api#String"], "value": ["target": "smithy.api#String"]],
        ]

        @Test
        func `an operation of the XML protocol states its names, its attribute and its lists`() throws {
            let reading = try Self.reading(["aws.protocols#restXml"], ["PutGrant", "GetGrant", "GetPlace"], Self.grants)
            #expect(reading.unread.isEmpty)
            let properties = Self.schema(reading, "Grant")?["properties"]
            #expect(properties?["Tags"]?["xml"] == ["name": "TagSet"])
            #expect(properties?["Parts"]?["items"]?["xml"] == ["name": "Part"])
            #expect(properties?["At"]?["format"] == "date-time")
            #expect(Self.schema(reading, "Tags")?["xml"] == ["wrapped": true])
            #expect(Self.schema(reading, "Tags")?["items"]?["xml"] == ["name": "Tag"])
            #expect(
                Self.schema(reading, "Grantee")?["properties"]?["Type"]?["xml"]
                    == ["name": "type", "prefix": "xsi", "namespace": "http://www.w3.org/2001/XMLSchema-instance", "attribute": true]
            )

            let (operations, text) = try Self.text(reading)
            #expect(operations["GET /{bucket}?grant&x-id=GetGrant"] == "getGrant(bucket:)")
            #expect(operations["PUT /{bucket}?grant"] == "replaceGrant(bucket:_:)")
            #expect(text.contains(#"as: XML.Tag("GrantBody", namespace: "http://shop.example/doc/")"#))
            #expect(text.contains(#"as: XML.Tag("GrantResult", namespace: "http://shop.example/doc/")"#))
            #expect(text.contains(#"as: XML.Tag("Place", namespace: "http://shop.example/doc/")"#))
            #expect(text.contains(#"XML.Member("TagSet", XML.Coder.list("Tag", String.markup))"#))
            #expect(text.contains(#"XML.Member(each: "Part", String.markup)"#))
            #expect(text.contains(#"XML.Coder.entries("entry", key: "key", value: "value", String.markup)"#))
        }

        @Test
        func `an operation of the Query protocol is a form that names it, and its reply stands in its result`() throws {
            var shapes = Self.calls.object ?? IETF.RFC.`8259`.Object()
            shapes["shop#ListTags"] = ["type": "operation", "input": ["target": "shop#ListTagsInput"], "output": ["target": "shop#ListTagsOutput"]]
            shapes["shop#ListTagsInput"] = ["type": "structure", "members": ["Names": ["target": "shop#Names"]]]
            shapes["shop#ListTagsOutput"] = ["type": "structure", "members": ["Names": ["target": "shop#Names"]]]
            shapes["shop#Names"] = ["type": "list", "member": ["target": "smithy.api#String"]]
            let reading = try Self.reading(["aws.protocols#awsQuery"], ["ListTags", "DescribeLimits"], .object(shapes))
            #expect(reading.unread.isEmpty)

            let (operations, text) = try Self.text(reading)
            #expect(operations["POST /?Action=ListTags&Version=2026-01-01"] == "listTags(_:)")
            #expect(text.contains(#"in: .dotted"#))
            #expect(text.contains(#"marks: ["Action": "ListTags", "Version": "2026-01-01"]"#))
            #expect(text.contains(#"Form.Member("Names", Form.Optional(Form.Numbered(String.fields, under: "member")))"#))
            #expect(text.contains(#"as: "ListTagsResult""#))
            #expect(text.contains(#"within: XML.Tag("ListTagsResponse", namespace: "http://shop.example/doc/")"#))
            #expect(text.contains("public func describeLimits() async throws(Shop.Failure) {"))
        }

        @Test
        func `every operation of a protocol without a reader is named with it`() throws {
            let reading = try Self.reading(["aws.protocols#ec2Query"], ["GetItem", "DescribeLimits"], Self.calls)
            #expect(reading.operations.isEmpty)
            #expect(reading.protocol == nil)
            #expect(
                reading.unread.map(\.description) == [
                    "DescribeLimits: no reader for aws.protocols#ec2Query", "GetItem: no reader for aws.protocols#ec2Query",
                ]
            )
        }

        @Test
        func `a target the model does not define is refused`() throws {
            #expect(throws: Amazon.Smithy.Reading.Error.self) {
                try Self.reading(["aws.protocols#awsJson1_0"], ["Gone"], [:])
            }
        }

        @Test
        func `a missing service is named in the words of its error`() throws {
            let id = try #require(Amazon.Smithy.ID("shop#Gone"))
            #expect(Amazon.Smithy.Reading.Error.service(id).description == "the model holds no service shop#Gone")
            #expect(Amazon.Smithy.Reading.Error.service(nil).description == "the model holds no service")
        }

        @Test
        func `an address takes an element of a list the rules hold`() throws {
            let rules: Value = [
                "version": "1.0", "parameters": ["Hosts": ["type": "stringArray", "default": ["shelf"]]],
                "rules": [
                    [
                        "type": "endpoint", "conditions": [["fn": "getAttr", "argv": [["ref": "Hosts"], "[0]"], "assign": "Host"]],
                        "endpoint": ["url": "https://{Host}.example"],
                    ]
                ],
            ]
            let reading = try Self.reading(["aws.protocols#awsJson1_0"], ["GetItem"], Self.calls, rules: rules)
            #expect(reading.document.value["servers"]?.array.map { $0.compactMap { $0["url"]?.string } } == Array(repeating: "https://shelf.example", count: 4))
        }

        static func refusal(_ body: () throws -> Amazon.Smithy.Reading) -> Amazon.Smithy.Reading.Error? {
            #expect(throws: Amazon.Smithy.Reading.Error.self) { try body() }
        }

        static func operation(_ traits: Value = [:], input: Value = [:], output: Value = [:], shapes: Value = [:]) -> Value {
            var all = shapes.object ?? IETF.RFC.`8259`.Object()
            var stated = traits.object ?? IETF.RFC.`8259`.Object()
            if stated["smithy.api#http"] == nil { stated["smithy.api#http"] = ["method": "POST", "uri": "/orders"] }
            all["shop#Order"] = [
                "type": "operation", "input": ["target": "shop#OrderInput"], "output": ["target": "shop#OrderOutput"], "traits": .object(stated),
            ]
            all["shop#OrderInput"] = ["type": "structure", "members": input]
            all["shop#OrderOutput"] = ["type": "structure", "members": output]
            return .object(all)
        }

        static func read(_ name: String, _ shapes: Value, rules: Value? = nil) throws -> Amazon.Smithy.Reading {
            try Self.reading(["aws.protocols#\(name)"], ["Order"], shapes, rules: rules)
        }

        static func object(_ name: String, _ value: Value) -> Value {
            var object = IETF.RFC.`8259`.Object()
            object[name] = value
            return .object(object)
        }

        static func post(_ reading: Amazon.Smithy.Reading) -> Value? { reading.document.value["paths"]?["/orders"]?["post"] }

        @Test
        func `each simple shape has its type and format`() throws {
            var members = IETF.RFC.`8259`.Object()
            for simple in Amazon.Smithy.Shape.Simple.allCases {
                let name = simple.rawValue
                members[name] = ["target": .string("smithy.api#" + name.prefix(1).uppercased() + name.dropFirst())]
            }
            let reading = try Self.read("restJson1", Self.operation(input: .object(members)))
            #expect(
                Self.schema(reading, "OrderInput")?["properties"] == [
                    "blob": ["type": "string", "format": "byte"], "boolean": ["type": "boolean"], "string": ["type": "string"],
                    "byte": ["type": "integer", "format": "int8"], "short": ["type": "integer", "format": "int16"],
                    "integer": ["type": "integer", "format": "int32"], "long": ["type": "integer", "format": "int64"],
                    "float": ["type": "number", "format": "float"], "double": ["type": "number", "format": "double"],
                    "bigInteger": ["type": "integer"], "bigDecimal": ["type": "number"],
                    "timestamp": ["type": "number", "format": "epoch-seconds"], "document": [:],
                ]
            )
        }

        @Test(
            arguments: [
                ("restJson1", nil, "number", "epoch-seconds"), ("restXml", nil, "string", "date-time"),
                ("restXml", "epoch-seconds", "number", "epoch-seconds"), ("restJson1", "date-time", "string", "date-time"),
                ("restJson1", "http-date", "string", "http-date"),
            ] as [(String, String?, String, String)]
        )
        func `a timestamp is written as its trait says, else as its protocol does`(name: String, stated: String?, type: String, format: String) throws {
            var traits = IETF.RFC.`8259`.Object()
            if let stated { traits["smithy.api#timestampFormat"] = .string(stated) }
            let reading = try Self.read(name, Self.operation(input: ["At": ["target": "smithy.api#Timestamp", "traits": .object(traits)]]))
            #expect(Self.schema(reading, "OrderInput")?["properties"]?["At"] == ["type": .string(type), "format": .string(format)])
        }

        @Test
        func `the limits, the default and the text of a shape are those of its schema`() throws {
            let length: Value = ["min": 1, "max": 9]
            let shapes = Self.operation(
                input: [
                    "Name": [
                        "target": "smithy.api#String",
                        "traits": [
                            "smithy.api#length": length, "smithy.api#pattern": "^a", "smithy.api#default": "a", "smithy.api#deprecated": [:],
                            "smithy.api#documentation": "Its name.",
                        ],
                    ],
                    "Count": ["target": "smithy.api#Integer", "traits": ["smithy.api#range": length, "smithy.api#default": .null]],
                    "Photo": ["target": "smithy.api#Blob", "traits": ["smithy.api#length": length]],
                    "Tags": ["target": "shop#Tags", "traits": ["smithy.api#documentation": "Its tags."]],
                    "Notes": ["target": "shop#Notes"],
                ],
                shapes: [
                    "shop#Tags": [
                        "type": "list", "member": ["target": "smithy.api#String"], "traits": ["smithy.api#length": length, "smithy.api#uniqueItems": [:]],
                    ],
                    "shop#Notes": [
                        "type": "map", "key": ["target": "smithy.api#String"], "value": ["target": "smithy.api#String"],
                        "traits": ["smithy.api#length": length, "smithy.api#documentation": "Its notes."],
                    ],
                ]
            )
            let reading = try Self.read("restJson1", shapes)
            let properties = Self.schema(reading, "OrderInput")?["properties"]
            #expect(
                properties?["Name"] == [
                    "type": "string", "minLength": 1, "maxLength": 9, "pattern": "^a", "description": "Its name.", "deprecated": true, "default": "a",
                ]
            )
            #expect(properties?["Count"] == ["type": "integer", "format": "int32", "minimum": 1, "maximum": 9])
            #expect(properties?["Photo"] == ["type": "string", "format": "byte"])
            #expect(properties?["Tags"] == ["$ref": "#/components/schemas/Tags", "description": "Its tags."])
            #expect(Self.schema(reading, "Tags") == ["type": "array", "items": ["type": "string"], "minItems": 1, "maxItems": 9, "uniqueItems": true])
            #expect(
                Self.schema(reading, "Notes") == [
                    "type": "object", "additionalProperties": ["type": "string"], "minProperties": 1, "maxProperties": 9, "description": "Its notes.",
                ]
            )
        }

        @Test
        func `an enumeration holds the values its members state, else their names`() throws {
            let shapes = Self.operation(
                input: ["Size": ["target": "shop#Size"], "Level": ["target": "shop#Level"]],
                shapes: [
                    "shop#Size": [
                        "type": "enum",
                        "members": ["SMALL": ["target": "smithy.api#Unit", "traits": ["smithy.api#enumValue": "small"]], "LARGE": ["target": "smithy.api#Unit"]],
                    ],
                    "shop#Level": ["type": "intEnum", "members": ["ONE": ["target": "smithy.api#Unit", "traits": ["smithy.api#enumValue": 1]]]],
                ]
            )
            let reading = try Self.read("restJson1", shapes)
            #expect(Self.schema(reading, "Size") == ["type": "string", "enum": ["small", "LARGE"]])
            #expect(Self.schema(reading, "Level") == ["type": "integer", "enum": [1]])
        }

        @Test
        func `each member of a request stands where its binding says`() throws {
            let shapes = Self.operation(
                ["smithy.api#http": ["method": "POST", "uri": "/shops/{ShopID}/{FilePath+}"]],
                input: [
                    "ShopID": ["target": "smithy.api#String", "traits": ["smithy.api#httpLabel": [:], "smithy.api#required": [:]]],
                    "FilePath": ["target": "smithy.api#String", "traits": ["smithy.api#httpLabel": [:], "smithy.api#required": [:]]],
                    "Since": ["target": "smithy.api#Timestamp", "traits": ["smithy.api#httpQuery": "since", "smithy.api#documentation": "From when."]],
                    "Sizes": ["target": "shop#Sizes", "traits": ["smithy.api#httpQuery": "size"]],
                    "Rest": ["target": "shop#Texts", "traits": ["smithy.api#httpQueryParams": [:]]],
                    "At": ["target": "smithy.api#Timestamp", "traits": ["smithy.api#httpHeader": "X-At"]],
                    "Meta": ["target": "shop#Texts", "traits": ["smithy.api#httpPrefixHeaders": "X-Meta-"]],
                    "Note": ["target": "smithy.api#String", "traits": ["smithy.api#required": [:]]],
                ],
                shapes: [
                    "shop#Sizes": ["type": "list", "member": ["target": "shop#Size"]],
                    "shop#Size": ["type": "enum", "members": ["S": ["target": "smithy.api#Unit"]]],
                    "shop#Texts": ["type": "map", "key": ["target": "smithy.api#String"], "value": ["target": "smithy.api#String"]],
                ]
            )
            let reading = try Self.read("restJson1", shapes)
            let operation = reading.document.value["paths"]?["/shops/{shop_id}/{file_path}"]?["post"]
            let texts: Value = ["type": "object", "additionalProperties": ["type": "string"]]
            #expect(
                operation?["parameters"] == [
                    ["name": "shop_id", "in": "path", "required": true, "schema": ["type": "string"]],
                    ["name": "file_path", "in": "path", "required": true, "allowReserved": true, "schema": ["type": "string"]],
                    [
                        "name": "since", "in": "query", "description": "From when.", "required": false,
                        "schema": ["type": "string", "format": "date-time", "description": "From when."],
                    ],
                    ["name": "size", "in": "query", "required": false, "schema": ["type": "array", "items": ["$ref": "#/components/schemas/Size"]]],
                    ["name": "Rest", "in": "query", "required": false, "style": "form", "explode": true, "schema": texts],
                    ["name": "X-At", "in": "header", "required": false, "schema": ["type": "string", "format": "http-date"]],
                    ["name": "X-Meta-*", "in": "header", "required": false, "schema": texts],
                ]
            )
            #expect(
                operation?["requestBody"] == ["content": ["application/json": ["schema": ["$ref": "#/components/schemas/OrderInput"]]], "required": true]
            )
            #expect(Self.schema(reading, "OrderInput") == ["type": "object", "properties": ["Note": ["type": "string"]], "required": ["Note"]])
        }

        @Test(arguments: [
            ("OrderARN", "order_arn"), ("HTTPCode", "http_code"), ("kept_Snake", "kept_snake"), ("userID2", "user_id2"), ("A", "a"), ("URL_Path", "url_path"),
        ])
        func `a label is written in words with a line between them`(name: String, label: String) throws {
            let shapes = Self.operation(
                ["smithy.api#http": ["method": "POST", "uri": .string("/{\(name)}")]],
                input: Self.object(name, ["target": "smithy.api#String", "traits": ["smithy.api#httpLabel": [:], "smithy.api#required": [:]]])
            )
            #expect(try Self.read("restJson1", shapes).document.value["paths"]?.object?.map(\.key) == ["/{\(label)}"])
        }

        @Test(
            arguments: [
                ("/2026-01-01/orders", "/orders"), ("/2026-1-01/orders", nil), ("/year-mm-dd/orders", nil), ("/v1/orders", nil), ("/", nil), ("", nil),
            ] as [(String, String?)]
        )
        func `only a date that opens an address is left out of its place`(uri: String, place: String?) throws {
            let reading = try Self.read("restJson1", Self.operation(["smithy.api#http": ["method": "POST", "uri": .string(uri)]]))
            let item = reading.document.value["paths"]?[uri.isEmpty ? "/" : uri]
            #expect(item?["post"] != nil)
            #expect(item?["x-place"]?.string == place)
        }

        @Test
        func `an operation and its reply say what the model says of them`() throws {
            let shapes = Self.operation(
                ["smithy.api#documentation": "Orders a thing.", "smithy.api#deprecated": [:], "smithy.api#http": ["method": "POST", "uri": "/orders", "code": 201]],
                output: [
                    "Tag": [
                        "target": "smithy.api#String",
                        "traits": ["smithy.api#httpHeader": "ETag", "smithy.api#required": [:], "smithy.api#documentation": "Its tag."],
                    ]
                ]
            )
            let operation = Self.post(try Self.read("restJson1", shapes))
            #expect(operation?["description"] == "Orders a thing." && operation?["deprecated"] == true && operation?["x-lists"] == nil)
            #expect(
                operation?["responses"] == [
                    "201": [
                        "description": "",
                        "headers": ["ETag": ["description": "Its tag.", "required": true, "schema": ["type": "string", "description": "Its tag."]]],
                    ]
                ]
            )
            #expect(Self.post(try Self.read("restJson1", Self.operation()))?["responses"] == ["200": ["description": ""]])
        }

        static func service(_ service: Value, _ shapes: Value = [:]) throws -> Amazon.Smithy.Document {
            var all = shapes.object ?? IETF.RFC.`8259`.Object()
            all["shop#Shop"] = service
            return try Amazon.Smithy.Document(["smithy": "2.0", "shapes": .object(all)])
        }

        @Test
        func `a service says its title, its text and the errors of all its operations`() throws {
            let model = try Self.service(
                [
                    "type": "service", "version": "1", "operations": [["target": "shop#ListOrders"]],
                    "errors": [["target": "shop#Busy"], ["target": "mall#Closed"]], "rename": ["mall#Closed": "MallClosed"],
                    "traits": ["aws.protocols#awsJson1_0": [:], "smithy.api#title": "The shop", "smithy.api#documentation": "Sells."],
                ],
                [
                    "shop#ListOrders": ["type": "operation"],
                    "shop#Busy": ["type": "structure", "traits": ["smithy.api#httpError": 503, "smithy.api#documentation": "Come back."]],
                    "mall#Closed": ["type": "structure"],
                ]
            )
            let value = try Amazon.Smithy.Reading(model).document.value
            #expect(value["info"] == ["title": "The shop", "description": "Sells.", "version": "1"])
            #expect(value["servers"] == nil && value["security"] == nil && value["components"]?["securitySchemes"] == nil)
            let operation = value["paths"]?["/#X-Amz-Target=Shop.ListOrders"]?["post"]
            #expect(operation?["x-lists"] == true)
            #expect(operation?["x-errors"] == [["name": "Busy", "status": 503, "description": "Come back."], ["name": "MallClosed"]])
        }

        @Test
        func `a service without a protocol leaves its operations unread, and says so`() throws {
            let model = try Self.service(["type": "service", "operations": [["target": "shop#Ping"]]], ["shop#Ping": ["type": "operation"]])
            let reading = try Amazon.Smithy.Reading(model)
            #expect(reading.unread.map(\.description) == ["Ping: the service names no protocol"])
            #expect(reading.document.value["x-protocol"] == nil)
            #expect(Amazon.Smithy.Reading.Unread("Talk", .stream(member: "Events")).description == "Talk: Events of the request is an event stream")
        }

        @Test
        func `the service is the one asked for, else the only one`() throws {
            let shop = Amazon.Smithy.ID(namespace: "shop", name: "Shop")
            let mall = Amazon.Smithy.ID(namespace: "shop", name: "Mall")
            let model = try Self.service(["type": "service", "version": "1"], ["shop#Mall": ["type": "service", "version": "2"], "shop#Ping": ["type": "operation"]])
            #expect(try Amazon.Smithy.Reading(model, service: mall).document.info.version == "2")
            #expect(try Amazon.Smithy.Reading(model, service: shop).document.info.version == "1")
            #expect(throws: Amazon.Smithy.Reading.Error.service(nil)) { try Amazon.Smithy.Reading(model) }
            let ping = Amazon.Smithy.ID(namespace: "shop", name: "Ping")
            #expect(throws: Amazon.Smithy.Reading.Error.service(ping)) { try Amazon.Smithy.Reading(model, service: ping) }
        }

        static func bound(_ target: String, _ trait: String, _ value: Value = [:]) -> Value {
            ["Part": ["target": .string(target), "traits": object("smithy.api#\(trait)", value)]]
        }

        @Test(
            arguments: [
                ("awsJson1_0", ["shop#Order": ["type": "structure"]], "shop#Order: a value of another kind stands here"),
                (
                    "awsJson1_0", ["shop#Order": ["type": "operation", "input": ["target": "smithy.api#String"]]],
                    "smithy.api#String: a value of another kind stands here"
                ),
                ("restJson1", ["shop#Order": ["type": "operation"]], "shop#Order: the binding smithy.api#http cannot be read"),
                ("restJson1", operation(input: bound("smithy.api#Integer", "httpResponseCode")), "shop#Order/Part: the binding smithy.api#httpResponseCode cannot be read"),
                ("restJson1", operation(input: bound("smithy.api#String", "httpLabel")), "shop#Order/Part: the binding smithy.api#httpLabel cannot be read"),
                ("restJson1", operation(input: bound("shop#Order", "httpHeader", "X-Part")), "shop#Order: a value of another kind stands here"),
                ("restJson1", operation(input: bound("shop#Order", "httpPayload")), "shop#Order: a value of another kind stands here"),
                ("restJson1", operation(input: ["Part": ["target": "shop#Order"]]), "shop#OrderInput: a value of another kind stands here"),
                (
                    "restJson1", operation(input: ["Part": ["target": "smithy.api#String", "traits": ["smithy.api#length": ["min": "few"]]]]),
                    nil
                ),
                (
                    "restJson1",
                    operation(
                        input: ["One": ["target": "shop#Tag"], "Two": ["target": "mall#Tag"]],
                        shapes: ["shop#Tag": ["type": "enum"], "mall#Tag": ["type": "enum"]]
                    ), "two shapes or addresses are written as Tag"
                ),
                (
                    "restJson1", operation(input: bound("shop#Nest", "httpHeader", "X-Part"), shapes: ["shop#Nest": ["type": "list", "member": ["target": "shop#Nest"]]]),
                    "shop#Nest: a value of another kind stands here"
                ),
                (
                    "restJson1",
                    operation(
                        input: bound("shop#Nest", "httpQueryParams"),
                        shapes: ["shop#Nest": ["type": "map", "key": ["target": "smithy.api#String"], "value": ["target": "shop#Nest"]]]
                    ), "shop#Nest: a value of another kind stands here"
                ),
            ] as [(String, Value, String?)]
        )
        func `an operation that cannot be read is refused with its place`(name: String, shapes: Value, reason: String?) {
            let error = Self.refusal { try Self.read(name, shapes) }
            if let reason {
                #expect(error?.description == reason)
            } else if case .description(let cause)? = error {
                #expect(error?.description == "\(cause)")
            } else {
                Issue.record("expected the description to be refused, not \(String(describing: error))")
            }
        }

        @Test
        func `two operations at one address are refused, and a resource of another kind too`() throws {
            let ping: Value = ["type": "operation", "traits": ["smithy.api#http": ["method": "GET", "uri": "/ping"]]]
            let error = Self.refusal { try Self.reading(["aws.protocols#restJson1"], ["Ping", "Pong"], ["shop#Ping": ping, "shop#Pong": ping]) }
            #expect(error == .duplicate("GET /ping"))
            let model = try Self.service(["type": "service", "resources": [["target": "shop#Ping"]]], ["shop#Ping": ping])
            #expect(Self.refusal { try Amazon.Smithy.Reading(model) } == .model(.unexpected(at: "shop#Ping")))
        }

        @Test(
            arguments: [
                ("smithy.api#Document", "application/json", ["$ref": "#/components/schemas/Document"]), ("smithy.api#String", "text/plain", ["type": "string"]),
                ("smithy.api#Blob", "application/octet-stream", ["type": "string", "format": "binary"]),
                ("shop#Page", "text/html", ["type": "string"]), ("shop#Photo", "image/png", ["type": "string", "format": "binary"]),
            ] as [(String, String, Value)]
        )
        func `a payload has the type of its shape`(target: String, type: String, schema: Value) throws {
            let shapes = Self.operation(
                input: Self.bound(target, "httpPayload"),
                output: Self.bound(target, "httpPayload"),
                shapes: [
                    "shop#Page": ["type": "string", "traits": ["smithy.api#mediaType": "text/html"]],
                    "shop#Photo": ["type": "blob", "traits": ["smithy.api#mediaType": "image/png"]],
                ]
            )
            let reading = try Self.read("restJson1", shapes)
            let content: Value = Self.object(type, ["schema": schema])
            #expect(Self.post(reading)?["requestBody"] == ["content": content, "required": false])
            #expect(Self.post(reading)?["responses"]?["200"]?["content"] == content)
            #expect(Self.schema(reading, "Document") == (type == "application/json" ? [:] : nil))
        }

        @Test
        func `a timestamp and a map alone in a payload are written as their protocol does`() throws {
            for (name, type, format) in [("restJson1", "number", "epoch-seconds"), ("restXml", "string", "date-time")] {
                let reading = try Self.read(name, Self.operation(input: Self.bound("smithy.api#Timestamp", "httpPayload")))
                #expect(Self.schema(reading, "Timestamp") == ["type": .string(type), "format": .string(format)])
            }
        }

        @Test
        func `flattened members of an XML body stand in the shape that holds them`() throws {
            let flat: Value = ["smithy.api#xmlFlattened": [:], "smithy.api#documentation": "Many."]
            let shapes = Self.operation(
                input: [
                    "Tags": ["target": "shop#Tags", "traits": flat], "Notes": ["target": "shop#Notes", "traits": flat],
                    "Text": ["target": "smithy.api#String", "traits": flat], "Named": ["target": "shop#Named"],
                    "Blank": ["target": "smithy.api#String", "traits": ["smithy.api#xmlName": ""]],
                    "Other": ["target": "smithy.api#String", "traits": ["smithy.api#xmlName": "x:Other"]],
                ],
                shapes: [
                    "shop#Tags": ["type": "list", "member": ["target": "smithy.api#String"], "traits": ["smithy.api#length": ["min": 1]]],
                    "shop#Notes": [
                        "type": "map", "key": ["target": "smithy.api#String", "traits": ["smithy.api#xmlName": "K"]],
                        "value": ["target": "smithy.api#String", "traits": ["smithy.api#xmlName": "V"]],
                    ],
                    "shop#Named": ["type": "structure", "traits": ["smithy.api#xmlName": "Elsewhere"]],
                ]
            )
            let properties = Self.schema(try Self.read("restXml", shapes), "OrderInput")?["properties"]
            #expect(properties?["Tags"] == ["type": "array", "items": ["type": "string", "xml": ["name": "Tags"]], "minItems": 1, "description": "Many."])
            #expect(
                properties?["Notes"] == [
                    "type": "object", "additionalProperties": ["type": "string", "xml": ["name": "V"]], "xml": ["x-entries": ["key": "K", "value": "V"]], "description": "Many.",
                ]
            )
            #expect(properties?["Text"] == ["type": "string", "description": "Many."])
            #expect(properties?["Named"]?["xml"] == ["name": "Named"])
            #expect(properties?["Blank"]?["xml"] == ["name": "Blank"])
            #expect(properties?["Other"]?["xml"] == ["name": "Other", "prefix": "x"])
        }

        @Test
        func `a list or a map that says it is flattened in itself is read as a shape of its own`() throws {
            let flat: Value = ["smithy.api#xmlFlattened": [:]]
            let shapes = Self.operation(
                input: ["List": ["target": "shop#List", "traits": flat], "Map": ["target": "shop#Map", "traits": flat]],
                shapes: [
                    "shop#List": ["type": "list", "member": ["target": "shop#List", "traits": flat]],
                    "shop#Map": ["type": "map", "key": ["target": "smithy.api#String"], "value": ["target": "shop#Map", "traits": flat]],
                ]
            )
            let properties = Self.schema(try Self.read("restXml", shapes), "OrderInput")?["properties"]
            #expect(properties?["List"]?["items"]?["$ref"] == "#/components/schemas/List")
            #expect(properties?["Map"]?["additionalProperties"]?["$ref"] == "#/components/schemas/Map")
        }

        @Test
        func `a form of the Query protocol asks for its marks and for each member that is required`() throws {
            let shapes = Self.operation(input: [
                "Name": ["target": "smithy.api#String", "traits": ["smithy.api#required": [:]]], "Note": ["target": "smithy.api#String"],
            ])
            let operation = try Self.read("awsQuery", shapes).document.value["paths"]?["/?Action=Order&Version=2026-01-01"]?["post"]
            let content = operation?["requestBody"]?["content"]?["application/x-www-form-urlencoded"]
            #expect(content?["x-style"] == "dotted")
            #expect(
                content?["schema"] == [
                    "type": "object",
                    "properties": [
                        "Action": ["type": "string", "const": "Order"], "Version": ["type": "string", "const": "2026-01-01"],
                        "Name": ["type": "string"], "Note": ["type": "string"],
                    ], "required": ["Action", "Version", "Name"],
                ]
            )
            #expect(operation?["responses"] == ["200": ["description": ""]])
        }

        @Test(arguments: ["restJson1", "restXml"])
        func `headers with a prefix beside an event stream are headers of its reply`(name: String) throws {
            let shapes = Self.operation(
                output: [
                    "Events": ["target": "shop#Events", "traits": ["smithy.api#httpPayload": [:]]],
                    "Meta": ["target": "shop#Texts", "traits": ["smithy.api#httpPrefixHeaders": "X-Meta-"]],
                ],
                shapes: [
                    "shop#Events": ["type": "union", "traits": ["smithy.api#streaming": [:]], "members": ["Line": ["target": "smithy.api#Unit"]]],
                    "shop#Texts": ["type": "map", "key": ["target": "smithy.api#String"], "value": ["target": "smithy.api#String"]],
                ]
            )
            let reading = try Self.read(name, shapes)
            #expect(reading.omitted.isEmpty)
            #expect(
                Self.post(reading)?["responses"]?["200"]?["headers"] == ["X-Meta-*": ["schema": ["type": "object", "additionalProperties": ["type": "string"]]]]
            )
        }

        @Test
        func `an event has the name of its member, whatever name its JSON has`() throws {
            let shapes = Self.operation(
                output: ["Events": ["target": "shop#Events", "traits": ["smithy.api#httpPayload": [:]]]],
                shapes: [
                    "shop#Events": [
                        "type": "union", "traits": ["smithy.api#streaming": [:]],
                        "members": ["Line": ["target": "shop#Line", "traits": ["smithy.api#jsonName": "line"]]],
                    ],
                    "shop#Line": ["type": "structure"],
                ]
            )
            #expect(
                Self.schema(try Self.read("restJson1", shapes), "Events")?["oneOf"] == [
                    [
                        "type": "object", "properties": ["Line": ["$ref": "#/components/schemas/Line"]], "required": ["Line"],
                        "additionalProperties": false,
                    ]
                ]
            )
        }

        static func rules(_ rules: Value, taking parameters: Value = [:]) -> Value {
            var all = parameters.object ?? IETF.RFC.`8259`.Object()
            all["Region"] = ["builtIn": "AWS::Region", "type": "string"]
            return ["version": "1.0", "parameters": .object(all), "rules": rules]
        }

        static func addresses(_ rules: Value) throws -> [String] {
            try Self.read("awsJson1_0", Self.operation(), rules: rules).document.value["servers"]?.array.map { $0.compactMap { $0["url"]?.string } } ?? []
        }

        static func check(_ function: String, _ arguments: Value) -> Value {
            ["type": "endpoint", "conditions": [["fn": .string(function), "argv": arguments]], "endpoint": ["url": "https://met.example"]]
        }

        @Test(
            arguments: [
                (check("not", [false]), true), (check("not", [true]), false), (check("isSet", []), false), (["endpoint": ["url": "https://met.example"]], true),
                (["conditions": [["fn": "isSet"]], "endpoint": ["url": "https://met.example"]], false),
                (check("getAttr", [["ref": "Hosts"], "[0]"]), true), (check("getAttr", [["ref": "Hosts"], "[1]"]), false),
                (check("getAttr", [["ref": "Hosts"], "name"]), false), (check("stringEquals", ["a", "a"]), true), (check("stringEquals", ["a", "b"]), false),
                (check("booleanEquals", [["ref": "Gone"], ["ref": "Gone"]]), false), (check("aws.partition", [["ref": "Gone"]]), false),
                (check("isValidHostLabel", [["ref": "Gone"]]), false), (check("stringEquals", ["{Region}-{Gone}", "a"]), false),
                (check("isSet", ["{Region}-{Hosts}"]), false), (check("isSet", ["{Hosts#[0]}"]), true), (check("isSet", ["{Hosts#[7]}"]), false),
            ] as [(Value, Bool)]
        )
        func `a rule holds where its conditions do`(rule: Value, holds: Bool) throws {
            let rules = Self.rules(
                [rule, ["conditions": [], "endpoint": ["url": "https://else.example"]]],
                taking: ["Hosts": ["type": "stringArray", "default": ["shelf"]]]
            )
            #expect(try Self.addresses(rules) == Array(repeating: holds ? "https://met.example" : "https://else.example", count: 4))
        }

        @Test
        func `an address may be a value the rules hold, and what a rule assigns is held after it`() throws {
            let held = Self.rules(
                [["endpoint": ["url": ["ref": "Host"]]]],
                taking: ["Host": ["builtIn": "SDK::Host", "type": "string", "default": "https://held.example"]]
            )
            #expect(try Self.addresses(held) == Array(repeating: "https://held.example", count: 4))
            let assigned = Self.rules([
                ["conditions": [["fn": "aws.partition", "argv": [["ref": "Region"]], "assign": "P"]], "endpoint": ["url": "https://{Region}.{P#name}.example"]]
            ])
            #expect(try Self.addresses(assigned) == Array(repeating: "https://{region}.aws.example", count: 4))
        }

        @Test
        func `a parameter that is not in the address gives no address of its own, nor does one signed another way`() throws {
            let shelf: Value = ["Shelf": ["type": "string"]]
            #expect(try Self.addresses(Self.rules([["endpoint": ["url": "https://shop.example"]]], taking: shelf)).count == 4)
            let signed: Value = ["authSchemes": [["name": "sigv4a"]]]
            #expect(
                try Self.addresses(Self.rules([["endpoint": ["url": "https://shop.example", "properties": signed]]])) == ["https://shop.{region}.amazonaws.com"]
            )
        }

        @Test
        func `a server states its region only where it is another than the one asked for`() throws {
            for (region, stated) in [("{Region}", nil), ("us-east-1", "us-east-1")] as [(String, Value?)] {
                let signed: Value = ["authSchemes": [["name": "sigv4", "signingRegion": .string(region)]]]
                let rules = Self.rules([["endpoint": ["url": "https://{Region}.shop.example", "properties": signed]]])
                let server = try Self.read("awsJson1_0", Self.operation(), rules: rules).document.value["servers"]?[0]
                #expect(server?["x-signing-region"] == stated)
                #expect(server?["variables"] == ["region": ["default": "us-east-1"]])
            }
        }

        static func prefixed(_ prefix: String, _ rules: Value?, _ traits: Value = [:]) throws -> Amazon.Smithy.Reading {
            var stated = traits.object ?? IETF.RFC.`8259`.Object()
            stated["smithy.api#endpoint"] = ["hostPrefix": .string(prefix)]
            stated["smithy.rules#staticContextParams"] = ["Plane": ["value": "data"]]
            return try Self.read("awsJson1_0", Self.operation(.object(stated)), rules: rules)
        }

        static func server(_ reading: Amazon.Smithy.Reading) -> Value? {
            reading.document.value["paths"]?["/#X-Amz-Target=Shop_2026.Order"]?["post"]?["servers"]?[0]
        }

        @Test
        func `an operation with a host prefix has the host its rules give it, else the service's own`() throws {
            let isData: Value = [["fn": "stringEquals", "argv": [["ref": "Plane"], "data"]]]
            let parameters: Value = [
                "Plane": ["type": "string", "default": "control"], "FIPS": ["builtIn": "AWS::UseFIPS", "type": "boolean"],
                "Dual": ["builtIn": "AWS::UseDualStack", "type": "boolean"],
            ]
            let plain: Value = [["fn": "booleanEquals", "argv": [["ref": "FIPS"], false]], ["fn": "booleanEquals", "argv": [["ref": "Dual"], false]]]
            let shop: Value = ["endpoint": ["url": "https://shop.example"]]
            func url(_ data: Value) throws -> String? { Self.server(try Self.prefixed("in-", Self.rules([data, shop], taking: parameters)))?["url"]?.string }

            let conditions = Value.array(.init((isData.array.map { Array($0) } ?? []) + (plain.array.map { Array($0) } ?? [])))
            #expect(try url(["conditions": conditions, "endpoint": ["url": "https://data.example"]]) == "https://in-data.example")
            #expect(try url(["conditions": isData, "error": "none"]) == "https://in-shop.example")
            #expect(try url(["conditions": isData, "endpoint": ["url": "https://shop.example"]]) == "https://in-shop.example")

            let signed: Value = ["authSchemes": [["name": "sigv4", "signingName": "shopping"]]]
            let same = try Self.prefixed("in-", Self.rules([["conditions": isData, "endpoint": ["url": "https://data.example", "properties": signed]], shop], taking: parameters))
            #expect(Self.server(same) == ["url": "https://in-data.example"])

            let abroad: Value = ["url": "https://shop.example", "properties": ["authSchemes": [["name": "sigv4", "signingRegion": "us-east-1"]]]]
            let kept = try Self.prefixed("in-", Self.rules([["endpoint": abroad]], taking: parameters))
            #expect(Self.server(kept) == ["url": "https://in-shop.example", "x-signing-region": "us-east-1"])

            let other: Value = ["url": "https://shop.example", "properties": ["authSchemes": [["name": "sigv4", "signingName": "shop-data"]]]]
            let renamed = try Self.prefixed("in-", Self.rules([["conditions": isData, "endpoint": other], shop], taking: parameters))
            #expect(Self.server(renamed) == ["url": "https://in-shop.example", "x-signing-name": "shop-data"])
        }

        @Test
        func `a host prefix is put on the service's own address where the rules cannot be read`() throws {
            let reading = try Self.prefixed("in-", Self.rules([Self.check("aws.guess", [])]))
            #expect(reading.omitted == ["endpointRuleSet (function aws.guess)"])
            #expect(Self.server(reading) == ["url": "https://in-shop.{region}.amazonaws.com", "variables": ["region": ["default": "us-east-1"]]])
        }

        @Test
        func `a host prefix on an address without a scheme is named and left out`() throws {
            let reading = try Self.prefixed("in-", Self.rules([["endpoint": ["url": "shop.example"]]]))
            #expect(reading.omitted == ["Order (host prefix in-)"])
            #expect(Self.server(reading) == nil)
        }
    }
#endif
