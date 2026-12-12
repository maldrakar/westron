import Foundation

/// The semantic tokens as the web generator writes them: CSS custom properties, each with its value as CSS, in the
/// blocks of `tokens.css`, with the checks that what is written is what every web input resolves to.
struct WebTokenModel: Equatable {
    /// A custom property and its value.
    struct Declaration: Equatable {
        let name: String
        let value: String
    }

    /// The modifier whose contexts are the themes, in the order of the `data-theme` values.
    static let themeModifier = "theme"
    static let themes = ["light", "dark", "light-hc", "dark-hc"]
    /// The modifier resolved at build time, and the context the web takes when it has one. Until then a page takes
    /// the context of a fine pointer, macOS's, and under `@media (pointer: coarse)` the values that differ in the
    /// context of a finger, iOS's: the control sizes and the smallest target (decisions/0010, chapter 06).
    static let platformModifier = "platform"
    static let platform = "web"
    static let finePointer = "macos"
    static let coarsePointer = "ios"
    /// The set whose tokens are primitives, and the directory of primitive token files relative to the resolver, which
    /// the generator leaves out as the Apple one does (decisions/0010, 0012).
    static let primitiveSet = "primitive"
    static let primitiveDirectory = "primitive/"
    /// The prefix of every custom property.
    static let prefix = "--westron-"

    /// The resolver file, as given: the generated file names it.
    var resolver: String
    /// Every semantic token, in token order, with its standard-contrast value: in `:root`.
    var root: [Declaration] = []
    /// The colors and shadows high contrast changes, with their standard values: re-declared by `data-theme="light"`
    /// and `"dark"`, over a high-contrast ancestor or `prefers-contrast: more`.
    var standard: [Declaration] = []
    /// The same properties with their high-contrast values: in `prefers-contrast: more` and `data-theme="light-hc"`
    /// and `"dark-hc"`.
    var highContrast: [Declaration] = []
    /// What differs for a coarse pointer, with the coarse pointer's values: in `@media (pointer: coarse)` and
    /// `data-pointer="coarse"`.
    var coarse: [Declaration] = []
    /// The same properties with a fine pointer's values, from `:root`: declared again by `data-pointer="fine"`, over a
    /// coarse pointer or a `data-pointer="coarse"` around it.
    var fine: [Declaration] {
        let names = Set(coarse.map(\.name))
        return root.filter { names.contains($0.name) }
    }
    /// By theme, in the order of `themes`: every color and shadow that differs between themes, with that theme's value
    /// alone, for a browser without `light-dark()`.
    var fallback: [[Declaration]] = themes.map { _ in [] }

    /// A problem with one token.
    struct Problem: Error {
        let description: String

        init(path: TokenPath, _ message: String) {
            description = "\(path): \(message)"
        }
    }

