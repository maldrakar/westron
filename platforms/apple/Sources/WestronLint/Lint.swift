import Foundation

/// One run of the lint over what a configuration lists: the file walk, the rule set of each file, the counts.
public struct LintReport: Equatable, Sendable {
    public struct Finding: Equatable, Sendable {
        /// Relative to the configuration's directory, or absolute when the file is outside it.
        public let path: String
        public let violation: RawValues.Violation

        /// `path:line:column: message`.
        public var description: String {
            "\(path):\(violation.line):\(violation.column): \(violation.message)"
        }
    }

    public let findings: [Finding]
    public let filesChecked: Int
    public let exceptions: Int

    /// 0 when nothing was found, 1 otherwise; a usage or configuration error, 2, is thrown before a report exists.
    public var exitCode: Int32 { findings.isEmpty ? 0 : 1 }

    /// The last line: `files checked: N, exceptions: E, no violations` or `…, violations: V`.
    public var summary: String {
        "files checked: \(filesChecked), exceptions: \(exceptions), "
            + (findings.isEmpty ? "no violations" : "violations: \(findings.count)")
    }
}

/// The command both entry points run, `swift package westron-lint` (through the `westron-lint` executable) and
/// `tools/westron lint raw-values`: `westron-lint.json` in a directory, over its paths or the arguments it covers.
public enum LintCommand {
    /// The command plugin's verb, as the root package's manifest declares it.
    public static let verb = "westron-lint"
    /// How a package that depends on westron runs the lint; the block for a product's AGENTS.md and the skill name
    /// it (decisions/0019), and the agent context's check holds them to this.
    public static let command = "swift package " + verb

    public struct Outcome: Equatable, Sendable {
        /// 0, nothing found; 1, raw values or a marker without a reason; 2, a usage or configuration error.
        public let exitCode: Int32
        /// For standard output: the summary when nothing was found.
        public let output: [String]
        /// For standard error: each violation, then the summary; or the error.
        public let errors: [String]
    }

    /// `prefix` starts the summary and the error line (`westron-lint`, `raw-values`).
    public static func run(arguments: [String], directory: URL, prefix: String) -> Outcome {
        let report: LintReport
        do {
            if let option = arguments.first(where: { $0.hasPrefix("-") }) {
                throw LintError("unknown option \(option); the arguments are files and directories")
            }
            report = try LintConfiguration.load(from: directory).run(arguments: arguments, base: directory)
        } catch {
            return Outcome(exitCode: 2, output: [], errors: ["\(prefix): \(error)"])
        }
        let summary = "\(prefix): \(report.summary)"
        let findings = report.findings.map(\.description)
        return report.exitCode == 0
            ? Outcome(exitCode: 0, output: [summary], errors: [])
            : Outcome(exitCode: report.exitCode, output: [], errors: findings + [summary])
    }
}

extension LintConfiguration {
    /// Checks the listed paths or, when `arguments` are given, those files and directories of them the list covers;
    /// the rest is skipped, so a hook can pass every edited file. Relative arguments resolve against `base`.
    /// Throws when a listed path or an argument does not exist, or a file cannot be read as UTF-8.
    ///
    /// One rule for both: a file is covered by where it really is. Every path, listed, excluded, given or met in a
    /// directory, is taken with its symbolic links resolved; a file is covered when that real path is inside a listed
    /// path, below it in no hidden directory (`.build`, `.git`), and inside no excluded path. The walk of a directory
    /// skips hidden names and does not follow a link to a directory, so each real file is read once and a loop reads
    /// nothing twice.
    public func run(arguments: [String] = [], base: URL) throws(LintError) -> LintReport {
        let included = try resolve(paths, what: "a listed path")
        let excluded = try resolve(exclude, what: "an excluded path")
        func covered(_ file: URL) -> Bool {
            included.contains { Self.contains($0, file) && !Self.hidden(file, below: $0) }
                && !excluded.contains { Self.contains($0, file) }
        }

        var candidates: [URL] = []
        if arguments.isEmpty {
            for path in included { candidates += try Self.files(at: path) }
        } else {
            for argument in arguments {
                let url = Self.absolute(argument, base: base)
                guard FileManager.default.fileExists(atPath: url.path) else {
                    throw LintError("no such file or directory: \(argument)")
                }
                candidates += try Self.files(at: url)
            }
        }
        var seen: Set<String> = []
        let files = candidates.filter { covered($0) && seen.insert($0.path).inserted }

        var findings: [LintReport.Finding] = []
        var exceptions = 0
        var checked = 0
        for file in files {
            guard let ruleSet = RawValues.ruleSet(forPath: file.path) else { continue }
            guard let data = FileManager.default.contents(atPath: file.path),
                let source = String(data: data, encoding: .utf8)
            else { throw LintError("cannot read \(file.path) as UTF-8 text") }
            checked += 1
            let scan = ruleSet.scan(source)
            exceptions += scan.exceptions
            let path = display(file)
            findings += scan.violations.map { LintReport.Finding(path: path, violation: $0) }
        }
        return LintReport(findings: findings, filesChecked: checked, exceptions: exceptions)
    }

