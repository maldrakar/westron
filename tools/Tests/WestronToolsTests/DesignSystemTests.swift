import Foundation
import Testing

@testable import WestronTools

private func path(_ relative: String) -> String { repositoryRoot.appendingPathComponent(relative).path }

/// The tree over this repository's sources, generated once for every test here.
private let artifact: Result<[String: Data], any Error> = Result {
    let generator = DesignSystemArtifact(
        resolverFile: path(TokenCheck.defaultResolver), contractsDirectory: path(ContractCheck.defaultDirectory),
        schemaFile: path(ContractSchema.defaultFile), iconsFile: path(IconRegistry.defaultFile),
        glyphDirectory: path(WebIcons.defaultGlyphDirectory),
        designLanguageDirectory: path(AgentContext.designLanguageDirectory),
        patternsDirectory: path(PatternCheck.defaultDirectory), webDirectory: path(WebLibrary.defaultWebDirectory))
    let prefix = generator.ownedDirectories[0] + "/"
    var files: [String: Data] = [:]
    for file in try generator.run() {
        guard file.path.hasPrefix(prefix) else {
            throw DesignSystemArtifact.Failure(description: "\(file.path) is outside the tree")
        }
        files[String(file.path.dropFirst(prefix.count))] = file.data
    }
    return files
}

private func tree() throws -> [String: Data] { try artifact.get() }

/// The contracts with a web implementation, `platforms/web/src/components/<id>.css`: the components the tree has.
private func webComponents() throws -> [String] {
    try ContractCheck.files(in: path(ContractCheck.defaultDirectory)).map {
        URL(fileURLWithPath: $0).deletingLastPathComponent().lastPathComponent
    }.filter {
        FileManager.default.fileExists(atPath: path("\(WebLibrary.defaultWebDirectory)/src/components/\($0).css"))
    }
}

/// The sections the tree should have: each design-language chapter, each approved pattern, the icons, the motion
/// tokens and the handoff.
private func expectedSections() throws -> Int {
    let chapters = try FileManager.default.contentsOfDirectory(atPath: path(AgentContext.designLanguageDirectory))
        .filter { $0.hasSuffix(".md") && $0.prefix(2).allSatisfy(\.isNumber) }
    let approved = try PatternCheck.files(in: path(PatternCheck.defaultDirectory)).filter { file in
        Pattern.read(try String(contentsOfFile: file, encoding: .utf8), source: file).pattern?.isApproved == true
    }
    return chapters.count + approved.count + 3
}

