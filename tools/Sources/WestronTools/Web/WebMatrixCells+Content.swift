/// The web's matrix cells of the content components after Text and Icon: Surface, Rule and IconTile, each as its
/// Apple `<Component>MatrixCell` and the catalog's supplements draw it (`platforms/apple/Sources/WestronCatalog/`).
extension WebMatrixCell {
    /// Surface's cell, as `SurfaceSample` on Apple: a title and a line under it, padded with space.card, on the
    /// ground the contract gives the kind. A plain surface stands on the sheet's canvas, with room for its shadow; an
    /// outlined one on a fill, in a sunken well for raised and dragged, in a raised card for sunken, padded with
    /// space.150. The supplement `nesting`, Apple's `SurfaceNesting`, nests them as a board does.
    static let surface = WebMatrixCell(
        supplements: [
            Supplement(
                id: "nesting", title: "nested", applies: { $0["outlined"] == "true" },
                note: "Nesting is not a contract option: the product nests surfaces. Raised and dragged: two outlined "
                    + "cards in a sunken column, padded with space.card. Sunken: an outlined well in a raised card. "
                    + "Each nested shape sits further in than the outer corner's radius, so it keeps radius.card (the "
                    + "contract's description).")
        ],
        html: { options, _, supplement in
            let variant = options["variant"] ?? "raised"
            func content(_ title: String, _ detail: String) -> String {
                "<div style=\"display: grid; gap: var(--westron-space-25); padding: var(--westron-space-card)\">"
                    + words(title, role: "body.strong")
                    + words(detail, role: "footnote.regular", color: "text.secondary") + "</div>"
            }
            func surface(_ variant: String, outlined: Bool = false, style: String = "", _ inner: String) -> String {
                "<div class=\"westron-surface\" data-variant=\"\(variant)\"\(outlined ? " data-outlined" : "")"
                    + (style.isEmpty ? "" : " style=\"\(style)\"") + ">\(inner)</div>"
            }
            if supplement == "nesting" {
                let column =
                    "display: grid; gap: var(--westron-space-within-group); padding: var(--westron-space-card)"
                if variant == "sunken" {
                    return surface(
                        "raised", style: column,
                        words("Card", role: "body.strong")
                            + surface("sunken", outlined: true, content("Well", "in a card")))
                }
                return surface(
                    "sunken", style: column,
                    words("Column", role: "footnote.medium", color: "text.secondary")
                        + surface(variant, outlined: true, content("Task", "in a column"))
                        + surface(variant, outlined: true, content("Task", "in a column")))
            }
            let outlined = options["outlined"] == "true"
            let titles = ["raised": "Card", "dragged": "Lifted", "sunken": "Well"]
            let sample = surface(
                variant, outlined: outlined, content(titles[variant] ?? "", outlined ? "on a fill" : "on the canvas"))
            guard outlined else { return "<div style=\"padding: var(--westron-space-150)\">\(sample)</div>" }
            return surface(
                variant == "sunken" ? "raised" : "sunken", style: "padding: var(--westron-space-150)", sample)
        },
        previewRowHeight: 136)

    /// Rule's cell, as `RuleSample` on Apple: a horizontal rule between two lines of a column, across its width, a
    /// vertical one between two words of a row, as tall as the row; a separator between two groups, "Above" and
    /// "Below", an insertion rule between two items, "Inbox" and "Today". The column is 12 em wide, so it scales with
    /// the root font size as the words do. The supplement `labelled`, Apple's `RuleLabelled`, draws labels.
    static let rule = WebMatrixCell(
        supplements: [
            Supplement(
                id: "labelled", title: "labelled", applies: { $0["purpose"] == "separator" },
                note: "The label is a slot, not a contract option. Horizontal: a short label, a long one truncated at "
                    + "its end, and a rule with none, each above a row; a labelled rule is the product's heading, here "
                    + "an h3. Vertical: a vertical rule takes no label (the contract's constraint), so the cell says "
                    + "so."
            )
        ],
        html: { options, _, supplement in
            let axis = options["axis"] ?? "horizontal"
            let separator = (options["purpose"] ?? "separator") == "separator"
            let column = "display: grid; gap: var(--westron-space-100); inline-size: 12em"
            if supplement == "labelled" {
                guard axis == "horizontal" else {
                    return "<div style=\"inline-size: 12em\">"
                        + words(
                            "No label: a vertical rule takes none", role: "footnote.regular", color: "text.secondary")
                        + "</div>"
                }
                func labelled(_ label: String) -> String {
                    "<h3 class=\"westron-rule\"><span class=\"westron-rule__label\">\(label)</span></h3>"
                }
                return "<div style=\"\(column)\">" + labelled("WORK") + words("Reports", role: "body.regular")
                    + labelled(ruleLongName.uppercased()) + words("Garden", role: "body.regular")
                    + "<hr class=\"westron-rule\" aria-hidden=\"true\">" + words("Someday", role: "body.regular")
                    + "</div>"
            }
            let attributes = optionAttributes(
                options, ["axis", "purpose"], skip: ["axis": "horizontal", "purpose": "separator"])
            let line = "<hr class=\"westron-rule\"\(attributes) aria-hidden=\"true\">"
            if axis == "vertical" {
                return "<div style=\"display: flex; gap: var(--westron-space-100); inline-size: 12em\">"
                    + words(separator ? "Left" : "Inbox", role: "body.regular") + line
                    + words(separator ? "Right" : "Today", role: "body.regular") + "</div>"
            }
            return "<div style=\"\(column)\">" + words(separator ? "Above" : "Inbox", role: "body.regular") + line
                + words(separator ? "Below" : "Today", role: "body.regular") + "</div>"
        },
        slots: [
            "label": "a child `<span class=\"westron-rule__label\">` of the product's own heading element, `<h2>` to "
                + "`<h6>`, which carries the class in place of the `<hr>`: `<h3 class=\"westron-rule\"><span "
                + "class=\"westron-rule__label\">Work</span></h3>`"
        ],
        previewRowHeight: 96)

