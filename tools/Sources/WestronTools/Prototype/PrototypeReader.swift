import Foundation

/// What a prototype says, read for its brief: its screens, each as an outline of the components, annotations and
/// words it holds, and what the platform agent must ask about.
struct PrototypeModel {
    struct Screen {
        let name: String
        let state: String?
        /// The themes the screen is drawn in, in the order of the page; "the person's setting" when none is set.
        var themes: [String]
        let line: Int
        /// The pointer the screen is drawn for, `data-pointer` on its root or the closest element around it: `fine` or
        /// `coarse`; nil when none is set, the device's.
        let pointer: String?
        /// The ground and other values the screen's root takes.
        let ground: [String]
        let outline: [String]
    }

    var title = ""
    var screens: [Screen] = []
    var notes: [(screen: String?, text: String)] = []
    var gaps: [(screen: String, value: String, line: Int, reference: String?)] = []
    /// Raw values kept on purpose: `property: value`, the marker's reason.
    var raw: [(line: Int, declaration: String, reason: String)] = []
    /// Values that scale a token by a number, `calc(var(--westron-space-200) * 2)`: `property: value`.
    var computed: [(line: Int, declaration: String)] = []
    /// Targets of `data-westron-to` that are no screen of the prototype.
    var unknownTargets: [(screen: String, target: String, line: Int)] = []
}

/// Reads a prototype into its problems, warnings and model (`PrototypeCheck`).
struct PrototypeReader {
    let source: String
    let references: PrototypeCheck.References
    var problems: [PrototypeCheck.Problem] = []
    var warnings: [PrototypeCheck.Problem] = []
    var prototype = PrototypeModel()

    /// The page's own rules that apply unconditionally, with the selectors' subjects: what the brief reads.
    private var rules: [(subjects: [PrototypeCSS.Subject], declarations: [PrototypeCSS.Declaration])] = []
    /// The declarations of each element's `style` attribute, by the element's identity.
    private var inline: [ObjectIdentifier: [PrototypeCSS.Declaration]] = [:]
    /// The page's own custom properties, `--gap`, by name: the value the last declaration gives, which holds tokens.
    private var customProperties: [String: String] = [:]
    /// The elements that carry a westron class, a component's or a part's: what the page's own CSS must not redraw.
    private var westronElements: [PrototypeHTML.Element] = []
    /// The list's color each element is in, `data-category` on it or the closest element around it, and whether it is
    /// its own.
    private var categories: [ObjectIdentifier: (name: String, own: Bool)] = [:]
    /// The ids of the page's elements: what an idref, a chevron's aria-controls or aria-labelledby, must name.
    private var pageIDs: Set<String> = []

    /// The native elements that draw a control or a picture of their own: each is a westron component, or stands
    /// inside a stand-in (a gap, a system part, a part of the product's own); `a` only with an `href`.
    static let nativeElements: Set<String> = [
        "input", "select", "textarea", "button", "img", "canvas", "iframe", "object", "embed", "video", "audio",
        "details", "summary", "dialog", "progress", "meter",
    ]
    /// System bars that draw their own Liquid Glass on OS 26+, where a westron button must never carry `data-floating`
    /// (`decisions/0015`).
    static let systemBars: Set<String> = ["toolbar", "navigation-bar", "tab-bar"]

    static func isNative(_ element: PrototypeHTML.Element) -> Bool {
        nativeElements.contains(element.name) || (element.name == "a" && element.has("href"))
    }

    init(source: String, references: PrototypeCheck.References) {
        self.source = source
        self.references = references
    }

    mutating func report(_ line: Int?, _ message: String) {
        problems.append(PrototypeCheck.Problem(source: source, line: line, message: message))
    }

    mutating func warn(_ line: Int?, _ message: String) {
        warnings.append(PrototypeCheck.Problem(source: source, line: line, message: message))
    }

    // MARK: - Reading

    mutating func read(_ text: String) {
        let html = PrototypeHTML(text)
        for problem in html.problems { report(problem.line, problem.message) }
        let elements = html.elements
        westronElements = elements.filter { $0.classes.contains { $0.hasPrefix("westron-") } }
        pageIDs = Set(elements.compactMap { $0.attribute("id") })

        // The page: its title, its theme, westron's stylesheet, no other.
        if let title = elements.first(where: { $0.name == "title" }), !title.text.isEmpty {
            prototype.title = title.text
        } else {
            report(nil, "no <title>: the title names the prototype in its brief")
        }
        if let root = elements.first(where: { $0.name == "html" }) {
            if !root.has("data-theme") {
                report(
                    root.line,
                    "<html> has no data-theme: set the theme the page is drawn in, data-theme=\"light\" (or "
                        + PrototypeCheck.themes.dropFirst().joined(separator: ", ")
                        + "), so that a frame with its own copy of the tokens draws it too; each screen's copy keeps "
                        + "its own")
            }
        } else {
            report(nil, "no <html> element: a prototype is a whole page, <html data-theme=\"…\"> around it")
        }
        var linked = false
        for element in elements {
            if element.name == "link",
                (element.attribute("rel") ?? "").lowercased().split(separator: " ")
                    .contains("stylesheet")
            {
                let href = element.attribute("href") ?? ""
                if Self.isLibraryPath(href, file: "westron.css") {
                    linked = true
                } else if Self.lastComponent(href) == "westron.css" {
                    report(
                        element.line,
                        "the stylesheet \(href) is not a relative path to westron.css: link the copy beside the "
                            + "prototype, westron/westron.css, with no scheme, host, query or leading /")
                } else {
                    report(
                        element.line,
                        "the stylesheet \(href) is not westron's: a prototype draws with westron.css and its own "
                            + "<style>, no other library")
                }
            }
            if element.name == "script", let src = element.attribute("src"),
                !Self.isLibraryPath(src, file: "westron.js")
            {
                report(
                    element.line,
                    "the script \(src) is not westron's: a prototype loads westron.js, by a relative path, and no "
                        + "other file")
            }
            if element.name == "svg" {
                report(
                    element.line,
                    "an <svg> draws a picture of its own: a glyph is <span class=\"westron-icon\" data-glyph=\"<name>\">, "
                        + "a name of the icon registry")
            }
        }
        if !linked {
            report(nil, "no <link rel=\"stylesheet\"> to westron.css: a prototype draws with westron's stylesheet")
        }

        // Its own CSS.
        for element in elements where element.name == "style" {
            guard case .text(let css, let line)? = element.children.first else { continue }
            checkStyleSheet(PrototypeCSS(css, line: line))
        }
        for element in elements {
            guard let style = element.attribute("style") else { continue }
            let css = PrototypeCSS(style, line: element.line, inline: true)
            for problem in css.problems { report(problem.line, problem.message) }
            inline[ObjectIdentifier(element)] = css.declarations
            var roles: [String: Set<String>] = [:]
            for declaration in css.declarations { checkDeclaration(declaration, roles: &roles) }
            checkRoles(roles, line: element.line)
            for declaration in css.declarations where declaration.property.hasPrefix("--") {
                customProperties[declaration.property] = declaration.value
            }
            if let component = componentClass(of: element) ?? partClass(of: element) {
                for declaration in css.declarations where Self.redraws(declaration) {
                    report(declaration.line, restyled(declaration.property, component, at: element.line, by: "style"))
                }
            }
        }

        // The elements and their annotations.
        noteCategories(html.nodes, around: nil)
        var screenNames: [String: Int] = [:]
        walk(html.nodes, ancestors: [], screenNames: &screenNames)

        // Screens drawn again in another theme draw the same.
        var merged: [PrototypeModel.Screen] = []
        for screen in prototype.screens {
            if let index = merged.firstIndex(where: { $0.name == screen.name && $0.state == screen.state }) {
                let first = merged[index]
                for theme in screen.themes where first.themes.contains(theme) {
                    report(
                        screen.line,
                        "the screen \(describe(screen)) is drawn twice in \(theme == Self.noTheme ? theme : "the theme \(theme)")"
                    )
                }
                if first.pointer != screen.pointer {
                    func written(_ pointer: String?) -> String { pointer.map { "data-pointer=\"\($0)\"" } ?? "none" }
                    report(
                        screen.line,
                        "the screen \(describe(screen)) in another theme is drawn for another pointer than on line "
                            + "\(first.line): \(written(first.pointer)) there, \(written(screen.pointer)) here; theme "
                            + "copies of a screen are drawn for one pointer")
                }
                if first.outline != screen.outline || first.ground != screen.ground {
                    let difference = zip(first.outline, screen.outline).first { $0 != $1 }
                    report(
                        screen.line,
                        "the screen \(describe(screen)) in another theme draws something else than on line \(first.line)"
                            + (difference.map {
                                ": “\($0.0.trimmingCharacters(in: .whitespaces))” there, “\($0.1.trimmingCharacters(in: .whitespaces))” here"
                            }
                                ?? ""))
                }
                merged[index].themes += screen.themes.filter { !first.themes.contains($0) }
            } else {
                merged.append(screen)
            }
        }
        prototype.screens = merged
        if merged.isEmpty {
            report(nil, "no screen: mark each screen's root with data-westron-screen=\"<name>\"")
        }
        let names = Set(merged.map(\.name))
        var seen = Set<String>()
        prototype.unknownTargets = prototype.unknownTargets.filter {
            !names.contains($0.target) && seen.insert($0.target + "\u{0}" + $0.screen).inserted
        }
        for target in prototype.unknownTargets {
            warn(
                target.line,
                "data-westron-to=\"\(target.target)\" names no screen of this prototype; the brief asks how it is presented"
            )
        }
        var seenGaps = Set<String>()
        prototype.gaps = prototype.gaps.filter { seenGaps.insert($0.value + "\u{0}" + $0.screen).inserted }
    }

