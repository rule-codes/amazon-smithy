public import Version

extension Amazon.Smithy {

    public struct Document: Sendable, Hashable {

        public var version: Version.Opaque

        public private(set) var names: [Amazon.Smithy.ID]

        private var shapes: [Amazon.Smithy.ID: Amazon.Smithy.Shape]

        public init(version: Version.Opaque = "2.0") {
            self.version = version
            names = []
            shapes = [:]
        }
    }
}

extension Amazon.Smithy.Document {

    public subscript(_ id: Amazon.Smithy.ID) -> Amazon.Smithy.Shape? {
        get { shapes[id] ?? Self.prelude(id) }
        set {
            if let newValue {
                if shapes.updateValue(newValue, forKey: id) == nil { names.append(id) }
            } else if shapes.removeValue(forKey: id) != nil {
                names.removeAll { $0 == id }
            }
        }
    }

    private static func prelude(_ id: Amazon.Smithy.ID) -> Amazon.Smithy.Shape? {
        guard id.namespace == Amazon.Smithy.ID.prelude, id.member == nil else { return nil }
        if id == .unit { return .init(.structure([])) }
        return Amazon.Smithy.Shape.Simple(prelude: id.name).map { .init(.simple($0)) }
    }

    func shape(_ id: Amazon.Smithy.ID, at place: String) throws(Amazon.Smithy.Error) -> Amazon.Smithy.Shape {
        guard let shape = self[id] else { throw .unresolved(id, at: place) }
        return shape
    }
}

extension Amazon.Smithy.Document {

    public init(_ value: IETF.RFC.`8259`.Value) throws(Amazon.Smithy.Error) {
        let fields = try Amazon.Smithy.Fields(value, at: "#")
        self.init(version: Version.Opaque(try fields.required("smithy")))
        guard version == "2" || version.value.hasPrefix("2.") else { throw .unsupported(version.value, at: fields.path("smithy")) }
        var applied: [(id: Amazon.Smithy.ID, traits: Amazon.Smithy.Traits, place: String)] = []
        if let shapes = try fields.fields("shapes") {
            for (key, value) in shapes.object {
                guard let id = Amazon.Smithy.ID(key) else { throw .unexpected(at: shapes.path(key)) }
                let shape = try Amazon.Smithy.Fields(value, at: key)
                if try shape.required("type") == "apply" {
                    applied.append((id, try shape.traits(), key))
                } else {
                    self[id] = try Amazon.Smithy.Shape(shape)
                }
            }
        }
        applied = applied.filter { !apply($0.traits, to: $0.id) }
        var mixed: Set<Amazon.Smithy.ID> = []
        for id in names { try mix(id, &mixed, below: []) }
        for (id, traits, place) in applied {
            guard apply(traits, to: id) else { throw .unresolved(id, at: place) }
        }
    }

    private mutating func apply(_ traits: Amazon.Smithy.Traits, to id: Amazon.Smithy.ID) -> Bool {
        guard var shape = shapes[id.shape], shape.apply(traits, to: id.member) else { return false }
        shapes[id.shape] = shape
        return true
    }

    private mutating func mix(
        _ id: Amazon.Smithy.ID,
        _ mixed: inout Set<Amazon.Smithy.ID>,
        below: [Amazon.Smithy.ID]
    ) throws(Amazon.Smithy.Error) {
        guard !mixed.contains(id), var shape = shapes[id] else { return }
        guard !below.contains(id) else { throw .unexpected(at: "\(id)/mixins") }
        for base in shape.mixins.reversed() {
            try mix(base, &mixed, below: below + [id])
            shape.mix(try self.shape(base, at: "\(id)/mixins"))
        }
        shape.mixins = []
        shapes[id] = shape
        mixed.insert(id)
    }
}

extension Amazon.Smithy.Document {

    public var services: [Amazon.Smithy.ID] {
        names.filter { id in
            guard case .service? = shapes[id]?.kind else { return false }
            return true
        }
    }

    public func operations(of service: Amazon.Smithy.Service) throws(Amazon.Smithy.Error) -> [Amazon.Smithy.ID] {
        var operations = service.operations
        var waiting = service.resources
        var visited: Set<Amazon.Smithy.ID> = []
        while let id = waiting.popLast() {
            guard visited.insert(id).inserted else { continue }
            guard case .resource(let resource) = try shape(id, at: "resources").kind else { throw .unexpected(at: "\(id)") }
            operations += resource.operations
            waiting += resource.resources
        }
        var seen: Set<Amazon.Smithy.ID> = []
        return operations.filter { seen.insert($0).inserted }.sorted { $0.name < $1.name }
    }
}
