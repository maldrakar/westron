// Hand-written. Disclosure's look and behavior from its contract, spec/components/disclosure/disclosure.spec.yaml, on
// SwiftUI's own DisclosureGroup (decisions/0001, 0003): the collapse chevron of a group that folds. The generated
// `disclosureGroupStyle(_:)` (Generated/Disclosure+Contract.swift) applies it; the tokens it draws come from
// DisclosureTokens.swift. SwiftUI has no DisclosureGroup on watchOS, so nothing here exists there (the contract's
// `platforms.apple.watchos`).
//
// Only the chevron folds the group (decisions/0001, Q1): the label is the product's, drawn as it is, with whatever action
// it has. The chevron's cell is a system `Button` that toggles the binding, drawn by a `ButtonStyle`, since
// `DisclosureGroupStyleConfiguration` has no `isPressed`; to assistive technology the button is what the system's own
// disclosure group is on each OS (`accessibilityRepresentation`), named by the product's label: on macOS the system's
// DisclosureGroup on the same binding, a disclosure triangle valued expanded or collapsed; on iOS the system's Button,
// with the state as its value, "Expanded" or "Collapsed" (decisions/0001, Q4 and "Measured").
//
// Where the cell stands (decisions/0001, Q2): the style hands it to its label through ListRow's package-internal
// `listRowDisclosureCell`; a ListRow draws it as the last item at its end and says so through the preference
// `ListRowTookDisclosureCell`, and for any other label the style lays the cell out after the label itself.

