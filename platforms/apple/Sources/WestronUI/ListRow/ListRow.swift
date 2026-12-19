// Hand-written. westron's ListRow (spec/components/list-row/list-row.spec.yaml), an own view (decisions/0003, point 2):
// SwiftUI has no row outside a List. Its initializers follow the contract through spec/conventions.md, "Own
// components", and the API parity lint holds them to it; the enums, the states and the forms are generated
// (Generated/ListRow+Contract.swift).
//
// The pressable row is a system Button whose label is the whole drawn row, so the pointer, the keyboard, the press and
// .disabled(_:) are the system's, and a press anywhere on the row's frame is the row's action. The controls of its
// slots, a Checkbox at the start, are nested in that label and take their own press: the inner control's gesture wins
// (decisions/0001, "Revision of Q1 at implementation"). To assistive technology the Button would merge those controls
// into its own element, so the row is given there by `accessibilityRepresentation`: the same layout, the leading slot's
// elements as they are, the words, the title, the second line and the trailing slot, combined into one element with the
// button trait, and the Disclosure chevron's cell as its own element (decisions/0001, "Measured").

import SwiftUI

/// The core row of a list or a tree: a title, a second line under it, a leading slot and a trailing slot, at a
/// nesting level with guide lines, on a highlight that shows hover, pressed, selected and a drop onto it
/// (decisions/0014).
///
///     ListRow(level: 1, action: { open(list) }) {
///         Text(list.title)
///     } leading: {
///         Icon(.tray)
///     } trailing: {
///         Text(list.count)
///     }
///     .selected(list == chosen)
///
/// A row without an action, such as a subtask's, whose check is its only control:
///
///     ListRow(level: 2) {
///         Text(subtask.title)
///     } leading: {
///         Toggle(isOn: $subtask.isDone, accessibilityLabel: subtask.title).toggleStyle(.check)
///     }
///
/// The title is the content every row has; every other slot is optional. The title and the second line hold text and
/// decorative content, never a control: a row being renamed is replaced by the product's field for that time. A control
/// belongs at the start; the trailing slot holds words and glyphs, which join the row's spoken name. `.selected(_:)`,
/// `.chosen(_:)` and `.dropTarget(_:)` set the states the system lacks: selected is the open row, drawn with its look;
/// chosen the row that holds the current value of a choice, drawn as at rest, marked by the product's decorative check
/// and announced as selected. `.insertionMark(_:level:)` marks where a dragged row would land, and `.disabled(_:)` dims
/// the row. A title on one line (`lineLimit(1)`) belongs below the accessibility text sizes only, so that at those
/// sizes it wraps. In a `List`, give the row `.listRowInsets(EdgeInsets())`, `.listRowBackground(Color.clear)` and
/// `.listRowSeparator(.hidden)`, and bind no `List` selection: the row draws its own.
public struct ListRow: View {
    let level: Int
    let guides: Bool
    let action: (() -> Void)?
    let parts: ListRowParts

    /// A row with an action: a button to assistive technology, named by its words (the form `pressable`).
    ///
    /// - Parameters:
    ///   - level: The nesting level, 0 at the top of a tree; the row is indented by `container.indent` per level.
    ///   - guides: Whether a row at level 1 or deeper draws one guide per level above it; by default `true`.
    ///   - action: What a press on the row does: anywhere on its frame but on the control at its start.
    ///   - title: The row's first line, in `body.regular`, `body.strong` while selected, unless it sets its own role;
    ///     text and decorative content, no control.
    ///   - subtitle: The second line, in `footnote.regular` and `text.secondary`; text and decorative content, no
    ///     control.
    ///   - leading: An IconTile, an Icon or a Checkbox at the start, on the title's first line, in `body.regular`.
    ///   - trailing: Words and glyphs at the end, such as a count, in `body.regular` unless they set their own role;
    ///     under the text at the accessibility sizes.
    public init<Title: View, Subtitle: View, Leading: View, Trailing: View>(
        level: Int = 0, guides: Bool = true, action: @escaping () -> Void, @ViewBuilder title: () -> Title,
        @ViewBuilder subtitle: () -> Subtitle = { EmptyView() }, @ViewBuilder leading: () -> Leading = { EmptyView() },
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.level = max(0, level)
        self.guides = guides
        self.action = action
        parts = ListRowParts(title: title(), subtitle: subtitle(), leading: leading(), trailing: trailing())
    }

    /// A row without an action (the form `static`): it adds no role, and its words are read as text, in one element.
    /// The parameters are those of the row with an action.
    public init<Title: View, Subtitle: View, Leading: View, Trailing: View>(
        level: Int = 0, guides: Bool = true, @ViewBuilder title: () -> Title,
        @ViewBuilder subtitle: () -> Subtitle = { EmptyView() }, @ViewBuilder leading: () -> Leading = { EmptyView() },
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.level = max(0, level)
        self.guides = guides
        action = nil
        parts = ListRowParts(title: title(), subtitle: subtitle(), leading: leading(), trailing: trailing())
    }

    /// The form the initializer chose.
    var form: ListRowForm { action == nil ? .static : .pressable }

    public var body: some View {
        ListRowBody(level: level, guides: guides, action: action, parts: parts)
    }
}

/// The slots of a row, each nil where the product left it out.
struct ListRowParts {
    let title: AnyView
    let subtitle: AnyView?
    let leading: AnyView?
    let trailing: AnyView?

    init<Title: View, Subtitle: View, Leading: View, Trailing: View>(
        title: Title, subtitle: Subtitle, leading: Leading, trailing: Trailing
    ) {
        self.title = AnyView(title)
        self.subtitle = Subtitle.self == EmptyView.self ? nil : AnyView(subtitle)
        self.leading = Leading.self == EmptyView.self ? nil : AnyView(leading)
        self.trailing = Trailing.self == EmptyView.self ? nil : AnyView(trailing)
    }
}

