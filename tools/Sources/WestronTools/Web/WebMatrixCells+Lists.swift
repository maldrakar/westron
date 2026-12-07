/// The web's matrix cells of the list components: ListRow and Disclosure, each as its Apple `<Component>MatrixCell`
/// and the catalog's supplements draw it (`platforms/apple/Sources/WestronCatalog/Components/ListRowPages.swift` and
/// `DisclosurePages.swift`). A row's states are its action's (pressable) or its own (static) attributes, hover, focus
/// and pressed forced on the row; a chevron's are its own. Ids, which a chevron's and a check's names need, are the
/// cell's own, from its options, state and supplement; the catalog prefixes them with the theme of each section.
extension WebMatrixCell {
    // MARK: - ListRow

    /// The states a row or a chevron forces through `data-westron-state` in a still frame.
    static let listForcedStates: Set<String> = ["hover", "focus", "pressed"]

    /// One ListRow's markup. `state` is the cell's: hover, focus and pressed are forced on the row; selected is
    /// aria-current, chosen role="radio" with aria-checked="true" and disabled the native disabled, all three on the
    /// action of a pressable row, and aria-current, data-chosen and aria-disabled="true" on a static row;
    /// dropTarget is data-drop-target on the row. `chevron` is a Disclosure's chevron, the row's last child.
    static func listRow(
        _ title: String, subtitle: String? = nil, leading: String? = nil, trailing: String? = nil, level: Int = 1,
        guides: Bool = true, pressable: Bool = true, state: String? = nil, selected: Bool = false,
        disabled: Bool = false, dropTarget: Bool = false, titleRole: String? = nil, oneLine: Bool = false,
        titleID: String? = nil, chevron: String? = nil, mark: (edge: String, level: Int)? = nil,
        element: String = "div"
    ) -> String {
        let selected = selected || state == "selected"
        let chosen = state == "chosen"
        let disabled = disabled || state == "disabled"
        let dropTarget = dropTarget || state == "dropTarget"
        var row = " class=\"westron-list-row\""
        if level != 0 { row += " data-level=\"\(level)\"" }
        if !guides { row += " data-guides=\"false\"" }
        if pressable, let state, listForcedStates.contains(state) { row += " data-westron-state=\"\(state)\"" }
        if dropTarget { row += " data-drop-target" }
        if let mark {
            row += " data-list-row-insertion=\"\(mark.edge)\""
            if mark.level != 0 { row += " data-list-row-insertion-level=\"\(mark.level)\"" }
        }
        var action = ""
        if pressable {
            if selected { action += " aria-current=\"true\"" }
            if chosen { action += " role=\"radio\" aria-checked=\"true\"" }
            if disabled { action += " disabled" }
        } else {
            if selected { row += " aria-current=\"true\"" }
            if chosen { row += " data-chosen" }
            if disabled { row += " aria-disabled=\"true\"" }
        }
        var titleAttributes = titleRole.map { " westron-text\" data-role=\"\($0)" } ?? ""
        titleAttributes = " class=\"westron-list-row__title\(titleAttributes)\""
        if let titleID { titleAttributes += " id=\"\(titleID)\"" }
        if oneLine { titleAttributes += " style=\"overflow: hidden; white-space: nowrap; text-overflow: ellipsis\"" }
        let words =
            "<span\(titleAttributes)>\(title)</span>"
            + (subtitle.map { "<span class=\"westron-list-row__subtitle\">\($0)</span>" } ?? "")
            + (trailing.map { "<span class=\"westron-list-row__trailing\">\($0)</span>" } ?? "")
        let start = leading.map { "<span class=\"westron-list-row__leading\">\($0)</span>" } ?? ""
        let body =
            pressable ? "<button type=\"button\" class=\"westron-list-row__action\"\(action)>\(words)</button>" : words
        let row_ = "<\(element)\(row)>\(start)\(body)\(chevron ?? "")</\(element)>"
        return row_
    }

    /// A decorative Icon, as a slot holds it.
    static func listIcon(_ glyph: String) -> String {
        "<span class=\"westron-icon\" data-glyph=\"\(glyph)\" aria-hidden=\"true\"></span>"
    }

    /// A decorative IconTile, in a list's color or neutral.
    static func listTile(_ glyph: String, category: String? = nil) -> String {
        "<span class=\"westron-icon-tile\" data-glyph=\"\(glyph)\""
            + (category.map { " data-category=\"\($0)\"" } ?? "")
            + " aria-hidden=\"true\"></span>"
    }