    /// The long label of `labelled`, Apple's `RuleLabelled.longName`: a name the person gave, longer than the column.
    static let ruleLongName = "Household errands, repairs and everything for the garden"

    /// IconTile's cell, as `IconTileMatrixCell` on Apple: the glyph at the scale, decorative and neutral, in the
    /// sheet's body.regular. Its supplements are Apple's `list-colors`, a tile neutral and then in the twelve list
    /// colors, and `beside-title`, beside a title in four roles; Apple's third, `empty-screen`, draws the tile in
    /// iOS's ContentUnavailableView, a system view the web has no counterpart of.
    static let iconTile = WebMatrixCell(
        supplements: [
            Supplement(
                id: "list-colors", title: "list colors and none", applies: { _ in true }, rows: ["folder"],
                note: "The color is not a contract option: the tile takes it from data-category on itself or an "
                    + "ancestor. Each cell: neutral, then the twelve list colors, in body.regular."),
            Supplement(
                id: "beside-title", title: "beside a title", applies: { _ in true }, rows: ["folder"],
                note: "The text role is not a contract option: the tile takes its size from the role of its context. "
                    + "Each cell, top down: " + iconTileSampleRoles.joined(separator: ", ")
                    + ", in teal, aligned on the title's first baseline."),
        ],
        html: { options, _, supplement in
            func tile(_ category: String? = nil) -> String {
                let attributes =
                    optionAttributes(options, ["glyph", "scale"], skip: ["scale": "medium"])
                    + (category.map { " data-category=\"\($0)\"" } ?? "")
                return "<span class=\"westron-icon-tile\"\(attributes) aria-hidden=\"true\"></span>"
            }
            switch supplement {
            case "list-colors":
                // As `IconTileColorLines`: lines of at most five, space50 apart.
                return "<span style=\"display: grid; grid-template-columns: repeat(5, max-content); gap: "
                    + "var(--westron-space-50)\">" + ([nil] + categories).map(tile).joined() + "</span>"
            case "beside-title":
                // As `IconTileBesideTitle`: the tile and "List" in the role, on the first baseline, space75 apart;
                // the title its own flex item, so that a test can find its line.
                let lines = iconTileSampleRoles.map { role in
                    "<p class=\"westron-text\" data-role=\"\(role)\" style=\"display: flex; align-items: baseline; "
                        + "gap: var(--westron-space-75); color: var(--westron-color-text-primary)\">"
                        + "\(tile())<span>List</span></p>"
                }
                return "<div data-category=\"teal\" style=\"display: grid; gap: var(--westron-space-50)\">"
                    + lines.joined() + "</div>"
            default:
                // The sheet's text is body.regular (catalog.css), whose line height the tile takes.
                return tile()
            }
        },
        slots: [
            "label": "`role=\"img\"` and `aria-label=\"…\"` on the tile in place of `aria-hidden=\"true\"`, when it "
                + "stands without its list's name"
        ])

    /// The roles `beside-title` sets a tile beside, Apple's `IconTileSampleColors.roles`.
    static let iconTileSampleRoles = ["subheadline.regular", "body.regular", "heading.medium", "heading.large"]
    /// The twelve list colors in token order, Apple's `Westron.Category.allCases`, as base.css names them.
    static let categories = [
        "blue", "sky", "teal", "emerald", "green", "olive", "amber", "orange", "red", "pink", "violet", "indigo",
    ]
}
