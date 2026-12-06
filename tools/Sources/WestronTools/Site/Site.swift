import Foundation

/// westron's documentation site (decisions/0021, point 3), `tools/westron site`: the front door for people, built from
/// the sources the agent context is made of and written in westron's own web library.
///
/// - The Markdown is the agent context's (`AgentContext`), taken in memory from the generator, not from its files: each
///   component's card and details, the token pages, the icons, the SwiftUI page, the design-language chapters and the
///   approved patterns; and two sections of the READMEs, copied by heading as the DocC catalogs copy theirs
///   (`DocCCatalogs.section`). `SiteMarkdown` renders it with swift-markdown.
/// - What Markdown cannot say is added here: on a component's page, the component drawn live from the Design System
///   artifact's preview tables (`DesignSystemComponent.previewTables`, the web catalog's cells), a link to each of its
///   catalog pages and to its DocC article; on the color page a swatch per token in the four themes; on the icons page
///   each glyph; on every page the navigation, the theme switch (`page.html`) and the commit it was built from.
/// - Which components are on the web comes from the sources, as for the artifact (`webComponents`): a stylesheet in
///   `platforms/web/src/components/`. One that has none gets its page with a line that says so.
///
/// The layout (point 3.3), relative to the site's root, with every link between pages relative, so that the site works
/// under any base: `index.html`, `start/apple.html` and `start/web.html`, `design-language/<nn>.html`,
/// `components/<id>.html`, `tokens/<kind>.html`, `icons.html`, `swiftui.html`, `patterns/<id>.html`, `site.css`, and
/// `catalog/` and `dist/` copied from `platforms/web/` as they are; `swift/`, DocC's output, when one is given.
///
/// The pages are deterministic, as a generator's files are, but for the commit in their footer. The output is not
/// committed (point 3.2): `SiteCheck` holds it instead, after every build.
public struct Site {
    public let outputDirectory: String
    /// DocC's static output, `.build/docs/swift` (`tools/apple/check.sh docs`); nil builds the site without it.
    public let swiftDirectory: String?
    /// The commit the site is built from, for the footer; nil writes that it is unknown.
    public let commit: String?
    /// `platforms/web`, relative to the repository root.
    public let webDirectory: String

    public init(
        outputDirectory: String, swiftDirectory: String? = nil, commit: String? = nil,
        webDirectory: String = WebLibrary.defaultWebDirectory
    ) {
        self.outputDirectory = outputDirectory
        self.swiftDirectory = swiftDirectory
        self.commit = commit
        self.webDirectory = webDirectory
    }

    /// The file a built directory holds, so that a later build clears only a directory the site wrote.
    public static let marker = ".westron-site"
    public static let readmeFile = "README.md"
    public static let webReadmeFile = "platforms/web/README.md"
    /// The README sections the start pages copy, each by its heading.
    static let ideaSection = "## The idea"
    static let webStartSection = "## Using it"
    /// The order of the token pages, by the context's file name; one not listed comes after, by name.
    static let tokenOrder = [
        "tokens/color.md", "tokens/typography.md", "tokens/layout.md", "tokens/motion-and-shadow.md",
    ]

    var templateFile: String { webDirectory + "/site/page.html" }
    var stylesheetFile: String { webDirectory + "/site/site.css" }

    public struct Failure: Error, CustomStringConvertible {
        public let description: String
    }

    /// What a build wrote and what its check found.
    public struct Report {
        /// The pages the site writes itself.
        public let pages: Int
        /// Every file in the output.
        public let files: Int
        public let problems: [String]
    }

    /// The site's own files, relative to its root, and what its check holds the output to.
    struct Built {
        var files: [GeneratedFile]
        /// The pages every build must have: one per component, token page, chapter and pattern, and the fixed ones.
        var expected: [String]
        /// The pages of `swift/` the DocC catalogs name, as the site links them.
        var docC: Set<String>
    }

