// Hand-written. Sideways-scrolling deep tree support for ListRow (spec/components/list-row/decisions/0004, #313):
// `.listRowPinsTrailing(_:)` lets titles take their natural width below the accessibility text sizes so deep branches
// widen a horizontal ScrollView, while keeping each row's trailing slot and Disclosure chevron (or empty leaf cell)
// pinned at the visible inline-end edge of the scroll viewport.

import Foundation
import Observation
import SwiftUI

extension EnvironmentValues {
    /// Whether ListRows in this subtree widen horizontally for deep trees and pin their trailing slot and Disclosure
    /// chevron (or empty leaf cell) at the visible inline-end edge of an enclosing scroll view
    /// (`listRowPinsTrailing(_:)`).
    @Entry var listRowPinsTrailing = false

    /// Container-level horizontal scroll-pin context installed by `.listRowPinsTrailing()`, shared by every row in the
    /// subtree so horizontal scroll bounds are observed once per tree instead of once per row. Package-internal.
    @Entry var listRowPinContext: ListRowPinContext? = nil

    /// Performance counter probe a test hands `ListRow`; nil everywhere else.
    @Entry var listRowPerfProbe: ListRowPerfProbe? = nil
}

/// Counts `ListRowBody` evaluations and `ListRowPinnedRowLayout.sizeThatFits` calls for performance regression tests.
/// Internal; nil everywhere outside tests.
final class ListRowPerfProbe: @unchecked Sendable {
    private(set) var bodyEvaluations = 0
    private(set) var pinnedLayoutSizeThatFits = 0

    func recordBodyEvaluation() {
        bodyEvaluations += 1
    }

    func recordPinnedLayoutSizeThatFits() {
        pinnedLayoutSizeThatFits += 1
    }

    func reset() {
        bodyEvaluations = 0
        pinnedLayoutSizeThatFits = 0
    }
}

extension View {
    /// Pins each ListRow's trailing slot and Disclosure chevron (or empty leaf cell) to the visible inline-end edge of
    /// an enclosing horizontal scroll view, letting titles take their natural width below the accessibility text sizes
    /// so deep branches widen the tree horizontally (the contract's `context`, `pinsTrailing`).
    ///
    ///     ScrollView([.horizontal, .vertical]) {
    ///         LazyVStack(alignment: .leading, spacing: 0) {
    ///             ForEach(roots) { Branch(node: $0) }
    ///         }
    ///         .disclosureGroupStyle(.chevron)
    ///         .disclosureAlignsLeaves()
    ///         .listRowPinsTrailing()
    ///     }
    ///
    /// Off by default, so rows keep end-truncation outside horizontal trees. At the accessibility text sizes the
    /// trailing slot still stacks under the title so text wraps normally.
    ///
    /// - Parameter pinsTrailing: Whether rows widen and pin their trailing end; `false` turns it off for a subtree.
    public func listRowPinsTrailing(_ pinsTrailing: Bool = true) -> some View {
        modifier(ListRowPinsTrailingModifier(pinsTrailing: pinsTrailing))
    }
}

/// Container-level horizontal scroll state shared across every `ListRow` under `.listRowPinsTrailing()`.
///
/// Scroll-varying bounds (`visibleMinX`, `visibleMaxX`) are written only when the horizontal bounds actually change
/// (pure vertical scrolling produces zero `@Observable` mutations), and scroll-invariant dimensions (`viewportWidth`,
/// `containerWidth`) are stored separately so mask-gating modifiers never re-evaluate during horizontal scroll.
@MainActor
@Observable
final class ListRowPinContext {
    /// Unique coordinate space identifier for this `.listRowPinsTrailing()` container so each row measures its static
    /// horizontal span `(minX, width)` inside the container without reacting to scroll movement.
    @ObservationIgnored let spaceID = UUID()

    /// Visible horizontal bounds of the enclosing scroll view in this container's coordinate space, or `nil` outside a
    /// scroll view.
    private(set) var visibleMinX: CGFloat? = nil
    private(set) var visibleMaxX: CGFloat? = nil

