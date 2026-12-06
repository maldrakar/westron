# Checkbox

<!-- Generated from spec/components/checkbox/checkbox.spec.yaml by `tools/westron generate`. Do not edit: change the
source and generate again (decisions/0021). -->

The round check that marks a task or a subtask done: westron's style on the platform's own toggle, which keeps its role,
its value and its keyboard.

From westron's contract `checkbox`, approved: on Apple, a style on `SwiftUI.Toggle`. The symbols of its call are linked
under In SwiftUI. Its page on westron's site, with the whole contract and the component on each platform:
[Checkbox](https://maldrakar.github.io/westron/components/checkbox.html).

What the text below cites is in westron's repository: a reference such as `decisions/0001` or `#120` points to the
component's own decisions, in `spec/components/checkbox/decisions/`, to westron's decisions, in `decisions/`, or to an
issue; `spec/conventions.md` maps the contracts to each platform's API; a chapter is one of the design language's,
`design-language/`; and a dotted name such as `container.padding` is a binding of the contract to a token.

## In SwiftUI

- ``SwiftUICore/View/toggleStyle(_:)-(CheckboxVariant)``, on `View`, taking `CheckboxVariant`
- ``SwiftUICore/View/category(_:)``, on `View`
- ``SwiftUI/Toggle/init(isOn:accessibilityLabel:)-(Binding<Bool>,LocalizedStringKey)``, of `Toggle`, taking
  `Binding<Bool>, LocalizedStringKey`
- ``SwiftUI/Toggle/init(isOn:accessibilityLabel:)-(Binding<Bool>,S)``, of `Toggle`, taking `Binding<Bool>, S`

## Options

- `variant`, `CheckboxVariant`: `.check`; no default. The round check; the only variant. The system's own style names
  (automatic, switch, button, checkbox) are not values: westron's overload would shadow them (decisions/0003).

## States

- `checked`: the toggle's value, `isOn`.
- `pressed`: the system's, while a press is held.
- `focus`: the system's keyboard focus. Never entered on watchOS.
- `disabled`: `.disabled(_:)`, the system's.

## Accessibility

- Role: `checkbox`. A person can toggle it. Announced: `checked` as checked, `disabled` as disabled.
- **Every instance needs an accessible name**: the label the system's own initializer of `Toggle` takes, its title or
  the view of its `label:`. westron adds no parameter for it. Name what it does or holds, never what it looks like.
- A control beside its own title draws no label: write `Toggle(isOn: …, accessibilityLabel: …)`, which requires the
  name, and hide the title beside it from assistive technology.

The platform's own toggle role, announced as on or off, checked or unchecked, in the platform's words, with the label as
its name: the task's title. The label is required also where it is not shown beside the circle, as in a row whose title
is a separate text: such a check draws no label, takes no room for one, and is given the label as its accessible name
alone, where it is created, as a required argument (hiddenLabel; decisions/0002). The separate title is then hidden from
assistive technology, so the name is read once. In disabled, the check is announced as unavailable.

## On Apple

.toggleStyle(.check) on the system Toggle, with the text role set on the toggle, so that the label and the circle share
it: Toggle(task.title, isOn: $task.isDone).toggleStyle(.check).textRole(.body.regular). checked is configuration.isOn.
The list's color reaches the style through the environment: .category(\_:), a shared modifier that takes a
Westron.Category? (nil, the default, is the accent) and cascades like .tint(\_:), set once around a list's rows:
.category(Westron.Category(rawValue: list.color)). It is named for what it sets, not for the check, so that every
westron control that takes the list's color reads it; the contract declares that it reads it (`reads: category`), and
the API parity lint expects the shared modifier from the contracts that read it (decisions/0001, P15 and its revision of
2026-11-24). ToggleStyleConfiguration has no isPressed, so the style's body is a system Button that toggles the value,
drawn by a ButtonStyle, which sees isPressed; the button is the check's activation and its focusable element (keyboard
focus on macOS: platforms.apple.macos). For assistive technology the body is replaced by the system's own Toggle on the
same value and label (accessibilityRepresentation), so assistive technology is meant to meet the toggle's role and value
and no button. The circle's diameter is 1.2 times the line height of the text role that reaches the style, and its hit
area is a square of at least size.target.minimum and at least size.control.m around it, the label beside it included
(decisions/0001, P10, P16, P17; the minimum target since 2026-11-20, when size.control.m on iOS fell below the touch
target, so that no hit area shrank). A row whose title is a separate text writes its check with no drawn label, through
westron's initializer of the system Toggle that takes no label view and requires the accessible name, Toggle(isOn:
$task.isDone, accessibilityLabel: task.title).toggleStyle(.check), with a localized twin for a LocalizedStringKey; the
separate title is hidden from assistive technology, so the name is read once. Its label is an EmptyView that carries the
name (.accessibilityLabel(\_:)), so the style draws the circle's hit area alone, with no gap, and the system Toggle of
the representation takes the name from it: the same on every OS, measured on iOS 17.5 and 26.3 (decisions/0002).
.labelsHidden() also hides the label, and keeps it as the name, only from iOS 18, macOS 15 and watchOS 11, where a
custom style sees it (labelsVisibility); on iOS 17, macOS 14 and watchOS 10 the style draws the label beside the circle,
so a row with a separate title writes the initializer, not .labelsHidden(). The focus ring is the system's, so the
focusRing bindings do not apply, as for Button. The mark is the registry's check glyph. The high-contrast ring follows
colorSchemeContrast, as Button's outline does.

### iOS

The accessibility hierarchy holds the system Toggle of the representation: a switch with its label, its value on or off,
and no button, measured on iOS 26.3 as XCUITest reads the hierarchy, not with VoiceOver itself. On iOS 17.5 the check
with no drawn label was measured the same way, as on iOS 26.3: a switch named by its accessibility label, its value, a
44 pt square with nothing drawn beside the circle (decisions/0002); the rest of the style runs the same code on iOS 17,
not measured there. No hover. The hit area is at least 44 pt, size.target.minimum.

### macOS

The system's checkbox toggle is square; westron's check stays round, as on the other OSes. The accessibility hierarchy
holds a checkbox with its label and its value, and no button, measured on macOS 26 as XCUITest reads the hierarchy, not
with VoiceOver itself, the check with no drawn label included, a checkbox named by its accessibility label in a 32 pt
square (decisions/0002); macOS 14 runs the same code, not measured. The hit area is at least size.control.m, 32 pt,
above size.target.minimum, the recommended 28. Keyboard focus, measured with the Mac's keyboard navigation off: neither
westron's check nor a system Toggle in checkbox style takes focus, from Tab or from code; with .focusable() added, both
take focus and show the system's ring, and Space toggles neither. With keyboard navigation on, Tab and Space are
unverified, pending the owner's run of CheckboxBehaviorTests.testKeyboardFocusAndSpace (decisions/0001, \"Open
points\").

### watchOS

No keyboard focus to draw. The style is the same code as on iOS, the system Toggle of the representation included, and
it compiles for watchOS 10; nothing was measured on watchOS, VoiceOver included. The hit area is at least 44 pt,
size.target.minimum and size.control.m.

## Topics

### Its types

- ``CheckboxVariant``
- ``Westron/Category``