/// A count of matches in a source file.
private func occurrences(_ pattern: String, in relative: String, unique: Bool = false) throws -> Int {
    let found = DesignSystemArtifact.matches(pattern, in: try String(contentsOfFile: path(relative), encoding: .utf8))
    return unique ? Set(found).count : found.count
}
private func text(_ file: String) throws -> String {
    String(decoding: try #require(try tree()[file], "\(file) is not in the tree"), as: UTF8.self)
}
private func object(_ file: String) throws -> [String: Any] {
    let data = try #require(try tree()[file], "\(file) is not in the tree")
    return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
}

@Suite("The Design System artifact")
struct DesignSystemTests {
    @Test("is registered after the web library and catalog, and owns platforms/web/design-system/project")
    func registered() throws {
        let names = Generate.generators.map(\.name)
        let index = try #require(names.firstIndex(of: "design-system"))
        #expect(index > (try #require(names.firstIndex(of: "library-web"))))
        #expect(index > (try #require(names.firstIndex(of: "catalog-web"))))
        #expect(DesignSystemArtifact().ownedDirectories == ["platforms/web/design-system/project"])
    }

    @Test("writes the files of the type's table and none it refuses")
    func layout() throws {
        let files = try tree()
        for file in [
            "README.md", "tokens.json", "design-system.json", "components/bundle.css", "components/bundle.js",
            "components/index.d.ts", "components/Button/README.md", "components/Button/preview.html",
            "components/Cover/preview.html", "assets/Icons/README.md", "assets/Icons/check.svg",
            "fonts/Onest-Bold.woff2", "prototype-handoff.md", "icons.md", "motion.md",
        ] {
            #expect(files[file] != nil, "\(file) is missing")
        }
        let refused = [
            "package.json", "AGENTS.md", "CLAUDE.md", "SKILL.md", "index.html", "tokens.css", "manifest.json",
        ]
        for file in files.keys {
            let segments = file.split(separator: "/").map(String.init)
            #expect(!segments.contains { $0.hasPrefix(".") }, "\(file): a dot-prefixed segment")
            #expect(!segments.contains { $0 == "node_modules" || $0 == ".." })
            #expect(
                file == "design-system.json" || !refused.contains(segments.last!), "\(file): a path the type refuses")
            #expect(!file.hasPrefix("api/"), "\(file): the page writes api/")
            if file.hasPrefix("components/"), segments.count == 3 {
                #expect(segments[1].allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") })
            }
        }
    }

    @Test("keeps every file under the page's caps, and the sections to 24")
    func caps() throws {
        let files = try tree()
        for (file, data) in files {
            if let cap = DesignSystemArtifact.caps.first(where: {
                file.hasSuffix($0.suffix) || "project/\(file)" == $0.suffix
            }) {
                #expect(data.count <= cap.bytes, "\(file): \(data.count) bytes")
            }
        }
        #expect((files["README.md"]?.count ?? .max) <= 200_000)
        #expect((files["tokens.json"]?.count ?? .max) <= 512_000)
        let types = files.filter { $0.key.hasSuffix(".d.ts") }.reduce(0) { $0 + $1.value.count }
        #expect(types <= 1_500_000)
        let sections = files.keys.filter {
            $0.hasSuffix(".md") && $0 != "README.md" && !$0.hasPrefix("components/") && !$0.hasPrefix("archived/")
                && !$0.hasPrefix("assets/")
        }
        #expect(sections.count == (try expectedSections()))
        #expect(sections.count <= DesignSystemArtifact.maximumSections)
        for section in sections {
            let first = try text(section).split(separator: "\n").first.map(String.init) ?? ""
            #expect(first.hasPrefix("# "), "\(section) opens with \(first), not its title")
        }
    }

    @Test("writes tokens.json as the type's grammar: lists, valid and unique names, readable colors, a usage each")
    func tokens() throws {
        let tokens = try object("tokens.json")
        let nameRule = try NSRegularExpression(pattern: "^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$")
        func valid(_ name: String) -> Bool {
            nameRule.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)) != nil
        }
        let color = try #require(tokens["color"] as? [String: Any])
        let themes = try #require(color["themes"] as? [[String: String]]).map { $0["id"] ?? "" }
        #expect(themes == ["light", "dark", "light-hc", "dark-hc"])
        let colorRule = try NSRegularExpression(
            pattern: #"^(#[0-9a-f]{3,8}|rgba?\([0-9., ]+\)|\{[A-Za-z0-9_.-]+\})$"#)
        var names: [String] = []
        var families = 0
        for (key, value) in tokens where !["name", "meta", "type"].contains(key) {
            let family = try #require(value as? [String: Any], "\(key) is not a family")
            let entries = try #require(family["tokens"] as? [[String: Any]], "\(key) has no token list")
            if key != "color" && key != "shadow" { families += 1 }
            #expect(key == "color" ? entries.count <= 600 : entries.count <= 60, "\(key): \(entries.count) tokens")
            for entry in entries {
                let name = try #require(entry["name"] as? String)
                names.append(name)
                #expect(valid(name), "\(name) is not a valid name")
                let usage = try #require(entry["usage"] as? String, "\(name) has no usage")
                #expect(!usage.isEmpty && usage.count <= 1000, "\(name): usage of \(usage.count) characters")
                switch key {
                case "color":
                    let values = try #require(entry["value"] as? [String: String], "\(name) has no value per theme")
                    #expect(Set(values.keys) == Set(themes), "\(name) lacks a theme")
                    for (theme, value) in values {
                        let range = NSRange(value.startIndex..., in: value)
                        #expect(colorRule.firstMatch(in: value, range: range) != nil, "\(name) in \(theme): \(value)")
                    }
                case "shadow":
                    let values = try #require(entry["value"] as? [String: String], "\(name) has no value per theme")
                    #expect(Set(values.keys) == Set(themes))
                    for value in values.values { #expect(!value.contains("var(") && !value.contains("light-dark")) }
                default:
                    let value = try #require(entry["value"] as? String, "\(name) has no plain value")
                    #expect(value.range(of: #"^[A-Za-z0-9 #%(),./+_-]{1,200}$"#, options: .regularExpression) != nil)
                    #expect(!value.contains("var(") && !value.contains("url("), "\(name): \(value)")
                }
            }
        }
        #expect(families <= 12)
        #expect(Set(names).count == names.count, "a name is in two families")
        #expect(tokens["motion"] == nil, "the type has no motion family")

        let type = try #require(tokens["type"] as? [String: Any])
        let fonts = try #require(type["fonts"] as? [[String: String]])
        #expect(fonts.count == (try occurrences("@font-face", in: "platforms/web/src/base.css")))
        for font in fonts {
            let file = try #require(font["file"])
            #expect(try tree()[file] != nil, "\(file) is listed but not in the tree")
        }
        let stacks = try #require(type["families"] as? [String: String])
        for (key, stack) in stacks {
            #expect(stack.count <= 200 && stack.rangeOfCharacter(from: CharacterSet(charactersIn: ";{}<>\\()")) == nil)
            #expect(valid(key))
        }
        let groups = try #require(type["groups"] as? [[String: Any]])
        #expect(groups.count <= 12)
        let styles = groups.flatMap { $0["styles"] as? [[String: Any]] ?? [] }
        // One style a text role, as the web's generated tokens.css declares the roles.
        #expect(
            styles.count
                == (try occurrences(
                    "--westron-typography-[a-z-]+-font-size:", in: "platforms/web/generated/tokens.css", unique: true)))
        for style in styles {
            let name = try #require(style["name"] as? String)
            names.append(name)
            #expect(valid(name))
            for field in ["fontSize", "lineHeight", "fontWeight", "letterSpacing", "usage"] {
                #expect(style[field] != nil, "\(name) has no \(field)")
            }
        }
        #expect(Set(names).count == names.count, "a style's name is a token's too")
    }

    @Test("leaves out the tokens that follow the pointer, and lists them in the README")
    func pointerTokens() throws {
        let tokens = try text("tokens.json")
        let readme = try text("README.md")
        for name in ["size-control-s", "size-control-m", "size-control-l", "size-target-minimum"] {
            #expect(!tokens.contains("\"westron-\(name)\""))
            #expect(readme.contains("`--westron-\(name)`"))
        }
    }

    @Test("writes the index with its marker and keys, the asset records left to the publisher")
    func index() throws {
        let index = try object("design-system.json")
        #expect(index["v"] as? Int == 3)
        #expect(index["layout"] as? String == "files")
        let created = try #require(index["createdOnFiles"] as? [String: Any])
        #expect(created["v"] as? Int == 1)
        #expect(created["at"] as? String == DesignSystemArtifact.createdAt)
        #expect(ISO8601DateFormatter().date(from: DesignSystemArtifact.createdAt) != nil)
        #expect(
            Set(index.keys) == [
                "v", "layout", "createdOnFiles", "title", "namespace", "libraries", "sections", "groups", "assetGroups",
                "blobs", "docs",
            ])
        #expect(index["title"] as? String == "westron")
        #expect(index["namespace"] as? String == "westron")
        let groups = try #require(index["assetGroups"] as? [String: [String: Any]])
        let icons = try #require(groups["Icons"])
        let svgs = try tree().keys.filter { $0.hasPrefix("assets/Icons/") && $0.hasSuffix(".svg") }
        #expect(icons["order"] as? [String] == svgs.map { String($0.dropFirst("assets/Icons/".count)) }.sorted())
        #expect((icons["files"] as? [String: Any])?.isEmpty == true)
        let docs = try #require(index["docs"] as? [String: Any])
        #expect(docs["readme"] as? String == "project/README.md")
    }

    @Test("opens each preview with its marker, and draws with westron's classes, no frames")
    func previews() throws {
        let marker = try NSRegularExpression(pattern: #"^<!-- @dsCard(?: group="([A-Za-z ]+)")? height=(\d+) -->$"#)
        let previews = try tree().keys.filter { $0.hasSuffix("/preview.html") }.sorted()
        let expected = try webComponents().map(AppleComponents.typeName) + ["Cover"]
        #expect(previews == expected.map { "components/\($0)/preview.html" }.sorted())
        #expect(previews.contains("components/Button/preview.html"))
        for preview in previews {
            let html = try text(preview)
            let line = String(html.split(separator: "\n", maxSplits: 1).first ?? "")
            let match = try #require(
                marker.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)), "\(line)")
            let height = Int(line[Range(match.range(at: 2), in: line)!])!
            #expect((40...4000).contains(height))
            for tag in ["<iframe", "<frame", "<object", "<embed", "<portal", "<noscript"] {
                #expect(!html.lowercased().contains(tag), "\(preview) has \(tag)")
            }
            #expect(html.contains("id=\"root\""))
        }
        let cover = try text("components/Cover/preview.html")
        #expect(cover.hasPrefix("<!-- @dsCard height=288 -->\n"))
        #expect(cover.components(separatedBy: "<svg").count == 2)
        #expect(!cover.contains("gradient") && !cover.contains("@keyframes") && !cover.contains("animation"))
        let button = try text("components/Button/preview.html")
        #expect(button.hasPrefix("<!-- @dsCard group=\"Actions\" "))
        #expect(button.contains("class=\"westron-button\" data-variant=\"primary\" data-size=\"s\""))
        #expect(button.contains("aria-busy=\"true\"") && button.contains("data-westron-state=\"pressed\""))
        #expect(!button.contains("data-floating data-variant=\"tertiary\""))
    }

    @Test("ships bundle.js as one classic script with no import, no network and nothing that ends a script")
    func script() throws {
        let js = try text("components/bundle.js")
        #expect(js.range(of: #"(?m)^\s*(import|export)\b"#, options: .regularExpression) == nil)
        #expect(js.range(of: #"\bimport\s*\("#, options: .regularExpression) == nil)
        #expect(js.range(of: "</script", options: .caseInsensitive) == nil)
        #expect(!js.contains("<!--"))
        for network in ["fetch(", "XMLHttpRequest", "WebSocket", "EventSource", "sendBeacon", "http://", "https://"] {
            #expect(!js.contains(network), "bundle.js has \(network)")
        }
        #expect(js.contains("window.westron = window.westron || {};"))
        #expect(!js.hasPrefix("/* @ds-bundle"))
    }

    @Test("ships bundle.css whose every url() resolves inside the tree")
    func stylesheet() throws {
        let css = try text("components/bundle.css")
        #expect(css.range(of: "</style", options: .caseInsensitive) == nil)
        let files = try tree()
        let urls = DesignSystemArtifact.matches(#"url\(\s*"?[^")]*"#, in: css).map {
            $0.dropFirst(4).trimmingCharacters(in: CharacterSet(charactersIn: " \""))
        }
        #expect(!urls.isEmpty)
        for url in urls where !url.hasPrefix("data:") {
            var parts = ["components"]
            for segment in url.split(separator: "/") {
                if segment == ".." { _ = parts.popLast() } else if segment != "." { parts.append(String(segment)) }
            }
            #expect(!url.contains("://"), "\(url) leaves the tree")
            #expect(files[parts.joined(separator: "/")] != nil, "\(url) is not in the tree")
        }
        // The glyphs' notice names their licenses beside the stylesheet.
        #expect(files["components/licenses/LICENSE-lucide.txt"] != nil)
    }

    @Test("writes Button's README: the summary first, the markup, the states, and SwiftUI's spelling")
    func componentReadme() throws {
        let readme = try text("components/Button/README.md")
        let lines = readme.split(separator: "\n", omittingEmptySubsequences: false)
        #expect(lines[0] == "# Button")
        #expect(lines[2].hasPrefix("A push button that runs an action"))
        for part in [
            "## Markup", "## Options", "## States", "## Rules", "## Accessibility", "## On the platforms",
            "| `size`: `s` | `data-size=\"s\"` | `.buttonStyle(…, size: .s)` |",
            "| state `loading` | `aria-busy=\"true\"` | `.loading(_:)`",
            "`Button(role: .destructive, …)`", "`data-westron-state=\"hover\"`",
        ] {
            #expect(readme.contains(part), "Button's README lacks \(part)")
        }
        // Markup in the contract's prose is shown as code, not drawn.
        #expect(!readme.contains(" <button class"))
        let types = try text("components/index.d.ts")
        #expect(types.contains("export interface ButtonProps {"))
        #expect(types.contains("  variant: ButtonVariant;"))
        #expect(types.contains("export type IconName = \"tray\""))
    }

    @Test("spells Icon's scale as the system's modifier and Text's role as its call; a required option is required")
    func ownComponentSpelling() throws {
        let icon = try text("components/Icon/README.md")
        #expect(icon.contains("`.imageScale(.small)`, the system's `SwiftUI.Image.Scale`"))
        #expect(!icon.contains("Icon(scale:"))
        // The README wraps its lines, so the sentence is read as one line.
        let flat = { (text: String) in text.replacingOccurrences(of: "\n", with: " ") }
        #expect(flat(icon).contains("an absent one meaning its default, but `data-glyph`, which has none"))
        let role = try text("components/Text/README.md")
        #expect(role.contains("`.textRole(_:)`, a `Westron.TextRole`"))
        #expect(flat(role).contains("`data-role`, which has no default: every instance writes it."))
        #expect(!flat(role).contains("an absent one meaning"))
        let button = try text("components/Button/README.md")
        #expect(flat(button).contains("an absent one meaning its default, but `data-variant`, which has none"))
    }

    @Test("says what ListRow's markup sets for disabled and chosen on ListRow's page alone")
    func componentStates() throws {
        let flat = { (text: String) in text.replacingOccurrences(of: "\n", with: " ") }
        let row = flat(try text("components/ListRow/README.md"))
        #expect(row.contains("`aria-disabled=\"true\"` on a static row"))
        #expect(row.contains("the product sets `disabled` on it too"))
        #expect(row.contains("`aria-checked=\"false\"` on the others"))
        for component in ["Button", "Checkbox", "Chip", "TextField"] {
            #expect(
                try text("components/\(component)/README.md").contains(
                    "- `disabled`: the native `disabled` attribute.\n"), "\(component)")
        }
        #expect(
            flat(try text("components/Disclosure/README.md")).contains(
                "- `disabled`: the native `disabled` attribute on the chevron, or `aria-disabled=\"true\"` on it"))
    }

    @Test("fails on a state with no web spelling, naming the component and the state")
    func unknownState() throws {
        try DesignSystemComponent.checkStates(
            ["hover", "focus", "pressed", "disabled", "loading"], component: "button", source: "button.spec.yaml")
        do {
            try DesignSystemComponent.checkStates(
                ["hover", "glowing"], component: "list-row", source: "list-row.spec.yaml")
            Issue.record("a state with no web spelling passed")
        } catch let failure as DesignSystemArtifact.Failure {
            #expect(failure.description.contains("list-row"))
            #expect(failure.description.contains("\"glowing\""))
            #expect(!failure.description.contains("\"hover\""))
        }
    }

    @Test("fails on an own component's system option with no environment modifier, naming the contract and option")
    func unknownSystemOption() throws {
        try DesignSystemComponent.checkSystemOptions(
            ["scale": "SwiftUI.Image.Scale"], ownComponent: true, component: "icon", source: "icon.spec.yaml")
        // A system control's own option is its argument, not a modifier: no table entry needed.
        try DesignSystemComponent.checkSystemOptions(
            ["controlSize": "SwiftUI.ControlSize"], ownComponent: false, component: "button", source: "button.spec.yaml"
        )
        do {
            try DesignSystemComponent.checkSystemOptions(
                ["scale": "SwiftUI.Image.Scale", "size": "SwiftUI.ControlSize"], ownComponent: true,
                component: "icon-tile", source: "icon-tile.spec.yaml")
            Issue.record("a system option with no environment modifier passed")
        } catch let failure as DesignSystemArtifact.Failure {
            #expect(failure.description.contains("icon-tile.spec.yaml"))
            #expect(failure.description.contains("\"size\" (SwiftUI.ControlSize)"))
            #expect(!failure.description.contains("\"scale\""))
        }
    }

    @Test("fills the README's placeholders and holds its westron names to the sources")
    func readme() throws {
        let readme = try text("README.md")
        #expect(!readme.contains("{{"))
        #expect(!readme.hasPrefix("#"))
        #expect(readme.contains("**Button** (`westron-button`"))
        #expect(readme.contains("spec/prototypes/README.md"))
        // Every contract is on the web since #42; a gap is still marked, for a component westron does not have.
        #expect(readme.contains("Every westron component is on the web"))
        #expect(readme.contains("Not a westron component yet") && readme.contains("data-westron-gap"))
        let tokens = try DesignSystemTokens(
            Resolution(resolverFile: path(TokenCheck.defaultResolver)), fonts: [], meta: .object([]))
        let registry = try IconRegistry.load(file: path(IconRegistry.defaultFile))
        #expect(throws: DesignSystemArtifact.Failure.self) {
            try DesignSystemArtifact.filled(
                "`var(--westron-color-text-tertiary-ish)`", source: "README.md", values: [:], tokens: tokens,
                glyphs: registry, contracts: ["button"])
        }
        #expect(throws: DesignSystemArtifact.Failure.self) {
            try DesignSystemArtifact.filled(
                "<div class=\"westron-card\">", source: "README.md", values: [:], tokens: tokens, glyphs: registry,
                contracts: ["button"])
        }
        #expect(throws: DesignSystemArtifact.Failure.self) {
            try DesignSystemArtifact.filled(
                "{{nothing}}", source: "README.md", values: [:], tokens: tokens, glyphs: registry,
                contracts: ["button"])
        }
        let filled = try DesignSystemArtifact.filled(
            "`var(--westron-space-card)` {{x}} `<span class=\"westron-icon\" data-glyph=\"check\">`",
            source: "README.md",
            values: ["x": "y"], tokens: tokens, glyphs: registry, contracts: ["icon"])
        #expect(filled.contains(" y "))
    }

    @Test("ends every generated Markdown file with its notice, and leaves the first heading and sentence to the page")
    func notices() throws {
        for (file, data) in try tree() where file.hasSuffix(".md") {
            let text = String(decoding: data, as: UTF8.self)
            #expect(text.hasSuffix("-->\n"), "\(file) has no notice at its end")
            #expect(text.contains("tools/westron generate"))
        }
        #expect(try text("components/Button/preview.html").split(separator: "\n")[1].contains("tools/westron generate"))
        #expect(try object("tokens.json")["meta"] != nil)
    }
}
