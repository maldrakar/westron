import Foundation

/// CSS's rule set (decisions/0019, point 2.7; decisions/0020, point 4.1): the values of declarations, read through a
/// small tokenizer of CSS's own, so that comments, strings and `url(…)` are never mistaken for values. A value is a
/// token, `var(--westron-…)`, or one of the few values that no token could carry.
///
/// Raw, and reported:
/// - *color:* a hex color (`#fff`), a color function (`rgb()`, `rgba()`, `hsl()`, `hsla()`, `hwb()`, `lab()`,
///   `lch()`, `oklab()`, `oklch()`, `color()`), a named color (`white`, `red`); a percentage inside `color-mix()`;
/// - *size or spacing:* a length or any other dimension (`px`, `rem`, `em`, `vw`, `ch`, …) and a percentage, in any
///   property, in a custom property declared in the file (`--_gap: 4px`) and in a `var()`'s fallback;
/// - *font:* a font family, every name in `font-family` (generic families too) and a quoted name or a generic family in
///   `font`; a bare number in `font-weight`, `line-height` and `font`; a dimension in `font-size`, `line-height`,
///   `letter-spacing`, `word-spacing` and `font`;
/// - *opacity or scale:* a bare number or a percentage in `opacity` (and `fill-`, `stroke-`, `flood-`, `stop-opacity`),
///   `scale`, `zoom` and inside `scale()`, `scaleX()`, `scaleY()`, `scaleZ()`, `scale3d()`;
/// - *animation:* a duration (`s`, `ms`); an easing function anywhere (`cubic-bezier()`, `steps()`, `linear()`); an
///   easing keyword (`ease`, `ease-in`, `ease-out`, `ease-in-out`, `linear`, `step-start`, `step-end`) in
///   `transition*`, `animation*` and a custom property;
/// - *angle:* an angle (`deg`, `rad`, `grad`, `turn`) but a whole turn;
/// - *z-index:* a bare number in `z-index`;
/// - a dimension in the prelude of `@media` or `@container`: a breakpoint, which no token can be, since a custom
///   property does not work in a media query, so it carries the marker and is counted.
///
/// Not raw:
/// - 0 in any unit (`0`, `0px`, `0s`, `0%`); 1 in the opacity and scale properties and functions, and -1 in scale;
///   `100%` and `50%`, and their negatives, the whole and the half; a whole turn (`1turn`, `360deg`, `400grad`);
///   `fr`, a share of the free space; resolutions (`dppx`, `dpi`, `x`);
/// - keywords: `none`, `auto`, `inherit`, `initial`, `unset`, `revert`, layout and every other keyword but the named
///   colors, the easing keywords where they are easings and the font families; `currentColor`, `transparent` (the
///   absence of a color, as `Color.clear` is in Swift, and what `button.css` uses for a binding with no value) and the
///   system colors (`ButtonText`, `GrayText`, `Canvas`, …), which forced colors require;
/// - `var()` of any custom property, with its fallback checked; `calc()`, `min()`, `max()`, `clamp()`, `env()` and
///   other functions, with their arguments checked; bare numbers in any other property (`aspect-ratio`, `flex`,
///   `order`, a grid line, a multiplier in `calc()`, a custom property's `0` or `1`);
/// - strings and `url(…)` (but a font family's name), selectors (`:nth-child(2n)`, keyframe selectors), the preludes
///   of `@supports`, `@layer`, `@keyframes`, `@import`, and the descriptors of `@font-face`, which declare a font
///   rather than draw.
///
/// The marker is the same words in a comment, `/* westron-lint: allow <reason> */`, on the line or, alone, on the line
/// above. Generated CSS (westron's tokens) is not listed in `westron-lint.json`, so it is not read. JavaScript has no
/// rule set: a `.js` file under a listed path is skipped.
extension RawValues {
    struct CSSToken {
        enum Kind: Equatable {
            case comment, whitespace, string, url, hash, number, percentage, dimension, ident, function, atKeyword,
                delim
        }

        let kind: Kind
        /// The source text; a function's is its name and the parenthesis, `rgb(`.
        let text: String
        let line: Int
        let column: Int
        /// A numeric token's value.
        var value: Double = 0
        /// A dimension's unit, or a function's, ident's or at-keyword's name, lowercased.
        var name: String = ""
    }

    // MARK: - Vocabulary

