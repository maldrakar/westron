/// The web's matrix cells of the controls after Button: Checkbox, Chip and TextField, each as its Apple
/// `<Component>MatrixCell` and the catalog's supplements draw it (`platforms/apple/Sources/WestronCatalog/`). The
/// states a control shows natively (checked, disabled) are on its native control, the input; the forced ones on the
/// element that carries the class (`StateCarrier`).
extension WebMatrixCell {
    // MARK: - Checkbox

    /// Checkbox's cell, as `CheckboxMatrixCell` on Apple: the check with a task's title, "Buy milk", in the sheet's
    /// body.regular and text.primary. Its supplements are Apple's `list-colors`, the twelve list colors with their
    /// labels hidden, and `text-roles`, a task's check and a subtask's.
    static let checkbox = WebMatrixCell(
        supplements: [
            Supplement(
                id: "list-colors", title: "the twelve list colors", applies: { _ in true },
                note: "The color comes from data-category on the check or an ancestor. Blue to olive in "
                    + "body.regular, amber to indigo in subheadline.regular; no labels, each check a bare input "
                    + "named by aria-label."),
            Supplement(
                id: "text-roles", title: "two text roles", applies: { _ in true },
                note: "The circle follows the text role of its label (P10): a task's, body.regular, and a subtask's, "
                    + "subheadline.regular."),
        ],
        html: { options, state, supplement in
            let variant = optionAttributes(options, ["variant"])
            func labelled(_ label: String) -> String {
                "<label class=\"westron-checkbox\"\(variant)\(stateAttributes(state, on: .forced))>"
                    + "<input type=\"checkbox\" class=\"westron-checkbox__input\""
                    + "\(stateAttributes(state, on: .native))>"
                    + "<span class=\"westron-checkbox__label\">\(label)</span></label>"
            }
            switch supplement {
            case "list-colors":
                // As `CheckboxColors` with no labels: two lines of six, no space between the hit areas.
                func line(_ names: ArraySlice<String>, role: String) -> String {
                    "<p class=\"westron-text\" data-role=\"\(role)\" style=\"display: flex\">"
                        + names.map { name in
                            "<input type=\"checkbox\" class=\"westron-checkbox\"\(variant) data-category=\"\(name)\" "
                                + "aria-label=\"\(name)\"\(stateAttributes(state))>"
                        }.joined() + "</p>"
                }
                return "<div>" + line(categories.prefix(6), role: checkboxSampleRoles[0])
                    + line(categories.suffix(6), role: checkboxSampleRoles[1]) + "</div>"
            case "text-roles":
                // As the supplement on Apple: "Task" and "Subtask" side by side, space200 apart, centred.
                return "<div style=\"display: flex; align-items: center; gap: var(--westron-space-200)\">"
                    + zip(["Task", "Subtask"], checkboxSampleRoles).map { label, role in
                        "<span class=\"westron-text\" data-role=\"\(role)\">\(labelled(label))</span>"
                    }.joined() + "</div>"
            default:
                return labelled("Buy milk")
            }
        },
        previewRowHeight: 48)

    /// The text roles of a task's check and a subtask's, Apple's `CheckboxSampleRole`.
    static let checkboxSampleRoles = ["body.regular", "subheadline.regular"]

    // MARK: - Chip

