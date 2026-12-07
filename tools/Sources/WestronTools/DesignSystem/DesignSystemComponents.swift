import Foundation

/// A component of the Design System artifact (#272, decisions/0020, point 5.1): `components/<Comp>/README.md`,
/// `preview.html`, and its part of `components/index.d.ts`, all from its contract, its web markup the web catalog's
/// own cell (`WebMatrixCell`), so that the preview draws what the snapshot matrix checks.
struct DesignSystemComponent {
    let card: ComponentCard
    let cell: WebMatrixCell
    /// The section of the page's component table.
    let group: String
    /// The values of the options whose values are tokens or icons, by option, as the snapshot matrix resolves them:
    /// Text's typography roles, Icon's registry names.
    var listed: [String: [String]] = [:]

    var contract: ComponentContract { card.contract }
    var document: JSON { card.document }
    /// `Button`, `ListRow`: the folder's name, an ASCII identifier.
    var name: String { AppleComponents.typeName(contract.id) }
    var className: String { "westron-" + contract.id }

    /// The groups decisions/0020 proposes, by contract id; a component not named here is in "Components".
    static let groups = [
        "button": "Actions", "chip": "Actions", "text-field": "Inputs", "checkbox": "Inputs", "list-row": "Lists",
        "disclosure": "Lists", "text": "Content", "icon": "Content", "icon-tile": "Content", "rule": "Content",
        "surface": "Content",
    ]
    static let defaultGroup = "Components"

    static func attribute(_ option: String) -> String { "data-" + WebIcons.kebab(option) }

    // MARK: - Options

    /// An option's values as the markup writes them; a bool's are `true` and `false`.
    func values(_ option: ComponentContract.Option) -> [String] {
        switch option.kind {
        case .enumeration(let values, _): values
        case .bool: ["false", "true"]
        case .tokenGroup, .icons: listed[option.name] ?? []
        case .integer: []
        }
    }

    /// Whether every instance names a value: an enum, a token option or a glyph with no default.
    func isRequired(_ option: ComponentContract.Option) -> Bool {
        switch option.kind {
        case .enumeration(_, nil), .tokenGroup(_, nil), .icons(optional: false): true
        default: false
        }
    }

    func defaultValue(_ option: ComponentContract.Option) -> String? {
        switch option.kind {
        case .enumeration(_, let value): value
        case .bool(let value): value ? "true" : "false"
        case .tokenGroup(_, let value): value
        case .integer(let value, _): String(value)
        case .icons: nil
        }
    }

    /// The first enum option, which the preview's columns take: the variant.
    var columnOption: ComponentContract.Option? {
        contract.options.first { if case .enumeration = $0.kind { true } else { false } }
    }

    var sizeOption: ComponentContract.Option? {
        contract.options.first { $0.name == "size" && $0 != columnOption && !values($0).isEmpty }
    }

    /// Whether a constraint the contract makes an error forbids these options.
    func isForbidden(_ options: [String: String]) -> Bool {
        contract.constraints.contains { constraint in
            constraint.forbids && constraint.slots.isEmpty
                && constraint.when.allSatisfy { option, values in options[option].map(values.contains) ?? false }
                && !constraint.require.allSatisfy { option, values in options[option].map(values.contains) ?? false }
        }
    }

    /// The options at their defaults, a required enum at its first value.
    var defaults: [String: String] {
        var options: [String: String] = [:]
        for option in contract.options {
            if let value = defaultValue(option) ?? values(option).first { options[option.name] = value }
        }
        return options
    }

    /// The markup of one instance: the catalog's cell, the default options left out as the markup leaves them.
    func html(_ options: [String: String], state: String? = nil) -> String {
        var written: [String: String] = [:]
        for option in contract.options {
            guard let value = options[option.name] else { continue }
            if value == defaultValue(option), case .enumeration = option.kind { continue }
            written[option.name] = value
        }
        return cell.html(written, state, nil)
    }

