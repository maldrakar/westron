import Foundation

/// The HTML a prototype is written in (spec/prototypes/README.md, "The subset of HTML"), read without a dependency:
/// a strict subset of HTML, not the HTML standard's error-correcting parser.
///
/// - Comments and the doctype are skipped.
/// - A start tag's attributes are quoted with `"` or `'`, unquoted with no space or `>` in the value, or bare (`disabled`).
/// - The void elements (`<meta>`, `<link>`, `<input>`, `<br>`, `<hr>`, `<img>` and the rest of HTML's list) take no
///   end tag; any element may close itself with `/>`. Every other element has its end tag, written: nothing closes
///   implicitly, so `<p>` without `</p>` is a problem, not a paragraph the parser ends for you.
/// - `<script>`, `<style>`, `<textarea>` and `<title>` hold text up to their end tag.
/// - Character references: `&amp;`, `&lt;`, `&gt;`, `&quot;`, `&apos;`, `&nbsp;` and numeric ones (`&#8217;`,
///   `&#x2019;`); any other, `&hellip;`, is a problem. Write typographic characters as themselves, in UTF-8.
struct PrototypeHTML {
    final class Element {
        let name: String
        /// In the order written; a bare attribute's value is "".
        let attributes: [(name: String, value: String)]
        let line: Int
        var children: [Node] = []

        init(name: String, attributes: [(name: String, value: String)], line: Int) {
            self.name = name
            self.attributes = attributes
            self.line = line
        }

        func attribute(_ name: String) -> String? { attributes.first { $0.name == name }?.value }
        func has(_ name: String) -> Bool { attributes.contains { $0.name == name } }
        var classes: [String] {
            (attribute("class") ?? "").split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\n" }).map(String.init)
        }
        var elements: [Element] {
            children.compactMap { if case .element(let element) = $0 { element } else { nil } }
        }

        /// The text inside, every descendant's, whitespace collapsed; nothing of `<script>` or `<style>`.
        var text: String { Self.collapsed(rawText) }
        var rawText: String {
            guard name != "script", name != "style" else { return "" }
            return children.map { node in
                switch node {
                case .text(let text, _): text
                case .element(let element): " " + element.rawText + " "
                }
            }.joined()
        }
        /// The text of the element's own text nodes, collapsed.
        var ownText: String {
            Self.collapsed(
                children.map { if case .text(let text, _) = $0 { text } else { " " } }.joined())
        }

        static func collapsed(_ text: String) -> String {
            text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        }

        /// This element and every element inside it, in document order.
        var descendantsAndSelf: [Element] { [self] + elements.flatMap(\.descendantsAndSelf) }
    }

    enum Node {
        case element(Element)
        case text(String, line: Int)
    }

    struct Problem: Equatable {
        let line: Int
        let message: String
    }

    /// The document's top-level nodes; `<html>` among them in a whole page.
    var nodes: [Node] = []
    var problems: [Problem] = []

    static let voidElements: Set<String> = [
        "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr",
    ]
    static let rawTextElements: Set<String> = ["script", "style", "textarea", "title"]

    var elements: [Element] {
        nodes.flatMap { node -> [Element] in
            if case .element(let element) = node { return element.descendantsAndSelf }
            return []
        }
    }

