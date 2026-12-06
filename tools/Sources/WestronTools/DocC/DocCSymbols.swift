import Foundation

/// The symbol links of the DocC catalogs (`DocCCatalogs`), each built from a declaration the generator knows, never
/// typed: `` ``SwiftUICore/View/buttonStyle(_:size:iconOnly:floating:)`` ``, `` ``Icon/init(_:label:)-(Westron.Icon,S)`` ``.
///
/// A link names a symbol by its path in WestronUI's symbol graph: an extension of a system type starts with the
/// module that declares the type (`systemModules`), a symbol of westron's own, its views and the `Westron` namespace
/// that WestronUI re-exports, with no module. Where two declarations the generator knows share a path, both links add
/// their parameter types, as DocC wants for overloads.
struct DocCSymbols {
    /// The module of each system type westron extends, which a link to an extension names first. DocC's build holds
    /// it: an extension of a type missing here fails generation (`link` throws, on every path that builds a link), one
    /// with the wrong module fails `check.sh docs`. `DocCCatalogs.Sources.systemModules` carries it, for the tests.
    static let systemModules: [String: String] = [
        "View": "SwiftUICore", "Text": "SwiftUICore", "Color": "SwiftUICore", "Font": "SwiftUICore",
        "Image": "SwiftUICore", "Animation": "SwiftUICore", "Shape": "SwiftUICore", "InsettableShape": "SwiftUICore",
        "Toggle": "SwiftUI", "Label": "SwiftUI", "CGFloat": "CoreFoundation", "Double": "Swift",
    ]

    /// A kind of token: its title, the types of WestronTokens' namespace it holds, and the SwiftUI type whose statics
    /// WestronUI generates from its tree, if any.
    struct KindEntry {
        let title: String
        let types: [String]
        var statics: String? = nil
    }

    /// The kinds of token in their order on the landing pages. Every public type of WestronTokens' namespace is in
    /// exactly one; a type added there fails generation until it is placed here.
    static let kindTable: [KindEntry] = [
        KindEntry(title: "Colors", types: ["Color", "RGB"]),
        KindEntry(title: "List colors", types: ["Category"]),
        KindEntry(title: "Text roles", types: ["TextRole"]),
        KindEntry(title: "Lengths", types: ["Dimension"], statics: "CGFloat"),
        KindEntry(title: "Numbers", types: ["Number"], statics: "Double"),
        KindEntry(title: "Motion", types: ["Transition"], statics: "Animation"),
        KindEntry(title: "Shadows", types: ["Shadow"]),
        KindEntry(title: "Themes", types: ["Theme"]),
        KindEntry(title: "Icons", types: ["Icon"]),
    ]

    /// A kind's links: its types, which the landing pages curate, and on WestronUI's its SwiftUI accessors and
    /// adapters, which it links in its prose: members of the system's types, curated nowhere, so that DocC keeps the
    /// pages of the types and modules they extend.
    struct Kind {
        let title: String
        let accessors: [String]
        let types: [String]
    }

    /// A declaration a link can name.
    struct Symbol {
        /// `View`, `Westron.Theme`, `Icon`.
        let container: String
        /// `buttonStyle`, `init`, `systemName`.
        let name: String
        /// Nil for a property or a type member that takes none.
        let parameters: [SwiftDeclarations.Parameter]?

        /// `View/buttonStyle(_:size:)`, `Westron/Theme/init(colorScheme:contrast:)`.
        var path: String {
            let base = (container.isEmpty ? [] : container.split(separator: ".").map(String.init)) + [name]
            let last = parameters.map { name + "(" + $0.map { $0.label + ":" }.joined() + ")" } ?? name
            return (base.dropLast() + [last]).joined(separator: "/")
        }

        /// `(Westron.Icon,S)`.
        var types: String {
            "(" + (parameters ?? []).map { $0.type.replacingOccurrences(of: " ", with: "") }.joined(separator: ",")
                + ")"
        }
    }

    let sources: DocCCatalogs.Sources
    let modules: [String: String]
    /// The views of westron's own components, which a link names with no module.
    let ownTypes: Set<String>
    /// The paths more than one known declaration has.
    let overloaded: Set<String>