    /// `data-variant="primary"`, `data-icon-only`.
    func written(_ option: ComponentContract.Option, _ value: String) -> String {
        if case .bool = option.kind {
            return value == "true" ? Self.attribute(option.name) : "no \(Self.attribute(option.name))"
        }
        return "\(Self.attribute(option.name))=\"\(value)\""
    }

    // MARK: - README

    /// The states as the markup sets them live, by contract state. A state not named here fails generation
    /// (`checkStates`): whoever brings a component with another state to the web decides how its markup sets it.
    static let liveStates = [
        "hover": "`:hover`, under a pointer that hovers",
        "focus": "`:focus-visible`, from the keyboard; a click draws no ring",
        "pressed": "`:active`, while a press is held",
        "checked": "the native `checked` attribute or property of the checkbox, which a press toggles",
        "disabled": "the native `disabled` attribute",
        "loading": "`aria-busy=\"true\"`; `bundle.js` refuses its presses",
        "expanded": "`aria-expanded=\"true\"` on the chevron, and the content without `hidden`; `bundle.js` "
            + "toggles both on a press of a chevron with `data-westron-toggle`",
        "selected": "`aria-current` on a pressable row's action, or on a static row: the row the view shows",
        "chosen": "`role=\"radio\" aria-checked=\"true\"` on a pressable row's action, its rows in a "
            + "`role=\"radiogroup\"`; `data-chosen` on a static row",
        "dropTarget": "`data-drop-target` on the row, while a dragged row would drop into it",
    ]

    /// What one component's markup sets differently from `liveStates`, by component and state: said on its page
    /// alone.
    static let componentLiveStates = [
        "disclosure": [
            "disabled": "the native `disabled` attribute on the chevron, or `aria-disabled=\"true\"` on it: either "
                + "dims it and stills its hover and press, and `bundle.js` toggles neither"
        ],
        "list-row": [
            "disabled": "the native `disabled` attribute on a pressable row's `<button>` action (a link cannot be "
                + "disabled: a row that can be disabled is a `<button>`); `aria-disabled=\"true\"` on a static row. "
                + "Neither reaches the control at the row's start, a check: the product sets `disabled` on it too",
            "chosen": "`role=\"radio\"` on the action of every row of the choice, `aria-checked=\"true\"` on the "
                + "chosen one and `aria-checked=\"false\"` on the others, the rows in a `role=\"radiogroup\"` with "
                + "a name; the group's arrow keys and its single Tab stop are the product's. `data-chosen` on a "
                + "static row",
        ],
    ]

    /// Fails for a state `liveStates` does not know, naming the component and the state.
    static func checkStates(_ states: [String], component id: String, source: String) throws {
        let unknown = states.filter { liveStates[$0] == nil }
        guard unknown.isEmpty else {
            throw DesignSystemArtifact.Failure(
                description: "\(source): \(id)'s "
                    + (unknown.count == 1 ? "state " : "states ")
                    + ContextMarkdown.list(unknown.map { "\"\($0)\"" })
                    + " has no web spelling in DesignSystemComponent.liveStates "
                    + "(tools/Sources/WestronTools/DesignSystem/DesignSystemComponents.swift): decide how its markup "
                    + "sets it, live and in a still frame, and add it there")
        }
    }

    /// Fails for an own component's system option (`platforms.apple.systemOptions`, on a component with no system
    /// control) whose type `ComponentCard.environmentModifiers` does not know, naming the contract and the option:
    /// without the modifier, its SwiftUI spelling would be `Component(option: …)`, an API that does not exist.
    static func checkSystemOptions(
        _ systemOptions: [String: String], ownComponent: Bool, component id: String, source: String
    ) throws {
        guard ownComponent else { return }
        let unknown = systemOptions.filter { ComponentCard.environmentModifiers[$0.value] == nil }
            .sorted { $0.key < $1.key }
        guard unknown.isEmpty else {
            throw DesignSystemArtifact.Failure(
                description: "\(source): \(id)'s system "
                    + (unknown.count == 1 ? "option " : "options ")
                    + ContextMarkdown.list(unknown.map { "\"\($0.key)\" (\($0.value))" })
                    + " has no environment modifier in ComponentCard.environmentModifiers "
                    + "(tools/Sources/WestronTools/DesignSystem/DesignSystemComponents.swift): add the system's "
                    + "modifier that sets its type, as spec/conventions.md gives it")
        }
    }

