<!-- Generated from spec/components/list-row/list-row.spec.yaml by `tools/westron generate`. Do not edit: change the
source and generate again (decisions/0016). -->

# ListRow: details

The prose of westron's contract for `list-row`, for the cases its card (`list-row.md`) does not settle. A reference such
as "decisions/0001" or "#120" here points into westron's repository: to the component's own decisions, westron's
decisions or an issue, none of which is in this bundle. Names such as `container.gap` are the contract's bindings of
westron's tokens, how WestronUI draws the component; a product never sets them.

## Accessibility

These fields are the pressable form's. Such a row is one element with the role of a button: its name is the title, then
the second line, then the words of the trailing slot, such as a count, in reading order, so that a person hears "Inbox,
12"; activating it is the row's action, and a disabled row has no action to activate. It is announced as selected while
selected or chosen, once while it is both, and as unavailable while disabled; chosen adds no word of its own, so the
check that marks it is decorative and carries no label (decisions/0002), and it reaches no other element of the row: a
Checkbox or a named Icon at the start is not announced as selected. A static row is one element of text (role text): it
adds no action and no control's role, its title, its second line and the words of its trailing slot read as text, in one
element, announced as selected and as unavailable as the pressable row is. The control at the start, such as the
Checkbox of a task's row, stays its own element before the row's, and the Disclosure chevron's cell its own element
after it, each keeping its own role, value and name: the row never folds a control into its own element or turns it into
an action of its own, since a system control keeps its own role and traits (design-language/08; Chip's decisions/0001,
revision B). The words are combined into the row's one element, so the title, the second line and the trailing slot hold
no control: a text field in the title was measured as part of the row's button, its value read as the row's, and a
toggle in the trailing slot turned the row into a switch (decisions/0001, "Measured"). A task's check, whose name is the
task's title, is written with Checkbox's initializer that takes no drawn label, so its name is not drawn twice
(Checkbox's decisions/0002). An Icon with a label at the start, such as a list's kind, is its own element before the
row's, read before the row's name; decorative content of a slot, an IconTile or an Icon without a label, and the guides
are hidden. From level 1 on, the row carries its level as more content a person can ask for, "Level" and the level
counted from 1, not spoken unless asked (decisions/0001, Q8): a row at level 1 gives "Level, 2". Neither the insertion
mark nor dropTarget is announced. On a keyboard the pressable row is reached and activated as the platform's buttons
are; moving between rows with the arrow keys is the container's, a List's or the product's tree's, not the row's. A row
whose title is a labelled Rule is named by the Rule's words and is announced as a heading too, as a labelled Rule is. A
row whose content draws no words, such as a bare Rule, has no name of its own (decisions/0003); a pressable one needs a
name, as every control does (WCAG 4.1.2, Name, Role, Value), and the product gives it, by the means and with the limits
each platform's block under platforms records. So the name that label: required asks for is the words the row draws, or,
where it draws none, the name the product gives the row; a pressable row with neither is a button with an empty name,
which label: required rules out.

## Behavior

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

## On Apple

A view named ListRow, decisions/0003 point 2: SwiftUI has no row outside a List, and in a List a row is the List's
content, not a control with a style. ListRow(level: 1, action: { open(list) }) { Text(list.title) } leading: {
IconTile(list.icon) } trailing: { Text(count) }, and without an action ListRow(level: 2) { Text(subtask.title) }
leading: { Toggle(…).toggleStyle(.check) }: level an Int, 0 by default, guides a Bool, true by default, the title the
first closure and every other slot optional (spec/conventions.md, "Own components"). The pressable row is a system
Button whose label is the whole drawn row, drawn by a ButtonStyle of the row's, so hover, focus, pressed and disabled
are the system's: hover from onHover, never on watchOS; disabled from .disabled(_:). The controls of the slots, the
check at the start and the chevron's cell at the end, are nested in the Button's label and each takes its own press, the
inner gesture winning, without pressing the row (decisions/0001, "Revision of Q1 at implementation"). A Button merges
its label into one element, so to assistive technology the row is its accessibilityRepresentation: the same layout with
the leading slot's elements as they are, then the words, the title, the second line and the trailing slot, combined into
one element (accessibilityElement(children: .combine)) with the button trait, isSelected while selected or chosen, the
level as custom content and, while the row is enabled, an activate action that runs the row's action, its frame the
words' column at the row's height, at least size.target.minimum, then the chevron's cell. The representation lays the
title out in the role the drawn row draws it in, body.strong while selected. The static row's representation is the
same, its words one element without the button trait. selected, chosen and dropTarget, which the system does not carry,
are shared state modifiers through the environment, named as the states: .selected(_:), .chosen(_:) and .dropTarget(_:),
each a Bool, cascading as .disabled(_:) does (spec/conventions.md, "States the system control lacks"); the product
passes the List's or its own selection, whether the row holds the current value of a choice, and the isTargeted of its
.dropDestination; the representation's words carry isSelected while the row is selected or chosen, and only selected
reaches the drawing. The mark is .insertionMark(_ edge: ListRowInsertionEdge?, level: Int = 0), nil for none, which
overlays Rule(purpose: .insertion) on that edge at that level, one overlay for each edge so that the mark fades and
never slides, with a zIndex above the rows beside it (decisions/0001, Q4). The mark is no element of XCUITest's
hierarchy where its test looks, in a plain stack inside a ScrollView, in a lazy stack and in a List's cells: an element
of type other with no name, with no size or as thin as the mark's line. On iOS, before #205, hidden alone, beside each
marked row of a lazy stack and in each marked List cell the edge's place was such an element with no size and the mark's
line one 2 pt tall, and none was recorded in the plain stack (iOS 26.3). On macOS, where it is hidden alone, the CI
runner, macOS 27.0.1, saw no such element (runs 46349297499 and 46385622583, in both of which that test passed, while
its class failed on another test, #163's testPressOnTheCheckDoesNotPressTheRow). The level, as more content, is
accessibilityCustomContent with the default importance and a localized "Level". The horizontal spacing scales with
@ScaledMetric relative to the title's text style, read under a dynamicTypeSize of at most xxxLarge; the vertical spacing
at the person's size. The leading and trailing slots stand on the title's first line by the first text baseline, which
IconTile and the check give at their centre line. The focus ring is the system's, on the highlight's shape (contentShape
.focusEffect at container.radius), as Button's is; the drawn row's accessibility shape is the highlight's, and the
words' element's its own rectangle at the row's height. The chevron's cell reaches the row through the environment,
package-internal: the Disclosure style sets it on its label, and the row reads it and clears it for its own slots, so a
row inside a slot draws none, tells the style it drew it through a preference, and names it by its title; a leaf's
hidden cell reaches it the same way from Disclosure's .disclosureAlignsLeaves(); no public API of ListRow's
(decisions/0001, "The Disclosure chevron's place"). The row outside a List, in a product's ScrollView, LazyVStack or a
sheet, is the pilot's case, and the only one where no system row exists. In a List the product hands the row's look to
ListRow and keeps the List's behaviors: .listRowInsets(EdgeInsets()), .listRowBackground(Color.clear) and
.listRowSeparator(.hidden) on the row, and no List selection binding, whose own highlight would draw a second selection;
the List keeps .swipeActions, .contextMenu's lift, onMove and .dropDestination, and its keyboard navigation
(decisions/0001, Q2 and "Measured"). A context menu is the system's .contextMenu on the row, never westron's. That a row
is announced as selected only while selected or chosen holds for an Icon in its slots, not for the adapters Image(_:)
and Label(_:icon:), whose check keeps the system's selected trait: a pressable row at rest with Image(.check) at its end
is announced as selected (Icon's decisions/0002, #210). What a row whose content draws no words is, and what names it
(decisions/0003), measured on the iPhone 17 simulator, iOS 26.3 (and on iOS 17.5 where said), not on macOS. With no
label it has no name: pressable, ListRow(action: { … }) { Rule() }, a button with an empty label, selected while chosen;
static, an element of type other with no label and no traits (the one-off probes of #171, iOS 26.3 and 17.5, not kept).
SwiftUI's own .accessibilityLabel(_:) on the row names it: the pressable row stays one button with that name, selected
while chosen and not enabled while disabled; the static row one element of type other with that name (the same probes).
Its limits, each measured on iOS 26.3: the label replaces every word the row draws, the title's and the trailing slot's
alike, so that a bare Rule's row with Text("3") in its trailing slot and a label was one button with the label and no
element held "3", and the label must say them itself or the row draws none (a probe of the review of #171, not kept); it
reaches every element of the row, not only the words' element: a named Icon at the start took the label in place of its
own (the probes of #171), and so did the Disclosure chevron's cell of a branch's row (the review's probe), other
elements at the end not measured; and it sets the element's frame to the row's, its padding included, where with no
label it is the words' column (on iOS 17.5 the row's frame either way). No kept test holds these; the kept tests hold
the rows whose title is a labelled Rule. The context pinsTrailing is .listRowPinsTrailing(_: Bool = true), set through
the environment and cascading: below the accessibility text sizes each row's words take their natural horizontal width
so deep branches widen an enclosing horizontal ScrollView, every row expands to the widest row's width so highlights,
selection bars, drop rings, insertion marks and hit areas span the tree, and .listRowPinsTrailing() observes
proxy.bounds(of: .scrollView) once at the container (falling back per row when placed outside a scroll view) so each row
pins its trailing slot and Disclosure chevron (or empty leaf cell) at the visible inline-end edge via a leaf offset,
clamped to the row's bounds and clear of the leading slot in both left-to-right and right-to-left layouts (falling back
to the row's trailing edge outside a scroll view). Scrolling words fade clear of the pinned cluster over
container.paddingHorizontal via an alpha mask only when intersecting the fade zone, and ancestor guides fade
analytically in a Canvas so rows work on any ground; at the accessibility text sizes the trailing slot stacks under the
title as usual. The context animatesFromField is .listRowAnimatesFromField(_: Bool = true), set through the environment
and cascading: on iOS and macOS only the drawn row receives it while accessibilityRepresentation stays at rest so
assistive technology and XCUITest see resting frames immediately; the words column offsets at inline-start by space.250
scaled relative to body (0 under accessibilityReduceMotion) and glides to 0 on motion.leave, a non-interactive,
accessibility-hidden departing framed capsule centred vertically at height max(size.control.m, wordsHeight) dissolves on
motion.leave (motion.fade under accessibilityReduceMotion) and unmounts via animation completion, and any trailing slot
and Disclosure chevron cell fade from opacity 0 to 1 on motion.fade (decisions/0005). The context navigation is
.listRowNavigation(_: Bool = true), set through the environment and cascading: both the drawn row and
accessibilityRepresentation resolve the resting title role to body.medium (body.strong while selected), and on iOS the
words column adds space.100 (scaled relative to body) to container.paddingVertical (space.75 + space.100), while macOS
and watchOS keep container.paddingVertical (decisions/0006). The context animatesInsertion is
.listRowAnimatesInsertion(_: Bool = true) on View, applied directly to a newly inserted row view (a ListRow or a
product's inline field row standing in for a ListRow during creation): it wraps the modified row view directly in a
stateful Layout and vertical-only clip shape rather than cascading through the environment to descendant rows. When
mounted with animatesInsertion true (or toggled from false to true), reveal progress starts at 0 and animates to 1 on
motion.enter (motion.fade under accessibilityReduceMotion); while active, the Layout measures the child at unconstrained
height (caching per width within the pass), places it at topLeading with its full natural height from frame 0
(preserving unbroken view identity), and reports revealedHeight = max(0, naturalHeight) * max(0, progress) (full max(0,
naturalHeight) immediately under accessibilityReduceMotion), clips vertically only with horizontal bleed space.800
(unclipped under accessibilityReduceMotion) so outer focus rings and leading tiles are never clipped horizontally, and
clamps opacity to [0, 1]. Once settled via animation completion or a structured fallback task (motion.enter +
motion.reveal, or motion.fade under accessibilityReduceMotion) or when animatesInsertion is false, the layout passes
sizeThatFits and placeSubviews straight through, the clip expands on all four sides by space.800, and opacity is 1;
setting animatesInsertion to false snaps progress to 1 and settled immediately with animations disabled so clearing the
flag after settle never reverse-animates (decisions/0007).

### iOS

Hover only with a pointer, on an iPad; an iPhone never enters it. Focus only with a hardware keyboard and Full Keyboard
Access or the iPad's keyboard navigation. A row is at least 44 pt high, size.target.minimum, its whole frame the row's
hit area. The guides are stroke.regular in the compact horizontal size class, an iPhone's and an iPad's narrow window's,
and stroke.thin in the regular one, the iPad's sidebar. In a List the swipe actions are the List's, measured: a swipe
uncovers them and a press runs them. In a List (iOS 26, measured) the List sets its 44 pt rows 8 pt apart, and an
insertion mark is drawn whole in that gap, centred on its own row's edge: mark one row there, the upper row's bottom
edge or the lower row's top edge; marking both draws two lines 8 pt apart.

### macOS

A row is at least 28 pt high, size.target.minimum; with a Checkbox at the start it is 32, the check's hit area's
size.control.m (measured); with an IconTile at body text the tile stands within the text's padding and the row is 28, as
the title alone, and so is a row with a static Chip at its end (measured, decisions/0001, "Revision after the review of
phase 4"). The guides are stroke.thin. Keyboard focus follows the system's buttons, as Checkbox's and Chip's do: with
the Mac's keyboard navigation on, Tab reaches the row's action and the controls nested in it, and Space activates them;
the arrow keys move between rows only in a List, and a tree outside a List gets them from the product's container
(decisions/0001, open points). In a List the swipe actions are the List's; the Mac offers them as the row's
accessibility actions and to a trackpad's swipe, not measured here. In a List (macOS 26, measured) the rows' cells abut
and each clips its row, so a mark shows only its half inside its own row, 1 pt of its 2, on either edge, beside a
highlighted row or not. In a List on the Mac a product marks both rows beside the place, the upper row's bottom edge and
the lower row's top edge at one level: their halves meet in one whole line, as one mark draws it outside a List. A
chosen row is a button announced as selected, as on iOS, while the Mac's own list of choices, an inline Picker, is a
radio group whose chosen radio button has the value 1: the row keeps one role on every Apple OS, and its press takes the
choice as a button's does (decisions/0002, the owner's answer 3).

### watchOS

Not designed in this phase: the watchOS subset of westron's components is #34, and the pilot has no watch screen with a
row. No pointer, so no hover; no keyboard focus to draw; no drag and drop, so no dropTarget and no insertion mark:
.insertionMark draws nothing there. The row compiles for watchOS 10 and is drawn as on iOS, at least 44 pt high. The
context modifier .listRowAnimatesFromField(_:) compiles on the watch and is suppressed there;
.listRowAnimatesInsertion(_:) compiles and runs on the watch as on iOS.
