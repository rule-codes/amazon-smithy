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
}
