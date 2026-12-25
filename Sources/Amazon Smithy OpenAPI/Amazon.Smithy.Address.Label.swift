#if OpenAPI
    import Amazon_Smithy

    extension Amazon.Smithy.Address {

        struct Label {

            let name: String

            let isGreedy: Bool
        }
    }

    extension Amazon.Smithy.Address.Label {

        init(_ text: Substring) {
            isGreedy = text.hasSuffix("+")
            let characters = Array(isGreedy ? text.dropLast() : text)
            var name = ""
            for (index, character) in characters.enumerated() {
                let follows = index > 0 && !characters[index - 1].isUppercase && characters[index - 1] != "_"
                let leads = index > 0 && index + 1 < characters.count && characters[index + 1].isLowercase && characters[index - 1] != "_"
                if character.isUppercase, follows || leads { name.append("_") }
                name += character.lowercased()
            }
            self.name = name
        }
    }
#endif
