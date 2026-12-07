import Foundation
import Testing

@testable import WestronTools

private func path(_ relative: String) -> String { repositoryRoot.appendingPathComponent(relative).path }

@Suite("Web icons, library and catalog generators")
struct WebLibraryTests {
    @Test("are registered after the web tokens")
    func registered() {
        let names = Generate.generators.map(\.name)
        let tokens = try! #require(names.firstIndex(of: "tokens-web"))
        for name in ["icons-web", "library-web", "catalog-web"] {
            let index = try! #require(names.firstIndex(of: name))
            #expect(index > tokens)
        }
    }

    @Test("names a glyph's property in kebab case and writes its SVG as a one-line data URI")
    func glyphNames() {
        #expect(WebIcons.kebab("xmarkCircleFill") == "xmark-circle-fill")
        #expect(WebIcons.propertyName("check") == "--westron-glyph-check")
        let uri = WebIcons.dataURI("<svg fill=\"#000\">\n  <path d=\"M0 0\"/>\n</svg>")
        #expect(uri == "data:image/svg+xml,%3Csvg fill='%23000'%3E %3Cpath d='M0 0'/%3E %3C/svg%3E")
    }

    @Test("draws the default for a name without a glyph, and names those for #42")
    func iconsStylesheet() throws {
        let css = try WebIcons.stylesheet(
            names: ["bullets", "check", "trash"], fallback: "bullets",
            glyphs: ["bullets": "<svg/>", "check": "<svg/>"], notice: ["notice line"], sources: ("icons.yaml", "web"))
        #expect(css.contains("/*!\n * notice line\n */"))
        #expect(css.contains("QUESTION FOR #42"))
        #expect(css.contains(" *   trash\n"))
        #expect(css.contains("--westron-glyph-check: url(\"data:image/svg+xml,%3Csvg/%3E\");"))
        // Icon and IconTile take the glyph by one property, which each draws its own way.
        let carriers = ":is(.westron-icon, .westron-icon-tile)"
        #expect(css.contains("\(carriers)[data-glyph] {\n    --_westron-icon-glyph: var(--westron-glyph-bullets);"))
        #expect(css.contains("\(carriers)[data-glyph=\"check\"]"))
        #expect(css.contains(".westron-icon[data-glyph] {\n    background-color: currentColor;"))
        #expect(!css.contains("data-glyph=\"trash\""))
        #expect(
            css.contains(
                ".westron-icon {\n    display: inline-block;\n    flex: none;\n    inline-size: 1em;\n    block-size: 1em;\n  }"
            ))
        #expect(css.contains("    background-color: currentColor;\n    mask:"))
        #expect(css.contains("background-color: CanvasText;"))
        #expect(throws: WebIcons.Failure.self) {
            try WebIcons.stylesheet(
                names: ["check"], fallback: "bullets", glyphs: [:], notice: [], sources: ("a", "b"))
        }
    }

    @Test("a glyph draws in currentColor alone on the 24-unit grid, with nothing that runs or loads")
    func glyphProblems() {
        let root = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\""
        #expect(WebIcons.problems(in: root + " fill=\"currentColor\"><path d=\"M0 0h1\"/></svg>\n").isEmpty)
        #expect(WebIcons.problems(in: root + " fill=\"none\" stroke=\"currentColor\"><path d=\"M0 0\"/></svg>").isEmpty)
        #expect(WebIcons.problems(in: root + " fill=\"currentcolor\"><path d=\"M0 0\"/></svg>").isEmpty)
        let bad = [
            root + " fill=\"#000\"><path d=\"M0 0\"/></svg>",
            root + "><path stroke='red' d=\"M0 0\"/></svg>",
            root + "><script>alert(1)</script></svg>",
            root + "><path onclick=\"x()\" d=\"M0 0\"/></svg>",
            root + "><use href=\"https://example.com/a.svg#b\"/></svg>",
            root + "><path style=\"fill: blue\" d=\"M0 0\"/></svg>",
            root + "><path fill=\"url(#g)\" d=\"M0 0\"/></svg>",
            root + "><image xlink:href=\"a.png\"/></svg>",
            root + "><x:script xmlns:x=\"http://www.w3.org/2000/svg\">alert(1)</x:script></svg>",
            root + "><x:style xmlns:x=\"http://www.w3.org/2000/svg\">path { fill: red }</x:style></svg>",
            root + "><path clip-path=\"URL(#c)\" d=\"M0 0\"/></svg>",
            root + "><path d=\"M0 0\"><animate attributeName=\"fill\" to=\"#f00\"/></path></svg>",
            root + "><path d=\"M0 0\"><set attributeName=\"href\" to=\"https://example.com/\"/></path></svg>",
            root + "><use href=\"#a\"/></svg>",
            "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 16 16\"><path d=\"M0 0\"/></svg>",
            "<path d=\"M0 0\"/>",
        ]
        for svg in bad { #expect(!WebIcons.problems(in: svg).isEmpty, "\(svg)") }
    }

    @Test(
        "reads the repository's glyphs and their sources; a glyph no registry icon names, or of an unknown set, fails")
    func iconsRun() throws {
        let files = try WebIcons(registryFile: path(IconRegistry.defaultFile), glyphDirectory: path("spec/icons/web"))
            .run()
        #expect(files.map(\.path) == [WebIcons.cssFile])
        #expect(files[0].contents.contains("--westron-glyph-xmark-circle-fill"))
        #expect(files[0].contents.contains("  check: Lucide "))
        #expect(
            files[0].contents.contains(
                "  xmarkCircleFill: Tabler Icons 3.55.0 (@tabler/icons), \"circle-x, filled\", https://tabler.io/icons, "
                    + "MIT\n"))
        #expect(
            files[0].contents.contains(
                "  bag: Lucide 1.88.0 (lucide-static), \"shopping-bag\", https://lucide.dev, ISC; derived from Feather, "
                    + "MIT\n"))
        #expect(files[0].contents.contains("dist/licenses/LICENSE-lucide.txt, LICENSE-tabler.txt"))
        // Every name of the registry has its glyph but `list`, which neither Lucide nor Tabler draws as the registry
        // says (decisions/0011, note of 2026-12-06), and whose web the registry gives as none; it draws the default.
        let registry = try IconRegistry.load(file: path(IconRegistry.defaultFile))
        let glyphs = try WebIcons(registryFile: path(IconRegistry.defaultFile), glyphDirectory: path("spec/icons/web"))
            .load()
        #expect(Set(registry.icons.map(\.name)).subtracting(glyphs.svgs.keys) == ["list"])
        for (name, svg) in glyphs.svgs {
            #expect(WebIcons.problems(in: svg).isEmpty, "\(name)")
            #expect(
                files[0].contents.contains(":is(.westron-icon, .westron-icon-tile)[data-glyph=\"\(name)\"]")
                    || name == registry.fallback)
        }
        #expect(files[0].contents.contains(" *   list\n"))
        let unsourced = FileManager.default.temporaryDirectory.appendingPathComponent("westron-web-icons-\(UUID())")
        try FileManager.default.createDirectory(at: unsourced, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: unsourced) }
        try "<svg/>".write(to: unsourced.appendingPathComponent("bullets.svg"), atomically: true, encoding: .utf8)
        try #"{"sets": {}, "notes": {}}"#.write(
            to: unsourced.appendingPathComponent(WebIcons.sourcesFile), atomically: true, encoding: .utf8)
        #expect(throws: WebIcons.Failure.self) {
            try WebIcons(registryFile: path(IconRegistry.defaultFile), glyphDirectory: unsourced.path).run()
        }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("westron-web-icons-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try "<svg/>".write(to: directory.appendingPathComponent("bullets.svg"), atomically: true, encoding: .utf8)
        try "<svg/>".write(to: directory.appendingPathComponent("noSuchIcon.svg"), atomically: true, encoding: .utf8)
        #expect(throws: WebIcons.Failure.self) {
            try WebIcons(registryFile: path(IconRegistry.defaultFile), glyphDirectory: directory.path).run()
        }
    }

    @Test("puts the layer order first, then each part under its path")
    func libraryStylesheet() {
        let css = WebLibrary.stylesheet(
            [("a.css", "a {}"), ("b.css", "b {}\n")], licenses: [("Lucide", "LICENSE-lucide.txt")])
        #expect(css.contains("/*!\n * westron's stylesheet contains third-party material"))
        #expect(css.contains("licenses/LICENSE-lucide.txt"))
        let afterHeader = try! #require(
            css.range(
                of: " */\n\n", options: .backwards,
                range: css.startIndex..<css.range(of: WebLibrary.layerOrder)!.lowerBound))
        #expect(
            css[afterHeader.upperBound...] == "\(WebLibrary.layerOrder)\n\n/* a.css */\n\na {}\n\n/* b.css */\n\nb {}\n"
        )
        #expect(WebLibrary.script("x();\n", source: "src/westron.js").hasSuffix("*/\nx();\n"))
    }

    @Test("resolves Button's bindings: by value, by case and state, and none")
    func bindings() throws {
        let source = path("spec/components/button/button.spec.yaml")
        let text = try String(contentsOfFile: source, encoding: .utf8)
        let contract = try ComponentContract(yaml: text, source: source)
        let document = try ContractYAML.parse(text, source: source)
        let bindings = try WebBindings(document: document, contract: contract, source: source)
        func resolved(_ options: [String: String], _ state: String?) -> [String: String?] {
            Dictionary(
                uniqueKeysWithValues: bindings.resolve(options: options, state: state).map { ($0.name, $0.value) })
        }
        let primary = ["variant": "primary", "size": "s", "role": "default", "iconOnly": "false", "floating": "false"]
        #expect(resolved(primary, nil)["container.height"] == "size.control.s")
        #expect(resolved(primary, nil)["container.shape"] == "capsule")
        #expect(resolved(primary, nil)["container.background"] == "color.background.accent")
        #expect(resolved(primary, "hover")["container.background"] == "color.background.accent-hover")
        var tertiary = primary
        tertiary["variant"] = "tertiary"
        #expect(resolved(tertiary, nil)["container.background"] == .some(nil))
    }

    @Test("a binding's own token is what its cases give when none matches: Rule's line.color")
    func bindingsOtherwise() throws {
        let source = path("spec/components/rule/rule.spec.yaml")
        let text = try String(contentsOfFile: source, encoding: .utf8)
        let contract = try ComponentContract(yaml: text, source: source)
        let bindings = try WebBindings(
            document: try ContractYAML.parse(text, source: source), contract: contract, source: source)
        func color(_ purpose: String) -> String? {
            bindings.resolve(options: ["axis": "horizontal", "purpose": purpose], state: nil)
                .first { $0.name == "line.color" }?.value
        }
        #expect(color("separator") == "color.border.default")
        #expect(color("insertion") == "color.border.insertion")
    }

    @Test("a case of all its states matches only their combination, which no sheet's single state is: Chip's fill")
    func bindingsAll() throws {
        let source = path("spec/components/chip/chip.spec.yaml")
        let text = try String(contentsOfFile: source, encoding: .utf8)
        let contract = try ComponentContract(yaml: text, source: source)
        let bindings = try WebBindings(
            document: try ContractYAML.parse(text, source: source), contract: contract, source: source)
        func fill(_ state: String?) -> String? {
            bindings.resolve(options: ["form": "selectable", "variant": "chip"], state: state)
                .first { $0.name == "container.background" }?.value
        }
        #expect(fill(nil) == "color.background.muted")
        #expect(fill("checked") == "color.background.accent")
        #expect(fill("hover") == "color.background.muted-hover")
        #expect(fill("pressed") == "color.background.muted-pressed")
    }

    @Test(
        "draws Checkbox, Chip and TextField: each native control's state on it, the forced ones on the class's element")
    func formComponents() throws {
        let checkbox = try #require(WebMatrixCell.all["checkbox"])
        let checked = checkbox.html(["variant": "check"], "checked", nil)
        #expect(checked.hasPrefix(#"<label class="westron-checkbox" data-variant="check"><input type="checkbox""#))
        #expect(checked.contains(#"class="westron-checkbox__input" checked>"#))
        let focus = checkbox.html(["variant": "check"], "focus", nil)
        #expect(focus.contains(#"<label class="westron-checkbox" data-variant="check" data-westron-state="focus">"#))
        let chip = try #require(WebMatrixCell.all["chip"])
        #expect(
            chip.html(["form": "pressable", "variant": "chip"], "disabled", nil).hasPrefix(#"<button type="button""#))
        #expect(chip.html(["form": "static", "variant": "chip"], nil, nil).hasPrefix(#"<span class="westron-chip""#))
        #expect(
            chip.html(["form": "selectable", "variant": "chip"], nil, "lit").contains("westron-chip__input\" checked")
        )
        let field = try #require(WebMatrixCell.all["text-field"])
        let options = ["variant": "framed", "size": "s", "lines": "multiple"]
        #expect(
            field.html(options, nil, nil).contains(
                #"<textarea class="westron-text-field" data-variant="framed" data-size="s""#))
        let glyphs = field.html(options, "disabled", "glyphs-both")
        #expect(glyphs.contains(#"data-leading-icon="magnifier" data-trailing-icon="hash""#))
        #expect(glyphs.contains(#"<textarea class="westron-text-field__input" disabled"#))
        #expect(!field.html(["variant": "inline", "size": "m", "lines": "single"], nil, nil).contains("data-size"))
    }

    @Test("names the list colors as the tokens do: in base.css, the catalog's cell and the IconTile tests")
    func listColors() throws {
        let model = try AppleTokenModel(Resolution(resolverFile: path(TokenCheck.defaultResolver)))
        let tokens = try #require(model.categories).categories.map(\.rawValue)
        #expect(tokens.count == 12)
        #expect(WebMatrixCell.categories == tokens)
        let base = try String(contentsOfFile: path("platforms/web/src/base.css"), encoding: .utf8)
        #expect(PrototypeCSS.matches(#"\[data-category="([a-z]+)"\]"#, in: base, group: 1) == tokens)
        let spec = try String(contentsOfFile: path("platforms/web/tests/icon-tile.spec.mjs"), encoding: .utf8)
        let line = try #require(spec.split(separator: "\n").first { $0.hasPrefix("const categories = [") })
        #expect(PrototypeCSS.matches(#""([a-z]+)""#, in: String(line), group: 1) == tokens)
    }

    @Test("draws Surface, Rule and IconTile with their supplements, each sheet's page in the tests' matrix")
    func contentComponents() throws {
        let files = try WebCatalog(
            directory: path(ContractCheck.defaultDirectory), schemaFile: path(ContractSchema.defaultFile),
            resolverFile: path(TokenCheck.defaultResolver), registryFile: path(IconRegistry.defaultFile)
        ).run()
        func pages(_ id: String) -> [String] {
            files.map(\.path).filter { $0.hasPrefix("\(WebCatalog.catalogDirectory)/\(id)/") }
                .map { String($0.dropFirst("\(WebCatalog.catalogDirectory)/\(id)/".count)) }.sorted()
        }
        #expect(pages("surface") == ["nesting_outlined-true.html", "outlined-false.html", "outlined-true.html"])
        #expect(
            pages("rule") == [
                "labelled_purpose-separator.html", "purpose-insertion.html", "purpose-separator.html",
            ])
        #expect(pages("icon-tile").contains("list-colors_all.html"))
        #expect(pages("icon-tile").contains("beside-title_all.html"))
        let colors = try #require(files.first { $0.path.hasSuffix("/icon-tile/list-colors_all.html") })
        for category in WebMatrixCell.categories {
            #expect(colors.contents.contains("data-category=\"\(category)\""))
        }
        let labelled = try #require(files.first { $0.path.hasSuffix("/rule/labelled_purpose-separator.html") })
        #expect(
            labelled.contents.contains("<h3 class=\"westron-rule\"><span class=\"westron-rule__label\">WORK</span>"))
    }

    @Test("draws every sheet of Button's matrix and its supplement in four themes, and writes the tests' matrix")
    func catalog() throws {
        let files = try WebCatalog(
            directory: path(ContractCheck.defaultDirectory), schemaFile: path(ContractSchema.defaultFile),
            resolverFile: path(TokenCheck.defaultResolver), registryFile: path(IconRegistry.defaultFile)
        ).run()
        let pages = files.filter { $0.path.hasPrefix("\(WebCatalog.catalogDirectory)/button/") }
        #expect(pages.count == 36)
        let page = try #require(
            pages.first { $0.path.hasSuffix("/size-m_role-default_iconOnly-false.html") })
        for theme in WebCatalog.themes {
            #expect(page.contents.contains("data-theme=\"\(theme)\""))
        }
        #expect(page.contents.contains("data-westron-state=\"hover\""))
        #expect(page.contents.contains(" aria-busy=\"true\""))
        #expect(page.contents.contains(" disabled"))
        let matrix = try #require(files.first { $0.path == WebCatalog.matrixFile })
        let json = try JSONSerialization.jsonObject(with: Data(matrix.contents.utf8)) as? [String: Any]
        let entries = try #require(json?["pages"] as? [[String: Any]])
        #expect(entries.filter { $0["component"] as? String == "button" }.count == 36)
        #expect(files.contains { $0.path == "\(WebCatalog.catalogDirectory)/index.html" })
    }

    @Test("a supplement's own rows need a row axis: on Button, whose rows are rest and its states, they are an error")
    func supplementRowsNeedARowAxis() throws {
        let source = path("spec/components/button/button.spec.yaml")
        let text = try String(contentsOfFile: source, encoding: .utf8)
        let contract = try ComponentContract(yaml: text, source: source)
        let document = try ContractYAML.parse(text, source: source)
        let matrix = try SnapshotMatrix(contract, source: source, tokens: nil, icons: nil)
        let bindings = try WebBindings(document: document, contract: contract, source: source)
        let cell = WebMatrixCell(
            supplements: [.init(id: "rows", title: "rows", applies: { _ in true }, rows: ["hover"])],
            html: { _, _, _ in "" })
        #expect(throws: ContractProblem.self) {
            try WebCatalog.pages(matrix, contract: contract, bindings: bindings, cell: cell, source: source)
        }
    }

    @Test("draws a contract with a row axis: Icon's glyphs as rows, its supplements on pages of their own rows")
    func catalogRows() throws {
        let files = try WebCatalog(
            directory: path(ContractCheck.defaultDirectory), schemaFile: path(ContractSchema.defaultFile),
            resolverFile: path(TokenCheck.defaultResolver), registryFile: path(IconRegistry.defaultFile)
        ).run()
        let matrix = try #require(files.first { $0.path == WebCatalog.matrixFile })
        let json = try JSONSerialization.jsonObject(with: Data(matrix.contents.utf8)) as? [String: Any]
        let entries = try #require(json?["pages"] as? [[String: Any]])
        let icon = entries.filter { $0["component"] as? String == "icon" }
        let sheets = icon.compactMap { $0["sheet"] as? String }
        #expect(sheets.contains("all_rows-1"))
        #expect(sheets.contains("beside-text_all") && sheets.contains("color-roles_all"))
        let first = try #require(icon.first { $0["sheet"] as? String == "all_rows-1" })
        let cells = try #require(first["cells"] as? [[String: Any]])
        let cell = try #require(cells.first)
        #expect(cell["state"] is NSNull)
        #expect((cell["options"] as? [String: String])?["glyph"] == cell["row"] as? String)
        let text = entries.filter { $0["component"] as? String == "text" }
        #expect(text.count == 6)
        #expect(
            text.allSatisfy { ($0["cells"] as? [[String: Any]])?.allSatisfy { $0["row"] as? String == "rest" } == true }
        )
    }
}
