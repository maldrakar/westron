# Disclosure

<!-- Generated from spec/components/disclosure/disclosure.spec.yaml by `tools/westron generate`. Do not edit: change the
source and generate again (decisions/0021). -->

The collapse chevron of a group that folds and unfolds: westron's style on the platform's own disclosure group, which
keeps its role, its expanded or collapsed value and its binding.

From westron's contract `disclosure`, approved: on Apple, a style on `SwiftUI.DisclosureGroup`. The symbols of its call
are linked under In SwiftUI. Its page on westron's site, with the whole contract and the component on each platform:
[Disclosure](https://maldrakar.github.io/westron/components/disclosure.html).

What the text below cites is in westron's repository: a reference such as `decisions/0001` or `#120` points to the
component's own decisions, in `spec/components/disclosure/decisions/`, to westron's decisions, in `decisions/`, or to an
issue; `spec/conventions.md` maps the contracts to each platform's API; a chapter is one of the design language's,
`design-language/`; and a dotted name such as `container.padding` is a binding of the contract to a token.

## In SwiftUI

- ``SwiftUICore/View/disclosureAlignsLeaves(_:)``, on `View`
- ``SwiftUICore/View/disclosureGroupStyle(_:)``, on `View`

## Options

- `variant`, `DisclosureVariant`: `.chevron`; no default. The chevron; the only variant, so that a call reads
  .disclosureGroupStyle(.chevron). The system's only style name, automatic, is not a value: westron's overload would
  shadow it (decisions/0003). A tree branch and a block header are not variants: they differ in the label, not in the
  control (decisions/0001, P3).

## States

- `expanded`: the group's `isExpanded`.
- `hover`: the system's, under a pointer: a Mac, an iPad with a pointer; touch never enters it.
- `focus`: the system's keyboard focus.
- `pressed`: the system's, while a press is held.
- `disabled`: `.disabled(_:)`, the system's.

## Accessibility

- Role: `disclosure`. A person can toggle it. Announced: `expanded` as expanded, `disabled` as disabled.
- **Every instance needs an accessible name**: the label the system's own initializer of `DisclosureGroup` takes, its
  title or the view of its `label:`. westron adds no parameter for it. Name what it does or holds, never what it looks
  like.

The platform's own disclosure: one element, the chevron, in the cell's frame, with the role the platform's own
disclosure control has and its value, expanded or collapsed, where the platform gives one, in the platform's words;
named by the label's text, or by the row's title when the label is a list's row; activating it toggles the group. On a
platform whose own disclosure control is a button that SwiftUI gives no value (iOS, measured), the chevron is that
button and its value is the state in words, \"Expanded\" or \"Collapsed\", localized, as Button's loading is
(decisions/0001, \"Measured\"). The chevron is never named after its glyph or its action (\"Expand\", \"Fold\"): the
role and the value say what it does, as the system's own disclosure triangle does. The label stays its own element or
elements, with its own action if it has one, read before the chevron, so the label's words are read twice in a row, once
for the label and once as the chevron's name (decisions/0001, Q4, kept). The glyph itself is decorative and hidden. The
content is read only while the group is expanded. In disabled, the chevron is announced as unavailable.

## On Apple

.disclosureGroupStyle(.chevron), a DisclosureGroupStyle (iOS 16 and macOS 13, so on westron's minimum iOS 17 and macOS
14 without availability checks); expanded is configuration.isExpanded, the system's binding, which the product passes as
DisclosureGroup(isExpanded:) or leaves to the group's own state. The style draws the header, the chevron's cell and the
content's placement and reveal; the label, the content, the binding and the role stay the system's. The chevron's cell
is a system Button that toggles configuration.isExpanded in motion.unfold when unfolding and motion.fold when folding
shut (under Reduce Motion with no animation, the content fading on its own in motion.fade), drawn by a ButtonStyle that
sees isPressed, its focus the system's and its hover followed with onContinuousHover against the drawn circle, as Chip's
is; the glyph is Image(.chevron) at imageScale(.small), hidden from assistive technology. The content runs in a clipped
curtain driven by motion.unfold when unfolding and motion.fold when folding shut (motion.fade under Reduce Motion) that
mounts nothing when collapsed at rest, starts settled with zero animation overhead when expanded at rest, keeps outgoing
content mounted until the transition settles (completionCriteria: .removed, with a fallback timer for non-display-link
hosts), glides by at most half the first subview's height at solid opacity so ancestor border.guide lines stay
continuous, and distributes progress > 1 spring overshoot across contiguous child ListRows through a package-internal
vertical padding hook so guides stay gap-free (decisions/0002, 0003). For assistive technology the Button is represented
by what the system's own DisclosureGroup is on each OS (accessibilityRepresentation), laid out in the cell's frame and
named by the label, or by the row's title when a ListRow draws the cell: on macOS the system's DisclosureGroup on the
same binding in its automatic style, a disclosure triangle whose value is 1 expanded and 0 collapsed, one element with
its label merged in, whose press (AXPress) is the cell's own toggle, in its motion, as the system's press is lost when a
ListRow draws the cell again in its own representation (measured); on iOS the system's Button on the label, as the
system's DisclosureGroup is a button with no value there and loses its button inside a representation, with
accessibilityValue \"Expanded\" or \"Collapsed\" from WestronUI's string catalog (decisions/0001, \"Measured\"). On
macOS the system also gives the label of any DisclosureGroup style the disclosure role and the group's value, so a
ListRow label reads as a disclosure triangle; on iOS it stays a button. The style passes itself to the content's groups,
which SwiftUI would otherwise draw in the automatic style again. The style hands the cell to its label through ListRow's
package-internal environment value; a ListRow that draws it says so through a preference, and for any other label the
style lays the cell out after the label itself. The focus ring is the system's, on macOS on the circle (contentShape
.focusEffect), as Button's, Chip's and ListRow's are the system's; on iOS, where only Full Keyboard Access focuses, the
system draws its own around the cell. The context alignsLeaves is .disclosureAlignsLeaves(\_: Bool = true), set through
the environment and cascading; a ListRow reads it and draws the hidden cell. The style applies to every DisclosureGroup
under the modifier, OutlineGroup's included; inside a List the contract does not promise westron's look (decisions/0001,
Q5, and \"Measured\": what a List does with it on iOS and macOS). The pilot's tree is recursive DisclosureGroups in a
lazy stack.

### iOS

Hover only with a pointer, on an iPad; an iPhone never enters it. Focus only with a hardware keyboard and Full Keyboard
Access or the iPad's keyboard navigation. The chevron's cell is at least 44 pt high and across.

### macOS

The cell is at least 28 pt high and across. With the Mac's keyboard navigation on, Tab reaches the chevron and Space
toggles it, as the system button's activation; with the chevron focused the Right and Left arrows expand and collapse
it, mirrored right to left, as an outline's disclosure triangle does (onMoveCommand). With keyboard navigation off, the
chevron takes no focus, as a system button takes none, and the behaviour tests skip the keyboard (decisions/0001,
\"Measured\").

### watchOS

Unavailable. SwiftUI has no DisclosureGroup and no DisclosureGroupStyle on watchOS (both @available(watchOS,
unavailable) in the SwiftUI interface of Xcode 27.1), so the component does not exist there: nothing of it is generated
or compiled for watchOS. #34 decides the watch's subset, and a product folds there by other means.

## Topics

### Its types

- ``DisclosureVariant``
