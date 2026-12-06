import Foundation
import Markdown

/// Markdown to HTML for westron's site (decisions/0021, point 3.1), with swift-markdown's CommonMark and GFM parser.
///
/// One renderer renders every document of a page, so that the ids it gives the headings, GitHub's slugs, are unique on
/// the page. A relative link goes through `link`, which gives the page's own target or nil, and nil writes the link's
/// text alone, as the agent context writes a link to the rest of the repository. An HTML comment, the generated notice
/// of a source, is left out; any other raw HTML is written as text, escaped, so that no source writes markup into a
/// page. Typography is left as written: no curled quotes and no dashes made of `--`, which would change a custom
/// property's name in prose. Prose that is not Markdown, the contracts', is escaped before it gets here
/// (`Site.prose`).
final class SiteMarkdown {
    /// The target a relative link takes on the page, `../tokens/color.html#…`; nil writes its text alone.
    var link: (String) -> String? = { _ in nil }
    /// The target and the title of a code span that names a file the site has a page of, `../tokens/typography.md`:
    /// the link shows the page's title, not the path; nil leaves it code alone.
    var codeLink: (String) -> (target: String, title: String)? = { _ in nil }
    /// HTML written before the content of a list item or a body row of a table whose first inline is this code span:
    /// a swatch before a color token, a glyph before an icon's name.
    var decorate: (String) -> String? = { _ in nil }
    /// Added to every heading's level: a document rendered inside a page's section starts one level down.
    var headingOffset = 0

    private var ids: Set<String> = []
    /// What a list item puts before the words of its first paragraph.
    private var pendingPrefix: String?

    /// Every id the renderer gave, and those the page claims for itself.
    var usedIDs: Set<String> { ids }

    /// Claims an id the page writes itself, so that no heading takes it; returns it.
    @discardableResult
    func claim(_ id: String) -> String {
        ids.insert(id)
        return id
    }

    func render(_ markdown: String) -> String {
        let document = Document(parsing: markdown, options: [.disableSmartOpts])
        return document.children.map(block).joined()
    }

    // MARK: - Blocks

    private func block(_ markup: Markup) -> String {
        switch markup {
        case let heading as Heading:
            let level = min(6, max(1, heading.level + headingOffset))
            let id = slug(plainText(heading))
            return "<h\(level) id=\"\(id)\">\(inlines(heading))</h\(level)>\n"
        case let paragraph as Paragraph:
            let prefix = pendingPrefix ?? ""
            pendingPrefix = nil
            return "<p>\(prefix)\(inlines(paragraph))</p>\n"
        case let code as CodeBlock:
            let language = code.language.map { " class=\"language-\(Self.escape($0))\"" } ?? ""
            return "<pre><code\(language)>\(Self.escape(code.code))</code></pre>\n"
        case let quote as BlockQuote:
            return "<blockquote>\n" + quote.children.map(block).joined() + "</blockquote>\n"
        case let list as UnorderedList:
            return "<ul>\n" + list.children.map(block).joined() + "</ul>\n"
        case let list as OrderedList:
            let start = list.startIndex == 1 ? "" : " start=\"\(list.startIndex)\""
            return "<ol\(start)>\n" + list.children.map(block).joined() + "</ol>\n"
        case let item as ListItem:
            // The decoration and a task's box go inside the item's first paragraph, on the line of its words.
            let check = item.checkbox.map { "<input type=\"checkbox\" disabled\($0 == .checked ? " checked" : "")> " }
            let prefix = (firstCode(item.child(at: 0)).flatMap(decorate) ?? "") + (check ?? "")
            if item.child(at: 0) is Paragraph, !prefix.isEmpty {
                pendingPrefix = prefix
                return "<li>" + item.children.map(block).joined() + "</li>\n"
            }
            return "<li>" + prefix + item.children.map(block).joined() + "</li>\n"
        case let table as Table:
            return self.table(table)
        case is ThematicBreak:
            return "<hr>\n"
        case let html as HTMLBlock:
            let raw = html.rawHTML.trimmingCharacters(in: .whitespacesAndNewlines)
            return raw.hasPrefix("<!--") && raw.hasSuffix("-->") ? "" : "<p>\(Self.escape(raw))</p>\n"
        default:
            return markup.children.map(block).joined()
        }
    }

