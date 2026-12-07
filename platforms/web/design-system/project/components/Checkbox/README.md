# Checkbox

The round check that marks a task or a subtask done: westron's style on the platform's own toggle, which keeps its role,
its value and its keyboard.

## Markup

A native element with the class `westron-checkbox`; westron's stylesheet draws it, and nothing of the page's own may
redraw or imitate it. The options are data attributes on it, `data-variant`, which has no default: every instance writes
it.

```html
<label class="westron-checkbox" data-variant="check"><input type="checkbox" class="westron-checkbox__input"><span class="westron-checkbox__label">Buy milk</span></label>
```

## Options

- `variant`, `data-variant`: `"check"`. Required: every instance names one. The round check; the only variant. The
  system's own style names (automatic, switch, button, checkbox) are not values: westron's overload would shadow them
  (decisions/0003).

## Slots

- `label`: a child `<span class="westron-checkbox__label">`, as in the markup above.

## States

- `checked`: the native `checked` attribute or property of the checkbox, which a press toggles.
- `pressed`: `:active`, while a press is held. `data-westron-state="pressed"` draws it in a still frame, a mockup's or a
  prototype's.
- `focus`: `:focus-visible`, from the keyboard; a click draws no ring. `data-westron-state="focus"` draws it in a still
  frame, a mockup's or a prototype's.
- `disabled`: the native `disabled` attribute; on a static ListRow, `aria-disabled="true"`.

## Accessibility

- Role: `checkbox`. Every instance needs an accessible name. Announced: `checked` as checked, `disabled` as disabled.
- The platform's own toggle role, announced as on or off, checked or unchecked, in the platform's words, with the label
  as its name: the task's title. The label is required also where it is not shown beside the circle, as in a row whose
  title is a separate text: such a check draws no label, takes no room for one, and is given the label as its accessible
  name alone, where it is created, as a required argument (hiddenLabel; decisions/0002). The separate title is then
  hidden from assistive technology, so the name is read once. In disabled, the check is announced as unavailable.

## On the web

