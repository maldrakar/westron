/// The hand-written part of the web's snapshot matrix: per component, the markup of one cell, as Apple's
/// `<Component>MatrixCell` draws one, and the supplementary sheets for what no contract option sets (decisions/0020,
/// point 4.1). The combinations, sheets and their names are `SnapshotMatrix`'s, the same as Apple's.
struct WebMatrixCell: Sendable {
    /// A supplementary sheet: drawn on the axes of the sheets it applies to, its id `<id>_<sheet id>`, marked "not a
    /// contract option".
    struct Supplement: Sendable {
        let id: String
        /// What it draws, for the sheet's title: `label without icon`.
        let title: String
        /// Whether a sheet with these fixed values, by axis, gets this supplement.
        let applies: @Sendable ([String: String]) -> Bool
        /// The row axis's values it draws, in place of the sheet's: one page for the sheets that split the rows, its
        /// id without their `_rows-<n>` (Icon's `beside-text_all`, as Apple's catalog names it). Nil: the sheet's
        /// rows, a page per sheet.
        var rows: [String]? = nil
        /// What each cell draws, for the sheet's note.
        var note: String? = nil
    }

    let supplements: [Supplement]
    /// The markup of a cell: the options by name, the state (nil at rest) and the supplement (nil on the contract's
    /// sheets).
    let html: @Sendable (_ options: [String: String], _ state: String?, _ supplement: String?) -> String
    /// How the markup fills a slot that is neither a child `westron-<id>__<slot>` nor the element's content, by slot,
    /// for the Design System's README (Icon's label, an attribute).
    var slots: [String: String] = [:]
    /// The height of a row of the Design System's preview, px, for its estimate (`previewHeight`): a cell taller than
    /// a control, a card or a column of lines, sets its own.
    var previewRowHeight = 56

    /// The cells by component id.
    static let all: [String: WebMatrixCell] = [
        "button": button, "checkbox": checkbox, "chip": chip, "disclosure": disclosure, "icon": icon,
        "icon-tile": iconTile, "list-row": listRow, "rule": rule, "surface": surface, "text": text,
        "text-field": textField,
    ]

    /// The attributes of an element's options, `data-<option>="<value>"`, in the order given, leaving out the values
    /// `skip` names (a default the cell does not write, as Apple's call leaves it out).
    static func optionAttributes(_ options: [String: String], _ names: [String], skip: [String: String] = [:]) -> String
    {
        names.compactMap { name in
            guard let value = options[name], skip[name] != value else { return nil }
            return " data-\(WebIcons.kebab(name))=\"\(value)\""
        }.joined()
    }

    /// A paragraph of Text in a role and a color, by their token paths: the words of a sample beside a component.
    static func words(_ text: String, role: String, color: String = "text.primary") -> String {
        "<p class=\"westron-text\" data-role=\"\(role)\" style=\"color: var(--westron-color-"
            + color.replacingOccurrences(of: ".", with: "-") + ")\">\(text)</p>"
    }

    /// Which of a state's attributes a cell's element takes: a component whose native control is a part inside the
    /// element that carries its class (Checkbox's and a selectable Chip's input, a TextField's with a glyph) puts the
    /// native ones on that part and the forced one on the element.
    enum StateCarrier: Sendable {
        /// Every attribute, on the one element that is both.
        case both
        /// The native control's own: checked, disabled, aria-busy, and the ARIA and data attributes of the states a
        /// list sets (expanded, selected, chosen, dropTarget).
        case native
        /// `data-westron-state`, on the element that carries the class.
        case forced
    }

    /// The states a native element shows by its own attributes, and the rest forced through `data-westron-state`
    /// (decisions/0020, point 2.2): the attributes a cell's element takes for `state`, those of `carrier` only.
    static func stateAttributes(_ state: String?, on carrier: StateCarrier = .both) -> String {
        let native: Bool
        let attribute: String
        switch state {
        case nil: return ""
        case "checked": (native, attribute) = (true, " checked")
        case "disabled": (native, attribute) = (true, " disabled")
        case "loading": (native, attribute) = (true, " aria-busy=\"true\"")
        case "expanded": (native, attribute) = (true, " aria-expanded=\"true\"")
        case "selected": (native, attribute) = (true, " aria-current=\"true\"")
        case "chosen": (native, attribute) = (true, " role=\"radio\" aria-checked=\"true\"")
        case "dropTarget": (native, attribute) = (true, " data-drop-target")
        case let state?: (native, attribute) = (false, " data-westron-state=\"\(WebIcons.kebab(state))\"")
        }
        switch carrier {
        case .both: return attribute
        case .native: return native ? attribute : ""
        case .forced: return native ? "" : attribute
        }
    }

