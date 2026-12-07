# Chip

A compact capsule with a short label and an optional leading icon: a tag, a filter, a value.

## Markup

A native element with the class `westron-chip`; westron's stylesheet draws it, and nothing of the page's own may redraw
or imitate it. The options are data attributes on it, `data-variant`, which has no default: every instance writes it.

```html
<label class="westron-chip" data-variant="chip"><input type="checkbox" class="westron-chip__input"><span class="westron-chip__icon"><span class="westron-icon" data-glyph="hash" aria-hidden="true"></span></span><span class="westron-chip__label">Work</span></label>
```

## Options

- `variant`, `data-variant`: `"chip"`. Required: every instance names one. The chip; the only variant, so that a call
  reads .toggleStyle(.chip), .buttonStyle(.chip) and .labelStyle(.chip). No system style of the three bases is named
  chip, and neither is a value of Button's or Checkbox's variant, which share two of the modifiers (decisions/0003;
  decisions/0001, P3).

## Slots

- `label`: a child `<span class="westron-chip__label">`, as in the markup above.
- `icon`: a child `<span class="westron-chip__icon">`, as in the markup above.

## States

- `checked`: the native `checked` attribute or property of the checkbox, which a press toggles.
- `hover`: `:hover`, under a pointer that hovers. `data-westron-state="hover"` draws it in a still frame, a mockup's or
  a prototype's.
- `focus`: `:focus-visible`, from the keyboard; a click draws no ring. `data-westron-state="focus"` draws it in a still
  frame, a mockup's or a prototype's.
- `pressed`: `:active`, while a press is held. `data-westron-state="pressed"` draws it in a still frame, a mockup's or a
  prototype's.
- `disabled`: the native `disabled` attribute; on a static ListRow, `aria-disabled="true"`.

## Accessibility

- Role: `toggleButton`. Every instance needs an accessible name. Announced: `checked` as checked, `disabled` as
  disabled.
- The label is the accessible name, the whole of it also when it is truncated; the icon beside it, and the check in its
  place, are decorative and hidden. These fields are the selectable form's, which the other forms replace in `forms`.
  The selectable form is the platform's own toggle: it keeps the role and the traits of a toggle, is toggled, and is
  announced with its value, on or off, in the platform's words, in either state; it is not announced as selected, which
  would say the state twice (design-language/08, "A system control keeps its own role and traits"). The pressable form
  is a button that is activated, with no checked state. The static form adds no role of its own: its label is read as
  text, and it takes no intents. In disabled, a selectable or pressable chip is announced as unavailable.

## On the web

One look in three forms, each the native element of its job, which the product picks by the markup it writes, with
westron's CSS. Selectable: a `<label class="westron-chip" data-variant="chip">` around
`<input type="checkbox" class="westron-chip__input">`, the optional `<span class="westron-chip__icon">` with an Icon in
it and `<span class="westron-chip__label">`, its checked state, keyboard (Space) and form value the browser's checkbox;
the label's words are the input's name. A checkbox, not a `<button>` with aria-pressed: it is the web's own toggle with
a value, announced as checked or not checked, as macOS's representation of the chip is a checkbox, and it needs no
script to keep its state. Pressable: a native `<button type="button">` with the same slots. Static: a `<span>` with the
same slots, which takes no state and no press. data-variant is required, as the contract gives it no default; without it
only westron.base draws. checked is the input's :checked, disabled the native disabled on the input or the button, hover
:hover under a pointer that hovers (@media (hover: hover)), pressed :active and focus :focus-visible of the button or of
the input inside the label. The capsule is a border-radius of 9999px, its height size.control.s or a line of
footnote.strong where that is more, padding space.125 and gap space.50; the label is one line, cut at its end with an
ellipsis where the chip is given less than it needs. The icon is the symbol's small scale, 0.8em of footnote.strong, on
the label's first baseline, as Button's is. A checked chip draws the registry's check in the icon's place, the icon and
the check cross-fading with motion.fade both ways, which keeps the chip's width; with a label of text alone the check
stands before the label, which the chip grows by with the gap: checking gives it its room at once and fades it in with
motion.fade, and unchecking takes the check and its room away at once. The check is a mask on a pseudo-element, in no
accessibility tree; its motions are CSS transitions, which only a change of the checked state starts, so that a chip
drawn checked, or put into the page again, does not move. The list's color is data-category="`<name>`" on the chip or
any ancestor, the closest one winning, its fill and on-fill for a checked chip in every state (westron.base); an unknown
name, or none, is the accent's three steps. The hit area of the selectable and pressable forms is at least
size.target.minimum high, laid out as a vertical margin around the capsule that the input, stretched over the chip and
its margin, or the button's ::after takes presses in, so the rows of a wrapping bar move apart rather than share it, and
the capsule is at least size.target.minimum wide. The focus ring is an outline around the capsule, focusRing.color and
focusRing.width, space.25 off it, as Button's; westron.base's ring tokens are #156's. The high-contrast outline follows
the themes' high-contrast flag. The check prints (print-color-adjust). Under forced colors a transparent border keeps
the capsule's edge inside the same box, the system drawing it, and the check takes the chip's text color, CanvasText,
GrayText when disabled. No JavaScript. Differences from Apple: the focus ring is westron's, where Apple's is the
system's, so the focusRing bindings apply here; the selectable form is a checkbox everywhere, where iOS announces a
switch; a text-only chip's width changes at once, and its check leaves at once, as Apple's chip does under Reduce
Motion, where Apple otherwise animates both with motion.fade: the check's room is a track of the chip's grid, with the
gap, which no transition can take below nothing; on release from pressed the fill returns in motion.fade, not
motion.press: a CSS transition takes the state it goes to, which cannot tell a release from a hover; the horizontal
minimum widens the drawn capsule, where Apple widens the hit area around it; hover starts in the hit area's margin,
where macOS tests the pointer against the drawn capsule; the accessibility shape is the element's box, the capsule's,
with the selectable form's input over the margin.

