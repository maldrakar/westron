import Foundation

/// The CSS of a prototype's own (spec/prototypes/README.md, "Its own CSS"): its `<style>` blocks and `style`
/// attributes, read into rules and declarations, and each declaration's values held to westron's tokens.
///
/// A small reader, not a CSS parser: rules and at-rules nest by braces, declarations end at `;` or `}`, strings and
/// comments are skipped, and a comment `/* westron-lint: allow <reason> */` on a declaration's line, or alone on the
/// line above it, marks that declaration's raw values deliberate (decisions/0019's marker).
struct PrototypeCSS {
    struct Declaration {
        let property: String
        let value: String
        let line: Int
        /// The reason of the marker that allows its raw values; nil without one.
        let allowed: String?
    }

    struct Rule {
        /// The selector list as written, or an at-rule's prelude (`@media (…)`).
        let prelude: String
        let line: Int
        var declarations: [Declaration] = []
        var rules: [Rule] = []
        /// Whether the rule is inside an at-rule's block: a conditional style, which the brief does not apply.
        var conditional = false
    }

    struct Problem: Equatable {
        let line: Int
        let message: String
    }

    var rules: [Rule] = []
    /// Declarations outside any rule: a `style` attribute's.
    var declarations: [Declaration] = []
    var problems: [Problem] = []

    static let marker = "westron-lint: allow"

