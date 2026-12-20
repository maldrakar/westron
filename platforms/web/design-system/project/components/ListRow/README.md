# ListRow

The core row of a list or a tree: a title, a second line under it, a leading slot and a trailing slot, at a nesting
level with guide lines, on a highlight that shows hover, pressed, selected and a drop onto it.

## Markup

A native element with the class `westron-list-row`; westron's stylesheet draws it, and nothing of the page's own may
redraw or imitate it. The options are data attributes on it, an absent one meaning the default.

```html
<div style="inline-size: 18em"><div class="westron-list-row" data-level="1"><span class="westron-list-row__leading"><span class="westron-icon" data-glyph="tray" aria-hidden="true"></span></span><button type="button" class="westron-list-row__action"><span class="westron-list-row__title">Inbox</span><span class="westron-list-row__subtitle">Due today</span><span class="westron-list-row__trailing"><span class="westron-text" data-role="subheadline.regular" style="color: var(--westron-color-text-secondary)">12</span></span></button></div></div>
```

## Options

- `level`, `data-level`. The row's nesting level: 0 at the top of a tree, one more for each level below. The row is
  indented for each level and, with guides on, draws one guide per level above it.
- `guides`, `data-guides`: `"false"` is false; absent, empty or `"true"` is true, the default. Whether a row at level 1
  or deeper draws its guides. A tree draws them; a picker that indents its rows by level to show where a choice stands,
  as the pilot's "Move to…" sheet does, may leave them out. A row at level 0 draws none either way.

## Slots

- `title`: a child `<span class="westron-list-row__title">`, as in the markup above.
- `subtitle`: a child `<span class="westron-list-row__subtitle">`, as in the markup above.
- `leading`: a child `<span class="westron-list-row__leading">`, as in the markup above.
- `trailing`: a child `<span class="westron-list-row__trailing">`, as in the markup above.

## States

- `hover`: `:hover`, under a pointer that hovers. `data-westron-state="hover"` draws it in a still frame, a mockup's or
  a prototype's.
- `focus`: `:focus-visible`, from the keyboard; a click draws no ring. `data-westron-state="focus"` draws it in a still
  frame, a mockup's or a prototype's.
- `pressed`: `:active`, while a press is held. `data-westron-state="pressed"` draws it in a still frame, a mockup's or a
  prototype's.
- `selected`: `aria-current` on a pressable row's action, or on a static row: the row the view shows.
- `chosen`: `role="radio"` on the action of every row of the choice, `aria-checked="true"` on the chosen one and
  `aria-checked="false"` on the others, the rows in a `role="radiogroup"` with a name; the group's arrow keys and its
  single Tab stop are the product's. `data-chosen` on a static row.
- `disabled`: the native `disabled` attribute on a pressable row's `<button>` action (a link cannot be disabled: a row
  that can be disabled is a `<button>`); `aria-disabled="true"` on a static row. Neither reaches the control at the
  row's start, a check: the product sets `disabled` on it too.
- `dropTarget`: `data-drop-target` on the row, while a dragged row would drop into it.

## Accessibility

- Role: `button`. Every instance needs an accessible name. Announced: `selected` as selected, `chosen` as selected,
  `disabled` as disabled.
