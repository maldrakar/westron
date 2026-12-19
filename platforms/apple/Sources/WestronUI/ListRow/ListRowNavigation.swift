// Hand-written. Navigation row sizing and resting title weight for ListRow (spec/components/list-row/decisions/0006,
// #333), plus the package-internal vertical padding hook for Disclosure's bouncy spring curtain
// (spec/components/disclosure/decisions/0002).

import SwiftUI

extension EnvironmentValues {
    /// Whether ListRows in this subtree use navigation styling: `typography.body.medium` at rest (`body.strong` while
    /// selected) and `space.75 + space.100` vertical padding on iOS (`listRowNavigation(_:)`). Package-internal.
    @Entry var listRowNavigation = false

    /// Extra vertical padding injected by an unfolding `Disclosure` curtain during `progress > 1` spring overshoot so
    /// contiguous child `ListRow`s absorb the rebound without opening gaps in `ListRowGuides`. Package-internal.
    @Entry var listRowCurtainExtraVerticalPadding: CGFloat = 0
}

extension View {
    /// Marks ListRows in this subtree as navigation rows (such as a lists screen or sidebar) (the contract's `context`,
    /// `navigation`).
    ///
    /// When enabled, resting row titles resolve to `typography.body.medium` (keeping `typography.body.strong` while
    /// selected, unless the product sets another role on its title), and on iOS the words column adds `space.100`
    /// (scaled relative to the title's text style) to `container.paddingVertical` (`space.75 + space.100`) so a
    /// single-line row matches an inline `size: .m` framed `TextField` row without vertical shift. macOS and watchOS
    /// keep `container.paddingVertical`. Off by default.
    ///
    /// - Parameter navigation: Whether rows use navigation styling; `false` turns it off for a subtree.
    public func listRowNavigation(_ navigation: Bool = true) -> some View {
        environment(\.listRowNavigation, navigation)
    }
}

/// Counts visible `ListRow` instances mounted inside a `Disclosure` curtain so `progress > 1` overshoot distributes
/// evenly across contiguous rows. Package-internal.
struct ListRowCurtainCount: PreferenceKey {
    static let defaultValue = 0
    static func reduce(value: inout Int, nextValue: () -> Int) {
        value += nextValue()
    }
}
