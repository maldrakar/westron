import Foundation

/// The DocC catalogs of the three public modules (#36, decisions/0021, point 2.3), one inside each target's folder,
/// `platforms/apple/Sources/<Module>/<Module>.docc/`, so that a product's Xcode, which builds the documentation of its
/// dependencies from the revision it pins, shows them, and `tools/apple/check.sh docs` builds them with
/// `--warnings-as-errors`. The generator owns the three folders wholly: a file in one that it did not write is stale.
///
/// - `WestronUI.md`, the landing page: the module's abstract, the token accessors by kind linked in its prose, the
///   icons last, and its Topics, a group of "Essentials" with the article on adding the package, then one group per
///   component in the contracts' order, each with the component's article and the types of its call, then the token
///   types by kind;
/// - `Components/<Name>-Component.md` in WestronUI, one article per contract: its summary, a link to its page on
///   westron's site, the symbols of its call, linked, each with whose member it is, then its options, states,
///   accessibility and the Apple rows of its platforms block, from the model of the agent context's card and details
///   file (`ComponentCard`), so the two never say different things, its prose escaped where Markdown would read it;
///   and its Topics, the types of its call.
///   A file named `<Name>.md` would collide with the view of an own component (`Icon`, `ListRow`), which DocC refuses
///   (decisions/0021, note of 2026-12-06). The members of the system's types (`View.buttonStyle`, `CGFloat.space100`)
///   are linked and never curated: curated everywhere, they would leave the pages of the types and modules they
///   extend empty, which DocC drops while every member's breadcrumb still points there;
/// - `GettingStarted.md` in WestronUI: `platforms/apple/README.md`'s section "Adding the package", copied by heading;
/// - `WestronContract.md`: a group per contract with its option enums; `WestronTokens.md`: a group per kind of token.
///
/// No design-language chapter, pattern or picture: they are the site's (decisions/0021, point 2.3). Every symbol link
/// comes from the API the parity lint holds WestronUI to (`APIParity.expected`, from the contracts), from the reviewed
/// adapters of `TokenAdapters.swift` (`APIParity.adapters`, read with Swift's parser as the lint reads them), from the
/// token model the accessors are generated from (`AppleTokenModel`), and from the types `WestronTokens` declares. The
/// one thing typed here is the table of the system's modules that extended types live in (`systemModules`), which only
/// DocC's build can hold: the generator runs on Linux and reads no symbol graph.
public struct DocCCatalogs: Generator {
    public let name = "docc-catalogs"
    public let contractsDirectory: String
    public let schemaFile: String
    public let resolverFile: String
    public let iconsFile: String
    /// `platforms/apple/README.md`, whose section "Adding the package" the getting-started article copies.
    public let readmeFile: String
    /// `platforms/apple/Sources`: the adapters are read from WestronUI's folder, the token types from WestronTokens'.
    public let sourcesDirectory: String

    public init(
        contractsDirectory: String = ContractCheck.defaultDirectory, schemaFile: String = ContractSchema.defaultFile,
        resolverFile: String = TokenCheck.defaultResolver, iconsFile: String = IconRegistry.defaultFile,
        readmeFile: String = DocCCatalogs.readmeFile, sourcesDirectory: String = DocCCatalogs.sourcesRoot
    ) {
        self.contractsDirectory = contractsDirectory
        self.schemaFile = schemaFile
        self.resolverFile = resolverFile
        self.iconsFile = iconsFile
        self.readmeFile = readmeFile
        self.sourcesDirectory = sourcesDirectory
    }

    /// The modules a product imports, each with a catalog.
    public static let modules = ["WestronUI", "WestronContract", "WestronTokens"]
    public static let sourcesRoot = "platforms/apple/Sources"
    public static let readmeFile = "platforms/apple/README.md"
    /// The README's section the getting-started article copies (decisions/0021, point 1.4).
    public static let gettingStartedSection = "## Adding the package"
    public static let gettingStartedName = "GettingStarted"
    /// westron's site (decisions/0021, point 3.3; its address is the owner's open question 2): the project site. A
    /// component's page is `components/<id>.html` under it.
    public static let siteURL = "https://maldrakar.github.io/westron/"

    /// `platforms/apple/Sources/WestronUI/WestronUI.docc`.
    public static func catalogDirectory(_ module: String) -> String { "\(sourcesRoot)/\(module)/\(module).docc" }