    func stateLive(_ state: String) -> String {
        Self.componentLiveStates[contract.id]?[state] ?? Self.liveStates[state] ?? ""
    }

    func stillAttributes(_ state: String) -> String {
        WebMatrixCell.stateAttributes(state).trimmingCharacters(in: .whitespaces)
    }

    func readme(sources: [String], swiftUI: Bool = true) -> String {
        var out = ["# \(name)", ""]
        out += ContextMarkdown.wrap(card.summary)
        out += ["", "## Markup", ""]
        let required = contract.options.filter(isRequired).map { "`\(Self.attribute($0.name))`" }
        let absent =
            required.isEmpty
            ? "an absent one meaning the default."
            : required.count == contract.options.count
                ? (required.count == 1
                    ? "\(required[0]), which has no default: every instance writes it."
                    : "none with a default: every instance writes each.")
                : "an absent one meaning its default, but \(ContextMarkdown.list(required)), which "
                    + (required.count == 1 ? "has" : "have") + " none: every instance writes "
                    + (required.count == 1 ? "it." : "them.")
        out += ContextMarkdown.wrap(
            "A native element with the class `\(className)`; westron's stylesheet draws it, and nothing of the page's "
                + "own may redraw or imitate it. The options are data attributes on it, " + absent)
        out += ["", "```html", html(defaults), "```"]

        out += ["", "## Options", ""]
        for option in contract.options {
            var text = "`\(option.name)`, `\(Self.attribute(option.name))`"
            switch option.kind {
            case .enumeration(let values, let value):
                text +=
                    ": " + values.map { "`\"\($0)\"`" }.joined(separator: ", ") + ". "
                    + (value.map { "Absent: `\"\($0)\"`." } ?? "Required: every instance names one.")
            case .bool(let value):
                // A default of true is turned off by its spelling, as ListRow's data-guides="false".
                text +=
                    value
                    ? ": `\"false\"` is false; absent, empty or `\"true\"` is true, the default."
                    : ": present, empty or `\"true\"`, is true; absent is false, the default."
            case .tokenGroup(let group, let value):
                text +=
                    ": a \(group) token's path after `\(group).`, "
                    + ContextMarkdown.list(values(option).map { "`\"\($0)\"`" }, conjunction: "or") + ". "
                    + (value.map { "Absent: `\"\($0)\"`." } ?? "Required: every instance names one.")
            case .icons(let optional):
                text +=
                    ": a name of the icon registry, the section \"Icons\". "
                    + (optional ? "Absent: no glyph." : "Required: every instance names one.")
            case .integer:
                text += "."
            }
            if let description = option.description { text += " " + card.usable(description) }
            out += ContextMarkdown.item(text)
        }

        if !contract.slots.isEmpty {
            out += ["", "## Slots", ""]
            let markup = html(defaults)
            for slot in contract.slots {
                let slotClass = "\(className)__\(slot)"
                out += ContextMarkdown.item(
                    markup.contains(slotClass)
                        ? "`\(slot)`: a child `<span class=\"\(slotClass)\">`, as in the markup above."
                        : cell.slots[slot].map { "`\(slot)`: \($0)." } ?? "`\(slot)`: the element's content.")
            }
        }

        if !contract.states.isEmpty {
            out += ["", "## States", ""]
            for state in contract.states {
                let still = stillAttributes(state)
                var text = "`\(state)`: \(stateLive(state))."
                if still.hasPrefix("data-westron-state") {
                    text += " `\(still)` draws it in a still frame, a mockup's or a prototype's."
                }
                out += ContextMarkdown.item(text)
            }
        }

        let entries = document["constraints"]?.elements ?? []
        if !entries.isEmpty {
            out += ["", "## Rules", ""]
            for (constraint, entry) in zip(contract.constraints, entries) {
                let when =
                    ordered(constraint.when).map { option, values in
                        values.map { written(option, $0) }.map { "`\($0)`" }.joined(separator: " or ")
                    } + constraint.slots.map { "a filled `\($0)` slot" }
                let require = ordered(constraint.require).map { option, values in
                    "`\(Self.attribute(option.name))` other than "
                        + ContextMarkdown.list(values.map { "`\"\($0)\"`" }, conjunction: "or")
                }
                var text =
                    (constraint.forbids ? "**Never**: " : "**Avoid**: ") + ContextMarkdown.list(when) + " with "
                    + ContextMarkdown.list(require, conjunction: "or") + "."
                if let description = entry["description"]?.string { text += " " + card.usable(description) }
                out += ContextMarkdown.item(text)
            }
        }

        if let accessibility = document["accessibility"] {
            out += ["", "## Accessibility", ""]
            var facts: [String] = []
            if let role = accessibility["role"]?.string { facts.append("Role: `\(role)`.") }
            if let label = accessibility["label"]?.string {
                facts.append(label == "required" ? "Every instance needs an accessible name." : "Label: \(label).")
            }
            if let states = accessibility["states"]?.members, !states.isEmpty {
                facts.append(
                    "Announced: " + states.map { "`\($0.key)` as \($0.value.string ?? "")" }.joined(separator: ", ")
                        + ".")
            }
            if !facts.isEmpty { out += ContextMarkdown.item(facts.joined(separator: " ")) }
            if let description = accessibility["description"]?.string {
                out += ContextMarkdown.item(card.external(description))
            }
        }

        if let web = document["platforms"]?["web"]?["description"]?.string {
            out += ["", "## On the web", ""] + ContextMarkdown.wrap(Self.markupAsCode(card.external(web)))
        }

        if let description = document["description"]?.string {
            let rest = Self.markupAsCode(card.external(ContextMarkdown.firstSentence(description).rest))
            if !rest.isEmpty { out += ["", "## Behaviour", ""] + ContextMarkdown.wrap(rest) }
        }

        if swiftUI {
            out += ["", "## On the platforms", ""]
            out += ContextMarkdown.wrap(
                "What a platform agent writes for each attribute, generated from the contract; the westron skill's "
                    + "card for `\(contract.id)` has the rest.")
            out += ["", "| Contract | HTML | SwiftUI |", "|---|---|---|"]
            for option in contract.options {
                // A token option's and a glyph's values are listed above, not a row each.
                let shown = listed[option.name] != nil ? [] : values(option).filter { $0 != defaultValue(option) }
                for value in shown.isEmpty ? [""] : shown {
                    out.append(
                        "| `\(option.name)`\(value.isEmpty ? "" : ": `\(value)`") | "
                            + (value.isEmpty ? "`\(Self.attribute(option.name))`" : "`\(written(option, value))`")
                            + " | \(swiftUISpelling(option, value)) |")
                }
            }
            for state in contract.states {
                let html =
                    ["hover", "focus", "pressed"].contains(state)
                    ? "`:\(state == "pressed" ? "active" : state == "focus" ? "focus-visible" : state)`"
                    : "`\(stillAttributes(state))`"
                out.append("| state `\(state)` | \(html) | \(card.stateHow(state)) |")
            }
        }
        out += ["", "<!-- " + generatedNote(sources) + " -->"]
        return out.joined(separator: "\n") + "\n"
    }