    /// Visible viewport width of the enclosing scroll view, or `nil` outside a scroll view; scroll-invariant.
    private(set) var viewportWidth: CGFloat? = nil

    /// Width of the `.listRowPinsTrailing()` container itself; scroll-invariant.
    private(set) var containerWidth: CGFloat = 0

    /// Tolerance for floating-point jitter in `bounds.width` across display scales.
    private static let viewportWidthTolerance: Double = 0.01

    func update(visibleMinX: CGFloat?, visibleMaxX: CGFloat?, viewportWidth: CGFloat?, containerWidth: CGFloat) {
        if self.visibleMinX != visibleMinX {
            self.visibleMinX = visibleMinX
        }
        if self.visibleMaxX != visibleMaxX {
            self.visibleMaxX = visibleMaxX
        }
        let viewportChanged: Bool =
            switch (self.viewportWidth, viewportWidth) {
            case (nil, nil): false
            case (let current?, let next?): abs(Double(current - next)) > Self.viewportWidthTolerance
            default: true
            }
        if viewportChanged {
            self.viewportWidth = viewportWidth
        }
        if self.containerWidth != containerWidth {
            self.containerWidth = containerWidth
        }
    }
}

/// Horizontal-only snapshot read by `.listRowPinsTrailing()`'s container `onGeometryChange`: intentionally omits
/// `minY`/`maxY` so pure vertical scrolling compares equal and never invokes the update action.
private struct ListRowContainerHorizontalBounds: Equatable, Sendable {
    let visibleMinX: CGFloat?
    let visibleMaxX: CGFloat?
    let viewportWidth: CGFloat?
    let containerWidth: CGFloat
}

/// Installs the single container-level coordinate space and horizontal scroll observer for `.listRowPinsTrailing()`.
@MainActor
private struct ListRowPinsTrailingModifier: ViewModifier {
    let pinsTrailing: Bool
    @State private var context = ListRowPinContext()

    @ViewBuilder func body(content: Content) -> some View {
        if pinsTrailing {
            content
                .environment(\.listRowPinsTrailing, true)
                .environment(\.listRowPinContext, context)
                .coordinateSpace(.named(context.spaceID))
                .onGeometryChange(for: ListRowContainerHorizontalBounds.self) { proxy in
                    let visible = proxy.bounds(of: .scrollView)
                    return ListRowContainerHorizontalBounds(
                        visibleMinX: visible?.minX,
                        visibleMaxX: visible?.maxX,
                        viewportWidth: visible?.width,
                        containerWidth: proxy.size.width)
                } action: { bounds in
                    context.update(
                        visibleMinX: bounds.visibleMinX,
                        visibleMaxX: bounds.visibleMaxX,
                        viewportWidth: bounds.viewportWidth,
                        containerWidth: bounds.containerWidth)
                }
        } else {
            content
                .environment(\.listRowPinsTrailing, false)
                .environment(\.listRowPinContext, nil)
        }
    }
}

/// Fallback for a `ListRow` that sees `listRowPinsTrailing == true` without an enclosing `ListRowPinContext`: installs
/// a row-scoped `ListRowPinsTrailingModifier` on demand, and is a no-op when a container context is already present.
struct ListRowEnsurePinContext: ViewModifier {
    @Environment(\.listRowPinContext) private var pinContext

    @ViewBuilder func body(content: Content) -> some View {
        if pinContext != nil {
            content
        } else {
            content.modifier(ListRowPinsTrailingModifier(pinsTrailing: true))
        }
    }
}

/// A row's static horizontal span inside its enclosing `.listRowPinsTrailing()` container's coordinate space. Because
/// the container scrolls with its rows, `minX` and `width` do not change during vertical or horizontal scrolling.
struct ListRowHorizontalSpan: Equatable, Sendable {
    var minX: CGFloat = 0
    var width: CGFloat = 0
}