    private func resolve(_ list: [String], what: String) throws(LintError) -> [URL] {
        try list.map { (path: String) throws(LintError) -> URL in
            let url = Self.absolute(path, base: directory)
            guard FileManager.default.fileExists(atPath: url.path) else {
                throw LintError("\(Self.fileName): \(what) does not exist: \(path)")
            }
            return url
        }
    }

    private func display(_ file: URL) -> String {
        let root = Self.absolute(".", base: directory).path
        let prefix = root.hasSuffix("/") ? root : root + "/"
        return file.path.hasPrefix(prefix) ? String(file.path.dropFirst(prefix.count)) : file.path
    }

    /// A path made absolute against a base, standardized, with symbolic links resolved, so that the same file reached
    /// two ways compares equal.
    static func absolute(_ path: String, base: URL) -> URL {
        let url = path.hasPrefix("/") ? URL(fileURLWithPath: path) : base.appendingPathComponent(path)
        return url.standardizedFileURL.resolvingSymlinksInPath()
    }

    /// Whether `file` is `root` or inside it.
    static func contains(_ root: URL, _ file: URL) -> Bool {
        let rootComponents = root.pathComponents
        let fileComponents = file.pathComponents
        return fileComponents.count >= rootComponents.count
            && Array(fileComponents.prefix(rootComponents.count)) == rootComponents
    }

    /// Whether a component of `file`'s path below `root` is hidden (starts with a dot).
    static func hidden(_ file: URL, below root: URL) -> Bool {
        file.pathComponents.dropFirst(root.pathComponents.count).contains { $0.hasPrefix(".") }
    }

    /// The files at a path, with symbolic links resolved: the file itself, or every file inside a directory,
    /// recursively, in a stable order. Inside a directory, hidden names are skipped, a link to a file gives the file it
    /// resolves to, and a link to a directory is not followed.
    static func files(at url: URL) throws(LintError) -> [URL] {
        let url = url.resolvingSymlinksInPath()
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else { return [] }
        guard isDirectory.boolValue else { return [url] }
        let names: [String]
        do {
            names = try FileManager.default.contentsOfDirectory(atPath: url.path)
        } catch {
            throw LintError("cannot list \(url.path): \(error.localizedDescription)")
        }
        var result: [URL] = []
        for name in names.sorted() where !name.hasPrefix(".") {
            let entry = url.appendingPathComponent(name).standardizedFileURL
            let type = try? FileManager.default.attributesOfItem(atPath: entry.path)[.type] as? FileAttributeType
            if type == .typeSymbolicLink {
                var target: ObjCBool = false
                let resolved = entry.resolvingSymlinksInPath()
                guard FileManager.default.fileExists(atPath: resolved.path, isDirectory: &target), !target.boolValue
                else { continue }
                result.append(resolved)
            } else {
                result += try files(at: entry)
            }
        }
        return result
    }
}
