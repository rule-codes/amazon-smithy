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
            #expect(text.contains("-> HTTP.Stream<Shop.Events, Shop.Failure>"))
            #expect(text.contains(".CreateHeaders, HTTP.Stream<Shop.Events, Shop.Failure>>") == isBound)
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
    }
#endif
