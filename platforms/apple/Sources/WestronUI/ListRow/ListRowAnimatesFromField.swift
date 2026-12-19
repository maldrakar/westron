// Hand-written. Inline field-to-row exit transition for ListRow (spec/components/list-row/decisions/0005, #331):
// `.listRowAnimatesFromField(_:)` animates a ListRow mounting in place of an inline single-line framed TextField
// (size m) from the field's pose into the row's resting pose while keeping live pressability and resting accessibility.

import SwiftUI

extension EnvironmentValues {
    /// Whether ListRows in this subtree animate from an inline single-line framed TextField pose on mount
    /// (`listRowAnimatesFromField(_:)`). Package-internal.
    @Entry var listRowAnimatesFromField = false
}

extension View {
    /// Animates a ListRow mounting in place of an inline single-line framed TextField (`size: .m`) from the field's
    /// pose into the row's resting pose while keeping live pressability and resting accessibility frames (the
    /// contract's `context`, `animatesFromField`).
    ///
    /// When enabled on iOS and macOS, the leading slot and ancestor guides stay stationary, the words column glides at
    /// inline-start from `space.250` (scaled relative to the title's text style; dropped under Reduce Motion) to `0` on
    /// `motion.leave`, a non-interactive, accessibility-hidden departing framed capsule around the words column
    /// dissolves from opacity `1` to `0` on `motion.leave` (`motion.fade` under Reduce Motion) and unmounts on
    /// completion, and any trailing slot and Disclosure chevron cell fade from opacity `0` to `1` on `motion.fade`.
    /// Suppressed on watchOS. Off by default.
    ///
    /// - Parameter animatesFromField: Whether rows animate from an inline field pose on mount; `false` turns it off for
    ///   a subtree.
    public func listRowAnimatesFromField(_ animatesFromField: Bool = true) -> some View {
        environment(\.listRowAnimatesFromField, animatesFromField)
    }
}

/// Pure calculation of the departing framed capsule's inline insets and height during `animatesFromField`.
struct ListRowDepartingFieldMetrics: Equatable, Sendable {
    /// Distance from the row's inline-start edge to the departing capsule's inline-start edge.
    let leadingInset: CGFloat
    /// Distance from the row's inline-end edge to the departing capsule's inline-end edge.
    let trailingInset: CGFloat
    /// Height of the departing capsule: `max(size.control.m, wordsHeight)`.
    let height: CGFloat

    static func resolve(
        slotStart: CGFloat, leadingWidth: CGFloat?, gap: CGFloat, wordsHeight: CGFloat,
        trailingPadding: CGFloat = CGFloat(ListRowMetrics.paddingHorizontal), trailingShift: CGFloat = .zero,
        rowWidth: CGFloat? = nil, controlHeight: CGFloat = .size.control.m
    ) -> ListRowDepartingFieldMetrics {
        let leadingInset = slotStart + (leadingWidth.map { $0 + gap } ?? .zero)
        let desiredTrailing = trailingPadding + max(.zero, trailingShift)
        let trailingInset =
            rowWidth.map { min(desiredTrailing, max(.zero, $0 - leadingInset)) } ?? desiredTrailing
        let height = max(controlHeight, wordsHeight)
        return ListRowDepartingFieldMetrics(leadingInset: leadingInset, trailingInset: trailingInset, height: height)
    }
}