    /// Builds the site into `outputDirectory`, which it clears first when a build of the site wrote it, then checks it.
    public func build() throws -> Report {
        let manager = FileManager.default
        // What the build reads is there before anything is cleared or written, so that a failed build leaves the
        // directory as it was.
        var isDirectory: ObjCBool = false
        if let swiftDirectory,
            !manager.fileExists(atPath: swiftDirectory, isDirectory: &isDirectory) || !isDirectory.boolValue
        {
            throw Failure(description: "\(swiftDirectory): no such directory (--swift)")
        }
        let built = try pages()
        let output = URL(fileURLWithPath: outputDirectory)
        if manager.fileExists(atPath: outputDirectory) {
            let contents = try manager.contentsOfDirectory(atPath: outputDirectory)
            guard contents.isEmpty || contents.contains(Self.marker) else {
                throw Failure(
                    description: "\(outputDirectory): not empty and not a build of the site (no \(Self.marker)); "
                        + "give an empty or a new directory")
            }
            try manager.removeItem(at: output)
        }
        try manager.createDirectory(at: output, withIntermediateDirectories: true)
        // The marker first: a build that fails halfway leaves a directory the next build may clear.
        try Data(
            "A build of westron's site by `tools/westron site`; the next build clears this directory.\n".utf8
        ).write(to: output.appendingPathComponent(Self.marker))
        for file in built.files {
            let url = output.appendingPathComponent(file.path)
            try manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try file.data.write(to: url)
        }
        for directory in ["catalog", "dist"] {
            try manager.copyItem(
                atPath: webDirectory + "/" + directory, toPath: output.appendingPathComponent(directory).path)
        }
        if let swiftDirectory {
            let swift = output.appendingPathComponent("swift")
            try manager.copyItem(atPath: swiftDirectory, toPath: swift.path)
            try Data(Self.swiftRedirect.utf8).write(to: swift.appendingPathComponent("index.html"))
        }

        let problems = try SiteCheck(
            directory: outputDirectory, swiftBuilt: swiftDirectory != nil, docC: built.docC, expected: built.expected
        ).run()
        let files = manager.enumerator(atPath: outputDirectory)?.allObjects.count ?? 0
        return Report(pages: built.files.count, files: files, problems: problems)
    }

    /// The root of `swift/`: DocC's documentation starts at `documentation/` (point 3.3).
    static let swiftRedirect = """
        <!doctype html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <title>westron: Swift documentation</title>
        <meta http-equiv="refresh" content="0; url=documentation/">
        <link rel="canonical" href="documentation/">
        </head>
        <body>
        <p><a href="documentation/">westron's Swift documentation</a></p>
        </body>
        </html>

        """