    static let cssColorFunctions: Set<String> = [
        "rgb", "rgba", "hsl", "hsla", "hwb", "lab", "lch", "oklab", "oklch", "color",
    ]
    static let cssEasingFunctions: Set<String> = ["cubic-bezier", "steps", "linear"]
    static let cssEasingKeywords: Set<String> = [
        "ease", "ease-in", "ease-out", "ease-in-out", "linear", "step-start", "step-end",
    ]
    static let cssScaleFunctions: Set<String> = ["scale", "scalex", "scaley", "scalez", "scale3d"]
    static let cssWideKeywords: Set<String> = ["inherit", "initial", "unset", "revert", "revert-layer"]
    static let cssGenericFamilies: Set<String> = [
        "serif", "sans-serif", "monospace", "cursive", "fantasy", "system-ui", "ui-serif", "ui-sans-serif",
        "ui-monospace", "ui-rounded", "math", "emoji", "fangsong",
    ]
    static let cssFontDimensionProperties: Set<String> = [
        "font", "font-size", "line-height", "letter-spacing", "word-spacing",
    ]
    /// The properties whose bare numbers are values, with the kind and the numbers allowed.
    static let cssBareNumbers: [String: (kind: String, allowed: Set<Double>)] = {
        var rules: [String: (kind: String, allowed: Set<Double>)] = [
            "scale": ("opacity or scale", [0, 1, -1]),
            "zoom": ("opacity or scale", [0, 1]),
            "font": ("font", [0]),
            "font-weight": ("font", [0]),
            "line-height": ("font", [0]),
            "z-index": ("z-index", [0]),
        ]
        for property in ["opacity", "fill-opacity", "stroke-opacity", "flood-opacity", "stop-opacity"] {
            rules[property] = ("opacity or scale", [0, 1])
        }
        return rules
    }()
    /// CSS's named colors (CSS Color 4), but `transparent`; the system colors are not among them.
    static let cssNamedColors: Set<String> = [
        "aliceblue", "antiquewhite", "aqua", "aquamarine", "azure", "beige", "bisque", "black", "blanchedalmond",
        "blue",
        "blueviolet", "brown", "burlywood", "cadetblue", "chartreuse", "chocolate", "coral", "cornflowerblue",
        "cornsilk", "crimson", "cyan", "darkblue", "darkcyan", "darkgoldenrod", "darkgray", "darkgreen", "darkgrey",
        "darkkhaki", "darkmagenta", "darkolivegreen", "darkorange", "darkorchid", "darkred", "darksalmon",
        "darkseagreen", "darkslateblue", "darkslategray", "darkslategrey", "darkturquoise", "darkviolet", "deeppink",
        "deepskyblue", "dimgray", "dimgrey", "dodgerblue", "firebrick", "floralwhite", "forestgreen", "fuchsia",
        "gainsboro", "ghostwhite", "gold", "goldenrod", "gray", "green", "greenyellow", "grey", "honeydew", "hotpink",
        "indianred", "indigo", "ivory", "khaki", "lavender", "lavenderblush", "lawngreen", "lemonchiffon", "lightblue",
        "lightcoral", "lightcyan", "lightgoldenrodyellow", "lightgray", "lightgreen", "lightgrey", "lightpink",
        "lightsalmon", "lightseagreen", "lightskyblue", "lightslategray", "lightslategrey", "lightsteelblue",
        "lightyellow", "lime", "limegreen", "linen", "magenta", "maroon", "mediumaquamarine", "mediumblue",
        "mediumorchid", "mediumpurple", "mediumseagreen", "mediumslateblue", "mediumspringgreen", "mediumturquoise",
        "mediumvioletred", "midnightblue", "mintcream", "mistyrose", "moccasin", "navajowhite", "navy", "oldlace",
        "olive", "olivedrab", "orange", "orangered", "orchid", "palegoldenrod", "palegreen", "paleturquoise",
        "palevioletred", "papayawhip", "peachpuff", "peru", "pink", "plum", "powderblue", "purple", "rebeccapurple",
        "red", "rosybrown", "royalblue", "saddlebrown", "salmon", "sandybrown", "seagreen", "seashell", "sienna",
        "silver", "skyblue", "slateblue", "slategray", "slategrey", "snow", "springgreen", "steelblue", "tan", "teal",
        "thistle", "tomato", "turquoise", "violet", "wheat", "white", "whitesmoke", "yellow", "yellowgreen",
    ]