/// Measures a row's static horizontal span `(minX, width)` inside `pinContext.spaceID` without observing any
/// scroll-varying properties of `ListRowPinContext`.
struct ListRowPinnedSpanReader: ViewModifier {
    @Environment(\.listRowPinContext) private var pinContext
    @Binding var rowSpan: ListRowHorizontalSpan

    @ViewBuilder func body(content: Content) -> some View {
        if let pinContext {
            content.onGeometryChange(for: ListRowHorizontalSpan.self) { proxy in
                let frame = proxy.frame(in: .named(pinContext.spaceID))
                return ListRowHorizontalSpan(minX: frame.minX, width: frame.width)
            } action: { span in
                rowSpan = span
            }
        } else {
            content
        }
    }
}

/// Pure calculation of how far inward from a row's trailing edge the trailing cluster shifts to stay at the visible
/// inline-end edge, and where the scrolling content fades clear of it.
struct ListRowPinning: Equatable, Sendable {
    /// Distance from the row's trailing edge toward its leading edge (>= 0).
    let shift: CGFloat
    /// Distance from the row's leading edge where the pinned trailing cluster begins (including its leading gap).
    let clusterStart: CGFloat
    /// Whether the trailing cluster has shifted inward over the scrolling content.
    var isPinned: Bool { shift > 0 }

    /// Resolves the row's visible inline-end edge from the container's visible horizontal scroll bounds and the row's
    /// static horizontal span inside that container, accounting for any horizontal padding inside
    /// `.listRowPinsTrailing()` in both LTR and RTL.
    static func visibleInlineEnd(
        containerVisibleMinX: CGFloat?, containerVisibleMaxX: CGFloat?, rowMinX: CGFloat, rowWidth: CGFloat,
        layoutDirection: LayoutDirection
    ) -> CGFloat? {
        guard let containerVisibleMinX, let containerVisibleMaxX else { return nil }
        if layoutDirection == .rightToLeft {
            let localVisibleMinX = containerVisibleMinX - rowMinX
            return rowWidth - localVisibleMinX
        } else {
            return containerVisibleMaxX - rowMinX
        }
    }

    /// Resolves the row's resting (minimum) visible inline-end edge at scroll offset 0 from scroll-invariant container
    /// and viewport widths, or `nil` when outside a scroll view or when the container fits inside the viewport.
    static func minVisibleInlineEnd(
        containerWidth: CGFloat, viewportWidth: CGFloat?, rowMinX: CGFloat, rowWidth: CGFloat,
        layoutDirection: LayoutDirection
    ) -> CGFloat? {
        guard let viewportWidth, viewportWidth > 0, containerWidth > viewportWidth else { return nil }
        if layoutDirection == .rightToLeft {
            let leadingContainerPadding = max(0, containerWidth - rowMinX - rowWidth)
            return viewportWidth - leadingContainerPadding
        } else {
            return viewportWidth - rowMinX
        }
    }

    /// Resolves the pinned placement clamped so the cluster never moves past the row's trailing edge or over the
    /// leading slot.
    static func resolve(
        rowWidth: CGFloat, visibleInlineEnd: CGFloat?, leadingEnd: CGFloat, trailingClusterWidth: CGFloat
    ) -> ListRowPinning {
        guard rowWidth > 0, trailingClusterWidth > 0, let visibleInlineEnd else {
            return ListRowPinning(shift: 0, clusterStart: max(0, rowWidth - trailingClusterWidth))
        }
        let minEnd = min(rowWidth, leadingEnd + trailingClusterWidth)
        let pinnedEnd = min(rowWidth, max(minEnd, visibleInlineEnd))
        let shift = max(0, rowWidth - pinnedEnd)
        let clusterStart = max(0, pinnedEnd - trailingClusterWidth)
        return ListRowPinning(shift: shift, clusterStart: clusterStart)
    }