    static let noTheme = "the person's setting"

    func describe(_ screen: PrototypeModel.Screen) -> String {
        "“\(screen.name)”" + (screen.state.map { " (\($0))" } ?? "")
    }

    static func lastComponent(_ path: String) -> String {
        String(path.split(separator: "?").first?.split(separator: "/").last ?? "")
    }

    /// Whether a path is a relative one to a file of westron's library: `westron/westron.css`, `../dist/westron.css`;
    /// no scheme, host, query, fragment or leading `/`.
    static func isLibraryPath(_ path: String, file: String) -> Bool {
        !path.contains(":") && !path.hasPrefix("/") && !path.contains("?") && !path.contains("#")
            && !path.contains("\\") && (path == file || path.hasSuffix("/" + file))
    }

    /// Whether a declaration on a westron component or part redraws it: anything but where it stands and
    /// `box-sizing: border-box`, which the components set themselves. A custom property is not judged here: the
    /// ones westron's stylesheet reads (`--_button-fill`, `--westron-…`) are rejected wherever the page declares them,
    /// since they inherit (`checkDeclaration`), and the page's own, `--gap`, draw nothing by themselves.
    static func redraws(_ declaration: PrototypeCSS.Declaration) -> Bool {
        if PrototypeCSS.placementProperties.contains(declaration.property) || declaration.property.hasPrefix("--") {
            return false
        }
        let borderBox = declaration.value.trimmingCharacters(in: .whitespaces).lowercased() == "border-box"
        return !(declaration.property == "box-sizing" && borderBox)
    }

    func restyled(_ property: String, _ className: String, at line: Int, by selector: String) -> String {
        "sets \(property) on \(className) (line \(line), through \(selector)): nothing of the page's own redraws a "
            + "westron component or its parts, by whatever selector, only where it stands (margin, width, grid and "
            + "flex placement)"
    }

    // MARK: - CSS

    mutating func checkStyleSheet(_ css: PrototypeCSS) {
        for problem in css.problems { report(problem.line, problem.message) }
        for rule in css.allRules {
            let prelude = rule.prelude.lowercased()
            if prelude.hasPrefix("@font-face") {
                report(rule.line, "@font-face loads a font of its own: text takes westron's text roles")
                continue
            }
            if prelude.hasPrefix("@import") {
                report(rule.line, "@import loads another stylesheet: a prototype draws with westron.css alone")
                continue
            }
            var roles: [String: Set<String>] = [:]
            for declaration in rule.declarations { checkDeclaration(declaration, roles: &roles) }
            checkRoles(roles, line: rule.line)
            guard !prelude.hasPrefix("@") else { continue }
            let selectors = PrototypeCSS.selectors(rule.prelude)
            let subjects = selectors.map(PrototypeCSS.subject)
            // Any rule that could select a westron component or part, under an at-rule too, sets only placement.
            let redrawing = rule.declarations.filter(Self.redraws)
            if !redrawing.isEmpty,
                let hit = zip(selectors, subjects).lazy.compactMap({ selector, subject in
                    westronElements.first(where: subject.mayMatch).map { (selector, $0) }
                }).first
            {
                let name = componentClass(of: hit.1) ?? partClass(of: hit.1) ?? ""
                for declaration in redrawing {
                    report(declaration.line, restyled(declaration.property, name, at: hit.1.line, by: "`\(hit.0)`"))
                }
            }
            if !rule.conditional {
                rules.append((subjects, rule.declarations))
                for declaration in rule.declarations where declaration.property.hasPrefix("--") {
                    customProperties[declaration.property] = declaration.value
                }
            }
        }
    }

