import Foundation

/// The icon generator for the web (#41, decisions/0020, point 3.3): from the icon registry and the web glyphs in
/// `spec/icons/web/` it writes `icons.css`, which draws Icon, `<span class="westron-icon" data-glyph="check">`, as a mask
/// of the glyph's SVG over `currentColor`, at 1 em.
///
/// - Each name with a web glyph is a custom property, `--westron-glyph-<name in kebab-case>`, holding the SVG as a
///   data URI; `[data-glyph="<name>"]` picks it, on Icon and on IconTile (`carriers`). An Icon without `data-glyph`
///   draws nothing.
/// - The registry's `web` names each icon's glyph, `lucide/shopping-bag`, and the glyph is `spec/icons/web/<name>.svg`;
///   an icon whose `web` is `none`, and a name this version does not know, draw the registry's default, as on Apple;
///   the file lists the names without a web glyph in its header, a question for #42.
/// - A glyph draws in `currentColor` alone, on the 24-unit grid, with nothing that runs or loads (`problems(in:)`):
///   the mask takes its shape and nothing else, and the stylesheet carries it into a product's pages.
/// - The glyphs are third-party: the registry's `web` names each one's set and its name there, and
///   `spec/icons/web/sources.json` each set's version, address and license, and a glyph's provenance where its set's
///   license asks for it; the license texts lie beside them. The file's notice, a `/*!` comment that minifiers keep, names them, and
///   `WebLibrary` copies the texts into `dist/licenses/`.
/// - Under forced colors the glyph takes `CanvasText`.
public struct WebIcons: Generator {
    public let name = "icons-web"
    public let registryFile: String
    public let glyphDirectory: String

    public init(registryFile: String = IconRegistry.defaultFile, glyphDirectory: String = Self.defaultGlyphDirectory) {
        self.registryFile = registryFile
        self.glyphDirectory = glyphDirectory
    }

    public static let defaultGlyphDirectory = "spec/icons/web"
    public static let cssFile = "platforms/web/generated/icons.css"
    public static let sourcesFile = "sources.json"

    /// What `load()` found wrong with the web glyphs, every problem a line; or the default without a glyph, from
    /// `stylesheet`.
    public struct Failure: Error, CustomStringConvertible {
        public let problems: [String]

        public init(description: String) {
            problems = [description]
        }

        public init(problems: [String]) {
            self.problems = problems
        }

        public var description: String { problems.joined(separator: "\n") }
    }

    /// `sources.json`: the sets the glyphs come from, and a note on a glyph's provenance where its set's license asks
    /// for one (Lucide's glyphs that derive from Feather). Which glyph a name draws is the registry's `web`, not this
    /// file's (decisions/0011, note of 2026-12-07).
    struct Sources: Decodable, Equatable {
        struct GlyphSet: Decodable, Equatable {
            let title: String
            let version: String
            let url: String
            let license: String
            /// The license text's file, beside the glyphs.
            let file: String
        }

        let sets: [String: GlyphSet]
        /// By the registry's name: `"bag": "derived from Feather, MIT"`.
        let notes: [String: String]

        static let keys: Set = ["sets", "notes"]
    }

    /// The glyphs read and checked: the SVGs by registry name, their sources, and the license texts of the sets they
    /// use, by file name.
    struct Glyphs {
        let registry: IconRegistry
        let svgs: [String: String]
        let sources: Sources
        let licenses: [(title: String, file: String, text: String)]
    }

