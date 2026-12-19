# TextField

A field a person types text into: westron's style on the platform's own text field, which keeps editing, selection,
input methods, the keyboard and the system's text input.

## Markup

A native element with the class `westron-text-field`; westron's stylesheet draws it, and nothing of the page's own may
redraw or imitate it. The options are data attributes on it, an absent one meaning its default, but `data-variant`,
which has none: every instance writes it.

```html
<div style="display: grid; gap: var(--westron-space-200); inline-size: 14em; padding: var(--westron-space-100)"><input class="westron-text-field" data-variant="framed" style="inline-size: 100%" aria-label="List name" placeholder="Untitled"><input class="westron-text-field" data-variant="framed" style="inline-size: 100%" aria-label="List name" placeholder="Untitled" value="Groceries"></div>
```

## Options

- `variant`, `data-variant`: `"framed"`, `"inline"`. Required: every instance names one. No default: every use names its
  variant. The system's own style names (automatic, plain, roundedBorder, squareBorder, bordered) are not values:
  westron's overload would shadow them (decisions/0003).
- `size`, `data-size`: `"s"`, `"m"`, `"l"`. Absent: `"m"`. framed: the height is size.control.s, m or l, 24, 32 and 40
  with a pointer (macOS), 28, 36 and 50 on iOS and iPadOS, 44 on watchOS, as a minimum, so the field grows with its
  text; its padding follows the size, and its text is body.regular at every size. A field drawn below
  size.target.minimum, the platform's recommended target, 28 pt on macOS and 44 pt on iOS, keeps a hit area of that
  height (design-language/08): at s on macOS, at s and m on iOS. inline takes its height and its text role from its
  context, so the size changes nothing on it.
- `lines`, `data-lines`: `"single"`, `"multiple"`. Absent: `"single"`. single is a field of one line, whose text scrolls
  sideways, such as a list's name; multiple is a field whose text wraps and which grows a line at a time, such as a
  card's notes. framed draws single as a capsule and multiple as a rounded rectangle, whose corners do not cut into its
  lines as a capsule's ends would, its lines held off its top and bottom edges by a padding that, at the default text
  size, makes a field of one line as tall as a single one of its size, and that does not grow with the text, as the
  minimum heights do not; inline draws both alike. On Apple it is the system field's own axis
  (platforms.apple.systemOptions).
- `leadingIcon`, `data-leading-icon`: a name of the icon registry, the section "Icons". Absent: no glyph. The glyph at
  the field's start, a name of the icon registry that names what the field is for, never an action, or none, which draws
  no glyph there and gives the text that room. A search field's magnifier. It is decoration and says nothing to
  assistive technology, so the field's label still names the field.
- `trailingIcon`, `data-trailing-icon`: a name of the icon registry, the section "Icons". Absent: no glyph. The glyph at
  the field's end, a name of the icon registry that names what the field is for, never an action, or none, such as a
  number sign at the end of a field that holds a tag's name. Decoration, as the leading one. A glyph that acts when it
  is pressed, or draws an action, such as a clear mark or a microphone that starts dictation, is not this option
  (decisions/0003-icons-at-the-start-and-the-end.md).

## Slots

- `label`: the element's content.
- `placeholder`: the element's content.

## States

- `focus`: `:focus-visible`, from the keyboard; a click draws no ring. `data-westron-state="focus"` draws it in a still
  frame, a mockup's or a prototype's.
- `disabled`: the native `disabled` attribute.

## Accessibility

- Role: `textField`. Every instance needs an accessible name. Announced: `disabled` as disabled.
- Every field has an accessible label that names what it holds ("List name"), also where no label is visible; a
  placeholder is not a label, since it disappears as the person types. The text is the field's value. In disabled, the
  field is announced as unavailable. A glyph at the start or the end is decorative and hidden: it never names the field,
  and a magnifier does not make it a search field. A field a person searches with is named for what it searches
  ("Search", "Search lists") and announced as a search field wherever the platform has that role: the product says so,
  as it gives the label, since westron cannot tell from a glyph what a field is for (platforms).

## On the web

