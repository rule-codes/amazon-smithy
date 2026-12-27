extension Amazon.Smithy {

    public struct Shape: Sendable, Hashable {

        public var kind: Kind

        public var traits: Amazon.Smithy.Traits

        var mixins: [Amazon.Smithy.ID]

        public init(_ kind: Kind, traits: Amazon.Smithy.Traits = Amazon.Smithy.Traits()) {
            self.init(kind, traits: traits, mixins: [])
        }

        init(_ kind: Kind, traits: Amazon.Smithy.Traits, mixins: [Amazon.Smithy.ID]) {
            self.kind = kind
            self.traits = traits
            self.mixins = mixins
        }
    }
}

extension Amazon.Smithy.Shape {

    init(_ fields: Amazon.Smithy.Fields) throws(Amazon.Smithy.Error) {
        self.init(try Kind(fields), traits: try fields.traits(), mixins: try fields.targets("mixins"))
    }

    mutating func apply(_ traits: Amazon.Smithy.Traits, to member: String?) -> Bool {
        guard let member else {
            self.traits = traits.merged(over: self.traits)
            return true
        }
        var members = kind.members
        guard let index = members.firstIndex(where: { $0.name == member }) else { return false }
        members[index].traits = traits.merged(over: members[index].traits)
        kind.members = members
        return true
    }

    mutating func mix(_ base: Self) {
        var traits = base.traits
        for id in base.traits["smithy.api#mixin"]?["localTraits"]?.array ?? [] {
            if let id = id.string { traits[id] = nil }
        }
        traits["smithy.api#mixin"] = nil
        self.traits = self.traits.merged(over: traits)
        let stated = kind.members
        var own = Dictionary(minimumCapacity: stated.count) as [String: Amazon.Smithy.Member]
        for member in stated { own[member.name] = member }
        let members = base.kind.members.map { member in
            guard let own = own.removeValue(forKey: member.name) else { return member }
            return Amazon.Smithy.Member(member.name, own.target, traits: own.traits.merged(over: member.traits))
        }
        kind.members = members + stated.filter { own[$0.name] != nil }
    }
}