    init(_ source: String) {
        let text = Array(source.unicodeScalars)
        var index = 0
        var line = 1
        var stack: [Element] = []
        var buffer = ""
        var bufferLine = 1

        func append(_ node: Node) {
            if let parent = stack.last { parent.children.append(node) } else { nodes.append(node) }
        }
        func decoded(_ text: String, line: Int) -> String {
            let read = Self.decode(text)
            for reference in read.unknown {
                problems.append(Problem(line: line, message: Self.unknownReference(reference)))
            }
            return read.text
        }
        func flush() {
            if !buffer.isEmpty { append(.text(decoded(buffer, line: bufferLine), line: bufferLine)) }
            buffer = ""
        }
        func starts(_ prefix: String, at position: Int, caseInsensitive: Bool = false) -> Bool {
            let scalars = Array(prefix.unicodeScalars)
            guard position + scalars.count <= text.count else { return false }
            for (offset, scalar) in scalars.enumerated() {
                let other = text[position + offset]
                if caseInsensitive {
                    if String(other).lowercased() != String(scalar).lowercased() { return false }
                } else if other != scalar {
                    return false
                }
            }
            return true
        }
        func advance(to end: Int) {
            while index < end && index < text.count {
                if text[index] == "\n" { line += 1 }
                index += 1
            }
        }
        func isNameCharacter(_ scalar: Unicode.Scalar) -> Bool {
            CharacterSet.alphanumerics.contains(scalar) || scalar == "-" || scalar == "_" || scalar == ":"
                || scalar == "."
        }
        func isSpace(_ scalar: Unicode.Scalar) -> Bool {
            scalar == " " || scalar == "\n" || scalar == "\t" || scalar == "\r"
        }

        while index < text.count {
            if text[index] != "<" {
                if buffer.isEmpty { bufferLine = line }
                buffer.unicodeScalars.append(text[index])
                advance(to: index + 1)
                continue
            }
            if starts("<!--", at: index) {
                flush()
                var end = index + 4
                while end < text.count && !starts("-->", at: end) { end += 1 }
                if end >= text.count { problems.append(Problem(line: line, message: "a comment has no end, -->")) }
                advance(to: min(end + 3, text.count))
                continue
            }
            if starts("<!", at: index) {
                flush()
                var end = index
                while end < text.count && text[end] != ">" { end += 1 }
                advance(to: min(end + 1, text.count))
                continue
            }
            if starts("</", at: index) {
                flush()
                let tagLine = line
                var end = index + 2
                var name = ""
                while end < text.count, isNameCharacter(text[end]) {
                    name.unicodeScalars.append(text[end])
                    end += 1
                }
                name = name.lowercased()
                while end < text.count && text[end] != ">" { end += 1 }
                advance(to: min(end + 1, text.count))
                if let position = stack.lastIndex(where: { $0.name == name }) {
                    for open in stack[(position + 1)...].reversed() {
                        problems.append(
                            Problem(
                                line: open.line,
                                message: "<\(open.name)> has no end tag before </\(name)> on line \(tagLine); "
                                    + "the subset closes nothing implicitly"))
                    }
                    stack.removeSubrange(position...)
                } else {
                    problems.append(Problem(line: tagLine, message: "</\(name)> closes no open element"))
                }
                continue
            }
            // A start tag, or a "<" that is text.
            guard index + 1 < text.count, CharacterSet.letters.contains(text[index + 1]) else {
                if buffer.isEmpty { bufferLine = line }
                buffer += "<"
                advance(to: index + 1)
                continue
            }
            flush()
            let tagLine = line
            var position = index + 1
            var name = ""
            while position < text.count, isNameCharacter(text[position]) {
                name.unicodeScalars.append(text[position])
                position += 1
            }
            name = name.lowercased()
            var attributes: [(name: String, value: String)] = []
            var selfClosing = false
            var closed = false
            while position < text.count {
                while position < text.count, isSpace(text[position]) { position += 1 }
                guard position < text.count else { break }
                if text[position] == ">" {
                    closed = true
                    position += 1
                    break
                }
                if starts("/>", at: position) {
                    selfClosing = true
                    closed = true
                    position += 2
                    break
                }
                var attribute = ""
                while position < text.count, !isSpace(text[position]), text[position] != "=", text[position] != ">",
                    !starts("/>", at: position)
                {
                    attribute.unicodeScalars.append(text[position])
                    position += 1
                }
                if attribute.isEmpty {
                    position += 1
                    continue
                }
                while position < text.count, isSpace(text[position]) { position += 1 }
                var value = ""
                if position < text.count, text[position] == "=" {
                    position += 1
                    while position < text.count, isSpace(text[position]) { position += 1 }
                    if position < text.count, text[position] == "\"" || text[position] == "'" {
                        let quote = text[position]
                        position += 1
                        while position < text.count, text[position] != quote {
                            value.unicodeScalars.append(text[position])
                            position += 1
                        }
                        position += 1
                    } else {
                        while position < text.count, !isSpace(text[position]), text[position] != ">" {
                            value.unicodeScalars.append(text[position])
                            position += 1
                        }
                    }
                }
                let attributeName = attribute.lowercased()
                if attributes.contains(where: { $0.name == attributeName }) {
                    problems.append(
                        Problem(line: tagLine, message: "<\(name)> has the attribute \(attributeName) twice"))
                }
                attributes.append((attributeName, decoded(value, line: tagLine)))
            }
            advance(to: position)
            if !closed { problems.append(Problem(line: tagLine, message: "<\(name) has no closing >")) }
            let element = Element(name: name, attributes: attributes, line: tagLine)
            append(.element(element))
            if selfClosing || Self.voidElements.contains(name) { continue }
            if Self.rawTextElements.contains(name) {
                var end = index
                while end < text.count && !starts("</\(name)", at: end, caseInsensitive: true) { end += 1 }
                let contentLine = line
                let content = String(String.UnicodeScalarView(text[index..<end]))
                element.children.append(
                    .text(
                        name == "script" || name == "style" ? content : decoded(content, line: contentLine),
                        line: contentLine))
                advance(to: end)
                if end >= text.count {
                    problems.append(Problem(line: tagLine, message: "<\(name)> has no end tag"))
                } else {
                    while index < text.count && text[index] != ">" { advance(to: index + 1) }
                    advance(to: index + 1)
                }
                continue
            }
            stack.append(element)
        }
        flush()
        for open in stack.reversed() {
            problems.append(
                Problem(line: open.line, message: "<\(open.name)> has no end tag; the subset closes nothing implicitly")
            )
        }
    }

