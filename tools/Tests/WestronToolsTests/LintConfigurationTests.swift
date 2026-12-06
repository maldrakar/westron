import Foundation
import Testing
import WestronLint

private func found(_ lines: [String]) -> [String] {
    RawValues.find(in: lines.joined(separator: "\n")).map { "\($0.line):\($0.kind):\($0.text)" }
}

@Suite("Raw-values lint: the marker's reason")
struct RawValuesMarkerTests {
    @Test("a marker with no reason is a violation of its own and excuses nothing")
    func markerWithoutReason() {
        #expect(
            found([
                ".padding(4) // westron-lint: allow",
                "// westron-lint: allow   ",
                ".frame(width: 20)",
                "let a = 1 /* westron-lint: allow */",
            ]) == [
                "1:size or spacing:.padding(4)",
                "1:\(RawValues.missingReason):westron-lint: allow",
                "2:\(RawValues.missingReason):westron-lint: allow",
                "3:size or spacing:width: 20",
                "4:\(RawValues.missingReason):westron-lint: allow",
            ])
        let violation = RawValues.find(in: ".padding(4) // westron-lint: allow").last
        #expect(violation?.column == 16)
        #expect(
            violation?.message
                == "exception without a reason `// westron-lint: allow`: write after it why no token fits")
    }

    @Test("each marker with a reason is an exception, counted where it stands")
    func exceptionsCounted() throws {
        let swift = try #require(RawValues.ruleSet(forPath: "View.swift"))
        let scan = swift.scan(
            [
                ".padding(4) // westron-lint: allow optical compensation",
                "// westron-lint: allow a system icon's fixed size",
                ".frame(width: 20)",
                "let turn: Double = 90  // westron-lint: allow the contract's geometry",
                ".padding(8) // westron-lint: allow",
            ].joined(separator: "\n"))
        #expect(scan.exceptions == 3)
        #expect(scan.violations.map(\.line) == [5, 5])
    }

    @Test("rule sets are picked by file extension; Swift and CSS have one, JavaScript none")
    func ruleSetsByExtension() {
        #expect(RawValues.ruleSets.map(\.language) == ["Swift", "CSS"])
        #expect(RawValues.ruleSet(forPath: "Sources/App/View.swift")?.language == "Swift")
        #expect(RawValues.ruleSet(forPath: "web/button.css")?.language == "CSS")
        #expect(RawValues.ruleSet(forPath: "web/westron.js") == nil)
        #expect(RawValues.ruleSet(forPath: "web/button.CSS") == nil)
        #expect(RawValues.ruleSet(forPath: "Sources/swift") == nil)
        #expect(RawValues.ruleSet(forPath: "Sources/.swift") == nil)
        #expect(RawValues.ruleSet(forPath: "View.Swift") == nil)
    }
}

/// A directory with files, removed when the test ends.
private final class Scratch {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("westron-lint-\(UUID().uuidString)")
        .resolvingSymlinksInPath()

    init(_ files: [String: String]) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        for (path, content) in files {
            let file = url.appendingPathComponent(path)
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try content.write(to: file, atomically: true, encoding: .utf8)
        }
    }

    deinit { try? FileManager.default.removeItem(at: url) }

    func run(_ arguments: [String] = []) -> LintCommand.Outcome {
        LintCommand.run(arguments: arguments, directory: url, prefix: "westron-lint")
    }
}

private let listing = #"{"rawValues": {"paths": ["Sources/UI"], "exclude": ["Sources/UI/Gesture.swift"]}}"#

