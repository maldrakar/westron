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
        // Then the token kinds, the icons last.
        let icons = try #require(landing.contents.range(of: "\n### Icons\n"))
        #expect(icons.lowerBound > cursor)
        #expect(landing.contents.contains("- ``SwiftUICore/View/buttonStyle(_:size:iconOnly:floating:)``"))
        #expect(landing.contents.contains("- ``Westron/Icon/systemName``"))
        #expect(landing.contents.contains("- ``CoreFoundation/CGFloat/space``"))
        #expect(landing.contents.contains("- ``SwiftUICore/Color/init(_:)-(Westron.Color)``"))
        #expect(landing.contents.contains("- ``SwiftUICore/Color/init(_:)-(Westron.RGB)``"))
    }

    @Test("an article holds the card's sections, a link to the site and the symbols of its call")
    func article() throws {
        let files = try generator().run()
        let button = try #require(files.first { $0.path.hasSuffix("/Components/Button-Component.md") })
        #expect(button.contents.hasPrefix("# Button\n\n<!-- Generated from spec/components/button/button.spec.yaml "))
        for heading in ["## Options", "## States", "## Accessibility", "## On Apple", "## Topics", "### The call"] {
            #expect(button.contents.contains("\n\(heading)\n"), "\(heading)")
        }
        #expect(button.contents.contains("(\(DocCCatalogs.siteURL)components/button.html)"))
        #expect(button.contents.contains("- ``SwiftUICore/View/buttonStyle(_:size:iconOnly:floating:)``"))
        #expect(button.contents.contains("- ``ButtonVariant``"))
        // The agent context's pointers to its own files are not in the archive.
        #expect(!button.contents.contains("../tokens/"))
        #expect(!button.contents.contains("the details file"))
        let icon = try #require(files.first { $0.path.hasSuffix("/Components/Icon-Component.md") })
        #expect(icon.contents.contains("- ``Icon/init(_:label:)-(Westron.Icon,LocalizedStringKey)``"))
        #expect(icon.contents.contains("- ``Icon/init(_:label:)-(Westron.Icon,S)``"))
        #expect(icon.contents.contains("- ``Icon/init(_:)``\n"))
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
