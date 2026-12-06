import Foundation

/// The Design System artifact's `tokens.json` (#272, decisions/0020, point 5.1): westron's semantic tokens for the web,
/// read from the same resolution as `tokens.css`, in the shape the artifact type's page reads, not DTCG.
///
/// - Every family but `type` is a list, `{"tokens": [{"name", "value", "usage"}]}`; `color` and `shadow` take a value
///   per theme, the four themes of the web in their order, light first, so the page's theme ids are westron's
///   `data-theme` values.
/// - A name is the web's custom property without its two dashes, `westron-color-text-secondary`, so the page's own
///   compiled `tokens.css` declares exactly westron's properties with the same values.
/// - The text roles are `type.groups`, one group per role family (`body`, `heading`), their faces `type.fonts`, read
///   from the `@font-face` rules of `src/base.css`.
/// - The page has no motion family, and its `:root` would pin a value that westron switches with the pointer, so the
///   motion tokens and the tokens that differ between a fine pointer and a coarse one stay out: `bundle.css` declares
///   them, and the brand book and the section on motion name them.
/// - A usage note is the token's description, its `dev.westron.usage` and the grounds its contrast is declared on, as
///   recorded: "No recorded use." where none is.
struct DesignSystemTokens {
    /// The page's limits (the artifact type's format, as of 2026-12-06).
    static let namePattern = "^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$"
    static let maximumThemes = 8
    static let maximumColors = 600
    static let maximumFamilies = 12
    static let maximumTokensPerFamily = 60
    static let maximumTypeGroups = 12
    static let maximumStyles = 80
    static let maximumUsage = 1000
    static let noRecordedUse = "No recorded use."
    /// Where a description is cut to the cap: the rest is in westron's token files.
    static let shortened = " (Shortened; westron's token files have the rest.)"

    /// The theme ids and the names the page shows.
    static let themeNames = [
        "light": "Light", "dark": "Dark", "light-hc": "Light, high contrast", "dark-hc": "Dark, high contrast",
    ]
    /// The families whose key in `tokens.json` differs from the first segment of their tokens' paths.
    static let familyKeys = ["space": "spacing"]

    /// The tokens that switch with the pointer, by name, with a fine pointer's value and a coarse one's.
    struct PointerToken: Equatable {
        let name: String
        let fine: String
        let coarse: String
        let usage: String
    }

    /// A motion token: its properties and their values.
    struct MotionToken: Equatable {
        let name: String
        let declarations: [WebTokenModel.Declaration]
        let usage: String
    }

    /// `tokens.json`.
    let json: JSON
    /// Every name `tokens.json` gives a token, in order, type styles included.
    let names: [String]
    /// The colors' names and their values by theme, in the page's form.
    let colors: [(name: String, values: [String])]
    let pointer: [PointerToken]
    let motion: [MotionToken]
    /// Every custom property westron's stylesheet declares for a semantic token, the parts of a text role or a
    /// motion included: the names a README may write.
    let properties: Set<String>

    /// The tokens could not be written in the page's shape.
    struct Failure: Error, CustomStringConvertible {
        let problems: [String]
        var description: String {
            (["tokens.json cannot be generated (\(problems.count) problem\(problems.count == 1 ? "" : "s")):"]
                + problems.map { "  " + $0 }).joined(separator: "\n")
        }
    }