@Suite("Raw-values lint: westron-lint.json and the run")
struct LintConfigurationTests {
    @Test("the listed paths, recursively, less the excluded ones; other languages skipped")
    func listedPaths() throws {
        let scratch = try Scratch([
            "westron-lint.json": listing,
            "Sources/UI/Screen.swift": ".padding(12)\n",
            "Sources/UI/Rows/Row.swift": ".opacity(0.4) // westron-lint: allow a pressed row\n",
            "Sources/UI/Gesture.swift": "let zone: CGFloat = 60\n",
            "Sources/UI/notes.md": ".padding(12)\n",
            "Sources/Model/Metrics.swift": "let width: CGFloat = 20\n",
        ])
        let outcome = scratch.run()
        #expect(outcome.exitCode == 1)
        #expect(outcome.output.isEmpty)
        #expect(
            outcome.errors == [
                "Sources/UI/Screen.swift:1:1: raw value (size or spacing) `.padding(12)`: use a token; "
                    + "for a deliberate exception: // westron-lint: allow <reason>",
                "westron-lint: files checked: 2, exceptions: 1, violations: 1",
            ])
    }

    @Test("a listed directory of a web library: its CSS read with CSS's rules, its script and documents skipped")
    func webSources() throws {
        let scratch = try Scratch([
            "westron-lint.json": #"{"rawValues": {"paths": ["web/src"]}}"#,
            "web/src/base.css": ":root {\n  color: var(--westron-color-text-primary);\n}\n",
            "web/src/components/chip.css":
                ".chip {\n  gap: 6px;\n  margin: -1px; /* westron-lint: allow a hairline */\n}\n",
            "web/src/westron.js": "element.style.padding = '12px';\n",
            "web/README.md": "padding: 12px;\n",
            "web/generated/tokens.css": ":root { --westron-space-50: 4px; }\n",
        ])
        let outcome = scratch.run()
        #expect(outcome.exitCode == 1)
        #expect(
            outcome.errors == [
                "web/src/components/chip.css:2:8: raw value (size or spacing) `6px`: use a token; "
                    + "for a deliberate exception: /* westron-lint: allow <reason> */",
                "westron-lint: files checked: 2, exceptions: 1, violations: 1",
            ])
        let edited = scratch.run(["web/src/components/chip.css", "web/src/westron.js", "web/generated/tokens.css"])
        #expect(edited.errors.last == "westron-lint: files checked: 1, exceptions: 1, violations: 1")
    }

    @Test("files and directories given are read only where the list covers them")
    func arguments() throws {
        let scratch = try Scratch([
            "westron-lint.json": listing,
            "Sources/UI/Screen.swift": ".padding(12)\n",
            "Sources/UI/Gesture.swift": "let zone: CGFloat = 60\n",
            "Sources/Model/Metrics.swift": "let width: CGFloat = 20\n",
        ])
        let skipped = scratch.run(["Sources/UI/Gesture.swift", scratch.url.path + "/Sources/Model/Metrics.swift"])
        #expect(skipped.exitCode == 0)
        #expect(skipped.output == ["westron-lint: files checked: 0, exceptions: 0, no violations"])
        #expect(skipped.errors.isEmpty)
        let covered = scratch.run([scratch.url.path + "/Sources/UI/Screen.swift", "Sources"])
        #expect(covered.exitCode == 1)
        #expect(covered.errors.last == "westron-lint: files checked: 1, exceptions: 0, violations: 1")

        let clean = try Scratch([
            "westron-lint.json": #"{"rawValues": {"paths": ["Sources/UI"]}}"#,
            "Sources/UI/Screen.swift": ".padding(Westron.space.m)\n",
        ])
        let cleanOutcome = clean.run()
        #expect(
            cleanOutcome.output == ["westron-lint: files checked: 1, exceptions: 0, no violations"], "\(cleanOutcome)")
    }

    @Test(
        "a usage or configuration error exits with 2",
        arguments: [
            ([:], [], "no westron-lint.json in "),
            (["westron-lint.json": "{ paths: }"], [], "westron-lint.json: not JSON"),
            (["westron-lint.json": "[]"], [], "westron-lint.json: not a JSON object"),
            (["westron-lint.json": #"{"rawValue": {"paths": []}}"#], [], #"westron-lint.json: unknown key "rawValue""#),
            (
                ["westron-lint.json": #"{"rawValues": {"path": []}}"#], [],
                #"westron-lint.json: unknown key "rawValues.path""#
            ),
            (["westron-lint.json": #"{"rawValues": {}}"#], [], #"westron-lint.json: "rawValues.paths" is missing"#),
            (
                ["westron-lint.json": #"{"rawValues": {"paths": ["A"], "exclude": "B"}}"#], [],
                #"westron-lint.json: "rawValues.exclude" is not"#
            ),
            (
                ["westron-lint.json": #"{"rawValues": {"paths": ["Sources/Gone"]}}"#], [],
                "westron-lint.json: a listed path does not exist: Sources/Gone"
            ),
            (
                ["westron-lint.json": #"{"rawValues": {"paths": [], "exclude": ["Gone"]}}"#], [],
                "westron-lint.json: an excluded path does not exist: Gone"
            ),
            (
                ["westron-lint.json": #"{"rawValues": {"paths": []}}"#], ["Gone.swift"],
                "no such file or directory: Gone.swift"
            ),
            (["westron-lint.json": #"{"rawValues": {"paths": []}}"#], ["--fix"], "unknown option --fix"),
        ] as [([String: String], [String], String)])
    func exitTwo(files: [String: String], arguments: [String], error: String) throws {
        let outcome = try Scratch(files).run(arguments)
        #expect(outcome.exitCode == 2)
        #expect(outcome.output.isEmpty)
        #expect(outcome.errors.count == 1)
        #expect(outcome.errors.first?.hasPrefix("westron-lint: " + error) == true, "\(outcome.errors)")
    }

    @Test("a linked file is covered by where it really is, the same in the walk and as an argument")
    func linkedFiles() throws {
        let outside = try Scratch(["Outside.swift": ".padding(12)\n"])
        let scratch = try Scratch([
            "westron-lint.json": #"{"rawValues": {"paths": ["Sources/UI"]}}"#,
            "Sources/UI/Screen.swift": ".padding(12)\n",
        ])
        let links = scratch.url.appendingPathComponent("Sources/UI")
        try FileManager.default.createSymbolicLink(
            at: links.appendingPathComponent("Out.swift"),
            withDestinationURL: outside.url.appendingPathComponent("Outside.swift"))
        try FileManager.default.createSymbolicLink(
            atPath: links.appendingPathComponent("Alias.swift").path, withDestinationPath: "Screen.swift")
        try FileManager.default.createSymbolicLink(
            atPath: links.appendingPathComponent("Dangling.swift").path, withDestinationPath: "Gone.swift")

        let whole = scratch.run()
        #expect(
            whole.errors == [
                "Sources/UI/Screen.swift:1:1: raw value (size or spacing) `.padding(12)`: use a token; "
                    + "for a deliberate exception: // westron-lint: allow <reason>",
                "westron-lint: files checked: 1, exceptions: 0, violations: 1",
            ], "\(whole)")
        let out = scratch.run(["Sources/UI/Out.swift"])
        #expect(out.output == ["westron-lint: files checked: 0, exceptions: 0, no violations"], "\(out)")
        let alias = scratch.run(["Sources/UI/Alias.swift", "Sources/UI/Screen.swift"])
        #expect(alias.errors.first?.hasPrefix("Sources/UI/Screen.swift:1:1:") == true, "\(alias)")
        #expect(alias.errors.last == "westron-lint: files checked: 1, exceptions: 0, violations: 1")
    }

    @Test("the walk does not follow a link to a directory, so a loop reads each file once")
    func linkLoop() throws {
        let scratch = try Scratch([
            "westron-lint.json": #"{"rawValues": {"paths": ["Screens"]}}"#,
            "Screens/A.swift": ".padding(12)\n",
            "Screens/Rows/B.swift": ".padding(12)\n",
        ])
        try FileManager.default.createSymbolicLink(
            atPath: scratch.url.appendingPathComponent("Screens/loop").path, withDestinationPath: "..")
        try FileManager.default.createSymbolicLink(
            atPath: scratch.url.appendingPathComponent("Screens/Rows/up").path, withDestinationPath: "../Rows")
        #expect(scratch.run().errors.last == "westron-lint: files checked: 2, exceptions: 0, violations: 2")
        let given = scratch.run(["Screens/loop/Screens"])
        #expect(given.errors.last == "westron-lint: files checked: 2, exceptions: 0, violations: 2", "\(given)")
    }

    @Test("hidden directories and files below a listed path are not read, in the walk or as arguments")
    func hiddenNames() throws {
        let scratch = try Scratch([
            "westron-lint.json": #"{"rawValues": {"paths": ["."]}}"#,
            "Screen.swift": ".padding(Westron.space.m)\n",
            ".build/checkouts/Dependency/View.swift": ".padding(12)\n",
            ".git/hooks/hook.swift": ".padding(12)\n",
            "Rows/.Draft.swift": ".padding(12)\n",
        ])
        #expect(scratch.run().output == ["westron-lint: files checked: 1, exceptions: 0, no violations"])
        let given = scratch.run([".build/checkouts/Dependency/View.swift", "Rows/.Draft.swift", ".git"])
        #expect(given.output == ["westron-lint: files checked: 0, exceptions: 0, no violations"], "\(given)")
    }

    @Test("westron's own westron-lint.json lists WestronUI, the web's hand-written sources and the site's layout")
    func westronsOwn() throws {
        let configuration = try LintConfiguration.load(from: repositoryRoot)
        #expect(
            configuration.paths == ["platforms/apple/Sources/WestronUI", "platforms/web/src", "platforms/web/site"])
        #expect(configuration.exclude.isEmpty)
    }
}
