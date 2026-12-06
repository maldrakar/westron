import Foundation

/// The icon generator for the web (#41, decisions/0020, point 3.3): from the icon registry and the web glyphs in
/// `spec/icons/web/` it writes `icons.css`, which draws Icon, `<span class="westron-icon" data-glyph="check">`, as a mask
/// of the glyph's SVG over `currentColor`, at 1 em.
///
/// - Each name with a web glyph is a custom property, `--westron-glyph-<name in kebab-case>`, holding the SVG as a
///   data URI; `[data-glyph="<name>"]` picks it. An Icon without `data-glyph` draws nothing.
/// - A name the registry has but `spec/icons/web/` does not, and a name this version does not know, draw the registry's
///   default, as on Apple; the file lists the names without a web glyph in its header, a question for #42, which
///   gives the web its whole set.
/// - The glyphs are third-party: `spec/icons/web/sources.json` names each one's set, its name there and its license,
///   and the license texts lie beside them. The file's notice, a `/*!` comment that minifiers keep, names them, and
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

    /// A glyph file names no icon of the registry, a glyph has no source or license, or the registry's default has no
    /// web glyph.
    public struct Failure: Error, CustomStringConvertible {
        public let description: String
    }

    /// `sources.json`: where each glyph comes from.
    struct Sources: Decodable, Equatable {
        struct GlyphSet: Decodable, Equatable {
            let title: String
            let version: String
            let url: String
            let license: String
            /// The license text's file, beside the glyphs.
            let file: String
        }

        struct Glyph: Decodable, Equatable {
            let set: String
            let name: String
            let note: String?
        }

        let sets: [String: GlyphSet]
        let glyphs: [String: Glyph]
    }

    /// The glyphs read and checked: the SVGs by registry name, their sources, and the license texts of the sets they
    /// use, by file name.
    struct Glyphs {
        let registry: IconRegistry
        let svgs: [String: String]
        let sources: Sources
        let licenses: [(title: String, file: String, text: String)]
    }

    func load() throws -> Glyphs {
        let registry = try IconRegistry.load(file: registryFile)
        var svgs: [String: String] = [:]
        let files = (try? FileManager.default.contentsOfDirectory(atPath: glyphDirectory)) ?? []
        let names = Set(registry.icons.map(\.name))
        for file in files.sorted() where file.hasSuffix(".svg") {
            let name = String(file.dropLast(4))
            guard names.contains(name) else {
                throw Failure(description: "\(glyphDirectory)/\(file): no icon of \(registryFile) is named \(name)")
            }
            svgs[name] = try String(contentsOfFile: "\(glyphDirectory)/\(file)", encoding: .utf8)
        }
        let sourcesPath = "\(glyphDirectory)/\(Self.sourcesFile)"
        let sources: Sources
        do {
            sources = try JSONDecoder().decode(Sources.self, from: Data(contentsOf: URL(fileURLWithPath: sourcesPath)))
        } catch {
            throw Failure(description: "\(sourcesPath): \(error)")
        }
        for name in svgs.keys.sorted() where sources.glyphs[name] == nil {
            throw Failure(description: "\(sourcesPath): \(name).svg has no source; name its set and its name there")
        }
        for name in sources.glyphs.keys.sorted() where svgs[name] == nil {
            throw Failure(description: "\(sourcesPath): \(name) has no glyph, \(glyphDirectory)/\(name).svg")
        }
        var licenses: [(title: String, file: String, text: String)] = []
        for set in Set(sources.glyphs.values.map(\.set)).sorted() {
            guard let info = sources.sets[set] else {
                throw Failure(description: "\(sourcesPath): the set \(set) is not in sets")
            }
            let text: String
            do {
                text = try String(contentsOfFile: "\(glyphDirectory)/\(info.file)", encoding: .utf8)
            } catch {
                throw Failure(description: "\(glyphDirectory)/\(info.file): the license of \(info.title) is missing")
            }
            licenses.append((info.title, info.file, text))
        }
        return Glyphs(registry: registry, svgs: svgs, sources: sources, licenses: licenses)
    }

    public func run() throws -> [GeneratedFile] {
        let glyphs = try load()
        return [
            GeneratedFile(
                path: Self.cssFile,
                contents: try Self.stylesheet(
                    names: glyphs.registry.icons.map(\.name), fallback: glyphs.registry.fallback, glyphs: glyphs.svgs,
                    notice: Self.notice(glyphs.sources), sources: (registryFile, glyphDirectory)))
        ]
    }

    /// The third-party notice, a line a glyph, then where the license texts are.
    static func notice(_ sources: Sources) -> [String] {
        var lines = ["westron's web glyphs are third-party (spec/icons/web/sources.json):"]
        for name in sources.glyphs.keys.sorted() {
            let glyph = sources.glyphs[name]!
            let set = sources.sets[glyph.set]
            var line =
                "  \(name): \(set?.title ?? glyph.set) \(set?.version ?? ""), \"\(glyph.name)\", \(set?.url ?? "")"
            line += ", \(set?.license ?? "")"
            if let note = glyph.note { line += "; \(note)" }
            lines.append(line)
        }
        let files = Set(sources.glyphs.values.compactMap { sources.sets[$0.set]?.file }).sorted()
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
            "    --_westron-icon-glyph: var(\(propertyName(fallback)));",
            "    background-color: currentColor;",
            "    mask: var(--_westron-icon-glyph) center / contain no-repeat;",
            "  }",
        ]
        for name in names where glyphs[name] != nil && name != fallback {
            lines += [
                "",
                "  .westron-icon[data-glyph=\"\(name)\"] {",
                "    --_westron-icon-glyph: var(\(propertyName(name)));",
                "  }",
            ]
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