    /// Analytical alpha (in `0...1`) matching `ListRowPinnedMask`'s linear fade ramp at `distanceFromLeading` from the
    /// row's inline-start edge (symmetric for LTR and RTL).
    static func maskAlpha(at distanceFromLeading: CGFloat, pinning: ListRowPinning, fadeWidth: CGFloat) -> Double {
        guard pinning.isPinned else { return 1 }
        if distanceFromLeading >= pinning.clusterStart { return 0 }
        let fadeStart = pinning.clusterStart - fadeWidth
        if distanceFromLeading <= fadeStart { return 1 }
        guard fadeWidth > 0 else { return 0 }
        return Double(max(0, min(1, (pinning.clusterStart - distanceFromLeading) / fadeWidth)))
    }

    /// Whether scrolling content ending at `naturalContentEnd` from the row's leading edge intersects the fade zone
    /// (`clusterStart - fadeWidth ...`) while the trailing cluster is pinned.
    static func needsContentMask(
        pinning: ListRowPinning, naturalContentEnd: CGFloat, fadeWidth: CGFloat
    ) -> Bool {
        pinning.isPinned && naturalContentEnd > pinning.clusterStart - fadeWidth
    }
}

/// Leaf modifier that shifts only the trailing cluster inward via `.offset(x:)` as horizontal scroll changes, leaving
/// `ListRowBody`, `ListRowContent`, and `ListRowPinnedRowLayout` untouched while keeping SwiftUI hit-testing and
/// `GeometryProxy` frames at the exact pinned coordinates.
struct ListRowPinnedTrailingShift: ViewModifier {
    let rowSpan: ListRowHorizontalSpan
    let leadingEnd: CGFloat
    let trailingClusterWidth: CGFloat

    @Environment(\.listRowPinContext) private var pinContext
    @Environment(\.layoutDirection) private var layoutDirection

    func body(content: Content) -> some View {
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
        let xOffset = layoutDirection == .rightToLeft ? pinning.shift : -pinning.shift
        return content.offset(x: xOffset)
    }
}

/// Leaf modifier on the natural-width words block that gates `.mask` using scroll-invariant dimensions so shallow rows,
/// non-overflowing trees, and accessibility representations never attach an offscreen `.mask` pass, while deep rows
/// keep a stable view identity across horizontal scroll.
struct ListRowPinnedWordsMaskGate: ViewModifier {
    let isDrawn: Bool
    let rowSpan: ListRowHorizontalSpan
    let leadingEnd: CGFloat
    let wordsWidth: CGFloat?
    let trailingClusterWidth: CGFloat
    let fadeWidth: CGFloat

    @Environment(\.listRowPinContext) private var pinContext
    @Environment(\.layoutDirection) private var layoutDirection

    @ViewBuilder func body(content: Content) -> some View {
        if isDrawn, let pinContext, let wordsWidth, wordsWidth > 0, trailingClusterWidth > 0, rowSpan.width > 0,
            let minVisibleEnd = ListRowPinning.minVisibleInlineEnd(
                containerWidth: pinContext.containerWidth,
                viewportWidth: pinContext.viewportWidth,
                rowMinX: rowSpan.minX,
                rowWidth: rowSpan.width,
                layoutDirection: layoutDirection)
        {
            let minPinning = ListRowPinning.resolve(
                rowWidth: rowSpan.width,
                visibleInlineEnd: minVisibleEnd,
                leadingEnd: leadingEnd,
                trailingClusterWidth: trailingClusterWidth)
            if ListRowPinning.needsContentMask(
                pinning: minPinning, naturalContentEnd: leadingEnd + wordsWidth, fadeWidth: fadeWidth)
            {
                content.mask {
                    ListRowPinnedWordsMask(
                        rowSpan: rowSpan,
                        leadingEnd: leadingEnd,
                        wordsWidth: wordsWidth,
                        trailingClusterWidth: trailingClusterWidth,
                        fadeWidth: fadeWidth)
                }
            } else {
                content
            }
        } else {
            content
        }
    }
}

