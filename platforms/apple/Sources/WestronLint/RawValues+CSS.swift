import Foundation

/// CSS's rule set (decisions/0019, point 2.7; decisions/0020, point 4.1): the values of declarations, read through a
/// small tokenizer of CSS's own, so that comments, strings and `url(…)` are never mistaken for values. A value is a
/// token, `var(--westron-…)`, or one of the few values that no token could carry.
///
/// Names are read with their escapes decoded (`r\65 d` is `red`, `#f\66 f` is `#fff`), so an escape hides nothing.
///
/// Raw, and reported:
/// - *color:* a hex color (`#fff`), a color function (`rgb()`, `rgba()`, `hsl()`, `hsla()`, `hwb()`, `lab()`,
///   `lch()`, `oklab()`, `oklch()`, `color()`), a named color (`white`, `red`); a percentage inside `color-mix()` but
///   `0%` and `100%`; a system color (`Canvas`, `ButtonText`, `AccentColor`, `LinkText`, `Mark`, …) outside a
///   `@media` block, at any depth, that holds only under forced colors (`forced-colors: active` or the feature alone,
///   with no `none`, `not`, `or` or comma), but in `font`, `font-family`, `transition`, `transition-property` and
///   `will-change`, whose idents name fonts and properties (`menu`, `background`);
/// - *size or spacing:* a length or any other dimension (`px`, `rem`, `em`, `vw`, `ch`, …) and a percentage, in any
///   property, in a custom property declared in the file (`--_gap: 4px`) and in a `var()`'s fallback; a bare number
///   in `stroke-width`, `stroke-dasharray` and `stroke-dashoffset`, which SVG reads as a length;
/// - *font:* a font family, every name in `font-family` (generic families too); in `font`, every ident but `normal`,
///   the style (`italic`, `oblique`), `small-caps`, the stretch keywords and the system fonts (`caption`, `icon`,
///   `menu`, `message-box`, `small-caption`, `status-bar`), so a family's name, quoted or not, a generic family and a
///   weight or size keyword; a bare number in `font-weight`, `line-height` and `font`; a number in
///   `font-variation-settings` but 0 and 1 (an axis's value, `"wght" 600`); a weight keyword that hides a weight
///   (`bold`, `bolder`, `lighter`) in `font-weight`, a size keyword (`xx-small` to `xxx-large`, `smaller`, `larger`)
///   in `font-size`; a dimension in `font-size`, `line-height`, `letter-spacing`, `word-spacing` and `font`;
/// - *opacity or scale:* a bare number or a percentage in `opacity` (and `fill-`, `stroke-`, `flood-`, `stop-opacity`),
///   `scale`, `zoom` and inside `scale()`, `scaleX()`, `scaleY()`, `scaleZ()`, `scale3d()`; the amount of a filter
///   function, `opacity()`, `brightness()`, `saturate()`, `contrast()`, `grayscale()`, `invert()`, `sepia()`, in any
///   property (`filter`, `backdrop-filter`, a custom property), but 0, 1, `0%` and `100%`; a number inside
///   `matrix()` and `matrix3d()`, whose numbers scale, skew and move, but 0, 1 and -1;
/// - *animation:* a duration (`s`, `ms`); an easing function anywhere (`cubic-bezier()`, `steps()`, `linear()`); an
///   easing keyword (`ease`, `ease-in`, `ease-out`, `ease-in-out`, `linear`, `step-start`, `step-end`) in
///   `transition*`, `animation*` and a custom property;
/// - *angle:* an angle (`deg`, `rad`, `grad`, `turn`) but a whole turn;
/// - *z-index:* a bare number in `z-index`;
/// - *number in a custom property:* a bare number but 0, 1 and -1 in a custom property of a component's own, one not
///   named `--westron-…` (`--_o: 0.5`), since `opacity: var(--_o)` would carry it past the rules above;
/// - a dimension in the prelude of `@media` or `@container` and in the media list of `@import`: a breakpoint, which no
///   token can be, since a custom property does not work in a media query, so it carries the marker and is counted.
///
/// Not raw:
/// - 0 in any unit (`0`, `0px`, `0s`, `0%`); 1 in the opacity and scale properties and functions, and -1 in scale;
///   `100%` and `50%`, and their negatives, the whole and the half, outside `color-mix()`; a whole turn (`1turn`,
///   `360deg`, `400grad`); `fr`, a share of the free space; resolutions (`dppx`, `dpi`, `x`);
/// - keywords: `none`, `auto`, `inherit`, `initial`, `unset`, `revert`, `normal`, layout and every other keyword but
///   the named colors, the system colors outside forced colors, the easing keywords where they are easings, the font
///   families and the weight and size keywords above; `currentColor`, `transparent` (the absence of a color, as
///   `Color.clear` is in Swift, and what `button.css` uses for a binding with no value) and, under forced colors, the
///   system colors, which forced colors require;
/// - `var()` of any custom property, with its fallback checked; `calc()`, `min()`, `max()`, `clamp()`, `env()` and
///   other functions, with their arguments checked; bare numbers in any other property (`aspect-ratio`, `flex`,
///   `order`, a grid line, a multiplier in `calc()`, a number in `font-feature-settings`, which turns a feature on or
///   off or picks an alternate, `"tnum" 1`), a custom property's 0, 1 and -1, and any bare number in a `--westron-…`
///   one (the flag `--westron-high-contrast`);
/// - strings and `url(…)` (but a font family's name), selectors (`:nth-child(2n)`, keyframe selectors), the preludes
///   of `@supports`, `@layer`, `@keyframes`, `@import`'s URL, `layer()` and `supports()`, and the descriptors of
///   `@font-face`, which declare a font rather than draw.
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
    static let cssFontDimensionProperties: Set<String> = [
        "font", "font-size", "line-height", "letter-spacing", "word-spacing",
    ]
    /// The filter functions whose argument is an amount, a number or a percentage.
    static let cssFilterAmountFunctions: Set<String> = [
        "opacity", "brightness", "saturate", "contrast", "grayscale", "invert", "sepia",
    ]
    static let cssMatrixFunctions: Set<String> = ["matrix", "matrix3d"]
    /// The keywords that hide a weight: `bold` is 700, `bolder` and `lighter` a step from the parent's.
    static let cssWeightKeywords: Set<String> = ["bold", "bolder", "lighter"]
    /// The keywords that hide a size: the absolute ladder and the relative steps.
    static let cssSizeKeywords: Set<String> = [
        "xx-small", "x-small", "small", "medium", "large", "x-large", "xx-large", "xxx-large", "smaller", "larger",
    ]
    /// The keywords of the `font` shorthand that draw no value: its style, the CSS 2 variant, its stretch, `normal`,
    /// and the system fonts, which name the platform's font for a part of its UI.
    static let cssFontShorthandKeywords: Set<String> = [
        "normal", "italic", "oblique", "small-caps",
        "ultra-condensed", "extra-condensed", "condensed", "semi-condensed",
        "semi-expanded", "expanded", "extra-expanded", "ultra-expanded",
        "caption", "icon", "menu", "message-box", "small-caption", "status-bar",
    ]
    /// The properties whose idents name properties or fonts, where `background` or `menu` is no system color.
    static let cssPropertyAndFontNameProperties: Set<String> = [
        "transition", "transition-property", "will-change", "font", "font-family",
    ]
    /// The properties whose bare numbers are values, with the kind and the numbers allowed.
    static let cssBareNumbers: [String: (kind: String, allowed: Set<Double>)] = {
        var rules: [String: (kind: String, allowed: Set<Double>)] = [
            "scale": ("opacity or scale", [0, 1, -1]),
            "zoom": ("opacity or scale", [0, 1]),
            "font": ("font", [0]),
            "font-weight": ("font", [0]),
            "line-height": ("font", [0]),
            "font-variation-settings": ("font", [0, 1]),
            "z-index": ("z-index", [0]),
        ]
        for property in ["opacity", "fill-opacity", "stroke-opacity", "flood-opacity", "stop-opacity"] {
            rules[property] = ("opacity or scale", [0, 1])
        }
        for property in ["stroke-width", "stroke-dasharray", "stroke-dashoffset"] {
            rules[property] = ("size or spacing", [0])
        }
        return rules
    }()
    /// The kind of a bare number in a component's own custom property.
    static let cssCustomNumber = "number in a custom property"
    /// CSS's system colors (CSS Color 4), the current ones and the deprecated ones browsers still draw.
    static let cssSystemColors: Set<String> = [
        "accentcolor", "accentcolortext", "activetext", "buttonborder", "buttonface", "buttontext", "canvas",
        "canvastext", "field", "fieldtext", "graytext", "highlight", "highlighttext", "linktext", "mark", "marktext",
        "selecteditem", "selecteditemtext", "visitedtext",
        "activeborder", "activecaption", "appworkspace", "background", "buttonhighlight", "buttonshadow",
        "captiontext", "inactiveborder", "inactivecaption", "inactivecaptiontext", "infobackground", "infotext", "menu",
        "menutext", "scrollbar", "threeddarkshadow", "threedface", "threedhighlight", "threedlightshadow",
        "threedshadow", "window", "windowframe", "windowtext",
    ]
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
        // The open blocks: whether each is in `@font-face`, and whether it holds only under forced colors.
        var blocks: [(fontFace: Bool, forcedColors: Bool)] = []
        var statement: [CSSToken] = []
        func declaration() {
            guard let block = blocks.last else { return found += cssDeclaration(statement, forcedColors: false) }
            if !block.fontFace { found += cssDeclaration(statement, forcedColors: block.forcedColors) }
        }
        for token in tokens {
            switch (token.kind, token.text) {
            case (.delim, "{"):
                let outer = blocks.last ?? (false, false)
                let at = statement.first { $0.kind != .whitespace }
                let atName = at?.kind == .atKeyword ? at?.name : nil
                let prelude = statement.drop { $0.kind != .atKeyword }.dropFirst()
                if atName == "media" || atName == "container" {
                    found += cssValue(prelude, property: "", forcedColors: false)
                }
                blocks.append(
                    (
                        outer.fontFace || atName == "font-face",
                        outer.forcedColors || (atName == "media" && cssOnlyUnderForcedColors(prelude))
                    ))
                statement = []
            case (.delim, ";"):
                if let at = statement.first(where: { $0.kind != .whitespace }), at.kind == .atKeyword,
                    at.name == "import"
                {
                    found += cssValue(cssImportMedia(statement), property: "", forcedColors: false)
                } else {
                    declaration()
                }
                statement = []
            case (.delim, "}"):
                declaration()
                _ = blocks.popLast()
                statement = []
            case (.comment, _):
                // A comment inside a value separates as whitespace does.
                statement.append(
                    CSSToken(kind: .whitespace, text: " ", line: token.line, column: token.column))
            default:
                statement.append(token)
            }
        }
        declaration()

        scan.violations += found.filter { !excused.contains($0.line) }
        scan.violations.sort { ($0.line, $0.column) < ($1.line, $1.column) }
        return scan
    }

    /// The violations of a declaration, `property: value`; nothing for a statement that is not one (an at-rule such as
    /// `@layer a, b;`, or stray text).
    private static func cssDeclaration(_ tokens: [CSSToken], forcedColors: Bool) -> [Violation] {
        guard let first = tokens.first(where: { $0.kind != .whitespace }), first.kind == .ident,
            let colon = tokens.firstIndex(where: { $0.kind == .delim && $0.text == ":" }),
            tokens[..<colon].allSatisfy({ $0.kind == .whitespace || $0.kind == .ident }),
            tokens[..<colon].filter({ $0.kind == .ident }).count == 1
        else { return [] }
        // Decoded and lowercased: only the rules read it, and `--westron-` is lowercase.
        let property = first.name
        return cssValue(tokens[(colon + 1)...], property: property, forcedColors: forcedColors)
    }

    /// Whether a `@media` prelude holds only under forced colors: it asks for `forced-colors` (`active`, or the
    /// feature alone), and has no `none`, no `not`, no `or` and no second query after a comma.
    private static func cssOnlyUnderForcedColors(_ prelude: ArraySlice<CSSToken>) -> Bool {
        let idents = Set(prelude.filter { $0.kind == .ident }.map(\.name))
        return idents.contains("forced-colors") && idents.isDisjoint(with: ["none", "not", "or"])
            && !prelude.contains { $0.kind == .delim && $0.text == "," }
    }

    /// The media list of an `@import` statement: what follows its URL, but `layer(…)` and `supports(…)`.
    private static func cssImportMedia(_ statement: [CSSToken]) -> ArraySlice<CSSToken> {
        var media: [CSSToken] = []
        var index = (statement.firstIndex { $0.kind == .atKeyword } ?? statement.count - 1) + 1
        while index < statement.count {
            let token = statement[index]
            if token.kind == .function, ["url", "layer", "supports"].contains(token.name) {
                index = matchingParenthesis(statement, from: index) + 1
                continue
            }
            if token.kind != .url && token.kind != .string { media.append(token) }
            index += 1
        }
        return media[...]
    }

    /// The violations in a value of `property` (lowercased, or a custom property's name; empty for a query's prelude),
    /// `forcedColors` when the declaration holds only under forced colors.
    private static func cssValue(_ tokens: ArraySlice<CSSToken>, property: String, forcedColors: Bool) -> [Violation] {
        let tokens = Array(tokens)
        let custom = property.hasPrefix("--")
        let ownCustom = custom && !property.hasPrefix("--westron-")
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
            let inFilterAmount = functions.contains { cssFilterAmountFunctions.contains($0) }
            let inMatrix = functions.contains { cssMatrixFunctions.contains($0) }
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
                // The name is decoded, so an escape (`#f\66 f`) hides no digit.
                let digits = token.name
                if [3, 4, 6, 8].contains(digits.count), digits.allSatisfy({ $0.isASCII && $0.isHexDigit }) {
                    report(token, token.text, "color")
                }
            case .ident where !token.name.hasPrefix("--"):
                if cssNamedColors.contains(token.name) {
                    report(token, token.text, "color")
                } else if cssSystemColors.contains(token.name), !forcedColors,
                    !cssPropertyAndFontNameProperties.contains(property)
                {
                    report(token, token.text, "color")
                } else if property == "font-family", !cssWideKeywords.contains(token.name) {
                    report(token, token.text, "font")
                } else if property == "font", !cssWideKeywords.contains(token.name),
                    !cssFontShorthandKeywords.contains(token.name)
                {
                    // A weight or size keyword, a generic family or an unquoted family's name.
                    report(token, token.text, "font")
                } else if property == "font-weight", cssWeightKeywords.contains(token.name) {
                    report(token, token.text, "font")
                } else if property == "font-size", cssSizeKeywords.contains(token.name) {
                    report(token, token.text, "font")
                } else if motion, cssEasingKeywords.contains(token.name) {
                    report(token, token.text, "animation")
                }
            case .string where property == "font-family" || property == "font":
                report(token, token.text, "font")
            case .number:
                if inScale {
                    if ![0, 1, -1].contains(token.value) { report(token, token.text, "opacity or scale") }
                } else if inFilterAmount {
                    if ![0, 1].contains(token.value) { report(token, token.text, "opacity or scale") }
                } else if inMatrix {
                    if ![0, 1, -1].contains(token.value) { report(token, token.text, "opacity or scale") }
                } else if let bareNumbers {
                    if !bareNumbers.allowed.contains(token.value) { report(token, token.text, bareNumbers.kind) }
                } else if ownCustom, ![0, 1, -1].contains(token.value) {
                    report(token, token.text, cssCustomNumber)
                }
            case .percentage:
                guard token.value != 0 else { break }
                if inScale || inFilterAmount || bareNumbers?.kind == "opacity or scale" {
                    if abs(token.value) != 100 { report(token, token.text, "opacity or scale") }
                } else if functions.contains("color-mix") {
                    if abs(token.value) != 100 { report(token, token.text, "color") }
                } else if abs(token.value) != 50 && abs(token.value) != 100 {
                    report(token, token.text, "size or spacing")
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
        /// The length of the escape at `offset`, a backslash and one character or up to six hex digits and one
        /// whitespace after them; 0 when no valid escape starts there.
        func escapeLength(from offset: Int) -> Int {
            guard at(offset) == "\\", let next = at(offset + 1), !next.isNewline else { return 0 }
            var length = 1
            while length < 7, let digit = at(offset + length), digit.isASCII, digit.isHexDigit { length += 1 }
            if length == 1 { return 2 }
            if at(offset + length)?.isWhitespace == true { length += 1 }
            return length
        }
        /// Whether an ident starts at `offset`.
        func startsIdent(_ offset: Int) -> Bool {
            if at(offset) == "-" {
                return isNameStart(at(offset + 1)) || at(offset + 1) == "-" || escapeLength(from: offset + 1) > 0
            }
            return isNameStart(at(offset)) || escapeLength(from: offset) > 0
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
        /// The characters from `offset`, `length` of them, with their escapes decoded.
        func decoded(from offset: Int, length: Int) -> String {
            var text = ""
            var position = offset
            while position < offset + length {
                let escape = escapeLength(from: position)
                guard escape > 0 else {
                    if let character = at(position) { text.append(character) }
                    position += 1
                    continue
                }
                let body = String(characters[(index + position + 1)..<(index + position + escape)])
                if let first = body.first, first.isASCII, first.isHexDigit,
                    let code = UInt32(body.trimmingCharacters(in: .whitespacesAndNewlines), radix: 16)
                {
                    // CSS Syntax 3, 4.3.7: zero, a surrogate or past Unicode's end is the replacement character.
                    let scalar = code == 0 ? nil : Unicode.Scalar(code)
                    text.unicodeScalars.append(scalar ?? "\u{FFFD}")
                } else {
                    text += body
                }
                position += escape
            }
            return text
        }
        func nameLength(from offset: Int) -> Int {
            var length = 0
            while let character = at(offset + length) {
                let escape = escapeLength(from: offset + length)
                if escape > 0 {
                    length += escape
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
            } else if character == "#", isNameCharacter(at(1)) || escapeLength(from: 1) > 0 {
                let length = nameLength(from: 1)
                let name = decoded(from: 1, length: length).lowercased()
                add(.hash, take(1 + length), name: name)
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
                    let name = decoded(from: length, length: unit).lowercased()
                    add(.dimension, take(length + unit), value: parsed, name: name)
                } else {
                    add(.number, take(length), value: parsed)
                }
            } else if startsIdent(0) {
                let length = nameLength(from: 0)
                let name = decoded(from: 0, length: length).lowercased()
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
                let name = decoded(from: 1, length: length).lowercased()
                add(.atKeyword, take(1 + length), name: name)
            } else {
                add(.delim, take(1))
            }
        }
        return tokens
    }
}