    // MARK: - Scan

    static func cssScan(_ source: String) -> Scan {
        let tokens = cssTokens(source)
        var scan = Scan()

        // Markers, in comments only: an exception when it has a reason, a violation when it has none. One with a
        // reason excuses its line and, when nothing but comments stands on that line, the line below.
        let codeLines = Set(tokens.filter { $0.kind != .comment && $0.kind != .whitespace }.map(\.line))
        var excused: Set<Int> = []
        for token in tokens where token.kind == .comment {
            let lines = token.text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            for (offset, text) in lines.enumerated() {
                guard let marker = reason(in: String(text), blockCommentEnd: "*/") else { continue }
                let line = token.line + offset
                if marker.reason.isEmpty {
                    scan.violations.append(
                        Violation(
                            line: line, column: (offset == 0 ? token.column - 1 : 0) + marker.column,
                            text: allowMarker, kind: missingReason,
                            message: "\(missingReason) `/* \(allowMarker) */`: write after it why no token fits"))
                } else {
                    scan.exceptions += 1
                    excused.insert(line)
                    if !codeLines.contains(line) { excused.insert(line + 1) }
                }
            }
        }

        var found: [Violation] = []
        var fontFace: [Bool] = []
        var statement: [CSSToken] = []
        for token in tokens {
            switch (token.kind, token.text) {
            case (.delim, "{"):
                let inFontFace = fontFace.last ?? false
                let at = statement.first { $0.kind != .whitespace }
                if let at, at.kind == .atKeyword, at.name == "media" || at.name == "container" {
                    found += cssValue(statement.drop { $0.kind != .atKeyword }.dropFirst(), property: "")
                }
                fontFace.append(inFontFace || (at?.kind == .atKeyword && at?.name == "font-face"))
                statement = []
            case (.delim, "}"), (.delim, ";"):
                if !(fontFace.last ?? false) { found += cssDeclaration(statement) }
                if token.text == "}" { _ = fontFace.popLast() }
                statement = []
            case (.comment, _):
                // A comment inside a value separates as whitespace does.
                statement.append(
                    CSSToken(kind: .whitespace, text: " ", line: token.line, column: token.column))
            default:
                statement.append(token)
            }
        }
        if !(fontFace.last ?? false) { found += cssDeclaration(statement) }

        scan.violations += found.filter { !excused.contains($0.line) }
        scan.violations.sort { ($0.line, $0.column) < ($1.line, $1.column) }
        return scan
    }

    /// The violations of a declaration, `property: value`; nothing for a statement that is not one (an at-rule such as
    /// `@layer a, b;`, or stray text).
    private static func cssDeclaration(_ tokens: [CSSToken]) -> [Violation] {
        guard let first = tokens.first(where: { $0.kind != .whitespace }), first.kind == .ident,
            let colon = tokens.firstIndex(where: { $0.kind == .delim && $0.text == ":" }),
            tokens[..<colon].allSatisfy({ $0.kind == .whitespace || $0.kind == .ident }),
            tokens[..<colon].filter({ $0.kind == .ident }).count == 1
        else { return [] }
        let property = first.text.hasPrefix("--") ? first.text : first.name
        return cssValue(tokens[(colon + 1)...], property: property)
    }