    mutating func checkDeclaration(_ declaration: PrototypeCSS.Declaration, roles: inout [String: Set<String>]) {
        if references.parameters.contains(declaration.property) {
            // A component's parameter, as a deeper ListRow's level: the page sets it on the component.
        } else if declaration.property.hasPrefix("--westron-") {
            report(
                declaration.line,
                "\(declaration.property) is declared again: a prototype uses westron's tokens and never redefines one")
        } else if references.libraryProperties.contains(declaration.property) {
            report(
                declaration.line,
                "\(declaration.property) is a custom property westron.css reads: a page declares it nowhere, since it "
                    + "inherits and redraws every westron component under the element it is set on; a property of "
                    + "the page's own takes a name westron's stylesheet does not read")
        }
        for load in PrototypeCSS.loads(declaration.value) {
            report(
                declaration.line,
                "\(load) in `\(declaration.property): \(declaration.value)` loads a file of its own: a prototype's "
                    + "pictures are westron's glyphs or a stand-in, and no marker allows it")
        }
        if PrototypeCSS.isScaled(declaration.value), declaration.allowed == nil,
            PrototypeCSS.rawValues(property: declaration.property, value: declaration.value).isEmpty
        {
            prototype.computed.append((declaration.line, "\(declaration.property): \(declaration.value)"))
        }
        for name in PrototypeCSS.references(declaration.value) where name.hasPrefix("--westron-") {
            guard let token = references.tokens[name] else {
                report(declaration.line, "\(name) is not a token westron declares (the Design System's token tables)")
                continue
            }
            if token.path.hasPrefix(AppleTokenModel.textRoleGroup + "."),
                let part = PrototypeCSS.roleParts.first(where: { name.hasSuffix("-" + $0) })
            {
                roles[token.path, default: []].insert(part)
            }
        }
        let raw = PrototypeCSS.rawValues(property: declaration.property, value: declaration.value)
        guard !raw.isEmpty else { return }
        let written = "\(declaration.property): \(declaration.value)"
        if let reason = declaration.allowed {
            if !reason.isEmpty { prototype.raw.append((declaration.line, written, reason)) }
        } else {
            report(
                declaration.line,
                "a raw value in `\(written)`: " + raw.map { "`\($0)`" }.joined(separator: ", ")
                    + "; use a token, var(--westron-…), or mark it /* \(PrototypeCSS.marker) <reason> */ as a question")
        }
    }

    mutating func checkRoles(_ roles: [String: Set<String>], line: Int) {
        for (role, parts) in roles.sorted(by: { $0.key < $1.key }) where parts.count < PrototypeCSS.roleParts.count {
            let missing = PrototypeCSS.roleParts.filter { !parts.contains($0) }
            report(
                line,
                "the text role \(role) sets " + parts.sorted().joined(separator: ", ") + " without "
                    + missing.joined(separator: ", ") + ": a text role's five parts go together")
        }
    }

    // MARK: - Elements

    /// `button` for an element with the class `westron-button`; nil for one with none.
    func componentID(of element: PrototypeHTML.Element) -> String? {
        componentClass(of: element).map { String($0.dropFirst("westron-".count)) }
    }

    func componentClass(of element: PrototypeHTML.Element) -> String? {
        element.classes.first { $0.hasPrefix("westron-") && !$0.contains("__") }
    }

    func partClass(of element: PrototypeHTML.Element) -> String? {
        element.classes.first { $0.hasPrefix("westron-") && $0.contains("__") }
    }

    struct Context {
        var screen: String?
        var inGap = false
        var component: String?
    }

    /// Notes the list's color each element is in (`categories`).
    mutating func noteCategories(_ nodes: [PrototypeHTML.Node], around: String?) {
        for node in nodes {
            guard case .element(let element) = node else { continue }
            let own = element.attribute("data-category")
            if let name = own ?? around {
                categories[ObjectIdentifier(element)] = (name, own != nil)
            }
            noteCategories(element.children, around: own ?? around)
        }
    }

    mutating func walk(
        _ nodes: [PrototypeHTML.Node], ancestors: [PrototypeHTML.Element], screenNames: inout [String: Int]
    ) {
        for node in nodes {
            guard case .element(let element) = node else { continue }
            checkElement(element, ancestors: ancestors)
            if let name = element.attribute("data-westron-screen") {
                if let outer = ancestors.first(where: { $0.has("data-westron-screen") }) {
                    report(element.line, "a screen inside the screen on line \(outer.line): screens do not nest")
                }
                if name.trimmingCharacters(in: .whitespaces).isEmpty {
                    report(element.line, "data-westron-screen is empty: give the screen its name")
                } else {
                    readScreen(element, name: name, ancestors: ancestors)
                }
            }
            walk(element.children, ancestors: ancestors + [element], screenNames: &screenNames)
        }
    }

