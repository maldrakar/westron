import Foundation

/// The check of a built site (decisions/0021, point 5.1), `tools/check.sh site`: every page it must have is there, and
/// every link of its pages resolves.
///
/// - Each page of `expected` exists: a page per component, token page, chapter and pattern, and the fixed ones.
/// - Each `href` and `src` of each HTML file outside `swift/` that is not external names a file of the site, a
///   directory's `index.html` for a path that ends in `/`, and its anchor names an `id` of that page.
/// - A link into `swift/` names a page the DocC catalogs make (`docC`): DocC's output is not checked here, being DocC's
///   own application, but a link to it is held to the catalogs' articles and modules; when the build copied it in,
///   the page must exist too.
struct SiteCheck {
    let directory: String
    let swiftBuilt: Bool
    let docC: Set<String>
    let expected: [String]

    private static let attribute = try! NSRegularExpression(pattern: #"\s(?:href|src)="([^"]*)""#)
    private static let identifier = try! NSRegularExpression(pattern: #"\sid="([^"]*)""#)

    func run() throws -> [String] {
        let manager = FileManager.default
        var problems: [String] = []
        for path in expected where !manager.fileExists(atPath: directory + "/" + path) {
            problems.append("\(path): missing; every build has it")
        }
        let pages = (manager.enumerator(atPath: directory)?.allObjects as? [String] ?? [])
            .filter { $0.hasSuffix(".html") && !$0.hasPrefix("swift/") }.sorted()
        var ids: [String: Set<String>] = [:]
        func identifiers(_ page: String) -> Set<String> {
            if let known = ids[page] { return known }
            let text = (try? String(contentsOfFile: directory + "/" + page, encoding: .utf8)) ?? ""
            let found = Set(Self.matches(Self.identifier, in: text).map(Self.decoded))
            ids[page] = found
            return found
        }
        for page in pages {
            let text = try String(contentsOfFile: directory + "/" + page, encoding: .utf8)
            for raw in Self.matches(Self.attribute, in: text) {
                if let problem = problem(Self.decoded(raw), on: page, identifiers: identifiers) {
                    problems.append("\(page): \(problem)")
                }
            }
        }
        return problems
    }

    /// What is wrong with a link of a page; nil when it resolves or is not the site's to check.
    func problem(_ link: String, on page: String, identifiers: (String) -> Set<String>) -> String? {
        if link.isEmpty || link == "#" || SiteMarkdown.isExternal(link) || link.hasPrefix("data:")
            || link.hasPrefix("javascript:")
        {
            return nil
        }
        let withoutQuery = link.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)[0]
        let parts = withoutQuery.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        let anchor = parts.count > 1 && !parts[1].isEmpty ? parts[1] : nil
        let target: String
        if parts[0].isEmpty {
            target = page
        } else {
            guard let resolved = ContextMarkdown.resolve(parts[0], from: ContextMarkdown.directory(of: page)) else {
                return "\(link) leaves the site"
            }
            target = resolved
        }
        if target == "swift" || target.hasPrefix("swift/") {
            var normalized = target
            if normalized.hasSuffix("/index.html") { normalized = String(normalized.dropLast("index.html".count)) }
            if !normalized.hasSuffix("/") { normalized += "/" }
            guard docC.contains(normalized) else {
                return "\(link) is no page the DocC catalogs make (\(docC.count) known: their modules and articles)"
            }
            if swiftBuilt, !FileManager.default.fileExists(atPath: "\(directory)/\(normalized)index.html") {
                return "\(link): DocC's output has no \(normalized)index.html"
            }
            return nil
        }
        var file = target
        var isDirectory: ObjCBool = false
        if link.hasSuffix("/") || parts[0].hasSuffix("/")
            || (FileManager.default.fileExists(atPath: directory + "/" + file, isDirectory: &isDirectory)
                && isDirectory.boolValue)
        {
            file = (file.isEmpty ? "" : file + "/") + "index.html"
        }
        guard FileManager.default.fileExists(atPath: directory + "/" + file) else {
            return "\(link) names no file of the site (\(file))"
        }
        if let anchor, file.hasSuffix(".html") {
            let name = anchor.removingPercentEncoding ?? anchor
            guard identifiers(file).contains(name) else { return "\(link): \(file) has no id \"\(name)\"" }
        }
        return nil
    }

    static func matches(_ pattern: NSRegularExpression, in text: String) -> [String] {
        let ns = NSString(string: text)
        return pattern.matches(in: text, range: NSRange(location: 0, length: ns.length)).map {
            ns.substring(with: $0.range(at: 1))
        }
    }

    /// An attribute's value with the entities the pages write decoded.
    static func decoded(_ value: String) -> String {
        value.replacingOccurrences(of: "&quot;", with: "\"").replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">").replacingOccurrences(of: "&amp;", with: "&")
    }
}