    /// Reads the semantic tokens of a resolution for the web.
    /// - Throws: `WebTokens.Failure` with every problem: a resolver without the four themes, a token that differs by
    ///   pointer in more than a value that keeps to every theme, a `platform` modifier without the contexts the web
    ///   takes, a value that differs by density, a token other than a color or a shadow that differs by theme, a
    ///   shadow whose layers differ by theme in more than color, a value CSS has no form for here, a name that is not
    ///   a CSS identifier or that two tokens share.
    init(_ resolution: Resolution) throws {
        resolver = resolution.document.source
        guard let theme = resolution.modifiers.first(where: { $0.name == Self.themeModifier }),
            Set(theme.contextNames) == Set(Self.themes), theme.contexts.count == Self.themes.count
        else {
            throw WebTokens.Failure([
                "the resolver needs a `\(Self.themeModifier)` modifier with the contexts "
                    + Self.themes.joined(separator: ", ") + " (decisions/0010)"
            ])
        }
        // The web's platform context; until the `platform` modifier has one, a fine pointer's and a coarse one's.
        let platform = resolution.modifiers.first { $0.name == Self.platformModifier }
        let platformContexts: [String?]
        if let platform {
            if platform.contextNames.contains(Self.platform) {
                platformContexts = [Self.platform]
            } else if platform.contextNames.contains(Self.finePointer)
                && platform.contextNames.contains(Self.coarsePointer)
            {
                platformContexts = [Self.finePointer, Self.coarsePointer]
            } else {
                throw WebTokens.Failure([
                    "the `\(Self.platformModifier)` modifier needs a context \(Self.platform), or \(Self.finePointer) "
                        + "for a fine pointer and \(Self.coarsePointer) for a coarse one"
                ])
            }
        } else {
            platformContexts = [nil]
        }

        let primitives = Set(
            resolution.document.steps.flatMap { step -> [String] in
                guard case .set(let name, let sources) = step, name == Self.primitiveSet else { return [] }
                return sources.map { $0.name(resolver: resolution.document.source) }
            })
        let directory =
            resolution.document.source.lastIndex(of: "/").map { String(resolution.document.source[...$0]) } ?? ""
        func semantic(_ input: [String: String]) throws -> [ResolvedToken] {
            try resolution.resolve(input).tokens.filter {
                !primitives.contains($0.source) && !$0.source.hasPrefix(directory + Self.primitiveDirectory)
            }
        }
        func baseInput(_ theme: String, _ platformContext: String?) -> [String: String] {
            var input = [Self.themeModifier: theme]
            if let platformContext { input[Self.platformModifier] = platformContext }
            return input
        }

        var problems: [String] = []
        var reported: Set<TokenPath> = []
        // By platform context, then by theme.
        let resolved = try platformContexts.map { context in
            try Self.themes.map { try semantic(baseInput($0, context)) }
        }
        // Every other density must resolve to the same tokens as the default one.
        for input in resolution.inputs where platformContexts.contains(input[Self.platformModifier]) {
            let themeIndex = Self.themes.firstIndex(of: input[Self.themeModifier]!)!
            let context = input[Self.platformModifier]
            let reference = try resolution.document.complete(baseInput(Self.themes[themeIndex], context))
            guard input != reference else { continue }
            let base = resolved[platformContexts.firstIndex(of: context)!][themeIndex]
            for path in Self.differences(base, try semantic(input)) where reported.insert(path).inserted {
                problems.append(
                    "\(path): differs between \(resolution.describe(reference)) and \(resolution.describe(input)); "
                        + "values that differ by density are not generated for the web yet (they would go under "
                        + "[data-density])")
            }
        }
        // What differs between a fine pointer and a coarse one, in token order.
        var pointerPaths: [TokenPath] = []
        var coarseByTheme: [[TokenPath: ResolvedToken]] = []
        if platformContexts.count == 2 {
            coarseByTheme = resolved[1].map { tokens in Dictionary(tokens.map { ($0.path, $0) }) { first, _ in first } }
            let fine = Set(resolved[0].flatMap { $0.map(\.path) })
            for themeIndex in Self.themes.indices {
                for path in Self.differences(resolved[0][themeIndex], resolved[1][themeIndex])
                where !pointerPaths.contains(path) {
                    pointerPaths.append(path)
                    let missing = fine.contains(path) ? platformContexts[1]! : platformContexts[0]!
                    if coarseByTheme[themeIndex][path] == nil || !fine.contains(path), reported.insert(path).inserted {
                        problems.append(
                            "\(path): not in platform \(missing); a fine pointer and a coarse one have the same tokens")
                    }
                }
            }
        }
        let byThemeList = resolved[0]
        let byTheme = byThemeList.map { tokens in Dictionary(tokens.map { ($0.path, $0) }) { first, _ in first } }
        let light = byThemeList[0]
        for (index, tokens) in byThemeList.enumerated().dropFirst() {
            let paths = Set(light.map(\.path))
            for token in tokens where !paths.contains(token.path) && reported.insert(token.path).inserted {
                problems.append("\(token.path): only in theme \(Self.themes[index]); every theme has the same tokens")
            }
        }
        guard problems.isEmpty else { throw WebTokens.Failure(problems) }

        for token in light where !reported.contains(token.path) {
            do {
                let tokens = try Self.themes.indices.map { index -> ResolvedToken in
                    guard let other = byTheme[index][token.path], other.type == token.type else {
                        throw Problem(
                            path: token.path, "is not a \(token.type.rawValue) in theme \(Self.themes[index])")
                    }
                    return other
                }
                let name = try Self.propertyName(token.path)
                switch token.type {
                case .color, .shadow:
                    let values = try tokens.enumerated().map { try WebTokensCSS.themeValue($1, theme: Self.themes[$0]) }
                    if pointerPaths.contains(token.path) {
                        throw Problem(
                            path: token.path,
                            "differs between platform \(Self.finePointer) and platform \(Self.coarsePointer); on the "
                                + "web only a value that keeps to every theme switches with the pointer")
                    }
                    let alone = try values.map { try WebTokensCSS.lightDark($0, $0, path: token.path) }
                    if Set(alone).count > 1 {
                        for index in alone.indices {
                            fallback[index].append(Declaration(name: name, value: alone[index]))
                        }
                    }
                    let standardValue = try WebTokensCSS.lightDark(values[0], values[1], path: token.path)
                    let highContrastValue = try WebTokensCSS.lightDark(values[2], values[3], path: token.path)
                    root.append(Declaration(name: name, value: standardValue))
                    if highContrastValue != standardValue {
                        standard.append(Declaration(name: name, value: standardValue))
                        highContrast.append(Declaration(name: name, value: highContrastValue))
                    }
                default:
                    for (index, other) in tokens.enumerated().dropFirst() where other.value != token.value {
                        throw Problem(
                            path: token.path,
                            "differs between theme \(Self.themes[0]) and theme \(Self.themes[index]); on the web only "
                                + "colors and shadows switch with the theme")
                    }
                    root += try WebTokensCSS.declarations(token, name: name)
                    guard pointerPaths.contains(token.path) else { break }
                    let coarseTokens = Self.themes.indices.compactMap { coarseByTheme[$0][token.path] }
                    guard coarseTokens.count == Self.themes.count else {
                        throw Problem(path: token.path, "is not in every theme of platform \(Self.coarsePointer)")
                    }
                    for (index, other) in coarseTokens.enumerated().dropFirst()
                    where other.value != coarseTokens[0].value || other.type != coarseTokens[0].type {
                        throw Problem(
                            path: token.path,
                            "differs between theme \(Self.themes[0]) and theme \(Self.themes[index]) in platform "
                                + "\(Self.coarsePointer); on the web only colors and shadows switch with the theme")
                    }
                    coarse += try WebTokensCSS.declarations(coarseTokens[0], name: name)
                }
            } catch let problem as Problem {
                problems.append(problem.description)
            }
        }
        var seen: Set<String> = []
        for declaration in root where !seen.insert(declaration.name).inserted {
            problems.append("two tokens have the custom property \(declaration.name); rename one")
        }
        guard problems.isEmpty else { throw WebTokens.Failure(problems) }
    }

    /// `--westron-color-text-secondary` for `color.text.secondary`.
    /// - Throws: `Problem` for a name that is not plain letters, digits, `-` and `_`.
    static func propertyName(_ path: TokenPath) throws -> String {
        for name in path.names {
            guard !name.isEmpty,
                name.unicodeScalars.allSatisfy({
                    $0.isASCII && (CharacterSet.alphanumerics.contains($0) || $0 == "-" || $0 == "_")
                })
            else {
                throw Problem(
                    path: path, "the name \(name) is not a plain CSS identifier: use letters, digits, - and _")
            }
        }
        return prefix + path.names.joined(separator: "-")
    }

    /// The paths whose tokens differ, in type or value, between two resolutions, in order.
    static func differences(_ first: [ResolvedToken], _ second: [ResolvedToken]) -> [TokenPath] {
        let other = Dictionary(second.map { ($0.path, $0) }) { first, _ in first }
        let paths = Set(first.map(\.path))
        return first.compactMap { token -> TokenPath? in
            guard let match = other[token.path], match.type == token.type, match.value == token.value else {
                return token.path
            }
            return nil
        } + second.map(\.path).filter { !paths.contains($0) }
    }
}
