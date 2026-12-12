import Foundation

/// `tools/westron prototype check` and `describe` (#273, decisions/0020, point 5.3): a prototype, a page built on
/// westron's web library, held to the handoff format of `spec/prototypes/README.md`, and the brief a platform agent
/// reads from it (`PrototypeBrief`).
///
/// What is checked, every problem of every file:
/// - the page is in the subset of HTML the reader takes (`PrototypeHTML`), has a `<title>`, links westron's
///   stylesheet `westron.css`, and no other stylesheet or script file but `westron.js`;
/// - every `westron-<id>` class is a contract's id whose component westron's stylesheet draws on the web; every
///   `westron-<id>__<part>` is a slot of that contract or a part the stylesheet draws, inside its component;
/// - on a component, every `data-<option>` is an option of its contract with a value the contract allows, a required
///   option is written, no constraint the contract makes an error is broken (one it advises against is a warning),
///   every forced state of `data-westron-state` is a state of the contract, `data-glyph` and every icons option a
///   name of the icon registry, and a component whose contract requires a label has words or an `aria-label`;
/// - the annotations: each `data-westron-*` attribute is one of the format's, with a value it allows; every
///   component, gap, pattern and system part is inside a screen; a screen drawn again in another theme draws the
///   same, for the same pointer; `data-theme` is a theme and `data-pointer` a pointer, set on a screen's root or
///   around it; a stand-in that says "Not a westron component yet" carries `data-westron-gap`, and a gap says it;
/// - its own CSS (`PrototypeCSS`): every `var(--westron-…)` is a token westron declares, no raw color, length, time,
///   curve or text value outside a marked exception, no token redefined, no font of its own, a text role's five
///   parts together, and nothing but placement set on a westron component.
public enum PrototypeCheck {
    /// The worked examples, relative to the repository root.
    public static let examplesDirectory = "spec/prototypes/examples"
    public static let fileSuffix = ".html"
    /// The brief committed beside a prototype: `<name>.brief.md`.
    public static let briefSuffix = ".brief.md"

    /// The words a stand-in for a missing component shows (the Design System's README, "Not on the web yet").
    public static let gapWords = "Not a westron component yet"
    /// The annotations of decisions/0020, point 5.3, and the two the library itself reads.
    static let annotations: Set<String> = [
        "data-westron-screen", "data-westron-screen-state", "data-westron-to", "data-westron-system",
        "data-westron-pattern", "data-westron-product", "data-westron-gap", "data-westron-notes",
        "data-westron-state", "data-westron-toggle",
    ]
    static let screenStates = ["empty", "loading", "error"]
    static let systemParts = [
        "navigation-bar", "toolbar", "tab-bar", "sidebar", "sheet", "popover", "alert", "menu", "context-menu",
        "search", "swipe-actions",
    ]
    static let themes = WebTokenModel.themes
    /// The values of `data-pointer`: the sizes of a fine pointer or of a finger, whatever the device's pointer.
    static let pointers = WebTokensCSS.pointers
    /// The states `data-westron-state` forces, as the stylesheet matches them.
    static let forcedStates = ["hover", "pressed", "focus"]

    public struct Problem: Equatable, Sendable, CustomStringConvertible {
        public let source: String
        public let line: Int?
        public let message: String

        /// `spec/prototypes/examples/lists-empty.html:12: message`.
        public var description: String { "\(source)\(line.map { ":\($0)" } ?? ""): \(message)" }
    }

    public struct Report: Sendable {
        public let problems: [Problem]
        public let warnings: [Problem]
        /// The brief, when the prototype has no problem.
        public let brief: String?
    }

