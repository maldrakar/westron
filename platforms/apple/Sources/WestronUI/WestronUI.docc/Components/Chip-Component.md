# Chip

<!-- Generated from spec/components/chip/chip.spec.yaml by `tools/westron generate`. Do not edit: change the source and
generate again (decisions/0021). -->

A compact capsule with a short label and an optional leading icon: a tag, a filter, a value.

From westron's contract `chip`, approved: on Apple, a style on `SwiftUI.Toggle`, `SwiftUI.Button` or `SwiftUI.Label`.
The symbols of its call are linked under In SwiftUI. Its page on westron's site, with the whole contract and the
component on each platform: [Chip](https://maldrakar.github.io/westron/components/chip.html).

What the text below cites is in westron's repository: a reference such as `decisions/0001` or `#120` points to the
component's own decisions, in `spec/components/chip/decisions/`, to westron's decisions, in `decisions/`, or to an
issue; `spec/conventions.md` maps the contracts to each platform's API; a chapter is one of the design language's,
`design-language/`; and a dotted name such as `container.padding` is a binding of the contract to a token.

## In SwiftUI

- ``SwiftUICore/View/toggleStyle(_:)-(ChipVariant)``, on `View`, taking `ChipVariant`
- ``SwiftUICore/View/buttonStyle(_:)``, on `View`
- ``SwiftUICore/View/labelStyle(_:)``, on `View`
- ``SwiftUICore/View/category(_:)``, on `View`

## Options

- `variant`, `ChipVariant`: `.chip`; no default. The chip; the only variant, so that a call reads .toggleStyle(.chip),
  .buttonStyle(.chip) and .labelStyle(.chip). No system style of the three bases is named chip, and neither is a value
  of Button's or Checkbox's variant, which share two of the modifiers (decisions/0003; decisions/0001, P3).

## States

- `checked`: the toggle's value, `isOn`.
- `hover`: the system's, under a pointer: a Mac, an iPad with a pointer; touch never enters it. Never entered on
  watchOS.
- `focus`: the system's keyboard focus. Never entered on watchOS.
- `pressed`: the system's, while a press is held.
- `disabled`: `.disabled(_:)`, the system's.

## Accessibility

- Role: `toggleButton`. A person can toggle it. Announced: `checked` as checked, `disabled` as disabled.
- **Every instance needs an accessible name**: the label the system's own initializer of `Toggle`, `Button` or `Label`
  takes, its title or the view of its `label:`, such as a `Label`, whose title is the name also where only its icon is
  drawn. westron adds no parameter for it. Name what it does or holds, never what it looks like.

The label is the accessible name, the whole of it also when it is truncated; the icon beside it, and the check in its
place, are decorative and hidden. These fields are the selectable form's, which the other forms replace in `forms`. The
selectable form is the platform's own toggle: it keeps the role and the traits of a toggle, is toggled, and is announced
with its value, on or off, in the platform's words, in either state; it is not announced as selected, which would say
the state twice (design-language/08, \"A system control keeps its own role and traits\"). The pressable form is a button
that is activated, with no checked state. The static form adds no role of its own: its label is read as text, and it
takes no intents. In disabled, a selectable or pressable chip is announced as unavailable.

## On Apple

Three forms on three system bases (decisions/0001, Q1): selectable, the system Toggle, Toggle(isOn: $isPicked) {
Label(tag.name, icon: .hash) }.toggleStyle(.chip), checked being configuration.isOn; pressable, the system Button,
Button { openPicker() } label: { Label(\"Tue\", icon: .sun) }.buttonStyle(.chip); static, the system Label,
Label(tag.name, icon: .hash).labelStyle(.chip), whose style, as the system's label styles do, also reaches every Label
below the modifier. The list's color reaches the style through .category(\_:), as it reaches Checkbox: set once around
the tag bar, .category(Westron.Category(rawValue: list.color)). The label and the icon are the title and the icon of a
Label in the control's label (spec/conventions.md, \"Slots\"); the icon is the symbol's small scale in the label's text
role, its baseline on the label's, as Button's is, and the check is the registry's check glyph drawn the same way. Which
a label is, a Label with an icon or only text, the style learns in the same update from the label's layout, as Button's
loading indicator does. ToggleStyleConfiguration has no isPressed, so the selectable style follows a press as Checkbox's
does (Checkbox's decisions/0001, P19): its body is a system Button that toggles the value, and for assistive technology
it is replaced by the system's own Toggle on the same value and label (accessibilityRepresentation), as Checkbox's is,
so assistive technology meets the toggle's role, its traits and its value, on or off, and no button (decisions/0001, Q6,
revised after the audits). The focus ring is the system's, so the focusRing bindings do not apply, as for Button. The
high-contrast outline follows colorSchemeContrast, as Button's does. The hit area is laid out, not only hit-tested: a
frame of at least size.target.minimum high and across around the drawn chip, as Checkbox's square is (Checkbox's
decisions/0001, P17; decisions/0001, Q11), every point of it taking the press; the accessibility shape is the drawn
capsule (contentShape(.accessibility, …)), as Button's is.

### iOS

Hover only with a pointer, on iPad; an iPhone never enters it. The hit area is at least 44 pt high and 44 pt across
around the 28 pt chip. Measured on iOS 26.3 as XCUITest reads the hierarchy, not with VoiceOver itself: the selectable
chip is a switch with its label and its value 0 or 1, never selected, and no button, the text-only chip too; the
pressable chip a button with its label, never selected; the static chip its text; the disabled samples not enabled; a
truncated label the whole name. Under the pressable chip XCUITest lists nothing: the icon and the check are hidden, then
represented by nothing, as a westron Button's icon is (#131). The element's frame is the 44 pt hit area, not the drawn
capsule, with contentShape(.accessibility, …) set as Button's is.

### macOS

The hit area is at least 28 pt high and 28 pt across around the 24 pt chip. Hover starts and ends at the drawn capsule,
not in the hit area's margin nor in the corners of the capsule's frame beyond its round ends: the pointer's place in the
chip's frame is tested against the capsule (onContinuousHover), since onHover reports the whole frame whatever its
content shape (decisions/0001, \"Measured on macOS\"). The click is taken in the whole hit area. The system's focus ring
follows the drawn capsule (contentShape(.focusEffect, …)), as Button's does. The selectable chip's representation is the
system Toggle, a checkbox on macOS, as Checkbox's is. Measured on macOS 26.7 as XCUITest reads the hierarchy, not with
VoiceOver itself: the selectable chip is a checkbox with its label and its value 0 or 1, never selected, and no button;
the pressable chip a button with its label and nothing under it; the static chip a text whose words are its value; the
disabled samples not enabled; a truncated label the whole name. The element's frame is the 28 pt hit area, and a click 1
pt above the drawn capsule toggles. Keyboard focus follows the system's controls, as Checkbox's does; it is not
measured, since keyboard navigation was off on the Mac that ran the tests.

### watchOS

As plain as the schema allows until #34 decides the watchOS subset of westron's components: no pointer, so no hover, and
no keyboard focus to draw. The style is the same code as on iOS. The hit area is at least 44 pt high and 44 pt across,
size.target.minimum, around the 32 pt chip, size.control.s. The pilot has no watchOS screen with a chip.

## Topics

### Its types

- ``ChipVariant``
- ``Westron/Category``
