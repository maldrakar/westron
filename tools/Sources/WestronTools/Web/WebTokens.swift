import Foundation

/// The token generator for the web (#39): from the semantic tokens of every theme it writes `tokens.css`, the custom
/// properties every web component and page reads (platforms/web/README.md).
///
/// - A token is `--westron-<its path joined with dashes>`; a typography token is a property per part and a transition
///   one per part (`WebTokenModel`). Primitives are left out (decisions/0010).
/// - Everything is in the cascade layer `westron.tokens`, after one statement that orders westron's layers.
/// - Light and dark switch through `color-scheme`: every color, and the color of every shadow layer, is
///   `light-dark(<light>, <dark>)`. High contrast switches through `prefers-contrast: more`, which re-declares the
///   colors high contrast changes. `data-theme` on any element picks one of the four themes for it and what it holds,
///   over both media features.
/// - Platforms resolve at build time. The `platform` modifier has no `web` context, so a token that differs by platform
///   takes the `macos` value, for a fine pointer, and the `ios` value under `@media (pointer: coarse)`
///   (decisions/0020, point 2.8); if a `web` context is ever added, it alone is read. Density switches nothing yet: a
///   value that differs by density fails generation until a token needs `[data-density]`.
public struct WebTokens: Generator {
    public let name = "tokens-web"
    /// The resolver, relative to the repository root.
    public let resolverFile: String

    public init(resolverFile: String = TokenCheck.defaultResolver) {
        self.resolverFile = resolverFile
    }

    public static let cssFile = "platforms/web/generated/tokens.css"

    public func run() throws -> [GeneratedFile] {
        [try Self.file(for: Resolution(resolverFile: resolverFile))]
    }

    /// The tokens of a resolution cannot be generated for the web.
    public struct Failure: Error, Equatable, CustomStringConvertible {
        public let problems: [String]

        public init(_ problems: [String]) {
            self.problems = problems
        }

        public var description: String {
            (["the web tokens cannot be generated (\(problems.count) problem\(problems.count == 1 ? "" : "s")):"]
                + problems.map { "  " + $0 }).joined(separator: "\n")
        }
    }

    /// `tokens.css` for a resolution.
    /// - Throws: `Failure` with every problem found.
    public static func file(for resolution: Resolution) throws -> GeneratedFile {
        GeneratedFile(path: cssFile, contents: WebTokensCSS.stylesheet(try WebTokenModel(resolution)))
    }
}