    /// The violations in a value of `property` (lowercased, or a custom property's name; empty for a query's prelude).
    private static func cssValue(_ tokens: ArraySlice<CSSToken>, property: String) -> [Violation] {
        let tokens = Array(tokens)
        let custom = property.hasPrefix("--")
        let motion = custom || property.hasPrefix("transition") || property.hasPrefix("animation")
        let bareNumbers = cssBareNumbers[property]
        var violations: [Violation] = []
        var functions: [String] = []
        func report(_ token: CSSToken, _ text: String, _ kind: String) {
            violations.append(
                Violation(
                    line: token.line, column: token.column, text: text, kind: kind,
                    message: "raw value (\(kind)) `\(text)`: use a token; "
                        + "for a deliberate exception: /* \(allowMarker) <reason> */"))
        }

        var index = 0
        while index < tokens.count {
            let token = tokens[index]
            let inScale = functions.contains { cssScaleFunctions.contains($0) }
            switch token.kind {
            case .function:
                if cssColorFunctions.contains(token.name) || cssEasingFunctions.contains(token.name) {
                    let end = matchingParenthesis(tokens, from: index)
                    let text = tokens[index...end].map { $0.kind == .whitespace ? " " : $0.text }.joined()
                    report(token, text, cssColorFunctions.contains(token.name) ? "color" : "animation")
                    index = end + 1
                    continue
                }
                functions.append(token.name)
            case .delim where token.text == "(":
                functions.append("(")
            case .delim where token.text == ")":
                _ = functions.popLast()
            case .hash:
                let digits = token.text.dropFirst()
                if [3, 4, 6, 8].contains(digits.count), digits.allSatisfy(\.isHexDigit) {
                    report(token, token.text, "color")
                }
            case .ident where !token.text.hasPrefix("--"):
                if cssNamedColors.contains(token.name) {
                    report(token, token.text, "color")
                } else if property == "font-family", !cssWideKeywords.contains(token.name) {
                    report(token, token.text, "font")
                } else if property == "font", cssGenericFamilies.contains(token.name) {
                    report(token, token.text, "font")
                } else if motion, cssEasingKeywords.contains(token.name) {
                    report(token, token.text, "animation")
                }
            case .string where property == "font-family" || property == "font":
                report(token, token.text, "font")
            case .number:
                if inScale {
                    if ![0, 1, -1].contains(token.value) { report(token, token.text, "opacity or scale") }
                } else if let bareNumbers, !bareNumbers.allowed.contains(token.value) {
                    report(token, token.text, bareNumbers.kind)
                }
            case .percentage:
                guard token.value != 0 else { break }
                if inScale || bareNumbers?.kind == "opacity or scale" {
                    if abs(token.value) != 100 { report(token, token.text, "opacity or scale") }
                } else if abs(token.value) != 50 && abs(token.value) != 100 {
                    report(token, token.text, functions.contains("color-mix") ? "color" : "size or spacing")
                }
            case .dimension:
                guard token.value != 0 else { break }
                switch token.name {
                case "fr", "dpi", "dpcm", "dppx", "x", "hz", "khz":
                    break
                case "s", "ms":
                    report(token, token.text, "animation")
                case "deg", "grad", "rad", "turn":
                    let turn: Double = ["deg": 360, "grad": 400, "turn": 1][token.name] ?? 0
                    if abs(token.value) != turn { report(token, token.text, "angle") }
                default:
                    report(
                        token, token.text,
                        cssFontDimensionProperties.contains(property) ? "font" : "size or spacing")
                }
            default:
                break
            }
            index += 1
        }
        return violations
    }

    /// The index of the `)` that closes the function or parenthesis at `start`, or the last index.
    private static func matchingParenthesis(_ tokens: [CSSToken], from start: Int) -> Int {
        var depth = 0
        for index in start..<tokens.count {
            switch (tokens[index].kind, tokens[index].text) {
            case (.function, _), (.delim, "("): depth += 1
            case (.delim, ")"):
                depth -= 1
                if depth == 0 { return index }
            default: break
            }
        }
        return tokens.count - 1
    }

    // MARK: - Tokenizer