/// Leaf mask view mounted only on deep rows that intersect the fade zone: reads scroll-varying `visibleMinX`/`visibleMaxX`
/// inside `.mask` so updating gradient stops during horizontal scroll never invalidates row layout.
private struct ListRowPinnedWordsMask: View {
    let rowSpan: ListRowHorizontalSpan
    let leadingEnd: CGFloat
    let wordsWidth: CGFloat
    let trailingClusterWidth: CGFloat
    let fadeWidth: CGFloat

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
        ListRowPinnedMask(
            pinning: pinning,
            contentStart: leadingEnd,
            contentWidth: wordsWidth,
            fadeWidth: fadeWidth)
    }
}

/// Lays out a ListRow when `pinsTrailing` is on below the accessibility text sizes: subview 0 is the scrolling track
/// (leading slot and natural-width words) expanded to the row's full width; optional subview 1 is the trailing cluster
/// (trailing slot and Disclosure chevron or empty leaf cell), placed once at the row's natural trailing edge and
/// aligned on the first text baseline while `ListRowPinnedTrailingShift` offsets it to the visible inline-end edge.
struct ListRowPinnedRowLayout: Layout {
    let minHeight: CGFloat
    /// When laying out the accessibility representation, keeps the words column ending where the pinned cell starts so
    /// their accessibility frames do not overlap.
    let clipsWordsToTrailing: Bool
    var perfProbe: ListRowPerfProbe? = nil

    struct Cache {
        var hasIdeal = false
        var scrollingIdeal: CGSize = .zero
        var scrollingIdealBaseline: CGFloat = 0
        var trailingSize: CGSize = .zero
        var trailingBaseline: CGFloat = 0
        var placedScrollingWidth: CGFloat? = nil
        var placedScrollingSize: CGSize = .zero
        var placedScrollingBaseline: CGFloat = 0
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = Cache()
    }

    private func ensureIdeal(_ subviews: Subviews, _ cache: inout Cache) {
        guard !cache.hasIdeal, let scrolling = subviews.first else { return }
        let trailing = subviews.count > 1 ? subviews[1] : nil
        let scrollingDimensions = scrolling.dimensions(in: .unspecified)
        cache.scrollingIdeal = CGSize(width: scrollingDimensions.width, height: scrollingDimensions.height)
        cache.scrollingIdealBaseline = scrollingDimensions[VerticalAlignment.firstTextBaseline]
        if let trailing {
            let trailingDimensions = trailing.dimensions(in: .unspecified)
            cache.trailingSize = CGSize(width: trailingDimensions.width, height: trailingDimensions.height)
            cache.trailingBaseline = trailingDimensions[VerticalAlignment.firstTextBaseline]
        } else {
            cache.trailingSize = .zero
            cache.trailingBaseline = 0
        }
        cache.hasIdeal = true
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        perfProbe?.recordPinnedLayoutSizeThatFits()
        guard subviews.first != nil else { return CGSize(width: proposal.width ?? 0, height: minHeight) }
        let hasTrailing = subviews.count > 1
        ensureIdeal(subviews, &cache)
        let idealWidth = cache.scrollingIdeal.width + cache.trailingSize.width
        let width = proposal.width ?? idealWidth

        let baseline =
            hasTrailing ? max(cache.scrollingIdealBaseline, cache.trailingBaseline) : cache.scrollingIdealBaseline
        let scrollingBelow = cache.scrollingIdeal.height - cache.scrollingIdealBaseline
        let trailingBelow = hasTrailing ? cache.trailingSize.height - cache.trailingBaseline : 0
        let contentHeight = baseline + max(scrollingBelow, trailingBelow)
        return CGSize(width: width, height: max(minHeight, contentHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        guard let scrolling = subviews.first else { return }
        let trailing = subviews.count > 1 ? subviews[1] : nil
        ensureIdeal(subviews, &cache)
        let trailingSize = cache.trailingSize
        let scrollingWidth =
            clipsWordsToTrailing && trailing != nil
            ? max(0, bounds.width - trailingSize.width)
            : bounds.width
        if cache.placedScrollingWidth != scrollingWidth {
            let scrollingProposal = ProposedViewSize(width: scrollingWidth, height: nil)
            let scrollingDimensions = scrolling.dimensions(in: scrollingProposal)
            cache.placedScrollingSize = CGSize(width: scrollingDimensions.width, height: scrollingDimensions.height)
            cache.placedScrollingBaseline = scrollingDimensions[VerticalAlignment.firstTextBaseline]
            cache.placedScrollingWidth = scrollingWidth
        }
        let scrollingSize = cache.placedScrollingSize
        let scrollingBaseline = cache.placedScrollingBaseline
        let trailingBaseline = cache.trailingBaseline
        let baseline = trailing == nil ? scrollingBaseline : max(scrollingBaseline, trailingBaseline)
        let scrollingBelow = scrollingSize.height - scrollingBaseline
        let trailingBelow = trailing == nil ? 0 : trailingSize.height - trailingBaseline
        let contentHeight = baseline + max(scrollingBelow, trailingBelow)
        let topY = bounds.minY + max(0, (bounds.height - contentHeight) / 2)

        scrolling.place(
            at: CGPoint(x: bounds.minX, y: topY + baseline - scrollingBaseline),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: scrollingWidth, height: scrollingSize.height))
        if let trailing {
            let trailingX = bounds.maxX - trailingSize.width
            trailing.place(
                at: CGPoint(x: trailingX, y: topY + baseline - trailingBaseline),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: trailingSize.width, height: trailingSize.height))
        }
    }
}