    /// A count in the trailing slot, as `ListRowSample`'s: subheadline.regular in text.secondary.
    static func listCount(_ count: String) -> String {
        "<span class=\"westron-text\" data-role=\"subheadline.regular\" style=\"color: "
            + "var(--westron-color-text-secondary)\">\(count)</span>"
    }

    /// A static Chip with a glyph, as a trailing slot holds one.
    static func listChip(_ label: String, glyph: String) -> String {
        "<span class=\"westron-chip\" data-variant=\"chip\"><span class=\"westron-chip__icon\">\(listIcon(glyph))"
            + "</span><span class=\"westron-chip__label\">\(label)</span></span>"
    }

    /// A Disclosure's chevron: `state` forces hover, focus or pressed, or disables it.
    static func listChevron(expanded: Bool, controls: String, labelledBy: String, state: String? = nil) -> String {
        var attributes =
            " aria-expanded=\"\(expanded)\" aria-controls=\"\(controls)\" aria-labelledby=\"\(labelledBy)\""
            + " data-westron-toggle"
        if let state, listForcedStates.contains(state) { attributes += " data-westron-state=\"\(state)\"" }
        if state == "disabled" { attributes += " disabled" }
        return "<button type=\"button\" class=\"westron-disclosure__chevron\"\(attributes)></button>"
    }

    /// A list of rows, as a product's tree or list is: no marker, no indent of its own, across `width`.
    static func listOf(_ items: String, width: String? = "18em", attributes: String = "") -> String {
        "<ul role=\"list\"\(attributes) style=\"margin: 0; padding: 0"
            + (width.map { "; inline-size: \($0)" } ?? "") + "\">\(items)</ul>"
    }

    /// A column `width` wide, as a sheet's cell gives a row the width Apple's offers it.
    static func listColumn(_ content: String, width: String = "18em", attributes: String = "") -> String {
        "<div\(attributes) style=\"inline-size: \(width)\">\(content)</div>"
    }

    /// The id prefix of a cell: its options, state and supplement, unique on a page and in a preview.
    static func listCellID(_ prefix: String, _ options: [String: String], _ state: String?, _ supplement: String?)
        -> String
    {
        ([prefix] + options.keys.sorted().map { "\($0)-\(options[$0] ?? "")" } + [
            state ?? "rest", supplement ?? "cell",
        ])
        .map { WebIcons.kebab($0) }.joined(separator: "-")
    }

    /// The sample of `ListRowSampleRow` on Apple: "Inbox", "Due today", the tray, a count of 12, at level 1.
    static func listRowSample(
        level: Int = 1, guides: Bool, pressable: Bool = true, state: String?, subtitle: String? = "Due today",
        selected: Bool = false, titleID: String? = nil, chevron: String? = nil, element: String = "div"
    ) -> String {
        listRow(
            "Inbox", subtitle: subtitle, leading: listIcon("tray"), trailing: listCount("12"), level: level,
            guides: guides, pressable: pressable, state: state, selected: selected, titleID: titleID,
            chevron: chevron, element: element)
    }

    /// A branch around a row whose chevron folds `children`: the group an `<li>` of a tree, the row its label.
    static func listBranch(
        id: String, expanded: Bool, chevronState: String? = nil, element: String = "li",
        row: (_ chevron: String, _ titleID: String) -> String, children: String
    ) -> String {
        let chevron = listChevron(
            expanded: expanded, controls: "\(id)-content", labelledBy: "\(id)-title", state: chevronState)
        return "<\(element) class=\"westron-disclosure\" data-variant=\"chevron\">" + row(chevron, "\(id)-title")
            + "<ul class=\"westron-disclosure__content\" role=\"list\" id=\"\(id)-content\""
            + (expanded ? "" : " hidden") + ">\(children)</ul></\(element)>"
    }

