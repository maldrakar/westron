import Foundation

/// The web catalog and the snapshot matrix's cells (#41, decisions/0020, point 4.1): static pages generated from the
/// contracts, which the web's tests open, check and photograph.
///
/// - Each contract with a hand-written cell (`WebMatrixCell`) gets a page per sheet of its snapshot matrix,
///   `catalog/<id>/<sheet id>.html`: the same combinations, sheets and sheet ids as Apple's generated matrix
///   (`SnapshotMatrix`), in the four themes, a section per theme under `data-theme`, columns the column axis and rows
///   rest and each state alone, the states forced through `data-westron-state`, `disabled` and the ARIA attribute, or,
///   in a contract with no states, the row axis's values at rest (Icon's glyphs).
///   A forbidden cell says which constraint leaves it out. The component's supplements get pages of their own, marked
///   "not a contract option".
/// - `catalog/index.html` links every page; `catalog/catalog.css` is the pages' own frame, in tokens.
/// - `tests/generated/matrix.json` gives the tests each page, each cell's options and state, and the token each of the
///   contract's bindings gives it, so the tests hold the hand-written CSS to the contract.
public struct WebCatalog: Generator {
    public let name = "catalog-web"
    public let directory: String
    public let schemaFile: String
    public let resolverFile: String
    public let registryFile: String

    public init(
        directory: String = ContractCheck.defaultDirectory, schemaFile: String = ContractSchema.defaultFile,
        resolverFile: String = TokenCheck.defaultResolver, registryFile: String = IconRegistry.defaultFile
    ) {
        self.directory = directory
        self.schemaFile = schemaFile
        self.resolverFile = resolverFile
        self.registryFile = registryFile
    }

    public static let catalogDirectory = "platforms/web/catalog"
    public static let testsDirectory = "platforms/web/tests/generated"
    public static let matrixFile = "\(testsDirectory)/matrix.json"
    /// The themes, in the order of the sections: decisions/0010's four, as `data-theme` names them.
    public static let themes = WebTokenModel.themes
    /// The text sizes the matrix is photographed at besides the default, in the light theme: the root font size a
    /// person sets in the browser, small and large (decisions/0020, point 4.1).
    public static let textSizes: [(name: String, rootFontSize: String)] = [
        ("root-12px", "12px"), ("root-32px", "32px"),
    ]

    public var ownedDirectories: [String] { [Self.catalogDirectory, Self.testsDirectory] }

    public func run() throws -> [GeneratedFile] {
        let read = try inputs()
        return try Self.files(for: read.inputs, tokens: read.tokens, icons: read.icons)
    }

    /// The catalog's pages, as `run` writes them: the site links each component's (decisions/0021, point 3.1).
    func pages() throws -> [Page] {
        let read = try inputs()
        return try Self.pages(for: read.inputs, tokens: read.tokens, icons: read.icons)
    }

    private func inputs() throws -> (
        inputs: [(contract: ComponentContract, source: String, document: JSON)], tokens: ContractTokens?,
        icons: [String]
    ) {
        let checked = try AppleComponents.checkedContracts(
            directory: directory, schemaFile: schemaFile, resolverFile: resolverFile)
        let icons = try IconRegistry.load(file: registryFile).icons.map(\.name)
        var inputs: [(contract: ComponentContract, source: String, document: JSON)] = []
        for (contract, source) in checked.contracts where WebMatrixCell.all[contract.id] != nil {
            let text = try String(contentsOfFile: source, encoding: .utf8)
            inputs.append((contract, source, try ContractYAML.parse(text, source: source)))
        }
        return (inputs, checked.tokens, icons)
    }

    /// One page of the catalog: a sheet of a component's matrix, or of one of its supplements.
    struct Page {
        let component: String
        let sheet: String
        let title: String
        let supplement: String?
        /// The supplement's note: what each cell draws.
        var note: String? = nil
        let columnAxis: String
        /// The axis down the rows, whose values `rows` then are; nil when the rows are rest and the states.
        let rowAxis: String?
        let columns: [String]
        let rows: [String?]
        /// By column, then by row.
        let cells: [[Cell]]

        var path: String { "\(component)/\(sheet).html" }
    }

    struct Cell {
        let options: [(name: String, value: String)]
        let state: String?
        /// The index of the constraint that leaves it out; nil when it is drawn.
        let excluded: Int?
        let tokens: [(name: String, value: String?)]
        let html: String
    }

