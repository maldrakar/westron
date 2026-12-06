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
    }

    let supplements: [Supplement]
    /// The markup of a cell: the options by name, the state (nil at rest) and the supplement (nil on the contract's
    /// sheets).
    let html: @Sendable (_ options: [String: String], _ state: String?, _ supplement: String?) -> String

    /// The cells by component id.
    static let all: [String: WebMatrixCell] = ["button": button]

    /// The states a native element shows by its own attributes, and the rest forced through `data-westron-state`
    /// (decisions/0020, point 2.2): the attributes a cell's element takes for `state`.
    static func stateAttributes(_ state: String?) -> String {
        switch state {
        case nil: ""
        case "disabled": " disabled"
        case "loading": " aria-busy=\"true\""
        case let state?: " data-westron-state=\"\(WebIcons.kebab(state))\""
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