    mutating func checkElement(_ element: PrototypeHTML.Element, ancestors: [PrototypeHTML.Element]) {
        let screen = (ancestors + [element]).last { $0.has("data-westron-screen") }
        let inGap = (ancestors + [element]).contains { $0.has("data-westron-gap") }

        for attribute in element.attributes where attribute.name.hasPrefix("data-westron-") {
            if !PrototypeCheck.annotations.contains(attribute.name) {
                report(
                    element.line,
                    "\(attribute.name) is not an annotation of the handoff format; its annotations are "
                        + PrototypeCheck.annotations.sorted().joined(separator: ", "))
            }
        }
        if let theme = element.attribute("data-theme"), !PrototypeCheck.themes.contains(theme) {
            report(
                element.line,
                "data-theme=\"\(theme)\" is not a theme; the themes are "
                    + PrototypeCheck.themes.joined(separator: ", "))
        }
        if let pointer = element.attribute("data-pointer") {
            if !PrototypeCheck.pointers.contains(pointer) {
                report(
                    element.line,
                    "data-pointer=\"\(pointer)\" is not a pointer; it is "
                        + PrototypeCheck.pointers.map { "\"\($0)\"" }.joined(separator: " or ")
                        + ": coarse for a phone's or a tablet's screen, a finger's sizes, fine for a desktop's")
            }
            if let screen, screen !== element {
                report(
                    element.line,
                    "data-pointer inside the screen on line \(screen.line): set it on the screen's root or an element "
                        + "around it, so that the whole screen is drawn for one pointer")
            }
        }
        if let glyph = element.attribute("data-glyph"), !references.icons.contains(glyph) {
            report(element.line, "data-glyph=\"\(glyph)\" is not a name of the icon registry (spec/icons/icons.yaml)")
        }
        if let category = element.attribute("data-category"),
            !references.categories.contains(where: { $0.name == category })
        {
            report(
                element.line,
                "data-category=\"\(category)\" is not a list color; they are "
                    + references.categories.map(\.name).joined(separator: ", "))
        }
        if let state = element.attribute("data-westron-screen-state") {
            if !element.has("data-westron-screen") {
                report(element.line, "data-westron-screen-state without data-westron-screen on the same element")
            }
            if !PrototypeCheck.screenStates.contains(state) {
                report(
                    element.line,
                    "data-westron-screen-state=\"\(state)\" is not one of "
                        + PrototypeCheck.screenStates.joined(separator: ", "))
            }
        }
        if let target = element.attribute("data-westron-to") {
            if !["a", "button"].contains(element.name) {
                report(
                    element.line, "data-westron-to on a <\(element.name)>: it goes on a link or a button that navigates"
                )
            }
            if target.trimmingCharacters(in: .whitespaces).isEmpty {
                report(element.line, "data-westron-to is empty: name the screen it opens")
            } else {
                prototype.unknownTargets.append((screen?.attribute("data-westron-screen") ?? "", target, element.line))
            }
        }
        if let part = element.attribute("data-westron-system"), !PrototypeCheck.systemParts.contains(part) {
            report(
                element.line,
                "data-westron-system=\"\(part)\" is not a system part; they are "
                    + PrototypeCheck.systemParts.joined(separator: ", "))
        }
        if let pattern = element.attribute("data-westron-pattern"), references.patterns[pattern] == nil {
            report(
                element.line,
                "data-westron-pattern=\"\(pattern)\" is not a pattern of spec/patterns/; they are "
                    + references.patterns.keys.sorted().joined(separator: ", "))
        }
        if let product = element.attribute("data-westron-product"), product.trimmingCharacters(in: .whitespaces).isEmpty
        {
            report(element.line, "data-westron-product is empty: name the product's composition")
        }
        if element.has("data-westron-notes"), element.name != "aside" {
            report(element.line, "data-westron-notes on a <\(element.name)>: notes are an <aside data-westron-notes>")
        }
        if element.has("data-westron-toggle"),
            element.name != "button" || !element.classes.contains("westron-disclosure__chevron")
        {
            // Disclosure's chevron alone (decisions/0020, point 2.2): westron.js folds what its aria-controls names.
            report(
                element.line,
                "data-westron-toggle on a <\(element.name)> that is not Disclosure's chevron: it goes on a <button "
                    + "class=\"westron-disclosure__chevron\">, whose aria-controls names what it folds")
        }
        if element.classes.contains("westron-disclosure__chevron") {
            if !["true", "false"].contains(element.attribute("aria-expanded") ?? "") {
                report(
                    element.line,
                    "westron-disclosure__chevron has no aria-expanded=\"true\" or \"false\": it says whether its "
                        + "group is expanded")
            }
            if (element.attribute("aria-controls") ?? "").trimmingCharacters(in: .whitespaces).isEmpty {
                report(
                    element.line,
                    "westron-disclosure__chevron has no aria-controls: it names the group's content, which it folds")
            }
            if (element.attribute("aria-labelledby") ?? "").isEmpty, (element.attribute("aria-label") ?? "").isEmpty {
                report(
                    element.line,
                    "westron-disclosure__chevron has no aria-labelledby: the group's label names it, as Disclosure's "
                        + "contract requires")
            }
            for attribute in ["aria-controls", "aria-labelledby"] {
                for id in (element.attribute(attribute) ?? "").split(separator: " ").map(String.init)
                where !pageIDs.contains(id) {
                    report(
                        element.line,
                        "\(attribute)=\"\(id)\" on westron-disclosure__chevron names no element of the page: "
                            + (attribute == "aria-controls"
                                ? "give the group's content that id" : "give the group's label that id"))
                }
            }
        }
        // Where the forced states are drawn: on a pressable row, the row itself, and on a Disclosure's chevron.
        if element.classes.contains("westron-list-row__action") {
            if !(element.name == "button" || (element.name == "a" && element.has("href"))) {
                report(
                    element.line,
                    "westron-list-row__action on a <\(element.name)>: the action is a <button type=\"button\"> or a "
                        + "link, <a href>")
            }
            if element.has("data-westron-state") {
                report(
                    element.line,
                    "data-westron-state on westron-list-row__action: a row's forced states go on the row, "
                        + "westron-list-row, around its action")
            }
            if element.has("aria-selected") {
                report(
                    element.line,
                    "aria-selected on westron-list-row__action: a chosen row is role=\"radio\" with "
                        + "aria-checked=\"true\", its choice's rows in a role=\"radiogroup\"; selected is aria-current")
            }
        }
        if element.classes.contains("westron-list-row"), element.has("data-westron-state"),
            !element.children.contains(where: {
                if case .element(let child) = $0 { return child.classes.contains("westron-list-row__action") }
                return false
            })
        {
            report(
                element.line,
                "data-westron-state on a static westron-list-row: a row with no action enters no hover, pressed or "
                    + "focus")
        }
        if element.classes.contains("westron-disclosure"), element.has("data-westron-state") {
            report(
                element.line,
                "data-westron-state on westron-disclosure: a group's forced states go on its chevron, "
                    + "westron-disclosure__chevron")
        }
        if let gap = element.attribute("data-westron-gap") {
            if gap.trimmingCharacters(in: .whitespaces).isEmpty {
                report(element.line, "data-westron-gap is empty: say what is missing, as \"<id>: not on the web yet\"")
            }
            if ancestors.contains(where: isHidden) || !visibleText(element).contains(PrototypeCheck.gapWords) {
                report(
                    element.line,
                    "the gap \"\(gap)\" does not say, visibly, “\(PrototypeCheck.gapWords)”: a stand-in says what it is"
                )
            }
            if let id = Self.gapComponent(gap), let card = references.cards[id], references.web.contains(id) {
                report(
                    element.line,
                    "the gap \"\(gap)\" names \(card.component), which the web library draws: write westron-\(id) "
                        + "in place of the stand-in")
            }
            if let screen {
                let id = Self.gapComponent(gap).flatMap { references.cards[$0] != nil ? $0 : nil }
                prototype.gaps.append((screen.attribute("data-westron-screen") ?? "", gap, element.line, id))
            }
        }
        if element.ownText.contains(PrototypeCheck.gapWords), !inGap {
            report(
                element.line,
                "says “\(PrototypeCheck.gapWords)”, but neither it nor an element around it carries data-westron-gap")
        }
        if screen == nil {
            for attribute in [
                "data-westron-gap", "data-westron-pattern", "data-westron-product", "data-westron-to",
                "data-westron-notes",
            ]
            where element.has(attribute) {
                report(element.line, "\(attribute) outside every screen: it goes inside a data-westron-screen")
            }
            if element.has("data-westron-system"), !element.has("data-westron-screen") {
                report(element.line, "data-westron-system outside every screen: it goes inside a data-westron-screen")
            }
        }

        // westron's classes.
        let westron = element.classes.filter { $0.hasPrefix("westron-") }

        // A native control or picture is a westron component, or a part of a stand-in; outside every screen, the
        // page's own controls (a switch of themes) are not handed off.
        if Self.isNative(element), westron.isEmpty, screen != nil,
            !(ancestors + [element]).contains(where: {
                $0.has("data-westron-gap") || $0.has("data-westron-product")
                    || ($0.has("data-westron-system") && !$0.has("data-westron-screen"))
            })
        {
            report(
                element.line,
                "<\(element.name)> is not a westron component: write one westron draws on the web ("
                    + references.web.sorted().map { "westron-\($0)" }.joined(separator: ", ")
                    + "), or put it inside a stand-in marked data-westron-gap, data-westron-system or "
                    + "data-westron-product")
        }
        let components = westron.filter { !$0.contains("__") }
        if components.count > 1 {
            report(element.line, "two components on one element: " + components.joined(separator: ", "))
        }
        for name in westron where name.contains("__") {
            let pieces = name.dropFirst("westron-".count).components(separatedBy: "__")
            let id = pieces[0]
            let part = pieces.count > 1 ? pieces[1] : ""
            guard let card = references.cards[id] else {
                report(element.line, "\(name): no contract has the id \(id)")
                continue
            }
            if !card.contract.slots.contains(part) && !references.webParts.contains("\(id)__\(part)") {
                report(
                    element.line,
                    "\(name): \(part) is neither a slot of \(id) ("
                        + card.contract.slots.joined(separator: ", ") + ") nor a part westron.css draws")
            }
            if !ancestors.contains(where: { $0.classes.contains("westron-" + id) }) {
                report(element.line, "\(name) outside a westron-\(id): a part goes inside its component")
            }
        }
        guard let componentClass = components.first else { return }
        let id = String(componentClass.dropFirst("westron-".count))
        guard let card = references.cards[id] else {
            report(element.line, "\(componentClass): no contract has the id \(id)")
            return
        }
        guard references.web.contains(id) else {
            report(
                element.line,
                "\(componentClass): \(card.component) is not on the web yet; draw a stand-in that says “"
                    + "\(PrototypeCheck.gapWords)” and mark it data-westron-gap=\"\(id): not on the web yet\"")
            return
        }
        if screen == nil {
            report(element.line, "\(componentClass) outside every screen: it goes inside a data-westron-screen")
        }
        checkComponent(element, card: card, ancestors: ancestors)
    }