// MARK: - The Disclosure chevron's cell

extension EnvironmentValues {
    /// The Disclosure chevron's cell, which westron's chevron style on a `DisclosureGroup` (#120) hands the row that is
    /// its label: the row draws it as the last item at its end, inside its highlight, and clears it for its own slots,
    /// so that a row inside a slot draws none. Package-internal: no product sets it (decisions/0001, "The Disclosure
    /// chevron's place").
    @Entry var listRowDisclosureCell: AnyView? = nil

    /// A leaf's empty chevron cell, which Disclosure's `.disclosureAlignsLeaves()` sets on a tree (#120, the contract's
    /// `context`): a row with no `listRowDisclosureCell` draws it in the same place, so that its trailing slot stands in
    /// its branches' column. The row clears it for its own slots. Package-internal: the product sets it only through
    /// Disclosure's modifier.
    @Entry var listRowLeafCell: AnyView? = nil

    /// What names the Disclosure chevron's cell for assistive technology when a row draws it: the row's title, which the
    /// row sets around the cell. Package-internal.
    @Entry var listRowDisclosureCellName: AnyView? = nil

    /// Told when the pressable row's system Button begins and ends a press: the catalog counts the presses, so that a
    /// UI test can see whether a press on a control in a slot also presses the row. Package-internal.
    @Entry var listRowPressObserver: (@MainActor @Sendable (Bool) -> Void)? = nil

    /// Whether a disabled ListRow around this view already draws it at `opacity.disabled`: a disabled row dims what it
    /// holds once, so a control in its slots, a Checkbox at its start, draws no opacity of its own for disabled while
    /// this is true, and a row inside it none either (the contract's disabled). The Disclosure chevron's cell is not
    /// dimmed by the row (`listRowOpacity`) and dims itself as its group's state says. Package-internal: only the row
    /// sets it.
    @Entry var listRowDimsContent: Bool = false

    /// The opacity the row's layout draws its parts at, the slots, the words and the guides, but not the Disclosure
    /// chevron's cell: `opacity.disabled` in a disabled row, else 1. Package-internal: only the row sets it.
    @Entry var listRowOpacity: Double = 1
}

// MARK: - The row

/// The row in its form: a system Button around the drawn row, or the drawn row alone; the states the system and the
/// environment report; and the representation assistive technology reads.
private struct ListRowBody: View {
    let level: Int
    let guides: Bool
    let action: (() -> Void)?
    let parts: ListRowParts

    @Environment(\.listRowDisclosureCell) private var disclosureCell
    @Environment(\.listRowLeafCell) private var leafCell
    @Environment(\.listRowAnimatesFromField) private var animatesFromField
    @Environment(\.listRowNavigation) private var navigation
    @Environment(\.listRowPerfProbe) private var perfProbe
    @Environment(\.isSelected) private var isSelected
    @Environment(\.isChosen) private var isChosen
    @Environment(\.isEnabled) private var isEnabled
    @State private var sharedPinMetrics = ListRowSharedPinMetrics()

    var body: some View {
        let _ = perfProbe?.recordBodyEvaluation()
        // A branch's chevron; otherwise, in a tree whose leaves line up, a leaf's empty cell.
        let cell = disclosureCell ?? leafCell
        let content = ListRowContent(
            level: level, guides: guides, parts: parts, cell: cell, animatesFromField: animatesFromField,
            sharedPinMetrics: sharedPinMetrics)
        // Announced as selected while selected or chosen, once when both; only selected is drawn (the highlight reads
        // `isSelected` alone), so chosen draws the row as at rest (decisions/0002).
        let announcedSelected = isSelected || isChosen
        // The representation lays the title out in the role the drawn row draws it in, strong while selected (and
        // medium at rest under `.listRowNavigation()`), so that each element's frame is where its words are drawn.
        let titleFont = ListRowTokens(
            form: action == nil ? .static : .pressable, states: isSelected ? [.selected] : [], navigation: navigation
        ).titleFont
        Group {
            if let action {
                Button(action: action) {
                    content
                }
                .buttonStyle(ListRowPressStyle())
                .accessibilityRepresentation {
                    ListRowContent(
                        level: level, guides: false, parts: parts, cell: cell,
                        words: .button(action: isEnabled ? action : nil, selected: announcedSelected),
                        sharedPinMetrics: sharedPinMetrics
                    )
                    .environment(\.listRowTitleFont, titleFont)
                }
            } else {
                content
                    .modifier(ListRowHighlight(form: .static, isPressed: false, isHovered: false, isFocused: false))
                    .accessibilityRepresentation {
                        ListRowContent(
                            level: level, guides: false, parts: parts, cell: cell,
                            words: .text(selected: announcedSelected), sharedPinMetrics: sharedPinMetrics
                        )
                        .environment(\.listRowTitleFont, titleFont)
                    }
            }
        }
        // The row takes every line its words need at the width it is given: neither line has a limit of the row's
        // own, so a stack that offers less height neither truncates nor squeezes it.
        .fixedSize(horizontal: false, vertical: true)
        // The cell is this row's: a row inside one of its slots draws none.
        .environment(\.listRowDisclosureCell, nil)
        .environment(\.listRowLeafCell, nil)
        // Tells the Disclosure style whose label this row is that the row drew its chevron, so that the style draws no
        // second one after the label.
        .preference(key: ListRowTookDisclosureCell.self, value: disclosureCell != nil)
        // Counts this row inside any enclosing Disclosure curtain so overshoot distributes across contiguous rows.
        .preference(key: ListRowCurtainCount.self, value: 1)
        // And tells the style's header layout in the same pass, so that it keeps no place for a second cell.
        .layoutValue(key: ListRowTakesDisclosureCell.self, value: disclosureCell != nil)
    }
}