## Behaviour

One look in three forms, which the product picks by the control it writes. Selectable: a filter that is on or off, such
as a tag chip of a tag bar; it is in the state checked while it is on. Pressable: a value that opens something when
pressed, such as a card's day, deadline or tag pill, which opens a picker. Static: a value shown and not acted on, such
as the tag in a task row's line of metadata on the Mac, whose row is the control. Which states each form enters is in
`forms`. It is the platform's capsule at any height, its ends round when the text grows (design-language/04), flat, with
no shadow, glass or material. At rest it is filled with color.background.muted, its label in color.text.primary and its
icon in color.text.secondary. Checked, it is filled with the list's color, its label and icon are drawn in the words'
color on that fill, and it shows a mark (design-language/08, "A checked control shows a mark"): the registry's check
glyph in the icon's place, at the icon's size and in icon.color, decorative and hidden from assistive technology. A chip
with an icon swaps its icon for the check while it is on and keeps its width; a chip whose label is only text grows by
the check and container.gap before its label while it is on, as Material's filter chip does. The fill is not the only
sign that it is on (decisions/0001, Q9 and Q5, revised after the audits, where the contrast of each fill is measured).
The list's color comes from the context, the accent when the context sets none, as Checkbox's does. With the accent the
fill is color.background.accent and the words color.text.on-accent; with a list's color the fill is
color.category.`<name>`.fill and the words color.category.`<name>`.on-fill, the roles design-language/02 gives a lit
tag, for each of the twelve list colors. The bindings below are the accent's, since the list's color is the context's
and not an option; this text is the contract for a list's color, and for the check, a glyph and not a token. Under the
pointer and pressed, an unchecked chip's fill takes color.background.muted-hover and muted-pressed, a step each towards
its label, darker in the light themes and lighter in the dark ones, and a checked chip's accent fill takes
color.background.accent-hover and accent-pressed, a step each further from its words, darker in three themes and lighter
in dark high contrast, where the accent is light and its words dark, as the bindings say; a checked chip in a list's
color keeps its fill under the pointer and pressed, since the list colors have no hover or pressed fill (decisions/0001,
Q4). A disabled chip never enters hover or pressed: its fill stays as at rest and it does not scale. A press tints the
fill and scales the chip down to 98 % in motion.press, and Reduce Motion drops the scale and keeps the tint; a hover
tint changes in motion.fade; checking changes the fill and the words' color and brings the check in or out, as a fade,
in motion.fade, and a text-only chip's width changes with them (design-language/05). With Reduce Motion the fades stay,
and a text-only chip's width changes at once, so that nothing slides: the check fades in, and leaves at once with its
room. In the high-contrast themes every chip also draws an outline, color.border.strong at stroke.thin, over its fill,
in every state, as Button's secondary does: the muted fill alone stands about 1.1:1 off the canvas, and a list's fill is
not held to a contrast on the ground (design-language/02, 08). The height is size.control.s, a minimum: the chip grows
with the person's text size and stays a capsule. The label is one line: it never wraps. The product gives a chip the
width its label needs, in a tag bar that scrolls or a row that wraps; truncation is the last resort, since the truncated
words are then whole only to a screen reader: where the container gives the chip less width than its label needs, the
label is truncated at its end with an ellipsis, and the whole label stays the accessible name. The hit area of the
selectable and pressable forms is a laid-out frame at least size.target.minimum high and at least size.target.minimum
across, around the drawn chip, which keeps its own size, centred in it: a chip of one or two letters is narrower than
the target, and its hit area is still the target. Since the frame is laid out, chips side by side never overlap: where a
short chip's frame is wider than its capsule, its neighbors move apart by the difference instead of sharing a gap of 6
pt. Disabled draws the whole chip at opacity.disabled, with no colors of its own. The static form enters no state: under
.disabled(true) or its platform's equivalent it is drawn as it is, undimmed. A chip has no remove button, no size option
and no icon-only form: the pilot needs none of them (AGENTS.md, rule 6).

## On the platforms

What a platform agent writes for each attribute, generated from the contract; the westron skill's card for `chip` has
the rest.

| Contract | HTML | SwiftUI |
|---|---|---|
| `variant`: `chip` | `data-variant="chip"` | `.toggleStyle(.chip)` |
| state `checked` | `checked` | the toggle's value, `isOn` |
| state `hover` | `:hover` | the system's, under a pointer: a Mac, an iPad with a pointer; touch never enters it |
| state `focus` | `:focus-visible` | the system's keyboard focus |
| state `pressed` | `:active` | the system's, while a press is held |
| state `disabled` | `disabled` | `.disabled(_:)`, the system's |

<!-- Generated from spec/components/chip/chip.spec.yaml, platforms/web/src/components/chip.css and tools/Sources/WestronTools/Web/WebMatrixCells.swift by `tools/westron generate`. Do not edit: change the sources and generate again (platforms/web/design-system/README.md). -->
