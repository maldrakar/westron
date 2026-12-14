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
        let unknown = try problems(replacing("`westron` of westron's plugin", "`westron-ui` of westron's plugin"))
        #expect(unknown.count == 1 && unknown[0].hasPrefix("`westron-ui` is a backticked name the check does not know"))
        let cli = try problems(replacing("(`agy`)", "(`antigravity`)"))
        #expect(cli.count == 1 && cli[0].hasPrefix("`antigravity` is a backticked name the check does not know"))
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
        #expect(try read(ProductAgents.file).contains("`/adopt` in Antigravity"))
        #expect(adopt.contains("../westron/product-agents.md"), "agy sets no CLAUDE_PLUGIN_ROOT")
        #expect(adopt.contains("/adopt in Antigravity CLI (agy)"))
    }

    @Test("the plugin loads in Antigravity CLI too: its manifest and hooks.json at the root run the same hook")
    func antigravity() throws {
        let block = ProductAgents.block(try read(ProductAgents.file)).lines.joined(separator: "\n")
        #expect(block.contains("`\(ProductAgents.agyCommand)`") && block.contains("`westron@westron`"))

        let claude = try JSON.parse(try read(ProductAgents.pluginManifest))
        let manifest = try JSON.parse(try read(ProductAgents.agyPluginManifest))
        #expect(manifest["name"]?.string == claude["name"]?.string)
        #expect(manifest["description"]?.string == claude["description"]?.string)
        #expect(manifest["version"]?.string?.isEmpty == false)

        // agy runs a plugin's hooks in its directory and warns of ${PLUGIN_ROOT}: the command is relative.
        let text = try read(ProductAgents.agyHooks)
        #expect(!text.contains("${"))
        let hooks = try JSON.parse(text)
        let entry = try #require(hooks["westron"]?["PostToolUse"]?.elements?.first)
        let matcher = try #require(entry["matcher"]?.string).split(separator: "|").map(String.init)
        for tool in ["edit_file", "write_file", "replace_file_content", "multi_replace_file_content", "write_to_file"] {
            #expect(matcher.contains(tool), "the hook runs after \(tool)")
        }
        let command = try #require(entry["hooks"]?.elements?.first)
        #expect(command["type"]?.string == "command")
        #expect(command["command"]?.string == "./hooks/westron-lint.sh")
        #expect(
            FileManager.default.isExecutableFile(atPath: path(AgentContext.pluginDirectory + "/hooks/westron-lint.sh")))
        #expect(FileManager.default.isExecutableFile(atPath: path(AgentContext.pluginDirectory + "/install-agy.sh")))

        // The hook answers agy with JSON on stdout, always exit 0 (tools/westron-lint-hook-test.sh runs it).
        let hook = try read(AgentContext.pluginDirectory + "/hooks/westron-lint.sh")
        #expect(hook.contains("toolCall") && hook.contains("overwriteResult") && hook.contains("conversationId"))
    }

    @Test("the hook tells a finding by what the plugin and the lint write, so a rewording on either side fails here")
    func hookFindings() throws {
        let hook = try read(AgentContext.pluginDirectory + "/hooks/westron-lint.sh")
        let pluginFound = try #require(assignment("plugin_found", in: hook))
        let rawValue = try #require(assignment("raw_value", in: hook))
        let noReason = try #require(assignment("no_reason", in: hook))
        let violations = try #require(assignment("violations", in: hook))
        let counted = try Regex(violations)
        #expect(hook.contains(#"grep -qF -e "$plugin_found" -e "$raw_value" -e "$no_reason""#))
        #expect(hook.contains(#"grep -qE "^$verb: .*$violations""#))

        // The plugin's message for the lint's exit 1, rendered from its source.
        let plugin = try read("platforms/apple/Plugins/WestronLintPlugin/WestronLintPlugin.swift")
        let template = try #require(plugin.firstMatch(of: #/Diagnostics\.error\("(.*)"\)/#)?.output.1)
        let meaning = try #require(plugin.firstMatch(of: #/case 1: "([^"]*)"/#)?.output.1)
        let message = String(template)
            .replacingOccurrences(of: #"\(status)"#, with: "1")
            .replacingOccurrences(of: #"\(meaning)"#, with: String(meaning))
        #expect(message.contains(pluginFound), "the plugin writes \(message)")

        // The lint's report, as the executable writes it: its prefix is the verb.
        #expect(try read("platforms/apple/Sources/westron-lint/main.swift").contains("prefix: LintCommand.verb"))
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("westron-hook-\(UUID().uuidString)").resolvingSymlinksInPath()
        defer { try? FileManager.default.removeItem(at: directory) }
        let sources = directory.appendingPathComponent("Sources")
        try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
        try #"{"rawValues": {"paths": ["Sources"]}}"#.write(
            to: directory.appendingPathComponent(LintConfiguration.fileName), atomically: true, encoding: .utf8)
        let file = sources.appendingPathComponent("View.swift")
        try "let a = Text(\"x\").padding(12)\n// westron-lint: allow\nlet b = Text(\"y\")\n".write(
            to: file, atomically: true, encoding: .utf8)
        let found = LintCommand.run(arguments: [], directory: directory, prefix: LintCommand.verb)
        #expect(found.exitCode == 1)
        let findings = found.errors.dropLast()
        #expect(findings.count == 2)
        #expect(findings.contains { $0.contains(rawValue) } && findings.contains { $0.contains(noReason) })
        let summary = try #require(found.errors.last)
        #expect(summary.hasPrefix(LintCommand.verb + ": ") && summary.contains(counted))

        try "let b = Text(\"y\")\n".write(to: file, atomically: true, encoding: .utf8)
        let clean = LintCommand.run(arguments: [], directory: directory, prefix: LintCommand.verb)
        #expect(clean.exitCode == 0 && clean.output.count == 1)
        #expect(!clean.output[0].contains(counted))
    }
}

/// The value of a `name='value'` line of a shell script.
private func assignment(_ name: String, in script: String) -> String? {
    let prefix = name + "='"
    return script.split(separator: "\n").lazy
        .filter { $0.hasPrefix(prefix) && $0.hasSuffix("'") }
        .map { String($0.dropFirst(prefix.count).dropLast()) }
        .first
}

extension Error {
    fileprivate var problems: [String] { (self as? ProductAgents.Problems)?.problems ?? ["\(self)"] }
}

extension JSON {
    fileprivate var elements: [JSON]? {
        if case .array(let elements) = self { return elements }
        return nil
    }
}