    /// `list-row` for "list-row: not on the web yet".
    static func gapComponent(_ value: String) -> String? {
        guard let colon = value.firstIndex(of: ":") else { return nil }
        let id = value[..<colon].trimmingCharacters(in: .whitespaces)
        return id.isEmpty ? nil : id
    }

    mutating func checkComponent(
        _ element: PrototypeHTML.Element, card: ComponentCard, ancestors: [PrototypeHTML.Element]
    ) {
        let contract = card.contract
        let className = "westron-" + contract.id
        var values: [String: String] = [:]
        var allowed = Set(contract.options.map { DesignSystemComponent.attribute($0.name) })
        allowed.formUnion(contract.states.map { "data-" + WebIcons.kebab($0) })
        allowed.formUnion(["data-theme", "data-pointer", "data-category"])
        allowed.formUnion(references.webAttributes[contract.id] ?? [])
        for option in contract.options {
            let attribute = DesignSystemComponent.attribute(option.name)
            guard let value = element.attribute(attribute) else {
                switch option.kind {
                case .enumeration(let options, nil):
                    report(
                        element.line,
                        "\(className) has no \(attribute): it is required, one of "
                            + options.map { "\"\($0)\"" }.joined(separator: ", "))
                case .icons(optional: false):
                    report(
                        element.line, "\(className) has no \(attribute): it is required, a name of the icon registry")
                case .tokenGroup(let group, nil):
                    report(
                        element.line,
                        "\(className) has no \(attribute): it is required, a token of \(group) by its path after "
                            + "\"\(group).\", as \(attribute)=\"body.regular\"")
                case .enumeration(_, let value?): values[option.name] = value
                case .bool(let value): values[option.name] = String(value)
                default: break
                }
                continue
            }
            switch option.kind {
            case .enumeration(let options, _):
                if !options.contains(value) {
                    report(
                        element.line,
                        "\(attribute)=\"\(value)\" on \(className) is not a value of its option \(option.name): "
                            + options.map { "\"\($0)\"" }.joined(separator: ", "))
                }
                values[option.name] = value
            case .bool:
                if !["", "true", "false"].contains(value) {
                    report(
                        element.line,
                        "\(attribute)=\"\(value)\" on \(className): a bool option is present, empty or \"true\", or \"false\""
                    )
                }
                values[option.name] = value == "false" ? "false" : "true"
            case .icons:
                if !references.icons.contains(value) {
                    report(element.line, "\(attribute)=\"\(value)\" on \(className) is not a name of the icon registry")
                }
            case .integer(_, let minimum):
                if let number = Int(value) {
                    if let minimum, number < minimum {
                        report(
                            element.line, "\(attribute)=\"\(value)\" on \(className) is under its minimum, \(minimum)")
                    }
                } else {
                    report(element.line, "\(attribute)=\"\(value)\" on \(className) is not a whole number")
                }
            case .tokenGroup(let group, _):
                if value.isEmpty {
                    report(element.line, "\(attribute) on \(className) is empty")
                } else if !references.tokens.values.contains(where: { $0.path == "\(group).\(value)" }) {
                    report(
                        element.line,
                        "\(attribute)=\"\(value)\" on \(className) is not a token of \(group): its path after "
                            + "\"\(group).\", as \(attribute)=\"body.regular\"")
                }
                values[option.name] = value
            }
        }
        for attribute in element.attributes
        where attribute.name.hasPrefix("data-") && !attribute.name.hasPrefix("data-westron-")
            && !allowed.contains(attribute.name)
        {
            report(
                element.line,
                "\(attribute.name) is not an option of \(contract.id); its options are "
                    + contract.options.map { DesignSystemComponent.attribute($0.name) }.joined(separator: ", "))
        }
        if let forced = element.attribute("data-westron-state") {
            for state in forced.split(separator: " ").map(String.init)
            where !PrototypeCheck.forcedStates.contains(state) || !contract.states.contains(state) {
                report(
                    element.line,
                    "data-westron-state=\"\(forced)\": \(state) is not a state it forces on \(contract.id) ("
                        + PrototypeCheck.forcedStates.filter(contract.states.contains).joined(separator: ", ") + ")")
            }
        }
        // The constraints, with the slots the instance fills.
        let filled = Set(
            element.descendantsAndSelf.dropFirst().flatMap(\.classes).compactMap { name -> String? in
                let prefix = className + "__"
                return name.hasPrefix(prefix) ? String(name.dropFirst(prefix.count)) : nil
            })
        let entries = card.document["constraints"]?.elements ?? []
        for (index, constraint) in contract.constraints.enumerated() {
            func matches(_ conditions: [String: [String]]) -> Bool {
                conditions.allSatisfy { option, allowed in values[option].map(allowed.contains) ?? false }
            }
            guard constraint.slots.allSatisfy(filled.contains), matches(constraint.when), !matches(constraint.require)
            else { continue }
            let description = index < entries.count ? entries[index]["description"]?.string ?? "" : ""
            let message =
                "\(className): "
                + constraint.when.sorted { $0.key < $1.key }.map { "\($0.key) \(values[$0.key] ?? "")" }
                .joined(separator: " and ")
                + " requires "
                + constraint.require.sorted { $0.key < $1.key }
                .map { "\($0.key) " + $0.value.joined(separator: " or ") }.joined(separator: " and ")
                + (description.isEmpty ? "" : ": " + ContextMarkdown.firstSentence(description).first)
            if constraint.forbids { report(element.line, message) } else { warn(element.line, message) }
        }
        if contract.id == "button", values["floating"] == "true",
            let bar = ancestors.last(where: {
                !$0.has("data-westron-screen")
                    && ($0.attribute("data-westron-system").map(Self.systemBars.contains) ?? false)
            }),
            let part = bar.attribute("data-westron-system")
        {
            report(
                element.line,
                "data-floating on westron-button inside data-westron-system=\"\(part)\" (line \(bar.line)): a button "
                    + "in a system toolbar, navigation-bar or tab-bar must not carry data-floating, because the system "
                    + "bar draws its own glass (decisions/0015)")
        }
        // The name is the element's words or its aria-label. Where the element is a <label> around its native control
        // (a TextField with a glyph, a check or a selectable chip), the name is the control's: its own aria-label or
        // aria-labelledby, or the label's words around it; an aria-label on the <label> names no control.
        func named(_ element: PrototypeHTML.Element) -> Bool {
            !(element.attribute("aria-label") ?? "").isEmpty || !(element.attribute("aria-labelledby") ?? "").isEmpty
        }
        let control = element.descendantsAndSelf.dropFirst().first { $0.classes.contains(className + "__input") }
        let words =
            control.map { control in
                PrototypeHTML.Element.collapsed(
                    element.children.map { node in
                        switch node {
                        case .text(let text, _): text
                        case .element(let child): child === control ? " " : " " + child.rawText + " "
                        }
                    }.joined())
            } ?? element.text
        if card.document["accessibility"]?["label"]?.string == "required", words.isEmpty,
            !(control.map(named) ?? named(element))
        {
            report(
                element.line,
                control == nil
                    ? "\(className) has no words and no aria-label: its contract requires a label"
                    : "\(className) has no words around its \(className)__input and no aria-label on it: its contract "
                        + "requires a label, and an aria-label on the <label> around the input names no control")
        }
    }

