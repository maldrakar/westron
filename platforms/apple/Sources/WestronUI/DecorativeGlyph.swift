// Hand-written. A decorative glyph kept from assistive technology, which Chip and Button share (#131), and Icon with no
// label, a decorative IconTile and Disclosure's chevron and leaf cell (#182); and parts that are no glyph, Rule's line,
// ListRow's insertion mark and TextField's measuring line (#205).

import SwiftUI

/// Hides a decorative glyph, such as a control's icon, its check or its progress indicator, from assistive technology:
/// on iOS and watchOS hidden, then represented by nothing; on macOS hidden alone. A part that is no glyph takes it
/// too: Rule's line, labelled or not, ListRow's insertion mark and TextField's line of its text role, which every field
/// with a glyph, framed or inline, lays out and never draws. Hidden alone, each stayed an element of type other with no
/// name on iOS 26.3, as large as the line (the mark's place with no size; the field's line, in a field the product
/// names with `.accessibilityLabel(_:)`, with that name and no size), where it was measured: outside a scroll view, in
/// a `LazyVStack`, in a `List` cell and inside an element that combines its children, and none in a plain stack in a
/// `ScrollView`; through this one, none in any of them (#205), as `RuleAccessibilityTests`, `ListRowBehaviorTests` and
/// `TextFieldBehaviorTests` hold. On macOS, hidden alone there, the CI runner, macOS 27.0.1, saw none of the three
/// where each test looks (2026-11-30): `testTheLineIsNoElement` passed in run 46385622583, and
/// `testInsertionMarkIsNoElement` and `testTheMeasuringLineIsNoElement` in runs 46349297499 and 46385622583; the last
/// counts an element with no size or inside a field's frame, which on macOS is a framed field's text area alone, so an
/// element outside a field's frame is not measured there: at a framed field's padding, or in a leading glyph's place,
/// framed or inline, where the line is laid at the row's origin, outside the system field. Checkbox's circle, under
/// the toggle's representation, and ListRow's guides and drop ring, hidden alone, were no element in any of them on
/// iOS 26.3, in a probe of #205 that was not kept.
///
/// Not only inside a button: on iOS 26.3 a view under `.accessibilityHidden(true)` alone is still an element of
/// XCUITest's hierarchy wherever SwiftUI hands its elements to the system one by one, and is dropped only inside a
/// plain stack in a `ScrollView` (measured with an image beside a text, #182). It stayed an image, with its symbol's
/// name if it had no label of its own, directly in the window outside a scroll view, in a `LazyVStack` in a scroll
/// view, in a `List` cell, and inside an element that combines its children, a ListRow's words; represented by nothing,
/// then hidden, it was an element of type other there instead; hidden, then represented by nothing (this one), it was
/// no element in any of them. Its place still counts in the frame of an element that combines it with words, which
/// takes the whole combined view's frame: a tile holding a decorative Icon in an overlay, combined with its name under
/// it, was one element of 88 × 58 pt, tile and name, as it was with the glyph hidden alone or with no glyph, where the
/// name alone is 30 × 14 pt (the catalog's icons page, whose cell is now the name alone, since the accessibility audit
/// measured the name's contrast over the tile); with the glyph hidden alone the name was listed a second time, as a
/// text of its own. `.accessibilityLabel(_:)` after this modifier gives an element of type other with that label,
/// in a plain stack in a scroll view and outside one; after `.accessibilityHidden(true)` alone it gave no element in
/// the first and an image in the second (`IconAccessibilityTests`).
///
/// Inside a button's label on iOS, `.accessibilityHidden(true)` alone left the glyph an element of its own under the
/// button: an image named after its symbol, the check with the trait selected, a progress indicator an activity
/// indicator (iOS 26.3, ButtonBehaviorTests' `testIconIsNoElement`, #131). The order of the two modifiers matters, as
/// measured there with the check in a Button's Label:
/// - hidden, then an empty representation (this one): nothing under the button, neither the glyph nor the label's
///   words, as under a button whose label is only text;
/// - an empty representation alone: the same;
/// - an empty representation, then hidden (Chip's before #131, Disclosure's chevron before #182): an element of type
///   other with no label, value or trait in the glyph's place, and the words as a text;
/// - `.accessibilityElement(children: .ignore)` and hidden: that empty element and the image both;
/// - hidden, with `.accessibilityRemoveTraits([.isImage, .isSelected])`: an element of type other named after the
///   symbol;
/// - hidden, with `.accessibilityElement(children: .combine)` around the label: the image, selected.
/// Outside a button, a Label in a label style that hides its icon so is read as its words alone.
///
/// On macOS 26.7 nothing is listed under a westron Button or Chip with the glyph hidden alone, hidden then represented
/// by nothing, or represented then hidden; but with the empty representation last, a loading Button's value is read
/// twice there, "Loading, Loading" (#131, ButtonBehaviorTests' `testLoadingButtonRefusesTouchAndPointerAndStaysEnabled`).
/// The cause is the progress indicator before the label, which the style's body lays out beside the button's label in
/// every loading button, with or without an icon: a progress view in it gave the button's value twice, a plain view in
/// its place once, and hidden alone, as Button's glyphs were before #131, or represented then hidden, once (read
/// in-process from the hosting view's NSAccessibility tree).
struct DecorativeGlyph: ViewModifier {
    func body(content: Content) -> some View {
        #if os(macOS)
            content
                .accessibilityHidden(true)
        #else
            content
                .accessibilityHidden(true)
                .accessibilityRepresentation {
                    EmptyView()
                }
        #endif
    }
}
