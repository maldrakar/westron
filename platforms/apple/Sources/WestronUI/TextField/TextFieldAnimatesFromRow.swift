// Hand-written. Inline row-to-field entry transition for TextField (spec/components/text-field/decisions/0005, #331):
// `.textFieldAnimatesFromRow(_:)` animates a single-line framed field mounting in place of an existing ListRow's title
// from the row's resting title pose into its open-field pose.

import SwiftUI

extension EnvironmentValues {
    /// Whether single-line framed TextFields in this subtree animate from a ListRow's resting title pose on mount
    /// (`textFieldAnimatesFromRow(_:)`). Package-internal.
    @Entry var textFieldAnimatesFromRow = false
}

extension View {
    /// Animates a single-line framed TextField mounting in place of an existing ListRow's title from the row's resting
    /// title pose into its open-field pose (the contract's `context`, `animatesFromRow`).
    ///
    /// When enabled, the field's capsule fill (and high-contrast outline) and focus ring bloom from opacity `0` to `1`
    /// on `motion.fade`, and when the field has no `leadingIcon` its inline-start text padding glides from `0` to
    /// `container.paddingHorizontal` on `motion.toggle`. Under Reduce Motion, horizontal travel is dropped so the text
    /// starts at `container.paddingHorizontal` while the capsule and focus ring still fade on `motion.fade`. `inline`
    /// fields, multiline `framed` fields, fields with a `leadingIcon` (which fade their capsule and ring only), and
    /// watchOS do not slide text horizontally.
    ///
    /// Off by default, leaving resting fields unchanged.
    ///
    /// - Parameter animatesFromRow: Whether single-line framed fields animate on mount; `false` turns it off for a
    ///   subtree.
    public func textFieldAnimatesFromRow(_ animatesFromRow: Bool = true) -> some View {
        environment(\.textFieldAnimatesFromRow, animatesFromRow)
    }
}