    /// Reads the registry, the SVGs and `sources.json`, and holds them together: every icon whose `web` names a glyph
    /// has its SVG and every other has none, every SVG is an icon's, each glyph is clean (`problems(in:)`), its set is
    /// one of `sources.json`'s with its license text beside it, every set is used, and every note is on a glyph.
    /// - Throws: `IconRegistry.Problems` when the registry does not load, `Failure` with every problem found here.
    func load() throws -> Glyphs {
        let registry = try IconRegistry.load(file: registryFile)
        var problems: [String] = []
        var svgs: [String: String] = [:]
        let files = (try? FileManager.default.contentsOfDirectory(atPath: glyphDirectory)) ?? []
        let icons = Dictionary(uniqueKeysWithValues: registry.icons.map { ($0.name, $0) })
        for file in files.sorted() where file.hasSuffix(".svg") {
            let name = String(file.dropLast(4))
            guard let icon = icons[name] else {
                problems.append("\(glyphDirectory)/\(file): no icon of \(registryFile) is named \(name)")
                continue
            }
            guard icon.web != nil else {
                problems.append(
                    "\(glyphDirectory)/\(file): \(registryFile) gives \(name) web: \(IconRegistry.noWebGlyph); name its "
                        + "glyph there, or remove the file")
                continue
            }
            let svg = try String(contentsOfFile: "\(glyphDirectory)/\(file)", encoding: .utf8)
            problems += Self.problems(in: svg).map { "\(glyphDirectory)/\(file): \($0)" }
            svgs[name] = svg
        }
        for icon in registry.icons {
            if let glyph = icon.web, !files.contains(icon.name + ".svg") {
                problems.append(
                    "\(glyphDirectory)/\(icon.name).svg is missing: \(registryFile) gives \(icon.name) the web glyph "
                        + "\(glyph)")
            }
        }
        let sourcesPath = "\(glyphDirectory)/\(Self.sourcesFile)"
        let sources: Sources
        do {
            let data = try Data(contentsOf: URL(fileURLWithPath: sourcesPath))
            if let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                for key in object.keys.sorted() where !Sources.keys.contains(key) {
                    problems.append(
                        "\(sourcesPath): unknown key \"\(key)\"; the keys are "
                            + "\(Sources.keys.sorted().joined(separator: ", ")), and the glyph a name draws is its web in "
                            + registryFile)
                }
            }
            sources = try JSONDecoder().decode(Sources.self, from: data)
        } catch {
            throw Failure(problems: problems + ["\(sourcesPath): \(error)"])
        }
        let used = Set(registry.icons.compactMap(\.web?.set))
        for icon in registry.icons {
            if let glyph = icon.web, sources.sets[glyph.set] == nil {
                problems.append(
                    "\(registryFile): \(icon.name): the set \(glyph.set) of \(glyph) is not one of \(sourcesPath)'s sets, "
                        + sources.sets.keys.sorted().joined(separator: ", "))
            }
        }
        for set in sources.sets.keys.sorted() where !used.contains(set) {
            problems.append("\(sourcesPath): the set \(set) draws no icon of \(registryFile)")
        }
        for name in sources.notes.keys.sorted() where icons[name]?.web == nil {
            problems.append(
                "\(sourcesPath): the note on \(name) is on "
                    + (icons[name] == nil ? "no icon of \(registryFile)" : "an icon with no web glyph"))
        }
        var licenses: [(title: String, file: String, text: String)] = []
        for set in used.sorted() {
            guard let info = sources.sets[set] else { continue }
            guard let text = try? String(contentsOfFile: "\(glyphDirectory)/\(info.file)", encoding: .utf8) else {
                problems.append("\(glyphDirectory)/\(info.file): the license of \(info.title) is missing")
                continue
            }
            licenses.append((info.title, info.file, text))
        }
        guard problems.isEmpty else { throw Failure(problems: problems) }
        return Glyphs(registry: registry, svgs: svgs, sources: sources, licenses: licenses)
    }

    /// `tools/westron icons check`'s half for the web: `load()`, and the names of the icons with a web glyph and of
    /// those without one, in the registry's order.
    /// - Throws: as `load()`.
    public func check() throws -> (glyphs: [String], without: [String]) {
        let registry = try load().registry
        return (
            registry.icons.filter { $0.web != nil }.map(\.name), registry.icons.filter { $0.web == nil }.map(\.name)
        )
    }

    public func run() throws -> [GeneratedFile] {
        let glyphs = try load()
        return [
            GeneratedFile(
                path: Self.cssFile,
                contents: try Self.stylesheet(
                    names: glyphs.registry.icons.map(\.name), fallback: glyphs.registry.fallback, glyphs: glyphs.svgs,
                    notice: Self.notice(glyphs.registry, sources: glyphs.sources),
                    sources: (registryFile, glyphDirectory)))
        ]
    }

    /// What a glyph must not be or hold: anything but one `<svg>` on the 24-unit grid, a color other than
    /// `currentColor` or `none` (either in any case), a style, a script, an animation (`animate`, `set`,
    /// `animateTransform`, `animateMotion`, which can set any attribute) or an event handler, an element or attribute
    /// with a namespace prefix (`x:script`, `xmlns:x`, `xlink:href`; the root's plain `xmlns` stays), or a reference:
    /// `url(` in any case, and every `<use>` and `href`, internal ones too, which is simpler than telling them from
    /// external ones, and no glyph needs one.
    static func problems(in svg: String) -> [String] {
        var problems: [String] = []
        let trimmed = svg.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.hasPrefix("<svg ") || !trimmed.hasSuffix("</svg>") || trimmed.dropFirst().contains("<svg") {
            problems.append("not one <svg> element")
        }
        if !trimmed.hasPrefix("<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"") {
            problems.append("its root does not begin with xmlns and viewBox=\"0 0 24 24\", as every glyph's does")
        }
        let range = NSRange(svg.startIndex..., in: svg)
        let element = try! NSRegularExpression(
            pattern:
                #"<\s*(script|style|image|foreignObject|iframe|a|use|animate|animateTransform|animateMotion|set)\b"#,
            options: .caseInsensitive)
        for match in element.matches(in: svg, range: range) {
            problems.append("a <\(svg[Range(match.range(at: 1), in: svg)!])> element")
        }
        let prefixed = try! NSRegularExpression(pattern: #"<\s*/?\s*([A-Za-z_][A-Za-z0-9_.-]*:[A-Za-z0-9_:.-]*)"#)
        for match in prefixed.matches(in: svg, range: range) {
            problems.append("a <\(svg[Range(match.range(at: 1), in: svg)!])> element: a namespace prefix")
        }
        let attribute = try! NSRegularExpression(pattern: #"([A-Za-z_:][A-Za-z0-9_:.-]*)\s*=\s*("[^"]*"|'[^']*')"#)
        let colors: Set = ["fill", "stroke", "color", "stop-color", "flood-color", "lighting-color"]
        for match in attribute.matches(in: svg, range: range) {
            let name = String(svg[Range(match.range(at: 1), in: svg)!]).lowercased()
            let value = String(svg[Range(match.range(at: 2), in: svg)!].dropFirst().dropLast())
            if name.contains(":") {
                problems.append("\(name): an attribute with a namespace prefix")
            } else if colors.contains(name), !["currentcolor", "none"].contains(value.lowercased()) {
                problems.append("\(name)=\"\(value)\": a color other than currentColor")
            } else if name.hasPrefix("on") {
                problems.append("\(name): an event handler")
            } else if name == "style" {
                problems.append("a style attribute")
            } else if name == "href" {
                problems.append("\(name)=\"\(value)\": a reference")
            }
        }
        if svg.lowercased().contains("url(") { problems.append("a url() reference") }
        return problems
    }

    /// The third-party notice, a line a glyph, then where the license texts are.
    static func notice(_ registry: IconRegistry, sources: Sources) -> [String] {
        var lines = ["westron's web glyphs are third-party (spec/icons/web/sources.json):"]
        let glyphs = registry.icons.compactMap { icon in icon.web.map { (name: icon.name, glyph: $0) } }
        for (name, glyph) in glyphs.sorted(by: { $0.name < $1.name }) {
            let set = sources.sets[glyph.set]
            var line =
                "  \(name): \(set?.title ?? glyph.set) \(set?.version ?? ""), \"\(glyph.title)\", \(set?.url ?? "")"
            line += ", \(set?.license ?? "")"
            if let note = sources.notes[name] { line += "; \(note)" }
            lines.append(line)
        }
        let files = Set(glyphs.compactMap { sources.sets[$0.glyph.set]?.file }).sorted()
        lines.append("Their license texts travel with dist/westron.css: dist/licenses/\(files.joined(separator: ", "))")
        return lines
    }

    /// `--westron-glyph-xmark-circle-fill` for `xmarkCircleFill`.
    static func propertyName(_ name: String) -> String {
        "--westron-glyph-" + kebab(name)
    }

    /// `icon-only` for `iconOnly`.
    static func kebab(_ name: String) -> String {
        var result = ""
        for character in name {
            if character.isUppercase {
                result += "-" + character.lowercased()
            } else {
                result.append(character)
            }
        }
        return result
    }

    /// An SVG as a data URI for `url("…")`: one line, its quotes single, and the characters a URL or CSS string reads
    /// otherwise escaped.
    static func dataURI(_ svg: String) -> String {
        let line = svg.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: " ")
        var encoded = ""
        for character in line {
            switch character {
            case "\"": encoded += "'"
            case "%": encoded += "%25"
            case "#": encoded += "%23"
            case "<": encoded += "%3C"
            case ">": encoded += "%3E"
            case "\\": encoded += "%5C"
            default: encoded.append(character)
            }
        }
        return "data:image/svg+xml," + encoded
    }

    /// The elements that carry an icons option, each with the attribute that names its glyph and the private custom
    /// property the glyph's mask reads (decisions/0020, point 2.2, "How a glyph named by an icons option is drawn"):
    /// Icon draws it on itself, IconTile on its `::before`, which inherits the property, and TextField its leading
    /// glyph on its `::before` and its trailing one on its `::after`. Carriers that share an attribute and a property
    /// share one rule per name.
    struct Carrier: Equatable {
        let classes: [String]
        let attribute: String
        let property: String

        /// `:is(.westron-icon, .westron-icon-tile)[data-glyph]`, or the same with `="<name>"`.
        func selector(_ name: String? = nil) -> String {
            let list = classes.map { "." + $0 }
            let element = list.count == 1 ? list[0] : ":is(\(list.joined(separator: ", ")))"
            return element + "[\(attribute)" + (name.map { "=\"\($0)\"" } ?? "") + "]"
        }

        var selector: String { selector() }
    }

    static let carriers = [
        Carrier(
            classes: ["westron-icon", "westron-icon-tile"], attribute: "data-glyph", property: "--_westron-icon-glyph"),
        Carrier(
            classes: ["westron-text-field"], attribute: "data-leading-icon",
            property: "--_westron-text-field-leading-glyph"),
        Carrier(
            classes: ["westron-text-field"], attribute: "data-trailing-icon",
            property: "--_westron-text-field-trailing-glyph"),
    ]

    static func stylesheet(
        names: [String], fallback: String, glyphs: [String: String], notice: [String],
        sources: (registry: String, glyphs: String)
    ) throws -> String {
        guard glyphs[fallback] != nil else {
            throw Failure(
                description: "\(sources.glyphs)/\(fallback).svg is missing: the default glyph, \(fallback), needs one")
        }
        let missing = names.filter { glyphs[$0] == nil }
        var lines = [
            "/*",
            " * Generated from \(sources.registry) and the glyphs in \(sources.glyphs)/ by `tools/westron generate`. Do not",
            " * edit: change the registry or a glyph and generate again (decisions/0020, point 3.3).",
            " *",
            " * Icon on the web: <span class=\"westron-icon\" data-glyph=\"<name>\" aria-hidden=\"true\"></span>, the glyph a",
            " * mask over currentColor at 1em. A name this version does not know draws the default, \(fallback).",
            " * IconTile, <span class=\"westron-icon-tile\" data-glyph=\"<name>\">, takes the same glyph property, and",
            " * src/components/icon-tile.css draws it. TextField's data-leading-icon and data-trailing-icon set their own,",
            " * which src/components/text-field.css draws.",
        ]
        if !missing.isEmpty {
            lines += [
                " *",
                " * QUESTION FOR #42: these names have no web glyph yet and draw the default, \(fallback):",
            ]
            var line = " *  "
            for name in missing {
                if line.count + name.count + 2 > 118 {
                    lines.append(line)
                    line = " *  "
                }
                line += " " + name + ","
            }
            lines.append(String(line.dropLast()))
        }
        lines +=
            [" */", "", "/*!"] + notice.map { " * " + $0 } + [" */", "", "@layer westron.components {", "  :root {"]
        for name in names where glyphs[name] != nil {
            lines.append("    \(propertyName(name)): url(\"\(dataURI(glyphs[name]!))\");")
        }
        lines += [
            "  }",
            "",
            "  .westron-icon {",
            "    display: inline-block;",
            "    flex: none;",
            "    inline-size: 1em;",
            "    block-size: 1em;",
            "  }",
            "",
            "  .westron-icon[data-glyph] {",
            "    background-color: currentColor;",
            "    mask: var(--_westron-icon-glyph) center / contain no-repeat;",
            "    /* A browser leaves backgrounds out of a printed page, and the glyph is one: printed all the same. The",
            "       prefixed name for Chrome before 136, within decisions/0020's floor. */",
            "    -webkit-print-color-adjust: exact;",
            "    print-color-adjust: exact;",
            "  }",
        ]
        // Every carrier of a glyph takes the default first, then its name's glyph: `:is()` takes the specificity of
        // one class, so a carrier's rule weighs what `.westron-icon[data-glyph="…"]` alone did.
        for carrier in carriers {
            lines += ["", "  \(carrier.selector) {", "    \(carrier.property): var(\(propertyName(fallback)));", "  }"]
        }
        for name in names where glyphs[name] != nil && name != fallback {
            for carrier in carriers {
                lines += [
                    "",
                    "  \(carrier.selector(name)) {",
                    "    \(carrier.property): var(\(propertyName(name)));",
                    "  }",
                ]
            }
        }
        lines += [
            "",
            "  @media (forced-colors: active) {",
            "    .westron-icon[data-glyph] {",
            "      forced-color-adjust: none;",
            "      background-color: CanvasText;",
            "    }",
            "  }",
            "}",
        ]
        return lines.joined(separator: "\n") + "\n"
    }
}
