extension Amazon.Smithy {

    struct Fields {

        let object: IETF.RFC.`8259`.Object

        let place: String

        init(_ value: IETF.RFC.`8259`.Value, at place: String) throws(Amazon.Smithy.Error) {
            guard let object = value.object else { throw .unexpected(at: place) }
            self.object = object
            self.place = place
        }
    }
}

extension Amazon.Smithy.Fields {

    func path(_ name: String) -> String { "\(place)/\(name)" }

    func text(_ name: String) throws(Amazon.Smithy.Error) -> String? {
        guard let value = object[name] else { return nil }
        guard let text = value.string else { throw .unexpected(at: path(name)) }
        return text
    }

    func required(_ name: String) throws(Amazon.Smithy.Error) -> String {
        guard let text = try text(name) else { throw .missing(name, at: place) }
        return text
    }

    func fields(_ name: String) throws(Amazon.Smithy.Error) -> Self? {
        guard let value = object[name] else { return nil }
        return try Self(value, at: path(name))
    }

    func target() throws(Amazon.Smithy.Error) -> Amazon.Smithy.ID {
        guard let id = Amazon.Smithy.ID(try required("target")) else { throw .unexpected(at: path("target")) }
        return id
    }

    func target(_ name: String) throws(Amazon.Smithy.Error) -> Amazon.Smithy.ID? { try fields(name)?.target() }

    func targets(_ name: String) throws(Amazon.Smithy.Error) -> [Amazon.Smithy.ID] {
        guard let value = object[name] else { return [] }
        guard let array = value.array else { throw .unexpected(at: path(name)) }
        var targets: [Amazon.Smithy.ID] = []
        for element in array { targets.append(try Self(element, at: path(name)).target()) }
        return targets
    }

    func traits(_ name: String = "traits") throws(Amazon.Smithy.Error) -> Amazon.Smithy.Traits {
        Amazon.Smithy.Traits(try fields(name)?.object ?? IETF.RFC.`8259`.Object())
    }

    func member(_ name: String) throws(Amazon.Smithy.Error) -> Amazon.Smithy.Member {
        guard let fields = try fields(name) else { throw .missing(name, at: place) }
        return try Amazon.Smithy.Member(name, fields)
    }

    func members() throws(Amazon.Smithy.Error) -> [Amazon.Smithy.Member] {
        guard let fields = try fields("members") else { return [] }
        var members: [Amazon.Smithy.Member] = []
        for (name, value) in fields.object {
            members.append(try Amazon.Smithy.Member(name, Self(value, at: fields.path(name))))
        }
        return members
    }
}