    // MARK: - The outline

    mutating func readScreen(_ root: PrototypeHTML.Element, name: String, ancestors: [PrototypeHTML.Element]) {
        let theme = (ancestors + [root]).last { $0.has("data-theme") }?.attribute("data-theme") ?? Self.noTheme
        let pointer = (ancestors + [root]).last { $0.has("data-pointer") }?.attribute("data-pointer")
        var ground = summary(root)
        var heads: [String] = []
        if let part = root.attribute("data-westron-system") {
            // The system draws the container's ground on the platforms: a sheet's, a sidebar's, a popover's material.
            var head =
                "presented as the system's `\(part)`, whose ground and material are the system's own on the platforms"
            if ground.contains(where: { $0.hasPrefix("`background") }) {
                head +=
                    ": the root's `background` here is the prototype's stand-in for it on the web, never set on the "
                    + "native container"
            }
            heads.append(head)
        }
        if let pattern = root.attribute("data-westron-pattern") {
            heads.append(
                "the pattern `\(pattern)`, `patterns/\(pattern).md`"
                    + (references.patterns[pattern] == true ? "" : " (proposed, not in the skill's context yet)"))
        }
        ground.insert(contentsOf: heads, at: 0)
        var lines: [String] = []
        for child in root.elements { lines += outline(child, depth: 0, screen: name) }
        prototype.screens.append(
            PrototypeModel.Screen(
                name: name, state: root.attribute("data-westron-screen-state"), themes: [theme], line: root.line,
                pointer: pointer, ground: ground, outline: lines))
    }