    /// ListRow's cell, as `ListRowMatrixCell` on Apple: the sample row at level 1, 18 em wide. Its supplements are
    /// Apple's but accessibility5, which a root font size draws on the web (the sheets' root-32px pictures).
    static let listRow = WebMatrixCell(
        supplements: [
            Supplement(
                id: "selected", title: "selected, in each state", applies: { $0["form"] == "pressable" },
                note: "The row is selected, and in the row's state too: pressed draws pressed over selected, disabled "
                    + "dims the selected highlight, a drop target draws its ring. A selected row draws a border.focus "
                    + "bar at stroke.thick at its highlight's leading edge; the second row's title sets its own role, "
                    + "callout.regular, so only the bar and the tint show the selection. chosen changes nothing: a "
                    + "row both selected and chosen is drawn selected."),
            Supplement(
                id: "tree", title: "a tree of levels 0 to 3", applies: { $0["form"] == "pressable" },
                note: "Five rows at levels 0, 1, 2, 3 and 0, the second selected, each in the row's state: each "
                    + "indented by container.indent per level, one guide per ancestor level under that level's leading "
                    + "slot, joining into lines."),
            Supplement(
                id: "slots", title: "the slots", applies: { $0["form"] == "pressable" },
                note: "Title alone; leading and title; title and second line; all four, and the Disclosure chevron "
                    + "after the trailing slot, the row a collapsed branch."),
            Supplement(
                id: "task", title: "a task's row", applies: { $0["form"] == "static" },
                note: "Static: a Checkbox with no drawn label at the start, named by the title (aria-labelledby), its "
                    + "hit area standing in the row's padding, a title that wraps, and the meta line under it; in a "
                    + "disabled row the check is disabled too, by the product, and dimmed once, with the row."),
            Supplement(
                id: "long-title", title: "a long title at level 4", applies: { $0["form"] == "pressable" },
                note: "The product sets one line on the title (overflow, white-space and text-overflow); the row is "
                    + "given less width than the title needs at level 4: the indent and the slots keep their size, "
                    + "the title is cut at its end with an ellipsis, its whole text the action's name."),
            Supplement(
                id: "drag", title: "the insertion mark and a drop target", applies: { $0["form"] == "pressable" },
                note: "Four rows: the insertion mark over the first row's top edge at level 0, over the second's "
                    + "bottom edge at level 2, drawn above the third row's selected highlight, and the fourth a drop "
                    + "target. The mark is no state: data-list-row-insertion and data-list-row-insertion-level."),
            Supplement(
                id: "right-to-left", title: "right to left", applies: { $0["form"] == "pressable" },
                note: "The row mirrors (dir=\"rtl\"): the leading slot and the indent from the right, the guides "
                    + "under it, the trailing slot and the chevron at the left, pointing left while collapsed."),
            Supplement(
                id: "composition", title: "the lists screen's rows, composed",
                applies: { $0["form"] == "pressable" },
                note: "Every row's end in one column: the leaves lined up with the branches by "
                    + "data-disclosure-aligns-leaves on the tree. IconTiles at the start; Inbox ends with a count, "
                    + "Groceries with a static Chip, both as high as a title alone. Then a branch, Work, expanded, over "
                    + "a leaf and a collapsed branch, Archive, disabled alone: its words and slots dimmed once, its "
                    + "chevron whole, since it still folds."),
        ],
        html: { options, state, supplement in
            let pressable = options["form"] != "static"
            let guides = options["guides"] != "false"
            let id = listCellID("list-row", options, state, supplement)
            switch supplement {
            case "selected":
                return listColumn(
                    listRowSample(guides: guides, state: state, selected: true)
                        + listRow(
                            "Own role", leading: listIcon("folder"), guides: guides, state: state, selected: true,
                            titleRole: "callout.regular"))
            case "tree":
                let rows = [("Work", 0), ("Projects", 1), ("Garden", 2), ("Seeds", 3), ("Home", 0)]
                return listOf(
                    rows.enumerated().map { index, row in
                        listRow(
                            row.0, leading: listIcon(row.1 == 0 ? "briefcase" : "folder"), level: row.1,
                            guides: guides, state: state, selected: index == 1, element: "li")
                    }.joined())
            case "slots":
                let branch = listBranch(
                    id: "\(id)-branch", expanded: false, element: "div",
                    row: { chevron, titleID in
                        listRowSample(guides: guides, state: state, titleID: titleID, chevron: chevron)
                    },
                    children: listRow("Child", level: 2, guides: guides, element: "li"))
                return listColumn(
                    listRow("Title", guides: guides, state: state)
                        + listRow("Leading", leading: listIcon("tray"), guides: guides, state: state)
                        + listRow("Second line", subtitle: "Under the title", guides: guides, state: state)
                        + branch)
            case "task":
                // The row's disabled does not reach the control at its start: the product disables it too.
                let check =
                    "<input type=\"checkbox\" class=\"westron-checkbox\" data-variant=\"check\" "
                    + "aria-labelledby=\"\(id)-title\"" + (state == "disabled" ? " disabled" : "") + ">"
                return listColumn(
                    listRow(
                        "Call the plumber about the kitchen tap that drips at night", subtitle: "Tomorrow · Home",
                        leading: check, guides: guides, pressable: false, state: state, titleID: "\(id)-title"))
            case "long-title":
                return listColumn(
                    listRow(
                        "A list whose name runs much longer than the room its row leaves", leading: listIcon("folder"),
                        trailing: listCount("12"), level: 4, guides: guides, state: state, oneLine: true),
                    width: "16em")
            case "drag":
                return listOf(
                    listRow(
                        "Inbox", leading: listIcon("tray"), level: 0, guides: guides, state: state,
                        mark: ("top", 0), element: "li")
                        + listRow(
                            "Garden", leading: listIcon("folder"), guides: guides, state: state,
                            mark: ("bottom", 2), element: "li")
                        + listRow(
                            "Seeds", leading: listIcon("folder"), guides: guides, state: state, selected: true,
                            element: "li")
                        + listRow(
                            "Errands", leading: listIcon("bag"), guides: guides, state: state, dropTarget: true,
                            element: "li"))
            case "right-to-left":
                let branch = listBranch(
                    id: "\(id)-branch", expanded: false, element: "div",
                    row: { chevron, titleID in
                        listRowSample(level: 2, guides: guides, state: state, titleID: titleID, chevron: chevron)
                    },
                    children: listRow("Child", level: 3, guides: guides, element: "li"))
                return listColumn(
                    listRowSample(guides: guides, state: state) + branch, attributes: " dir=\"rtl\"")
            case "composition":
                let leaves =
                    listRow(
                        "Inbox", leading: listTile("tray"), trailing: listCount("12"), level: 0, guides: guides,
                        state: state, element: "li")
                    + listRow(
                        "Groceries", leading: listTile("bag", category: "green"),
                        trailing: listChip("Shared", glyph: "hash"), level: 0, guides: guides, state: state,
                        element: "li")
                let archive = listBranch(
                    id: "\(id)-archive", expanded: false,
                    row: { chevron, titleID in
                        listRow(
                            "Archive", leading: listTile("logbook"), trailing: listChip("Old", glyph: "hash"),
                            guides: guides, state: state, disabled: true, titleID: titleID, chevron: chevron)
                    },
                    children: listRow("2025", level: 2, guides: guides, element: "li"))
                let work = listBranch(
                    id: "\(id)-work", expanded: true,
                    row: { chevron, titleID in
                        listRow(
                            "Work", leading: listTile("briefcase", category: "blue"), trailing: listCount("9"),
                            level: 0, guides: guides, state: state, titleID: titleID, chevron: chevron)
                    },
                    children: listRow(
                        "Errands", leading: listTile("bag", category: "green"),
                        trailing: listChip("Today", glyph: "sun"), guides: guides, state: state, element: "li")
                        + archive)
                return listOf(leaves + work, attributes: " data-disclosure-aligns-leaves")
            default:
                let sample = listRowSample(guides: guides, pressable: pressable, state: state)
                // A chosen row is one of a single choice's rows, which a radio group holds.
                let row =
                    pressable && state == "chosen"
                    ? "<div role=\"radiogroup\" aria-label=\"Lists\">\(sample)</div>" : sample
                return listColumn(row)
            }
        },
        previewRowHeight: 64)