/// The same as `ListRowTookDisclosureCell`, as a layout value: the Disclosure style's header reads it on its label's
/// views while it lays them out, in the same pass. Package-internal.
struct ListRowTakesDisclosureCell: LayoutValueKey {
    static let defaultValue = false
}

/// Whether a ListRow drew the Disclosure chevron's cell it was handed (`listRowDisclosureCell`): the Disclosure style
/// reads it on its label, and draws the cell after a label that is no such row. Package-internal.
struct ListRowTookDisclosureCell: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

/// The pressable row's style: the highlight in the states the system reports, and the pointer tracked over the whole
/// row.
private struct ListRowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ListRowPressBody(configuration: configuration)
    }
}

private struct ListRowPressBody: View {
    let configuration: ButtonStyleConfiguration
    @State private var isHovered = false
    @Environment(\.isFocused) private var isFocused
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.listRowPressObserver) private var pressObserver

    var body: some View {
        configuration.label
            .modifier(
                ListRowHighlight(
                    form: .pressable, isPressed: configuration.isPressed, isHovered: isHovered, isFocused: isFocused)
            )
            #if !os(watchOS)
                .onHover { hovering in
                    isHovered = hovering && ListRowState.hover.isEntered
                }
            #endif
            // A disabled view may receive no hover events, so a pointer that leaves while the row is disabled would
            // leave it hovered, as Button's style says.
            .onChange(of: isEnabled) { _, enabled in
                if !enabled { isHovered = false }
            }
            .onChange(of: configuration.isPressed) { _, pressed in
                pressObserver?(pressed)
            }
    }
}

/// The highlight under the row, its bar, its ring, its opacity, and the shapes the system's pointer, focus ring and
/// assistive technology take: the highlight's rounded rectangle at `container.radius`, filling the row's frame.
private struct ListRowHighlight: ViewModifier {
    let form: ListRowForm
    let isPressed: Bool
    let isHovered: Bool
    let isFocused: Bool

    @Environment(\.isSelected) private var isSelected
    @Environment(\.isDropTarget) private var isDropTarget
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.forcedListRowStates) private var forcedStates
    @Environment(\.listRowDimsContent) private var dimmedAround
    @Environment(\.listRowNavigation) private var navigation

    func body(content: Content) -> some View {
        // What the system and the environment report, and what the catalog forces for a screenshot.
        let states = ListRowHighlight.states(
            pressed: isPressed, hovered: isHovered, focused: isFocused, selected: isSelected,
            dropTarget: isDropTarget, enabled: isEnabled
        ).union(forcedStates)
        let effective = ListRowTokens.effective(states, form: form)
        let tokens = ListRowTokens(form: form, states: states, navigation: navigation)
        let radius = CGFloat(ListRowMetrics.radius)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        // A disabled row dims what it draws once: here, unless a disabled row around it already does. The layout dims
        // each part but the chevron's cell (`listRowOpacity`), whose look follows its group's state, as after any
        // other label; a control in a slot reads `listRowDimsContent` and draws no opacity of its own for disabled.
        let opacity = (dimmedAround ? nil : tokens.opacity).map(Double.init) ?? 1

        return
            content
            .environment(\.listRowTitleFont, tokens.titleFont)
            .environment(\.listRowDimsContent, dimmedAround || opacity < 1)
            .environment(\.listRowOpacity, opacity)
            .background {
                ZStack(alignment: .leading) {
                    if let background = tokens.background {
                        shape.fill(background)
                            .listRowProbed("highlight")
                    }
                    // A selected row's bar, at the highlight's leading edge and inside it, inset vertically by the
                    // lesser of `container.radius` and `space.150` and clipped to the highlight shape: a cue of
                    // selection that is neither the tint nor the title's weight.
                    if let barColor = tokens.barColor, let barWidth = tokens.barWidth {
                        Capsule(style: .continuous)
                            .fill(barColor)
                            .frame(width: CGFloat(barWidth))
                            .listRowProbed("bar")
                            .padding(.vertical, min(radius, CGFloat(Westron.Dimension.space150)))
                    }
                }
                .clipShape(shape)
                // The tint of a press in `motion.press`; of the pointer, the selection and a drop in `motion.fade`.
                .animation(ListRowMotion.highlight, value: effective.contains(.hover))
                .animation(ListRowMotion.highlight, value: effective.contains(.selected))
                .animation(ListRowMotion.highlight, value: effective.contains(.dropTarget))
                .animation(ListRowMotion.press, value: effective.contains(.pressed))
                .opacity(opacity)
            }
            // The drop target's ring, above the row's content, so that the guides do not cross it.
            .overlay {
                ZStack {
                    if let ringColor = tokens.ringColor, let ringWidth = tokens.ringWidth {
                        shape.strokeBorder(ringColor, lineWidth: CGFloat(ringWidth))
                            .listRowProbed("ring")
                    }
                }
                .animation(ListRowMotion.highlight, value: effective.contains(.dropTarget))
                .opacity(opacity)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            #if os(macOS)
                .contentShape(.interaction, shape)
            #endif
            .contentShape(.accessibility, shape)
            #if os(macOS) || os(watchOS)
                // The system's focus ring follows the highlight.
                .contentShape(.focusEffect, shape)
            #endif
    }

    /// The states that hold, from what the system and the environment report.
    static func states(
        pressed: Bool, hovered: Bool, focused: Bool, selected: Bool, dropTarget: Bool, enabled: Bool
    ) -> Set<ListRowState> {
        var states: Set<ListRowState> = []
        if pressed { states.insert(.pressed) }
        if hovered { states.insert(.hover) }
        if focused { states.insert(.focus) }
        if selected { states.insert(.selected) }
        if dropTarget { states.insert(.dropTarget) }
        if !enabled { states.insert(.disabled) }
        return states
    }
}

