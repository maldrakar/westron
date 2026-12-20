# Disclosure

The collapse chevron of a group that folds and unfolds: westron's style on the platform's own disclosure group, which
keeps its role, its expanded or collapsed value and its binding.

## Markup

A native element with the class `westron-disclosure`; westron's stylesheet draws it, and nothing of the page's own may
redraw or imitate it. The options are data attributes on it, `data-variant`, which has no default: every instance writes
it.

```html
<div class="westron-disclosure" data-variant="chevron" style="inline-size: 14em"><div class="westron-disclosure__label"><p class="westron-text" data-role="body.strong" id="disclosure-variant-chevron-rest-cell-label">Groceries</p></div><button type="button" class="westron-disclosure__chevron" aria-expanded="false" aria-controls="disclosure-variant-chevron-rest-cell-content" aria-labelledby="disclosure-variant-chevron-rest-cell-label" data-westron-toggle></button><div class="westron-disclosure__content" id="disclosure-variant-chevron-rest-cell-content" hidden><div style="display: grid; gap: var(--westron-space-50)"><p class="westron-text" data-role="body.regular" style="color: var(--westron-color-text-secondary)">Milk, eggs, bread</p><p class="westron-text" data-role="body.regular" style="color: var(--westron-color-text-secondary)">Apples and pears</p></div></div></div>
```

## Options

- `variant`, `data-variant`: `"chevron"`. Required: every instance names one. The chevron; the only variant, so that a
  call reads .disclosureGroupStyle(.chevron). The system's only style name, automatic, is not a value: westron's
  overload would shadow it (decisions/0003). A tree branch and a block header are not variants: they differ in the
  label, not in the control (decisions/0001, P3).

## Slots

- `label`: a child `<span class="westron-disclosure__label">`, as in the markup above.
- `content`: a child `<span class="westron-disclosure__content">`, as in the markup above.

## States

- `expanded`: `aria-expanded="true"` on the chevron, and the content without `hidden`; `bundle.js` toggles both on a
  press of a chevron with `data-westron-toggle`.
- `hover`: `:hover`, under a pointer that hovers. `data-westron-state="hover"` draws it in a still frame, a mockup's or
  a prototype's.
- `focus`: `:focus-visible`, from the keyboard; a click draws no ring. `data-westron-state="focus"` draws it in a still
  frame, a mockup's or a prototype's.
- `pressed`: `:active`, while a press is held. `data-westron-state="pressed"` draws it in a still frame, a mockup's or a
  prototype's.
- `disabled`: the native `disabled` attribute on the chevron, or `aria-disabled="true"` on it: either dims it and stills
  its hover and press, and `bundle.js` toggles neither.

## Accessibility

- Role: `disclosure`. Every instance needs an accessible name. Announced: `expanded` as expanded, `disabled` as
  disabled.
- The platform's own disclosure: one element, the chevron, in the cell's frame, with the role the platform's own
  disclosure control has and its value, expanded or collapsed, where the platform gives one, in the platform's words;
  named by the label's text, or by the row's title when the label is a list's row; activating it toggles the group. On a
  platform whose own disclosure control is a button that SwiftUI gives no value (iOS, measured), the chevron is that
  button and its value is the state in words, "Expanded" or "Collapsed", localized, as Button's loading is
  (decisions/0001, "Measured"). The chevron is never named after its glyph or its action ("Expand", "Fold"): the role
  and the value say what it does, as the system's own disclosure triangle does. The label stays its own element or
  elements, with its own action if it has one, read before the chevron, so the label's words are read twice in a row,
  once for the label and once as the chevron's name (decisions/0001, Q4, kept). The glyph itself is decorative and
  hidden. The content is read only while the group is expanded. In disabled, the chevron is announced as unavailable.

## On the web

