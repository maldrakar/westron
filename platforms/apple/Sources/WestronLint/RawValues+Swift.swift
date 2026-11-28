import Foundation

/// Swift's rule set: SwiftUI's and UIKit's literal colors, font sizes, layout labels, opacity, scale and motion
/// parameters. 0 is allowed, and 1 for opacity and scale. Comments are skipped.
extension RawValues {
    struct Rule {
        let kind: String
        let pattern: Regex<AnyRegexOutput>
        /// Allowed numbers: if the first captured group is one of them, the match is skipped.
        let allowed: Set<Double>

        init(_ kind: String, _ pattern: String, allowed: Set<Double> = []) {
            self.kind = kind
            // The patterns are constants, so a bad one is a programming error that every test run catches.
            self.pattern = try! Regex(pattern).wordBoundaryKind(.simple)
            self.allowed = allowed
        }
    }

    static func swiftRules() -> [Rule] {
        let number = #"(-?\d+(?:\.\d+)?)"#
        let layoutLabels = [
            "spacing", "cornerRadius", "radius", "lineWidth", "width", "height", "minWidth", "idealWidth", "maxWidth",
            "minHeight", "idealHeight", "maxHeight", "minLength", "top", "leading", "bottom", "trailing", "x", "y",
        ].joined(separator: "|")
        let motionLabels = ["duration", "response", "dampingFraction", "bounce", "blendDuration", "delay"]
            .joined(separator: "|")
        return [
            Rule(
                "color",
                #"\b(?:Color|UIColor|NSColor)\(\s*(?:red|hue|white|\.sRGB|\.displayP3|hex)\s*[:,]|#colorLiteral\("#),
            Rule("color", ##""#[0-9a-fA-F]{3,8}""##),
            Rule("font", #"\bsize:\s*"# + number),
            Rule("font", #"\.(?:lineSpacing|tracking|kerning)\(\s*"# + number + #"\s*\)"#, allowed: [0]),
            Rule(
                "size or spacing", #"\bCGFloat\s*(?:=\s*"# + number + #"|\(\s*"# + number + #"\s*\))"#, allowed: [0]),
            Rule("size or spacing", #"\b(?:"# + layoutLabels + #"):\s*"# + number, allowed: [0]),
            Rule(
                "size or spacing",
                #"\.(?:padding|cornerRadius)\(\s*(?:(?:\.\w+|\[[^\]]*\])\s*,\s*)?"# + number + #"\s*\)"#,
                allowed: [0]),
            Rule("opacity or scale", #"\.(?:opacity|scaleEffect)\(\s*"# + number + #"\s*\)"#, allowed: [0, 1]),
            Rule("animation", #"\b(?:"# + motionLabels + #"):\s*"# + number, allowed: [0]),
        ]
    }

    static func swiftScan(_ source: String) -> Scan {
        let rules = swiftRules()
        let lines = source.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
        var scan = Scan()
        var inBlockComment = false
        for (index, rawLine) in lines.enumerated() {
            var line = rawLine
            if inBlockComment {
                guard let end = line.range(of: "*/") else { continue }
                blank(&line, line.startIndex..<end.upperBound)
                inBlockComment = false
            }
            while let start = line.range(of: "/*"),
                let end = line.range(of: "*/", range: start.upperBound..<line.endIndex)
            {
                blank(&line, start.lowerBound..<end.upperBound)
            }
            if let blockStart = line.range(of: "/*") {
                inBlockComment = true
                line = String(line[..<blockStart.lowerBound])
            }
            if let commentStart = line.range(of: "//") {
                line = String(line[..<commentStart.lowerBound])
            }

            // A marker on this line: an exception when it has a reason, a violation when it has none. One alone on the
            // line above was counted or reported on that line, and excuses this one.
            let marker = reason(in: rawLine, blockCommentEnd: "*/")
            if let marker, !marker.reason.isEmpty {
                scan.exceptions += 1
            } else if let marker {
                scan.violations.append(
                    Violation(
                        line: index + 1, column: marker.column, text: allowMarker, kind: missingReason,
                        message: "\(missingReason) `// \(allowMarker)`: write after it why no token fits"))
            }
            let previous = index > 0 ? lines[index - 1] : ""
            let markerAbove =
                previous.trimmingCharacters(in: .whitespaces).hasPrefix("//")
                ? reason(in: previous, blockCommentEnd: nil) : nil
            let excused = marker.map { !$0.reason.isEmpty } == true || markerAbove.map { !$0.reason.isEmpty } == true

            var found: [Violation] = []
            for rule in rules {
                for match in line.matches(of: rule.pattern) {
                    let captured = match.output.dropFirst().lazy.compactMap(\.substring).first
                    if let captured, let value = Double(captured), rule.allowed.contains(value) { continue }
                    let text = String(line[match.range])
                    found.append(
                        Violation(
                            line: index + 1,
                            column: line.distance(from: line.startIndex, to: match.range.lowerBound) + 1,
                            text: text,
                            kind: rule.kind,
                            message: "raw value (\(rule.kind)) `\(text)`: use a token; "
                                + "for a deliberate exception: // \(allowMarker) <reason>"
                        ))
                }
            }
            if !excused { scan.violations += found }
        }
        scan.violations.sort { ($0.line, $0.column) < ($1.line, $1.column) }
        return scan
    }

    /// Replaces a range with spaces, so that the columns of what follows stay the same.
    private static func blank(_ line: inout String, _ range: Range<String.Index>) {
        line.replaceSubrange(
            range, with: String(repeating: " ", count: line.distance(from: range.lowerBound, to: range.upperBound)))
    }
}