    init(_ sources: DocCCatalogs.Sources) throws {
        self.sources = sources
        modules = sources.systemModules
        ownTypes = Set(sources.cards.flatMap { $0.views.map(\.type) })
        var counts: [String: Set<String>] = [:]
        for symbol in sources.cards.flatMap({ Self.call($0) }) + sources.adapters.map(Self.symbol) {
            counts[symbol.path, default: []].insert(symbol.types)
        }
        overloaded = Set(counts.filter { $0.value.count > 1 }.keys)
        let placed = Self.kindTable.flatMap(\.types)
        let missing = placed.filter { !sources.tokenTypes.contains($0) }
        let unplaced = sources.tokenTypes.filter { !placed.contains($0) }
        guard missing.isEmpty, unplaced.isEmpty else {
            throw DocCCatalogs.Failure(
                description: "\(sources.tokenTypesSource): DocCSymbols.kindTable places "
                    + (missing.isEmpty
                        ? "" : "\(missing.map { "Westron.\($0)" }), which WestronTokens does not declare")
                    + (missing.isEmpty || unplaced.isEmpty ? "" : ", and ")
                    + (unplaced.isEmpty ? "" : "no kind for \(unplaced.map { "Westron.\($0)" })")
                    + ": change the table with the types")
        }
    }

    /// The declarations of a component's call: its views' initializers, its modifiers, its hidden-label initializers.
    static func call(_ card: ComponentCard) -> [Symbol] {
        var out: [Symbol] = []
        for view in card.views {
            out.append(Symbol(container: "", name: view.type, parameters: nil))
            out += view.initializers.map { Symbol(container: view.type, name: "init", parameters: $0.parameters) }
        }
        out += card.functions.map { Symbol(container: $0.extends, name: $0.name, parameters: $0.parameters) }
        for label in card.hiddenLabels {
            out += label.api.initializers.map {
                Symbol(container: label.api.control, name: "init", parameters: $0.parameters)
            }
        }
        return out
    }

    static func symbol(_ declaration: SwiftDeclarations.Declaration) -> Symbol {
        Symbol(
            container: declaration.container, name: declaration.name,
            parameters: declaration.kind == .var ? nil : declaration.parameters)
    }

    /// `` ``SwiftUICore/View/category(_:)`` ``.
    func link(_ symbol: Symbol) throws -> String {
        let root = String(symbol.container.split(separator: ".").first ?? "")
        var path = symbol.path
        if !root.isEmpty, root != ContextNames.namespace, !ownTypes.contains(root) {
            guard let module = modules[root] else {
                throw DocCCatalogs.Failure(
                    description: "DocCSymbols.systemModules has no module for `\(root)`, which `\(symbol.path)` "
                        + "extends: add to the table the module that declares `\(root)`, as DocC's symbol graph of "
                        + "WestronUI names it")
            }
            path = module + "/" + path
        }
        if overloaded.contains(symbol.path) { path += "-" + symbol.types }
        return "``\(path)``"
    }

    /// A link as a list item says it, with whose member it is: DocC shows a symbol link by its last segment alone, so
    /// `` ``SwiftUICore/View/textRole(_:)`` `` and `` ``SwiftUICore/Text/textRole(_:)`` `` would read the same.
    /// `` ``SwiftUICore/Text/textRole(_:)``, on `Text` ``, `` ``Icon/init(_:)``, of `Icon` ``; an overload, with its
    /// parameter types, `` …, of `Color`, taking `Westron.RGB` ``; a type alone, as it is.
    func item(_ symbol: Symbol) throws -> String {
        let link = try link(symbol)
        guard !symbol.container.isEmpty else { return link }
        var out = link + (symbol.name == "init" ? ", of `" : ", on `") + symbol.container + "`"
        if overloaded.contains(symbol.path) {
            out += ", taking `" + (symbol.parameters ?? []).map(\.type).joined(separator: ", ") + "`"
        }
        return out
    }

