import Foundation

/// The "no raw values" lint: in UI code built from westron, colors, type, sizes, spacing, radii, opacity and motion
/// come only from tokens (decisions/0005, 0019). westron runs it on `WestronUI`, a product on the paths its
/// `westron-lint.json` lists, with the same rules.
///
/// An exception for one line: the marker `westron-lint: allow` followed by a reason, in a comment on the line or alone
/// on the line above (`// westron-lint: allow <reason>` in Swift, `/* westron-lint: allow <reason> */` in CSS). A
/// marker with no reason excuses nothing and is a violation of its own. There is no marker for a file or a block, so
/// every exception is counted where it stands.
///
/// The rules are picked by a file's extension (`ruleSet(forPath:)`); a file whose extension has no rule set is not
/// read. Swift (`RawValues+Swift.swift`) and CSS (`RawValues+CSS.swift`, which lists what it takes as raw and what
/// not) have one; JavaScript has none, so `platforms/web/src/westron.js` is not read. Another language adds its set to
/// `ruleSets`, with its own comment syntax.
public enum RawValues {
    /// The marker's words, the same in every language; the reason follows them.
    public static let allowMarker = "westron-lint: allow"
    /// The kind of the violation a marker with no reason is.
    public static let missingReason = "exception without a reason"

    public struct Violation: Equatable, Sendable {
        public let line: Int
        public let column: Int
        public let text: String
        /// `color`, `font`, `size or spacing`, `opacity or scale`, `animation`, in CSS also `angle`, `z-index` and
        /// `number in a custom property`, or `missingReason`.
        public let kind: String
        /// What follows `path:line:column: ` in the output.
        public let message: String

        public init(line: Int, column: Int, text: String, kind: String, message: String) {
            self.line = line
            self.column = column
            self.text = text
            self.kind = kind
            self.message = message
        }
    }

    /// What a file holds: its violations, in order, and its exceptions, the markers with a reason it accepts, each
    /// counted where it stands.
    public struct Scan: Equatable, Sendable {
        public var violations: [Violation]
        public var exceptions: Int

        public init(violations: [Violation] = [], exceptions: Int = 0) {
            self.violations = violations
            self.exceptions = exceptions
        }
    }

    /// The rules of one language and the file extensions they read.
    public struct RuleSet: Sendable {
        public let language: String
        /// Extensions without the dot, compared case-sensitively.
        public let extensions: Set<String>
        public let scan: @Sendable (String) -> Scan
    }

    /// Every language the lint reads.
    public static let ruleSets: [RuleSet] = [
        RuleSet(language: "Swift", extensions: ["swift"], scan: { swiftScan($0) }),
        RuleSet(language: "CSS", extensions: ["css"], scan: { cssScan($0) }),
    ]

    /// The rule set for a file, by its extension; nil when no language the lint reads has it.
    public static func ruleSet(forPath path: String) -> RuleSet? {
        let name = path.split(separator: "/").last.map(String.init) ?? path
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return nil }
        let pathExtension = String(name[name.index(after: dot)...])
        return ruleSets.first { $0.extensions.contains(pathExtension) }
    }

    /// The violations in Swift source.
    public static func find(in source: String) -> [Violation] {
        swiftScan(source).violations
    }

    /// The reason after a marker in a comment's text: what stands after the marker's words, trimmed, up to the end of a
    /// block comment. Nil when the text has no marker; empty when the marker has no reason.
    static func reason(in text: String, blockCommentEnd: String?) -> (column: Int, reason: String)? {
        guard let range = text.range(of: allowMarker) else { return nil }
        var rest = text[range.upperBound...]
        if let blockCommentEnd, let end = rest.range(of: blockCommentEnd) {
            rest = rest[..<end.lowerBound]
        }
        let reason = String(rest).trimmingCharacters(in: .whitespaces)
        return (text.distance(from: text.startIndex, to: range.lowerBound) + 1, reason)
    }
}
