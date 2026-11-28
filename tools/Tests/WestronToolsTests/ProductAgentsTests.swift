import Foundation
import Testing
import WestronLint

@testable import WestronTools

private func path(_ relative: String) -> String { repositoryRoot.appendingPathComponent(relative).path }

private func read(_ relative: String) throws -> String {
    try String(contentsOfFile: path(relative), encoding: .utf8)
}

/// The names the generator looks up, from the real contracts and tokens.
private func names() throws -> ContextNames {
    let contracts = try ContractCheck.files(in: path(ContractCheck.defaultDirectory)).map { file in
        (text: try String(contentsOfFile: file, encoding: .utf8), source: file)
    }
    let model = try AppleTokenModel(Resolution(resolverFile: path(TokenCheck.defaultResolver)))
    let sources = AgentContext.Sources(
        contracts: contracts, icons: try IconRegistry.load(file: path(IconRegistry.defaultFile)), conventions: "",
        chapters: [], readme: nil)
    let cards = try AgentContext.cards(
        sources, textRoles: model.textRoles.map { AppleTokensSwift.reference($0.members) },
        categories: model.categories?.categories.map(\.caseName) ?? [])
    return ContextNames(model: model, functions: Set(cards.first?.expected.functions.map(\.name) ?? []))
}

/// The problems of the real block with one change, or none.
private func problems(
    _ change: (inout ProductAgents.Inputs) -> Void = { _ in }
) throws -> [String] {
    var inputs = try ProductAgents.inputs(root: repositoryRoot.path)
    change(&inputs)
    do {
        try ProductAgents.check(inputs, names: try names())
        return []
    } catch {
        return error.problems
    }
}

private func replacing(_ old: String, _ new: String) -> (inout ProductAgents.Inputs) -> Void {
    { inputs in
        precondition(inputs.text.contains(old), "the block writes \(old)")
        inputs.text = inputs.text.replacingOccurrences(of: old, with: new)
    }
}

@Suite("The block for a product's AGENTS.md")
struct ProductAgentsTests {
    @Test("the real block passes: its names, its marker, its command, its paths")
    func realBlock() throws {
        #expect(try problems() == [])
        let inputs = try ProductAgents.inputs(root: repositoryRoot.path)
        #expect(inputs.plugin == "westron@westron")
        #expect(inputs.skillName == "westron")
        let block = ProductAgents.block(inputs.text)
        #expect(block.problem == nil)
        #expect(block.lines.count <= ProductAgents.maxLines)
        #expect(ProductAgents.repositoryPaths(inputs.text) == [ProductAgents.file, AgentContext.llmsFile])
    }

    @Test("generation runs the check, and links the block from the index and llms.txt")
    func generation() throws {
        let contracts = try ContractCheck.files(in: path(ContractCheck.defaultDirectory)).map { file in
            (text: try String(contentsOfFile: file, encoding: .utf8), source: file)
        }
        var sources = AgentContext.Sources(
            contracts: contracts, icons: try IconRegistry.load(file: path(IconRegistry.defaultFile)),
            conventions: try read(AgentContext.conventionsFile), chapters: [], readme: nil)
        let tokens = try AppleTokenModel(Resolution(resolverFile: path(TokenCheck.defaultResolver)))
        sources.productAgents = try ProductAgents.inputs(root: repositoryRoot.path)
        let files = try AgentContext.files(sources, tokens: tokens)
        let index = try #require(files.first { $0.path == AgentContext.outputDirectory + "/index.md" }).contents
        #expect(index.contains("\n- [The block for a product's AGENTS.md](../product-agents.md): "))
        let llms = try #require(files.first { $0.path == AgentContext.llmsFile }).contents
        #expect(llms.contains("\n- [The block for a product's AGENTS.md](\(ProductAgents.file)): "))

        replacing("`Westron.Category`", "`Westron.ListColor`")(&sources.productAgents!)
        #expect(throws: ProductAgents.Problems.self) { try AgentContext.files(sources, tokens: tokens) }
    }

    @Test("a renamed westron name fails generation")
    func renamedName() throws {
        let found = try problems(replacing("`Westron.Icon`", "`Westron.Glyph`"))
        #expect(found == ["`Westron.Glyph` is not a module or type westron declares"])
        #expect(try problems(replacing("`WestronContract`", "`WestronModels`")).count == 2, "twice in the block")
        #expect(try problems(replacing("`westron@westron`", "`westron@maldrakar`")).count == 1)
        let unknown = try problems(replacing("`westron` of the plugin", "`westron-ui` of the plugin"))
        #expect(unknown.count == 1 && unknown[0].hasPrefix("`westron-ui` is a backticked name the check does not know"))
    }

