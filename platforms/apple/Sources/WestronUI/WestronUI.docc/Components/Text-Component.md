# Text

<!-- Generated from spec/components/text/text.spec.yaml by `tools/westron generate`. Do not edit: change the source and
generate again (decisions/0021). -->

A text role on the platform's own text view: westron adds no text type of its own, only the role.

From westron's contract `text`, approved: on Apple, an extension of `SwiftUI.Text`. The symbols of its call are linked
under In SwiftUI. Its page on westron's site, with the whole contract and the component on each platform:
[Text](https://maldrakar.github.io/westron/components/text.html).

What the text below cites is in westron's repository: a reference such as `decisions/0001` or `#120` points to the
component's own decisions, in `spec/components/text/decisions/`, to westron's decisions, in `decisions/`, or to an
issue; `spec/conventions.md` maps the contracts to each platform's API; a chapter is one of the design language's,
`design-language/`; and a dotted name such as `container.padding` is a binding of the contract to a token.

## In SwiftUI

- ``SwiftUICore/View/textRole(_:)``, on `View`
- ``SwiftUICore/Text/textRole(_:)``, on `Text`

## Options

- `role`, `Westron.TextRole`: a token of `typography`; no default. No default: every call of the role names one. A text
  a component draws in a slot its contract binds to a role, such as a ListRow's title or a Button's label, takes that
  role and needs no call. The values are the tokens under typography, by their path after it, heading.large to
  code.strong, so the contract and the tokens cannot drift. A role is chosen by what the text is, never by its size; a
  product that needs a size the roles do not have asks for a new role (design-language/03). What a product puts in a
  slot that a westron component draws in a role of its own, a text or an icon, takes that role with no `.textRole(_:)`:
  the `label` and `icon` of `Button`, the `label` and `icon` of `Chip`, the `title`, `subtitle`, `leading` and
  `trailing` of `ListRow` and the `label` of `Rule`; a call sets another role there only where that component's article
  allows it.

## Accessibility

- Role: `text`.

The text is its own accessible label; a role adds no trait. A heading role does not make the text a heading for
assistive technology: the product marks a heading where the screen's structure has one, on Apple with
.accessibilityAddTraits(.isHeader). The text scales with the person's text size and never drops below the contrast
target, whatever its size (design-language/02, 08).

## On Apple

The role is the token accessor Westron.TextRole, whose names already follow the tokens, so the call is
.textRole(.heading.large) on any view. Text.textRole(\_:) returns a Text, so that a part of a text keeps its own role
and tracking: inside Text interpolation, Text(\"\\(name) \\(Text(count).textRole(.footnote.medium))\"), and in Text +
Text, which OS 26 deprecates for interpolation. The twin cannot read the environment: its size follows Dynamic Type, but
its tracking is the role's share of a size it reads without the environment (on iOS the size at the default Dynamic Type
size, on macOS the Mac's size, which is the drawn size, on watchOS the size the system gives the text style now) and,
under Bold Text, a role in Onest or Geist Mono keeps its own weight; .textRole(\_:) on a view follows all three. Inside
interpolation, a role in a variable or written in full takes the View modifier and prints a debug description, with a
compiler warning, unless the part is typed as Text first; an untyped let part = Text(…).textRole(…) is no way out, since
it takes the View modifier however the role is spelled (decisions/0001, \"P2 at implementation\"). Font(.body.regular)
gives the face without the tracking, where only a font fits. A role in Onest or Geist Mono is
Font.custom(\_:size:relativeTo:) at its text style's size on that OS, the system font's roles
Font.system(\_:design:weight:); the tracking is recomputed from the size Dynamic Type draws. Under Bold Text
(legibilityWeight .bold) a role in Onest or Geist Mono takes the heavier weight the description names; the system font
does so by itself. Line height is the font's own (design-language/03, \"Tracking and line height\"). The line limit and
truncation are SwiftUI's .lineLimit and .truncationMode.

### watchOS

Every role is drawn in the system font, in its text style at the watch's sizes, with the role's weight; the code roles
in the system's monospaced design. Onest and Geist Mono are not used on the watch, as the research suggests for its
screen size (research\_notes/type-and-icons.md, 3.1). The tracking still applies, as a percentage of the size the watch
draws.

## Topics

### Its types

- ``Westron/TextRole``