    /// What a prototype is held to: westron's contracts and their cards, what the web library draws, the icon
    /// registry, the tokens and the patterns.
    struct References {
        /// By contract id.
        let cards: [String: ComponentCard]
        /// The contract ids whose component `westron.css` draws.
        var web: Set<String>
        /// `button__label`: the parts `westron.css` draws.
        let webParts: Set<String>
        /// The custom properties `westron.css` reads but does not take from the tokens, `--_button-fill`: a page that
        /// sets one, on any element, redraws the components under it, since custom properties inherit.
        let libraryProperties: Set<String>
        let icons: Set<String>
        /// The names with a web glyph; the others draw the registry's default on the web today.
        let webGlyphs: Set<String>
        let fallbackIcon: String
        /// By custom property, `--westron-space-within-group`, its token's path and Swift member; a text role's and a
        /// motion's parts by their own properties.
        let tokens: [String: (path: String, swift: String?)]
        /// By pattern id, whether it is approved.
        let patterns: [String: Bool]
        /// The list colors, `data-category`'s values, in token order: the name in the tokens (`color.category.<name>`)
        /// and the case of `Westron.Category`.
        var categories: [(name: String, caseName: String)] = []
        /// The custom properties `westron.css` reads under westron's prefix and declares nowhere, a component's
        /// parameters that a page sets on the component, `--westron-list-row-level`.
        var parameters: Set<String> = []
        /// By contract id, the data attributes `westron.css` reads on the component's element, `.westron-list-row[…]`:
        /// its options and states, and those the web adds, `data-list-row-insertion`.
        var webAttributes: [String: Set<String>] = [:]
    }