    // MARK: - Disclosure

    /// A Disclosure group of `label` and `content`, its chevron after the label: ids from `id`.
    static func disclosureGroup(
        id: String, label: String, content: String, expanded: Bool, state: String?, width: String? = nil
    ) -> String {
        let chevron = listChevron(
            expanded: expanded, controls: "\(id)-content", labelledBy: "\(id)-label", state: state)
        return "<div class=\"westron-disclosure\" data-variant=\"chevron\""
            + (width.map { " style=\"inline-size: \($0)\"" } ?? "") + ">"
            + "<div class=\"westron-disclosure__label\">\(label.replacingOccurrences(of: "{id}", with: "\(id)-label"))"
            + "</div>\(chevron)<div class=\"westron-disclosure__content\" id=\"\(id)-content\""
            + (expanded ? "" : " hidden") + ">\(content)</div></div>"
    }

    /// The sample of `DisclosureSample` on Apple: "Groceries" in body.strong over two lines of the list in
    /// body.regular and text.secondary, space.50 apart.
    static func disclosureSample(id: String, expanded: Bool, state: String?) -> String {
        disclosureGroup(
            id: id,
            label: "<p class=\"westron-text\" data-role=\"body.strong\" id=\"{id}\">Groceries</p>",
            content: "<div style=\"display: grid; gap: var(--westron-space-50)\">"
                + words("Milk, eggs, bread", role: "body.regular", color: "text.secondary")
                + words("Apples and pears", role: "body.regular", color: "text.secondary") + "</div>",
            expanded: expanded, state: state, width: "14em")
    }