    private func table(_ table: Table) -> String {
        let alignments = table.columnAlignments
        func cell(_ cell: Table.Cell, index: Int, tag: String, prefix: String = "") -> String {
            var attributes = ""
            if index < alignments.count, let alignment = alignments[index] {
                let value =
                    switch alignment {
                    case .left: "start"
                    case .center: "center"
                    case .right: "end"
                    }
                attributes += " style=\"text-align: \(value)\""
            }
            if tag == "th" { attributes += " scope=\"col\"" }
            if cell.colspan > 1 { attributes += " colspan=\"\(cell.colspan)\"" }
            return "<\(tag)\(attributes)>\(prefix)\(inlines(cell))</\(tag)>"
        }
        var out = "<div class=\"site-table\"><table>\n<thead>\n<tr>"
        for (index, head) in table.head.cells.enumerated() { out += cell(head, index: index, tag: "th") }
        out += "</tr>\n</thead>\n<tbody>\n"
        for row in table.body.rows {
            out += "<tr>"
            for (index, body) in row.cells.enumerated() {
                let prefix = index == 0 ? (firstCode(body).flatMap(decorate) ?? "") : ""
                out += cell(body, index: index, tag: "td", prefix: prefix)
            }
            out += "</tr>\n"
        }
        return out + "</tbody>\n</table></div>\n"
    }

    /// The code span a block or a cell starts with, `color.text.primary`.
    private func firstCode(_ markup: Markup?) -> String? {
        guard let markup else { return nil }
        if let code = markup as? InlineCode { return code.code }
        return firstCode(markup.child(at: 0))
    }

    // MARK: - Inlines

    private func inlines(_ markup: Markup) -> String { markup.children.map(inline).joined() }

    private func inline(_ markup: Markup) -> String {
        switch markup {
        case let text as Markdown.Text:
            return Self.escape(text.string)
        case let code as InlineCode:
            // A code span that names a file the page links, `../tokens/typography.md`, as the context writes them.
            if !(code.parent is Markdown.Link), let link = codeLink(code.code) {
                return "<a href=\"\(Self.escape(link.target))\">\(Self.escape(link.title))</a>"
            }
            return "<code>\(Self.escape(code.code))</code>"
        case let emphasis as Emphasis:
            return "<em>\(inlines(emphasis))</em>"
        case let strong as Strong:
            return "<strong>\(inlines(strong))</strong>"
        case let strikethrough as Strikethrough:
            return "<del>\(inlines(strikethrough))</del>"
        case is SoftBreak:
            return "\n"
        case is LineBreak:
            return "<br>\n"
        case let html as InlineHTML:
            return html.rawHTML.hasPrefix("<!--") ? "" : Self.escape(html.rawHTML)
        case let link as Markdown.Link:
            guard let destination = link.destination, let target = target(destination) else {
                return inlines(link)
            }
            return "<a href=\"\(Self.escape(target))\">\(inlines(link))</a>"
        case let image as Markdown.Image:
            guard let source = image.source, let target = target(source) else { return Self.escape(plainText(image)) }
            return "<img src=\"\(Self.escape(target))\" alt=\"\(Self.escape(plainText(image)))\">"
        default:
            return inlines(markup)
        }
    }

    /// An external or same-page target as written; a relative one as `link` gives it.
    private func target(_ destination: String) -> String? {
        if Self.isExternal(destination) || destination.hasPrefix("#") { return destination }
        return link(destination)
    }

    static func isExternal(_ target: String) -> Bool {
        target.contains("://") || target.hasPrefix("mailto:")
    }

    // MARK: - Text

    func plainText(_ markup: Markup) -> String {
        switch markup {
        case let text as Markdown.Text: text.string
        case let code as InlineCode: code.code
        case is SoftBreak, is LineBreak: " "
        default: markup.children.map(plainText).joined()
        }
    }

    /// GitHub's slug of a heading, unique on the page: lower case, letters, digits, `-` and `_` kept, spaces made
    /// `-`, the rest dropped; a second one takes `-1`.
    func slug(_ text: String) -> String {
        var base = ""
        for character in text.lowercased() {
            if character.isLetter || character.isNumber || character == "-" || character == "_" {
                base.append(character)
            } else if character == " " {
                base.append("-")
            }
        }
        if base.isEmpty { base = "section" }
        var id = base
        var index = 1
        while ids.contains(id) {
            id = "\(base)-\(index)"
            index += 1
        }
        ids.insert(id)
        return id
    }

    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
}