    /// Reads a style sheet (`inline` false) or a `style` attribute's declarations (`inline` true), whose first line is
    /// `line` of the document.
    init(_ css: String, line firstLine: Int, inline: Bool = false) {
        // Comments out, with their markers kept by line; strings kept as written.
        var stripped = ""
        var markers: [Int: String] = [:]
        var markerOnly: Set<Int> = []
        var lineContent: [Int: String] = [:]
        var line = firstLine
        var index = css.startIndex
        while index < css.endIndex {
            let character = css[index]
            if css[index...].hasPrefix("/*") {
                let start = line
                let bodyStart = css.index(index, offsetBy: 2)
                let end = css[bodyStart...].range(of: "*/")
                let body = String(css[bodyStart..<(end?.lowerBound ?? css.endIndex)])
                let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.hasPrefix(Self.marker) {
                    let reason = trimmed.dropFirst(Self.marker.count).trimmingCharacters(in: .whitespacesAndNewlines)
                    markers[start] = reason
                    if reason.isEmpty {
                        problems.append(
                            Problem(
                                line: start,
                                message: "a \(Self.marker) marker with no reason; write why the value is raw"))
                    }
                }
                for scalar in body where scalar == "\n" { line += 1 }
                stripped += String(repeating: "\n", count: body.filter { $0 == "\n" }.count) + " "
                index = end?.upperBound ?? css.endIndex
                continue
            }
            if character == "\"" || character == "'" {
                var end = css.index(after: index)
                while end < css.endIndex && css[end] != character {
                    if css[end] == "\\" { end = css.index(after: end) }
                    if end < css.endIndex { end = css.index(after: end) }
                }
                let string = String(css[index..<min(css.index(after: end), css.endIndex)])
                stripped += string
                lineContent[line, default: ""] += string
                line += string.filter { $0 == "\n" }.count
                index = end < css.endIndex ? css.index(after: end) : end
                continue
            }
            stripped.append(character)
            if character == "\n" {
                line += 1
            } else if !character.isWhitespace {
                lineContent[line, default: ""].append(character)
            }
            index = css.index(after: index)
        }
        for (markerLine, _) in markers where (lineContent[markerLine] ?? "").isEmpty { markerOnly.insert(markerLine) }

        func allowed(_ line: Int) -> String? {
            if let reason = markers[line] { return reason }
            if markerOnly.contains(line - 1) { return markers[line - 1] }
            return nil
        }

        // Rules and declarations by braces.
        let scalars = Array(stripped)
        var position = 0
        var currentLine = firstLine
        func skipString(_ quote: Character, into buffer: inout String) {
            buffer.append(scalars[position])
            position += 1
            while position < scalars.count && scalars[position] != quote {
                if scalars[position] == "\n" { currentLine += 1 }
                buffer.append(scalars[position])
                position += 1
            }
            if position < scalars.count {
                buffer.append(scalars[position])
                position += 1
            }
        }
        func declaration(_ text: String, line: Int) -> Declaration? {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, let colon = trimmed.firstIndex(of: ":") else { return nil }
            let property = trimmed[..<colon].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let value = trimmed[trimmed.index(after: colon)...].trimmingCharacters(in: .whitespacesAndNewlines)
            return Declaration(property: property, value: value, line: line, allowed: allowed(line))
        }
        /// Reads up to the end of a block (or of the text): its declarations and nested rules.
        func block(conditional: Bool) -> (declarations: [Declaration], rules: [Rule]) {
            var declarations: [Declaration] = []
            var rules: [Rule] = []
            var buffer = ""
            var bufferLine: Int?
            func note() { if bufferLine == nil { bufferLine = currentLine } }
            while position < scalars.count {
                let character = scalars[position]
                switch character {
                case "\"", "'":
                    note()
                    skipString(character, into: &buffer)
                case "{":
                    let prelude = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
                    let line = bufferLine ?? currentLine
                    buffer = ""
                    bufferLine = nil
                    position += 1
                    let isAt = prelude.hasPrefix("@")
                    let inner = block(conditional: conditional || isAt)
                    var rule = Rule(prelude: prelude, line: line)
                    rule.declarations = inner.declarations
                    rule.rules = inner.rules
                    rule.conditional = conditional
                    rules.append(rule)
                case "}":
                    if let found = declaration(buffer, line: bufferLine ?? currentLine) { declarations.append(found) }
                    position += 1
                    return (declarations, rules)
                case ";":
                    let trimmed = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
                    if trimmed.hasPrefix("@") {
                        rules.append(Rule(prelude: trimmed, line: bufferLine ?? currentLine))
                    } else if let found = declaration(buffer, line: bufferLine ?? currentLine) {
                        declarations.append(found)
                    }
                    buffer = ""
                    bufferLine = nil
                    position += 1
                case "\n":
                    currentLine += 1
                    buffer.append(character)
                    position += 1
                default:
                    if !character.isWhitespace { note() }
                    buffer.append(character)
                    position += 1
                }
            }
            if let found = declaration(buffer, line: bufferLine ?? currentLine) { declarations.append(found) }
            return (declarations, rules)
        }
        let read = block(conditional: false)
        if inline {
            declarations = read.declarations
            if !read.rules.isEmpty {
                problems.append(Problem(line: firstLine, message: "a style attribute holds a rule"))
            }
        } else {
            rules = read.rules
            for found in read.declarations {
                problems.append(Problem(line: found.line, message: "a declaration outside any rule: \(found.property)"))
            }
        }
    }

    /// Every rule, nested ones too, in order.
    var allRules: [Rule] {
        func flat(_ rules: [Rule]) -> [Rule] { rules.flatMap { [$0] + flat($0.rules) } }
        return flat(rules)
    }

    // MARK: - Values