    /// Chip's cell, as `ChipMatrixCell` on Apple: the chip in its form, a tag, "Work" with the number sign. Its
    /// supplements are Apple's: `lit`, a lit chip in each state; `list-colors-1` to `-4`, lit chips in the twelve list
    /// colors; `text-only-selectable` and `-pressable`, a label of text alone; `long-label`, a long label in a narrow
    /// place.
    static let chip = WebMatrixCell(
        supplements: [
            Supplement(
                id: "lit", title: "lit, in each state", applies: { $0["form"] == "selectable" },
                note: "The chip is on, with its check in the icon's place, and in the row's state too: the accent fill "
                    + "darkens under the pointer and pressed (accent-hover, accent-pressed), which the generated "
                    + "sheets, each state alone, do not draw.")
        ]
            + stride(from: 0, to: categories.count, by: 3).map { start in
                let colors = categories[start..<start + 3]
                return Supplement(
                    id: "list-colors-\(start / 3 + 1)",
                    title: "lit, in the list colors " + colors.joined(separator: ", "),
                    applies: { $0["form"] == "selectable" },
                    note: "Every chip is on, with its check in the icon's place in the list's on-fill, and in the "
                        + "row's state too: a list's fill stays under the pointer and pressed. The color comes from "
                        + "data-category on the chip or an ancestor.")
            }
            + chipControls.map { form in
                Supplement(
                    id: "text-only-\(form)", title: "a label that is only text", applies: { $0["form"] == form },
                    note: "The label is text, with no icon: one line; the long one, given 4 × space.800, truncated "
                        + "at its end with an ellipsis. Lit, the check stands before the words and the chip grows by "
                        + "it and the gap.")
            }
            + [
                Supplement(
                    id: "long-label", title: "a long label in a narrow place", applies: { _ in true },
                    note: "The chip is given 4 × space.800, less than its label needs: one line, truncated at its "
                        + "end with an ellipsis.")
            ],
        html: { options, state, supplement in
            let form = options["form"] ?? "selectable"
            let variant = optionAttributes(options, ["variant"])
            func chip(
                _ label: String, glyph: String? = "hash", checked: Bool = false, category: String? = nil,
                narrow: Bool = false
            ) -> String {
                let icon =
                    glyph.map {
                        "<span class=\"westron-chip__icon\"><span class=\"westron-icon\" data-glyph=\"\($0)\" "
                            + "aria-hidden=\"true\"></span></span>"
                    } ?? ""
                let slots = icon + "<span class=\"westron-chip__label\">\(label)</span>"
                let context = category.map { " data-category=\"\($0)\"" } ?? ""
                let element: String
                switch form {
                case "pressable":
                    element =
                        "<button type=\"button\" class=\"westron-chip\"\(variant)\(context)\(stateAttributes(state))>"
                        + "\(slots)</button>"
                case "static":
                    element = "<span class=\"westron-chip\"\(variant)\(context)>\(slots)</span>"
                default:
                    let native = checked && state != "checked" ? " checked" : ""
                    element =
                        "<label class=\"westron-chip\"\(variant)\(context)\(stateAttributes(state, on: .forced))>"
                        + "<input type=\"checkbox\" class=\"westron-chip__input\"\(native)"
                        + "\(stateAttributes(state, on: .native))>\(slots)</label>"
                }
                guard narrow else { return element }
                return "<div style=\"display: flex; min-inline-size: 0; max-inline-size: "
                    + "calc(4 * var(--westron-space-800))\">\(element)</div>"
            }
            let row = "display: flex; align-items: center; gap: var(--westron-space-75)"
            switch supplement {
            case "lit":
                return chip("accent", checked: true)
            case let id? where id.hasPrefix("list-colors-"):
                // As `ChipColors` in lines: three lit chips, space75 apart.
                let start = ((Int(id.dropFirst("list-colors-".count)) ?? 1) - 1) * 3
                return "<div style=\"\(row)\">"
                    + categories[start..<start + 3].map { chip($0, checked: true, category: $0) }.joined() + "</div>"
            case let id? where id.hasPrefix("text-only-"):
                // As `ChipTextOnly`: the short name and the long one in a narrow place, space100 apart.
                return "<div style=\"display: flex; align-items: center; gap: var(--westron-space-100)\">"
                    + chip(chipSampleTag, glyph: nil) + chip(chipSampleLong, glyph: nil, narrow: true) + "</div>"
            case "long-label":
                return chip(chipSampleLong, narrow: true)
            default:
                return chip(chipSampleTag)
            }
        },
        previewRowHeight: 40)

    /// The two forms whose control takes a label that is only text, Apple's `ChipTextOnly.Control`.
    static let chipControls: [String] = ["selectable", "pressable"]
    /// The labels of Apple's `ChipSample`: a tag's name, and one longer than its chip.
    static let chipSampleTag = "Work"
    static let chipSampleLong = "A tag whose name runs much longer than its chip"

    // MARK: - TextField