extension EnvironmentValues {
    /// The title's text role in the row's states: `title.font`, which a role the product sets on its title wins over.
    @Entry var listRowTitleFont: Westron.TextRole = .body.regular
}

// MARK: - The layout

/// What the row's words are to assistive technology: nothing, in the drawn row, which the representation replaces; a
/// button, in the pressable row's representation, whose activation is the row's action while it is enabled (nil while
/// disabled); text in one element, in the static row's.
enum ListRowWords {
    case drawn
    case button(action: (() -> Void)?, selected: Bool)
    case text(selected: Bool)
}

/// The drawn row: the indent, the leading slot, the title and the second line, the trailing slot, and the chevron's
/// cell, padded, at least `container.minHeight` high, over the guides. The horizontal spacing scales with Dynamic Type
/// from its tokens, relative to the title's text style, up to `ListRowMetrics.structureLimit`; the vertical spacing at
/// every size. The representation uses the same layout, so that each element's frame is where its part is drawn.
struct ListRowContent: View {
    let level: Int
    let guides: Bool
    let parts: ListRowParts
    let cell: AnyView?
    var words: ListRowWords = .drawn
    var animatesFromField = false
    var sharedPinMetrics: ListRowSharedPinMetrics? = nil

    var body: some View {
        ListRowSpacingReader { spacing in
            ListRowLayout(
                level: level, guides: guides, parts: parts, cell: cell, words: words, spacing: spacing,
                animatesFromField: animatesFromField, sharedPinMetrics: sharedPinMetrics)
        }
    }
}