    /// - Parameters:
    ///   - fonts: the faces, read from `src/base.css`.
    ///   - meta: the provenance key, `meta`.
    init(_ resolution: Resolution, fonts: [JSON], meta: JSON) throws {
        let themes = WebTokenModel.themes
        let platform = resolution.document.modifiers.first { $0.name == WebTokenModel.platformModifier }
        let contexts: [String?]
        if let platform, platform.contextNames.contains(WebTokenModel.platform) {
            contexts = [WebTokenModel.platform]
        } else if platform != nil {
            contexts = [WebTokenModel.finePointer, WebTokenModel.coarsePointer]
        } else {
            contexts = [nil]
        }
        func input(_ theme: String, _ context: String?) -> [String: String] {
            var input = [WebTokenModel.themeModifier: theme]
            if let context { input[WebTokenModel.platformModifier] = context }
            return input
        }
        let primitives = Set(
            resolution.document.steps.flatMap { step -> [String] in
                guard case .set(let name, let sources) = step, name == WebTokenModel.primitiveSet else { return [] }
                return sources.map { $0.name(resolver: resolution.document.source) }
            })
        let directory =
            resolution.document.source.lastIndex(of: "/").map { String(resolution.document.source[...$0]) } ?? ""
        func isPrimitive(_ token: ResolvedToken) -> Bool {
            primitives.contains(token.source) || token.source.hasPrefix(directory + WebTokenModel.primitiveDirectory)
        }
        let all = try themes.map { try resolution.resolve(input($0, contexts[0])).tokens }
        let byTheme = all.map { tokens in
            Dictionary(tokens.filter { !isPrimitive($0) }.map { ($0.path, $0) }) { first, _ in first }
        }
        let semantic = all[0].filter { !isPrimitive($0) }
        var coarse: [TokenPath: ResolvedToken] = [:]
        if contexts.count == 2 {
            for token in try resolution.resolve(input(themes[0], contexts[1])).tokens where !isPrimitive(token) {
                coarse[token.path] = token
            }
        }
        // The font families the primitives name, `font.family.heading`, by their list of families.
        let familyKeys: [(key: String, families: [String])] = all[0].compactMap { token in
            guard isPrimitive(token), token.path.names.count == 3, token.path.names[0] == "font",
                token.path.names[1] == "family", case .fontFamily(let families) = token.value
            else { return nil }
            return (token.path.names[2], families)
        }

        var problems: [String] = []
        func name(_ path: TokenPath) throws -> String { String(try WebTokenModel.propertyName(path).dropFirst(2)) }
        func usage(_ token: ResolvedToken) -> String {
            var parts: [String] = []
            if let description = token.description?.trimmingCharacters(in: .whitespacesAndNewlines),
                !description.isEmpty
            {
                parts.append(description)
            }
            if let usage = token.westron.usage {
                parts.append("Use for: \(usage.use.joined(separator: ", ")). Avoid: \(usage.avoid)")
            }
            for contrast in token.westron.contrast {
                let grounds = contrast.on.map { stack in
                    stack.map { path in (try? name(path)).map { "`\($0)`" } ?? path.description }.joined(
                        separator: " over ")
                }
                parts.append(
                    "Its \(Self.kindNames[contrast.kind] ?? contrast.kind.rawValue) contrast is declared on "
                        + ContextMarkdown.list(grounds) + ".")
            }
            guard !parts.isEmpty else { return Self.noRecordedUse }
            let note = parts.joined(separator: " ")
            guard note.count > Self.maximumUsage, let description = parts.first, token.description != nil else {
                return note
            }
            // Over the page's cap: the description's first sentences that fit, then the rest of the note.
            let rest = parts.dropFirst().joined(separator: " ")
            let room = Self.maximumUsage - rest.count - 1 - Self.shortened.count
            var kept = ""
            var remaining = description
            while true {
                let (sentence, after) = ContextMarkdown.firstSentence(remaining)
                let next = kept.isEmpty ? sentence : kept + " " + sentence
                guard next.count <= room, !sentence.isEmpty else { break }
                kept = next
                if after.isEmpty { break }
                remaining = after
            }
            return ([kept + Self.shortened] + (rest.isEmpty ? [] : [rest])).joined(separator: " ")
        }

        var colorEntries: [JSON] = []
        var colors: [(name: String, values: [String])] = []
        var shadows: [JSON] = []
        var families: [(key: String, entries: [JSON])] = []
        var groups: [(name: String, family: String, styles: [JSON])] = []
        var pointer: [PointerToken] = []
        var motion: [MotionToken] = []
        var properties: Set<String> = []
        var names: [String] = []

        for token in semantic {
            do {
                let tokenName = try name(token.path)
                let note = usage(token)
                if note.count > Self.maximumUsage {
                    problems.append(
                        "\(token.path): its usage note is \(note.count) characters, over \(Self.maximumUsage)")
                }
                let perTheme = try themes.indices.map { index -> ResolvedToken in
                    guard let other = byTheme[index][token.path] else {
                        throw WebTokenModel.Problem(path: token.path, "is not in theme \(themes[index])")
                    }
                    return other
                }
                switch token.type {
                case .color, .shadow:
                    properties.insert("--" + tokenName)
                    let values = try perTheme.enumerated().map { index, other in
                        Self.pageValue(try WebTokensCSS.themeValue(other, theme: themes[index]))
                    }
                    let value = JSON.object(zip(themes, values).map { JSON.Member($0, .string($1)) })
                    let entry = JSON.object([
                        .init("name", .string(tokenName)), .init("value", value), .init("usage", .string(note)),
                    ])
                    if token.type == .color {
                        colorEntries.append(entry)
                        colors.append((tokenName, values))
                    } else {
                        shadows.append(entry)
                    }
                    names.append(tokenName)
                case .typography:
                    let declarations = try WebTokensCSS.declarations(token, name: "--" + tokenName)
                    properties.formUnion(declarations.map(\.name))
                    guard case .typography(let typography) = token.value, token.path.names.count >= 2 else { break }
                    let family =
                        familyKeys.first { $0.families == typography.fontFamily }?.key
                        ?? Self.familyKey(typography.fontFamily)
                    let parts = Dictionary(
                        uniqueKeysWithValues: declarations.map {
                            (String($0.name.dropFirst(tokenName.count + 3)), $0.value)
                        })
                    var style: [JSON.Member] = [
                        .init("name", .string(tokenName)),
                        .init("fontSize", .string(parts["font-size"] ?? "")),
                        .init("lineHeight", .number(typography.lineHeight)),
                        .init("fontWeight", .number(typography.fontWeight.value)),
                        .init("letterSpacing", .string(parts["letter-spacing"] ?? "")),
                    ]
                    let groupName = token.path.names[1]
                    if let index = groups.firstIndex(where: { $0.name == groupName }) {
                        if groups[index].family != family { style.insert(.init("family", .string(family)), at: 1) }
                        groups[index].styles.append(.object(style + [.init("usage", .string(note))]))
                    } else {
                        groups.append((groupName, family, [.object(style + [.init("usage", .string(note))])]))
                    }
                    names.append(tokenName)
                case .transition, .duration, .cubicBezier:
                    let declarations = try WebTokensCSS.declarations(token, name: "--" + tokenName)
                    properties.formUnion(declarations.map(\.name))
                    motion.append(MotionToken(name: tokenName, declarations: declarations, usage: note))
                case .dimension, .number:
                    properties.insert("--" + tokenName)
                    let value = try WebTokensCSS.declarations(token, name: tokenName)[0].value
                    if let other = coarse[token.path], other.value != token.value {
                        let coarseValue = try WebTokensCSS.declarations(other, name: tokenName)[0].value
                        pointer.append(PointerToken(name: tokenName, fine: value, coarse: coarseValue, usage: note))
                        break
                    }
                    let first = token.path.names[0]
                    let key = Self.familyKeys[first] ?? first
                    let entry = JSON.object([
                        .init("name", .string(tokenName)), .init("value", .string(value)),
                        .init("usage", .string(note)),
                    ])
                    if let index = families.firstIndex(where: { $0.key == key }) {
                        families[index].entries.append(entry)
                    } else {
                        families.append((key, [entry]))
                    }
                    names.append(tokenName)
                case .fontFamily, .fontWeight:
                    problems.append(
                        "\(token.path): a semantic \(token.type.rawValue) token has no place in tokens.json; the text "
                            + "roles name their faces")
                }
            } catch let problem as WebTokenModel.Problem {
                problems.append(problem.description)
            }
        }

        // The type: the faces, the stacks by key, the groups.
        var stacks: [JSON.Member] = []
        for group in groups where !stacks.contains(where: { $0.key == group.family }) {
            let families =
                familyKeys.first { $0.key == group.family }?.families
                ?? semantic.compactMap { token -> [String]? in
                    guard case .typography(let typography) = token.value,
                        Self.familyKey(typography.fontFamily) == group.family
                    else { return nil }
                    return typography.fontFamily
                }.first ?? []
            stacks.append(.init(group.family, .string(WebTokensCSS.fontStack(families))))
        }
        for group in groups {
            for case .object(let members) in group.styles {
                guard let family = members.first(where: { $0.key == "family" })?.value.string,
                    !stacks.contains(where: { $0.key == family })
                else { continue }
                let families = familyKeys.first { $0.key == family }?.families ?? []
                stacks.append(.init(family, .string(WebTokensCSS.fontStack(families))))
            }
        }
        let type = JSON.object([
            .init("fonts", .array(fonts)),
            .init("families", .object(stacks)),
            .init(
                "groups",
                .array(
                    groups.map { group in
                        .object([
                            .init("name", .string(group.name)), .init("family", .string(group.family)),
                            .init("styles", .array(group.styles)),
                        ])
                    })),
        ])

        // The limits.
        if themes.count > Self.maximumThemes { problems.append("\(themes.count) themes, over \(Self.maximumThemes)") }
        if colorEntries.count > Self.maximumColors {
            problems.append("\(colorEntries.count) colors, over \(Self.maximumColors)")
        }
        let familyCount = families.count + (shadows.isEmpty ? 0 : 1)
        if familyCount > Self.maximumFamilies {
            problems.append("\(familyCount) token families besides color and type, over \(Self.maximumFamilies)")
        }
        for family in families + [(key: "shadow", entries: shadows)]
        where family.entries.count > Self.maximumTokensPerFamily {
            problems.append("\(family.entries.count) tokens in \(family.key), over \(Self.maximumTokensPerFamily)")
        }
        if groups.count > Self.maximumTypeGroups {
            problems.append("\(groups.count) type groups, over \(Self.maximumTypeGroups)")
        }
        let styleCount = groups.reduce(0) { $0 + $1.styles.count }
        if styleCount > Self.maximumStyles { problems.append("\(styleCount) type styles, over \(Self.maximumStyles)") }
        let pattern = try NSRegularExpression(pattern: Self.namePattern)
        var seen: Set<String> = []
        for name in names {
            if pattern.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)) == nil {
                problems.append("\(name): not a name the page takes (\(Self.namePattern))")
            }
            if !seen.insert(name).inserted { problems.append("\(name): two tokens have this name") }
        }
        guard problems.isEmpty else { throw Failure(problems: problems) }

        var members: [JSON.Member] = [
            .init("name", .string(DesignSystemArtifact.title)),
            .init("meta", meta),
            .init(
                "color",
                .object([
                    .init(
                        "themes",
                        .array(
                            themes.map {
                                .object([.init("id", .string($0)), .init("name", .string(Self.themeNames[$0] ?? $0))])
                            })),
                    .init("tokens", .array(colorEntries)),
                ])),
            .init("type", type),
        ]
        for family in families { members.append(.init(family.key, .object([.init("tokens", .array(family.entries))]))) }
        if !shadows.isEmpty {
            members.append(
                .init(
                    "shadow",
                    .object([
                        .init(
                            "note",
                            .string(
                                "A shadow is one value per theme, as a color is: in the dark themes a raised card shows "
                                    + "its height by its lighter fill, so shadow.raised is none there.")),
                        .init("tokens", .array(shadows)),
                    ])))
        }
        json = .object(members)
        self.names = names
        self.colors = colors
        self.pointer = pointer
        self.motion = motion
        self.properties = properties
    }

    static let kindNames: [WestronExtensions.Contrast.Kind: String] = [
        .text: "text", .largeText: "large-text", .nonText: "non-text", .separator: "separator", .chart: "chart",
    ]

    /// A key for a stack no primitive names: its first family, lowercased, letters and digits.
    static func familyKey(_ families: [String]) -> String {
        String((families.first ?? "sans").lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) })
    }

    /// A theme's value as the page reads it: hex lowercased, `rgba(r, g, b, a)` for a translucent sRGB color,
    /// `color(display-p3 …)` as it is; a shadow's layers joined, `none` without one.
    static func pageValue(_ value: WebTokensCSS.ThemeValue) -> String {
        switch value {
        case .color(let color): return pageColor(color)
        case .shadow(let layers):
            guard !layers.isEmpty else { return "none" }
            return layers.map { $0.geometry + " " + pageColor($0.color) }.joined(separator: ", ")
        }
    }

    /// `#2863d7`; `rgb(0 0 0 / 0.1)` as `rgba(0, 0, 0, 0.1)`.
    static func pageColor(_ css: String) -> String {
        if css.hasPrefix("#") { return css.lowercased() }
        if css.hasPrefix("rgb("), css.hasSuffix(")") {
            let inner = css.dropFirst(4).dropLast()
            let halves = inner.components(separatedBy: " / ")
            let channels = halves[0].split(separator: " ").map(String.init)
            return halves.count == 2
                ? "rgba(\((channels + [halves[1]]).joined(separator: ", ")))"
                : "rgb(\(channels.joined(separator: ", ")))"
        }
        return css
    }

    /// The faces of the `@font-face` rules of a stylesheet, as `type.fonts` lists them: the family, the file under
    /// `fonts/`, the weight, the style and the unicode range.
    static func fonts(_ css: String, source: String) throws -> [JSON] {
        var fonts: [JSON] = []
        var rest = Substring(css)
        while let start = rest.range(of: "@font-face") {
            guard let open = rest[start.upperBound...].firstIndex(of: "{"),
                let close = rest[open...].firstIndex(of: "}")
            else { break }
            let body = rest[rest.index(after: open)..<close]
            var descriptors: [String: String] = [:]
            for declaration in body.split(separator: ";") {
                guard let colon = declaration.firstIndex(of: ":") else { continue }
                let key = declaration[..<colon].trimmingCharacters(in: .whitespacesAndNewlines)
                let value = declaration[declaration.index(after: colon)...].split(whereSeparator: \.isWhitespace)
                    .joined(separator: " ")
                descriptors[key] = value
            }
            guard let family = descriptors["font-family"], let src = descriptors["src"],
                let urlStart = src.range(of: "url(\""), let urlEnd = src[urlStart.upperBound...].firstIndex(of: "\"")
            else {
                throw DesignSystemArtifact.Failure(description: "\(source): an @font-face without a family or a url()")
            }
            let file = String(src[urlStart.upperBound..<urlEnd].split(separator: "/").last ?? "")
            var members: [JSON.Member] = [
                .init("family", .string(family.trimmingCharacters(in: CharacterSet(charactersIn: "\"'")))),
                .init("file", .string("fonts/" + file)),
                .init("weight", .string(descriptors["font-weight"] ?? "400")),
                .init("style", .string(descriptors["font-style"] ?? "normal")),
            ]
            if let range = descriptors["unicode-range"] { members.append(.init("unicodeRange", .string(range))) }
            fonts.append(.object(members))
            rest = rest[rest.index(after: close)...]
        }
        return fonts
    }
}
