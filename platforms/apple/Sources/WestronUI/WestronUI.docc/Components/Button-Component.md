# Button

<!-- Generated from spec/components/button/button.spec.yaml by `tools/westron generate`. Do not edit: change the source
and generate again (decisions/0021). -->

A push button that runs an action: westron's style on the platform's own button, with a label and a leading icon.

From westron's contract `button`, approved: on Apple, a style on `SwiftUI.Button`. The symbols of its call are linked
under In SwiftUI. Its page on westron's site, with the whole contract and the component on each platform:
[Button](https://maldrakar.github.io/westron/components/button.html).

What the text below cites is in westron's repository: a reference such as `decisions/0001` or `#120` points to the
component's own decisions, in `spec/components/button/decisions/`, to westron's decisions, in `decisions/`, or to an
issue; `spec/conventions.md` maps the contracts to each platform's API; a chapter is one of the design language's,
`design-language/`; and a dotted name such as `container.padding` is a binding of the contract to a token.

## In SwiftUI

- ``SwiftUICore/View/buttonStyle(_:size:iconOnly:floating:)``, on `View`
- ``SwiftUICore/View/loading(_:)``, on `View`

## Options

- `variant`, `ButtonVariant`: `.primary`, `.secondary`, `.tertiary`; no default. No default: every use names its
  variant. primary is filled with the accent, the one main action on a screen; secondary is filled with a quiet gray,
  the muted fill; tertiary has no background and an accent label.
- `size`, `ButtonSize?`: `.s`, `.m`, `.l`; left out, the size comes from `controlSize` (`regular` is `.m`). The height
  is size.control.s, m or l: 24, 32 and 40 with a pointer (macOS), 28, 36 and 50 on iOS and iPadOS, and 44, the only
  size, on watchOS. It is a minimum, so the button grows with its text. The hit area is at least size.target.minimum,
  the platform's recommended target (chapter 08), also where the drawn height is smaller, except where the contract's
  platforms block says otherwise (on macOS the drawn button; on iOS its frame and the system's touch tolerance around
  it, which a control nearby shares, and over a list's pressable rows only what it draws). Where an OS lacks a value: on
  watchOS it draws `s` as `m` and `l` as `m`.
- `role`, the system's `SwiftUI.ButtonRole`: the values `default`, `destructive`; by default `default`. destructive
  recolors any variant in the danger colors; it is not a variant of its own.
- `iconOnly`, `Bool`: by default `false`. The same button showing only its icon: a circle whose diameter equals its
  height; padding and gap do not apply. The label is still there as the accessible label.
- `floating`, `Bool`: by default `false`. The button stands over content, outside the layout and any bar, rather than
  among it: secondary on the system's glass from OS 26 and on a raised surface before it, primary on its own fill with a
  shadow. Not for a button in a system bar, toolbar or tab bar, whose glass is the bar's.

## States

- `hover`: the system's, under a pointer: a Mac, an iPad with a pointer; touch never enters it. Never entered on
  watchOS.
- `focus`: the system's keyboard focus.
- `pressed`: the system's, while a press is held.
- `disabled`: `.disabled(_:)`, the system's.
- `loading`: `.loading(_:)`, westron's modifier, on the component: the product passes its own state.

## Accessibility

- Role: `button`. A person can activate it. Announced: `disabled` as disabled, `loading` as busy.
- **Every instance needs an accessible name**: the label the system's own initializer of `Button` takes, its title or
  the view of its `label:`, such as a `Label`, whose title is the name also where only its icon is drawn. westron adds
  no parameter for it. Name what it does or holds, never what it looks like.

The label is the accessible name, also when iconOnly hides it, and names the action (\"More\", not \"Ellipsis\"). An
icon beside a visible label is decorative and hidden. In loading, assistive technology announces the label and busy; in
disabled, the button is announced as unavailable.

## On Apple

role is SwiftUI's own ButtonRole, so no enum is generated for it, which would collide with SwiftUI's: a product writes
Button(role: .destructive), and the style reads configuration.role; any other role draws as default. iconOnly is a
labeled argument of the style, .buttonStyle(.primary, iconOnly: true): the style hides the title, keeps it as the
accessible label and draws the circle. A product's own .labelStyle(.iconOnly) is not the way to it: the style's label
style overrides it, and the style cannot read it to draw the circle (spec/conventions.md). A call without size: takes it
from controlSize (spec/conventions.md). The focus ring is the system's. The shape is SwiftUI's Capsule with its default
continuous ends, as the prototype the owner chose drew it; in icon-only's square frame it draws a circle. The icon
beside the label is set to .imageScale(.small) and laid out with the label in an HStack aligned on .firstTextBaseline;
icon-only draws the glyph at the same small scale. The high-contrast outline follows colorSchemeContrast, as Surface's
line does. floating is a labeled argument too, .buttonStyle(.secondary, size: .l, iconOnly: true, floating: true). A
floating secondary's glass is glassEffect(.regular.interactive(isInteractive), in: Capsule()) inside if #available(iOS
26, macOS 26, watchOS 26, \*), isInteractive false while the button is disabled or loading. Its underlay is the
background behind the label, Capsule().fill(color.background.surface).opacity(opacity.underlay), opaque where
accessibilityReduceTransparency is on (the coordinating agent's decision under the owner's delegation of 2026-11-28,
confirmed by the owner on 2026-12-01), resolved in the button's own environment with the label: one environment for
both, so the two take the same color scheme by construction, the glass's where the glass switches its content's, as they
did in every case seen. The glass is applied after the content, the padding, the frame and the background with the
underlay, as glassEffect asks, so it lies beneath them, and before the content shapes and the disabled opacity, which so
dims the glass and the underlay too; the else branch draws the surface, the shadow and the tints of the bindings. A
floating tertiary or destructive secondary, which the constraints forbid, draws as the same button not floating,
silently: no assertionFailure, while spec/conventions.md's open question 3 is open. These two looks by OS version are
one contract: the platforms block has no field for an OS version, so this description is the record of the difference
(decisions/0015). westron adds no GlassEffectContainer, glassEffectID or glassEffectUnion: a product that sets floating
buttons side by side, or morphs one into another, writes the system's own around them from OS 26. The shadow is
View.shadow(\_:), as Surface's. On iOS and macOS, where SwiftUI.Menu exists, .buttonStyle(\_:size:iconOnly:floating:)
also styles a SwiftUI.Menu's trigger outside system bars with Button's look, loading gate and hidden menu indicator
while leaving its menu items in the system's automatic styles; a Menu in a system toolbar is left unstyled so it takes
the bar's own look.

### iOS

Hover only with a pointer, on iPad; an iPhone never enters it, and westron tracks none in an app laid out as an iPhone's
(the phone idiom), an iPhone-only app on an iPad included, while an iPhone app on a Mac has the Mac's pointer and tracks
it. The button's interaction shape is its frame on every iOS version: what it draws and, beside a capsule's round ends,
the corners of that frame. Where a press in those corners goes depends on what is under the button: 1 pt in from the
frame's top-left or bottom-right corner, outside the capsule, it reaches the button alone and in a card with a tap
gesture, on iOS 17.5 and 26.3; over a list's pressable rows it reaches nothing on 17.5 and the row on 26.3, at every
variant and size (the review of #215). So the hit area is the frame alone and in a tappable card, and what the button
draws over a list's rows. Around it the system's touch tolerance, which westron does not grow: measured on iOS 26.3 it
reached 16 pt past a 32 pt button (#23), and with no other control near it reaches 16 to 19 pt past a button of size s
or m on iOS 26.3 and 27.0 alike (#102). So a size s button reaches the full target only where no other control is within
about 16 pt of it (the owner's decision of 2026-11-21, decisions/0001). How the system shares a gap depends on the
version. Between two secondary icon-only buttons of size s 8 pt apart on an iPhone, from iOS 26.3 a tap in the gap
reaches the closer one; on iOS 17.5 and 18.4 a tap up to 2.5 pt from either reaches it and one 3 to 5.5 pt from the
first reaches neither, the system's arbitration between buttons with a hit region of their own, while SwiftUI's plain
buttons, with none, give it to the closer one. On an iPad with iPadOS 17.5 two plain buttons 8 pt apart leave 3 to 5 pt
of the gap to neither too. These figures before iOS 26 were measured once by hand on simulators (#152): CI's simulator
is iOS 27.0, so nothing before iOS 26 runs there. Over content a person presses, a list's rows or a card with a tap
gesture, the frame keeps every press inside the drawn button on the button, tertiary included, which paints only its
glyphs: a press at the center, 1 pt below the top, 1 pt and half a point above the bottom, 2 pt in from either end and
1.5 pt inside a round end reaches a primary, a secondary and a tertiary on iOS 17.5 and 26.3 (the review of #215): over
a list at sizes s, m and l, with a label and icon-only; in a tappable card only at size m with a label and size s
icon-only; alone at size s with a label and icon-only. Over the list the implementer measured iOS 18.4 too (#152, on a
temporary simulator). Without the frame as its shape, on 17.5 a tertiary over a list took a press only on its label, an
icon-only one none at all, and the row the rest. Past its frame such a button gets no tolerance: a floating button over
a list's rows, on iOS 26.3 and 17.5, takes a press half a point inside its edge, and a press 1 or 4 pt past it, below or
beside, reaches the row, at sizes s, m and l alike, except that on 17.5 a press 1 pt below size m reached neither. So
over a list's rows its hit area is what it draws, and only size l, 50 pt, reaches size.target.minimum: use size l for a
floating button over pressable content on iOS.

### macOS

Return triggers the default action and Escape the cancel action. The hit area is the drawn button, so size s takes
clicks in its 24 pt, below the recommended 28 (the owner's decision of 2026-11-18, decisions/0001): a click outside the
system button's frame misses, a frame grown with an outset and taken back by a negative padding takes clicks inside a
neighbor closer than 4 pt, and a layout frame of 28 breaks the alignment size s is for. A pointer is precise, and the
system's own small controls take clicks in their frame only. The drawn button is a capsule, so the corners of its frame
outside the capsule take no click: less than the rounded rectangle of radius.control took before 2026-11-20 (on
icon-only at s, a click 3 pt in from two edges misses), which follows from the owner's two decisions and waits for the
owner's confirmation (decisions/0003).

### watchOS

One size, m: the Swift enum keeps every size and the style falls back to m. No pointer, so no hover.

## Topics

### Its types

- ``ButtonVariant``
- ``ButtonSize``