    static func files(
        for inputs: [(contract: ComponentContract, source: String, document: JSON)], tokens: ContractTokens?,
        icons: [String]?
    ) throws -> [GeneratedFile] {
        let pages = try Self.pages(for: inputs, tokens: tokens, icons: icons)
        var files = pages.map { page in
            GeneratedFile(path: "\(catalogDirectory)/\(page.path)", contents: html(page))
        }
        files.append(GeneratedFile(path: "\(catalogDirectory)/index.html", contents: index(pages)))
        files.append(GeneratedFile(path: "\(catalogDirectory)/catalog.css", contents: stylesheet))
        files.append(GeneratedFile(path: matrixFile, contents: json(pages)))
        return files
    }

    /// Every page, each component's in the contracts' order.
    static func pages(
        for inputs: [(contract: ComponentContract, source: String, document: JSON)], tokens: ContractTokens?,
        icons: [String]?
    ) throws -> [Page] {
        var pages: [Page] = []
        for (contract, source, document) in inputs {
            guard let cell = WebMatrixCell.all[contract.id] else { continue }
            let matrix = try SnapshotMatrix(contract, source: source, tokens: tokens, icons: icons)
            let bindings = try WebBindings(document: document, contract: contract, source: source)
            pages += try Self.pages(matrix, contract: contract, bindings: bindings, cell: cell, source: source)
        }
        return pages
    }