private struct ListRowLayout: View {
    let level: Int
    let guides: Bool
    let parts: ListRowParts
    let cell: AnyView?
    let words: ListRowWords
    let spacing: ListRowSpacing
    let sharedPinMetrics: ListRowSharedPinMetrics?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.listRowTitleFont) private var titleFont
    @Environment(\.listRowOpacity) private var opacity
    @Environment(\.listRowPinsTrailing) private var pinsTrailing
    @Environment(\.listRowNavigation) private var navigation
    @Environment(\.listRowCurtainExtraVerticalPadding) private var curtainExtraVerticalPadding
    @Environment(\.listRowPerfProbe) private var perfProbe
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    #if !os(watchOS)
        @Environment(\.colorSchemeContrast) private var contrast
    #endif
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var sizeClass
    #endif
    @ScaledMetric(relativeTo: ListRowMetrics.textStyle) private var paddingVertical = CGFloat(
        ListRowMetrics.paddingVertical)
    @ScaledMetric(relativeTo: ListRowMetrics.textStyle) private var navigationExtraPaddingVertical = CGFloat(
        ListRowMetrics.navigationExtraPaddingVertical)
    @ScaledMetric(relativeTo: ListRowMetrics.textStyle) private var subtitleGap = CGFloat(ListRowMetrics.subtitleGap)
    @ScaledMetric(relativeTo: ListRowMetrics.textStyle) private var fieldPaddingHorizontal = CGFloat(
        Westron.Dimension.space250)
    @State private var leadingWidth: CGFloat = 0
    @State private var trailingClusterWidth: CGFloat = 0
    @State private var wordsNaturalWidth: CGFloat? = nil
    @State private var rowSpan = ListRowHorizontalSpan()
    @State private var isExitingField: Bool
    @State private var showDepartingField: Bool
    #if !os(watchOS)
        @State private var exitGeneration: UInt64 = 0
    #endif

    init(
        level: Int, guides: Bool, parts: ListRowParts, cell: AnyView?, words: ListRowWords, spacing: ListRowSpacing,
        animatesFromField: Bool, sharedPinMetrics: ListRowSharedPinMetrics? = nil
    ) {
        self.level = level
        self.guides = guides
        self.parts = parts
        self.cell = cell
        self.words = words
        self.spacing = spacing
        self.sharedPinMetrics = sharedPinMetrics
        #if os(watchOS)
            _isExitingField = State(initialValue: false)
            _showDepartingField = State(initialValue: false)
        #else
            _isExitingField = State(initialValue: animatesFromField)
            _showDepartingField = State(initialValue: animatesFromField)
        #endif
    }

    private var compact: Bool {
        #if os(iOS)
            sizeClass == .compact
        #elseif os(watchOS)
            true
        #else
            false
        #endif
    }

    private var effectivePaddingVertical: CGFloat {
        ListRowMetrics.effectivePaddingVertical(
            base: paddingVertical, navigation: navigation, navigationExtra: navigationExtraPaddingVertical,
            curtainExtra: curtainExtraVerticalPadding)
    }

    private var wordsStartOffset: CGFloat {
        (!reduceMotion && isExitingField) ? fieldPaddingHorizontal : .zero
    }

    private var trailingExitOpacity: Double {
        isExitingField ? .zero : 1
    }

    private var trailingExitAnimation: Animation? {
        showDepartingField ? .fade : nil
    }

    var body: some View {
        let stacks = ListRowMetrics.stacksTrailing(dynamicTypeSize)
        Group {
            if pinsTrailing && !stacks {
                pinnedBody
            } else {
                standardBody(stacks: stacks)
            }
        }
        #if !os(watchOS)
            .onAppear {
                if isExitingField {
                    settleExitFromField()
                }
            }
        #endif
    }

    #if !os(watchOS)
        private func settleExitFromField() {
            exitGeneration &+= 1
            let generation = exitGeneration
            var transaction = Transaction(animation: reduceMotion ? .fade : .leave)
            transaction.addAnimationCompletion {
                MainActor.assumeIsolated {
                    if exitGeneration == generation {
                        showDepartingField = false
                    }
                }
            }
            withTransaction(transaction) {
                isExitingField = false
            }
        }

        @ViewBuilder
        private func departingFieldBackground(
            anchors: ListRowExitAnchors.Value, slotStart: CGFloat, trailingShift: CGFloat = .zero
        ) -> some View {
            if showDepartingField {
                GeometryReader { proxy in
                    let leadingSlotWidth =
                        parts.leading == nil ? nil : (anchors.leading.map { proxy[$0].width } ?? .zero)
                    let wordsHeight = anchors.words.map { proxy[$0].height } ?? .zero
                    let metrics = ListRowDepartingFieldMetrics.resolve(
                        slotStart: slotStart, leadingWidth: leadingSlotWidth, gap: spacing.gap,
                        wordsHeight: wordsHeight, trailingPadding: spacing.padding, trailingShift: trailingShift,
                        rowWidth: proxy.size.width)
                    let capsule = Capsule(style: .continuous)
                    let ringOutset = CGFloat(Westron.Dimension.stroke.focus)
                    ZStack {
                        capsule.fill(.background.muted)
                        if contrast == .increased {
                            capsule.strokeBorder(.border.strong, lineWidth: .stroke.thin)
                        }
                        capsule
                            .strokeBorder(.border.focus, lineWidth: ringOutset)
                            .padding(-ringOutset)
                    }
                    .frame(height: metrics.height)
                    .listRowProbed("departingField")
                    .padding(.leading, metrics.leadingInset)
                    .padding(.trailing, metrics.trailingInset)
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .center)
                }
                .opacity(isExitingField ? 1 : .zero)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    #endif

    private func standardBody(stacks: Bool) -> some View {
        let slotStart = ListRowMetrics.slotStart(level: level, indent: spacing.indent, padding: spacing.padding)
        let tracksExitAnchors = showDepartingField
        return HStack(alignment: .firstTextBaseline, spacing: 0) {
            if let leading = parts.leading {
                leading
                    .textRole(ListRowMetrics.slotRole)
                    .anchorPreference(key: ListRowLeadingBounds.self, value: .bounds) { $0 }
                    .modifier(ListRowExitAnchor(active: tracksExitAnchors, kind: .leading))
                    .listRowProbed("leading")
                    .opacity(opacity)
                    .padding(.trailing, spacing.gap)
            }
            wordsElement(stacks: stacks)
                .opacity(opacity)
            if let cell {
                // In the slots' role, so that the chevron sizes from the row's text as an Icon at the end does. Not at
                // the row's opacity: the cell's look follows its group's state, which a row disabled alone leaves
                // enabled, so that it folds the branch and is drawn as after any other label (the contract's disabled).
                cell
                    // The cell is named by the row's title, read here in the row's own tree: the group's label view,
                    // drawn again inside the cell's representation, would resolve to the outermost group's in a tree.
                    .environment(\.listRowDisclosureCellName, parts.title)
                    .textRole(ListRowMetrics.slotRole)
                    .opacity(trailingExitOpacity)
                    .animation(trailingExitAnimation, value: isExitingField)
                    .padding(.leading, spacing.trailingGap)
            }
        }
        .padding(.leading, slotStart)
        .padding(.trailing, spacing.padding)
        .frame(maxWidth: .infinity, minHeight: ListRowMetrics.minHeight, alignment: .leading)
        #if !os(watchOS)
            .modifier(
                ListRowExitBackground(active: showDepartingField) { anchors in
                    departingFieldBackground(anchors: anchors, slotStart: slotStart)
                }
            )
        #endif
        .backgroundPreferenceValue(ListRowLeadingBounds.self) { leading in
            if guides && level > 0 {
                GeometryReader { proxy in
                    ListRowGuides(
                        centres: ListRowMetrics.guides(
                            level: level, enabled: guides, spacing: spacing,
                            slotWidth: leading.map { proxy[$0].width } ?? 0),
                        width: ListRowMetrics.guideWidth(compact: compact))
                }
                .opacity(opacity)
                .accessibilityHidden(true)
            }
        }
    }

    /// Layout for horizontal-scrolling deep trees (`listRowPinsTrailing()`): words take their natural width so deep
    /// branches widen the scroll container, while the trailing slot and Disclosure chevron (or empty leaf cell) stay
    /// pinned at the visible inline-end edge via a leaf `.offset(x:)` over a ground-independent alpha fade.
    @ViewBuilder private var pinnedBody: some View {
        let isDrawn: Bool =
            if case .drawn = words { true } else { false }
        if isDrawn {
            drawnPinnedBody
        } else {
            accessibilityPinnedBody
        }
    }

    private var drawnPinnedBody: some View {
        let slotStart = ListRowMetrics.slotStart(level: level, indent: spacing.indent, padding: spacing.padding)
        let leadingEnd = slotStart + (parts.leading == nil ? 0 : leadingWidth + spacing.gap)
        let hasPinnedCluster = parts.trailing != nil || cell != nil
        let effectiveTrailingClusterWidth = hasPinnedCluster ? trailingClusterWidth : 0
        let tracksExitAnchors = showDepartingField

        return ListRowPinnedRowLayout(minHeight: ListRowMetrics.minHeight, perfProbe: perfProbe) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                if let leading = parts.leading {
                    leading
                        .textRole(ListRowMetrics.slotRole)
                        .modifier(ListRowExitAnchor(active: tracksExitAnchors, kind: .leading))
                        .onGeometryChange(for: CGFloat.self) {
                            $0.size.width
                        } action: { newWidth in
                            leadingWidth = newWidth
                            sharedPinMetrics?.updateLeadingWidth(newWidth)
                        }
                        .listRowProbed("leading")
                        .opacity(opacity)
                        .padding(.trailing, spacing.gap)
                }
                pinnedWordsElement(
                    isDrawn: true, leadingEnd: leadingEnd,
                    trailingClusterWidth: effectiveTrailingClusterWidth
                )
                .opacity(opacity)
            }
            .padding(.leading, slotStart)
            .padding(.trailing, hasPinnedCluster ? 0 : spacing.padding)
            .frame(maxWidth: .infinity, alignment: .leading)

            if hasPinnedCluster {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    if let trailing = parts.trailing {
                        trailing
                            .textRole(ListRowMetrics.slotRole)
                            .opacity(opacity * trailingExitOpacity)
                            .animation(trailingExitAnimation, value: isExitingField)
                            .listRowProbed("trailing")
                            .padding(.leading, spacing.trailingGap)
                    }
                    if let cell {
                        cell
                            .environment(\.listRowDisclosureCellName, parts.title)
                            .textRole(ListRowMetrics.slotRole)
                            .opacity(trailingExitOpacity)
                            .animation(trailingExitAnimation, value: isExitingField)
                            .listRowProbed("cell")
                            .padding(.leading, spacing.trailingGap)
                    }
                }
                .padding(.trailing, spacing.padding)
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.width
                } action: { newWidth in
                    trailingClusterWidth = newWidth
                    sharedPinMetrics?.updateDrawnTrailingClusterWidth(newWidth)
                }
                .modifier(
                    ListRowPinnedTrailingShift(
                        rowSpan: rowSpan, leadingEnd: leadingEnd, trailingClusterWidth: trailingClusterWidth)
                )
            }
        }
        #if !os(watchOS)
            .modifier(
                ListRowExitBackground(active: showDepartingField) { anchors in
                    ListRowPinnedDepartingFieldBackground(
                        rowSpan: rowSpan, leadingEnd: leadingEnd,
                        trailingClusterWidth: effectiveTrailingClusterWidth
                    ) { trailingShift in
                        departingFieldBackground(anchors: anchors, slotStart: slotStart, trailingShift: trailingShift)
                    }
                }
            )
        #endif
        .background {
            if guides && level > 0 {
                ListRowPinnedGuides(
                    centres: ListRowMetrics.guides(
                        level: level, enabled: guides, spacing: spacing,
                        slotWidth: parts.leading == nil ? 0 : leadingWidth),
                    width: ListRowMetrics.guideWidth(compact: compact),
                    pinFade: ListRowGuidePinFade(
                        rowSpan: rowSpan, leadingEnd: leadingEnd,
                        trailingClusterWidth: effectiveTrailingClusterWidth, fadeWidth: spacing.padding)
                )
                .opacity(opacity)
                .accessibilityHidden(true)
            }
        }
        .modifier(ListRowPinnedSpanReader(sharedMetrics: sharedPinMetrics, rowSpan: $rowSpan))
        .modifier(ListRowEnsurePinContext(sharedMetrics: sharedPinMetrics))
    }

    /// Accessibility-representation layout for pinned rows (`!isDrawn`): reads the drawn row's shared geometry and
    /// active scroll context so the words button ends strictly before any shifted Disclosure chevron cell without
    /// overlapping frames or running layout passes on the drawn row.
    private var accessibilityPinnedBody: some View {
        let slotStart = ListRowMetrics.slotStart(level: level, indent: spacing.indent, padding: spacing.padding)
        let hasPinnedCell = cell != nil

        return ListRowPinnedAccessibilityRow(
            minHeight: ListRowMetrics.minHeight, slotStart: slotStart, hasLeading: parts.leading != nil,
            gap: spacing.gap, hasTrailing: hasPinnedCell, sharedMetrics: sharedPinMetrics
        ) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                if let leading = parts.leading {
                    leading
                        .textRole(ListRowMetrics.slotRole)
                        .listRowProbed("leading")
                        .opacity(opacity)
                        .padding(.trailing, spacing.gap)
                }
                pinnedWordsElement(isDrawn: false, leadingEnd: 0, trailingClusterWidth: 0)
                    .opacity(opacity)
            }
            .padding(.leading, slotStart)
            .padding(.trailing, hasPinnedCell ? 0 : spacing.padding)
            .frame(maxWidth: .infinity, alignment: .leading)
        } trailing: {
            if let cell {
                cell
                    .environment(\.listRowDisclosureCellName, parts.title)
                    .textRole(ListRowMetrics.slotRole)
                    .listRowProbed("cell")
                    .padding(.leading, spacing.trailingGap)
                    .padding(.trailing, spacing.padding)
            }
        }
    }

    /// The scrolling words block for `pinnedBody`: natural width in the drawn row (trailing is in the pinned cluster),
    /// and combining title, subtitle and trailing into one accessible element in `accessibilityRepresentation` that
    /// fits strictly inside the non-overlapping width proposed by `ListRowPinnedAccessibilityLayout`.
    @ViewBuilder private func pinnedWordsElement(
        isDrawn: Bool, leadingEnd: CGFloat, trailingClusterWidth: CGFloat
    ) -> some View {
        let tracksExitAnchors = showDepartingField
        let column = HStack(alignment: .firstTextBaseline, spacing: 0) {
            if isDrawn {
                VStack(alignment: .leading, spacing: subtitleGap) {
                    parts.title
                        .textRole(titleFont)
                        .foregroundStyle(ListRowMetrics.titleColor)
                    if let subtitle = parts.subtitle {
                        subtitle
                            .textRole(ListRowMetrics.subtitleFont)
                            .foregroundStyle(ListRowMetrics.subtitleColor)
                    }
                }
                .modifier(ListRowExitAnchor(active: tracksExitAnchors, kind: .words))
                .padding(.leading, wordsStartOffset)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.vertical, effectivePaddingVertical)
                .modifier(ListRowWordsWidthReader(active: true, width: $wordsNaturalWidth))
                .modifier(
                    ListRowPinnedWordsMaskGate(
                        isDrawn: true, rowSpan: rowSpan, leadingEnd: leadingEnd, wordsWidth: wordsNaturalWidth,
                        trailingClusterWidth: trailingClusterWidth, fadeWidth: spacing.padding)
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: subtitleGap) {
                    parts.title
                        .textRole(titleFont)
                        .foregroundStyle(ListRowMetrics.titleColor)
                    if let subtitle = parts.subtitle {
                        subtitle
                            .textRole(ListRowMetrics.subtitleFont)
                            .foregroundStyle(ListRowMetrics.subtitleColor)
                    }
                }
                .padding(.vertical, effectivePaddingVertical)
                .frame(maxWidth: .infinity, alignment: .leading)
                if let trailing = parts.trailing {
                    trailing
                        .textRole(ListRowMetrics.slotRole)
                        .padding(.leading, spacing.trailingGap)
                }
            }
        }
        .listRowProbed("words")
        switch words {
        case .drawn:
            column
        case .button(let action, let selected):
            column
                .frame(minHeight: ListRowMetrics.minHeight)
                .contentShape(.accessibility, Rectangle())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(selected ? [.isButton, .isSelected] : [.isButton])
                .modifier(ListRowActivation(action: action))
                .modifier(ListRowLevelContent(level: level))
        case .text(let selected):
            column
                .frame(minHeight: ListRowMetrics.minHeight)
                .contentShape(.accessibility, Rectangle())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .modifier(ListRowLevelContent(level: level))
        }
    }

    /// The title, the second line and, at the accessibility sizes, the trailing slot under them; otherwise the trailing
    /// slot at the end. Together they are the row's words: one element to assistive technology. The text is padded
    /// vertically, and the trailing slot at the end stands beside that padding, on the title's first line, as the
    /// leading slot does: a frame taller than the line, such as a static Chip's, stands in the padding and grows the
    /// row only where it would cross the row's edge.
    @ViewBuilder private func wordsElement(stacks: Bool) -> some View {
        let tracksExitAnchors = showDepartingField
        let column = HStack(alignment: .firstTextBaseline, spacing: 0) {
            VStack(alignment: .leading, spacing: subtitleGap) {
                VStack(alignment: .leading, spacing: subtitleGap) {
                    parts.title
                        .textRole(titleFont)
                        .foregroundStyle(ListRowMetrics.titleColor)
                    if let subtitle = parts.subtitle {
                        subtitle
                            .textRole(ListRowMetrics.subtitleFont)
                            .foregroundStyle(ListRowMetrics.subtitleColor)
                    }
                }
                .modifier(ListRowExitAnchor(active: tracksExitAnchors, kind: .words))
                .padding(.leading, wordsStartOffset)
                if stacks, let trailing = parts.trailing {
                    trailing
                        .textRole(ListRowMetrics.slotRole)
                        .opacity(trailingExitOpacity)
                        .animation(trailingExitAnimation, value: isExitingField)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, stacks ? 0 : effectivePaddingVertical)
            if !stacks, let trailing = parts.trailing {
                trailing
                    .textRole(ListRowMetrics.slotRole)
                    .opacity(trailingExitOpacity)
                    .animation(trailingExitAnimation, value: isExitingField)
                    .padding(.leading, spacing.trailingGap)
            }
        }
        // Stacked, nothing stands beside the text: the padding goes around the whole column, as it always has, so that
        // the row's height rounds to the same pixels.
        .padding(.vertical, stacks ? effectivePaddingVertical : 0)
        .listRowProbed("words")
        switch words {
        case .drawn:
            column
        case .button(let action, let selected):
            // One element of the words, a button: activating it is the row's action while the row is enabled. A
            // system Button here would drop the selected trait (measured on iOS 26, decisions/0001, "Measured"); its
            // frame is the row's height.
            column
                .frame(minHeight: ListRowMetrics.minHeight)
                .contentShape(.accessibility, Rectangle())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(selected ? [.isButton, .isSelected] : [.isButton])
                .modifier(ListRowActivation(action: action))
                .modifier(ListRowLevelContent(level: level))
        case .text(let selected):
            // One element of the words, as text, its frame the row's height as the button's is.
            column
                .frame(minHeight: ListRowMetrics.minHeight)
                .contentShape(.accessibility, Rectangle())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .modifier(ListRowLevelContent(level: level))
        }
    }
}