#if !os(watchOS)
    import SwiftUI

    /// westron's Disclosure style, which the generated `disclosureGroupStyle(_:)` applies (decisions/0001, 0003).
    struct DisclosureVariantStyle: DisclosureGroupStyle {
        let variant: DisclosureVariant

        func makeBody(configuration: Configuration) -> some View {
            // The only variant draws the chevron; a new one fails the build here until it is drawn.
            switch variant.offered {
            case .chevron: DisclosureBody(configuration: configuration, style: self)
            }
        }
    }

    /// The header, the label and the chevron's cell, and under it the content while the group is expanded.
    private struct DisclosureBody: View {
        let configuration: DisclosureGroupStyleConfiguration
        let style: DisclosureVariantStyle

        /// The row's preference as of the last update: what the header's layout falls back on when a product's modifier
        /// hides the row's layout value.
        @State private var labelTookCell = false
        /// Tracks whether an expansion change came from the chevron cell or from the product's own transaction
        /// (`decisions/0001`, P9).
        @State private var toggleSource = DisclosureToggleSource()
        /// Whether the content curtain is mid-transition (kept at zIndex 0 while animating, lifted to 1 at rest so a
        /// top `.insertionMark` on the first child paints cleanly over the header's bottom edge).
        @State private var isCurtainAnimating = false

        /// The group's enabled state, which the cell takes wherever it is drawn.
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            // Disabled is the group's, not the label's (the contract's disabled): inside a ListRow label the cell would
            // otherwise take the row's state, so a row disabled alone would lock its branch's fold, which a disabled
            // label of any other kind does not. Folding is navigation; the row's own action stays disabled.
            let cell = DisclosureCell(
                isExpanded: configuration.$isExpanded,
                toggleSource: toggleSource
            ) {
                configuration.label
            }
            .environment(\.isEnabled, isEnabled)
            VStack(alignment: .leading, spacing: 0) {
                // Whether a ListRow label took the cell is known in the same update that draws the label, so that a
                // branch never shows a second cell beside its row, not for one frame: the cell is drawn after any
                // other label from the row's preference, read in that update (`overlayPreferenceValue`), and the
                // header's layout keeps the cell's width there, measured on a hidden copy of the cell, unless the
                // row's layout value says it took the cell. A product's modifier on the row that hides the layout
                // value (`onGeometryChange` does) leaves the place empty for the first update instead.
                DisclosureHeaderLayout(labelTookCell: labelTookCell) {
                    configuration.label
                        .environment(\.listRowDisclosureCell, AnyView(cell))
                    DisclosureLeafCell()
                }
                .onPreferenceChange(ListRowTookDisclosureCell.self) { took in
                    labelTookCell = took
                }
                .overlayPreferenceValue(
                    ListRowTookDisclosureCell.self,
                    alignment: Alignment(horizontal: .trailing, vertical: .firstTextBaseline)
                ) { labelTookCell in
                    if !labelTookCell {
                        cell
                    }
                }
                DisclosureCurtainContainer(
                    isExpanded: configuration.isExpanded, style: style, toggleSource: toggleSource,
                    isAnimating: $isCurtainAnimating
                ) {
                    configuration.content
                }
                .zIndex(isCurtainAnimating ? 0 : 1)
            }
            .transaction { transaction in
                let animation = transaction.disablesAnimations ? nil : transaction.animation
                MainActor.assumeIsolated {
                    toggleSource.transactionAnimation = animation
                }
            }
        }
    }

    /// Tracks whether the next `isExpanded` mutation was initiated interactively by `DisclosureCell` or came from the
    /// product's own binding transaction (`decisions/0001`, P9).
    @MainActor
    final class DisclosureToggleSource {
        var cellInitiated = false
        var transactionAnimation: Animation?
    }

    /// Hosts `Disclosure`'s content inside a guide-safe clipped curtain (decisions/0002, 0003): mounts nothing when
    /// collapsed at rest, starts settled with zero animation overhead when expanded at rest, keeps outgoing content
    /// mounted until `motion.fold` settles (`completionCriteria: .removed`, with a fallback timer for non-display-link
    /// hosts), runs `motion.unfold` when unfolding and `motion.fold` when folding shut, honors programmatic binding
    /// transactions (`decisions/0001`, P9), and smoothly retargets if `isExpanded` reverses mid-flight.
    private struct DisclosureCurtainContainer<Content: View>: View {
        let isExpanded: Bool
        let style: DisclosureVariantStyle
        let toggleSource: DisclosureToggleSource
        @Binding var isAnimating: Bool
        let content: Content

        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var isMounted: Bool
        @State private var progress: CGFloat
        @State private var rowCount = 0
        @State private var animationGeneration: UInt64 = 0
        @State private var pendingTarget: CGFloat?
        @State private var pendingAnimation: Animation?
        @State private var fallbackTask: Task<Void, Never>?

        init(
            isExpanded: Bool, style: DisclosureVariantStyle, toggleSource: DisclosureToggleSource,
            isAnimating: Binding<Bool>, @ViewBuilder content: () -> Content
        ) {
            self.isExpanded = isExpanded
            self.style = style
            self.toggleSource = toggleSource
            _isAnimating = isAnimating
            self.content = content()
            _isMounted = State(initialValue: isExpanded)
            _progress = State(initialValue: isExpanded ? 1 : 0)
        }

        var body: some View {
            // Concrete always-mounted container (never `Group`): SwiftUI distributes modifiers on `Group` to its
            // children, so when `isMounted == false` a `Group` has zero children and `.onChange(of: isExpanded)` would
            // never attach.
            VStack(alignment: .leading, spacing: 0) {
                if isMounted {
                    DisclosureCurtainView(
                        progress: progress, isExpanded: isExpanded, isAnimating: isAnimating,
                        reduceMotion: reduceMotion, rowCount: rowCount, generation: animationGeneration, style: style,
                        content: content,
                        onReadyToAnimate: { readyGeneration in
                            startPendingAnimationIfNeeded(for: readyGeneration)
                        }
                    )
                    .onPreferenceChange(ListRowCurtainCount.self) { count in
                        rowCount = count
                    }
                }
            }
            .onChange(of: isExpanded) { _, expanded in
                handleExpansionChange(expanded: expanded)
            }
            .onDisappear {
                fallbackTask?.cancel()
                fallbackTask = nil
            }
        }

        private func resolvedAnimation(fromCell: Bool, expanding: Bool) -> Animation? {
            if fromCell {
                return reduceMotion ? .fade : (expanding ? .unfold : .fold)
            }
            guard let customAnimation = toggleSource.transactionAnimation else {
                return nil
            }
            return reduceMotion ? .fade : customAnimation
        }

        private func handleExpansionChange(expanded: Bool) {
            fallbackTask?.cancel()
            fallbackTask = nil
            pendingTarget = nil
            pendingAnimation = nil
            animationGeneration &+= 1
            let generation = animationGeneration

            let fromCell = toggleSource.cellInitiated
            toggleSource.cellInitiated = false

            // Programmatic binding change with no animation (`transaction.animation == nil` or `disablesAnimations`):
            // jump straight to resting state without running the curtain (`decisions/0001`, P9).
            guard let animation = resolvedAnimation(fromCell: fromCell, expanding: expanded) else {
                isAnimating = false
                isMounted = expanded
                progress = expanded ? 1 : 0
                return
            }

            if expanded {
                if !isMounted {
                    isMounted = true
                    isAnimating = true
                    progress = 0
                    pendingTarget = 1
                    pendingAnimation = animation
                    scheduleFallback(generation: generation, expanded: true)
                } else {
                    isAnimating = true
                    startCurtainAnimation(target: 1, expanded: true, animation: animation, generation: generation)
                }
            } else {
                guard isMounted else {
                    isAnimating = false
                    progress = 0
                    return
                }
                if progress <= 0 {
                    settle(generation: generation, expanded: false)
                    return
                }
                isAnimating = true
                startCurtainAnimation(target: 0, expanded: false, animation: animation, generation: generation)
            }
        }

        private func startPendingAnimationIfNeeded(for readyGeneration: UInt64) {
            guard animationGeneration == readyGeneration, let target = pendingTarget, let animation = pendingAnimation
            else { return }
            pendingTarget = nil
            pendingAnimation = nil
            startCurtainAnimation(
                target: target, expanded: target > 0, animation: animation, generation: readyGeneration)
        }

        private func startCurtainAnimation(
            target: CGFloat, expanded: Bool, animation: Animation, generation: UInt64
        ) {
            withAnimation(animation, completionCriteria: .removed) {
                progress = target
            } completion: {
                MainActor.assumeIsolated {
                    settle(generation: generation, expanded: expanded)
                }
            }
            scheduleFallback(generation: generation, expanded: expanded)
        }

        private func scheduleFallback(generation: UInt64, expanded: Bool) {
            fallbackTask?.cancel()
            let fallbackSeconds =
                reduceMotion
                ? Westron.Transition.fade.duration
                : Westron.Transition.unfold.duration + Westron.Transition.reveal.duration
            fallbackTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(fallbackSeconds))
                guard !Task.isCancelled else { return }
                settle(generation: generation, expanded: expanded)
            }
        }

        private func settle(generation: UInt64, expanded: Bool) {
            guard animationGeneration == generation else { return }
            fallbackTask?.cancel()
            fallbackTask = nil
            pendingTarget = nil
            pendingAnimation = nil
            progress = expanded ? 1 : 0
            isAnimating = false
            if !expanded {
                isMounted = false
            }
        }
    }

    /// Animatable clipped curtain rendering `Disclosure`'s content at interpolated `progress`: clips only while
    /// `isAnimating && !reduceMotion` (so resting insertion marks and focus rings stay unclipped and Reduce Motion
    /// collapses fade out where they stood), distributes `progress > 1` spring overshoot across child `ListRow`
    /// vertical padding, and suppresses implicit child geometry animations while `isAnimating` so guides track each
    /// display frame without lag.
    private struct DisclosureCurtainView<Content: View>: View, Animatable {
        nonisolated var progress: CGFloat
        let isExpanded: Bool
        let isAnimating: Bool
        let reduceMotion: Bool
        let rowCount: Int
        let generation: UInt64
        let style: DisclosureVariantStyle
        let content: Content
        let onReadyToAnimate: (UInt64) -> Void

        @Environment(\.disclosurePerfProbe) private var perfProbe
        @State private var animatedGeneration: UInt64 = 0
        @State private var expandedHeight: CGFloat = 0

        nonisolated var animatableData: CGFloat {
            get { progress }
            set { progress = newValue }
        }

        var body: some View {
            let extraPadding =
                isAnimating
                ? DisclosureCurtainMetrics.extraRowVerticalPadding(
                    progress: progress, rowCount: rowCount, rowUnit: ListRowMetrics.minHeight,
                    reduceMotion: reduceMotion)
                : 0
            let opacity =
                isAnimating
                ? DisclosureCurtainMetrics.opacity(progress: progress, reduceMotion: reduceMotion)
                : 1
            let clipMode: DisclosureCurtainClipShape.Mode =
                if isAnimating && !reduceMotion {
                    .clipped
                } else if isAnimating && reduceMotion && !isExpanded {
                    .reduceMotionCollapsing(expandedHeight: expandedHeight)
                } else {
                    .resting
                }
            DisclosureCurtainLayout(
                progress: isAnimating ? progress : 1, isExpanded: isExpanded, reduceMotion: reduceMotion,
                perfProbe: perfProbe
            ) {
                content
            }
            .onGeometryChange(for: CGFloat.self) {
                $0.size.height
            } action: { height in
                if isExpanded && !isAnimating {
                    expandedHeight = height
                }
            }
            .environment(\.listRowCurtainExtraVerticalPadding, extraPadding)
            // SwiftUI gives a group's content the automatic style again (measured on iOS 26: a branch inside a branch
            // drew the system's chevron), so the style passes itself on to the groups inside.
            .disclosureGroupStyle(style)
            .transaction { transaction in
                if isAnimating {
                    transaction.animation = nil
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipShape(DisclosureCurtainClipShape(mode: clipMode, outset: .space100))
            .opacity(opacity)
            .allowsHitTesting(isExpanded)
            .accessibilityHidden(!isExpanded)
            .onAppear {
                triggerReadyIfNeeded(for: generation)
            }
            .onChange(of: generation) { _, current in
                triggerReadyIfNeeded(for: current)
            }
        }

        private func triggerReadyIfNeeded(for current: UInt64) {
            guard animatedGeneration != current else { return }
            animatedGeneration = current
            onReadyToAnimate(current)
        }
    }

    /// Clips the curtain strictly while normal-motion fold/unfold animation is running; leaves resting content
    /// unclipped with a bounded outset (preserving `.insertionMark` and macOS `.focusEffect` rings) and lets Reduce
    /// Motion collapses fade out in place over their measured resting height after layout height jumps to 0.
    private struct DisclosureCurtainClipShape: Shape {
        enum Mode {
            case clipped
            case resting
            case reduceMotionCollapsing(expandedHeight: CGFloat)
        }

        let mode: Mode
        let outset: CGFloat

        func path(in rect: CGRect) -> Path {
            switch mode {
            case .clipped:
                return Path(rect)
            case .resting:
                return Path(rect.insetBy(dx: -outset, dy: -outset))
            case .reduceMotionCollapsing(let expandedHeight):
                let height = max(rect.height, expandedHeight)
                return Path(
                    CGRect(
                        x: rect.minX - outset,
                        y: rect.minY - outset,
                        width: rect.width + outset * 2,
                        height: height + outset * 2))
            }
        }
    }

    /// Lays out `Disclosure`'s subviews vertically with guide-safe top-down pull travel (`DisclosureCurtainMetrics`).
    /// Caches subview measurements by proposed width across `sizeThatFits` and `placeSubviews` so nested
    /// `DisclosureGroup`s stay `O(D)` linear instead of re-walking subtrees exponentially.
    private struct DisclosureCurtainLayout: Layout {
        let progress: CGFloat
        let isExpanded: Bool
        let reduceMotion: Bool
        var perfProbe: DisclosurePerfProbe? = nil

        struct Measurement {
            var rowHeights: [CGFloat]
            var maxWidth: CGFloat
        }

        struct Cache {
            var unspecified: Measurement? = nil
            var finiteWidth: CGFloat? = nil
            var finite: Measurement? = nil
        }

        func makeCache(subviews: Subviews) -> Cache { Cache() }

        func updateCache(_ cache: inout Cache, subviews: Subviews) {
            cache = Cache()
        }

        private func measure(_ width: CGFloat?, _ subviews: Subviews, _ cache: inout Cache) -> Measurement {
            if let width {
                if cache.finiteWidth == width, let cached = cache.finite {
                    return cached
                }
            } else if let cached = cache.unspecified {
                return cached
            }
            perfProbe?.recordCurtainMeasurement()
            let proposal = ProposedViewSize(width: width, height: nil)
            var rowHeights: [CGFloat] = []
            rowHeights.reserveCapacity(subviews.count)
            var maxWidth: CGFloat = 0
            for subview in subviews {
                let size = subview.sizeThatFits(proposal)
                rowHeights.append(size.height)
                maxWidth = max(maxWidth, size.width)
            }
            let result = Measurement(rowHeights: rowHeights, maxWidth: maxWidth)
            if let width {
                cache.finiteWidth = width
                cache.finite = result
            } else {
                cache.unspecified = result
            }
            return result
        }

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
            let proposedWidth = proposal.width.flatMap { $0.isFinite ? $0 : nil }
            let measured = measure(proposedWidth, subviews, &cache)
            let metrics = DisclosureCurtainMetrics.layout(
                rowHeights: measured.rowHeights, progress: progress, isExpanded: isExpanded, reduceMotion: reduceMotion)
            return CGSize(width: proposedWidth ?? measured.maxWidth, height: metrics.height)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
            let measured = measure(bounds.width, subviews, &cache)
            let metrics = DisclosureCurtainMetrics.layout(
                rowHeights: measured.rowHeights, progress: progress, isExpanded: isExpanded, reduceMotion: reduceMotion)
            for (index, subview) in subviews.enumerated() {
                subview.place(
                    at: CGPoint(x: bounds.minX, y: bounds.minY + metrics.rowOffsetsY[index]),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: bounds.width, height: measured.rowHeights[index]))
            }
        }
    }

    /// The chevron's cell: a system Button that toggles the group, its look `DisclosureCellLook`, and the system's own
    /// DisclosureGroup that assistive technology meets in its place.
    struct DisclosureCell<Label: View>: View {
        let isExpanded: Binding<Bool>
        var toggleSource: DisclosureToggleSource? = nil
        @ViewBuilder let label: Label

        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.layoutDirection) private var layoutDirection
        @Environment(\.disclosureToggleObserver) private var toggleObserver
        @Environment(\.listRowDisclosureCellName) private var rowTitle
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            Button {
                toggle(to: !isExpanded.wrappedValue)
            } label: {
                DisclosureChevron(
                    expanded: isExpanded.wrappedValue, turns: DisclosureMotion(reduceMotion: reduceMotion).turns)
            }
            .buttonStyle(DisclosureCellLook())
            .preference(key: DisclosureCellsDrawn.self, value: 1)
            .preference(key: DisclosureCellsEnabled.self, value: isEnabled ? 1 : 0)
            #if os(macOS)
                // An outline's disclosure triangle: Right expands and Left collapses, mirrored right to left.
                .onMoveCommand { direction in
                    let forward: MoveCommandDirection = layoutDirection == .rightToLeft ? .left : .right
                    let backward: MoveCommandDirection = layoutDirection == .rightToLeft ? .right : .left
                    if direction == forward, !isExpanded.wrappedValue { toggle(to: true) }
                    if direction == backward, isExpanded.wrappedValue { toggle(to: false) }
                }
            #endif
            .accessibilityRepresentation {
                DisclosureCellFrame {
                    #if os(macOS)
                        // The system's own style, not westron's, which the environment still holds here: an outline's
                        // disclosure triangle, its value 1 expanded and 0 collapsed, named by the product's label. Its
                        // activation toggles through the cell's own path, in the cell's motion.
                        DisclosureGroup(
                            isExpanded: Binding(get: { isExpanded.wrappedValue }, set: { toggle(to: $0) })
                        ) {
                            EmptyView()
                        } label: {
                            // macOS gives the element its label's frame, and a text's is its words': the label is one
                            // element as large as the cell, so that the disclosure stands where the cell takes a press.
                            ZStack {
                                Color.clear
                                name
                            }
                            .accessibilityElement(children: .combine)
                        }
                        .disclosureGroupStyle(.automatic)
                        // Inside a ListRow, the cell is drawn again in the row's own representation, where the system
                        // disclosure splits into an unnamed triangle around a named one and loses its press (measured
                        // with AXPress on macOS 26): the group is one element, its label merged in, and the press is
                        // the cell's own action.
                        .accessibilityElement(children: .combine)
                        .accessibilityAction { toggle(to: !isExpanded.wrappedValue) }
                    #else
                        // On iOS the system's DisclosureGroup is a button named by its label (measured with XCUITest on
                        // iOS 26), and inside a representation it loses the button, so the cell is the system's button
                        // on the same label. Its state, which the system's own may carry in a status SwiftUI does not
                        // offer, is its value, read after its name, as Button's loading is: "Projects, Expanded, button".
                        Button {
                            toggle(to: !isExpanded.wrappedValue)
                        } label: {
                            name
                        }
                        .buttonStyle(.automatic)
                        // As on macOS, where a press inside a ListRow's representation was lost (not measured on iOS,
                        // where VoiceOver's activation could not be sent): the press is the cell's own action.
                        .accessibilityAction { toggle(to: !isExpanded.wrappedValue) }
                        .accessibilityValue(
                            isExpanded.wrappedValue
                                ? Text(
                                    "Expanded", bundle: .module,
                                    comment: "A disclosure's state while its content shows: its accessibility value.")
                                : Text(
                                    "Collapsed", bundle: .module,
                                    comment:
                                        "A disclosure's state while its content is folded: its accessibility value."))
                    #endif
                }
            }
        }

        /// What names the disclosure: the row's title when a ListRow draws the cell, else the group's label.
        @ViewBuilder private var name: some View {
            if let rowTitle {
                rowTitle
            } else {
                label
            }
        }

        private func toggle(to expanded: Bool) {
            toggleSource?.cellInitiated = true
            withAnimation(DisclosureMotion(reduceMotion: reduceMotion).toggle(expanding: expanded)) {
                isExpanded.wrappedValue = expanded
            }
            if isExpanded.wrappedValue != expanded {
                toggleSource?.cellInitiated = false
            }
            toggleObserver?(expanded)
        }
    }

    /// Lays the representation out in exactly the cell's frame, so that assistive technology and a UI test meet the
    /// disclosure where the chevron is drawn: a label wider than the cell, a ListRow, would otherwise set its frame.
    private struct DisclosureCellFrame: Layout {
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            proposal.replacingUnspecifiedDimensions()
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            for subview in subviews {
                subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
            }
        }
    }

    /// The header: the label's views in a row on their first text baseline, as an `HStack` with no spacing lays them,
    /// and last a hidden copy of the cell, whose width the header keeps at its trailing end unless a label view is a
    /// ListRow that took the cell: `ListRowTakesDisclosureCell`, read in the same layout pass, or `labelTookCell`, the
    /// row's preference an update later, for a row whose layout value a product's modifier hides (`onGeometryChange`
    /// does, measured). The real cell is drawn over that place (`DisclosureBody`). The header's first text baseline is
    /// the line they share.
    private struct DisclosureHeaderLayout: Layout {
        let labelTookCell: Bool

        struct Cache {
            var hasMeasured = false
            var measuredWidth: CGFloat? = nil
            var totalWidth: CGFloat = 0
            var sizes: [CGSize] = []
            var baselines: [CGFloat] = []
            var baseline: CGFloat = 0
            var height: CGFloat = 0
        }

        func makeCache(subviews: Subviews) -> Cache { Cache() }

        func updateCache(_ cache: inout Cache, subviews: Subviews) {
            cache = Cache()
        }

        /// The sizes of the label's views and of the cell at `width`, the cell's kept only when no label view took it.
        private func measure(_ width: CGFloat?, _ subviews: Subviews, _ cache: inout Cache) -> CGFloat {
            if cache.hasMeasured && cache.measuredWidth == width {
                return cache.totalWidth
            }
            guard let cellView = subviews.last else {
                cache.hasMeasured = true
                cache.measuredWidth = width
                cache.totalWidth = 0
                cache.sizes = []
                cache.baselines = []
                cache.baseline = 0
                cache.height = 0
                return 0
            }
            let labelViews = subviews.dropLast()
            let taken = labelTookCell || labelViews.contains { $0[ListRowTakesDisclosureCell.self] }
            let cellDimensions = taken ? nil : cellView.dimensions(in: .unspecified)
            let cellSize = cellDimensions.map { CGSize(width: $0.width, height: $0.height) } ?? .zero
            var remaining = width.map { max($0 - cellSize.width, 0) }
            var sizes: [CGSize] = []
            sizes.reserveCapacity(subviews.count)
            var baselines: [CGFloat] = []
            baselines.reserveCapacity(subviews.count)
            var totalWidth: CGFloat = 0
            for view in labelViews {
                let proposal = ProposedViewSize(width: remaining, height: nil)
                let dimensions = view.dimensions(in: proposal)
                let size = CGSize(width: dimensions.width, height: dimensions.height)
                sizes.append(size)
                baselines.append(dimensions[VerticalAlignment.firstTextBaseline])
                totalWidth += size.width
                remaining = remaining.map { max($0 - size.width, 0) }
            }
            sizes.append(cellSize)
            baselines.append(cellDimensions?[VerticalAlignment.firstTextBaseline] ?? 0)
            totalWidth += cellSize.width
            let baseline = baselines.max() ?? 0
            var maxHeight: CGFloat = 0
            for index in sizes.indices {
                maxHeight = max(maxHeight, baseline - baselines[index] + sizes[index].height)
            }
            cache.hasMeasured = true
            cache.measuredWidth = width
            cache.totalWidth = totalWidth
            cache.sizes = sizes
            cache.baselines = baselines
            cache.baseline = baseline
            cache.height = maxHeight
            return totalWidth
        }

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
            let width = measure(proposal.width, subviews, &cache)
            return CGSize(width: proposal.width ?? width, height: cache.height)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
            _ = measure(bounds.width, subviews, &cache)
            var x = bounds.minX
            for (index, view) in subviews.enumerated() {
                let size = cache.sizes[index]
                // The cell stands at the trailing end, the label's views from the leading one.
                if index == subviews.count - 1 { x = bounds.maxX - size.width }
                view.place(
                    at: CGPoint(x: x, y: bounds.minY + cache.baseline - cache.baselines[index]),
                    proposal: ProposedViewSize(size))
                x += size.width
            }
        }

        func explicitAlignment(
            of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
            cache: inout Cache
        ) -> CGFloat? {
            guard guide == .firstTextBaseline else { return nil }
            _ = measure(bounds.width, subviews, &cache)
            return bounds.minY + cache.baseline
        }
    }

    /// The registry's chevron, pointing down while expanded and to the trailing side while collapsed, turning between
    /// them in the toggle's transaction unless Reduce Motion is on; decorative, as the disclosure announces its value.
    private struct DisclosureChevron: View {
        let expanded: Bool
        let turns: Bool

        @Environment(\.layoutDirection) private var layoutDirection

        var body: some View {
            Image(Westron.Icon.chevron)
                .imageScale(DisclosureMetrics.chevronScale)
                .rotationEffect(DisclosureMetrics.angle(expanded: expanded, layoutDirection: layoutDirection))
                .transaction { transaction in
                    if !turns { transaction.animation = nil }
                }
                .modifier(DecorativeGlyph())
        }
    }

    /// Draws the cell from its tokens, in the states the system and the catalog report.
    private struct DisclosureCellLook: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            DisclosureCellBody(label: configuration.label, isPressed: configuration.isPressed)
        }
    }

    private struct DisclosureCellBody<Label: View>: View {
        let label: Label
        let isPressed: Bool

        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize
        @Environment(\.forcedDisclosureStates) private var forcedStates
        @Environment(\.disclosureHoverObserver) private var hoverObserver
        @State private var isHovered = false

        var body: some View {
            DisclosureCellFace(
                label: label, isPressed: isPressed, isHovered: isHovered, isFocused: isFocused, isEnabled: isEnabled,
                forcedStates: forcedStates,
                onHover: { hovering in isHovered = hovering && DisclosureState.hover.isEntered }
            )
            // The cell stops growing with the text where a ListRow's structure stops, so that a leaf's empty cell keeps
            // the branch's width (`DisclosureMetrics.structureLimit`).
            .environment(\.dynamicTypeSize, min(dynamicTypeSize, DisclosureMetrics.structureLimit))
            // A disabled view may receive no hover events, as Chip's style says.
            .onChange(of: isEnabled) { _, enabled in
                if !enabled { isHovered = false }
            }
            // The catalog's readout of hover (`onDisclosureHover`); nil in a product.
            .onChange(of: isHovered) { _, hovered in
                hoverObserver?(hovered)
            }
        }
    }

    /// The circle and the chevron in the cell, at the capped text size.
    private struct DisclosureCellFace<Label: View>: View {
        let label: Label
        let isPressed: Bool
        let isHovered: Bool
        let isFocused: Bool
        let isEnabled: Bool
        let forcedStates: Set<DisclosureState>
        let onHover: (Bool) -> Void

        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @ScaledMetric(relativeTo: DisclosureMetrics.textStyle) private var diameter = CGFloat(
            DisclosureMetrics.indicatorSize)

        /// Whether the cell is in a state of its contract, read where the system keeps it, or forced by the catalog
        /// (`forcedDisclosureStates`). The switch is exhaustive over the generated `DisclosureState`, so a state added to
        /// or renamed in the contract fails the build here until the style follows it. `expanded` is the chevron's
        /// direction, not a token: the cell's resting visual tokens do not change with it.
        private func isIn(_ state: DisclosureState) -> Bool {
            guard state.isEntered else { return false }
            if forcedStates.contains(state) { return true }
            switch state {
            case .expanded: return false
            case .hover: return isHovered
            case .focus: return isFocused
            case .pressed: return isPressed
            case .disabled: return !isEnabled
            }
        }

        var body: some View {
            let states = Set(DisclosureState.allCases.filter(isIn))
            let effective = DisclosureTokens.effective(states)
            let tokens = DisclosureTokens(states: states)
            let motion = DisclosureMotion(reduceMotion: reduceMotion)
            let scalesDown = DisclosureTokens.scalesDown(states: states)
            let shape = Circle()

            label
                .foregroundStyle(tokens.chevron)
                .frame(width: diameter, height: diameter)
                .background {
                    ZStack {
                        if let indicator = tokens.indicator {
                            shape.fill(indicator)
                        }
                    }
                    // The tint of a press in `motion.press`; of the pointer in `motion.fade`.
                    .animation(motion.hover, value: effective.contains(.hover))
                    .animation(motion.press, value: effective.contains(.pressed))
                }
                .modifier(DisclosureHover(diameter: diameter, onHover: onHover))
                // The accessibility shape is the drawn circle, not the hit area around it.
                .contentShape(.accessibility, shape)
                #if os(macOS)
                    // The system's focus ring follows the drawn circle, not the hit area around it.
                    .contentShape(.focusEffect, shape)
                #endif
                // Only here: a ListRow that draws the cell does not dim it (the ListRow contract's disabled).
                .opacity(tokens.opacity.map(Double.init) ?? 1)
                // The press's motion reaches the scale alone, never the chevron's turn when a press ends in the update
                // that folds the group.
                .animation(motion.press) { $0.scaleEffect(motion.scale(pressed: scalesDown)) }
                // The hit area: at least size.target.minimum high and across, laid out, every point of it taking the
                // press, so that the cell never hands its presses to the label beside it nor takes the label's.
                .frame(minWidth: DisclosureMetrics.minimumHitSide, minHeight: DisclosureMetrics.minimumHitSide)
                .contentShape(Rectangle())
        }
    }

    /// Tracks the pointer over the drawn circle, not over the hit area around it nor the corners of the circle's frame,
    /// as `ShapeHover` tracks Chip's and Button's capsules: `onHover` reports the whole frame whatever the content shape.
    private struct DisclosureHover: ViewModifier {
        let diameter: CGFloat
        let onHover: (Bool) -> Void

        func body(content: Content) -> some View {
            content
                .onContinuousHover(coordinateSpace: .local) { phase in
                    switch phase {
                    case .active(let location):
                        let frame = CGRect(origin: .zero, size: CGSize(width: diameter, height: diameter))
                        onHover(Circle().path(in: frame).contains(location))
                    case .ended:
                        onHover(false)
                    }
                }
        }
    }

    // MARK: - Leaf alignment

    extension View {
        /// Lines the leaves of a tree up with its branches: every westron ListRow below that is no Disclosure's label
        /// keeps the chevron's cell empty, the same frame after the same gap as a branch's, so that the trailing slots
        /// stand in one column (the contract's `context`, alignsLeaves). Set it once on the tree; off by default.
        ///
        ///     LazyVStack(spacing: 0) {
        ///         ForEach(roots) { Branch(node: $0) }
        ///     }
        ///     .disclosureGroupStyle(.chevron)
        ///     .disclosureAlignsLeaves()
        ///
        /// - Parameter alignsLeaves: Whether the leaves keep the empty cell; `false` turns it off for a subtree.
        public func disclosureAlignsLeaves(_ alignsLeaves: Bool = true) -> some View {
            environment(\.listRowLeafCell, alignsLeaves ? AnyView(DisclosureLeafCell()) : nil)
        }
    }

    /// A leaf's empty cell: a lightweight non-interactive spacer at the chevron cell's exact capped width, height, and
    /// text baseline, with no button, hover tracking, accessibility representation, or preference overhead.
    private struct DisclosureLeafCell: View {
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize

        var body: some View {
            DisclosureLeafCellSpacer()
                .environment(\.dynamicTypeSize, min(dynamicTypeSize, DisclosureMetrics.structureLimit))
                .allowsHitTesting(false)
                // `DecorativeGlyph`: hides the hidden baseline glyph completely on iOS across lists and lazy stacks
                // (#151).
                .modifier(DecorativeGlyph())
        }
    }

    private struct DisclosureLeafCellSpacer: View {
        @ScaledMetric(relativeTo: DisclosureMetrics.textStyle) private var diameter = CGFloat(
            DisclosureMetrics.indicatorSize)

        var body: some View {
            let side = max(diameter, DisclosureMetrics.minimumHitSide)
            Image(Westron.Icon.chevron)
                .imageScale(DisclosureMetrics.chevronScale)
                .hidden()
                .frame(width: side, height: side)
        }
    }

    /// Counts uncached `DisclosureCurtainLayout` measurement passes for performance regression tests. Internal; nil
    /// everywhere outside tests.
    final class DisclosurePerfProbe: @unchecked Sendable {
        private(set) var curtainMeasurements = 0

        func recordCurtainMeasurement() {
            curtainMeasurements += 1
        }

        func reset() {
            curtainMeasurements = 0
        }
    }

    extension EnvironmentValues {
        /// Performance counter probe a test hands `Disclosure`; nil everywhere else.
        @Entry var disclosurePerfProbe: DisclosurePerfProbe? = nil
    }

    /// How many chevron cells a view draws enabled, the hidden copies left out: what the unit tests read to see that a
    /// cell takes its group's enabled state, not its label's (DisclosureStyleTests). Package-internal.
    struct DisclosureCellsEnabled: PreferenceKey {
        static let defaultValue = 0
        static func reduce(value: inout Int, nextValue: () -> Int) {
            value += nextValue()
        }
    }

    /// How many chevron cells a view draws, the hidden copies left out: what the unit tests read to catch a second
    /// cell beside a ListRow label in any update (DisclosureStyleTests). Package-internal.
    struct DisclosureCellsDrawn: PreferenceKey {
        static let defaultValue = 0
        static func reduce(value: inout Int, nextValue: () -> Int) {
            value += nextValue()
        }
    }
#endif