    /// `var(--westron-…)` names a value uses.
    static func references(_ value: String) -> [String] {
        matches(#"var\(\s*(--[A-Za-z0-9_-]+)"#, in: value, group: 1)
    }

    /// The text roles a declaration's value names, with the part: `heading.medium`'s `font-size`.
    static let roleParts = ["font-family", "font-size", "font-weight", "line-height", "letter-spacing"]

    /// What in a value is raw, each as written: a color (a hex, a color function, a named or a system color), a
    /// dimension (a number followed by any unit, in any case, but `fr`), a curve or a curve's keyword in a transition
    /// or an animation, for the properties of text a value that is not a token, and for a custom property of the
    /// page's own anything but tokens. The value's `var()` names are left out; a fallback after one is not. A file it
    /// loads, `url()`, is not here but in `loads`.
    static func rawValues(property: String, value: String) -> [String] {
        var rest = value.replacingOccurrences(
            of: #"var\(\s*--[A-Za-z0-9_-]+\s*,?"#, with: " ", options: .regularExpression)
        rest = rest.replacingOccurrences(of: #""[^"]*"|'[^']*'"#, with: " ", options: .regularExpression)
        rest = rest.replacingOccurrences(
            of: #"(url|image-set|src)\([^)]*\)"#, with: " ", options: [.regularExpression, .caseInsensitive])
        var found: [String] = []
        found += matches(#"#[0-9A-Fa-f]{3,8}\b"#, in: rest)
        found += matches(
            #"\b(rgba?|hsla?|hwb|lab|lch|oklab|oklch|color|color-mix|light-dark|cubic-bezier|steps|linear)\("#,
            in: rest.lowercased()
        ).map { $0 + "…)" }
        let dimension = #"(?<![A-Za-z0-9_.#-])[-+]?"# + number + #"([A-Za-z]+)(?![A-Za-z0-9_-])"#
        found += zip(matches(dimension, in: rest), matches(dimension, in: rest, group: 3)).filter { match, unit in
            guard unit.lowercased() != "fr" else { return false }
            return Double(match.dropLast(unit.count)).map { $0 != 0 } ?? true
        }.map(\.0)
        let words = Set(
            rest.lowercased().split(whereSeparator: { !($0.isLetter || $0 == "-") }).map(String.init))
        found += namedColors.union(systemColors).intersection(words).sorted()
        if motionProperties.contains(property) { found += curveKeywords.intersection(words).sorted() }
        if textProperties.contains(property) {
            let keywords: Set<String> = ["inherit", "initial", "unset", "revert", "revert-layer"]
            let left = rest.split(whereSeparator: { $0.isWhitespace || $0 == ")" || $0 == "," }).map(String.init)
                .filter { !keywords.contains($0.lowercased()) && $0 != "0" }
            if !left.isEmpty, found.isEmpty { found.append(left.joined(separator: " ")) }
        }
        if property.hasPrefix("--"), !property.hasPrefix("--westron-"), found.isEmpty {
            let left = value.replacingOccurrences(
                of: #"var\(\s*--[A-Za-z0-9_-]+\s*\)"#, with: " ", options: .regularExpression
            ).trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ",")))
            if !left.isEmpty { found.append(left) }
        }
        return found
    }

    /// A number as CSS writes it, with an exponent: `12`, `.5`, `1e1`.
    static let number = #"(\d+\.?\d*|\.\d+)([eE][-+]?\d+)?"#

    /// The files a value loads, `url(…)`, `image-set(…)`, `src(…)`, each as written.
    static func loads(_ value: String) -> [String] {
        let rest = value.replacingOccurrences(of: #""[^"]*"|'[^']*'"#, with: "\"\"", options: .regularExpression)
        return matches(#"(?i)\b(url|image-set|src)\("#, in: rest).map { $0 + "…)" }
    }

    /// Whether a value scales a token by a bare number in a math function, `calc(var(--westron-space-200) * 2)`:
    /// allowed, but no token holds the result, which the brief asks about.
    static func isScaled(_ value: String) -> Bool {
        let lowered = value.lowercased()
        guard ["calc(", "min(", "max(", "clamp("].contains(where: lowered.contains) else { return false }
        let rest = value.replacingOccurrences(
            of: #"var\(\s*--[A-Za-z0-9_-]+\s*,?"#, with: " ", options: .regularExpression)
        return !matches(#"(?<![A-Za-z0-9_.#-])[-+]?"# + number + #"(?![A-Za-z0-9_.%-])"#, in: rest).isEmpty
    }

    /// The properties of transitions and animations, whose curve keywords are raw.
    static let motionProperties: Set<String> = [
        "transition", "transition-timing-function", "animation", "animation-timing-function",
    ]
    static let curveKeywords: Set<String> = [
        "ease", "ease-in", "ease-out", "ease-in-out", "linear", "step-start", "step-end",
    ]

    /// CSS's system colors (CSS Color 4), and the deprecated ones browsers still draw, but `background` and `menu`,
    /// which a transition's value names as properties more often than as colors.
    static let systemColors: Set<String> = [
        "accentcolor", "accentcolortext", "activetext", "buttonborder", "buttonface", "buttontext", "canvas",
        "canvastext", "field", "fieldtext", "graytext", "highlight", "highlighttext", "linktext", "mark", "marktext",
        "selecteditem", "selecteditemtext", "visitedtext", "activeborder", "activecaption", "appworkspace",
        "buttonhighlight", "buttonshadow", "captiontext", "inactiveborder", "inactivecaption", "inactivecaptiontext",
        "infobackground", "infotext", "menutext", "scrollbar", "threeddarkshadow", "threedface", "threedhighlight",
        "threedlightshadow", "threedshadow", "window", "windowframe", "windowtext",
    ]

    /// The properties text sets only through a text role's tokens.
    static let textProperties: Set<String> = [
        "font", "font-family", "font-size", "font-weight", "line-height", "letter-spacing", "opacity",
    ]

    /// The properties a page may set on a westron component or part: where it stands, not what it draws.
    static let placementProperties: Set<String> = [
        "margin", "margin-top", "margin-right", "margin-bottom", "margin-left", "margin-block", "margin-inline",
        "margin-block-start", "margin-block-end", "margin-inline-start", "margin-inline-end", "align-self",
        "justify-self", "place-self", "grid-area", "grid-column", "grid-row", "grid-column-start", "grid-column-end",
        "grid-row-start", "grid-row-end", "flex", "flex-grow", "flex-shrink", "flex-basis", "order", "width",
        "min-width", "max-width",
    ]

    /// CSS's named colors (CSS Color 4), but `transparent` and `currentcolor`, which are not a value of the page's own.
    static let namedColors: Set<String> = [
        "aliceblue", "antiquewhite", "aqua", "aquamarine", "azure", "beige", "bisque", "black", "blanchedalmond",
        "blue", "blueviolet", "brown", "burlywood", "cadetblue", "chartreuse", "chocolate", "coral", "cornflowerblue",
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

    static func matches(_ pattern: String, in text: String, group: Int = 0) -> [String] {
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
        return expression.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap {
            Range($0.range(at: group), in: text).map { String(text[$0]) }
        }
    }

    // MARK: - Selectors

    /// The compound selector a selector's subject is, read simply: its element name, classes and attributes, and
    /// whether it holds a pseudo-class or pseudo-element (a state, which the brief does not apply).
    struct Subject: Equatable {
        var element: String?
        var classes: [String] = []
        var ids: [String] = []
        /// By name, the value an attribute selector requires, nil for presence (or for a test other than `=`).
        var attributes: [(name: String, value: String?)] = []
        var pseudo = false
        var universal = false

        static func == (lhs: Subject, rhs: Subject) -> Bool {
            lhs.element == rhs.element && lhs.classes == rhs.classes && lhs.ids == rhs.ids && lhs.pseudo == rhs.pseudo
                && lhs.attributes.map(\.name) == rhs.attributes.map(\.name)
                && lhs.attributes.map(\.value) == rhs.attributes.map(\.value)
        }

        /// Whether the subject could select the element, read conservatively: what the compound says of the element
        /// itself must hold, and everything else, its pseudo-classes, pseudo-elements, the compounds to its left and
        /// an attribute test other than `=`, is taken to hold. A compound of pseudo-classes alone (`:is(…)`, `&`)
        /// could select anything.
        func mayMatch(_ element: PrototypeHTML.Element) -> Bool {
            if let name = self.element, name != element.name { return false }
            let classes = Set(element.classes)
            guard self.classes.allSatisfy(classes.contains) else { return false }
            guard ids.allSatisfy({ element.attribute("id") == $0 }) else { return false }
            for attribute in attributes {
                guard let value = element.attribute(attribute.name) else { return false }
                if let wanted = attribute.value, wanted != value { return false }
            }
            return true
        }

        func matches(_ element: PrototypeHTML.Element) -> Bool {
            guard !pseudo else { return false }
            if let name = self.element, name != element.name { return false }
            let classes = Set(element.classes)
            guard self.classes.allSatisfy(classes.contains) else { return false }
            for attribute in attributes {
                guard let value = element.attribute(attribute.name) else { return false }
                if let wanted = attribute.value, wanted != value { return false }
            }
            return self.element != nil || !self.classes.isEmpty || !attributes.isEmpty || universal
        }
    }

    /// The selectors of a list, split at its top-level commas.
    static func selectors(_ list: String) -> [String] {
        var out: [String] = []
        var depth = 0
        var current = ""
        for character in list {
            if character == "(" || character == "[" { depth += 1 }
            if character == ")" || character == "]" { depth -= 1 }
            if character == ",", depth == 0 {
                out.append(current.trimmingCharacters(in: .whitespacesAndNewlines))
                current = ""
            } else {
                current.append(character)
            }
        }
        out.append(current.trimmingCharacters(in: .whitespacesAndNewlines))
        return out.filter { !$0.isEmpty }
    }

    /// Every compound of a selector, its subject last.
    static func compounds(_ selector: String) -> [String] {
        var out: [String] = []
        var depth = 0
        var current = ""
        for character in selector {
            if character == "(" || character == "[" { depth += 1 }
            if character == ")" || character == "]" { depth -= 1 }
            if depth == 0, character.isWhitespace || character == ">" || character == "+" || character == "~" {
                if !current.isEmpty { out.append(current) }
                current = ""
            } else {
                current.append(character)
            }
        }
        if !current.isEmpty { out.append(current) }
        return out
    }

    static func subject(_ selector: String) -> Subject {
        var subject = Subject()
        guard let compound = compounds(selector).last else { return subject }
        let characters = Array(compound)
        var index = 0
        func name() -> String {
            var out = ""
            while index < characters.count,
                characters[index].isLetter || characters[index].isNumber || characters[index] == "-"
                    || characters[index] == "_"
            {
                out.append(characters[index])
                index += 1
            }
            return out
        }
        while index < characters.count {
            switch characters[index] {
            case ".":
                index += 1
                subject.classes.append(name())
            case "#":
                index += 1
                subject.ids.append(name())
                subject.pseudo = true
            case "*":
                index += 1
                subject.universal = true
            case "[":
                var body = ""
                index += 1
                while index < characters.count, characters[index] != "]" {
                    body.append(characters[index])
                    index += 1
                }
                index += 1
                let parts = body.split(separator: "=", maxSplits: 1).map(String.init)
                var attribute = parts.first?.trimmingCharacters(in: .whitespaces) ?? ""
                var value = parts.count > 1 ? parts[1].trimmingCharacters(in: CharacterSet(charactersIn: "\"' ")) : nil
                if let last = attribute.last, "~^$*|".contains(last) {
                    subject.pseudo = true
                    attribute = String(attribute.dropLast()).trimmingCharacters(in: .whitespaces)
                    value = nil
                }
                subject.attributes.append((attribute.lowercased(), value))
            case ":":
                if String(characters[index...]).lowercased().hasPrefix(":root"), subject.element == nil {
                    subject.element = "html"
                }
                subject.pseudo = true
                index = characters.count
            default:
                let element = name()
                if element.isEmpty { index += 1 } else { subject.element = element.lowercased() }
            }
        }
        return subject
    }
}