    static let namedReferences: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{00A0}",
    ]

    /// Text with the character references of the subset replaced.
    static func decoded(_ text: String) -> String { decode(text).text }

    /// Text with the character references of the subset replaced, and the references it does not know, as written
    /// (`&hellip;`): each a problem, since a browser would draw a character the reader does not see.
    static func decode(_ text: String) -> (text: String, unknown: [String]) {
        guard text.contains("&") else { return (text, []) }
        var out = ""
        var unknown: [String] = []
        var rest = Substring(text)
        while let ampersand = rest.firstIndex(of: "&") {
            out += rest[..<ampersand]
            let after = rest[rest.index(after: ampersand)...]
            if let semicolon = after.firstIndex(of: ";"), after.distance(from: after.startIndex, to: semicolon) <= 32 {
                let name = after[..<semicolon]
                let isReference =
                    String(name).range(
                        of: #"^(#[0-9]+|#[xX][0-9A-Fa-f]+|[A-Za-z][A-Za-z0-9]*)$"#, options: .regularExpression) != nil
                var replacement: String?
                if name.hasPrefix("#x") || name.hasPrefix("#X") {
                    replacement = UInt32(name.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map { String($0) }
                } else if name.hasPrefix("#") {
                    replacement = UInt32(name.dropFirst()).flatMap(Unicode.Scalar.init).map { String($0) }
                } else {
                    replacement = namedReferences[String(name)]
                }
                if let replacement {
                    out += replacement
                    rest = after[after.index(after: semicolon)...]
                    continue
                }
                if isReference { unknown.append("&\(name);") }
            }
            out += "&"
            rest = after
        }
        return (out + rest, unknown)
    }

    static func unknownReference(_ reference: String) -> String {
        "\(reference) is not a character reference of the subset (&amp; &lt; &gt; &quot; &apos; &nbsp; and numeric "
            + "ones): write the character itself, in UTF-8"
    }
}