    /// Disclosure's cell, as `DisclosureMatrixCell` on Apple: the sample, collapsed but in expanded. Its
    /// supplements are Apple's but accessibility5, which a root font size draws on the web.
    static let disclosure = WebMatrixCell(
        supplements: [
            Supplement(
                id: "expanded", title: "expanded, in each state", applies: { _ in true },
                note: "The group is expanded, and in the row's state too: the chevron points down, its content shown "
                    + "under the header."),
            Supplement(
                id: "right-to-left", title: "right to left", applies: { _ in true },
                note: "Right to left (dir=\"rtl\"), collapsed and expanded: the chevron at the header's left end, "
                    + "pointing left while collapsed and down while expanded; in the row expanded, both expanded."),
            Supplement(
                id: "tree", title: "a tree of branches", applies: { _ in true },
                note: "A tree of ListRow labels in nested lists: Work holds Projects and Errands, Projects holds "
                    + "Garden and Seeds, then Home; each chevron in the row's state, the branches expanded, the "
                    + "leaves lined up with the branches by data-disclosure-aligns-leaves on the tree."),
            Supplement(
                id: "block-header", title: "a block header", applies: { _ in true },
                note: "The label is a button of the product's, \"Today\" in heading.small over its date in "
                    + "footnote.regular and text.secondary, on a group in heading.small, which sizes the chevron; the "
                    + "content two static task rows, expanded, the chevron in the row's state."),
        ],
        html: { options, state, supplement in
            let id = listCellID("disclosure", options, state, supplement)
            let expanded = state == "expanded" || supplement == "expanded"
            let chevronState = state == "expanded" ? nil : state
            switch supplement {
            case "right-to-left":
                return "<div dir=\"rtl\" style=\"display: grid; gap: var(--westron-space-200)\">"
                    + disclosureSample(id: "\(id)-collapsed", expanded: expanded, state: chevronState)
                    + disclosureSample(id: "\(id)-expanded", expanded: true, state: chevronState) + "</div>"
            case "tree":
                func leaf(_ title: String, _ glyph: String, _ count: String, level: Int) -> String {
                    listRow(
                        title, leading: listIcon(glyph), trailing: listCount(count), level: level, element: "li")
                }
                func branch(
                    _ key: String, _ title: String, _ glyph: String, _ count: String, level: Int, children: String
                ) -> String {
                    listBranch(
                        id: "\(id)-\(key)", expanded: true, chevronState: chevronState,
                        row: { chevron, titleID in
                            listRow(
                                title, leading: listIcon(glyph), trailing: listCount(count), level: level,
                                titleID: titleID, chevron: chevron)
                        }, children: children)
                }
                let projects = branch(
                    "projects", "Projects", "folder", "5", level: 1,
                    children: leaf("Garden", "note", "3", level: 2) + leaf("Seeds", "note", "2", level: 2))
                let work = branch(
                    "work", "Work", "briefcase", "9", level: 0,
                    children: projects + leaf("Errands", "bag", "4", level: 1))
                return listOf(work + leaf("Home", "tray", "12", level: 0), attributes: " data-disclosure-aligns-leaves")
            case "block-header":
                let tasks = ["Call the plumber", "Pay the rent"].enumerated().map { index, title in
                    listRow(
                        title,
                        leading: "<input type=\"checkbox\" class=\"westron-checkbox\" data-variant=\"check\" "
                            + "aria-labelledby=\"\(id)-task-\(index)\">",
                        level: 0, pressable: false, titleID: "\(id)-task-\(index)", element: "li")
                }.joined()
                let button =
                    "<button type=\"button\" style=\"display: grid; justify-items: start; margin: 0; border: 0; "
                    + "padding: 0; color: inherit; background: none; font: inherit; text-align: start\">"
                    + "<span id=\"{id}\">Today</span>"
                    + "<span class=\"westron-text\" data-role=\"footnote.regular\" style=\"color: "
                    + "var(--westron-color-text-secondary)\">Sat 22 Nov</span></button>"
                return "<div class=\"westron-text\" data-role=\"heading.small\" style=\"inline-size: 18em\">"
                    + disclosureGroup(
                        id: id, label: button, content: listOf(tasks, width: nil), expanded: true,
                        state: chevronState) + "</div>"
            default:
                return disclosureSample(id: id, expanded: expanded, state: chevronState)
            }
        },
        previewRowHeight: 48)
}