    /// The name of a component's article, `Button-Component`: its file's name without `.md`, and its `<doc:>` link.
    public static func articleName(_ component: String) -> String { component + "-Component" }

    /// A component's page on the site, `…/components/list-row.html`.
    public static func sitePage(_ id: String) -> String { siteURL + "components/\(id).html" }

    public var ownedDirectories: [String] { Self.modules.map(Self.catalogDirectory) }

    public struct Failure: Error, CustomStringConvertible {
        public let description: String
    }

    /// The inputs, read.
    struct Sources {
        var cards: [ComponentCard]
        var tokens: AppleTokenModel
        /// `TokenAdapters.swift`'s public declarations that are reviewed adapters (`APIParity.adapters`), in order.
        var adapters: [SwiftDeclarations.Declaration]
        /// The public types WestronTokens declares in its namespace, `Color`, `Icon`, sorted.
        var tokenTypes: [String]
        var readme: String
        /// The repository paths the files name as their sources.
        var contractsSource = ContractCheck.defaultDirectory
        var resolverSource = TokenCheck.defaultResolver
        var adaptersSource = APIParity.defaultSources + "/" + APIParity.adaptersFile
        var tokenTypesSource = sourcesRoot + "/WestronTokens"
        var readmeSource = DocCCatalogs.readmeFile
        /// The modules of the system's types (`DocCSymbols.systemModules`).
        var systemModules = DocCSymbols.systemModules
    }

    public func run() throws -> [GeneratedFile] {
        // The contracts pass `spec check` first, as for the agent context: no article from a rejected one.
        let checked = try AppleComponents.checkedContracts(
            directory: contractsDirectory, schemaFile: schemaFile, resolverFile: resolverFile)
        // A contract's path as the repository names it, however the directory was given: the files name it.
        let contracts = try checked.contracts.map { entry in
            (
                text: try String(contentsOfFile: entry.source, encoding: .utf8),
                source: ContractCheck.defaultDirectory + entry.source.dropFirst(contractsDirectory.count)
            )
        }
        let model = try AppleTokenModel(Resolution(resolverFile: resolverFile))
        let cards = try AgentContext.cards(
            AgentContext.Sources(
                contracts: contracts, icons: try IconRegistry.load(file: iconsFile), conventions: "", chapters: [],
                readme: nil),
            textRoles: model.textRoles.map { AppleTokensSwift.reference($0.members) },
            categories: model.categories?.categories.map(\.caseName) ?? [])
        let adaptersFile = sourcesDirectory + "/WestronUI/" + APIParity.adaptersFile
        let adapters = SwiftDeclarations(files: [
            (adaptersFile, try String(contentsOfFile: adaptersFile, encoding: .utf8))
        ]).declarations
        let tokenDirectory = sourcesDirectory + "/WestronTokens"
        let tokenFiles = try FileManager.default.subpathsOfDirectory(atPath: tokenDirectory)
            .filter { $0.hasSuffix(".swift") }.sorted()
            .map { (tokenDirectory + "/" + $0, try String(contentsOfFile: tokenDirectory + "/" + $0, encoding: .utf8)) }
        return try Self.files(
            Sources(
                cards: cards, tokens: model, adapters: Self.reviewedAdapters(adapters),
                tokenTypes: Self.tokenTypes(SwiftDeclarations(files: tokenFiles).declarations),
                readme: try String(contentsOfFile: readmeFile, encoding: .utf8)))
    }

    /// The public declarations of `TokenAdapters.swift` that the parity lint takes as reviewed adapters.
    static func reviewedAdapters(_ declarations: [SwiftDeclarations.Declaration]) -> [SwiftDeclarations.Declaration] {
        declarations.filter { declaration in
            declaration.access.isPublic && [.func, .initializer, .var].contains(declaration.kind)
                && APIParity.adapters[declaration.container]?.contains(declaration.name) == true
        }
    }

    /// The public types declared directly in WestronTokens' namespace, sorted and each once.
    static func tokenTypes(_ declarations: [SwiftDeclarations.Declaration]) -> [String] {
        Array(
            Set(
                declarations.filter {
                    $0.kind.isType && $0.container == ContextNames.namespace && $0.access.isPublic
                }.map(\.name))
        ).sorted()
    }