- These fields are the pressable form's. Such a row is one element with the role of a button: its name is the title,
  then the second line, then the words of the trailing slot, such as a count, in reading order, so that a person hears
  "Inbox, 12"; activating it is the row's action, and a disabled row has no action to activate. It is announced as
  selected while selected or chosen, once while it is both, and as unavailable while disabled; chosen adds no word of
  its own, so the check that marks it is decorative and carries no label (decisions/0002), and it reaches no other
  element of the row: a Checkbox or a named Icon at the start is not announced as selected. A static row is one element
  of text (role text): it adds no action and no control's role, its title, its second line and the words of its trailing
  slot read as text, in one element, announced as selected and as unavailable as the pressable row is. The control at
  the start, such as the Checkbox of a task's row, stays its own element before the row's, and the Disclosure chevron's
  cell its own element after it, each keeping its own role, value and name: the row never folds a control into its own
  element or turns it into an action of its own, since a system control keeps its own role and traits
  (design-language/08; Chip's decisions/0001, revision B). The words are combined into the row's one element, so the
  title, the second line and the trailing slot hold no control: a text field in the title was measured as part of the
  row's button, its value read as the row's, and a toggle in the trailing slot turned the row into a switch
  (decisions/0001, "Measured"). A task's check, whose name is the task's title, is written with Checkbox's initializer
  that takes no drawn label, so its name is not drawn twice (Checkbox's decisions/0002). An Icon with a label at the
  start, such as a list's kind, is its own element before the row's, read before the row's name; decorative content of a
  slot, an IconTile or an Icon without a label, and the guides are hidden. From level 1 on, the row carries its level as
  more content a person can ask for, "Level" and the level counted from 1, not spoken unless asked (decisions/0001, Q8):
  a row at level 1 gives "Level, 2". Neither the insertion mark nor dropTarget is announced. On a keyboard the pressable
  row is reached and activated as the platform's buttons are; moving between rows with the arrow keys is the
  container's, a List's or the product's tree's, not the row's. A row whose title is a labelled Rule is named by the
  Rule's words and is announced as a heading too, as a labelled Rule is. A row whose content draws no words, such as a
  bare Rule, has no name of its own (decisions/0003); a pressable one needs a name, as every control does (WCAG 4.1.2,
  Name, Role, Value), and the product gives it, by the means and with the limits each platform's block under platforms
  records. So the name that label: required asks for is the words the row draws, or, where it draws none, the name the
  product gives the row; a pressable row with neither is a button with an empty name, which label: required rules out.

## On the web

The class westron-list-row on an element of the product's, an `<li>` in a list or a tree, a `<div>` alone, holding the
slots as children:
`<li class="westron-list-row" data-level="1">``<span class="westron-list-row__leading">``<span class="westron-icon" data-glyph="tray" aria-hidden="true">``</span>``</span>``<button type="button" class="westron-list-row__action">``<span class="westron-list-row__title">`Inbox`</span>``<span class="westron-list-row__subtitle">`Due
today`</span>``<span class="westron-list-row__trailing">`12`</span>``</button>``</li>`. The pressable form is the one
with westron-list-row__action, a native `<button type="button">`, or a link (`<a href>`) where the action navigates,
holding the title, the second line and the trailing slot, so that its name is their words in reading order, "Inbox Due
today 12", and the leading slot, before it, and the Disclosure chevron, the row's last child, stay elements of their
own; the static form has no action, its title, second line and trailing slot children of the row, read as the row's
text. A row with no words, a glyph alone, is named by aria-label on its action, which replaces every word the action
holds, the trailing slot's too ("Inbox, 12 due" for a tray and a count); a static row has no such name: on a `<div>`,
where aria-label is prohibited, Playwright's computation of the name and its ARIA snapshot drop it, and on an `<li>`
they name the list item with it in the three engines, which a screen reader may or may not read, so a static row that
needs a name has words. A list is the product's `<ul role="list">`, a tree's branches Disclosure groups whose content is
such a list; the row adds no role of its own. level is data-level, 1 to 10, or any level through
style="--westron-list-row-level: 12", which wins and which the rows inside the row's element inherit unless they set the
custom property themselves (their data-level does not win over it); selected is aria-current (any value but "false") on
the action, or on a static row, announced as current; chosen is role="radio" on the action of every row of the choice,
aria-checked="true" on the chosen one and aria-checked="false" on the others, the rows in a role="radiogroup" named by
its title, announced as a checked radio, the group's arrow keys and its single Tab stop the product's, as ARIA's radio
group asks, and on a static row data-chosen, which draws and announces nothing; disabled is the action's native
disabled, which a link cannot take, so a row that can be disabled has a `<button>`, or aria-disabled="true" on a static
row; neither reaches a control at the row's start, which the product disables too (a check, `<input disabled>`), so that
a press of it does nothing; dropTarget is data-drop-target on the row. A link as the action takes the page's own color
for links where the page sets one outside westron's layers, as the action and the trailing slot inherit it; the title
and the second line keep theirs. The mark is data-list-row-insertion="top" or "bottom" on the row, at
data-list-row-insertion-level (a deeper one also --westron-list-row-insertion-level), absent for none, the row's
::after, hidden from assistive technology, above the rows beside it. The row is a grid: the leading slot, the words, the
trailing slot and the chevron's cell across, the action a subgrid of the middle columns; the slots stand on the title's
first line, centred on a band one line of the row's text high, with no baseline alignment. A row with a control at the
start or a chevron is padded, above and below alike, to hold the largest frame such a control takes, the target,
size.control.m or Checkbox's 1.2 lines, centred on the first line, so a row of one line with a check or a chip is as
high as one with a chevron. A row of one line with an IconTile in a slot, the tile 1.5 lines (icon-tile.css), is padded
to hold it with space.50 clear above and below, so that the tiles of rows one under another stand apart: at the default
root font size, body.regular's line 22px and the tile 33px, it is 41px under a fine pointer, where the target alone
would give 34px, and 44px, the target's, under a coarse one; a leaf with a tile is as high as a branch with a tile and a
chevron, and a row of two lines keeps its padding. The action's ::after takes presses over the whole row; the leading
slot and the chevron stand above it, the slot letting presses through but for a control in it. The guides are a gradient
on a pseudo-element, under each ancestor level's leading slot, stroke.regular under a coarse pointer, the web's stand-in
for the compact size class, and stroke.thin otherwise; data-pointer="coarse" or "fine" on the row or any element around
it sets the guides and the sizes (tokens.css) of either pointer whatever the device's, the nearest winning, so that a
phone's screen drawn on a Mac takes a finger's. The selected bar and the drop target's ring are the title's ::before and
::after, the row their containing block. A disabled row dims each child but the chevron at opacity.disabled, a Checkbox
at the start, disabled by the product, and a row inside a slot not again, and its selected tint and guides by color-mix
at the same opacity. data-disclosure-aligns-leaves on the tree keeps a leaf's chevron column.
data-list-row-pins-trailing on a tree inside a horizontal scroll container lets each row's text track take its natural
width so deep branches widen the tree, expands every row and container in the tree (ul, ol, div, section and Disclosure
groups) to the widest row's width, and pins the trailing slot and Disclosure chevron at the visible inline-end edge with
position: sticky. Its opaque trailing backdrop matches the container's ground automatically (canvas by default, sunken
inside a sunken Surface or system sidebar, surface inside a raised or dragged Surface or a system sheet or popover) and
can be set for any custom ground via --westron-list-row-ground. A section that is a choice, whose title is a labelled
Rule, is a row whose element is the product's heading, `<h3 class="westron-list-row">`, holding the action, the Rule a
`<span class="westron-rule">` with its label inside the title: a heading inside a `<button>` loses its role, as a
button's children are presentational, and the title's own pseudo-elements are the row's bar and ring. The focus ring is
the shared outline of westron.base, stroke.focus in color.border.focus (decisions/0020, point 6.2, taken in #156), drawn
around the row inside its edge, its offset the negative of stroke.focus in place of space.focus-offset, as rows abut and
one outside would pass under the next row's highlight. The guides, the bar, the ring and the mark print
(print-color-adjust); under forced colors the bar, the drop target's ring and the mark are Highlight and the guides
GrayText. No JavaScript. Differences from Apple: the focus ring is westron's, where Apple's is the system's; the level
is drawn, not announced, as the row carries no aria-level, which only the product's own tree (role tree and treeitem,
with its arrow keys) would; a chosen pressable row is a checked radio, where Apple's is a button announced as selected,
and a chosen static row is not announced, where Apple's is selected; a selected row is announced as current, where
Apple's is selected; the insertion mark moved to another edge or level of the same row moves there at once, where Apple
fades the old one out and the new one in, in motion.fade (moved to another row, the old row's mark fades out and the new
row's fades in, as on Apple); the disabled row does not disable a control at its start, which the product disables,
where Apple's .disabled(_:) reaches it through the environment; the row's spacing is the tokens' pixels at every text
size, where Apple's scales with the person's text size, and the trailing slot stays on the first line at any root font
size, where Apple's moves under the title at the accessibility sizes; the guides follow the pointer, not the window's
size class; a row of one line with an IconTile is 41px under a fine pointer, taller than the 28px target, to keep
space.50 above and below the tile, as the web's body text is 17px, where macOS's system body text is 13pt and its 24pt
tile fits inside a 28pt row; a section whose title is a labelled Rule is a heading holding the row's button, where
Apple's row is one button announced as a heading too; animatesInsertion takes its natural block size at once while
fading opacity in motion.enter (motion.fade under prefers-reduced-motion: reduce), where Apple runs a clipped spring
height curtain (0 to naturalHeight) in motion.enter. The context animatesFromField is data-list-row-animates-from-field
on the row or an ancestor (data-list-row-animates-from-field="false" turns it off): CSS keyframes glide the title and
subtitle's padding-inline-start from space.250 to 0 on motion.leave (dropped under prefers-reduced-motion: reduce),
dissolve a decorative departing framed capsule with high-contrast outline and focus ring behind the words column from
opacity 1 to 0 on motion.leave (motion.fade under prefers-reduced-motion: reduce), and fade the trailing slot and
Disclosure chevron from opacity 0 to 1 on motion.fade (decisions/0005). The context animatesInsertion is
data-list-row-animates-insertion on the row or an ancestor (data-list-row-animates-insertion="false" turns it off): CSS
keyframes fade opacity from 0 to 1 on motion.enter (motion.fade under prefers-reduced-motion: reduce) while the row
takes its natural block size at once (decisions/0007). The context navigation is data-list-row-navigation on the row or
an ancestor (data-list-row-navigation="false" turns it off): the resting title uses typography.body.medium while
selected keeps typography.body.strong (and any product .westron-text[data-role] still wins), and under a coarse pointer
(@media (pointer: coarse) or data-pointer="coarse") the row's vertical padding is calc(space.75 + space.100) while fine
pointers keep space.75 (decisions/0006).

## Behaviour

A product composes its own rows from it, never a westron row per screen (decisions/0014): the pilot's list row, task
row, subtask row, add row and the rows of the "Move to…" sheet are each a ListRow with other westron components in its
slots (decisions/0001, "The pilot's rows, composed"). It is westron's own view: the system has no row outside a List,
and in a List the List keeps what it presents, its swipe actions, its context menu, its reordering and its accessibility
as a list (decisions/0001, Q1 and Q2). The title is the content every row has; the other slots are optional. The slots
hold other components: an IconTile, an Icon or a Checkbox at the start; at the end words and glyphs, such as a count, an
Icon such as a grip or a check, or a static Chip. A control at the start stays its own control: it takes its own press,
which never presses the row, and keeps its own role and value to assistive technology, and the row never toggles it. The
title and the second line hold text and decorative content, never a control: the row's words are one element to
assistive technology, which folds a control among them into the row's element (decisions/0001, "Measured"), so a row
being renamed is replaced by the product's field for that time. The end's words join the row's spoken name, so the
trailing slot holds no control either: a control there turns the row's element into that control's role (measured); the
one control that stands at the end is the Disclosure chevron (#120), which is not a slot but the chevron's cell, below.
This is a known limitation, open for a later revision: the trailing slot's words join the row's name, and the combining
of the row's words into one element cannot keep a control apart from a slot's content, which the row does not see into.
Two ways out were not taken: a trailing slot whose elements stay their own, after the row's element, at the cost of its
words leaving the row's name ("Inbox" without "12"); and a separate place for a control at the end, as the chevron's
cell is (decisions/0001, "Open points"). The leading and the trailing slot take typography.body.regular, the title's
role at rest, so that an Icon there sizes from it; words the product puts there set their own role, such as a count in
typography.subheadline.regular, and a product that sets another role on its title sets it on an Icon beside it too. Two
forms (`forms`). Pressable, a row with an action, such as opening a list or a task: a press anywhere on the row that is
not on the control at its start or on the chevron's cell is the row's action, the whole row's frame its hit area.
Static, a row without an action, such as a subtask's row, whose check is its only control: it adds no action and no
control's role, its words one element of text, and enters no hover, focus or pressed. selected, chosen, disabled and
dropTarget are set on either form by the product, which knows the selection, the choice and the drag. chosen is the row
that holds the current value of a single choice, one row of a group, such as the destination a list stands in now in a
"Move to…" sheet; a choice of several at once is not chosen but a Checkbox at each row's start, a row's on or off.
chosen draws nothing of its own, the row drawn as at rest, and the product marks it with the platform's check,
decorative, in the trailing slot (spec/patterns/choice-list-sheet.md); it is announced as selected, as a selected row
is. selected is the row that is open, its content shown beside it, as in a sidebar, and draws the look below; a row both
selected and chosen is drawn selected and announced as selected once. The title is the row's first line, in
typography.body.regular and color.text.primary; the product may set another text role on it, such as
typography.callout.regular for a nested row's title or typography.body.strong for a row with rows inside it
(design-language/03). The second line, under the title by subtitle.gap, is in typography.footnote.regular and
color.text.secondary: a line of detail or metadata, which may hold other components, such as the meta items of a task,
as long as none is a control. Neither line has a line limit of the row's own: both wrap, and a product that wants one
line sets it below the accessibility text sizes only, so that at those sizes the title wraps instead of shrinking to a
few letters; on one line the title is truncated at its end with an ellipsis and the whole title kept as the accessible
name. The leading and trailing slots stand on the title's first line, centred on it, and keep their own sizes; the title
takes the width they leave. At the accessibility text sizes (accessibility1 and larger) the trailing slot moves under
the title and the second line, from the title's leading edge, so that the title keeps the row's width
(design-language/08, "a row that runs out of width stacks its parts"); the chevron's cell stays on the first line at the
end. The row is at least size.target.minimum high, 44 pt on iOS and watchOS and 28 on macOS, and grows with its text:
its text is padded container.paddingVertical above and below, a slot's frame taller than the title's first line, at the
start or at the end, such as a Checkbox's hit area or a static Chip, may stand in that padding, and the row grows
further only where such a frame would cross its edge, so that a single-line row with a tag at its end is as high as one
without. Its content is padded container.paddingHorizontal at either side, inside its highlight; the leading slot is
container.gap before the title and the trailing slot container.trailingGap after it. The spacing scales with the
person's text size relative to the title's text style, as spacing that belongs to text does (design-language/06), in two
ways. The horizontal spacing, container.indent per level, container.paddingHorizontal, container.gap and
container.trailingGap, and with them the insertion mark's start, scales up to the text size xxxLarge and stops there: at
the accessibility sizes the row's structure keeps its xxxLarge width and the words take the rest, which they need most
there (decisions/0001, "Revision after the review", D2). The vertical spacing, container.paddingVertical and
subtitle.gap, scales at every size, as the text does. The product gives the row its width and places it in its page
margin, as with any layout it builds (design-language/06); the row draws no separator, which the product adds with a
Rule where it wants one. The Disclosure chevron's cell. When a row is the label of a DisclosureGroup in westron's
chevron style (#120), the style hands the row its chevron's cell and the row draws it as the last item at its end,
container.trailingGap after the trailing slot, inside the row's highlight, so that the row's hover, pressed and selected
tints run under it; the cell takes its own press, folding the branch, which never runs the row's action, and is its own
element after the row's, named by the row's title. A row that is no such label draws no cell. A leaf in a tree of
branches, whose trailing slot should stand in the branches' column, draws the same cell empty and hidden, at the same
width and after the same container.trailingGap, when the product sets Disclosure's context alignsLeaves on the tree (the
Disclosure contract's `context`); without it the row reserves nothing (#120; the Disclosure contract's decisions/0001,
"Leaf alignment"; decisions/0001, "The Disclosure chevron's place"). Level and guides. A row stands at a level, 0 at the
top of a tree and one more for each level below; it is indented by container.indent for each level. A row at level n > 0
draws n guides when guides is on: one vertical line per ancestor level, centred under where that level's leading slot is
centred, as wide as the row's own leading slot, but never closer than half container.gap to the start of the next
level's slot, the whole height of the row, so that the rows of a branch join them into continuous lines, in
color.border.guide at guide.width. An Icon in the slot grows with the text at every size while the indent stops at
xxxLarge, so at the accessibility sizes a guide stands half container.gap before the next level's slot instead of under
the slot's centre. A row without a leading slot draws its guides at the start of each ancestor level's slot. The guides
are stroke.thin in a sidebar and on the Mac, and stroke.regular in the compact horizontal size class, a phone's
(design-language/04, "Lines"); the bindings cannot say a size class, so this text is the contract for it. Guides are
decorative: the indent also shows the nesting, and they are hidden from assistive technology. By default a tree wider
than its container never scrolls sideways in the row: the title takes the room the indent and the slots leave, and is
truncated at its end where the product sets one line (decisions/0001, Q3). When a product places a deep tree inside a
horizontal scroll container and sets the context pinsTrailing on the tree (`context`), titles below the accessibility
text sizes take their natural width so deep branches widen the scrollable tree horizontally, while each row's trailing
slot and Disclosure chevron (or empty leaf cell from Disclosure's alignsLeaves) stay pinned at the visible inline-end
edge of the scroll viewport (decisions/0004). The highlight and the states. At rest the row draws no background: it
stands on what the product puts it on. Its highlight is a rounded rectangle at container.radius filling the row's frame,
its corners continuous on Apple and circular elsewhere: under the pointer color.background.hover, pressed
color.background.pressed, selected color.background.selected, and while a dragged item would be dropped onto it, as a
child of it, color.background.accent-subtle with a ring of color.border.insertion at stroke.thick inside its edge, drawn
over the row's content so that the guides do not cross it. The ring means a drop target only, in every theme. A pressed
row is drawn pressed also when it is selected; a selected row keeps its highlight under the pointer. A disabled row
never enters hover, pressed or dropTarget: it is drawn whole at opacity.disabled, its slots and its highlight with it,
with no colors of its own, and takes no press. A disabled row dims what it holds once: the Checkbox at its start, the
one control this contract allows in a slot, is not dimmed again by its own disabled state while it is inside a disabled
row, so that it stands at opacity.disabled as the same control disabled alone does, and keeps its other disabled
behaviour, no hover, no press and announced as unavailable; a row inside a disabled row's slot is not dimmed again
either. What else the slots hold, an IconTile, an Icon, words or a static Chip, has no disabled look of its own.
Disabling a row does not lock its branch's fold: a disabled row is not pressable, but folding a branch is navigation.
The Disclosure chevron's cell, which is not a slot, takes its enabled state and its look from its DisclosureGroup, not
from the row, as it does after any other label: a row disabled while its group is not keeps a chevron that folds and
unfolds the branch, drawn whole, as an enabled control meets its contrast; a disabled group disables its chevron, which
then dims itself once at opacity.disabled while the row dims the rest (the Disclosure contract's disabled). So neither
the chevron's cell nor a Checkbox at the start is ever dimmed twice. Another control put in a slot against this
contract, a Button, a selectable or pressable Chip or a TextField, dims itself as it does alone, inside the row's
dimming: twice. A selected row draws a bar at its highlight's leading edge, inside it: bar.width wide, in bar.color,
from the highlight's top to its bottom each inset by the lesser of container.radius and space.150, clipped to the
highlight, so that it stays visible inside the highlight's leading edge with round ends, in every theme. Selection is so
shown by a mark that is neither the tint, which stands 1.16:1 off the canvas in light, nor the title's weight, which a
product that sets its title's role does not get. A selected row's title is also set in typography.body.strong, its
emphasized weight, where the product has set no other role, a second cue. A selected row that is also a drop target
keeps its bar, which meets the ring's leading side in the same blue. A press tints the row in motion.press and does not
scale it: a row is as wide as its list, and a scale would move its edges against the rows beside it (decisions/0001, Q6;
design-language/05). Hover, selection and dropTarget change the highlight in motion.fade; Reduce Motion keeps these
fades (design-language/05). Drag and drop. The place a dragged row would land between two rows is the mark `insertion`:
Rule(purpose: insertion) (spec/components/rule, #116), drawn over the row's top or bottom edge at the level the drop
would take, from the leading edge of that level's leading slot to the row's trailing padding; no gap opens and no dashed
slot is drawn, on any platform (decisions/0001, Q4). The mark does not travel: moved to another edge or level, the old
mark fades out and the new one in, in motion.fade. It is drawn above the rows beside it in one stack, so that the next
row's highlight never covers the half of a bottom mark that stands on it, and whole beside a disabled row: it shows
where a drop lands, which the disabled row does not own. In a List each row is a cell of its own, which the row cannot
draw above: what a mark shows there differs by platform (platforms; decisions/0001, "The insertion mark in a List").
What a drag carries, the lifted copy, is a ListRow on a dragged Surface; the row it was lifted from stays as the
system's drag leaves it. Neither the mark nor dropTarget is announced: a drag has another way, a menu item or a named
accessibility action, which is the product's (design-language/08, "Every gesture has another way"). Swipe actions are
not this component's: they are the system's .swipeActions in a List, and the pilot's own gesture elsewhere until OS 27
(decisions/0014, open point 3; decisions/0001, "Swipe"). In a right-to-left language the row mirrors: the leading slot
and the indent from the right, the guides under it, the selected row's bar at the right edge, the trailing slot and the
chevron's cell at the left. By default a row mounts straight into its resting pose. When a row mounts in place of an
inline single-line framed TextField (size m) and the product sets the context animatesFromField (`context`), the row
mounts immediately with its live pressability and resting accessibility representation while settling from the field's
pose to the row's resting pose: its leading slot and ancestor guides stay stationary at full opacity, its words column
starts offset at inline-start by space.250 (dropped under Reduce Motion or on watchOS) and glides to 0 on motion.leave,
a non-interactive, accessibility-hidden departing framed capsule (color.background.muted, plus color.border.strong at
stroke.thin in high contrast, and focus ring color.border.focus at stroke.focus outside its edge) spanning from the
words column's inline-start edge to the row's inline-end container.paddingHorizontal edge at height max(size.control.m,
wordsHeight) vertically centred in the row dissolves from opacity 1 to 0 on motion.leave (motion.fade under Reduce
Motion) and unmounts when complete, and any trailing slot and Disclosure chevron cell fade from opacity 0 to 1 on
motion.fade (decisions/0005). When a newly inserted row mounts (a ListRow or a product's inline field row standing in
for a ListRow during creation) and the product sets the context animatesInsertion (`context`), the row unfolds from
height 0 to its natural height (aligned to its top edge, clipped vertically with horizontal bleed so outer focus rings
and leading slots are never clipped, and keeping its full internal natural height and unbroken view identity from frame
0) while fading opacity from 0 to 1 on motion.enter; under Reduce Motion it renders immediately at full natural height
and fades opacity from 0 to 1 on motion.fade, and once settled or when off it passes layout and drawing straight through
with zero resting pixel change and zero steady-state scroll overhead (decisions/0007). For navigation trees (such as a
lists screen or sidebar), setting the opt-in context navigation (`context`) raises the resting title role to
typography.body.medium (keeping typography.body.strong when selected, unless the product sets another role on its title)
and adds space.100 to container.paddingVertical on iOS and under coarse pointers on the web (space.75 + space.100,
matching an inline framed size m TextField row so inline rename has zero vertical shift), while keeping space.75 on
macOS, watchOS and fine pointers (decisions/0006). The row has no size option: the compact density's row sizes arrive
with #33, and the default density is the only one.

## On the platforms

What a platform agent writes for each attribute, generated from the contract; the westron skill's card for `list-row`
has the rest.

| Contract | HTML | SwiftUI |
|---|---|---|
| `level` | `data-level` | `Int` |
| `guides`: `false` | `no data-guides` | `Bool` |
| state `hover` | `:hover` | the system's, under a pointer: a Mac, an iPad with a pointer; touch never enters it |
| state `focus` | `:focus-visible` | the system's keyboard focus |
| state `pressed` | `:active` | the system's, while a press is held |
| state `selected` | `aria-current="true"` | `.selected(_:)`, westron's modifier, on the component: the product passes its own state |
| state `chosen` | `role="radio" aria-checked="true"` | `.chosen(_:)`, westron's modifier, on the component: the product passes its own state |
| state `disabled` | `disabled` | `.disabled(_:)`, the system's |
| state `dropTarget` | `data-drop-target` | `.dropTarget(_:)`, westron's modifier, on the component: the product passes its own state |

<!-- Generated from spec/components/list-row/list-row.spec.yaml, platforms/web/src/components/list-row.css and tools/Sources/WestronTools/Web/WebMatrixCells.swift by `tools/westron generate`. Do not edit: change the sources and generate again (platforms/web/design-system/README.md). -->