    /// `` ``Westron/Color`` `` for `Color`.
    static func tokenType(_ name: String) -> String { "``\(ContextNames.namespace)/\(name)``" }

    /// The list items of a component's call (`item`): its views, their initializers, its modifiers.
    /// - Throws: `DocCCatalogs.Failure` for an extension of a system type `systemModules` does not place.
    func call(_ card: ComponentCard) throws -> [String] {
        try Self.call(card).map(item)
    }

    /// The links of a component's own views, `` ``Icon`` ``: the types of its call, which a Topics section curates.
    func views(_ card: ComponentCard) -> [String] {
        card.views.map { "``\($0.type)``" }
    }

    /// The links of a component's values: its option enums, then the token types its call takes.
    func values(_ card: ComponentCard) -> [String] {
        let parameters = Self.call(card).flatMap { $0.parameters ?? [] }.map(\.type)
        var names: [String] = []
        for type in parameters {
            for name in Self.namespaceTypes(in: type) where !names.contains(name) { names.append(name) }
        }
        return enums(card) + names.map(Self.tokenType)
    }

    /// `` ``ButtonVariant`` ``, one per option enum.
    func enums(_ card: ComponentCard) -> [String] {
        var seen: [String] = []
        for item in card.enums where !seen.contains(item.type) { seen.append(item.type) }
        return seen.map { "``\($0)``" }
    }

    /// `Icon` for `Westron.Icon?`.
    static func namespaceTypes(in type: String) -> [String] {
        let ns = NSString(string: type)
        return namespaceType.matches(in: type, range: NSRange(location: 0, length: ns.length)).map {
            ns.substring(with: $0.range(at: 1))
        }
    }

    private static let namespaceType = try! NSRegularExpression(
        pattern: "\\b" + ContextNames.namespace + #"\.([A-Z]\w*)"#)

    /// The kinds of token, each with its links.
    func kinds() throws -> [Kind] {
        let functions = sources.cards.flatMap { Self.call($0) }
        var out: [Kind] = []
        for entry in Self.kindTable {
            let qualified = Set(entry.types.map { ContextNames.namespace + "." + $0 })
            var ui: [String] = []
            if let statics = entry.statics {
                ui += try roots(statics).map { try item(Symbol(container: statics, name: $0, parameters: nil)) }
            }
            // The adapters that take the kind's values or extend its type, and a component's modifier whose value is
            // one, `.category(_:)`, `.textRole(_:)`; not a call that only takes one among others, `Icon(_:)`.
            let adapters = sources.adapters.map(Self.symbol).filter { symbol in
                qualified.contains(symbol.container)
                    || (symbol.parameters ?? []).contains { parameter in
                        Self.namespaceTypes(in: parameter.type).contains { entry.types.contains($0) }
                    }
            }
            let modifiers = functions.filter { symbol in
                symbol.name != "init" && symbol.parameters?.count == 1
                    && qualified.contains(symbol.parameters?.first?.type ?? "")
            }
            for symbol in adapters + modifiers {
                let item = try item(symbol)
                if !ui.contains(item) { ui.append(item) }
            }
            if entry.types.contains(String(AppleIcons.iconType.split(separator: ".").last!)) {
                ui.append(
                    try item(Symbol(container: AppleIcons.iconType, name: AppleIcons.systemNameMember, parameters: nil))
                )
            }
            out.append(Kind(title: entry.title, accessors: ui, types: entry.types.map(Self.tokenType)))
        }
        return out
    }

    /// The members at the top of a kind's tree, as WestronUI declares them on the SwiftUI type: `space100`, `radius`.
    func roots(_ statics: String) throws -> [String] {
        let tree: MemberTree
        switch statics {
        case "CGFloat": tree = sources.tokens.dimensionTree
        case "Double": tree = sources.tokens.numberTree
        case "Animation": tree = sources.tokens.transitionTree
        default:
            throw DocCCatalogs.Failure(description: "DocCSymbols: no token tree for the statics of `\(statics)`")
        }
        return tree.roots.map { $0.name.replacingOccurrences(of: "`", with: "") }
    }
}
