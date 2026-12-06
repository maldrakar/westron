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

        // The page: its title, westron's stylesheet, no other.
        if let title = elements.first(where: { $0.name == "title" }), !title.text.isEmpty {
            prototype.title = title.text
        } else {
            report(nil, "no <title>: the title names the prototype in its brief")
        }
        var linked = false
        for element in elements {
            if element.name == "link",
                (element.attribute("rel") ?? "").lowercased().split(separator: " ")
                    .contains("stylesheet")
            {
                let href = element.attribute("href") ?? ""
                if Self.lastComponent(href) == "westron.css" {
                    linked = true
                } else {
                    report(
                        element.line,
                        "the stylesheet \(href) is not westron's: a prototype draws with westron.css and its own "
                            + "<style>, no other library")
                }
            }
            if element.name == "script", let src = element.attribute("src"), Self.lastComponent(src) != "westron.js" {
                report(
                    element.line, "the script \(src) is not westron's: a prototype loads westron.js and no other file")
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
            if let component = componentClass(of: element) ?? partClass(of: element) {
                for declaration in css.declarations
                where !PrototypeCSS.placementProperties.contains(declaration.property) {
                    report(declaration.line, restyled(declaration.property, component))
                }
            }
        }

        // The elements and their annotations.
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

    func restyled(_ property: String, _ className: String) -> String {
        "sets \(property) on \(className): nothing of the page's own redraws a westron component, only where it "
            + "stands (margin, width, grid and flex placement)"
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
            let subjects = PrototypeCSS.selectors(rule.prelude).map(PrototypeCSS.subject)
            if let westron = subjects.flatMap(\.classes).first(where: { $0.hasPrefix("westron-") }) {
                for declaration in rule.declarations
                where !PrototypeCSS.placementProperties.contains(declaration.property) {
                    report(declaration.line, restyled(declaration.property, westron))
                }
            }
            if !rule.conditional { rules.append((subjects, rule.declarations)) }
        }
    }

    mutating func checkDeclaration(_ declaration: PrototypeCSS.Declaration, roles: inout [String: Set<String>]) {
        if declaration.property.hasPrefix("--westron-") {
            report(
                declaration.line,
                "\(declaration.property) is declared again: a prototype uses westron's tokens and never redefines one")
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
        if let glyph = element.attribute("data-glyph"), !references.icons.contains(glyph) {
            report(element.line, "data-glyph=\"\(glyph)\" is not a name of the icon registry (spec/icons/icons.yaml)")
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
        if let gap = element.attribute("data-westron-gap") {
            if gap.trimmingCharacters(in: .whitespaces).isEmpty {
                report(element.line, "data-westron-gap is empty: say what is missing, as \"<id>: not on the web yet\"")
            }
            if !element.text.contains(PrototypeCheck.gapWords) {
                report(
                    element.line,
                    "the gap \"\(gap)\" does not say, visibly, “\(PrototypeCheck.gapWords)”: a stand-in says what it is"
                )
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
        checkComponent(element, card: card)
    }

    /// `icon-tile` for "icon-tile: not on the web yet".
    static func gapComponent(_ value: String) -> String? {
        guard let colon = value.firstIndex(of: ":") else { return nil }
        let id = value[..<colon].trimmingCharacters(in: .whitespaces)
        return id.isEmpty ? nil : id
    }

    mutating func checkComponent(_ element: PrototypeHTML.Element, card: ComponentCard) {
        let contract = card.contract
        let className = "westron-" + contract.id
        var values: [String: String] = [:]
        var allowed = Set(contract.options.map { DesignSystemComponent.attribute($0.name) })
        allowed.formUnion(contract.states.map { "data-" + WebIcons.kebab($0) })
        allowed.insert("data-theme")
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
            case .tokenGroup:
                if value.isEmpty { report(element.line, "\(attribute) on \(className) is empty") }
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
        if card.document["accessibility"]?["label"]?.string == "required", element.text.isEmpty,
            (element.attribute("aria-label") ?? "").isEmpty, (element.attribute("aria-labelledby") ?? "").isEmpty
        {
            report(element.line, "\(className) has no words and no aria-label: its contract requires a label")
        }
    }

    // MARK: - The outline

    mutating func readScreen(_ root: PrototypeHTML.Element, name: String, ancestors: [PrototypeHTML.Element]) {
        let theme = (ancestors + [root]).last { $0.has("data-theme") }?.attribute("data-theme") ?? Self.noTheme
        var ground = summary(root)
        if let part = root.attribute("data-westron-system") {
            ground.insert("presented as the system's `\(part)`", at: 0)
        }
        var lines: [String] = []
        for child in root.elements { lines += outline(child, depth: 0, screen: name) }
        prototype.screens.append(
            PrototypeModel.Screen(
                name: name, state: root.attribute("data-westron-screen-state"), themes: [theme], line: root.line,
                ground: ground, outline: lines))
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
            var line = indent + "- gap “\(gap)”"
            if let id = Self.gapComponent(gap), let card = references.cards[id] {
                line +=
                    ": \(card.component), card `\(ComponentCard.path(id))`; its call `\(card.shortestCall ?? card.component)`"
            }
            var lines = [line]
            let words = element.text.replacingOccurrences(of: PrototypeCheck.gapWords, with: "")
                .trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ".·—-:")))
            if !words.isEmpty { lines.append(indent + "  - words on the stand-in: “\(words)”") }
            for inner in element.descendantsAndSelf.dropFirst() where componentClass(of: inner) != nil {
                lines += component(inner, depth: depth + 1, slot: "on the stand-in")
            }
            return lines
        }
        var heads: [String] = []
        if let part = element.attribute("data-westron-system") {
            heads.append("system `\(part)`, the platform's own container: the prototype draws a stand-in")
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
            var lines = [indent + "- " + heads.joined(separator: "; ") + placed]
            if let target = element.attribute("data-westron-to") { lines.append(indent + "  - " + opens(target)) }
            if !element.ownText.isEmpty { lines.append(indent + "  - text “\(element.ownText)”") }
            return lines + children(&self, depth + 1)
        }
        if !element.ownText.isEmpty {
            var lines = [indent + "- text “\(element.text)”" + placed]
            if let target = element.attribute("data-westron-to") { lines.append(indent + "  - " + opens(target)) }
            for inner in element.descendantsAndSelf.dropFirst() where componentClass(of: inner) != nil {
                lines += component(inner, depth: depth + 1)
            }
            return lines
        }
        if !styles.isEmpty {
            let classes = element.classes.isEmpty ? "" : "." + element.classes.joined(separator: ".")
            return [indent + "- layout `<\(element.name)\(classes)>`" + placed] + children(&self, depth + 1)
        }
        return children(&self, depth)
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
        if let label = element.attribute("aria-label"), !label.isEmpty {
            head += ", named “\(label)”"
        } else if !element.text.isEmpty {
            head += ": “\(element.text)”"
        }
        var lines = [head]
        for option in contract.options {
            guard let written = element.attribute(DesignSystemComponent.attribute(option.name)) else { continue }
            var value = written
            if case .bool = option.kind { value = written == "false" ? "false" : "true" }
            var line = indent + "  - `\(option.name)`: `\(value)` → \(card.swiftUISpelling(option, value))"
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

    /// The states the markup sets on a component, as its contract names them.
    static func states(_ element: PrototypeHTML.Element, contract: ComponentContract) -> [(state: String, forced: Bool)]
    {
        var out: [(String, Bool)] = []
        func on(_ name: String, _ test: Bool) {
            if test, contract.states.contains(name), !out.contains(where: { $0.0 == name }) {
                out.append((name, false))
            }
        }
        let forced = (element.attribute("data-westron-state") ?? "").split(separator: " ").map(String.init)
        for state in contract.states {
            switch state {
            case "disabled": on(state, element.has("disabled") || element.attribute("aria-disabled") == "true")
            case "loading": on(state, element.attribute("aria-busy") == "true")
            case "expanded": on(state, element.attribute("aria-expanded") == "true")
            case "checked": on(state, element.has("checked") || element.attribute("aria-pressed") == "true")
            case "selected": on(state, element.has("aria-current") && element.attribute("aria-current") != "false")
            case "chosen":
                on(state, element.attribute("aria-selected") == "true" || element.attribute("aria-checked") == "true")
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
        for (property, declaration) in byProperty {
            let names = PrototypeCSS.references(declaration.value).filter { references.tokens[$0] != nil }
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
                    + names.map { name -> String in
                        let token = references.tokens[name]!
                        return "`\(token.path)`" + (token.swift.map { " → `.\($0)`" } ?? "")
                    }.joined(separator: ", "))
        }
        return out
    }
}
