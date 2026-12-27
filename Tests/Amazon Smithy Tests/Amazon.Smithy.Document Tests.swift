import Amazon_Smithy
import Testing

@Suite
struct `Amazon.Smithy.Document Tests` {
    static func model(_ shapes: IETF.RFC.`8259`.Value) throws -> Amazon.Smithy.Document {
        try Amazon.Smithy.Document(["smithy": "2.0", "shapes": shapes])
    }

    static func id(_ name: String) throws -> Amazon.Smithy.ID { try #require(Amazon.Smithy.ID("shop#\(name)")) }

    @Test
    func `an identifier names a shape and perhaps its member`() throws {
        let id = try #require(Amazon.Smithy.ID("com.shop#Order$id"))
        #expect(id == Amazon.Smithy.ID(namespace: "com.shop", name: "Order", member: "id"))
        #expect(id.description == "com.shop#Order$id")
        for text in ["Order", "#Order", "shop#", "shop#Order$", "a#b#c"] { #expect(Amazon.Smithy.ID(text) == nil) }
    }

    @Test
    func `the operations of a service are its own and those of its resources, each once`() throws {
        let model = try Self.model([
            "shop#Shop": ["type": "service", "version": "1", "operations": [["target": "shop#Ping"]], "resources": [["target": "shop#Order"]]],
            "shop#Order": [
                "type": "resource", "read": ["target": "shop#GetOrder"], "operations": [["target": "shop#Ping"]],
                "collectionOperations": [["target": "shop#CountOrders"]], "resources": [["target": "shop#Line"]],
            ],
            "shop#Line": ["type": "resource", "list": ["target": "shop#ListLines"]],
            "shop#Ping": ["type": "operation"],
            "shop#GetOrder": ["type": "operation"],
            "shop#CountOrders": ["type": "operation"],
            "shop#ListLines": ["type": "operation"],
        ])
        let id = try Self.id("Shop")
        #expect(model.services == [id])
        guard case .service(let service)? = model[id]?.kind else {
            Issue.record("expected a service")
            return
        }
        #expect(try model.operations(of: service).map(\.name) == ["CountOrders", "GetOrder", "ListLines", "Ping"])
    }

    @Test
    func `a shape takes the members and traits of its mixins, and traits applied from outside`() throws {
        let model = try Self.model([
            "shop#Named": [
                "type": "structure", "members": ["name": ["target": "smithy.api#String"]],
                "traits": ["smithy.api#mixin": ["localTraits": ["shop#local"]], "shop#local": [:], "shop#kept": [:]],
            ],
            "shop#Order": [
                "type": "structure", "mixins": [["target": "shop#Named"]], "members": ["id": ["target": "smithy.api#Integer"]],
            ],
            "shop#Order$name": ["type": "apply", "traits": ["smithy.api#required": [:]]],
        ])
        let order = try #require(model[Self.id("Order")])
        #expect(order.kind.members.map(\.name) == ["name", "id"])
        #expect(order.kind.members.map(\.isRequired) == [true, false])
        #expect(order.traits.has("shop#kept"))
        #expect(!order.traits.has("shop#local"))
        #expect(!order.traits.has("smithy.api#mixin"))
    }

    @Test
    func `the prelude's shapes need no definition`() throws {
        let model = Amazon.Smithy.Document()
        #expect(model[.unit]?.kind == .structure([]))
        #expect(model[Amazon.Smithy.ID(namespace: "smithy.api", name: "PrimitiveLong")]?.kind == .simple(.long))
        #expect(model[Amazon.Smithy.ID(namespace: "smithy.api", name: "Timestamp")]?.kind == .simple(.timestamp))
        #expect(model[Amazon.Smithy.ID(namespace: "smithy.api", name: "Nothing")] == nil)
    }

    @Test
    func `a model that Smithy does not define is refused with its place`() throws {
        #expect(throws: Amazon.Smithy.Error.unsupported("tuple", at: "shop#Pair/type")) {
            try Self.model(["shop#Pair": ["type": "tuple"]])
        }
        #expect(throws: Amazon.Smithy.Error.missing("member", at: "shop#Orders")) {
            try Self.model(["shop#Orders": ["type": "list"]])
        }
        #expect(throws: Amazon.Smithy.Error.unsupported("1.0", at: "#/smithy")) {
            try Amazon.Smithy.Document(["smithy": "1.0", "shapes": [:]])
        }
        let gone = try Self.id("Gone")
        #expect(throws: Amazon.Smithy.Error.unresolved(gone, at: "shop#Gone")) {
            try Self.model(["shop#Gone": ["type": "apply", "traits": [:]]])
        }
    }

    @Test
    func `a shape set to nil is gone, from the names too`() throws {
        var model = try Self.model(["shop#Ping": ["type": "operation"]])
        let id = try Self.id("Ping")
        model[id] = nil
        #expect(model[id] == nil)
        #expect(model.names.isEmpty)
    }

    static func service(_ model: Amazon.Smithy.Document, _ name: String) throws -> Amazon.Smithy.Service {
        let kind = model[try Self.id(name)]?.kind
        guard case .service(let service)? = kind else { throw Amazon.Smithy.Error.unexpected(at: "\(String(describing: kind))") }
        return service
    }

    @Test(
        arguments: [
            (1, .unexpected(at: "#")),
            (["shapes": [:]], .missing("smithy", at: "#")),
            (["smithy": 2], .unexpected(at: "#/smithy")),
            (["smithy": "2.0", "shapes": 1], .unexpected(at: "#/shapes")),
            (["smithy": "2.0", "shapes": ["Order": [:]]], .unexpected(at: "#/shapes/Order")),
            (["smithy": "2.0", "shapes": ["shop#Order": 1]], .unexpected(at: "shop#Order")),
            (["smithy": "2.0", "shapes": ["shop#Order": [:]]], .missing("type", at: "shop#Order")),
            (["smithy": "2.0", "shapes": ["shop#Names": ["type": "list", "member": [:]]]], .missing("target", at: "shop#Names/member")),
            (["smithy": "2.0", "shapes": ["shop#Names": ["type": "list", "member": ["target": "Name"]]]], .unexpected(at: "shop#Names/member/target")),
            (["smithy": "2.0", "shapes": ["shop#Shop": ["type": "service", "operations": 1]]], .unexpected(at: "shop#Shop/operations")),
            (["smithy": "2.0", "shapes": ["shop#Shop": ["type": "service", "rename": ["Order": "Sale"]]]], .unexpected(at: "shop#Shop/rename/Order")),
            (
                [
                    "smithy": "2.0",
                    "shapes": [
                        "shop#Order": ["type": "structure", "mixins": [["target": "shop#Named"]]],
                        "shop#Named": ["type": "structure", "mixins": [["target": "shop#Order"]]],
                    ],
                ], .unexpected(at: "shop#Order/mixins")
            ),
            (
                ["smithy": "2.0", "shapes": ["shop#Order": ["type": "structure", "mixins": [["target": "shop#Gone"]]]]],
                .unresolved(Amazon.Smithy.ID(namespace: "shop", name: "Gone"), at: "shop#Order/mixins")
            ),
            (
                ["smithy": "2.0", "shapes": ["shop#Order": ["type": "structure"], "shop#Order$id": ["type": "apply"]]],
                .unresolved(Amazon.Smithy.ID(namespace: "shop", name: "Order", member: "id"), at: "shop#Order$id")
            ),
        ] as [(IETF.RFC.`8259`.Value, Amazon.Smithy.Error)]
    )
    func `a malformed model is refused at the place that is wrong`(model: IETF.RFC.`8259`.Value, error: Amazon.Smithy.Error) {
        #expect(throws: error) { try Amazon.Smithy.Document(model) }
    }

    @Test
    func `an error says where it stands and what is wrong`() {
        let gone = Amazon.Smithy.ID(namespace: "shop", name: "Gone")
        #expect(
            [.missing("type", at: "shop#Order"), .unexpected(at: "#"), .unsupported("tuple", at: "shop#Pair/type"), .unresolved(gone, at: "shop#Order")]
                .map { (error: Amazon.Smithy.Error) in error.description } == [
                    "shop#Order: type is missing", "#: a value of another kind stands here",
                    "shop#Pair/type: tuple is not one Smithy 2.0 defines", "shop#Order: the model defines no shape shop#Gone",
                ]
        )
    }

    @Test
    func `a service may leave out its version, and holds the new names of its shapes`() throws {
        let model = try Amazon.Smithy.Document([
            "smithy": "2",
            "shapes": [
                "shop#Shop": ["type": "service", "rename": ["mall#Order": "MallOrder"], "errors": [["target": "shop#Closed"]]],
                "shop#Closed": ["type": "structure"],
            ],
        ])
        #expect("\(model.version)" == "2")
        let service = try Self.service(model, "Shop")
        #expect("\(service.version)".isEmpty)
        #expect(service.renamed == [Amazon.Smithy.ID(namespace: "mall", name: "Order"): "MallOrder"])
        #expect(service.errors == [try Self.id("Closed")])
        #expect(model[try Self.id("Closed")]?.kind == .structure([]))
    }

    @Test
    func `resources that hold each other give their operations once, and a resource of another kind is refused`() throws {
        let model = try Self.model([
            "shop#Shop": ["type": "service", "resources": [["target": "shop#Order"]]],
            "shop#Order": ["type": "resource", "read": ["target": "shop#GetOrder"], "resources": [["target": "shop#Line"]]],
            "shop#Line": ["type": "resource", "read": ["target": "shop#GetLine"], "resources": [["target": "shop#Order"]]],
            "shop#Mall": ["type": "service", "resources": [["target": "shop#Shop"]]],
        ])
        #expect(try model.operations(of: try Self.service(model, "Shop")).map(\.name) == ["GetLine", "GetOrder"])
        #expect(throws: Amazon.Smithy.Error.unexpected(at: "shop#Shop")) { try model.operations(of: try Self.service(model, "Mall")) }
    }

    @Test(
        arguments: [
            (["type": "string"], ["type": "string"], .simple(.string)),
            (
                ["type": "enum", "members": ["A": ["target": "smithy.api#Unit"]]], ["type": "enum", "members": ["B": ["target": "smithy.api#Unit"]]],
                .texts([.init("A", .unit), .init("B", .unit)])
            ),
            (
                ["type": "intEnum", "members": ["A": ["target": "smithy.api#Unit"]]], ["type": "intEnum", "members": ["B": ["target": "smithy.api#Unit"]]],
                .numbers([.init("A", .unit), .init("B", .unit)])
            ),
            (
                ["type": "union", "members": ["a": ["target": "shop#A"]]], ["type": "union", "members": ["b": ["target": "shop#B"]]],
                .union([.init("a", .init(namespace: "shop", name: "A")), .init("b", .init(namespace: "shop", name: "B"))])
            ),
            (
                ["type": "list", "member": ["target": "shop#A"]], ["type": "list", "member": ["target": "shop#B"]],
                .list(.init("member", .init(namespace: "shop", name: "B")))
            ),
            (
                ["type": "map", "key": ["target": "shop#A"], "value": ["target": "shop#A"]],
                ["type": "map", "key": ["target": "shop#A"], "value": ["target": "shop#B"]],
                .map(key: .init("key", .init(namespace: "shop", name: "A")), value: .init("value", .init(namespace: "shop", name: "B")))
            ),
        ] as [(IETF.RFC.`8259`.Value, IETF.RFC.`8259`.Value, Amazon.Smithy.Shape.Kind)]
    )
    func `a shape of each kind takes a mixin`(base: IETF.RFC.`8259`.Value, own: IETF.RFC.`8259`.Value, kind: Amazon.Smithy.Shape.Kind) throws {
        var mixin = try #require(base.object)
        mixin["traits"] = ["smithy.api#mixin": [:], "shop#kept": "base", "shop#own": "base"]
        var shape = try #require(own.object)
        shape["mixins"] = [["target": "shop#Base"]]
        shape["traits"] = ["shop#own": "own"]
        let model = try Self.model(["shop#Own": .object(shape), "shop#Base": .object(mixin)])
        let read = try #require(model[try Self.id("Own")])
        #expect(read.kind == kind)
        #expect(read.traits == Amazon.Smithy.Traits(["shop#kept": "base", "shop#own": "own"]))
    }

    @Test
    func `a later mixin stands over an earlier one, and the shape over both`() throws {
        let text = Amazon.Smithy.ID(namespace: "smithy.api", name: "String")
        let model = try Self.model([
            "shop#Order": [
                "type": "structure", "mixins": [["target": "shop#First"], ["target": "shop#Last"]],
                "members": ["id": ["target": "smithy.api#String", "traits": ["shop#from": "order"]]],
            ],
            "shop#First": [
                "type": "structure",
                "members": [
                    "id": ["target": "smithy.api#Integer", "traits": ["shop#from": "first", "shop#first": [:]]],
                    "name": ["target": "smithy.api#String", "traits": ["shop#from": "first"]],
                ],
            ],
            "shop#Last": ["type": "structure", "members": ["name": ["target": "smithy.api#String", "traits": ["shop#from": "last"]]]],
        ])
        #expect(
            model[try Self.id("Order")]?.kind.members == [
                .init("id", text, traits: .init(["shop#from": "order", "shop#first": [:]])),
                .init("name", text, traits: .init(["shop#from": "last"])),
            ]
        )
    }

    @Test
    func `a mixin has its own mixins first, also where the model holds it later`() throws {
        let model = try Self.model([
            "shop#Order": ["type": "structure", "mixins": [["target": "shop#Named"]]],
            "shop#Named": ["type": "structure", "mixins": [["target": "shop#Dated"]], "members": ["name": ["target": "smithy.api#String"]]],
            "shop#Dated": ["type": "structure", "members": ["at": ["target": "smithy.api#Timestamp"]]],
        ])
        #expect(model[try Self.id("Order")]?.kind.members.map(\.name) == ["at", "name"])
        #expect(model[try Self.id("Named")]?.kind.members.map(\.name) == ["at", "name"])
    }

    @Test
    func `a trait applied from outside stands over the shape's own`() throws {
        let shapes = IETF.RFC.`8259`.Object([
            (key: "shop#Name", value: ["type": "string", "traits": ["shop#own": "own", "shop#kept": "own"]]),
            (key: "shop#Name", value: ["type": "apply", "traits": ["shop#own": "applied"]]),
        ])
        #expect(try Self.model(.object(shapes))[try Self.id("Name")]?.traits == Amazon.Smithy.Traits(["shop#own": "applied", "shop#kept": "own"]))
    }

    @Test
    func `the members of a list, a map and a shape without members stay whole`() throws {
        let member = Amazon.Smithy.Member("member", .unit)
        let other = Amazon.Smithy.Member("other", .unit)
        var list = Amazon.Smithy.Shape.Kind.list(member)
        list.members = []
        #expect(list == .list(member))
        list.members = [other]
        #expect(list == .list(other))
        var map = Amazon.Smithy.Shape.Kind.map(key: member, value: member)
        map.members = [other]
        #expect(map == .map(key: member, value: member))
        map.members = [other, member]
        #expect(map == .map(key: other, value: member))
        var simple = Amazon.Smithy.Shape.Kind.simple(.blob)
        simple.members = [member]
        #expect(simple == .simple(.blob) && simple.members.isEmpty)
    }
}