    @Test("a changed marker, or a marker without a reason, fails generation")
    func changedMarker() throws {
        let marker = "`// westron-lint: allow <why no token fits>`"
        let changed = try problems(replacing(marker, "`// westron-lint: ignore <why no token fits>`"))
        #expect(changed.contains { $0.hasPrefix("`// westron-lint: ignore <why no token fits>` is not the lint's") })
        #expect(changed.contains("the block does not write the lint's marker with a reason"))
        let bare = try problems(replacing(marker, "`// westron-lint: allow`"))
        #expect(
            bare.contains(
                "`// westron-lint: allow` is not the lint's marker: `// westron-lint: allow` followed by a reason"))
        #expect(try problems(replacing(marker, "`/* westron-lint: allow <why> */`")).count >= 1)
    }

    @Test("a block over 30 lines between its markers fails generation")
    func tooLong() throws {
        let filler = String(repeating: "More words.\n", count: ProductAgents.maxLines)
        let found = try problems(replacing("## UI from westron\n", "## UI from westron\n" + filler))
        #expect(found.count == 1 && found[0].hasSuffix("lines between its markers, more than 30"))
    }

    @Test("missing or doubled markers fail generation")
    func markers() throws {
        let missing = try problems(replacing(ProductAgents.endMarker, "<!-- westron:stop -->"))
        #expect(missing.count == 1 && missing[0].hasPrefix("the block must stand between one line"))
        #expect(
            try problems { $0.text += "\n" + ProductAgents.endMarker + "\n" }.first?.hasPrefix(
                "the block must stand between") == true)
    }

    @Test("the command, the configuration file and the issues URL are the lint's and the skill's")
    func commandAndConfiguration() throws {
        #expect(LintCommand.command == "swift package westron-lint")
        #expect(LintConfiguration.fileName == "westron-lint.json")
        let command = try problems(replacing("`swift package westron-lint`", "`swift run westron-lint`"))
        #expect(command.contains { $0.hasPrefix("`swift run westron-lint` is neither the lint's command") })
        #expect(command.contains { $0.hasPrefix("the block does not write the lint's command") })
        let file = try problems(replacing("`westron-lint.json`", "`.westron-lint.json`"))
        #expect(file.contains { $0.hasPrefix("`.westron-lint.json` is neither") })
        let url = try problems(replacing(ProductAgents.issuesURL, ProductAgents.repositoryURL + "/discussions"))
        #expect(url == ["the block does not write the issues URL, \(ProductAgents.issuesURL)"])
        let skill = try problems {
            $0.skill = $0.skill.replacingOccurrences(of: "westron-lint.json", with: "lint.json")
        }
        #expect(
            skill == ["SKILL.md does not write the lint's configuration file as the block does, `westron-lint.json`"])
    }

    @Test("a path into the plugin or a file a URL points to that does not exist fails generation")
    func paths() throws {
        let moved = try problems(replacing("skills/westron/product-agents.md", "skills/westron/agents.md"))
        #expect(moved.contains("`plugins/westron/skills/westron/agents.md` does not exist in westron's repository"))
        #expect(moved.contains { $0.hasPrefix("the first marker line does not name where the block is from") })
        let url = try problems(replacing("blob/main/llms.txt", "blob/main/llm.txt"))
        #expect(url == ["`llm.txt` does not exist in westron's repository"])
    }

    @Test("the root package declares the lint's verb, and the plugin's hook and command use the same names")
    func everyEntryPoint() throws {
        #expect(try read("Package.swift").contains("verb: \"\(LintCommand.verb)\""))
        let hook = try read(AgentContext.pluginDirectory + "/hooks/westron-lint.sh")
        #expect(hook.contains("swift package \"$verb\"") && hook.contains("verb=\(LintCommand.verb)"))
        #expect(hook.contains("config=\(LintConfiguration.fileName)"))
        #expect(try read(AgentContext.pluginDirectory + "/hooks/hooks.json").contains("hooks/westron-lint.sh"))
        let adopt = try read(AgentContext.pluginDirectory + "/skills/adopt/SKILL.md")
        #expect(ProductAgents.frontMatterName(adopt) == "adopt")
        for text in [
            ProductAgents.beginMarker, ProductAgents.endMarker, "skills/westron/product-agents.md",
            LintConfiguration.fileName, LintCommand.command, "disable-model-invocation: true",
        ] {
            #expect(adopt.contains(text), "the command writes \(text)")
        }
        #expect(try read(ProductAgents.file).contains("`/westron:adopt`"))
    }
}

extension Error {
    fileprivate var problems: [String] { (self as? ProductAgents.Problems)?.problems ?? ["\(self)"] }
}