/// Alpha mask applied to scrolling words when the trailing cluster is pinned over them: opaque up to
/// `clusterStart - fadeWidth`, fading to transparent at `clusterStart` over `container.paddingHorizontal`, mapped onto
/// the natural words slice `contentStart ..< (contentStart + contentWidth)` so rows work on any ground without an
/// opaque cover or a full-row offscreen texture.
struct ListRowPinnedMask: View {
    let pinning: ListRowPinning
    let contentStart: CGFloat
    let contentWidth: CGFloat
    let fadeWidth: CGFloat

    var body: some View {
        if ListRowPinning.needsContentMask(
            pinning: pinning, naturalContentEnd: contentStart + contentWidth, fadeWidth: fadeWidth),
            contentWidth > 0
        {
            let startAlpha = ListRowPinning.maskAlpha(at: contentStart, pinning: pinning, fadeWidth: fadeWidth)
            let endAlpha = ListRowPinning.maskAlpha(
                at: contentStart + contentWidth, pinning: pinning, fadeWidth: fadeWidth)
            let fadeStartLocation = (pinning.clusterStart - fadeWidth - contentStart) / contentWidth
            let fadeEndLocation = (pinning.clusterStart - contentStart) / contentWidth
            LinearGradient(
                stops: Self.stops(
                    startAlpha: startAlpha, endAlpha: endAlpha, fadeStartLocation: fadeStartLocation,
                    fadeEndLocation: fadeEndLocation),
                startPoint: .leading,
                endPoint: .trailing)
        } else {
            Color.black
        }
    }

    static func stops(
        startAlpha: Double, endAlpha: Double, fadeStartLocation: CGFloat, fadeEndLocation: CGFloat
    ) -> [Gradient.Stop] {
        var result: [Gradient.Stop] = [.init(color: .black.opacity(startAlpha), location: 0)]
        if fadeStartLocation > 0, fadeStartLocation < 1 {
            result.append(.init(color: .black, location: fadeStartLocation))
        }
        if fadeEndLocation > 0, fadeEndLocation < 1 {
            result.append(.init(color: .clear, location: fadeEndLocation))
        }
        result.append(.init(color: .black.opacity(endAlpha), location: 1))
        return result
    }
}