/// The words' activation, the row's action, only while the row is enabled.
private struct ListRowActivation: ViewModifier {
    let action: (() -> Void)?

    func body(content: Content) -> some View {
        if let action {
            content.accessibilityAction { action() }
        } else {
            content
        }
    }
}

/// The level as more content, from level 1 on, counted from 1, not spoken unless asked (decisions/0001, Q8): a row at
/// level 1 carries "Level" "2".
struct ListRowLevelContent: ViewModifier {
    let level: Int
    @Environment(\.listRowProbe) private var probe

    func body(content: Content) -> some View {
        if let spoken = ListRowMetrics.spokenLevel(level) {
            let _ = probe?.note("level \(spoken)")
            content.accessibilityCustomContent(
                Text("Level", bundle: .module, comment: "The nesting level of a row in a tree, as more content."),
                Text(spoken, format: .number))
        } else {
            content
        }
    }
}

/// The bounds of the row's leading slot, for its guides.
private struct ListRowLeadingBounds: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

/// The bounds of the row's leading slot and words column while `animatesFromField` draws the departing framed capsule.
private struct ListRowExitAnchors: PreferenceKey {
    struct Value: Sendable {
        var leading: Anchor<CGRect>?
        var words: Anchor<CGRect>?
    }

    static let defaultValue = Value()
    static func reduce(value: inout Value, nextValue: () -> Value) {
        let next = nextValue()
        value.leading = value.leading ?? next.leading
        value.words = value.words ?? next.words
    }
}

