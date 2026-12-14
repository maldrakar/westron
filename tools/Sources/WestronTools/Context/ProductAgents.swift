import Foundation
import WestronLint

/// The block a product keeps in its own `AGENTS.md` (decisions/0019, point 1): hand-written prose in
/// `plugins/westron/skills/westron/product-agents.md`, beside `SKILL.md` and outside the generated bundle, between two
/// marker lines that a tool finds and replaces. The agent context's generator reads it and holds it true (point 1.3),
/// so that a rename on either side fails `tools/westron generate --check`:
///
/// - the markers are there, once each, in order, with at most `maxLines` lines between them;
/// - every backticked name in the block is one the check knows: a Swift module or type `ContextNames` declares
///   (`WestronUI`, `Westron.Icon`), the skill's name, the plugin's `<name>@<marketplace>`, Antigravity CLI's command
///   `agy`, the lint's command, its configuration file and its marker with a reason, or `llms.txt`; any other
///   backticked name fails until the check learns it;
/// - the command, the configuration file's name, the marker and the issues URL are the lint's and those `SKILL.md`
///   writes;
/// - every path into the plugin, and every file of westron's repository a URL points to, exists.
enum ProductAgents {
    /// The block's file, relative to the repository root.
    static let file = AgentContext.skillDirectory + "/product-agents.md"
    /// The first marker line starts with this and ends with ` -->`; what stands between says where the block is from.
    static let beginMarker = "<!-- westron:begin"
    static let endMarker = "<!-- westron:end -->"
    /// The most lines between the markers: a product's agents read the block on every task.
    static let maxLines = 30
    static let repositoryURL = "https://github.com/maldrakar/westron"
    /// Where a gap goes, as `SKILL.md` and the block say it.
    static let issuesURL = repositoryURL + "/issues"
    static let pluginManifest = AgentContext.pluginDirectory + "/.claude-plugin/plugin.json"
    static let marketplaceManifest = ".claude-plugin/marketplace.json"
    /// Antigravity CLI's manifest and hooks of the same plugin, at its root; Claude Code reads `.claude-plugin/` and
    /// `hooks/hooks.json`.
    static let agyPluginManifest = AgentContext.pluginDirectory + "/plugin.json"
    static let agyHooks = AgentContext.pluginDirectory + "/hooks.json"
    /// Antigravity CLI's command, which the block names beside Claude Code's plugin.
    static let agyCommand = "agy"

    /// What the check reads besides the block.
    struct Inputs {
        /// The block's file.
        var text: String
        /// The text of `SKILL.md`.
        var skill: String
        /// The skill's name, from `SKILL.md`'s front matter.
        var skillName: String
        /// The plugin's `<name>@<marketplace>`, from the two manifests.
        var plugin: String
        /// Whether a path relative to the repository root exists.
        var exists: (String) -> Bool
    }

    struct Problems: Error, CustomStringConvertible {
        let problems: [String]

        var description: String {
            problems.map { "\(ProductAgents.file): \($0)" }.joined(separator: "\n")
                + "\n(the block for a product's AGENTS.md, decisions/0019, point 1.3)"
        }
    }

    /// The lines strictly between the markers, or the problem with the markers.
    static func block(_ text: String) -> (lines: [String], problem: String?) {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        let begins = lines.indices.filter { lines[$0].hasPrefix(beginMarker) }
        let ends = lines.indices.filter { lines[$0] == endMarker }
        guard begins.count == 1, ends.count == 1, let begin = begins.first, let end = ends.first, begin < end,
            lines[begin].hasSuffix(" -->")
        else {
            return (
                [],
                "the block must stand between one line that starts with `\(beginMarker)` and ends with ` -->` and, "
                    + "below it, one line `\(endMarker)`"
            )
        }
        return (Array(lines[(begin + 1)..<end]), nil)
    }

    /// The text of each backticked span, its line breaks and the indent after them made one space.
    static func spans(_ text: String) -> [String] {
        let regex = try! NSRegularExpression(pattern: "`([^`]+)`")
        let ns = NSString(string: text)
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { match in
            ns.substring(with: match.range(at: 1)).split(separator: "\n").map {
                $0.trimmingCharacters(in: .whitespaces)
            }.joined(separator: " ")
        }
    }