    /// The outline of an element, as Markdown list items at a depth.
    mutating func outline(_ element: PrototypeHTML.Element, depth: Int, screen: String) -> [String] {
        let indent = String(repeating: "  ", count: depth)
        if ["script", "style", "template"].contains(element.name) { return [] }
        if element.has("data-westron-notes") {
            let text = element.text
            if !prototype.notes.contains(where: { $0.screen == screen && $0.text == text }) {
                prototype.notes.append((screen, text))
            }
            return []
        }
        if componentClass(of: element) != nil { return component(element, depth: depth) }
        let children = { (self: inout PrototypeReader, depth: Int) -> [String] in
            element.elements.flatMap { self.outline($0, depth: depth, screen: screen) }
        }
        let styles = summary(element)
        let placed = styles.isEmpty ? "" : ": " + styles.joined(separator: "; ")
        if let gap = element.attribute("data-westron-gap") {
            // Two kinds. A gap that names a contract is westron's component, missing only on the web: its name, its
            // card and what the stand-in shows as its content, and no call, neither the component's nor its parts',
            // since it is built with the component from its card, not from the stand-in. A gap that names none is a
            // component westron does not have: a question and an issue draft, and the stand-in's contents as they are.
            let words = element.text.replacingOccurrences(of: PrototypeCheck.gapWords, with: "")
                .trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ".·—-:")))
            guard let id = Self.gapComponent(gap), let card = references.cards[id] else {
                var lines = [
                    indent + "- gap “\(gap)”: no contract names it, a component westron does not have: ask the person, "
                        + "and draft an issue; do not build it from the stand-in"
                ]
                if !words.isEmpty { lines.append(indent + "  - words on the stand-in: “\(words)”") }
                return lines + contents(element, depth: depth + 1, slot: "on the stand-in")
            }
            var line = indent + "- gap “\(gap)”: \(card.component), card `\(ComponentCard.path(id))`"
            let glyphs = element.descendantsAndSelf.filter { $0.classes.contains("westron-icon") }
                .compactMap { $0.attribute("data-glyph") }
            if !glyphs.isEmpty {
                line +=
                    "; the stand-in shows as its content the " + (glyphs.count == 1 ? "glyph " : "glyphs ")
                    + glyphs.map { "`\($0)`" }.joined(separator: ", ")
            }
            var lines = [
                line,
                indent + "  - \(card.component) is westron's, missing only on the web: build it with \(card.component) "
                    + "from its card, not from the stand-in's parts; its options, which the stand-in cannot show, from "
                    + "the notes, or ask",
            ]
            if !words.isEmpty { lines.append(indent + "  - words on the stand-in: “\(words)”") }
            return lines + standInContents(element, depth: depth + 1)
        }
        var heads: [String] = []
        if let part = element.attribute("data-westron-system") {
            var head = "system `\(part)`, the platform's own container: the prototype draws a stand-in"
            if !styles.isEmpty, !Self.isNative(element) {
                // The stand-in's values draw it on the web; the native container keeps the system's ground.
                head +=
                    ", whose values are the stand-in's, not the native container's, which keeps the system's own "
                    + "ground and material"
            }
            heads.append(head)
        }
        if let pattern = element.attribute("data-westron-pattern") {
            heads.append(
                "pattern `\(pattern)`, `patterns/\(pattern).md`"
                    + (references.patterns[pattern] == true ? "" : " (proposed, not in the skill's context yet)"))
        }
        if let product = element.attribute("data-westron-product") {
            heads.append("the product's own “\(product)”, composed from westron's components")
        }
        if !heads.isEmpty {
            if Self.isNative(element) { heads.append("drawn as a " + native(element)) }
            var lines = [indent + "- " + heads.joined(separator: "; ") + (Self.isNative(element) ? "" : placed)]
            if let target = element.attribute("data-westron-to") { lines.append(indent + "  - " + opens(target)) }
            if !element.ownText.isEmpty, !Self.isNative(element) {
                lines.append(indent + "  - text “\(element.ownText)”")
            }
            return lines + children(&self, depth + 1)
        }
        if Self.isNative(element) {
            // A stand-in's own control: what it is, not how the stand-in draws it.
            var lines = [indent + "- " + native(element)]
            if let target = element.attribute("data-westron-to") { lines.append(indent + "  - " + opens(target)) }
            return lines + contents(element, depth: depth + 1)
        }
        if !element.ownText.isEmpty {
            var lines = [indent + "- text “\(element.text)”" + placed]
            if let target = element.attribute("data-westron-to") { lines.append(indent + "  - " + opens(target)) }
            return lines + contents(element, depth: depth + 1)
        }
        if !styles.isEmpty {
            return [indent + "- layout `<\(Self.tag(element))>`" + placed] + children(&self, depth + 1)
        }
        if element.elements.isEmpty {
            // Nothing the brief can name: said, never dropped.
            return [
                indent + "- not read: `<\(Self.tag(element))>`, line \(element.line): nothing the brief can name; "
                    + "ask what it draws"
            ]
        }
        return children(&self, depth)
    }

    /// `div.tile`: an element's name and classes.
    static func tag(_ element: PrototypeHTML.Element) -> String {
        element.name + (element.classes.isEmpty ? "" : "." + element.classes.joined(separator: "."))
    }

    /// A native control or picture of a stand-in: `native <button.tool>, named “More”: “…”`.
    func native(_ element: PrototypeHTML.Element) -> String {
        var line = "native `<\(Self.tag(element))" + (element.attribute("type").map { " type=\"\($0)\"" } ?? "")
        line += ">`, not a westron component"
        let name = ["aria-label", "alt", "placeholder", "title"].lazy.compactMap { element.attribute($0) }
            .first { !$0.isEmpty }
        if let name { line += ", named “\(name)”" }
        if !element.text.isEmpty { line += ": “\(element.text)”" }
        return line
    }

    /// The components and native controls inside an element whose words its own line gives: a text, a native
    /// control, a stand-in. Each component under its own lines, each native control with what is inside it.
    func contents(_ element: PrototypeHTML.Element, depth: Int, slot: String? = nil) -> [String] {
        element.elements.flatMap { child -> [String] in
            if componentClass(of: child) != nil { return component(child, depth: depth, slot: slot) }
            if Self.isNative(child) {
                return [String(repeating: "  ", count: depth) + "- " + native(child)]
                    + contents(child, depth: depth + 1, slot: slot)
            }
            return contents(child, depth: depth, slot: slot)
        }
    }

    /// What a stand-in for a contract's component shows inside it, as that component's content: each westron component
    /// by its name and words, with no call and no options, and each native control as one, so that nothing invites
    /// building the component from the stand-in's parts. Its glyphs are on the gap's own line.
    func standInContents(_ element: PrototypeHTML.Element, depth: Int) -> [String] {
        let indent = String(repeating: "  ", count: depth)
        return element.elements.flatMap { child -> [String] in
            if let id = componentID(of: child), let card = references.cards[id] {
                if id == "icon" { return [] }
                return [
                    indent + "- the stand-in shows, as content: \(card.component)"
                        + (child.text.isEmpty ? "" : " “\(child.text)”")
                ]
            }
            if Self.isNative(child) {
                return [indent + "- " + native(child)] + standInContents(child, depth: depth + 1)
            }
            return standInContents(child, depth: depth)
        }
    }

    /// Whether an element is not drawn: `hidden`, `aria-hidden="true"`, or `display: none` or `visibility: hidden`
    /// from its `style` or a rule of the page's own that selects it.
    func isHidden(_ element: PrototypeHTML.Element) -> Bool {
        if element.has("hidden") || element.attribute("aria-hidden") == "true"
            || ["script", "style", "template"].contains(element.name)
        {
            return true
        }
        let declarations =
            rules.filter { $0.subjects.contains { $0.matches(element) } }.flatMap(\.declarations)
            + (inline[ObjectIdentifier(element)] ?? [])
        return declarations.contains { declaration in
            let value = declaration.value.lowercased()
            return (declaration.property == "display" && value.hasPrefix("none"))
                || (declaration.property == "visibility" && (value == "hidden" || value == "collapse"))
        }
    }

    /// The words of an element a reader sees: none of a hidden element's.
    func visibleText(_ element: PrototypeHTML.Element) -> String {
        guard !isHidden(element) else { return "" }
        return PrototypeHTML.Element.collapsed(
            element.children.map { node in
                switch node {
                case .text(let text, _): text
                case .element(let child): " " + visibleText(child) + " "
                }
            }.joined())
    }

    func opens(_ target: String) -> String {
        "opens the screen “\(target)”"
    }

    /// A component's lines: its contract name, words, options, states, navigation, placement and the components in
    /// its slots.
    func component(_ element: PrototypeHTML.Element, depth: Int, slot: String? = nil) -> [String] {
        let indent = String(repeating: "  ", count: depth)
        guard let id = componentID(of: element), let card = references.cards[id] else { return [] }
        let contract = card.contract
        var head =
            indent + "- " + (slot.map { "\($0): " } ?? "")
            + "\(card.component) (`westron-\(id)`, card `\(ComponentCard.path(id))`)"
        // A view whose call takes its glyph alone, `Icon(.tray)`, with this instance's glyph: no label, as the card's
        // shortest call.
        if let call = card.shortestCall,
            call.range(of: #"^\#(card.component)\(\.[A-Za-z0-9]+\)$"#, options: .regularExpression) != nil,
            let option = contract.options.first(where: { $0.kind.isIcons }),
            let glyph = element.attribute(DesignSystemComponent.attribute(option.name)),
            (element.attribute("aria-label") ?? "").isEmpty, element.text.isEmpty
        {
            head += ", `\(card.component)(.\(SwiftName.declared(glyph)))`"
        }
        if let label = element.attribute("aria-label"), !label.isEmpty {
            head += ", named “\(label)”"
        } else if !element.text.isEmpty {
            head += ": “\(element.text)”"
        }
        var lines = [head]
        let written = contract.options.compactMap { option -> (option: ComponentContract.Option, value: String)? in
            guard let value = element.attribute(DesignSystemComponent.attribute(option.name)) else { return nil }
            if case .bool = option.kind { return (option, value == "false" ? "false" : "true") }
            return (option, value)
        }
        if let call = card.swiftUICall(written) { lines.append(indent + "  - in SwiftUI: \(call)") }
        if contract.reads.contains("category"), let category = categories[ObjectIdentifier(element)],
            let known = references.categories.first(where: { $0.name == category.name })
        {
            lines.append(
                indent + "  - the list's color `\(known.name)`, data-category on "
                    + (category.own ? "it" : "an element around it") + " → `.category(.\(known.caseName))`"
                    + (category.own ? "" : " on that element"))
        }
        for option in contract.options {
            guard let written = element.attribute(DesignSystemComponent.attribute(option.name)) else { continue }
            var value = written
            if case .bool = option.kind { value = written == "false" ? "false" : "true" }
            let spelling = card.swiftUISpelling(option, value)
            var line =
                indent + "  - `\(option.name)`: `\(value)` → "
                + (option.kind.isIcons ? "`.\(SwiftName.declared(value))` (\(spelling))" : spelling)
            if option.kind.isIcons, !references.webGlyphs.contains(value) {
                line += " (no web glyph yet: the prototype draws the registry's default, `\(references.fallbackIcon)`)"
            }
            lines.append(line)
        }
        for state in Self.states(element, contract: contract) {
            lines.append(
                indent
                    + "  - state `\(state.state)`\(state.forced ? ", forced in the still frame" : "") → \(card.stateHow(state.state))"
            )
        }
        if let target = element.attribute("data-westron-to") { lines.append(indent + "  - " + opens(target)) }
        let styles = summary(element)
        if !styles.isEmpty { lines.append(indent + "  - placed: " + styles.joined(separator: "; ")) }
        // The components in its slots, each under the slot it fills.
        func inner(_ node: PrototypeHTML.Element, slot: String?) -> [String] {
            node.elements.flatMap { child -> [String] in
                if componentClass(of: child) != nil {
                    return component(child, depth: depth + 1, slot: slot.map { "in the slot `\($0)`" })
                }
                let part = child.classes.first { $0.hasPrefix("westron-\(id)__") }
                    .map { String($0.dropFirst("westron-\(id)__".count)) }
                return inner(child, slot: part ?? slot)
            }
        }
        return lines + inner(element, slot: nil)
    }

    /// The states the markup sets on a component, as its contract names them: on its element, or on the part that
    /// carries them, a ListRow's action (`westron-list-row__action`) and a Disclosure's chevron, its header's.
    static func states(_ element: PrototypeHTML.Element, contract: ComponentContract) -> [(state: String, forced: Bool)]
    {
        var out: [(String, Bool)] = []
        func on(_ name: String, _ test: Bool) {
            if test, contract.states.contains(name), !out.contains(where: { $0.0 == name }) {
                out.append((name, false))
            }
        }
        let parts = ["westron-\(contract.id)__action", "westron-\(contract.id)__chevron"]
        let carriers =
            [element]
            + (element.descendantsAndSelf.dropFirst().first { !Set($0.classes).isDisjoint(with: parts) }.map { [$0] }
                ?? [])
        func any(_ test: (PrototypeHTML.Element) -> Bool) -> Bool { carriers.contains(where: test) }
        // Forced states as the stylesheet draws them: on a Disclosure's chevron, and on the element of any other.
        let forcedCarrier =
            carriers.first { $0.classes.contains("westron-\(contract.id)__chevron") }
            ?? (contract.id == "disclosure" ? nil : element)
        let forced = (forcedCarrier?.attribute("data-westron-state") ?? "").split(separator: " ").map(String.init)
        for state in contract.states {
            switch state {
            case "disabled": on(state, any { $0.has("disabled") || $0.attribute("aria-disabled") == "true" })
            case "loading": on(state, any { $0.attribute("aria-busy") == "true" })
            case "expanded": on(state, any { $0.attribute("aria-expanded") == "true" })
            case "checked": on(state, any { $0.has("checked") || $0.attribute("aria-pressed") == "true" })
            case "selected": on(state, any { $0.has("aria-current") && $0.attribute("aria-current") != "false" })
            case "chosen":
                on(
                    state,
                    any { $0.attribute("aria-checked") == "true" || $0.has("data-chosen") })
            default:
                if forced.contains(state) {
                    out.append((state, true))
                } else {
                    on(state, element.has("data-" + WebIcons.kebab(state)))
                }
            }
        }
        return out.map { (state: $0.0, forced: $0.1) }
    }

    /// The values the page's own CSS gives an element, as the brief names them: each token by its path and its Swift
    /// member, a text role whole, a raw value as a question.
    func summary(_ element: PrototypeHTML.Element) -> [String] {
        var byProperty: [(property: String, declaration: PrototypeCSS.Declaration)] = []
        func add(_ declaration: PrototypeCSS.Declaration) {
            byProperty.removeAll { $0.property == declaration.property }
            byProperty.append((declaration.property, declaration))
        }
        for rule in rules where rule.subjects.contains(where: { $0.matches(element) }) {
            rule.declarations.forEach(add)
        }
        (inline[ObjectIdentifier(element)] ?? []).forEach(add)

        var out: [String] = []
        var roles: [String] = []
        for (property, declaration) in byProperty where !property.hasPrefix("--") {
            let found = tokens(in: declaration.value)
            let names = found.map(\.name)
            if PrototypeCSS.roleParts.contains(property),
                let role = names.first.flatMap({ references.tokens[$0] }),
                role.path.hasPrefix(AppleTokenModel.textRoleGroup + ".")
            {
                if !roles.contains(role.path) {
                    roles.append(role.path)
                    let member = role.swift.map { " → `.textRole(.\($0))`" } ?? ""
                    out.append("text role `\(role.path.dropFirst(AppleTokenModel.textRoleGroup.count + 1))`" + member)
                }
                continue
            }
            if !PrototypeCSS.rawValues(property: property, value: declaration.value).isEmpty {
                out.append("`\(property)`: raw `\(declaration.value)`, a question (below)")
                continue
            }
            guard !names.isEmpty else { continue }
            out.append(
                "`\(property)`: "
                    + found.map { name, via -> String in
                        let token = references.tokens[name]!
                        return "`\(token.path)`" + (token.swift.map { " → `.\($0)`" } ?? "")
                            + (via.map { " (through `\($0)`)" } ?? "")
                    }.joined(separator: ", ")
                    + (PrototypeCSS.isScaled(declaration.value)
                        ? ", scaled in `\(declaration.value)`, a question (below)" : ""))
        }
        return out
    }

    /// The tokens a value names, each with the page's own custom property it is reached through, if any:
    /// `var(--gap)` with `--gap: var(--westron-space-200)` names `--westron-space-200` through `--gap`.
    func tokens(in value: String, via: String? = nil, depth: Int = 0) -> [(name: String, via: String?)] {
        PrototypeCSS.references(value).flatMap { name -> [(name: String, via: String?)] in
            if references.tokens[name] != nil { return [(name, via)] }
            guard depth < 8, !name.hasPrefix("--westron-"), let inner = customProperties[name] else { return [] }
            return tokens(in: inner, via: via ?? name, depth: depth + 1)
        }
    }
}