    /// The prototypes in a directory, `*.html`, sorted.
    public static func files(in directory: String) throws -> [String] {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directory, isDirectory: &isDirectory), isDirectory.boolValue
        else { return [] }
        let prefix = directory.hasSuffix("/") ? directory : directory + "/"
        return try FileManager.default.contentsOfDirectory(atPath: directory).sorted()
            .filter { $0.hasSuffix(fileSuffix) }.map { prefix + $0 }
    }

    /// Checks prototype files against the repository's sources; `source` names each in the output as given.
    public static func run(
        files: [String], contractsDirectory: String = ContractCheck.defaultDirectory,
        schemaFile: String = ContractSchema.defaultFile, resolverFile: String = TokenCheck.defaultResolver,
        iconsFile: String = IconRegistry.defaultFile, glyphDirectory: String = WebIcons.defaultGlyphDirectory,
        patternsDirectory: String = PatternCheck.defaultDirectory,
        webDirectory: String = WebLibrary.defaultWebDirectory
    ) throws -> [(file: String, report: Report)] {
        let references = try Self.references(
            contractsDirectory: contractsDirectory, schemaFile: schemaFile, resolverFile: resolverFile,
            iconsFile: iconsFile, glyphDirectory: glyphDirectory, patternsDirectory: patternsDirectory,
            webDirectory: webDirectory)
        return files.map { file in
            guard let text = try? String(contentsOfFile: file, encoding: .utf8) else {
                return (
                    file,
                    Report(
                        problems: [Problem(source: file, line: nil, message: "cannot be read as UTF-8 text")],
                        warnings: [], brief: nil)
                )
            }
            return (file, check(text, source: file, references: references))
        }
    }

    static func references(
        contractsDirectory: String, schemaFile: String, resolverFile: String, iconsFile: String,
        glyphDirectory: String, patternsDirectory: String, webDirectory: String
    ) throws -> References {
        let checked = try AppleComponents.checkedContracts(
            directory: contractsDirectory, schemaFile: schemaFile, resolverFile: resolverFile)
        let texts = try checked.contracts.map { entry in
            (text: try String(contentsOfFile: entry.source, encoding: .utf8), source: entry.source)
        }
        let glyphs = try WebIcons(registryFile: iconsFile, glyphDirectory: glyphDirectory).load()
        let cards = try AgentContext.cards(
            AgentContext.Sources(contracts: texts, icons: glyphs.registry, conventions: "", chapters: [], readme: nil),
            textRoles: [])

        // What the stylesheet draws: the one a prototype links, generated from these same sources.
        let library = try WebLibrary(
            resolverFile: resolverFile, registryFile: iconsFile, glyphDirectory: glyphDirectory,
            webDirectory: webDirectory
        ).run()
        let css = library.first { $0.path.hasSuffix("/westron.css") }?.contents ?? ""
        let drawn = Set(
            PrototypeCSS.matches(#"\.westron-([a-z0-9]+(?:-[a-z0-9]+)*(?:__[a-z0-9-]+)?)"#, in: css, group: 1))
        let ids = Set(cards.map(\.contract.id))
        let web = ids.filter { drawn.contains($0) }
        let parts = Set(drawn.filter { $0.contains("__") })
        let reads = Set(PrototypeCSS.matches(#"var\(\s*(--[A-Za-z0-9_-]+)"#, in: css, group: 1))
        let read = reads.filter { !$0.hasPrefix("--westron-") }
        let rules = css.replacingOccurrences(of: #"/\*[\s\S]*?\*/"#, with: "", options: .regularExpression)
        let declaredInCSS = Set(PrototypeCSS.matches(#"(--westron-[a-z0-9-]+)\s*:"#, in: rules, group: 1))
        let parameters = reads.filter { $0.hasPrefix("--westron-") && !declaredInCSS.contains($0) }
        var webAttributes: [String: Set<String>] = [:]
        for match in PrototypeCSS.matches(#"\.westron-[a-z0-9]+(?:-[a-z0-9]+)*\[data-[a-z0-9-]+"#, in: rules, group: 0)
        {
            let pieces = match.dropFirst(".westron-".count).split(separator: "[")
            webAttributes[String(pieces[0]), default: []].insert(String(pieces[1]))
        }

        // The tokens: every custom property `tokens.css` declares, by the token it is.
        let tokensCSS = try WebTokens(resolverFile: resolverFile).run().map(\.contents).joined(separator: "\n")
        let declared = Set(PrototypeCSS.matches(#"(--westron-[a-z0-9-]+)\s*:"#, in: tokensCSS, group: 1))
        let model = try AppleTokenModel(Resolution(resolverFile: resolverFile))
        let names = ContextNames(model: model, functions: [])
        var tokens: [String: (path: String, swift: String?)] = [:]
        let resolution = try Resolution(resolverFile: resolverFile)
        let all = try resolution.resolve(
            [
                WebTokenModel.themeModifier: WebTokenModel.themes[0],
                WebTokenModel.platformModifier: WebTokenModel.finePointer,
            ]
        ).tokens
        for token in all {
            guard let property = try? WebTokenModel.propertyName(token.path) else { continue }
            let path = token.path.description
            let suffixes =
                path.hasPrefix(AppleTokenModel.textRoleGroup + ".")
                ? PrototypeCSS.roleParts.map { "-" + $0 }
                : path.hasPrefix("motion.") ? ["-duration", "-delay", "-timing-function"] : [""]
            for suffix in suffixes where declared.contains(property + suffix) {
                tokens[property + suffix] = (path, names.tokens[path])
            }
        }

        var patterns: [String: Bool] = [:]
        for file in try PatternCheck.files(in: patternsDirectory) {
            let read = Pattern.read(try String(contentsOfFile: file, encoding: .utf8), source: file)
            if let pattern = read.pattern { patterns[pattern.id] = pattern.isApproved }
        }
        return References(
            cards: Dictionary(uniqueKeysWithValues: cards.map { ($0.contract.id, $0) }), web: web, webParts: parts,
            libraryProperties: read,
            icons: Set(glyphs.registry.icons.map(\.name)), webGlyphs: Set(glyphs.svgs.keys),
            fallbackIcon: glyphs.registry.fallback, tokens: tokens, patterns: patterns,
            categories: model.categories?.categories.map { ($0.rawValue, $0.caseName) } ?? [],
            parameters: parameters, webAttributes: webAttributes)
    }

    /// Checks one prototype; its brief when it has no problem.
    static func check(_ text: String, source: String, references: References) -> Report {
        var reader = PrototypeReader(source: source, references: references)
        reader.read(text)
        let brief = reader.problems.isEmpty ? PrototypeBrief.text(reader.prototype, source: source) : nil
        return Report(problems: reader.problems, warnings: reader.warnings, brief: brief)
    }
}