    /// The marker as the block writes it, `// westron-lint: allow <why no token fits>`: the lint's words after `// `,
    /// then a reason.
    static func isMarker(_ span: String) -> Bool {
        let prefix = "// " + RawValues.allowMarker + " "
        return span.hasPrefix(prefix) && !span.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces).isEmpty
    }

    static func check(_ inputs: Inputs, names: ContextNames) throws(Problems) {
        var problems: [String] = []
        let (lines, markerProblem) = block(inputs.text)
        if let markerProblem { throw Problems(problems: [markerProblem]) }
        if lines.count > maxLines {
            problems.append("the block has \(lines.count) lines between its markers, more than \(maxLines)")
        }
        let body = lines.joined(separator: "\n")
        let begin = inputs.text.split(separator: "\n").first { $0.hasPrefix(beginMarker) }.map(String.init) ?? ""
        if !begin.contains(file) {
            problems.append("the first marker line does not name where the block is from, `\(file)`")
        }

        // Every backticked name, classified; one the check does not know fails.
        var markers = 0
        for span in spans(body) {
            if span.hasPrefix(ContextNames.namespace), span.allSatisfy({ $0.isLetter || $0 == "." }) {
                if !names.swiftNames.contains(span) {
                    problems.append("`\(span)` is not a module or type westron declares")
                }
            } else if span.contains(RawValues.allowMarker) || span.hasPrefix("//") || span.hasPrefix("/*") {
                if isMarker(span) {
                    markers += 1
                } else {
                    problems.append(
                        "`\(span)` is not the lint's marker: `// \(RawValues.allowMarker)` followed by a reason")
                }
            } else if span.contains(LintCommand.verb) {
                if span != LintCommand.command && span != LintConfiguration.fileName {
                    problems.append(
                        "`\(span)` is neither the lint's command, `\(LintCommand.command)`, nor its configuration "
                            + "file, `\(LintConfiguration.fileName)`")
                }
            } else if span.contains("@") {
                if span != inputs.plugin { problems.append("`\(span)` is not the plugin, `\(inputs.plugin)`") }
            } else if span.hasSuffix(AgentContext.llmsFile) {
                if span != AgentContext.llmsFile && !span.hasSuffix("/" + AgentContext.llmsFile) {
                    problems.append("`\(span)` is not westron's `\(AgentContext.llmsFile)`")
                }
            } else if span.hasPrefix(AgentContext.pluginDirectory + "/") {
                continue  // checked below with every path into the plugin
            } else if span != inputs.skillName && span != agyCommand {
                problems.append(
                    "`\(span)` is a backticked name the check does not know: write it without backticks, or teach "
                        + "the check where it is declared (tools/Sources/WestronTools/Context/ProductAgents.swift)")
            }
        }

        // What the block must say, and say as the lint and the skill do.
        let required: [(text: String, what: String)] = [
            ("`\(LintCommand.command)`", "the lint's command"),
            ("`\(LintConfiguration.fileName)`", "the lint's configuration file"),
            ("`// \(RawValues.allowMarker) <", "the lint's marker with a reason"),
            (issuesURL, "the issues URL"),
        ]
        for item in required {
            if !body.contains(item.text) { problems.append("the block does not write \(item.what), \(item.text)") }
            if !inputs.skill.contains(item.text) {
                problems.append("SKILL.md does not write \(item.what) as the block does, \(item.text)")
            }
        }
        if markers == 0 { problems.append("the block does not write the lint's marker with a reason") }

        // Every path into the plugin, and every file of the repository a URL points to, exists.
        for path in repositoryPaths(inputs.text) where !inputs.exists(path) {
            problems.append("`\(path)` does not exist in westron's repository")
        }

        if !problems.isEmpty { throw Problems(problems: problems) }
    }

    /// The repository paths a text names: each path into the plugin, `plugins/westron/…`, and the file each URL into
    /// westron's repository on `main` points to, `…/blob/main/llms.txt`.
    static func repositoryPaths(_ text: String) -> [String] {
        let tail = "[A-Za-z0-9_./-]*[A-Za-z0-9_]"
        let patterns = [
            "(" + NSRegularExpression.escapedPattern(for: AgentContext.pluginDirectory + "/") + tail + ")",
            NSRegularExpression.escapedPattern(for: repositoryURL + "/blob/main/") + "(" + tail + ")",
        ]
        let ns = NSString(string: text)
        return patterns.flatMap { pattern in
            try! NSRegularExpression(pattern: pattern).matches(in: text, range: NSRange(location: 0, length: ns.length))
                .map { ns.substring(with: $0.range(at: 1)) }
        }
    }

    /// The `name:` of a Markdown file's front matter, between its first two `---` lines.
    static func frontMatterName(_ text: String) -> String? {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        guard lines.first == "---" else { return nil }
        return lines.dropFirst().prefix { $0 != "---" }.first { $0.hasPrefix("name: ") }.map {
            $0.dropFirst("name: ".count).trimmingCharacters(in: .whitespaces)
        }
    }

    /// The inputs from the repository at `root`.
    static func inputs(root: String) throws -> Inputs {
        func read(_ path: String) throws -> String {
            try String(contentsOfFile: root + "/" + path, encoding: .utf8)
        }
        let skill = try read(AgentContext.skillDirectory + "/SKILL.md")
        let skillName = frontMatterName(skill) ?? ""
        let plugin = try JSON.parse(try read(pluginManifest))["name"]?.string ?? ""
        let marketplace = try JSON.parse(try read(marketplaceManifest))["name"]?.string ?? ""
        return Inputs(
            text: try read(file), skill: skill, skillName: skillName, plugin: plugin + "@" + marketplace,
            exists: { FileManager.default.fileExists(atPath: root + "/" + $0) })
    }
}
