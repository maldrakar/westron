import Foundation
import Testing

@testable import WestronTools

/// The web generator's output read back as the browser's cascade reads it, for the tests: its rules in order, and the
/// value each custom property has on an element in a theme.
struct Stylesheet {
    struct Rule {
        /// The at-rules around the rule, outermost first: `@layer westron.tokens`, `@media (prefers-contrast: more)`.
        let context: [String]
        let selectors: [String]
        /// In order, as written.
        let declarations: [(name: String, value: String)]
    }

    /// The statements outside any block, such as the `@layer` order.
    var statements: [String] = []
    var rules: [Rule] = []

    /// Reads the layout the generator writes: a selector or an at-rule a line, a declaration a line, comments only at
    /// the top.
    init(_ css: String) {
        var context: [String] = []
        var selectors: [String] = []
        var declarations: [(String, String)] = []
        var inComment = false
        for raw in css.split(separator: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if inComment {
                if line.hasSuffix("*/") { inComment = false }
                continue
            }
            if line.hasPrefix("/*") {
                inComment = !line.hasSuffix("*/")
                continue
            }
            if line.hasPrefix("@") && line.hasSuffix(";") {
                statements.append(line)
            } else if line.hasPrefix("@") && line.hasSuffix("{") {
                context.append(String(line.dropLast(2)))
            } else if line.hasSuffix(",") {
                selectors.append(String(line.dropLast()))
            } else if line.hasSuffix("{") {
                selectors.append(String(line.dropLast(2)))
            } else if line == "}" {
                if selectors.isEmpty {
                    context.removeLast()
                } else {
                    rules.append(Rule(context: context, selectors: selectors, declarations: declarations))
                    selectors = []
                    declarations = []
                }
            } else if let colon = line.range(of: ": "), line.hasSuffix(";") {
                declarations.append((String(line[..<colon.lowerBound]), String(line[colon.upperBound...].dropLast())))
            }
        }
    }

    /// What the root element sees, `<html data-theme="…">`: `values(nested:…)` of one element.
    func values(theme: String?, dark: Bool, moreContrast: Bool, coarse: Bool = false, lightDark: Bool = true)
        -> [String: String]
    {
        values(nested: [theme], dark: dark, moreContrast: moreContrast, coarse: coarse, lightDark: lightDark)
    }

    /// What the innermost of nested elements sees, as the cascade gives it: on each element, from the root in, the
    /// rules that match, in order (they share one layer and one specificity, so the later wins), over what it inherits
    /// from its parent, as written; then each `light-dark()` resolved by the element's own `color-scheme`.
    /// - Parameters:
    ///   - nested: the `data-theme` of each element from the root in, nil for none; `:root` is the first;
    ///   - pointers: the `data-pointer` of each element from the root in, nil for none; none past its end;
    ///   - dark: what the system prefers, `prefers-color-scheme: dark`;
    ///   - moreContrast: `prefers-contrast: more`;
    ///   - coarse: `pointer: coarse`;
    ///   - lightDark: whether the browser has `light-dark()`; without it a value that holds it is `invalid`.
    func values(
        nested: [String?], pointers: [String?] = [], dark: Bool, moreContrast: Bool, coarse: Bool = false,
        lightDark: Bool = true
    ) -> [String: String] {
        func holds(_ condition: String) -> Bool {
            switch condition {
            case _ where condition.hasPrefix("@layer "): return true
            case WebTokensCSS.moreContrast: return moreContrast
            case WebTokensCSS.coarsePointer: return coarse
            case WebTokensCSS.withoutLightDark: return !lightDark
            default: return false
            }
        }
        var values: [String: String] = [:]
        for (depth, theme) in nested.enumerated() {
            for rule in rules where rule.context.allSatisfy(holds) {
                let pointer = depth < pointers.count ? pointers[depth] : nil
                let matches = rule.selectors.contains { selector in
                    (selector == ":root" && depth == 0) || theme.map { selector == "[data-theme=\"\($0)\"]" } == true
                        || pointer.map { selector == "[data-pointer=\"\($0)\"]" } == true
                }
                guard matches else { continue }
                for declaration in rule.declarations { values[declaration.name] = declaration.value }
            }
        }
        let scheme = values["color-scheme"]
        let useDark = scheme == "dark" || (scheme == "light dark" && dark)
        return values.mapValues {
            !lightDark && $0.contains("light-dark(") ? "invalid" : Self.resolveLightDark($0, dark: useDark)
        }
    }

    /// `light-dark(a, b)` replaced by a or b, wherever it is in a value.
    static func resolveLightDark(_ value: String, dark: Bool) -> String {
        var text = value
        while let start = text.range(of: "light-dark(") {
            var depth = 1
            var index = start.upperBound
            var comma: String.Index?
            while depth > 0 {
                switch text[index] {
                case "(": depth += 1
                case ")": depth -= 1
                case "," where depth == 1 && comma == nil: comma = index
                default: break
                }
                if depth > 0 { index = text.index(after: index) }
            }
            let first = text[start.upperBound..<comma!].trimmingCharacters(in: .whitespaces)
            let second = text[text.index(after: comma!)..<index].trimmingCharacters(in: .whitespaces)
            text.replaceSubrange(start.lowerBound...index, with: dark ? second : first)
        }
        return text
    }

    /// The items of a list at its top level: the layers of a shadow.
    static func topLevelItems(_ value: String) -> [String] {
        var items: [String] = []
        var depth = 0
        var current = ""
        for character in value {
            if character == "(" { depth += 1 }
            if character == ")" { depth -= 1 }
            if character == "," && depth == 0 {
                items.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            } else {
                current.append(character)
            }
        }
        items.append(current.trimmingCharacters(in: .whitespaces))
        return items
    }
}

enum WebFixture {
    /// The CSS of the Apple fixture's files (`AppleFixture`), with replacements by file name.
    static func css(_ replacements: [String: String] = [:]) throws -> String {
        try WebTokens.file(for: resolution(AppleFixture.files(replacements))).contents
    }

    /// The problems that stop generation, with replacements by file name.
    static func problems(_ replacements: [String: String], sourceLocation: SourceLocation = #_sourceLocation)
        -> [String]
    {
        do {
            _ = try css(replacements)
            Issue.record("generation succeeded", sourceLocation: sourceLocation)
            return []
        } catch let failure as WebTokens.Failure {
            return failure.problems
        } catch {
            Issue.record("unexpected error: \(error)", sourceLocation: sourceLocation)
            return []
        }
    }
}