    static func pages(
        _ matrix: SnapshotMatrix, contract: ComponentContract, bindings: WebBindings, cell: WebMatrixCell,
        source: String
    ) throws -> [Page] {
        guard let columnAxis = matrix.columnAxis,
            let columnIndex = matrix.axes.firstIndex(where: { $0.name == columnAxis })
        else {
            throw ContractProblem(source: source, place: "options", "the web catalog needs a column axis")
        }
        let rowIndex = matrix.rowAxis.flatMap { rowAxis in matrix.axes.firstIndex { $0.name == rowAxis } }
        let fixedAxes = matrix.axes.indices.filter { $0 != columnIndex && $0 != rowIndex }
        // A supplement's own rows are values of the row axis: a contract without one has rest and its states as
        // rows, which a supplement's rows would be drawn as.
        for supplement in cell.supplements {
            guard let rows = supplement.rows else { continue }
            guard let rowIndex else {
                throw ContractProblem(
                    source: source, place: "options",
                    "the web supplement \(supplement.id) has rows of its own, but the matrix has no row axis: its "
                        + "rows are rest and the states")
            }
            for row in rows where !matrix.axes[rowIndex].values.contains(row) {
                throw ContractProblem(
                    source: source, place: "options",
                    "the web supplement \(supplement.id) has the row \(row), not a value of the row axis "
                        + matrix.axes[rowIndex].name)
            }
        }
        var contractPages: [Page] = []
        var supplementPages: [Page] = []
        for sheet in matrix.sheets {
            var fixed: [String: String] = [:]
            for (index, value) in zip(fixedAxes, sheet.fixed) { fixed[matrix.axes[index].name] = value }
            let titleParts = zip(fixedAxes, sheet.fixed).filter { matrix.axes[$0.0].unnamed != $0.1 }
                .map { "\(matrix.axes[$0.0].name) \($0.1)" }
            func page(supplement: WebMatrixCell.Supplement?) -> Page {
                // A supplement of its own rows draws them in place of the sheet's, on one page for the sheets that
                // split the rows.
                let rows = supplement?.rows.map { $0.map { Optional($0) } } ?? sheet.rows
                let sheetID =
                    supplement?.rows == nil
                    ? sheet.id
                    : sheet.id.replacingOccurrences(of: "_rows-[0-9]+$", with: "", options: .regularExpression)
                // With a row axis a row is one of its values at rest; otherwise it is rest or a state.
                let cells = sheet.columns.map { column in
                    rows.map { row in
                        let rowValue = rowIndex.map { (index: $0, value: row ?? "") }
                        let state = rowIndex == nil ? row : nil
                        let values = SnapshotMatrix.values(sheet.fixed, column: (columnIndex, column), row: rowValue)
                        let options = zip(matrix.axes, values).map { (name: $0.name, value: $1) }
                        let byName = Dictionary(uniqueKeysWithValues: options.map { ($0.name, $0.value) })
                        let excluded = matrix.excluded.first { $0.values == values }?.constraint
                        return Cell(
                            options: options, state: state, excluded: excluded,
                            tokens: bindings.resolve(options: byName, state: state),
                            html: excluded == nil ? cell.html(byName, state, supplement?.id) : "")
                    }
                }
                let title = ([contract.id] + (supplement.map { [$0.title] } ?? []) + titleParts)
                    .joined(separator: " · ")
                return Page(
                    component: contract.id, sheet: supplement.map { "\($0.id)_\(sheetID)" } ?? sheet.id,
                    title: title, supplement: supplement?.id, note: supplement?.note, columnAxis: columnAxis,
                    rowAxis: matrix.rowAxis,
                    columns: sheet.columns, rows: rows, cells: cells)
            }
            contractPages.append(page(supplement: nil))
            for supplement in cell.supplements where supplement.applies(fixed) {
                let drawn = page(supplement: supplement)
                if !supplementPages.contains(where: { $0.sheet == drawn.sheet }) { supplementPages.append(drawn) }
            }
        }
        return contractPages + supplementPages
    }

    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }

    static func header(title: String, root: String) -> String {
        """
        <!doctype html>
        <!-- Generated from the contracts by `tools/westron generate`. Do not edit (platforms/web/README.md). -->
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>\(escape(title))</title>
        <link rel="stylesheet" href="\(root)../dist/westron.css">
        <link rel="stylesheet" href="\(root)catalog.css">
        <script src="\(root)../dist/westron.js"></script>
        </head>
        """
    }

    static func html(_ page: Page) -> String {
        var lines = [
            header(title: "\(page.title) · westron catalog", root: "../"),
            "<body>",
            "<nav class=\"catalog-nav\" aria-label=\"Catalog\"><a href=\"../index.html\">westron catalog</a></nav>",
            "<main>",
            "<h1>\(escape(page.title))</h1>",
        ]
        for theme in themes {
            let id = "sheet-\(theme)"
            lines.append(
                "<section class=\"catalog-sheet\" data-theme=\"\(theme)\" aria-labelledby=\"\(id)\">")
            lines.append("<h2 id=\"\(id)\">\(escape(page.title)) · \(theme)</h2>")
            if page.supplement != nil {
                lines.append("<p class=\"catalog-badge\">Not a contract option</p>")
            }
            // How the page sets its rows' states: the forced ones and the native attributes it uses.
            let setters =
                ["data-westron-state"]
                + [
                    ("checked", "checked"), ("disabled", "disabled"), ("loading", "aria-busy"),
                    ("expanded", "aria-expanded"), ("selected", "aria-current"), ("chosen", "aria-checked"),
                    ("dropTarget", "data-drop-target"),
                ]
                .filter { page.rows.contains($0.0) }.map(\.1)
            let rows =
                page.rowAxis.map { "rows are \(escape($0)), each at rest" }
                ?? (page.rows == [nil]
                    ? "at rest"
                    : "rows are rest and each state alone, forced through "
                        + ContextMarkdown.list(setters))
            lines.append(
                "<p class=\"catalog-note\">Snapshot matrix from the contract: columns are \(escape(page.columnAxis)), "
                    + "\(rows).</p>")
            if let note = page.note { lines.append("<p class=\"catalog-note\">\(escape(note))</p>") }
            if page.rows.contains("focus") {
                lines.append(
                    "<p class=\"catalog-note\">No token binding depends on focus; on the web westron draws its focus "
                        + "ring there, an outline in focusRing.color and focusRing.width.</p>")
            }
            lines.append("<table class=\"catalog-matrix\">")
            lines.append(
                "<thead><tr><td></td>"
                    + page.columns.map { "<th scope=\"col\">\(escape($0))</th>" }.joined() + "</tr></thead>")
            lines.append("<tbody>")
            for (rowIndex, row) in page.rows.enumerated() {
                let name = row ?? "rest"
                var line = "<tr><th scope=\"row\">\(escape(name))</th>"
                for (columnIndex, column) in page.columns.enumerated() {
                    let cell = page.cells[columnIndex][rowIndex]
                    let content =
                        cell.excluded.map { "<span class=\"catalog-excluded\">excluded: constraints[\($0)]</span>" }
                        ?? themed(cell.html, theme: theme)
                    line += "<td data-column=\"\(escape(column))\" data-row=\"\(escape(name))\">\(content)</td>"
                }
                lines.append(line + "</tr>")
            }
            lines += ["</tbody>", "</table>", "</section>"]
        }
        lines += ["</main>", "</body>", "</html>"]
        return lines.joined(separator: "\n") + "\n"
    }

    /// A cell's markup in the section of one theme: each id it declares or names (`id`, `for`, `aria-controls`,
    /// `aria-labelledby`, `aria-describedby`) prefixed with the theme, so that the four sections of a page hold four
    /// sets of ids and a name or a toggle reaches its own section's element.
    static func themed(_ html: String, theme: String) -> String {
        let pattern = try! NSRegularExpression(
            pattern: #"( (?:id|for|aria-controls|aria-labelledby|aria-describedby)=")([^"]*)""#)
        let text = html as NSString
        var out = ""
        var last = 0
        for match in pattern.matches(in: html, range: NSRange(location: 0, length: text.length)) {
            out += text.substring(with: NSRange(location: last, length: match.range.location - last))
            let ids = text.substring(with: match.range(at: 2)).split(separator: " ").map { "\(theme)-\($0)" }
            out += text.substring(with: match.range(at: 1)) + ids.joined(separator: " ") + "\""
            last = match.range.location + match.range.length
        }
        return out + text.substring(from: last)
    }

    static func index(_ pages: [Page]) -> String {
        var lines = [
            header(title: "westron catalog", root: ""),
            "<body>",
            "<main>",
            "<h1>westron catalog</h1>",
            "<p class=\"catalog-note\">Generated from the contracts in spec/components/. Each page is a sheet of a "
                + "component's snapshot matrix in the four themes; a supplement draws what no contract option sets.</p>",
        ]
        var components: [String] = []
        for page in pages where !components.contains(page.component) { components.append(page.component) }
        for component in components {
            lines.append("<section aria-labelledby=\"component-\(component)\">")
            lines.append("<h2 id=\"component-\(component)\">\(escape(component))</h2>")
            for (heading, supplement) in [("Snapshot matrix", false), ("Not a contract option", true)] {
                let listed = pages.filter { $0.component == component && ($0.supplement != nil) == supplement }
                guard !listed.isEmpty else { continue }
                lines.append("<h3>\(heading)</h3>")
                lines.append("<ul>")
                for page in listed {
                    lines.append("<li><a href=\"\(escape(page.path))\">\(escape(page.title))</a></li>")
                }
                lines.append("</ul>")
            }
            lines.append("</section>")
        }
        lines += ["</main>", "</body>", "</html>"]
        return lines.joined(separator: "\n") + "\n"
    }

    static func jsonString(_ text: String) -> String {
        var result = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": result += "\\\""
            case "\\": result += "\\\\"
            case "\n": result += "\\n"
            case _ where scalar.value < 0x20: result += String(format: "\\u%04x", scalar.value)
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result + "\""
    }

    static func json(_ pages: [Page]) -> String {
        func string(_ value: String?) -> String { value.map(jsonString) ?? "null" }
        func object(_ pairs: [(String, String)]) -> String {
            "{" + pairs.map { "\(jsonString($0.0)): \($0.1)" }.joined(separator: ", ") + "}"
        }
        var lines = [
            "{",
            "  \"generated\": \"Generated from the contracts by `tools/westron generate`. Do not edit.\",",
            "  \"themes\": [" + themes.map(jsonString).joined(separator: ", ") + "],",
            "  \"textSizes\": ["
                + textSizes.map {
                    object([("name", jsonString($0.name)), ("rootFontSize", jsonString($0.rootFontSize))])
                }
                .joined(separator: ", ") + "],",
            "  \"pages\": [",
        ]
        for (pageIndex, page) in pages.enumerated() {
            lines.append("    {")
            lines.append("      \"component\": \(jsonString(page.component)),")
            lines.append("      \"sheet\": \(jsonString(page.sheet)),")
            lines.append("      \"path\": \(jsonString("catalog/" + page.path)),")
            lines.append("      \"title\": \(jsonString(page.title)),")
            lines.append("      \"supplement\": \(string(page.supplement)),")
            lines.append("      \"cells\": [")
            var cells: [String] = []
            for (columnIndex, column) in page.columns.enumerated() {
                for (rowIndex, row) in page.rows.enumerated() {
                    let cell = page.cells[columnIndex][rowIndex]
                    cells.append(
                        "        "
                            + object([
                                ("column", jsonString(column)), ("row", jsonString(row ?? "rest")),
                                ("state", string(cell.state)),
                                ("excluded", cell.excluded.map(String.init) ?? "null"),
                                ("options", object(cell.options.map { ($0.name, jsonString($0.value)) })),
                                ("tokens", object(cell.tokens.map { ($0.name, string($0.value)) })),
                            ]))
                }
            }
            lines.append(cells.joined(separator: ",\n"))
            lines.append("      ]")
            lines.append(pageIndex == pages.count - 1 ? "    }" : "    },")
        }
        lines += ["  ]", "}"]
        return lines.joined(separator: "\n") + "\n"
    }

    /// The catalog pages' own frame: the page, the sheet's notes, its table; tokens only.
    static let stylesheet = """
        /* Generated by `tools/westron generate` (WebCatalog). Do not edit. The catalog's frame, not westron's library. */

        body {
          margin: 0;
          font-family: var(--westron-typography-body-regular-font-family);
          font-size: var(--westron-typography-body-regular-font-size);
          font-weight: var(--westron-typography-body-regular-font-weight);
          line-height: var(--westron-typography-body-regular-line-height);
        }

        main,
        .catalog-nav {
          padding: var(--westron-space-300);
        }

        .catalog-nav {
          padding-block-end: 0;
          font-size: var(--westron-typography-subheadline-regular-font-size);
        }

        a {
          color: var(--westron-color-text-accent);
        }

        li > a {
          display: inline-block;
          min-block-size: var(--westron-size-target-minimum);
        }

        h1 {
          margin-block: 0 var(--westron-space-300);
          font-family: var(--westron-typography-heading-medium-font-family);
          font-size: var(--westron-typography-heading-medium-font-size);
          font-weight: var(--westron-typography-heading-medium-font-weight);
          line-height: var(--westron-typography-heading-medium-line-height);
          letter-spacing: var(--westron-typography-heading-medium-letter-spacing);
        }

        /* The frame's headings, not a cell's: a labelled Rule is a heading the sample draws (rule.css). */
        h2:not(td *),
        h3:not(td *) {
          margin-block: var(--westron-space-200) var(--westron-space-50);
          font-family: var(--westron-typography-heading-small-font-family);
          font-size: var(--westron-typography-heading-small-font-size);
          font-weight: var(--westron-typography-heading-small-font-weight);
          line-height: var(--westron-typography-heading-small-line-height);
          letter-spacing: var(--westron-typography-heading-small-letter-spacing);
        }

        /*
         * A section is a picture of its own: nothing inside paints outside it, and below the last row there is room for
         * the whole of shadow.overlay, which a floating button casts 44 px down. It is never narrower than the least
         * its content takes, a table's columns at their narrowest, so that a sheet wider than the page at a large root
         * font size widens its section past the page rather than being cut by its clip (matrix.spec.mjs holds both).
         */
        .catalog-sheet {
          display: flow-root;
          min-inline-size: min-content;
          padding: var(--westron-space-300);
          padding-block-end: var(--westron-space-600);
          isolation: isolate;
          overflow: clip;
        }

        .catalog-sheet h2 {
          margin-block-start: 0;
        }

        .catalog-note,
        .catalog-badge {
          margin-block: 0 var(--westron-space-50);
          color: var(--westron-color-text-secondary);
          font-family: var(--westron-typography-subheadline-regular-font-family);
          font-size: var(--westron-typography-subheadline-regular-font-size);
          line-height: var(--westron-typography-subheadline-regular-line-height);
        }

        .catalog-badge {
          display: inline-block;
          padding-inline: var(--westron-space-100);
          border-radius: var(--westron-radius-50);
          color: var(--westron-color-status-warning-text);
          background-color: var(--westron-color-status-warning-background);
          font-weight: var(--westron-typography-subheadline-strong-font-weight);
        }

        .catalog-matrix {
          margin-block-start: var(--westron-space-200);
          border-collapse: separate;
          border-spacing: var(--westron-space-300) var(--westron-space-100);
          margin-inline-start: calc(-1 * var(--westron-space-300));
        }

        .catalog-matrix th {
          text-align: start;
          vertical-align: middle;
        }

        .catalog-matrix th[scope="col"] {
          font-family: var(--westron-typography-code-regular-font-family);
          font-size: var(--westron-typography-code-regular-font-size);
          font-weight: var(--westron-typography-code-regular-font-weight);
        }

        .catalog-matrix th[scope="row"] {
          color: var(--westron-color-text-secondary);
          font-size: var(--westron-typography-subheadline-medium-font-size);
          font-weight: var(--westron-typography-subheadline-medium-font-weight);
        }

        .catalog-matrix td {
          vertical-align: middle;
        }

        .catalog-excluded {
          color: var(--westron-color-text-secondary);
          font-size: var(--westron-typography-footnote-regular-font-size);
        }

        """
}
