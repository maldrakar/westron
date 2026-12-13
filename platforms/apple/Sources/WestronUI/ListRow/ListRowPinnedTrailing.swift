// Hand-written. Sideways-scrolling deep tree support for ListRow (spec/components/list-row/decisions/0004, #313):
// `.listRowPinsTrailing(_:)` lets titles take their natural width below the accessibility text sizes so deep branches
// widen a horizontal ScrollView, while keeping each row's trailing slot and Disclosure chevron (or empty leaf cell)
// pinned at the visible inline-end edge of the scroll viewport.

import SwiftUI

extension EnvironmentValues {
    /// Whether ListRows in this subtree widen horizontally for deep trees and pin their trailing slot and Disclosure
    /// chevron (or empty leaf cell) at the visible inline-end edge of an enclosing scroll view
    /// (`listRowPinsTrailing(_:)`).
    @Entry var listRowPinsTrailing = false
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
        environment(\.listRowPinsTrailing, pinsTrailing)
    }
}

/// The horizontal geometry of a row inside an enclosing scroll view, used to keep the trailing cluster pinned at the
/// visible inline-end edge.
struct ListRowPinGeometry: Equatable, Sendable {
    var rowWidth: CGFloat = 0
    /// Visible inline-end edge of the enclosing scroll view measured from the row's leading edge, or nil when rendered
    /// outside a scroll view.
    var visibleInlineEnd: CGFloat? = nil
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
}

/// Lays out a ListRow when `pinsTrailing` is on below the accessibility text sizes: subview 0 is the scrolling track
/// (leading slot and natural-width words) expanded to the row's full width; optional subview 1 is the trailing cluster
/// (trailing slot and Disclosure chevron or empty leaf cell), placed at the visible inline-end edge shifted inward by
/// `shift` and aligned on the first text baseline.
struct ListRowPinnedRowLayout: Layout {
    let shift: CGFloat
    let minHeight: CGFloat
    /// When laying out the accessibility representation, keeps the words column ending where the pinned cell starts so
    /// their accessibility frames do not overlap.
    let clipsWordsToTrailing: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let scrolling = subviews.first else { return CGSize(width: proposal.width ?? 0, height: minHeight) }
        let trailing = subviews.count > 1 ? subviews[1] : nil
        let scrollingIdeal = scrolling.sizeThatFits(.unspecified)
        let trailingIdeal = trailing?.sizeThatFits(.unspecified) ?? .zero
        let idealWidth = scrollingIdeal.width + trailingIdeal.width
        let width = proposal.width ?? idealWidth

        let scrollingBaseline = scrolling.dimensions(in: .unspecified)[VerticalAlignment.firstTextBaseline]
        let trailingBaseline = trailing?.dimensions(in: .unspecified)[VerticalAlignment.firstTextBaseline] ?? 0
        let baseline = trailing == nil ? scrollingBaseline : max(scrollingBaseline, trailingBaseline)
        let scrollingBelow = scrollingIdeal.height - scrollingBaseline
        let trailingBelow = trailing == nil ? 0 : trailingIdeal.height - trailingBaseline
        let contentHeight = baseline + max(scrollingBelow, trailingBelow)
        return CGSize(width: width, height: max(minHeight, contentHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let scrolling = subviews.first else { return }
        let trailing = subviews.count > 1 ? subviews[1] : nil
        let trailingSize = trailing?.sizeThatFits(.unspecified) ?? .zero
        let effectiveShift = trailing == nil ? 0 : min(max(0, shift), max(0, bounds.width - trailingSize.width))
        let scrollingWidth =
            clipsWordsToTrailing && trailing != nil
            ? max(0, bounds.width - effectiveShift - trailingSize.width)
            : bounds.width
        let scrollingProposal = ProposedViewSize(width: scrollingWidth, height: nil)
        let scrollingSize = scrolling.sizeThatFits(scrollingProposal)

        let scrollingBaseline = scrolling.dimensions(in: scrollingProposal)[VerticalAlignment.firstTextBaseline]
        let trailingBaseline = trailing?.dimensions(in: .unspecified)[VerticalAlignment.firstTextBaseline] ?? 0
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
            let trailingX = bounds.maxX - effectiveShift - trailingSize.width
            trailing.place(
                at: CGPoint(x: trailingX, y: topY + baseline - trailingBaseline),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: trailingSize.width, height: trailingSize.height))
        }
    }
}

/// Alpha mask applied to scrolling words and guides when the trailing cluster is pinned over them: opaque up to
/// `clusterStart - fadeWidth`, fading to transparent at `clusterStart` over `container.paddingHorizontal`, so rows work
/// on any ground without an opaque cover.
struct ListRowPinnedMask: View {
    let pinning: ListRowPinning
    let rowWidth: CGFloat
    let fadeWidth: CGFloat

    var body: some View {
        if pinning.isPinned, rowWidth > 0 {
            let fadeEnd = max(0, min(1, pinning.clusterStart / rowWidth))
            let fadeStart = max(0, min(fadeEnd, (pinning.clusterStart - fadeWidth) / rowWidth))
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: fadeStart),
                    .init(color: .clear, location: fadeEnd),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .leading,
                endPoint: .trailing)
        } else {
            Color.black
        }
    }
}