westron's style on a native `<input>`, and on a `<textarea>` for several lines, which keep editing, selection, input
methods, autofill and the keyboard. lines is the element, as on Apple it is the system field's axis: a `<textarea>` is
multiple, an `<input>` single, so no attribute carries it. A field without a glyph is the bare element with the class
and the options:
`<input class="westron-text-field" data-variant="framed" aria-label="List name" placeholder="Untitled">`. An `<input>`
takes no children, so a field with a glyph is a `<label class="westron-text-field">` around the control, which carries
the class, the options and data-leading-icon or data-trailing-icon, and draws the fill, the glyphs and the ring; the
control inside is westron-text-field__input, with no frame of its own. The `<label>` makes a press on a glyph or the
padding focus the field and adds no name: the control keeps its own, aria-label or a product's `<label for>`, since a
`<label>` cannot hold another. The glyphs are the wrapper's ::before (leadingIcon) and ::after (trailingIcon), masks of
westron's web glyphs over color.text.secondary, at the text's size, 1em, in a line's box beside the first line,
container.gap from the text; they take no press of their own and are in no accessibility tree; the start and the end
follow the writing direction. data-variant is required, as the contract gives it no default; without it only
westron.base's reset draws; data-size is m when absent. disabled is the native disabled, focus :focus-visible, which a
text field matches whenever it has focus, on the control or inside the wrapper. A framed field of one line is a capsule,
a border-radius of 9999px, at least container.height high, or a line of its text where that is more, padded
container.paddingHorizontal across and not at all up and down; of several lines a rectangle with container.radius, held
off its top by container.paddingVertical and off its bottom by it or by what one line lacks of container.height,
whichever is more, so that one line in it is container.height high. A framed field's minimum height, container.height or
a line where that is more, is its min-block-size, which replaces a flex or grid item's automatic minimum, so that a
layout that offers less height does not squeeze a field of one line. A field of several lines has as many lines as its
text and a product's max-block-size give, set on the bare `<textarea>` or on the one inside the `<label>`, and scrolls
past them. The placeholder is ::placeholder in color.text.placeholder at full opacity in every engine. Several lines,
the bare `<textarea>` or the `<label>` around one, fill the width they are given (inline-size: 100%), as Apple's field
takes the width offered, so that a `<textarea>` grows a line at a time, and not in width, where the browser sizes a
field by its content (field-sizing: content), and otherwise keeps the rows the product gives it; it is never resized by
hand. The product may give it its own width, an inline-size or a flex basis, which wins; where its container sizes
itself by its content (an auto grid column, an inline-block, a float, an absolutely placed box), the field is as wide as
its text, and the product gives it, or the container, a width. A one-line field keeps the width the browser gives an
`<input>`. A search field is `<input type="search">`, the searchbox role, named by the product as the accessibility
block says; the engine's clear button and decoration are hidden, as a glyph never acts. The focus ring is an outline,
focusRing.color and focusRing.width, touching a framed field's edge (outline-offset 0) and space.50 off an inline one:
the shared ring's color and width, which its bindings give, at an offset of its own, not space.focus-offset
(decisions/0020, point 6.2, taken in #156). The high-contrast outline follows the themes' high-contrast flag. The glyphs
print (print-color-adjust). Under forced colors a transparent border keeps a framed field's edge inside the same box,
the system drawing it, and the glyphs take the field's text color, FieldText, GrayText when disabled. No JavaScript.
Differences from Apple: a layout that offers a field of several lines less height than its lines, a flex column or a
grid row of a fixed height, squeezes it, as it does any native `<textarea>`, a framed one down to container.height and
an inline one to the height offered (Firefox keeps an inline one's lines in a flex column), and its lines scroll, where
Apple's field takes its text's height; the product gives it room, or limits it with max-block-size; corners are
circular, where Apple's are continuous; the placeholder is color.text.placeholder, which Apple cannot set; the inline
ring lies space.50 off the field on every side, where Apple's lies space.100 across and space.50 up and down; an inline
field's hit area is its text's box and is not extended to size.target.minimum, where Apple takes a tap on the line's
frame; a framed field's hit area is the field, as Button's is, so that a size drawn below size.target.minimum takes
presses only in what it draws (s under a fine pointer, 24 px against 28 px; s and m under a coarse one, 28 and 36 px
against 44 px), where Apple keeps a hit area of the target's height; under a coarse pointer the browser's own touch
adjustment does the rest; the field is named by aria-label or a `<label for>`, as Apple's product gives
.accessibilityLabel; the glyphs stand in a flex row beside the control, the first line's box, and not on its first
baseline as Apple measures it; Firefox sets a one-line `<input>` no tighter than its font's normal line, a pixel taller
than heading.small's 1.294 in Onest. The context animatesFromRow is data-text-field-animates-from-row on the field or an
ancestor (data-text-field-animates-from-row="false" turns it off): on a single-line framed field (an `<input>` or a
`<label>` without a `<textarea>`), CSS keyframes bloom the capsule fill, high-contrast outline and focus ring from
transparent on motion.fade and, when data-leading-icon is absent, slide padding-inline-start from 0 to
container.paddingHorizontal on motion.toggle; under prefers-reduced-motion: reduce horizontal travel is dropped while
the surface and focus-ring fades stay (decisions/0005).

## Behaviour

framed is a field that stands on its own, such as the name field in a list's row: filled with color.background.muted,
the secondary button's fill, with no outline; on one line it is the platform's capsule, its ends round at any height,
and on several lines a rounded rectangle, since a capsule's ends would cut into its lines (option lines). The fill
stands about 1.1:1 off the canvas in light and 1.2:1 in dark, below the 3:1 that WCAG 1.4.11 asks of a component's
boundary: a deviation the owner accepted on 2026-11-20 for the standard themes, which design-language/08 records with
the measured values (decisions/0002). In the high-contrast themes a framed field also draws an outline,
color.border.strong at stroke.thin, over its fill, in every state, as the secondary button does: the fill stays as quiet
there, and a control a person must find meets the non-text target in high contrast. The bindings below cannot say this,
since a case has no contrast key, so this description is the contract for it, as Button's is for its outline. inline is
a field set into a text it belongs to, such as the title and the notes inside an open task card: no fill, no outline and
no padding, in the text role and the text color of its context. Focus is westron's ring, color.border.focus at
stroke.focus, around the field in both variants, on iOS, on macOS and on the web; around a framed field it lies against
the field's edge, outside it with no gap, and follows the field's shape, the capsule or the rounded rectangle; the
system's own focus ring is turned off where it has one. watchOS enters no focus. Disabled draws the whole field at
opacity.disabled, with no colors of its own (design-language/08). The placeholder is in color.text.placeholder. A field
may carry a glyph of the icon registry at its start, at its end or at both (leadingIcon, trailingIcon). A glyph is
decoration, never a control: it is hidden from assistive technology, a touch or a click on it is one on the field, which
it focuses, and it adds nothing to the focus order. So a glyph names what the field is for, as a magnifier, a calendar
or a number sign for a tag does, and never draws an action the person could expect to perform, such as a microphone, a
clear mark or a chevron: an inert microphone beside the keyboard's real dictation key misleads, and Voice Control cannot
act on it. Such a glyph waits for a slot for a control, which this version does not have (decisions/0003, second
revision of 2026-11-22). It stands inside the field, on its fill and inside its focus ring: at the field's horizontal
padding from the field's edge and container.gap from the text, beside the first line of a field of several lines, on
that line's baseline, as a letter of it would; start and end follow the layout direction, so right to left the leading
glyph is at the right. Whether the glyph itself mirrors right to left is the platform's, per symbol, as for any icon:
the magnifier does not, its handle at the lower right in both directions. It takes its size from the field's text,
framed's body.regular or inline's context, at the text's own scale, which is fixed: a scale a context sets for its icons
(smaller or larger than the text, design-language/07) changes neither the glyph nor the room the field leaves it. So it
grows with the person's text size up to the largest text size that is not one of the accessibility sizes, the sizes a
platform sets apart above its standard ones for large text (on Apple that size is xxxLarge, and the accessibility sizes
are accessibility1 to 5; a platform without such sizes caps nothing); at the accessibility sizes the glyph, its gap and
the room the field leaves it stay as they are at that size while the text grows on, since inside a field the width is
what the person types into and the glyph is decoration (a named exception to design-language/07, decisions/0003,
revision of 2026-11-22; the field's padding still grows with the text). There, where a glyph is smaller than its text,
it is centred on the first line instead of standing on its baseline, which would set it low like a subscript; at the
other sizes it stands on the baseline; an empty field of several lines, showing its placeholder, has its first line at
its top, and its glyphs stand on that line's baseline. A glyph never reaches past its room by more than a pixel at
either edge, and the field never grows for one: on framed the room is the field's fill, on inline, which has no fill,
the field's first line. A glyph is about as tall as a line of its text, but standing on the baseline some symbols reach
a little above or below the line and a few are taller than it (the wrench), and at s on one line, at the larger text
sizes, a field is no taller than its line. A glyph whose edges, where it would stand, are each within a pixel of its
room is left there at its own size: scaled down by one pixel it would only blur, and a symbol's ink stops short of its
frame. One that would reach further is fitted: moved the least that puts each edge within a pixel of the room, at its
own size, when it is at most two pixels taller than the room; otherwise scaled down, its proportions kept, to the room's
height, and set in the room. It keeps its own width, so the text keeps its place. The pixel is the screen's: a glyph two
points taller than its room, a point past each edge, stands on a 1x Mac and is scaled on a 2x Mac or a 3x iPhone. It
draws in color.text.secondary in every state, with the placeholder shown or text entered, focused or not; disabled dims
it with the rest of the field. A search field is no component of its own (decisions/0014): it is a framed field with the
magnifier at its start. There is no error state, hint or message in this version: no pilot screen shows one, and a field
marked only by a danger border would tell an error by color alone (design-language/08, "Color is never the only
signal"). The text, and with it a framed field's height, follows the person's text size (design-language/08, "Settings
the person chooses"). A field is never drawn lower than its text needs, in either variant: its height is that of its
lines and its padding, or its minimum height, whichever is more, and a layout that offers it less height does not
squeeze it; a multiline field has as many lines as its text and the product's line limit give, and scrolls past them. By
default a field mounts straight into its resting pose. When a product replaces an existing ListRow's title with an
inline single-line framed field and sets the context animatesFromRow (`context`), the field animates from the row's
resting title pose into its open-field pose: its capsule fill (and high-contrast outline) and focus ring bloom from
opacity 0 to 1 on motion.fade, and when it has no leadingIcon its inline-start text padding glides from 0 to
container.paddingHorizontal on motion.toggle. Under Reduce Motion horizontal travel is dropped so text starts at
container.paddingHorizontal while the capsule and focus ring still fade on motion.fade. inline fields, multiline framed
fields (lines: multiple), fields with a leadingIcon (which keep their icon room stationary and fade only their capsule
and ring), and watchOS do not slide text horizontally (decisions/0005).

## On the platforms

What a platform agent writes for each attribute, generated from the contract; the westron skill's card for `text-field`
has the rest.

| Contract | HTML | SwiftUI |
|---|---|---|
| `variant`: `framed` | `data-variant="framed"` | `.textFieldStyle(.framed)` |
| `variant`: `inline` | `data-variant="inline"` | `.textFieldStyle(.inline)` |
| `size`: `s` | `data-size="s"` | `.textFieldStyle(…, size: .s)` |
| `size`: `l` | `data-size="l"` | `.textFieldStyle(…, size: .l)` |
| `lines`: `multiple` | `data-lines="multiple"` | `TextField(lines: .multiple, …)`, the system's `SwiftUI.Axis` |
| `leadingIcon` | `data-leading-icon` | `.textFieldStyle(…, leadingIcon: …)` |
| `trailingIcon` | `data-trailing-icon` | `.textFieldStyle(…, trailingIcon: …)` |
| state `focus` | `:focus-visible` | the system's keyboard focus |
| state `disabled` | `disabled` | `.disabled(_:)`, the system's |

<!-- Generated from spec/components/text-field/text-field.spec.yaml, platforms/web/src/components/text-field.css and tools/Sources/WestronTools/Web/WebMatrixCells.swift by `tools/westron generate`. Do not edit: change the sources and generate again (platforms/web/design-system/README.md). -->