    /// The catalogs' files from read sources, in a fixed order.
    static func files(_ sources: Sources) throws -> [GeneratedFile] {
        let symbols = try DocCSymbols(sources)
        let ui = catalogDirectory("WestronUI")
        var files: [GeneratedFile] = []
        files.append(GeneratedFile(path: ui + "/WestronUI.md", contents: try uiLanding(sources, symbols: symbols)))
        for card in sources.cards {
            files.append(
                GeneratedFile(
                    path: ui + "/Components/\(articleName(card.component)).md",
                    contents: try article(card, symbols: symbols)))
        }
        files.append(
            GeneratedFile(
                path: ui + "/\(gettingStartedName).md",
                contents: try gettingStarted(sources.readme, source: sources.readmeSource)))
        files.append(
            GeneratedFile(
                path: catalogDirectory("WestronContract") + "/WestronContract.md",
                contents: contractLanding(sources, symbols: symbols)))
        files.append(
            GeneratedFile(
                path: catalogDirectory("WestronTokens") + "/WestronTokens.md",
                contents: try tokensLanding(sources, symbols: symbols)))
        return files
    }

    // MARK: - Markdown

    /// The comment that says a file is generated, from what and by which command. DocC wants a page's title first, so
    /// it stands after the title, where it is invisible and leaves the abstract the paragraph after it.
    static func header(_ sources: [String]) -> [String] {
        ContextMarkdown.wrap(
            "<!-- Generated from \(ContextMarkdown.list(sources)) by `tools/westron generate`. Do not edit: change the "
                + "source and generate again (decisions/0021). -->")
    }

    /// A page: its title, the generated notice, its abstract and the rest.
    static func page(title: String, sources: [String], abstract: [String], body: [String]) -> String {
        let out = ["# \(title)", ""] + header(sources) + [""] + docC(abstract + body)
        return out.joined(separator: "\n") + "\n"
    }

    static func page(title: String, sources: [String], abstract: String, body: [String]) -> String {
        page(title: title, sources: sources, abstract: ContextMarkdown.wrap(abstract), body: body)
    }

    /// A line of the contract's prose with what Markdown would read as markup escaped: a backslash, `_`, a lone `*`,
    /// a `<` that starts no autolink, `Binding<Bool>`, a `"`, which DocC would curl, `Text("Search")`, and each dot of
    /// a run, which it would make an ellipsis, `...xxxLarge`. The
    /// contracts write Swift's spellings in their prose, not in code spans, and the agent context keeps them so. Code
    /// spans and a link's target stay as they are, and so do the generator's own `**` and a list item's or a heading's
    /// marker, which no escape reaches: the contracts write no emphasis, and `ComponentCard` writes only `**`.
    static func escapingMarkup(_ line: String) -> String {
        let characters = Array(line)
        var out = ""
        var index = 0
        while index < characters.count {
            let character = characters[index]
            switch character {
            case "`":
                var run = 0
                while index + run < characters.count, characters[index + run] == "`" { run += 1 }
                var close = index + run
                var found: Int?
                while close < characters.count {
                    guard characters[close] == "`" else {
                        close += 1
                        continue
                    }
                    var length = 0
                    while close + length < characters.count, characters[close + length] == "`" { length += 1 }
                    if length == run {
                        found = close
                        break
                    }
                    close += length
                }
                let end = (found ?? index) + run
                out += String(characters[index..<end])
                index = end
                continue
            case "]" where index + 1 < characters.count && characters[index + 1] == "(":
                // A link's target, to its closing parenthesis.
                var depth = 0
                var end = index + 1
                while end < characters.count {
                    if characters[end] == "(" { depth += 1 }
                    if characters[end] == ")" {
                        depth -= 1
                        if depth == 0 { break }
                    }
                    end += 1
                }
                end = min(end, characters.count - 1)
                out += String(characters[index...end])
                index = end + 1
                continue
            case "\\", "_", "\"":
                out += "\\" + String(character)
            case "."
            where (index + 1 < characters.count && characters[index + 1] == ".")
                || (index > 0 && characters[index - 1] == "."):
                // A run of dots, which DocC's typography would turn into `…`: `...xxxLarge`, `1...4`.
                out += "\\."
            case "*":
                let double =
                    (index + 1 < characters.count && characters[index + 1] == "*")
                    || (index > 0 && characters[index - 1] == "*")
                out += double ? "*" : "\\*"
            case "<":
                let rest = String(characters[(index + 1)...])
                if rest.hasPrefix("http") || rest.hasPrefix("doc:"),
                    let close = characters[index...].firstIndex(of: ">")
                {
                    // An autolink, to its closing bracket.
                    out += String(characters[index...close])
                    index = close + 1
                    continue
                }
                out += "\\<"
            default:
                out.append(character)
            }
            index += 1
        }
        return out
    }