    /// Button's cell, as `ButtonMatrixCell` on Apple: "Save" after a check mark, and with the destructive role "Delete"
    /// after a filled circled cross; the supplement `label-without-icon` draws the label alone.
    static let button = WebMatrixCell(
        supplements: [
            Supplement(id: "label-without-icon", title: "label without icon") { $0["iconOnly"] == "false" }
        ],
        html: { options, state, supplement in
            let destructive = options["role"] == "destructive"
            var attributes = ""
            for name in ["variant", "size", "role"] {
                if let value = options[name] { attributes += " data-\(name)=\"\(value)\"" }
            }
            for name in ["iconOnly", "floating"] where options[name] == "true" {
                attributes += " data-\(WebIcons.kebab(name))"
            }
            attributes += stateAttributes(state)
            let icon =
                supplement == "label-without-icon"
                ? ""
                : "<span class=\"westron-button__icon\"><span class=\"westron-icon\" data-glyph=\""
                    + (destructive ? "xmarkCircleFill" : "check") + "\" aria-hidden=\"true\"></span></span>"
            let label = "<span class=\"westron-button__label\">\(destructive ? "Delete" : "Save")</span>"
            return "<button type=\"button\" class=\"westron-button\"\(attributes)>\(icon)\(label)</button>"
        })
}

extension WebMatrixCell {
    /// Text's cell, as `TextMatrixCell` on Apple: short words in Latin and Cyrillic in the role, in the sheet's
    /// text.primary, wrapping in its column.
    static let text = WebMatrixCell(
        supplements: [],
        html: { options, _, _ in
            let role = options["role"].map { " data-role=\"\($0)\"" } ?? ""
            return "<p class=\"westron-text\"\(role)>\(textSample)</p>"
        })

    /// The words `TextRoleSample` draws on Apple, each narrower than a column of a sheet in heading.large.
    static let textSample = "Tasks · Дела"

    /// Icon's cell, as `IconMatrixCell` on Apple: the glyph at the scale, decorative, in the sheet's body.regular and
    /// text.primary. Its supplements are Apple's: `beside-text`, the glyph inline before a word in four roles,
    /// and `color-roles`, the glyph in five color roles.
    static let icon = WebMatrixCell(
        supplements: [
            Supplement(
                id: "beside-text", title: "beside text", applies: { _ in true }, rows: ["tray", "check", "chevron"],
                note: "The role is not a contract option: the icon takes the font of its text, inline before a word. "
                    + "Each cell, top down: " + iconSampleRoles.joined(separator: ", ") + "."),
            Supplement(
                id: "color-roles", title: "color roles", applies: { _ in true },
                rows: ["tray", "sun", "pen", "check", "chevron", "flag"],
                note: "The color is not a contract option: the icon takes its context's color. Each cell: "
                    + (iconColorRoles + ["text.on-accent on background.accent"]).joined(separator: ", ") + "."),
        ],
        html: { options, _, supplement in
            func glyph(_ style: String = "") -> String {
                var attributes = options["glyph"].map { " data-glyph=\"\($0)\"" } ?? ""
                if let scale = options["scale"], scale != "medium" { attributes += " data-scale=\"\(scale)\"" }
                return "<span class=\"westron-icon\"\(attributes) aria-hidden=\"true\"\(style)></span>"
            }
            switch supplement {
            case "beside-text":
                // As `IconBesideText`: the icon inline before a word, space50 apart, the role the paragraph's.
                let gap = " style=\"margin-inline-end: var(--westron-space-50)\""
                return iconSampleRoles.map { role in
                    "<p class=\"westron-text\" data-role=\"\(role)\" style=\"white-space: nowrap\">\(glyph(gap))Aa</p>"
                }.joined()
            case "color-roles":
                // As `IconColorRoles`: two lines, the last glyph on background.accent in text.on-accent.
                let colored = iconColorRoles.map { role in
                    glyph(" style=\"color: var(--westron-color-\(role.replacingOccurrences(of: ".", with: "-")))\"")
                }
                let onAccent =
                    "<span style=\"display: inline-flex; padding: var(--westron-space-25); border-radius: "
                    + "var(--westron-radius-100); color: var(--westron-color-text-on-accent); background-color: "
                    + "var(--westron-color-background-accent)\">\(glyph())</span>"
                let line = "display: flex; align-items: center; gap: var(--westron-space-75)"
                return "<p class=\"westron-text\" data-role=\"body.regular\" style=\"display: grid; gap: "
                    + "var(--westron-space-50)\"><span style=\"\(line)\">\(colored[0..<3].joined())</span>"
                    + "<span style=\"\(line)\">\(colored[3])\(onAccent)</span></p>"
            default:
                // The sheet's text is body.regular (catalog.css), whose size the glyph takes.
                return glyph()
            }
        },
        slots: [
            "label": "`role=\"img\"` and `aria-label=\"…\"` on the element in place of `aria-hidden=\"true\"`, when "
                + "the glyph means something no text beside it says"
        ])

    /// The roles `beside-text` sets an icon in, Apple's `IconSampleRoles`: a system-font role, its strong weight, a
    /// heading in Onest and code in Geist Mono.
    static let iconSampleRoles = ["body.regular", "body.strong", "heading.large", "code.regular"]
    /// The color roles `color-roles` draws before the one on background.accent, by their path under `color`.
    static let iconColorRoles = ["text.primary", "status.success.icon", "category.teal.icon", "icon.tertiary"]
}