ARIA's disclosure pattern on a native `<button>`, with westron's CSS:
`<div class="westron-disclosure" data-variant="chevron">``<span class="westron-disclosure__label" id="groceries">`Groceries`</span>``<button type="button" class="westron-disclosure__chevron" aria-expanded="false" aria-controls="groceries-items" aria-labelledby="groceries" data-westron-toggle>``</button>``<div class="westron-disclosure__content" id="groceries-items" hidden>`…`</div>``</div>`.
The group is the element with the class and data-variant="chevron", the only value, which every group writes as the
contract gives the option no default (the stylesheet draws the same without it); the label is any element of the
product's with westron-disclosure__label, and the chevron an empty `<button>` after it, named by the label through
aria-labelledby, never after its glyph, with aria-expanded, true or false, and aria-controls naming the content,
westron-disclosure__content, which the native hidden attribute hides while collapsed. Where the label is a ListRow the
row is the group's first child and the chevron the row's last, named by the row's title's id; a tree's group is the
product's `<li>`, its content a list, whose margin, padding and markers the content's style removes. Outside a ListRow
the header is at least as high as the chevron's cell: the label's first line is padded down by max(0px, (cell - 1lh) /
2), so that the cell, centred on that line, stays inside the header and above the content. Not `<details>` and
`<summary>`: a summary toggles on the whole header, while only the chevron toggles here (decisions/0001, Q1). expanded
is aria-expanded="true"; disabled the button's native disabled or aria-disabled="true", either of which dims the cell
and stills its hover and press, and which the label does not reach, so a ListRow disabled alone keeps a chevron that
folds; hover (under a pointer that hovers, @media (hover: hover)), pressed and focus are the button's :hover, :active
and :focus-visible, and data-westron-state on the chevron forces them in a still frame. westron.js keeps the state of a
chevron with data-westron-toggle: a click, from a pointer, Space or Enter, that no handler before it cancelled flips
aria-expanded and sets hidden on each element aria-controls names, to match; a disabled or aria-disabled chevron is left
alone. The platform has no element whose state is a button's aria-expanded, so one attribute of the library's script
does what a product would otherwise write for every group; a product that keeps the state itself, in a framework's
model, leaves the attribute out, or calls preventDefault() on the click, and sets both attributes. The chevron's cell is
hitArea.size across and high, or a line of the text around it where that is more, with no cap at the largest text sizes,
centred on the header's first line, its line box, not its first baseline, a capsule; its circle, indicator.size or a
line, takes indicator.background in indicator.hoverMotion, indicator.pressMotion while pressed; the glyph is the
registry's chevron, a mask 0.8em square, SF Symbols' small scale, of one stroke that does not follow the label's weight,
in chevron.color, turned a quarter to the trailing side while collapsed, right or left by :dir(), and down while
expanded, the turn a transition of rotate in chevron.turnMotion; pressed scales it to 98 % in indicator.pressMotion;
disabled dims the cell once at indicator.opacity. The content stands under the header, flush with its leading edge; its
reveal and its fold fade its opacity in content.revealMotion, its height at once, hidden after the fade (a transition of
display, allow-discrete). The reveal fades from an @starting-style that holds while the chevron is hovered or focused, a
person's press, whoever unhides the content, westron.js or the product: content drawn expanded with the page, or
unhidden while the chevron is neither hovered nor focused, appears at once, so nothing fades in at load. Under reduced
motion the chevron points its new way at once, the press loses its scale and the content fades in motion.fade.
alignsLeaves is data-disclosure-aligns-leaves on the tree's element, which a ListRow leaf reads to keep the chevron's
column. The focus ring is the shared outline of westron.base, stroke.focus in color.border.focus, space.focus-offset off
the round cell (decisions/0020, point 6.2, taken in #156); the glyph prints, and under forced colors it is CanvasText,
GrayText while disabled. Differences from Apple: the focus ring is westron's, where Apple's is the system's; the group's
height changes at once and the content only fades in motion.unfold (--westron-motion-unfold-*) when unfolding and
motion.fold (--westron-motion-fold-*) when folding shut, where Apple runs a guide-safe clipped curtain in motion.unfold
and motion.fold; Firefox, which has no transition of display, folds at once with no fade out, and fades the reveal as
the others do; a reveal the product makes with no press, the chevron neither hovered nor focused, does not fade; the
cell grows with the text past xxxLarge, where Apple's stops; the glyph keeps its stroke under the label's weight, where
Apple's symbol takes the text role's weight; the chevron is centred on the label's first line, where Apple's sits on its
first text baseline; the chevron is a button with aria-expanded, announced as expanded or collapsed in each browser's
words, where macOS's is a disclosure triangle with the value 1 or 0; the arrow keys do not expand or collapse it, as
they do on macOS, Space and Enter toggle it; hover begins in the cell's whole hit area, where Apple's begins at the
drawn circle.

## Behaviour

The group is a header and the content under it; the header is the product's label and, at its trailing end, the chevron.
Only the chevron folds and unfolds the group: the label is the product's and keeps whatever it does, such as a list's
row that opens the list or a block's title that opens the block as a screen (decisions/0001, Q1). The chevron is the
icon registry's chevron glyph in color.icon.tertiary, sized and weighted by the text role that reaches the style, at the
platform's small symbol scale: a role the label sets inside itself does not reach it, a ListRow label gives it the row's
slot role, and a product sizes it by a heading label by setting that role on the group rather than inside the label;
sitting on the label's first text baseline as a letter does (design-language/07, "Size relative to text"). It points
down while the group is expanded and to the trailing side while it is collapsed, right in a left-to-right layout and
left in a right-to-left one, and it turns a quarter between them, away from the trailing side as the group opens: its
direction is the cue of the state, never its color. Its cell stands after the label, at the header's trailing edge, the
only placement (decisions/0001, Q3). Where the label is a ListRow (#119) the cell is the row's last trailing item,
inside the row, container.trailingGap after the trailing slot, so that the row's background, hover, selection and
sideways pinning run under it (decisions/0001, Q2); where the label is anything else, the style places the cell after
the label itself, at the header's trailing edge, on the label's first text baseline. A tree branch and a block header
differ only in the label the product passes (decisions/0001, P3). The content stands directly under the header, flush
with its leading edge, with no indentation and no gap of the style's own: a branch's child rows are indented by their
own nesting level, a block's rows are not indented at all. The cell is a laid-out frame at least size.target.minimum
high and across, 44 pt on iOS and 28 pt on macOS, the glyph centred in it, so that it never hands its presses to the
label beside it, nor takes the label's. Under the pointer the cell shows a circle of size.control.s, growing with the
glyph up to the xxxLarge text size as a ListRow's horizontal structure does, in color.background.hover; the hover begins
and ends at the drawn circle, not at the hit area around it. Pressed, the circle is color.background.pressed and the
chevron scales down to 98 %, in motion.press; the hover tint changes in motion.fade. A toggle by the chevron or the
keyboard unfolds open in motion.unfold, the tactile spring motion of a branch or section unfolding, and folds shut in
motion.fold, quicker on an ease curve with no spring (design-language/05; decisions/0002, 0003): the chevron's turn, the
content's reveal inside a guide-safe clipped curtain that reveals top-down by at most half the first subview's height at
solid opacity so ancestor border.guide lines stay continuous and distributes spring overshoot evenly across contiguous
child ListRow vertical padding so guides never break, and whatever stands after the group, which moves with it. Folding
runs in reverse in motion.fold, keeping outgoing content mounted until the transition settles while disabling hit
testing and hiding it from assistive technology immediately, and smoothly retargeting if reversed mid-flight. A change
of the binding made by the product moves as the product's own transaction says (jumping straight to the resting state
with no curtain animation when the transaction carries no animation). Under Reduce Motion motion.unfold and motion.fold
take their reduced form (decisions/0013): the chevron points its new way at once, with no turn, the group's height and
whatever stands after it change at once with no vertical slide, and the content fades in or out where it stands in
motion.fade, the fade westron has; chapter 05's cap of 150 ms for travel's reduced fade has no token yet (chapter 05,
open question 1; decisions/0001, "Open"); the press keeps its tint and loses its scale. Disabled draws the chevron and
its cell at opacity.disabled, with no hover or press; the group keeps its expansion, and the label and the content are
the product's, which .disabled reaches as it reaches any view. Disabled is the group's: the cell takes its enabled state
and its look from the group, not from its label, so a label disabled alone, a ListRow or any other, leaves the chevron
enabled, drawn whole and folding the group, the same whatever the label is; a disabled row is not pressable, but folding
is navigation (the ListRow contract). A ListRow that draws the cell does not dim it with the rest of a disabled row, so
a disabled group's chevron is drawn at opacity.disabled once, by itself, whatever its label. The chevron meets 3:1 as a
non-text glyph on the canvas, the surface, the sunken ground, the hover and pressed tints and a selected row, 4.5:1 in
high contrast (color.icon.tertiary's declared pairs). A leaf in a tree, a row with nothing to fold, lines up with the
branches beside it when the product sets the context alignsLeaves on the tree (`context`).

## On the platforms

What a platform agent writes for each attribute, generated from the contract; the westron skill's card for `disclosure`
has the rest.

| Contract | HTML | SwiftUI |
|---|---|---|
| `variant`: `chevron` | `data-variant="chevron"` | `.disclosureGroupStyle(.chevron)` |
| state `expanded` | `aria-expanded="true"` | the group's `isExpanded` |
| state `hover` | `:hover` | the system's, under a pointer: a Mac, an iPad with a pointer; touch never enters it |
| state `focus` | `:focus-visible` | the system's keyboard focus |
| state `pressed` | `:active` | the system's, while a press is held |
| state `disabled` | `disabled` | `.disabled(_:)`, the system's |

<!-- Generated from spec/components/disclosure/disclosure.spec.yaml, platforms/web/src/components/disclosure.css and tools/Sources/WestronTools/Web/WebMatrixCells.swift by `tools/westron generate`. Do not edit: change the sources and generate again (platforms/web/design-system/README.md). -->