    /// `escapingMarkup` on every line outside fenced code.
    static func escapingMarkup(lines: [String]) -> [String] {
        var fenced = false
        return lines.map { line in
            if line.drop(while: { $0 == " " }).hasPrefix("```") {
                fenced.toggle()
                return line
            }
            return fenced ? line : escapingMarkup(line)
        }
    }

    /// A Topics section of groups, each a title and its links; an empty group is left out.
    static func topics(_ groups: [(title: String, links: [String])]) -> [String] {
        var out = ["", "## Topics"]
        for group in groups where !group.links.isEmpty {
            out += ["", "### \(group.title)", ""] + group.links.map { "- " + $0 }
        }
        return out
    }

    /// A code span with a backtick inside, `` `` .`default` `` ``, is a symbol link to DocC, which then fails to
    /// resolve it: outside fenced code, such a span loses its inner backticks, `` `.default` ``, which Swift reads the
    /// same after a dot. A line that starts with `@`, which wrapping can give a property wrapper of the prose,
    /// `@ScaledMetric`, is a directive to DocC: its paragraph is wrapped again so that no line starts with one.
    static func docC(_ lines: [String]) -> [String] {
        var fenced = false
        let spans = lines.map { line in
            if line.drop(while: { $0 == " " }).hasPrefix("```") {
                fenced.toggle()
                return line
            }
            guard !fenced else { return line }
            let ns = NSString(string: line)
            var result = ""
            var last = 0
            for match in escapedSpan.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                result += ns.substring(with: NSRange(location: last, length: match.range.location - last))
                result += "`" + ns.substring(with: match.range(at: 2)).replacingOccurrences(of: "`", with: "") + "`"
                last = match.range.location + match.range.length
            }
            return result + ns.substring(from: last)
        }
        // The paragraphs outside fenced code, each wrapped again where a line of it starts with `@`, or where escaping
        // the prose (`escapingMarkup`) made a line longer than the width; not a paragraph that holds a nested list.
        var out: [String] = []
        var paragraph: [String] = []
        fenced = false
        func flush() {
            let item = paragraph.first?.hasPrefix("- ") == true
            let nested = paragraph.dropFirst().contains { $0.trimmingCharacters(in: .whitespaces).hasPrefix("- ") }
            let long = paragraph.contains { $0.count > ContextMarkdown.width && !$0.contains("](") }
            if paragraph.contains(where: { $0.drop { $0 == " " }.hasPrefix("@") }) || (long && !nested) {
                let text = paragraph.map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " ")
                out += wrapAvoidingDirectives(
                    item ? String(text.dropFirst(2)) : text, first: item ? "- " : "", rest: item ? "  " : "")
            } else {
                out += paragraph
            }
            paragraph = []
        }
        for line in spans {
            let fence = line.drop(while: { $0 == " " }).hasPrefix("```")
            if fence { fenced.toggle() }
            if fence || fenced || line.isEmpty || line.hasPrefix("#") || line.hasPrefix("- ") { flush() }
            if fence || fenced || line.isEmpty || line.hasPrefix("#") {
                out.append(line)
            } else {
                paragraph.append(line)
            }
        }
        flush()
        return out
    }

    /// `ContextMarkdown.wrap`, where a word that starts with `@` never starts a line: the word before it goes to the
    /// next line with it. A paragraph that starts with one escapes it.
    static func wrapAvoidingDirectives(_ text: String, first: String, rest: String) -> [String] {
        var lines = ContextMarkdown.wrap(text, first: first, rest: rest)
        var index = 1
        while index < lines.count {
            let previous = lines[index - 1]
            if lines[index].dropFirst(rest.count).hasPrefix("@"), let space = previous.lastIndex(of: " "),
                previous.distance(from: previous.startIndex, to: space) > first.count
            {
                // The previous line's last word goes down, and the rest of the paragraph is wrapped again.
                let moved = String(previous[previous.index(after: space)...])
                lines[index - 1] = String(previous[..<space])
                let remainder = ([moved] + lines[index...].map { String($0.dropFirst(rest.count)) })
                    .joined(separator: " ")
                lines = Array(lines[..<index]) + ContextMarkdown.wrap(remainder, first: rest, rest: rest)
            }
            index += 1
        }
        if lines.first?.dropFirst(first.count).hasPrefix("@") == true {
            lines[0] = first + "\\" + lines[0].dropFirst(first.count)
        }
        return lines
    }

    private static let escapedSpan = try! NSRegularExpression(pattern: #"(`{2,}) (.+?) \1(?!`)"#)

    // MARK: - WestronUI

    static func uiLanding(_ sources: Sources, symbols: DocCSymbols) throws -> String {
        var groups: [(title: String, links: [String])] = [("Essentials", ["<doc:\(gettingStartedName)>"])]
        for card in sources.cards {
            groups.append(
                (card.component, ["<doc:\(articleName(card.component))>"] + symbols.views(card) + symbols.values(card)))
        }
        let kinds = try symbols.kinds()
        var body =
            [""]
            + ContextMarkdown.wrap(
                "`import WestronUI` also gives the option enums of `WestronContract` and the token values of "
                    + "`WestronTokens`, which it re-exports, so a view needs no other import. Under Topics, each "
                    + "component has an article, from its contract, with the symbols of its call; below, the SwiftUI "
                    + "accessors of the tokens by kind, and the icons. Why westron looks and behaves as it does, what "
                    + "each token is for, and the web library are on [westron's site](\(siteURL)).")
        body += ["", "## Token accessors"]
        for kind in kinds where !kind.accessors.isEmpty {
            body += ["", "### \(kind.title) in SwiftUI", ""] + kind.accessors.map { "- " + $0 }
        }
        body += topics(groups + kinds.map { ($0.title, $0.types) })
        return page(
            title: "``WestronUI``",
            sources: [
                sources.contractsSource, sources.resolverSource, sources.adaptersSource, sources.tokenTypesSource,
            ],
            abstract:
                "westron's SwiftUI library: its styles on the system's controls, its own views where the system has "
                + "none, and the SwiftUI accessors of its tokens.",
            body: body)
    }

    /// A component's article.
    static func article(_ card: ComponentCard, symbols: DocCSymbols) throws -> String {
        var pointers = ComponentCard.Pointers(
            tokenPage: { _ in nil }, icons: nil, details: "the rest of this section and the section On Apple")
        pointers.otherComponent = "that component's article"
        var body = [""]
        body += ContextMarkdown.wrap(
            "From westron's contract `\(card.contract.id)`, \(card.contract.status): on Apple, \(card.strategySummary). "
                + "The symbols of its call are linked under In SwiftUI. Its page on westron's site, with the whole "
                + "contract and the component on each platform: [\(card.component)](\(sitePage(card.contract.id))).")
        body += [""]
        // The contracts spell the repository's decisions and a component's own alike, `decisions/NNNN`: the sentence
        // names both places and says of no reference which one it is, as the agent context's details file does.
        body += ContextMarkdown.wrap(
            "What the text below cites is in westron's repository: a reference such as `decisions/0001` or `#120` "
                + "points to the component's own decisions, in `spec/components/\(card.contract.id)/decisions/`, to "
                + "westron's decisions, in `decisions/`, or to an issue; `spec/conventions.md` maps the contracts to "
                + "each platform's API; a chapter is one of the design language's, `design-language/`; and a dotted "
                + "name such as `container.padding` is a binding of the contract to a token.")
        body += ["", "## In SwiftUI", ""] + (try symbols.call(card)).map { "- " + $0 }
        body += card.optionsSection(pointers)
        body += card.statesSection()
        var accessibility = card.accessibilitySection(pointers)
        if !card.accessibilityProse.isEmpty {
            if accessibility.isEmpty { accessibility = ["", "## Accessibility"] }
            for paragraph in card.accessibilityProse { accessibility += [""] + ContextMarkdown.wrap(paragraph) }
        }
        body += accessibility
        body += card.appleSection()
        let output = catalogDirectory("WestronUI") + "/Components/\(articleName(card.component)).md"
        // A link of the contract's prose to a file of westron's repository is not in the archive: its text stays.
        body = escapingMarkup(
            lines: ContextMarkdown.rewritingLinksOutsideCode(
                body.joined(separator: "\n"), from: card.source, to: output, map: [:]
            ).components(separatedBy: "\n"))
        body += topics([("Its types", symbols.views(card) + symbols.values(card))])
        return page(
            title: card.component, sources: [card.source],
            abstract: escapingMarkup(lines: ContextMarkdown.wrap(card.usable(card.summary))), body: body)
    }

    /// The getting-started article: the README's section, copied by its heading.
    /// - Throws: `Failure` when the README has no such heading.
    static func gettingStarted(_ readme: String, source: String) throws -> String {
        guard let section = section(gettingStartedSection, of: readme) else {
            throw Failure(
                description: "\(source): no section \"\(gettingStartedSection)\", which the DocC catalogs copy into "
                    + "WestronUI's \(gettingStartedName).md (DocCCatalogs, decisions/0021, point 1.4): rename it back, "
                    + "or change DocCCatalogs.gettingStartedSection with it")
        }
        let output = catalogDirectory("WestronUI") + "/\(gettingStartedName).md"
        let text = ContextMarkdown.rewritingLinksOutsideCode(section, from: source, to: output, map: [:])
        return page(
            title: String(gettingStartedSection.drop { $0 == "#" }.dropFirst()), sources: [source],
            abstract:
                "How a product adds westron's Swift package, and which of its three libraries each part of the "
                + "product imports.",
            body: [""] + text.components(separatedBy: "\n"))
    }

    /// A Markdown file's section under a heading line, `## Adding the package`, without the heading: it ends at the
    /// next heading of level one or two outside fenced code, and has no blank lines at either end. Nil when the file
    /// has no such line. westron's site copies its getting-started pages the same way (decisions/0021, point 3.3).
    static func section(_ heading: String, of text: String) -> String? {
        let lines = text.components(separatedBy: "\n")
        guard let start = lines.firstIndex(of: heading) else { return nil }
        var end = lines.count
        var fenced = false
        for index in (start + 1)..<lines.count {
            if lines[index].drop(while: { $0 == " " }).hasPrefix("```") { fenced.toggle() }
            if !fenced, lines[index].hasPrefix("# ") || lines[index].hasPrefix("## ") {
                end = index
                break
            }
        }
        var section = Array(lines[(start + 1)..<end])
        while section.first?.isEmpty == true { section.removeFirst() }
        while section.last?.isEmpty == true { section.removeLast() }
        return section.joined(separator: "\n")
    }

    // MARK: - WestronContract and WestronTokens

    static func contractLanding(_ sources: Sources, symbols: DocCSymbols) -> String {
        let groups = sources.cards.map { card in (card.component, symbols.enums(card)) }
        let body =
            [""]
            + ContextMarkdown.wrap(
                "It imports nothing, not even Foundation, so it builds wherever a product's shared code does, for "
                    + "WebAssembly and Linux too. `WestronUI` re-exports it, so a view sees the same types; each "
                    + "component's article, with what its options mean, is in WestronUI's documentation.")
            + topics(groups)
        return page(
            title: "``WestronContract``", sources: [sources.contractsSource],
            abstract:
                "The option enums of westron's component contracts, for a product's shared code: its models keep "
                + "these values, never a size, a color or a font.",
            body: body)
    }

    static func tokensLanding(_ sources: Sources, symbols: DocCSymbols) throws -> String {
        let body =
            [""]
            + ContextMarkdown.wrap(
                "It imports nothing, not even Foundation, so it builds wherever a product's shared code does, for "
                    + "WebAssembly and Linux too. `WestronUI` re-exports it and adds the SwiftUI side: the colors and "
                    + "text roles as SwiftUI takes them, the lengths, numbers and motions as `CGFloat`, `Double` and "
                    + "`Animation` statics.")
            + topics(try symbols.kinds().map { ($0.title, $0.types) })
        return page(
            title: "``WestronTokens``", sources: [sources.resolverSource, sources.tokenTypesSource],
            abstract:
                "westron's token values and icon names as plain Swift, with no imports, for a product's shared code "
                + "and its WebAssembly build.",
            body: body)
    }
}