A native `<input type="checkbox">` drawn round with westron's CSS (appearance: none), its checked state, keyboard and
form value the browser's. Two forms of markup, by whether the label is drawn: with the label beside the circle, a
`<label class="westron-checkbox" data-variant="check">` around `<input type="checkbox" class="westron-checkbox__input">`
and `<span class="westron-checkbox__label">`, so that a press anywhere on the label toggles and the label's words are
the input's name; with it hidden (hiddenLabel), the bare
`<input type="checkbox" class="westron-checkbox" data-variant="check" aria-label="…">`, as in a row whose title is a
separate text. data-variant is required, as the contract gives it no default; without it only westron.base's reset
draws. checked is :checked, disabled the native disabled, pressed :active and focus :focus-visible. The circle is the
input's ::before and the mark its ::after, the registry's check glyph as a mask, so both take presses as the input does
and neither is in the accessibility tree. The circle's diameter is 1.2 line heights of the text around it, 1.2lh, the
text role set on the check or an ancestor, and the mark 0.55 of it; the input's box is the hit area, a square of at
least size.target.minimum and size.control.m, or of the circle where that is larger, the circle centred in it, and the
label stands space.50 from it, its first line centred on the circle. The list's color is data-category="`<name>`" on the
check or any ancestor, the closest one winning, its control and on-control (westron.base); an unknown name, or none, is
the accent. Checking pops the disc and the mark in from 80 % with motion.check, which reduced motion keeps as a fade
with no scale; unchecking fades the disc and the mark out with motion.fade. Both are CSS transitions, which only a
change of the checked state starts, so that a check drawn checked, or put into the page again, does not move; the disc
grows by its size, a registered number (@property --_checkbox-pop), so that the ring at rest keeps its own; a press
scales the whole check, its label included, to 98 % with motion.press, which reduced motion drops. The focus ring is an
outline around the circle, focusRing.color and focusRing.width, space.25 off it; westron.base's ring tokens are #156's.
The high-contrast ring follows the themes' high-contrast flag, as Button's outline does. The circle and the mark print
(print-color-adjust). Under forced colors the ring is a border in CanvasText, with no shadow under it, a checked circle
Highlight with its mark in HighlightText, GrayText when disabled, and the focus ring Highlight. No JavaScript.
Differences from Apple: the focus ring is westron's, where Apple's is the system's, so the focusRing bindings apply
here; the label's gap is space.50 fixed, from the hit area, as Apple's is; the hit area is the input's box alone, the
label's own box taking presses through the `<label>`, where Apple's square takes them and the label beside it too
through its button; the role is the browser's checkbox, a toggle announced as checked or not checked, where iOS
announces a switch; a check with no drawn label is the bare input named by aria-label, the product hiding the separate
title (aria-hidden) as on Apple; a check in a disabled row, which Apple dims through the row, is dimmed only by its own
disabled until ListRow is on the web (#42).

## Behaviour

It is a circle on every platform, never a square box. Unchecked, it is a quiet ring in color.border.default at
stroke.regular, the same for every list. The ring stands about 1.27:1 off the canvas in light and 1.46:1 in dark, below
the 3:1 that WCAG 1.4.11 asks of a component's boundary: in the standard themes a deviation like the text field's, which
the owner accepted on 2026-11-20 for the field, taken for the ring too pending the owner's confirmation;
design-language/08 records it with the measured values (decisions/0003). In the high-contrast themes the ring is
color.border.strong at the same width, which meets the non-text target there. The bindings below cannot say this, since
a case has no contrast key, so this description is the contract for it, as Button's is for its outline. Checked, it is a
disc filled with the list's color with a check mark on it, so it shows a shape and not only a color
(design-language/08): the list's color comes from the context, the accent when the context sets none. With the accent
the disc is color.background.accent and the mark color.text.on-accent; with a list's color the disc is
color.category.`<name>`.control and the mark color.category.`<name>`.on-control, for each of the twelve list colors, the
disc meeting 3:1 as a non-text color on canvas, surface and sunken, 4.5:1 in high contrast. The bindings below are the
accent's, since the list's color is the context's and not an option of the contract; this text is the contract for a
list's color. Checking pops the disc and its mark in with motion.check, the one overshoot in westron: they scale up from
80 % to full size, and the spring's bounce carries them past it and back; Reduce Motion drops the scale and keeps the
fill appearing (design-language/05). Unchecking fades the disc and the mark out in motion.fade, with no pop. A press
scales the check down to 98 % in motion.press, as every control's press does (design-language/05, "Shapes belong to
components"), and Reduce Motion drops that scale too. The circle has no size option: it is sized by the text role of the
label beside it, as an icon is, and grows with the person's text size (design-language/07, "Size relative to text"). Its
hit area is at least the platform's recommended target, size.target.minimum, 44 pt on iOS and watchOS and 28 pt on
macOS, also where the circle is smaller (design-language/08). Disabled draws the whole check at opacity.disabled, with
no colors of its own; at the start of a disabled ListRow the row's dimming is that opacity, and the check does not dim
itself again (the ListRow contract: a disabled row dims its content once).

## On the platforms

What a platform agent writes for each attribute, generated from the contract; the westron skill's card for `checkbox`
has the rest.

| Contract | HTML | SwiftUI |
|---|---|---|
| `variant`: `check` | `data-variant="check"` | `.toggleStyle(.check)` |
| state `checked` | `checked` | the toggle's value, `isOn` |
| state `pressed` | `:active` | the system's, while a press is held |
| state `focus` | `:focus-visible` | the system's keyboard focus |
| state `disabled` | `disabled` | `.disabled(_:)`, the system's |

<!-- Generated from spec/components/checkbox/checkbox.spec.yaml, platforms/web/src/components/checkbox.css and tools/Sources/WestronTools/Web/WebMatrixCells.swift by `tools/westron generate`. Do not edit: change the sources and generate again (platforms/web/design-system/README.md). -->
