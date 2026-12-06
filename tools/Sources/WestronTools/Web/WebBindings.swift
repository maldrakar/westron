/// A contract's token bindings, read so that the web's tests can hold the hand-written CSS to them: for one
/// combination of options and a state, the token each binding gives (decisions/0020, point 4.1).
///
/// A binding is a token, a shape (`capsule`), a map from the values of one option to tokens (`{ s: …, m: …, l: … }`),
/// or cases, of which the first whose `when` matches gives the token, `null` for none, and no case matching gives the
/// binding's own `token` beside its cases (Rule's `line.color`), or none without one.
/// A key a `when` leaves out matches any value; `state` matches the state, and rest is no state. A `state` of the form
/// `{ all: [checked, pressed] }` (Chip's) matches only a combination in every state it names, which the matrix, a
/// state a row, never draws.
struct WebBindings: Equatable {
    enum Binding: Equatable {
        case token(String)
        case shape(String)
        case byValue(option: String, tokens: [String: String])
        case cases([Case], otherwise: String?)
    }

    struct Case: Equatable {
        /// By option, or `state`, the values it matches.
        let when: [String: Set<String>]
        let token: String?
        /// By key, `state`, the values all of which it requires at once.
        var all: [String: Set<String>] = [:]
    }

    /// In the contract's order.
    let bindings: [(name: String, binding: Binding)]

    static func == (lhs: WebBindings, rhs: WebBindings) -> Bool {
        lhs.bindings.map(\.name) == rhs.bindings.map(\.name)
            && lhs.bindings.map(\.binding) == rhs.bindings.map(\.binding)
    }

    static let stateKey = "state"

    /// - Throws: `ContractProblem` for a binding none of these forms reads, which `spec check` rejects first.
    init(document: JSON, contract: ComponentContract, source: String) throws(ContractProblem) {
        let path = DocumentPath.root.key("tokens")
        var bindings: [(name: String, binding: Binding)] = []
        for member in document["tokens"]?.members ?? [] {
            let at = path.key(member.key)
            if let value = member.value.string {
                bindings.append((member.key, value.contains(".") ? .token(value) : .shape(value)))
            } else if let cases = member.value["cases"]?.elements {
                var read: [Case] = []
                for (index, entry) in cases.enumerated() {
                    var when: [String: Set<String>] = [:]
                    var all: [String: Set<String>] = [:]
                    for condition in entry["when"]?.members ?? [] {
                        if let list = condition.value["all"], let values = Self.values(list) {
                            all[condition.key] = values
                            continue
                        }
                        guard let values = Self.values(condition.value) else {
                            throw ContractProblem(
                                source: source, path: at.key("cases").index(index).key("when").key(condition.key),
                                "a value, or a list of values")
                        }
                        when[condition.key] = values
                    }
                    read.append(Case(when: when, token: entry["token"]?.string, all: all))
                }
                bindings.append((member.key, .cases(read, otherwise: member.value["token"]?.string)))
            } else if let map = member.value.members {
                let keys = Set(map.map(\.key))
                let option = contract.options.first { option in
                    if case .enumeration(let values, _) = option.kind { return keys.isSubset(of: Set(values)) }
                    return false
                }
                guard let option else {
                    throw ContractProblem(source: source, path: at, "its keys are the values of no option")
                }
                var tokens: [String: String] = [:]
                for entry in map {
                    guard let token = entry.value.string else {
                        throw ContractProblem(source: source, path: at.key(entry.key), "a token")
                    }
                    tokens[entry.key] = token
                }
                bindings.append((member.key, .byValue(option: option.name, tokens: tokens)))
            } else {
                throw ContractProblem(source: source, path: at, "a token, a shape, cases or a map by value")
            }
        }
        self.bindings = bindings
    }

    private static func values(_ value: JSON) -> Set<String>? {
        switch value {
        case .string(let string): [string]
        case .bool(let bool): [String(bool)]
        case .array(let elements):
            Set(
                elements.compactMap { element -> String? in
                    if case .bool(let bool) = element { return String(bool) }
                    return element.string
                })
        default: nil
        }
    }

    /// What each binding gives a combination, by binding name, in the contract's order: a token path, a shape, or nil
    /// for none.
    func resolve(options: [String: String], state: String?) -> [(name: String, value: String?)] {
        bindings.map { name, binding in
            switch binding {
            case .token(let token): (name, token)
            case .shape(let shape): (name, shape)
            case .byValue(let option, let tokens): (name, options[option].flatMap { tokens[$0] })
            case .cases(let cases, let otherwise):
                (
                    name,
                    cases.first { item in
                        item.when.allSatisfy { key, values in
                            if key == Self.stateKey { return state.map(values.contains) ?? false }
                            return options[key].map(values.contains) ?? false
                        }
                            && item.all.allSatisfy { key, values in
                                let entered: Set<String> =
                                    key == Self.stateKey ? Set(state.map { [$0] } ?? []) : Set(options[key].map { [$0] } ?? [])
                                return values.isSubset(of: entered)
                            }
                    }.map(\.token) ?? otherwise
                )
            }
        }
    }
}
