import Foundation

/// The icon generator for the web (#41, decisions/0020, point 3.3): from the icon registry and the web glyphs in
/// `spec/icons/web/` it writes `icons.css`, which draws Icon, `<span class="westron-icon" data-glyph="check">`, as a mask
/// of the glyph's SVG over `currentColor`, at 1 em.
///
/// - Each name with a web glyph is a custom property, `--westron-glyph-<name in kebab-case>`, holding the SVG as a
///   data URI; `[data-glyph="<name>"]` picks it.
/// - A name the registry has but `spec/icons/web/` does not, and a name this version does not know, draw the registry's
///   default, as on Apple; the file lists the names without a web glyph in its header, a question for #42, which
///   gives the web its whole set.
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

    /// A glyph file names no icon of the registry, or the registry's default has no web glyph.
    public struct Failure: Error, CustomStringConvertible {
        public let description: String
    }

    public func run() throws -> [GeneratedFile] {
        let registry = try IconRegistry.load(file: registryFile)
        var glyphs: [String: String] = [:]
        let files = (try? FileManager.default.contentsOfDirectory(atPath: glyphDirectory)) ?? []
        let names = Set(registry.icons.map(\.name))
        for file in files.sorted() where file.hasSuffix(".svg") {
            let name = String(file.dropLast(4))
            guard names.contains(name) else {
                throw Failure(description: "\(glyphDirectory)/\(file): no icon of \(registryFile) is named \(name)")
            }
            glyphs[name] = try String(contentsOfFile: "\(glyphDirectory)/\(file)", encoding: .utf8)
        }
        return [
            GeneratedFile(
                path: Self.cssFile,
                contents: try Self.stylesheet(
                    names: registry.icons.map(\.name), fallback: registry.fallback, glyphs: glyphs,
                    sources: (registryFile, glyphDirectory)))
        ]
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
        names: [String], fallback: String, glyphs: [String: String], sources: (registry: String, glyphs: String)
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
        lines += [" */", "", "@layer westron.components {", "  :root {"]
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
            "    background-color: currentColor;",
            "    mask: var(--_westron-icon-glyph) center / contain no-repeat;",
            "  }",
            "",
            "  .westron-icon[data-glyph] {",
            "    --_westron-icon-glyph: var(\(propertyName(fallback)));",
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
            "    .westron-icon {",
            "      forced-color-adjust: none;",
            "      background-color: CanvasText;",
            "    }",
            "  }",
            "}",
        ]
        return lines.joined(separator: "\n") + "\n"
    }
}