    /// A contract's prose with its HTML tags, `<button class="westron-button">`, set as code outside code spans, so
    /// that the page shows them rather than drawing them.
    static func markupAsCode(_ text: String) -> String {
        text.components(separatedBy: "`").enumerated().map { index, part in
            guard index % 2 == 0 else { return part }
            return part.replacingOccurrences(
                of: #"<[/A-Za-z][^<>`]*>"#, with: "`$0`", options: .regularExpression)
        }.joined(separator: "`")
    }

    func generatedNote(_ sources: [String]) -> String {
        "Generated from \(ContextMarkdown.list(sources)) by `tools/westron generate`. Do not edit: change the sources "
            + "and generate again (platforms/web/design-system/README.md)."
    }

    private func ordered(_ conditions: [String: [String]]) -> [(ComponentContract.Option, [String])] {
        contract.options.compactMap { option in conditions[option.name].map { (option, $0) } }
    }

    /// The SwiftUI that a value of an option is (`ComponentCard.swiftUISpelling`).
    func swiftUISpelling(_ option: ComponentContract.Option, _ value: String) -> String {
        card.swiftUISpelling(option, value)
    }

    // MARK: - Preview

    /// The preview's height, row px: an estimate the page grows to fit.
    func previewHeight(_ tables: [[String]]) -> Int {
        let rows = tables.reduce(0) { $0 + $1.count }
        return min(4000, max(40, 32 + tables.count * 48 + rows * cell.previewRowHeight))
    }

    /// The preview's tables: the column option's values across, the sizes, the states and the other options' values
    /// down, each instance the catalog's cell; combinations a constraint forbids are left out. The markup, and each
    /// table's row labels. westron's site draws the same tables on a component's page (decisions/0021, point 3.1).
    func previewTables() -> (markup: [String], rows: [[String]]) {
        let columns = columnOption.map { option in values(option).map { (option, $0) } } ?? []
        let base = defaults
        func cells(_ options: [String: String], state: String? = nil) -> [String] {
            if columns.isEmpty { return [isForbidden(options) ? "" : html(options, state: state)] }
            return columns.map { option, value in
                var options = options
                options[option.name] = value
                return isForbidden(options) ? "" : html(options, state: state)
            }
        }
        var tables: [(label: String, rows: [(String, [String])])] = []
        if let size = sizeOption {
            tables.append(
                (
                    "Sizes",
                    values(size).map { value in
                        var options = base
                        options[size.name] = value
                        return (written(size, value), cells(options))
                    }
                ))
        }
        var states: [(String, [String])] = [("at rest", cells(base))]
        for state in contract.states { states.append((state, cells(base, state: state))) }
        tables.append(("States", states))
        var others: [(String, [String])] = []
        for option in contract.options where option != columnOption && option != sizeOption {
            for value in values(option) where value != defaultValue(option) {
                var options = base
                options[option.name] = value
                let row = cells(options)
                if row.contains(where: { !$0.isEmpty }) { others.append((written(option, value), row)) }
            }
        }
        if !others.isEmpty { tables.append(("Options", others)) }

        var out: [String] = []
        for table in tables {
            out.append("<table>")
            out.append("<caption>\(table.label)</caption>")
            if !columns.isEmpty {
                out.append(
                    "<tr><td></td>"
                        + columns.map { "<th scope=\"col\">\(escaped(written($0.0, $0.1)))</th>" }.joined() + "</tr>")
            }
            for row in table.rows {
                out.append(
                    "<tr><th scope=\"row\">\(escaped(row.0))</th>" + row.1.map { "<td>\($0)</td>" }.joined() + "</tr>")
            }
            out.append("</table>")
        }
        return (out, tables.map { $0.rows.map(\.0) })
    }

    /// The preview: `previewTables()` on a page of their own.
    func preview(sources: [String]) -> String {
        let tables = previewTables()
        let height = previewHeight(tables.rows)
        var out = [
            "<!-- @dsCard group=\"\(group)\" height=\(height) -->",
            "<!-- " + generatedNote(sources) + " Each instance is the web catalog's own cell. -->",
            "<!doctype html>",
            "<html lang=\"en\">",
            "<head>",
            "<meta charset=\"utf-8\">",
            "<title>\(name), preview</title>",
            "<style>",
            "  body { margin: 0; }",
            "  .ds-preview { display: grid; justify-items: start; gap: var(--westron-space-300); "
                + "padding: var(--westron-space-200); }",
            "  .ds-preview table { border-collapse: separate; border-spacing: var(--westron-space-200) "
                + "var(--westron-space-100); }",
            "  .ds-preview caption, .ds-preview th { font-family: var(--westron-typography-caption-medium-font-family); "
                + "font-size: var(--westron-typography-caption-medium-font-size); "
                + "font-weight: var(--westron-typography-caption-medium-font-weight); "
                + "line-height: var(--westron-typography-caption-medium-line-height); "
                + "color: var(--westron-color-text-secondary); text-align: start; white-space: nowrap; }",
            "  .ds-preview td { vertical-align: middle; }",
            "</style>",
            "</head>",
            "<body>",
            "<div class=\"ds-preview\" id=\"root\">",
        ]
        out += tables.markup
        out += ["</div>", "</body>", "</html>"]
        return out.joined(separator: "\n") + "\n"
    }

    func escaped(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    // MARK: - Types

    /// The component's part of `index.d.ts`: its options as types, `<Comp>Props`, and its states.
    func typeDeclarations(iconType: String) -> [String] {
        var out = ["", "/**", " * \(name): \(card.summary)", " *", " * Markup: \(html(defaults))", " */"]
        var props: [String] = []
        for option in contract.options {
            let typeName = name + option.name.prefix(1).uppercased() + option.name.dropFirst()
            let type: String
            switch option.kind {
            case .enumeration(let values, _):
                out.append("export type \(typeName) = " + values.map { "\"\($0)\"" }.joined(separator: " | ") + ";")
                type = typeName
            case .bool: type = "boolean"
            case .integer: type = "number"
            case .icons: type = iconType
            case .tokenGroup:
                let listed = values(option)
                if listed.isEmpty {
                    type = "string"
                } else {
                    out.append("export type \(typeName) = " + listed.map { "\"\($0)\"" }.joined(separator: " | ") + ";")
                    type = typeName
                }
            }
            let required = isRequired(option)
            var doc = "`\(Self.attribute(option.name))`"
            if let value = defaultValue(option) {
                doc += "; absent: `\(value)`"
            } else if required {
                doc += "; required"
            }
            doc += "."
            if let description = option.description {
                doc += " " + ContextMarkdown.firstSentence(card.usable(description)).first
            }
            props += [
                "  /** \(doc.replacingOccurrences(of: "*/", with: "* /")) */",
                "  \(option.name)\(required ? "" : "?"): \(type);",
            ]
        }
        if !contract.states.isEmpty {
            out.append(
                "/** The states: "
                    + contract.states.map { state in
                        let still = stillAttributes(state)
                        return still.isEmpty ? state : "\(state) (`\(still)`)"
                    }.joined(separator: ", ") + ". */")
            out.append(
                "export type \(name)State = " + contract.states.map { "\"\($0)\"" }.joined(separator: " | ") + ";")
        }
        if !contract.slots.isEmpty {
            let markup = html(defaults)
            let children = contract.slots.filter { markup.contains("\(className)__\($0)") }
            out.append(
                children == contract.slots
                    ? "/** The slots, children of the element: "
                        + contract.slots.map { "`\(className)__\($0)`" }.joined(separator: ", ") + ". */"
                    : "/** The slots: "
                        + contract.slots.map { slot in
                            children.contains(slot)
                                ? "`\(slot)`, the child `\(className)__\(slot)`"
                                : "`\(slot)`, " + (cell.slots[slot] ?? "the element's content")
                        }.joined(separator: "; ") + ". */")
            out.append(
                "export type \(name)Slot = " + contract.slots.map { "\"\($0)\"" }.joined(separator: " | ") + ";")
        }
        out.append("export interface \(name)Props {")
        out += props
        out.append("}")
        return out
    }
}

extension ComponentCard {
    /// The SwiftUI that a value of an option is: the system's argument, a parameter of the style's overload, or the
    /// type the card names. One mapping for the Design System artifact's table "On the platforms" and the prototype
    /// handoff's brief (`PrototypeBrief`).
    func swiftUISpelling(_ option: ComponentContract.Option, _ value: String) -> String {
        let target = targets.first
        // An own component's system option is the system's environment modifier, which the product writes on the
        // component or a container (spec/conventions.md, "System options of an own component").
        if let system = contract.apple?.systemOptions[option.name], target == nil,
            let modifier = Self.environmentModifiers[system]
        {
            return value.isEmpty
                ? "`.\(modifier)(_:)`, the system's `\(system)`"
                : "`.\(modifier)(.\(SwiftName.declared(value)))`, the system's `\(system)`"
        }
        // A token option is the hand-written modifier that takes the group's accessor, `.textRole(.heading.medium)`.
        if case .tokenGroup(let group, _) = option.kind, let accessor = AppleComponents.tokenAccessors[group],
            let modifier = functions.first(where: { $0.extends == "View" && $0.parameters.first?.type == accessor })?
                .name
        {
            let member = value.split(separator: ".").map { SwiftName.declared(String($0)) }.joined(separator: ".")
            return value.isEmpty
                ? "`.\(modifier)(_:)`, a `\(accessor)`: the token's path as its members"
                : "`.\(modifier)(.\(member))`"
        }
        if let system = contract.apple?.systemOptions[option.name] {
            let control = target?.control ?? component
            return value.isEmpty
                ? "the system's `\(system)`"
                : "`\(control)(\(option.name): .\(SwiftName.declared(value)), …)`, the system's `\(system)`"
        }
        if let target, let overload = styleOverload(target.modifier) {
            let typeName = component + option.name.prefix(1).uppercased() + option.name.dropFirst()
            if let parameter = overload.parameters.first(where: {
                $0.label == option.name || ($0.label == "_" && $0.type.hasPrefix(typeName))
            }) {
                let argument: String
                switch option.kind {
                case .bool: argument = value
                case .enumeration: argument = "." + SwiftName.declared(value)
                default: argument = "…"
                }
                let call = parameter.label == "_" ? argument : "…, \(parameter.label): \(argument)"
                return "`.\(target.modifier)(\(call))`"
            }
        }
        return swiftType(option).map { "\($0)" } ?? "none yet"
    }

    /// The system's environment modifier that sets a system type an own component's option names
    /// (`platforms.apple.systemOptions`), as spec/conventions.md gives it: Icon's and IconTile's `scale`.
    static let environmentModifiers: [String: String] = ["SwiftUI.Image.Scale": "imageScale"]

    /// The style's call with the values written, in the overload's order, `.buttonStyle(.primary, size: .m)`: the
    /// options `swiftUISpelling` gives as parameters of the style's overload, together. Nil when none is one.
    func swiftUICall(_ written: [(option: ComponentContract.Option, value: String)]) -> String? {
        guard let target = targets.first, let overload = styleOverload(target.modifier) else { return nil }
        var arguments: [String] = []
        for parameter in overload.parameters {
            let typeName = { (option: ComponentContract.Option) in
                component + option.name.prefix(1).uppercased() + option.name.dropFirst()
            }
            guard
                let (option, value) = written.first(where: { option, _ in
                    contract.apple?.systemOptions[option.name] == nil
                        && (parameter.label == option.name
                            || (parameter.label == "_" && parameter.type.hasPrefix(typeName(option))))
                })
            else { continue }
            let argument: String
            switch option.kind {
            case .bool: argument = value
            case .enumeration: argument = "." + SwiftName.declared(value)
            default: return nil
            }
            arguments.append(parameter.label == "_" ? argument : "\(parameter.label): \(argument)")
        }
        return arguments.isEmpty ? nil : "`.\(target.modifier)(\(arguments.joined(separator: ", ")))`"
    }
}
