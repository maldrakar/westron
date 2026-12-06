import Foundation
import Testing

@testable import WestronTools

private func path(_ relative: String) -> String { repositoryRoot.appendingPathComponent(relative).path }

/// The generator over this repository's sources.
private func generator(readme: String = DocCCatalogs.readmeFile) -> DocCCatalogs {
    DocCCatalogs(
        contractsDirectory: path(ContractCheck.defaultDirectory), schemaFile: path(ContractSchema.defaultFile),
        resolverFile: path(TokenCheck.defaultResolver), iconsFile: path(IconRegistry.defaultFile),
        readmeFile: path(readme), sourcesDirectory: path(DocCCatalogs.sourcesRoot))
}

/// The contracts' ids, in the order of their paths.
private func contractIDs() throws -> [String] {
    try ContractCheck.files(in: path(ContractCheck.defaultDirectory)).map {
        $0.split(separator: "/").last!.replacingOccurrences(of: ".spec.yaml", with: "")
    }
}

@Suite("DocC catalogs")
struct DocCCatalogsTests {
    @Test("the same sources give the same bytes, inside the three catalogs, whatever path names the sources")
    func deterministic() throws {
        let first = try generator().run()
        #expect(first == (try generator().run()))
        #expect(Set(first.map(\.path)).count == first.count)
        #expect(
            DocCCatalogs().ownedDirectories == [
                "platforms/apple/Sources/WestronUI/WestronUI.docc",
                "platforms/apple/Sources/WestronContract/WestronContract.docc",
                "platforms/apple/Sources/WestronTokens/WestronTokens.docc",
            ])
        for file in first {
            #expect(DocCCatalogs().ownedDirectories.contains { file.path.hasPrefix($0 + "/") }, "\(file.path)")
        }
        // Given by absolute paths, the files are the ones `tools/westron generate` writes from the root.
        for file in first {
            #expect(try String(contentsOfFile: path(file.path), encoding: .utf8) == file.contents, "\(file.path)")
        }
    }

    @Test("WestronUI's landing page has a group per component in the contracts' order, each with its article first")
    func landing() throws {
        let files = try generator().run()
        let landing = try #require(files.first { $0.path.hasSuffix("/WestronUI.docc/WestronUI.md") })
        #expect(landing.contents.hasPrefix("# ``WestronUI``\n\n<!-- Generated from "))
        var cursor = landing.contents.range(of: "### Essentials\n\n- <doc:GettingStarted>")!.upperBound
        let ids = try contractIDs()
        #expect(ids.count == 11)
        for id in ids {
            let name = AppleComponents.typeName(id)
            let group = "\n### \(name)\n\n- <doc:\(name)-Component>\n"
            let found = try #require(landing.contents.range(of: group, range: cursor..<landing.contents.endIndex))
            cursor = found.upperBound
            #expect(files.contains { $0.path.hasSuffix("/WestronUI.docc/Components/\(name)-Component.md") }, "\(id)")
        }
        // Then the token kinds, the icons last; their accessors, members of the system's types, are linked above the
        // Topics, never curated, and so is a component's call, in its article alone.
        let icons = try #require(landing.contents.range(of: "\n### Icons\n"))
        #expect(icons.lowerBound > cursor)
        let topics = try #require(landing.contents.range(of: "\n## Topics\n"))
        let accessors = try #require(landing.contents.range(of: "\n## Token accessors\n"))
        #expect(accessors.upperBound < topics.lowerBound)
        let curated = landing.contents[topics.upperBound...]
        #expect(
            !curated.contains("SwiftUICore/") && !curated.contains("CoreFoundation/") && !curated.contains("Swift/"))
        #expect(!landing.contents.contains("buttonStyle"))
        #expect(curated.contains("- ``Westron/Icon``"))
        #expect(landing.contents.contains("- ``Westron/Icon/systemName``"))
        #expect(landing.contents.contains("- ``CoreFoundation/CGFloat/space``"))
        #expect(landing.contents.contains("- ``SwiftUICore/Color/init(_:)-(Westron.Color)``"))
        #expect(
            landing.contents.contains(
                "- ``SwiftUICore/Color/init(_:)-(Westron.RGB)``, of `Color`, taking `Westron.RGB`\n"))
        // Each accessor says whose member it is: DocC shows a link by its last segment, the same for two types.
        #expect(landing.contents.contains("- ``SwiftUICore/View/textRole(_:)``, on `View`\n"))
        #expect(landing.contents.contains("- ``SwiftUICore/Text/textRole(_:)``, on `Text`\n"))
        #expect(landing.contents.contains("- ``Westron/Icon/systemName``, on `Westron.Icon`\n"))
    }

    @Test("an article holds the card's sections, a link to the site and the symbols of its call")
    func article() throws {
        let files = try generator().run()
        let button = try #require(files.first { $0.path.hasSuffix("/Components/Button-Component.md") })
        #expect(button.contents.hasPrefix("# Button\n\n<!-- Generated from spec/components/button/button.spec.yaml "))
        for heading in [
            "## Options", "## States", "## Accessibility", "## On Apple", "## In SwiftUI", "## Topics", "### Its types",
        ] {
            #expect(button.contents.contains("\n\(heading)\n"), "\(heading)")
        }
        #expect(button.contents.contains("(\(DocCCatalogs.siteURL)components/button.html)"))
        // The call is linked above the Topics, which curate its types alone.
        let topics = try #require(button.contents.range(of: "\n## Topics\n"))
        let call = try #require(
            button.contents.range(of: "- ``SwiftUICore/View/buttonStyle(_:size:iconOnly:floating:)``, on `View`\n"))
        #expect(call.upperBound < topics.lowerBound)
        // The call comes first, after the overview and before the options.
        let swiftUI = try #require(button.contents.range(of: "\n## In SwiftUI\n"))
        let options = try #require(button.contents.range(of: "\n## Options\n"))
        #expect(swiftUI.upperBound < call.lowerBound && call.upperBound < options.lowerBound)
        #expect(button.contents[topics.upperBound...].contains("- ``ButtonVariant``"))
        #expect(!button.contents[topics.upperBound...].contains("SwiftUICore/"))
        // The agent context's pointers to its own files are not in the archive, and what the prose cites is placed.
        #expect(!button.contents.contains("../tokens/"))
        #expect(!button.contents.contains("the details file"))
        #expect(!button.contents.contains("component's card"))
        #expect(button.contents.contains("What the text below cites is in westron's repository"))
        #expect(button.contents.contains("`spec/components/button/decisions/`"))
        // The contracts spell the repository's decisions and a component's own alike: the sentence names both places
        // and says of no numbered decision which one it is in.
        for file in files where file.path.contains("/Components/") {
            let start = try #require(file.contents.range(of: "What the text below cites"), "\(file.path)")
            let paragraph = String(file.contents[start.lowerBound...])
                .components(separatedBy: "\n\n")[0].replacingOccurrences(of: "\n", with: " ")
            #expect(paragraph.contains("`decisions/`") && paragraph.contains("/decisions/`"), "\(file.path)")
            #expect(!paragraph.contains("unless") && !paragraph.contains("is the component's own"), "\(file.path)")
        }
        let icon = try #require(files.first { $0.path.hasSuffix("/Components/Icon-Component.md") })
        #expect(icon.contents.contains("- ``Icon/init(_:label:)-(Westron.Icon,LocalizedStringKey)``"))
        #expect(
            icon.contents.contains("- ``Icon/init(_:label:)-(Westron.Icon,S)``, of `Icon`, taking `Westron.Icon, S`\n"))
        #expect(icon.contents.contains("- ``Icon/init(_:)``, of `Icon`\n"))
        #expect(icon.contents.contains("- ``Icon``\n"))
    }

    @Test("what DocC reads as a link or a directive is not in the prose, and the lines keep to the width")
    func docCSafe() throws {
        for file in try generator().run() {
            var fenced = false
            for line in file.contents.split(separator: "\n", omittingEmptySubsequences: false) {
                if line.drop(while: { $0 == " " }).hasPrefix("```") {
                    fenced.toggle()
                    continue
                }
                guard !fenced else { continue }
                #expect(!line.drop { $0 == " " }.hasPrefix("@"), "\(file.path): \(line)")
                // A symbol link is the line's only double backtick span, in a Topics list or a title.
                if line.contains("``") {
                    #expect(line.hasPrefix("- ``") || line.hasPrefix("# ``"), "\(file.path): \(line)")
                }
                if line.count > ContextMarkdown.width {
                    #expect(line.contains("](") || line.hasPrefix("- "), "\(file.path): \(line)")
                }
            }
        }
        #expect(DocCCatalogs.docC(["A role `` .`default` `` here."]) == ["A role `.default` here."])
        #expect(DocCCatalogs.docC(["@ScaledMetric scales it."]) == ["\\@ScaledMetric scales it."])
        // A line that wrapping starts with a property wrapper takes the word before it.
        let long = String(repeating: "word ", count: 23) + "with"
        #expect(
            DocCCatalogs.docC(["", long, "@ScaledMetric scales it.", ""])
                == ["", String(repeating: "word ", count: 22) + "word", "with @ScaledMetric scales it.", ""])
        #expect(
            DocCCatalogs.docC(["- " + long, "  @Environment reads it."])
                == ["- " + String(repeating: "word ", count: 22) + "word", "  with @Environment reads it."])
        #expect(DocCCatalogs.docC(["```swift", "@State var x = 0", "```"]) == ["```swift", "@State var x = 0", "```"])
    }

    @Test("the prose escapes what Markdown would read, outside code spans, links and the Topics")
    func escaped() throws {
        #expect(
            DocCCatalogs.escapingMarkup(#"On Apple, _body(configuration:) reads @Environment(\.isFocused), a *mark*."#)
                == #"On Apple, \_body(configuration:) reads @Environment(\\.isFocused), a \*mark\*."#)
        #expect(
            DocCCatalogs.escapingMarkup(#"`Text("\(name)")` and `` a_b `` and [a_b](../x_y.html) and **bold**"#)
                == #"`Text("\(name)")` and `` a_b `` and [a\_b](../x_y.html) and **bold**"#)
        #expect(
            DocCCatalogs.escapingMarkup("a Binding<Bool>, <https://x.org/a_b> and <doc:A_B>")
                == #"a Binding\<Bool>, <https://x.org/a_b> and <doc:A_B>"#)
        #expect(
            DocCCatalogs.escapingMarkup(#"TextField("Search", text: $query)"#)
                == #"TextField(\"Search\", text: $query)"#)
        // A run of dots, which DocC's typography would make an ellipsis; a lone dot and a span's stay.
        #expect(
            DocCCatalogs.escapingMarkup("held to .dynamicTypeSize(...xxxLarge), lineLimit(1...4) and `a...b`.")
                == #"held to .dynamicTypeSize(\.\.\.xxxLarge), lineLimit(1\.\.\.4) and `a...b`."#)
        #expect(DocCCatalogs.escapingMarkup(lines: ["```", "a_b", "```", "a_b"]) == ["```", "a_b", "```", #"a\_b"#])
        // Every article: no `_`, `*` (but the generator's `**`), `\` or `<` outside a code span, a link or a symbol
        // link's line that Markdown would read.
        let articles = try generator().run().filter { $0.path.contains("/Components/") }
        #expect(articles.count == 11)
        for file in articles {
            var fenced = false
            for line in file.contents.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
                if line.drop(while: { $0 == " " }).hasPrefix("```") {
                    fenced.toggle()
                    continue
                }
                guard !fenced, !line.hasPrefix("<!--"), !line.hasPrefix("- ``"), !line.hasPrefix("- <doc:") else {
                    continue
                }
                #expect(Self.unescaped(line).isEmpty, "\(file.path): \(line)")
            }
        }
    }

    /// The characters of a line that Markdown would read as markup: outside code spans and a link's target, a `_`, a
    /// lone `*`, a `\` before no punctuation, a `<` that starts no autolink, a dot before another.
    static func unescaped(_ line: String) -> [Character] {
        let characters = Array(line)
        var found: [Character] = []
        var index = 0
        while index < characters.count {
            let character = characters[index]
            if character == "`" {
                var run = 0
                while index + run < characters.count, characters[index + run] == "`" { run += 1 }
                let fence = String(repeating: "`", count: run)
                let rest = String(characters[(index + run)...])
                guard let close = rest.range(of: fence) else { return found + ["`"] }
                index += run + rest.distance(from: rest.startIndex, to: close.upperBound)
                continue
            }
            if character == "]", index + 1 < characters.count, characters[index + 1] == "(" {
                index = (characters[index...].firstIndex(of: ")") ?? characters.count) + 1
                continue
            }
            switch character {
            case "\\":
                let next = index + 1 < characters.count ? characters[index + 1] : " "
                if next.isASCII, next.isPunctuation || next.isSymbol {
                    index += 2
                    continue
                }
                found.append(character)
            case "_", "\"": found.append(character)
            case "." where index + 1 < characters.count && characters[index + 1] == ".": found.append(character)
            case "*":
                let double =
                    (index + 1 < characters.count && characters[index + 1] == "*")
                    || (index > 0 && characters[index - 1] == "*")
                if !double { found.append(character) }
            case "<":
                let rest = String(characters[(index + 1)...])
                if rest.hasPrefix("http") || rest.hasPrefix("doc:"),
                    let close = characters[index...].firstIndex(of: ">")
                {
                    index = close + 1
                    continue
                }
                found.append(character)
            default: break
            }
            index += 1
        }
        return found
    }

    @Test("the getting-started article copies the README's section by its heading")
    func gettingStarted() throws {
        let readme = try String(contentsOfFile: path(DocCCatalogs.readmeFile), encoding: .utf8)
        let article = try DocCCatalogs.gettingStarted(readme, source: DocCCatalogs.readmeFile)
        #expect(article.hasPrefix("# Adding the package\n\n<!-- Generated from platforms/apple/README.md "))
        #expect(article.contains(".package(url: \"https://github.com/maldrakar/westron\""))
        #expect(!article.contains("\n## "))
        let renamed = readme.replacingOccurrences(of: "\n## Adding the package\n", with: "\n## Adding westron\n")
        #expect {
            try DocCCatalogs.gettingStarted(renamed, source: DocCCatalogs.readmeFile)
        } throws: { error in
            "\(error)".contains("no section \"## Adding the package\"")
        }
        // A heading's marker inside fenced code does not end the section.
        let fenced = """
            # README

            ## Adding the package

            Add it:

            ```sh
            # a comment
            ## not a heading
            ```

            After the code.

            ## Next
            """
        let copied = try DocCCatalogs.gettingStarted(fenced, source: DocCCatalogs.readmeFile)
        #expect(copied.contains("## not a heading\n```\n\nAfter the code."))
        #expect(!copied.contains("## Next"))
    }

    @Test("a token type no kind holds, or a system type with no module, fails generation")
    func tables() throws {
        let declarations = SwiftDeclarations(files: [
            (
                "Westron.swift",
                """
                public enum Westron {
                    public struct Color {}
                    public struct Sparkle {}
                    struct Hidden {}
                }
                """
            )
        ]).declarations
        #expect(DocCCatalogs.tokenTypes(declarations) == ["Color", "Sparkle"])
        let card = try #require(try generatorCards().first)
        let sources = DocCCatalogs.Sources(
            cards: [card], tokens: try AppleTokenModel(Resolution(resolverFile: path(TokenCheck.defaultResolver))),
            adapters: [], tokenTypes: ["Color", "Sparkle"], readme: "")
        #expect {
            try DocCSymbols(sources)
        } throws: { error in
            "\(error)".contains("no kind for [\"Westron.Sparkle\"]")
        }
        var placed = sources
        placed.tokenTypes = DocCSymbols.kindTable.flatMap(\.types)
        let symbols = try DocCSymbols(placed)
        #expect {
            try symbols.link(.init(container: "Gauge", name: "init", parameters: []))
        } throws: { error in
            "\(error)".contains("no module for `Gauge`")
        }
        // Through the generator's own path: a component's call that extends a type the table does not place.
        var unplaced = placed
        unplaced.cards = try generatorCards()
        unplaced.readme = "## Adding the package\n\nAdd it.\n"
        _ = try DocCCatalogs.files(unplaced)
        unplaced.systemModules["Toggle"] = nil
        #expect {
            try DocCCatalogs.files(unplaced)
        } throws: { error in
            "\(error)".contains("DocCSymbols.systemModules has no module for `Toggle`")
        }
        #expect(
            try symbols.link(.init(container: "View", name: "loading", parameters: [.init(label: "_", type: "Bool")]))
                == "``SwiftUICore/View/loading(_:)``")
        #expect(
            try symbols.link(.init(container: "Westron.Icon", name: "systemName", parameters: nil))
                == "``Westron/Icon/systemName``")
    }

    /// The cards of this repository's contracts.
    private func generatorCards() throws -> [ComponentCard] {
        let checked = try AppleComponents.checkedContracts(
            directory: path(ContractCheck.defaultDirectory), schemaFile: path(ContractSchema.defaultFile),
            resolverFile: path(TokenCheck.defaultResolver))
        return try AgentContext.cards(
            AgentContext.Sources(
                contracts: try checked.contracts.map {
                    (text: try String(contentsOfFile: $0.source, encoding: .utf8), source: $0.source)
                }, icons: try IconRegistry.load(file: path(IconRegistry.defaultFile)), conventions: "", chapters: [],
                readme: nil),
            textRoles: ["body.regular"])
    }
}
