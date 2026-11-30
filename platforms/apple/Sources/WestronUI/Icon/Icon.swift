// Hand-written. Icon from its contract, spec/components/icon/icon.spec.yaml: an icon of westron's registry drawn as
// its SF Symbol. It is an own component in the form of a view (`platforms.apple.form`), not an initializer of
// SwiftUI's `Image`: an `Image` of a symbol always carries the system's spoken name of the symbol, and SwiftUI has no
// way to hide or rename it that keeps the value an `Image` (spec/components/icon, decisions/0001, "The Apple view").
// The API parity lint holds `Icon` and its initializers to the contract (spec/conventions.md, "Own components"). The
// glyph's type, `Westron.Icon`, is generated from spec/icons/icons.yaml; `scale` is the system's `.imageScale(_:)`.

import SwiftUI

/// An icon of westron's registry, as its SF Symbol (decisions/0011). It takes the font of its context, so next to text
/// it gets the text's size and weight and grows with Dynamic Type, and the context's foreground style, its color;
/// `.imageScale(_:)` makes it smaller or larger than the text (design-language/07):
///
///     Label { Text(list.title) } icon: { Icon(.folder) }
///     Icon(.chevron).foregroundStyle(.icon.tertiary).imageScale(.small)
///     Icon(.sun, label: "Today")
///
/// Not inside a system `Menu`: there a `Label` whose icon is an `Icon` becomes an item assistive technology cannot
/// reach (spec/components/icon, decisions/0001; `IconAccessibilityTests.testMenuItemsBuiltFromLabels`), so a menu
/// item is `Label("Rename", icon: .pen)`.
///
/// Without a label it is decorative and hidden from assistive technology: beside its own words it would only repeat
/// them, and the system's name for a symbol says what it draws ("Increase Brightness" for the sun), not what it means
/// here. A standalone icon that means something takes a label, and is announced as an image with it; on iOS
/// `.accessibilityLabel(_:)` on a decorative icon gives an element of type other with that label, not an image
/// (iOS 26.3; not measured on macOS), so the label goes in `label:`. On iOS a decorative icon is no element, but its
/// place counts in the frame of an element a product combines around it and its words with
/// `.accessibilityElement(children: .combine)`, which takes the whole combined view's frame. A labeled icon never
/// carries the selected trait of its own, so it never makes the row it stands in selected: the system gives the check
/// family's symbols that trait, and Icon removes it (#183, spec/components/icon, decisions/0002); a selection is said
/// by `.selected(_:)` or `.chosen(_:)`, and a trait the product adds to the icon itself stays. An icon-only
/// control is labeled by the control, not by its icon, so a control whose only content is an icon gives it its name:
///
///     Button { add() } label: { Label("Add task", icon: .plus) }.buttonStyle(.primary, iconOnly: true)
///     Button { add() } label: { Icon(.plus, label: "Add task") }
///
/// Where only an `Image` fits, as inside `Text` interpolation, `Image(_: Westron.Icon)` draws the same glyph, with the
/// system's spoken name. The glyph is drawn in one color (`symbolRenderingMode(.monochrome)`), whatever its context
/// asks (design-language/07, "One color").
public struct Icon: View {
    let icon: Westron.Icon
    /// The spoken label; nil for a decorative icon.
    let label: Text?

    /// A decorative icon, hidden from assistive technology: `Icon(.tray)`.
    ///
    /// - Parameter icon: The glyph; a stored name reads as `Westron.Icon(rawValue: name) ?? .fallback`.
    public init(_ icon: Westron.Icon) {
        self.icon = icon
        label = nil
    }

    /// A meaningful icon, announced as an image with a localized label that says what it means here:
    /// `Icon(.sun, label: "Today")`.
    public init(_ icon: Westron.Icon, label: LocalizedStringKey) {
        self.icon = icon
        self.label = Text(label)
    }

    /// A meaningful icon with a label that is not localized, such as a name the person gave:
    /// `Icon(.folder, label: list.title)`.
    @_disfavoredOverload
    public init<S: StringProtocol>(_ icon: Westron.Icon, label: S) {
        self.icon = icon
        self.label = Text(label)
    }

    public var body: some View {
        let glyph = Image(icon).symbolRenderingMode(.monochrome)
        if let label {
            // The system gives a labeled check's SF Symbol the selected trait, and a ListRow that holds it takes it: an
            // Icon never says a selection of its own, the state of the view around it does (#183, decisions/0002).
            glyph
                .accessibilityLabel(label)
                .accessibilityRemoveTraits(.isSelected)
        } else {
            // `DecorativeGlyph`, not `.accessibilityHidden(true)` alone, which on iOS left the glyph an image element
            // outside a scroll view, in a lazy stack, in a List cell and under a ListRow's button (#182, #188, #151).
            glyph.modifier(DecorativeGlyph())
        }
    }
}