    /// The commit the working directory is at: `GITHUB_SHA` on CI, otherwise `git rev-parse HEAD`; nil when neither
    /// answers.
    public static func currentCommit() -> String? {
        if let sha = ProcessInfo.processInfo.environment["GITHUB_SHA"], !sha.isEmpty { return sha }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["git", "rev-parse", "HEAD"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return nil
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        let sha = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return sha.isEmpty ? nil : sha
    }

    // MARK: - Pages

    /// The site's own pages and its stylesheet, from the sources.
    func pages() throws -> Built {
        let registry = try IconRegistry.load(file: IconRegistry.defaultFile)
        let web = try DesignSystemArtifact(webDirectory: webDirectory).webComponents(registry: registry)
        let catalogPages = try WebCatalog().pages()
        let prefix = AgentContext.outputDirectory + "/"
        var context: [String: String] = [:]
        for file in try AgentContext().run() where file.path.hasPrefix(prefix) {
            context[String(file.path.dropFirst(prefix.count))] = file.contents
        }
        let tokensCSS = try String(contentsOfFile: webDirectory + "/generated/tokens.css", encoding: .utf8)
        let template = try Self.checkedTemplate(
            try String(contentsOfFile: templateFile, encoding: .utf8), source: templateFile)

        let chapters = context.keys.filter { $0.hasPrefix("design-language/") }.sorted()
        let tokenPages = context.keys.filter { $0.hasPrefix("tokens/") }.sorted { a, b in
            let (i, j) = (Self.tokenOrder.firstIndex(of: a) ?? Int.max, Self.tokenOrder.firstIndex(of: b) ?? Int.max)
            return i != j ? i < j : a < b
        }
        let patterns = context.keys.filter { $0.hasPrefix("patterns/") }.sorted()
        func title(_ path: String) -> String {
            (context[path].flatMap(AgentContext.title) ?? path).replacingOccurrences(of: "`", with: "")
        }

        let nav: [(heading: String, items: [(title: String, path: String)])] = [
            (
                "Start",
                [
                    ("Overview", "index.html"), ("On Apple", Self.appleStartPage), ("On the web", Self.webStartPage),
                ]
            ),
            ("Design language", chapters.map { (title($0), Self.sitePath(context: $0)!) }),
            ("Components", web.cards.map { ($0.component, Self.componentPage($0.contract.id)) }),
            ("Tokens", tokenPages.map { (title($0), Self.sitePath(context: $0)!) }),
            ("Icons", [(title(AgentContext.iconsPath), Self.sitePath(context: AgentContext.iconsPath)!)]),
            ("Patterns", patterns.map { (title($0), Self.sitePath(context: $0)!) }),
            (
                "Platforms",
                [
                    (title(AgentContext.swiftUIPath), Self.sitePath(context: AgentContext.swiftUIPath)!),
                    ("Swift documentation", Self.docCModule("WestronUI")),
                    ("Web catalog", "catalog/index.html"),
                ]
            ),
        ]

        var files: [GeneratedFile] = []
        func add(_ path: String, title: String, main: String) {
            files.append(
                GeneratedFile(
                    path: path,
                    contents: Self.filled(
                        template, title: title, path: path, nav: Self.navigation(nav, current: path),
                        main: main, footer: Self.footer(commit))))
        }

        // The context's pages, as they are.
        let colors = Self.colorProperties(tokensCSS)
        let glyphs = Set(registry.icons.map(\.name))
        // The titles of the context's files the site renders, for a code span that names one; a component's details
        // take its card's.
        var titles: [String: String] = [:]
        for path in context.keys where path != AgentContext.indexPath {
            let details = ".details.md"
            titles[path] = path.hasSuffix(details) ? title(String(path.dropLast(details.count)) + ".md") : title(path)
        }
        var contextPages = chapters + tokenPages + patterns + [AgentContext.iconsPath, AgentContext.swiftUIPath]
        contextPages.sort()
        for source in contextPages {
            let path = Self.sitePath(context: source)!
            let renderer = SiteMarkdown()
            renderer.link = Self.contextLinker(source: source, page: path)
            renderer.codeLink = Self.contextCodeLinker(source: source, page: path, titles: titles)
            if source.hasPrefix("tokens/") {
                renderer.decorate = { code in Self.swatches(code, colors: colors) }
            } else if source == AgentContext.iconsPath {
                renderer.decorate = { code in Self.glyph(code, glyphs: glyphs) }
            }
            // The token pages and the icons carry the tokens' and the registry's prose, which is no Markdown.
            let markdown = context[source] ?? ""
            let fromData = source.hasPrefix("tokens/") || source == AgentContext.iconsPath
            add(
                path, title: title(source), main: Self.text(renderer.render(fromData ? Self.prose(markdown) : markdown))
            )
        }

        // The components.
        for card in web.cards {
            let id = card.contract.id
            let path = Self.componentPage(id)
            let entry = web.components.first { $0.component.card.contract.id == id }
            let details = context[ComponentCard.detailsPath(id)]
            let renderer = SiteMarkdown()
            renderer.claim("web")
            renderer.claim("details")
            renderer.link = Self.contextLinker(source: ComponentCard.path(id), page: path)
            renderer.codeLink = Self.contextCodeLinker(source: ComponentCard.path(id), page: path, titles: titles)
            var cardHTML = renderer.render(
                Self.prose(Self.withoutDetailsPointer(context[ComponentCard.path(id)] ?? "")))
            let article = Self.located(Self.docCArticle(card.component), anchor: nil, page: path)
            var links = [
                "its SwiftUI call in the <a href=\"\(article)\">Swift documentation</a>",
                entry == nil ? "not on the web yet" : "<a href=\"#web\">drawn live</a> by the web library",
            ]
            if details != nil { links.append("<a href=\"#details\">the details</a>") }
            let line = "<p class=\"site-links\">\(card.component): " + links.joined(separator: "; ") + ".</p>\n"
            if let end = cardHTML.range(of: "</h1>\n") {
                cardHTML.insert(contentsOf: line, at: end.upperBound)
            } else {
                cardHTML = line + cardHTML
            }
            var main = Self.text(cardHTML)
            if let entry {
                main += Self.text(
                    "<h2 id=\"web\">On the web</h2>\n<p>Drawn live by westron's web library: each instance is the web "
                        + "catalog's own cell, in the theme the switch above sets.</p>\n")
                main +=
                    "<div class=\"site-preview\">\n" + entry.component.previewTables().markup.joined(separator: "\n")
                main += "\n</div>\n"
                let sheets = catalogPages.filter { $0.component == id }
                var more = ""
                if !sheets.isEmpty {
                    more +=
                        "<p>Its catalog, every combination of its options in the four themes:</p>\n<ul>\n"
                        + sheets.map { sheet in
                            "<li><a href=\"../catalog/\(sheet.path)\">\(SiteMarkdown.escape(sheet.title))</a></li>\n"
                        }.joined() + "</ul>\n"
                }
                renderer.headingOffset = 1
                renderer.link = { target in target.hasPrefix("../") ? target : nil }
                renderer.codeLink = { _ in nil }
                more += renderer.render(
                    Self.prose(Self.webSections(entry.component.readme(sources: [], swiftUI: false))))
                main += Self.text(more)
            } else {
                main += Self.text(
                    "<h2 id=\"web\">On the web</h2>\n<p>Not on the web yet: westron's web library has no stylesheet "
                        + "for \(card.component), so this page draws nothing live. On Apple, the "
                        + "<a href=\"\(article)\">Swift documentation</a> has its call.</p>\n")
            }
            if let details {
                renderer.headingOffset = 1
                renderer.link = Self.contextLinker(source: ComponentCard.detailsPath(id), page: path)
                renderer.codeLink = Self.contextCodeLinker(
                    source: ComponentCard.detailsPath(id), page: path, titles: titles)
                main += Self.text(
                    "<h2 id=\"details\">Details</h2>\n" + renderer.render(Self.prose(Self.detailsBody(details))))
            }
            add(path, title: card.component, main: main)
        }

        // The start pages and the index.
        let readme = try String(contentsOfFile: Self.readmeFile, encoding: .utf8)
        let appleReadme = try String(contentsOfFile: DocCCatalogs.readmeFile, encoding: .utf8)
        let webReadme = try String(contentsOfFile: Self.webReadmeFile, encoding: .utf8)
        let repository = Self.repositoryMap(
            components: Set(web.cards.map(\.contract.id)), context: Set(context.keys), commit: commit)
        func section(_ heading: String, of text: String, source: String) throws -> String {
            guard let body = DocCCatalogs.section(heading, of: text) else {
                throw Failure(
                    description: "\(source): no section \"\(heading)\", which westron's site copies "
                        + "(tools/Sources/WestronTools/Site/Site.swift, decisions/0021, point 3.3)")
            }
            return body
        }
        do {
            let renderer = SiteMarkdown()
            renderer.link = Self.repositoryLinker(
                source: DocCCatalogs.readmeFile, page: Self.appleStartPage, repository)
            let body = renderer.render(
                "# Start on Apple\n\n"
                    + "How a product adds westron's Swift package, from its README. Every symbol is in the [Swift "
                    + "documentation](../\(Self.docCModule("WestronUI"))).\n\n## Adding the package\n\n"
                    + (try section(DocCCatalogs.gettingStartedSection, of: appleReadme, source: DocCCatalogs.readmeFile))
            )
            add(Self.appleStartPage, title: "Start on Apple", main: Self.text(body))
        }
        do {
            let renderer = SiteMarkdown()
            renderer.link = Self.repositoryLinker(source: Self.webReadmeFile, page: Self.webStartPage, repository)
            let body = renderer.render(
                "# Start on the web\n\n"
                    + "How a product uses westron's web library, from its README. Every combination of each "
                    + "component on the web is in the [catalog](../catalog/index.html).\n\n## Using it\n\n"
                    + (try section(Self.webStartSection, of: webReadme, source: Self.webReadmeFile)))
            add(Self.webStartPage, title: "Start on the web", main: Self.text(body))
        }
        do {
            let renderer = SiteMarkdown()
            let idea = Self.repositoryLinker(source: Self.readmeFile, page: "index.html", repository)
            renderer.link = { target in target.hasPrefix("site:") ? String(target.dropFirst(5)) : idea(target) }
            var text = "# westron\n\nA design system for several products, everyday and technical: one source of "
            text += "tokens, component contracts and design language, and a native library on each platform.\n\n"
            text += "## The idea\n\n"
            text += try section(Self.ideaSection, of: readme, source: Self.readmeFile)
            text += "\n\n## The platforms\n\n"
            text +=
                "- **Apple**, in SwiftUI: iOS, iPadOS, macOS and watchOS. [Start on Apple](site:\(Self.appleStartPage)), "
                + "then the [Swift documentation](site:\(Self.docCModule("WestronUI"))).\n"
            text +=
                "- **The web**, plain CSS on native HTML elements: \(web.components.count) of "
                + "\(web.cards.count) components so far. [Start on the web](site:\(Self.webStartPage)), then the "
                + "[catalog](site:catalog/index.html).\n"
            text += "- Linux (GNOME) and Android come later, from the same contracts and tokens.\n\n"
            text += "## Where to start\n\n"
            if let first = chapters.first {
                text +=
                    "- **The design language**, why westron looks and behaves as it does: "
                    + "[\(title(first))](site:\(Self.sitePath(context: first)!)) and the chapters after it.\n"
            }
            text +=
                "- **The components**, each from its contract: "
                + web.cards.map { "[\($0.component)](site:\(Self.componentPage($0.contract.id)))" }.joined(
                    separator: ", ") + ".\n"
            text +=
                "- **The tokens**: "
                + tokenPages.map { "[\(title($0))](site:\(Self.sitePath(context: $0)!))" }.joined(separator: ", ")
                + "; and the [icons](site:\(Self.sitePath(context: AgentContext.iconsPath)!)).\n"
            text +=
                "- **The patterns**, compositions of components for one job: "
                + patterns.map { "[\(title($0))](site:\(Self.sitePath(context: $0)!))" }.joined(separator: ", ") + ".\n"
            add("index.html", title: "westron", main: Self.text(renderer.render(text)))
        }

        files.sort { $0.path < $1.path }
        files.append(
            GeneratedFile(path: "site.css", contents: try String(contentsOfFile: stylesheetFile, encoding: .utf8)))

        var expected = files.map(\.path)
        expected += ["catalog/index.html", "dist/westron.css", "dist/westron.js"]
        var docC: Set<String> = ["swift/documentation/"]
        for module in DocCCatalogs.modules { docC.insert(Self.docCModule(module)) }
        docC.insert(Self.docCPage("WestronUI", DocCCatalogs.gettingStartedName))
        for card in web.cards { docC.insert(Self.docCArticle(card.component)) }
        return Built(files: files, expected: expected, docC: docC)
    }

    // MARK: - Paths

    static let appleStartPage = "start/apple.html"
    static let webStartPage = "start/web.html"

    static func componentPage(_ id: String) -> String { "components/\(id).html" }

    /// A module's page in DocC's output, `swift/documentation/westronui/`: DocC writes its paths in lower case.
    static func docCModule(_ module: String) -> String { "swift/documentation/\(module.lowercased())/" }

    static func docCPage(_ module: String, _ name: String) -> String {
        docCModule(module) + name.lowercased() + "/"
    }

    /// A component's article, `swift/documentation/westronui/button-component/`.
    static func docCArticle(_ component: String) -> String {
        docCPage("WestronUI", DocCCatalogs.articleName(component))
    }

    /// Where a file of the agent context is on the site: a chapter `design-language/<nn>.html`, a component's details
    /// on its page under `#details`, any other `<path>.html`; nil for what the site does not render, the context's
    /// index, which the site's own replaces.
    static func sitePath(context path: String) -> String? {
        guard path.hasSuffix(".md"), path != AgentContext.indexPath else { return nil }
        if path.hasPrefix("design-language/") {
            let name = AgentContext.fileName(path)
            guard name.prefix(2).allSatisfy(\.isNumber) else { return nil }
            return "design-language/\(name.prefix(2)).html"
        }
        if path.hasSuffix(".details.md") { return String(path.dropLast(".details.md".count)) + ".html#details" }
        return String(path.dropLast(3)) + ".html"
    }

    /// Where a file of the repository is on the site, or on GitHub at the commit when the site has no page of it.
    static func repositoryMap(components: Set<String>, context: Set<String>, commit: String?)
        -> (String) -> String
    {
        let revision = commit.map { $0.count == 40 && $0.allSatisfy(\.isHexDigit) ? $0 : "main" } ?? "main"
        return { path in
            if path.hasPrefix("design-language/"), context.contains(path) { return sitePath(context: path)! }
            if path.hasPrefix("spec/patterns/") {
                let page = "patterns/" + AgentContext.fileName(path)
                if context.contains(page) { return sitePath(context: page)! }
            }
            let parts = path.split(separator: "/").map(String.init)
            if parts.count >= 3, parts[0] == "spec", parts[1] == "components", components.contains(parts[2]) {
                return componentPage(parts[2])
            }
            if path == IconRegistry.defaultFile { return sitePath(context: AgentContext.iconsPath)! }
            if path == AgentContext.conventionsFile { return sitePath(context: AgentContext.swiftUIPath)! }
            for directory in ["catalog", "dist"] {
                let prefix = "\(WebLibrary.defaultWebDirectory)/\(directory)"
                if path == prefix || path.hasPrefix(prefix + "/") {
                    let rest = path.dropFirst(prefix.count)
                    return directory + (rest.isEmpty || rest == "/" ? "/index.html" : String(rest))
                }
            }
            return "\(ProductAgents.repositoryURL)/blob/\(revision)/\(path)"
        }
    }

    /// A link of a context file, as the page it lands on takes it.
    static func contextLinker(source: String, page: String) -> (String) -> String? {
        { target in
            let parts = target.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            guard !parts[0].isEmpty,
                let resolved = ContextMarkdown.resolve(parts[0], from: ContextMarkdown.directory(of: source)),
                let mapped = sitePath(context: resolved)
            else { return nil }
            return located(mapped, anchor: parts.count > 1 ? parts[1] : nil, page: page)
        }
    }

    /// A code span that names a file of the context, `components/icon.md`, as a link to its page, shown by the page's
    /// title; nil for any other span, a path of a product's repository among them.
    static func contextCodeLinker(source: String, page: String, titles: [String: String]) -> (String) -> (
        target: String, title: String
    )? {
        { code in
            guard code.hasSuffix(".md"), !code.contains(" "),
                let resolved = ContextMarkdown.resolve(code, from: ContextMarkdown.directory(of: source)),
                let title = titles[resolved], let mapped = sitePath(context: resolved)
            else { return nil }
            return (located(mapped, anchor: nil, page: page), title)
        }
    }

    /// Markdown whose prose is the contracts', the tokens' or the icon registry's, as the agent context writes it: the
    /// prose is plain text, which Markdown would misread, `Text.textRole(_:)` as emphasis, `color.category.<name>` as a
    /// tag, `@Environment(\.isFocused)` as an escape. Its comments are left out, and outside code spans, links and
    /// fenced code each such character is escaped, as the DocC catalogs escape the same prose
    /// (`DocCCatalogs.escapingMarkup`); the generator's own Markdown, its headings, lists, tables, code, links and `**`,
    /// stays Markdown.
    static func prose(_ markdown: String) -> String {
        let withoutComments = markdown.replacingOccurrences(
            of: #"<!--[\s\S]*?-->"#, with: "", options: .regularExpression)
        return DocCCatalogs.escapingMarkup(lines: withoutComments.components(separatedBy: "\n")).joined(separator: "\n")
    }

    /// A link of a file of the repository, as the page it lands on takes it.
    static func repositoryLinker(source: String, page: String, _ map: @escaping (String) -> String) -> (String) ->
        String?
    {
        { target in
            let parts = target.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            guard !parts[0].isEmpty,
                let resolved = ContextMarkdown.resolve(parts[0], from: ContextMarkdown.directory(of: source)),
                !resolved.isEmpty
            else { return nil }
            let mapped = map(resolved)
            if SiteMarkdown.isExternal(mapped) { return mapped + (parts.count > 1 ? "#" + parts[1] : "") }
            return located(mapped, anchor: parts.count > 1 ? parts[1] : nil, page: page)
        }
    }

    /// A site path with its anchor, relative to the page; a directory's path keeps its closing `/`.
    static func located(_ mapped: String, anchor: String?, page: String) -> String {
        let parts = mapped.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        let relative =
            ContextMarkdown.relative(parts[0], from: ContextMarkdown.directory(of: page))
            + (parts[0].hasSuffix("/") ? "/" : "")
        let fragment = anchor ?? (parts.count > 1 ? parts[1] : nil)
        return relative + (fragment.map { "#" + $0 } ?? "")
    }

    // MARK: - Content

    /// The text of a page or of a part of it, set in the measure of readable text.
    static func text(_ html: String) -> String { "<div class=\"site-text\">\n" + html + "</div>\n" }

    /// The card without its last paragraph, which points to the details file: the details are on the same page.
    static func withoutDetailsPointer(_ card: String) -> String {
        let paragraphs = card.components(separatedBy: "\n\n")
        guard let last = paragraphs.lastIndex(where: { $0.hasPrefix("More: `") }) else { return card }
        return paragraphs[..<last].joined(separator: "\n\n") + "\n"
    }

    /// The details without their title and their first paragraph, which speaks of the bundle and its card file.
    static func detailsBody(_ details: String) -> String {
        var paragraphs = details.components(separatedBy: "\n\n")
        if let title = paragraphs.firstIndex(where: { $0.hasPrefix("# ") }) {
            paragraphs.removeSubrange(0...title)
            if paragraphs.first?.hasPrefix("The prose of westron's contract") == true {
                paragraphs[0] =
                    "The contract's prose, for the cases the sections above do not settle. A reference such as "
                    + "\"decisions/0001\" or \"#120\" points into westron's repository; a dotted name such as "
                    + "`container.gap` is the contract's binding of a token, how westron draws the component, which a "
                    + "product never sets."
            }
        }
        return paragraphs.joined(separator: "\n\n")
    }

    /// The sections of a component's web markup the page shows: what an instance writes, its options, slots and
    /// states, and what the contract says of the web. The rest repeats the card.
    static let webSectionTitles: Set<String> = ["Markup", "Options", "Slots", "States", "On the web"]

    static func webSections(_ readme: String) -> String {
        var kept: [String] = []
        var keep = false
        for line in readme.components(separatedBy: "\n") {
            if line.hasPrefix("# ") { continue }
            if line.hasPrefix("## ") {
                keep = webSectionTitles.contains(String(line.dropFirst(3)))
                if keep, String(line.dropFirst(3)) == "On the web" {
                    kept.append("## What the contract says of the web")
                    continue
                }
            }
            if keep { kept.append(line) }
        }
        return kept.joined(separator: "\n").replacingOccurrences(
            of: "a name of the icon registry, the section \"Icons\"", with: "a name of the [icons](../icons.html)")
    }

    /// The custom properties of the color tokens that `tokens.css` declares.
    static func colorProperties(_ css: String) -> Set<String> {
        let pattern = try! NSRegularExpression(pattern: #"(--westron-color-[a-z0-9-]+)\s*:"#)
        let ns = NSString(string: css)
        return Set(
            pattern.matches(in: css, range: NSRange(location: 0, length: ns.length)).map {
                ns.substring(with: $0.range(at: 1))
            })
    }

    /// A color token's swatches in the four themes, `color.text.primary`; nil for any other code.
    static func swatches(_ code: String, colors: Set<String>) -> String? {
        guard code.hasPrefix("color.") else { return nil }
        let property = "--westron-" + code.replacingOccurrences(of: ".", with: "-")
        guard colors.contains(property) else { return nil }
        return "<span class=\"site-swatches\" aria-hidden=\"true\">"
            + WebTokenModel.themes.map { theme in
                "<span class=\"site-swatch\" data-theme=\"\(theme)\" title=\"\(theme)\" "
                    + "style=\"background-color: var(\(property))\"></span>"
            }.joined() + "</span>"
    }

    /// An icon's glyph, drawn by `icons.css`, `.tray`; nil for any other code.
    static func glyph(_ code: String, glyphs: Set<String>) -> String? {
        guard code.hasPrefix("."), glyphs.contains(String(code.dropFirst())) else { return nil }
        return "<span class=\"westron-icon site-glyph\" data-glyph=\"\(code.dropFirst())\" aria-hidden=\"true\"></span>"
    }

    // MARK: - The template

    static let placeholders = ["title", "root", "nav", "main", "footer"]

    /// The template, once each of its placeholders is known.
    static func checkedTemplate(_ template: String, source: String) throws -> String {
        let pattern = try! NSRegularExpression(pattern: #"\{\{([a-z]+)\}\}"#)
        let ns = NSString(string: template)
        let found = Set(
            pattern.matches(in: template, range: NSRange(location: 0, length: ns.length)).map {
                ns.substring(with: $0.range(at: 1))
            })
        let unknown = found.subtracting(placeholders).sorted()
        let missing = Set(placeholders).subtracting(found).sorted()
        guard unknown.isEmpty, missing.isEmpty else {
            throw Failure(
                description: "\(source): "
                    + (unknown.isEmpty ? "" : "unknown placeholders \(unknown.map { "{{\($0)}}" }) ")
                    + (missing.isEmpty ? "" : "no placeholder \(missing.map { "{{\($0)}}" })")
                    + " (Site.placeholders)")
        }
        return template
    }

    static func filled(
        _ template: String, title: String, path: String, nav: String, main: String, footer: String
    ) -> String {
        let root = String(repeating: "../", count: path.split(separator: "/").count - 1)
        let pageTitle = title == "westron" ? title : "\(title) · westron"
        // The page's content last, so that nothing in it is taken for a placeholder.
        return template.replacingOccurrences(of: "{{title}}", with: SiteMarkdown.escape(pageTitle))
            .replacingOccurrences(of: "{{root}}", with: root)
            .replacingOccurrences(of: "{{nav}}", with: nav.replacingOccurrences(of: "{{root}}", with: root))
            .replacingOccurrences(of: "{{footer}}", with: footer)
            .replacingOccurrences(of: "{{main}}", with: main)
    }

    static func navigation(
        _ sections: [(heading: String, items: [(title: String, path: String)])], current: String
    ) -> String {
        sections.filter { !$0.items.isEmpty }.map { section in
            "<h2>\(SiteMarkdown.escape(section.heading))</h2>\n<ul>\n"
                + section.items.map { item in
                    let here = item.path == current ? " aria-current=\"page\"" : ""
                    return "<li><a href=\"{{root}}\(item.path)\"\(here)>\(SiteMarkdown.escape(item.title))</a></li>\n"
                }.joined() + "</ul>\n"
        }.joined()
    }

    static func footer(_ commit: String?) -> String {
        let built: String
        if let commit {
            let short = String(commit.prefix(12))
            built =
                "Built from westron's commit <a href=\"\(ProductAgents.repositoryURL)/commit/"
                + "\(SiteMarkdown.escape(commit))\"><code>\(SiteMarkdown.escape(short))</code></a>"
        } else {
            built = "Built from an unknown commit of westron"
        }
        return "<p>\(built) by <code>tools/westron site</code>. Code, tokens and contracts: MIT; the design language: "
            + "CC BY 4.0.</p>"
    }
}