/// Attaches `ListRowExitAnchors` only while `active` (`showDepartingField`), leaving resting rows with zero exit-anchor
/// preference modifiers.
private struct ListRowExitAnchor: ViewModifier {
    enum Kind {
        case leading
        case words
    }

    let active: Bool
    let kind: Kind

    @ViewBuilder func body(content: Content) -> some View {
        if active {
            content.transformAnchorPreference(key: ListRowExitAnchors.self, value: .bounds) { value, anchor in
                switch kind {
                case .leading:
                    value.leading = value.leading ?? anchor
                case .words:
                    value.words = value.words ?? anchor
                }
            }
        } else {
            content
        }
    }
}

#if !os(watchOS)
    /// Attaches `.backgroundPreferenceValue(ListRowExitAnchors.self)` only while `active` (`showDepartingField`), so
    /// ordinary browsing rows carry zero exit-anchor preference readers.
    private struct ListRowExitBackground<Background: View>: ViewModifier {
        let active: Bool
        let background: (ListRowExitAnchors.Value) -> Background

        @ViewBuilder func body(content: Content) -> some View {
            if active {
                content.backgroundPreferenceValue(ListRowExitAnchors.self) { anchors in
                    background(anchors)
                }
            } else {
                content
            }
        }
    }

    /// Reads `pinContext` only while a pinned row is actively dissolving its departing inline field capsule.
    private struct ListRowPinnedDepartingFieldBackground<Content: View>: View {
        let rowSpan: ListRowHorizontalSpan
        let leadingEnd: CGFloat
        let trailingClusterWidth: CGFloat
        @ViewBuilder let content: (CGFloat) -> Content

        @Environment(\.listRowPinContext) private var pinContext
        @Environment(\.layoutDirection) private var layoutDirection

        var body: some View {
            let visibleInlineEnd = pinContext.flatMap {
                ListRowPinning.visibleInlineEnd(
                    containerVisibleMinX: $0.visibleMinX,
                    containerVisibleMaxX: $0.visibleMaxX,
                    rowMinX: rowSpan.minX,
                    rowWidth: rowSpan.width,
                    layoutDirection: layoutDirection)
            }
            let pinning = ListRowPinning.resolve(
                rowWidth: rowSpan.width,
                visibleInlineEnd: visibleInlineEnd,
                leadingEnd: leadingEnd,
                trailingClusterWidth: trailingClusterWidth)
            content(pinning.shift)
        }
    }