    /// CSS's tokens, as far as the rules need them (CSS Syntax 3, section 4, simplified): comments, whitespace,
    /// strings, unquoted `url(…)`, hashes, numbers, percentages, dimensions, idents, functions, at-keywords, and every
    /// other character as a delimiter.
    static func cssTokens(_ source: String) -> [CSSToken] {
        let characters = Array(source)
        var tokens: [CSSToken] = []
        var index = 0
        var line = 1
        var column = 1

        func at(_ offset: Int) -> Character? {
            index + offset < characters.count ? characters[index + offset] : nil
        }
        func isNameStart(_ character: Character?) -> Bool {
            guard let character else { return false }
            return character == "_" || (character.isASCII ? character.isLetter : true)
        }
        func isNameCharacter(_ character: Character?) -> Bool {
            guard let character else { return false }
            return isNameStart(character) || character == "-" || isDigit(character)
        }
        func isDigit(_ character: Character?) -> Bool {
            guard let character else { return false }
            return character.isASCII && character.isNumber
        }
        /// Whether an ident starts at `offset`.
        func startsIdent(_ offset: Int) -> Bool {
            if at(offset) == "-" {
                return isNameStart(at(offset + 1)) || at(offset + 1) == "-" || at(offset + 1) == "\\"
            }
            return isNameStart(at(offset)) || at(offset) == "\\"
        }
        /// Whether a number starts at `offset`.
        func startsNumber(_ offset: Int) -> Bool {
            var offset = offset
            if at(offset) == "+" || at(offset) == "-" { offset += 1 }
            return isDigit(at(offset)) || (at(offset) == "." && isDigit(at(offset + 1)))
        }
        /// Consumes `count` characters and returns them.
        func take(_ count: Int) -> String {
            let end = min(index + count, characters.count)
            let text = String(characters[index..<end])
            for character in characters[index..<end] {
                if character.isNewline {
                    line += 1
                    column = 1
                } else {
                    column += 1
                }
            }
            index = end
            return text
        }
        func nameLength(from offset: Int) -> Int {
            var length = 0
            while let character = at(offset + length) {
                if character == "\\", at(offset + length + 1) != nil {
                    length += 2
                } else if isNameCharacter(character) {
                    length += 1
                } else {
                    break
                }
            }
            return length
        }

        while index < characters.count {
            let (startLine, startColumn) = (line, column)
            func add(_ kind: CSSToken.Kind, _ text: String, value: Double = 0, name: String = "") {
                tokens.append(
                    CSSToken(kind: kind, text: text, line: startLine, column: startColumn, value: value, name: name))
            }
            let character = characters[index]

            if character == "/", at(1) == "*" {
                var length = 2
                while index + length < characters.count, !(at(length) == "*" && at(length + 1) == "/") {
                    length += 1
                }
                add(.comment, take(min(length + 2, characters.count - index)))
            } else if character.isWhitespace {
                var length = 1
                while at(length)?.isWhitespace == true { length += 1 }
                add(.whitespace, take(length))
            } else if character == "\"" || character == "'" {
                var length = 1
                while let next = at(length), next != character, !next.isNewline {
                    length += next == "\\" ? 2 : 1
                }
                add(.string, take(at(length) == character ? length + 1 : length))
            } else if character == "#", isNameCharacter(at(1)) || at(1) == "\\" {
                add(.hash, take(1 + nameLength(from: 1)))
            } else if startsNumber(0) {
                var length = 0
                if character == "+" || character == "-" { length += 1 }
                while isDigit(at(length)) { length += 1 }
                if at(length) == ".", isDigit(at(length + 1)) {
                    length += 1
                    while isDigit(at(length)) { length += 1 }
                }
                if at(length) == "e" || at(length) == "E" {
                    let sign = at(length + 1) == "+" || at(length + 1) == "-" ? 1 : 0
                    if isDigit(at(length + 1 + sign)) {
                        length += 1 + sign
                        while isDigit(at(length)) { length += 1 }
                    }
                }
                // Double does not read a leading point, so `.5` and `-.5` are read as `0.5` and `-0.5`.
                var number = String(characters[index..<(index + length)])
                let sign = number.first == "+" || number.first == "-" ? String(number.removeFirst()) : ""
                let parsed = Double(sign + (number.hasPrefix(".") ? "0" : "") + number) ?? 0
                if at(length) == "%" {
                    add(.percentage, take(length + 1), value: parsed)
                } else if startsIdent(length) {
                    let unit = nameLength(from: length)
                    let text = take(length + unit)
                    add(.dimension, text, value: parsed, name: String(text.dropFirst(length)).lowercased())
                } else {
                    add(.number, take(length), value: parsed)
                }
            } else if startsIdent(0) {
                let length = nameLength(from: 0)
                let name = String(characters[index..<(index + length)]).lowercased()
                if at(length) == "(" {
                    if name == "url" {
                        var offset = length + 1
                        while at(offset)?.isWhitespace == true { offset += 1 }
                        if at(offset) != "\"" && at(offset) != "'" {
                            while let next = at(offset), next != ")" { offset += 1 }
                            add(.url, take(min(offset + 1, characters.count - index)))
                            continue
                        }
                    }
                    add(.function, take(length + 1), name: name)
                } else {
                    add(.ident, take(length), name: name)
                }
            } else if character == "@", startsIdent(1) {
                let length = nameLength(from: 1)
                let text = take(1 + length)
                add(.atKeyword, text, name: String(text.dropFirst()).lowercased())
            } else {
                add(.delim, take(1))
            }
        }
        return tokens
    }
}
