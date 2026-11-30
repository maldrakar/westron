import SwiftUI
import WestronUI

// Rule's catalog entry, from spec/components/rule/rule.spec.yaml: every axis and purpose of the real `Rule`, each
// between two groups or items as a product lays it out, then labelled rules. The axes and purposes come from the
// generated matrix, so the page follows the contract.

extension CatalogEntry {
    static let rule = CatalogEntry(id: "rule", title: "Rule", section: .components) {
        RulePage()
    }
}

/// A rule between two groups or items: a horizontal one between two lines of a column, spanning its width; a vertical
/// one between two words of a row, as tall as the row, which `fixedSize` makes as tall as its text, as a bar's divider
/// is. A separator stands between two groups; an insertion rule between two items, where a dragged one would land.
struct RuleSample: View {
    let axis: RuleAxis
    let purpose: RulePurpose

    var body: some View {
        let words = purpose == .separator ? ("Above", "Below", "Left", "Right") : ("Inbox", "Today", "Inbox", "Today")
        switch axis {
        case .horizontal:
            VStack(alignment: .leading, spacing: .space100) {
                group(words.0)
                Rule(axis: .horizontal, purpose: purpose)
                group(words.1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .vertical:
            HStack(spacing: .space100) {
                group(words.2)
                Rule(axis: .vertical, purpose: purpose)
                group(words.3)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func group(_ title: String) -> some View {
        Text(title)
            .textRole(.body.regular)
            .foregroundStyle(.text.primary)
    }
}

/// Labelled rules as an area's line stands in a list: a group's rows under it, a short name, a name the person gave
/// that is longer than the column and truncates, and a rule with no name.
struct RuleLabelled: View {
    static let longName = "Household errands, repairs and everything for the garden"

    var body: some View {
        VStack(alignment: .leading, spacing: .space100) {
            Rule("WORK")
            row("Reports")
            Rule(Self.longName.localizedUppercase)
            row("Garden")
            Rule()
            row("Someday")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ title: String) -> some View {
        Text(title)
            .textRole(.body.regular)
            .foregroundStyle(.text.primary)
    }
}

/// One cell of Rule's snapshot matrix (#24): an axis and a purpose, drawn as `RuleSample`.
struct RuleMatrixCell: View {
    let values: RuleMatrixValues

    init(_ values: RuleMatrixValues) {
        self.values = values
    }

    var body: some View {
        // Every option at once: an option added to the contract changes `fields` and fails the build here. The
        // contract has no states, so the state is always rest.
        let (axis, purpose, _) = values.fields
        RuleSample(axis: axis, purpose: purpose)
    }
}

extension ComponentMatrix.Supplement {
    /// A labelled rule: the label is a slot, not an option, so the generated matrix does not draw it.
    static let ruleLabelled = ComponentMatrix.Supplement(
        component: "rule", id: "labelled", title: "labelled",
        note: "The label is a slot, not a contract option. Horizontal: a short label, a long one truncated at its end, "
            + "and a rule with none, each above a row. Vertical: a vertical rule takes no label (the contract's "
            + "constraint), so the cell says so.",
        keeps: ["purpose": "separator"]
    ) {
        switch RuleMatrixValues($0).fields.axis {
        case .horizontal:
            RuleLabelled()
                .matrixCellTakesOfferedWidth()
        case .vertical:
            Text("No label: a vertical rule takes none")
                .textRole(.footnote.regular)
                .foregroundStyle(.text.secondary)
                .matrixCellTakesOfferedWidth()
        }
    }
}

/// Identifiers and words of the rule page's samples, which the catalog's UI tests (RuleAccessibilityTests) read.
enum RulePageID {
    /// The labels of the rules in each placement where a line hidden alone stayed an element on iOS (#205), short
    /// enough to fit on their line at accessibility5: the audit reports a longer one as clipped.
    static let lazy = "LAZY"
    static let combined = "COMBINED"
    static let outside = "OUTSIDE"
    static let list = "LIST"
    /// The words a combined group's unlabelled rule stands between.
    static let combinedWords = ("Reports", "Garden")
}

/// Every axis and purpose of the contract, then labelled rules, then rules in use between the rows of a card, then
/// rules in each placement where SwiftUI hands its elements to the system one by one: a lazy stack and a group that
/// combines its children in the scroll view, and under it, directly in the window and in a `List`. There, hidden alone,
/// a line stayed an element of type other with no name on iOS 26.3; RuleAccessibilityTests holds that none is (#205).
private struct RulePage: View {
    var body: some View {
        // Each part takes the window's width, whatever its content's (IconPage); the scroll view and the List share the
        // height the strip between them leaves.
        VStack(spacing: 0) {
            samples
                .frame(minWidth: 0, maxWidth: .infinity)
            outside
            list
        }
        .background(.background.canvas)
    }

    /// A labelled rule, a separator and an insertion rule, directly in the window.
    private var outside: some View {
        VStack(alignment: .leading, spacing: .space100) {
            Rule(RulePageID.outside)
            Rule()
            Rule(purpose: .insertion)
        }
        .padding(.horizontal, SampleMetrics.pagePadding)
        .padding(.vertical, .space100)
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    }

    /// The same in a plain `List`, on the canvas and without the List's own separators, which are lines of the
    /// system's: each rule in a cell with words, two texts to a cell. A cell of a rule alone is an element with no
    /// description, and a cell's only text takes the cell's frame, which holds the line, so the audit measures the
    /// line as that text's contrast (as on `choice-list-sheet`, CatalogAccessibilityAuditTests).
    private var list: some View {
        List {
            Group {
                cell {
                    Rule(RulePageID.list)
                    word("Reports")
                }
                cell {
                    word("Garden")
                    Rule()
                    word("Someday")
                }
                cell {
                    word("Inbox")
                    Rule(purpose: .insertion)
                    word("Today")
                }
            }
            .listRowBackground(Color.clear)
            #if !os(watchOS)
                .listRowSeparator(.hidden)
            #endif
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private func cell(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: .space100) {
            content()
        }
    }

    private func word(_ title: String) -> some View {
        Text(title)
            .textRole(.body.regular)
            .foregroundStyle(.text.primary)
    }

    private var samples: some View {
        TokenPage(
            title: "Rule",
            summary: "Rule(), Rule(axis: .vertical): border.default at stroke.thin across its axis, filling the length "
                + "its stack offers along it. Rule(purpose: .insertion): border.insertion at stroke.thick, round ends. "
                + "Rule(\"WORK\"): a label in heading.overline, a heading for assistive technology; a rule without one "
                + "is hidden."
        ) {
            VStack(alignment: .leading, spacing: .space.betweenGroups) {
                ForEach(ComponentMatrix.rule.combinations, id: \.self) { combination in
                    let (axis, purpose, _) = RuleMatrixValues(combination).fields
                    VStack(alignment: .leading, spacing: .space50) {
                        TokenName("\(axis.rawValue), \(purpose.rawValue)")
                        RuleSample(axis: axis, purpose: purpose)
                    }
                }
                VStack(alignment: .leading, spacing: .space50) {
                    TokenName("labelled")
                    RuleLabelled()
                }
                VStack(alignment: .leading, spacing: .space50) {
                    TokenName("in a card")
                    VStack(alignment: .leading, spacing: .space100) {
                        ForEach(["Inbox", "Today", "Garden"], id: \.self) { title in
                            if title != "Inbox" { Rule() }
                            Text(title)
                                .textRole(.body.regular)
                                .foregroundStyle(.text.primary)
                        }
                    }
                    .padding(.space.card)
                    .surface(.raised)
                }
                // Last, so that launched with `-WestronScrollAnchor 1` the lazy stack's rules are laid out.
                VStack(alignment: .leading, spacing: .space50) {
                    TokenName("in a lazy stack, and combined with the words around them")
                    LazyVStack(alignment: .leading, spacing: .space100) {
                        Rule(RulePageID.lazy)
                        Rule()
                        Rule(purpose: .insertion)
                    }
                    VStack(alignment: .leading, spacing: .space100) {
                        Rule(RulePageID.combined)
                        Text(RulePageID.combinedWords.0)
                        Rule()
                        Text(RulePageID.combinedWords.1)
                        Rule(purpose: .insertion)
                    }
                    .textRole(.body.regular)
                    .foregroundStyle(.text.primary)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