    /// TextField's cell, as `TextFieldMatrixCell` on Apple: an empty field with its placeholder and a filled one, one
    /// over the other, across a column 14 em wide, with room around for the ring. One line is an `<input>`, "List
    /// name", "Untitled" and "Groceries"; several a `<textarea>`, "Notes", "Add a note" and two short lines. Its
    /// supplements are Apple's: the glyphs at the start, the end or both, a long text with glyphs left to right and
    /// right to left, a search field's prompt, a card's title and notes, a password field, and the field on the
    /// surface and sunken grounds.
    static let textField = WebMatrixCell(
        supplements: [
            textFieldGlyphs("glyph-leading", "a glyph at the start", "the magnifier at the start"),
            textFieldGlyphs("glyph-trailing", "a glyph at the end", "a number sign at the end, as for a tag's name"),
            textFieldGlyphs(
                "glyphs-both", "glyphs at the start and the end",
                "the magnifier at the start and a number sign at the end, as a search among tags"),
            Supplement(
                id: "glyphs-long-text", title: "glyphs with a long text", applies: { $0["size"] == "m" },
                note: "The text's length is not a contract option. A text longer than the field, with glyphs at both "
                    + "ends, stops at the gap before the glyph at the end on one line, and wraps before it on "
                    + "several, where the glyphs stay on the first line."),
            Supplement(
                id: "glyphs-right-to-left", title: "glyphs right to left", applies: { $0["size"] == "m" },
                note: "The layout direction is not a contract option. Right to left (dir=\"rtl\"), with a long Hebrew "
                    + "text, the glyph at the start (the magnifier) stands at the right and the one at the end (the "
                    + "number sign) at the left."),
            Supplement(
                id: "search-prompt", title: "a search field's prompt",
                applies: { $0["size"] == "m" && $0["lines"] == "single" },
                note: "A search field is no contract option: it is a field with the magnifier at its start, an "
                    + "<input type=\"search\"> named \"Search\", empty, its placeholder in text.placeholder."),
            Supplement(
                id: "card-notes", title: "a card's one-line title and its notes",
                applies: { $0["size"] == "m" && $0["lines"] == "multiple" },
                note: "The context of a field is not a contract option. As in the pilot's open task card, the title, "
                    + "a field of one line, is set in heading.small and the notes, a <textarea>, in "
                    + "subheadline.regular and text.secondary, on a raised surface: an inline field takes them; a "
                    + "framed field keeps its own."),
            Supplement(
                id: "secure-field", title: "a password field",
                applies: { $0["size"] == "m" && $0["lines"] == "single" },
                note: "An <input type=\"password\"> takes the same class and options as any other; the kind of field "
                    + "is not a contract option. Each cell holds an empty field and one with a password."),
            textFieldGround("surface"),
            textFieldGround("sunken"),
        ],
        html: { options, state, supplement in
            let multiple = options["lines"] == "multiple"
            let attributes = optionAttributes(options, ["variant", "size"], skip: ["size": "m"])
            /// A field across its column: the bare control, or a `<label>` around it with the glyphs; several lines
            /// a `<textarea>` of `lines` rows, for the engines that do not size it by its content.
            func field(
                _ text: String, name: String, placeholder: String, leading: String? = nil, trailing: String? = nil,
                type: String? = nil, lines: Int = 1, multiline: Bool = multiple
            ) -> String {
                let glyphs =
                    (leading.map { " data-leading-icon=\"\($0)\"" } ?? "")
                    + (trailing.map { " data-trailing-icon=\"\($0)\"" } ?? "")
                let wrapped = !glyphs.isEmpty
                let across = " style=\"inline-size: 100%\""
                let own =
                    (wrapped
                        ? " class=\"westron-text-field__input\"\(stateAttributes(state, on: .native))"
                        : " class=\"westron-text-field\"\(attributes)\(stateAttributes(state))\(across)")
                    + " aria-label=\"\(name)\" placeholder=\"\(placeholder)\""
                let control =
                    multiline
                    ? "<textarea\(own) rows=\"\(lines)\">\(text)</textarea>"
                    : "<input\(type.map { " type=\"\($0)\"" } ?? "")\(own)"
                        + (text.isEmpty ? "" : " value=\"\(text)\"") + ">"
                guard wrapped else { return control }
                return "<label class=\"westron-text-field\"\(attributes)\(glyphs)"
                    + "\(stateAttributes(state, on: .forced))\(across)>\(control)</label>"
            }
            func sample(_ leading: String? = nil, _ trailing: String? = nil, filled: Bool) -> String {
                multiple
                    ? field(
                        filled ? "Milk&#10;Apples" : "", name: "Notes", placeholder: "Add a note", leading: leading,
                        trailing: trailing, lines: filled ? 2 : 1)
                    : field(
                        filled ? "Groceries" : "", name: "List name", placeholder: "Untitled", leading: leading,
                        trailing: trailing)
            }
            // As `TextFieldMatrixCell`: apart by more than two rings reach outside their fields (an inline field's,
            // space.50 off it, stroke.thick wide), padded for one.
            let column =
                "display: grid; gap: var(--westron-space-200); inline-size: 14em; padding: var(--westron-space-100)"
            switch supplement {
            case "glyph-leading", "glyph-trailing", "glyphs-both":
                let leading = supplement == "glyph-trailing" ? nil : "magnifier"
                let trailing = supplement == "glyph-leading" ? nil : "hash"
                return "<div style=\"\(column)\">" + sample(leading, trailing, filled: false)
                    + sample(leading, trailing, filled: true) + "</div>"
            case "glyphs-long-text", "glyphs-right-to-left":
                let rightToLeft = supplement == "glyphs-right-to-left"
                return "<div\(rightToLeft ? " dir=\"rtl\" lang=\"he\"" : "") style=\"\(column)\">"
                    + field(
                        rightToLeft ? textFieldLongHebrew : textFieldLongEnglish,
                        name: multiple ? "Notes" : "List name",
                        placeholder: multiple ? "Add a note" : "Untitled", leading: "magnifier", trailing: "hash",
                        lines: 3) + "</div>"
            case "search-prompt":
                return "<div style=\"\(column)\">"
                    + field("", name: "Search", placeholder: "Search", leading: "magnifier", type: "search") + "</div>"
            case "card-notes":
                // As `TextFieldCardSample`: a title of one line and notes of two on a raised surface, in the card's
                // text roles and colors, which an inline field takes; apart, as the cell's, by more than two rings.
                return "<div style=\"padding: var(--westron-space-100)\"><div class=\"westron-surface\" "
                    + "data-variant=\"raised\" style=\"display: grid; gap: var(--westron-space-200); inline-size: "
                    + "14em; padding: var(--westron-space-150)\">"
                    + "<div class=\"westron-text\" data-role=\"heading.small\" style=\"color: "
                    + "var(--westron-color-text-primary)\">"
                    + field("Buy groceries", name: "Title", placeholder: "Untitled", multiline: false) + "</div>"
                    + "<div class=\"westron-text\" data-role=\"subheadline.regular\" style=\"color: "
                    + "var(--westron-color-text-secondary)\">"
                    + field("Milk, bread&#10;Apples", name: "Notes", placeholder: "Notes", lines: 2)
                    + "</div></div></div>"
            case "secure-field":
                return "<div style=\"\(column)\">"
                    + field("", name: "Password", placeholder: "Required", type: "password")
                    + field("correct horse", name: "Password", placeholder: "Required", type: "password") + "</div>"
            case "on-surface", "on-sunken":
                let ground = supplement == "on-surface" ? "surface" : "sunken"
                return "<div style=\"padding: var(--westron-space-150); background-color: "
                    + "var(--westron-color-background-\(ground))\"><div style=\"\(column)\">"
                    + sample(filled: false) + sample(filled: true) + "</div></div>"
            default:
                return "<div style=\"\(column)\">" + sample(filled: false) + sample(filled: true) + "</div>"
            }
        },
        previewRowHeight: 120)

    /// The long texts of Apple's `TextFieldLongTextSample`: longer than a cell's field on one line, and a few lines
    /// on several.
    static let textFieldLongEnglish = "Groceries: milk, bread, apples and eggs"
    static let textFieldLongHebrew = "מצרכים: חלב, לחם, תפוחים וביצים"

    /// A supplement that draws the generated cell again with glyphs, on every sheet.
    static func textFieldGlyphs(_ id: String, _ title: String, _ which: String) -> Supplement {
        Supplement(
            id: id, title: title, applies: { _ in true },
            note: "The contract's leadingIcon and trailingIcon are optional, and an optional option whose values are "
                + "icons is no axis of the generated matrix: these sheets draw the generated cells again with "
                + "\(which), data-leading-icon and data-trailing-icon on a <label> around the input. A glyph stands "
                + "at the field's padding and container.gap from the text, beside the first line, in text.secondary "
                + "in every state, at the text's size.")
    }

    /// A supplement that draws the field on a ground of the tokens.
    static func textFieldGround(_ name: String) -> Supplement {
        Supplement(
            id: "on-\(name)", title: "on the \(name) ground",
            applies: { $0["size"] == "m" && $0["lines"] == "single" },
            note: "The ground under a field is not a contract option. A framed field's muted fill stands about 1.16:1 "
                + "off the surface and 1.04:1 off the sunken ground in light, below 3:1, as the owner accepted "
                + "(decisions/0002); in high contrast its outline, border.strong, meets the target. The generated "
                + "sheets stand on the canvas ground.")
    }
}
