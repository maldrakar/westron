import Foundation

/// `westron-lint.json`: what the lint reads, at the root of the package that depends on westron, and at westron's own
/// root (decisions/0019, point 2.2).
///
/// ```json
/// { "rawValues": { "paths": ["Sources/App/Screens"], "exclude": ["Sources/App/Screens/Gesture.swift"] } }
/// ```
///
/// Paths are files or directories relative to the file's directory; a directory is read recursively; `exclude` takes
/// the same forms and is left out of what `paths` gives. Every listed path must exist. Any other key is an error, so
/// that a misspelt one does not quietly check nothing.
public struct LintConfiguration: Equatable, Sendable {
    public static let fileName = "westron-lint.json"

    /// The directory of the file: listed paths and the output's paths are relative to it.
    public let directory: URL
    public let paths: [String]
    public let exclude: [String]

    public init(directory: URL, paths: [String], exclude: [String] = []) {
        self.directory = directory
        self.paths = paths
        self.exclude = exclude
    }

    /// Reads `westron-lint.json` from a directory.
    public static func load(from directory: URL) throws(LintError) -> LintConfiguration {
        let file = directory.appendingPathComponent(fileName)
        guard let data = FileManager.default.contents(atPath: file.path) else {
            throw LintError(
                "no \(fileName) in \(directory.path): it lists the paths to check, "
                    + #"such as {"rawValues": {"paths": ["Sources/App"]}} (decisions/0019)"#)
        }
        return try parse(data, directory: directory)
    }

    /// Parses the file's content; `directory` is where it stands.
    public static func parse(_ data: Data, directory: URL) throws(LintError) -> LintConfiguration {
        func fail(_ problem: String) -> LintError { LintError("\(fileName): \(problem)") }
        let json: Any
        do {
            json = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw fail("not JSON: \(error.localizedDescription)")
        }
        guard let top = json as? [String: Any] else { throw fail("not a JSON object") }
        if let unknown = top.keys.filter({ $0 != "rawValues" }).sorted().first {
            throw fail("unknown key \"\(unknown)\"; the one key is \"rawValues\"")
        }
        guard let rawValues = top["rawValues"] as? [String: Any] else {
            throw fail("\"rawValues\" is missing or not an object")
        }
        if let unknown = rawValues.keys.filter({ $0 != "paths" && $0 != "exclude" }).sorted().first {
            throw fail("unknown key \"rawValues.\(unknown)\"; the keys are \"paths\" and \"exclude\"")
        }
        guard let paths = rawValues["paths"] as? [String] else {
            throw fail("\"rawValues.paths\" is missing or not a list of strings")
        }
        let exclude: [String]
        switch rawValues["exclude"] {
        case nil: exclude = []
        case let list as [String]: exclude = list
        default: throw fail("\"rawValues.exclude\" is not a list of strings")
        }
        if let empty = (paths + exclude).first(where: \.isEmpty) {
            throw fail("an empty path \"\(empty)\"")
        }
        return LintConfiguration(directory: directory, paths: paths, exclude: exclude)
    }
}

/// A usage or configuration error: the lint exits with 2.
public struct LintError: Error, Equatable, CustomStringConvertible {
    public let description: String

    public init(_ description: String) {
        self.description = description
    }
}