#endif

/// Measures the natural width of the drawn words block once without observing scroll movement.
private struct ListRowWordsWidthReader: ViewModifier {
    let active: Bool
    @Binding var width: CGFloat?

    @ViewBuilder func body(content: Content) -> some View {
        if active {
            content.onGeometryChange(for: CGFloat.self) {
                $0.size.width
            } action: { newWidth in
                if width != newWidth {
                    width = newWidth
                }
            }
        } else {
            content
        }
    }
}

/// Parameters for `ListRowGuides` to analytically fade ancestor guide lines clear of a pinned trailing cluster without
/// an offscreen `.mask` pass.
private struct ListRowGuidePinFade: Equatable, Sendable {
    let rowSpan: ListRowHorizontalSpan
    let leadingEnd: CGFloat
    let trailingClusterWidth: CGFloat
    let fadeWidth: CGFloat
}

/// The guides for standard (unpinned) rows: one layout-snapped `Rectangle` per ancestor level, preserving exact
/// resting snapshot pixel parity.
private struct ListRowGuides: View {
    let centres: [CGFloat]
    let width: CGFloat

    var body: some View {
        ZStack(alignment: .leading) {
            ForEach(centres.indices, id: \.self) { index in
                Rectangle()
                    .fill(ListRowMetrics.guideColor)
                    .frame(width: width)
                    .listRowProbed("guide \(index)")
                    .padding(.leading, centres[index] - width / 2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

/// The guides for pinned-trailing rows: one vertical line per ancestor level drawn in a single pixel-snapped `Canvas`
/// with analytical per-line fade opacity under `.listRowPinsTrailing()`, avoiding both per-level subviews and an
/// offscreen `.mask` pass; invisible probe rects attach only when a test sets `listRowProbe`.
private struct ListRowPinnedGuides: View {
    let centres: [CGFloat]
    let width: CGFloat
    let pinFade: ListRowGuidePinFade

    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.displayScale) private var displayScale
    @Environment(\.listRowPinContext) private var pinContext
    @Environment(\.listRowProbe) private var probe

    var body: some View {
        if !centres.isEmpty {
            let visibleInlineEnd = pinContext.flatMap {
                ListRowPinning.visibleInlineEnd(
                    containerVisibleMinX: $0.visibleMinX,
                    containerVisibleMaxX: $0.visibleMaxX,
                    rowMinX: pinFade.rowSpan.minX,
                    rowWidth: pinFade.rowSpan.width,
                    layoutDirection: layoutDirection)
            }
            let pinning = ListRowPinning.resolve(
                rowWidth: pinFade.rowSpan.width,
                visibleInlineEnd: visibleInlineEnd,
                leadingEnd: pinFade.leadingEnd,
                trailingClusterWidth: pinFade.trailingClusterWidth)
            let fadeWidth = pinFade.fadeWidth
            let direction = layoutDirection
            let scale = displayScale
            Canvas { context, size in
                let guideColor = Color(ListRowMetrics.guideColor)
                for centre in centres {
                    let alpha = ListRowPinning.maskAlpha(at: centre, pinning: pinning, fadeWidth: fadeWidth)
                    guard alpha > 0 else { continue }
                    let rect = ListRowPinning.guideRect(
                        centre: centre, lineWidth: width, canvasSize: size, layoutDirection: direction,
                        displayScale: scale)
                    var lineContext = context
                    lineContext.opacity = alpha
                    lineContext.fill(Path(rect), with: .color(guideColor))
                }
            }
            .overlay {
                if probe != nil {
                    ZStack(alignment: .leading) {
                        ForEach(centres.indices, id: \.self) { index in
                            Color.clear
                                .frame(width: width)
                                .listRowProbed("guide \(index)")
                                .padding(.leading, centres[index] - width / 2)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}
