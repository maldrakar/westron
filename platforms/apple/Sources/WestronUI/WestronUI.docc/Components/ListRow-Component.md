# ListRow

<!-- Generated from spec/components/list-row/list-row.spec.yaml by `tools/westron generate`. Do not edit: change the
source and generate again (decisions/0021). -->

The core row of a list or a tree: a title, a second line under it, a leading slot and a trailing slot, at a nesting
level with guide lines, on a highlight that shows hover, pressed, selected and a drop onto it.

From westron's contract `list-row`, approved: on Apple, westron's own view. The symbols of its call are linked under In
SwiftUI. Its page on westron's site, with the whole contract and the component on each platform:
[ListRow](https://maldrakar.github.io/westron/components/list-row.html).

What the text below cites is in westron's repository: a reference such as `decisions/0001` or `#120` points to the
component's own decisions, in `spec/components/list-row/decisions/`, to westron's decisions, in `decisions/`, or to an
issue; `spec/conventions.md` maps the contracts to each platform's API; a chapter is one of the design language's,
`design-language/`; and a dotted name such as `container.padding` is a binding of the contract to a token.

## In SwiftUI

- ``ListRow``
- ``ListRow/init(level:guides:action:title:subtitle:leading:trailing:)``, of `ListRow`
- ``ListRow/init(level:guides:title:subtitle:leading:trailing:)``, of `ListRow`
- ``SwiftUICore/View/listRowPinsTrailing(_:)``, on `View`
- ``SwiftUICore/View/listRowAnimatesFromField(_:)``, on `View`
- ``SwiftUICore/View/listRowAnimatesInsertion(_:)``, on `View`
- ``SwiftUICore/View/listRowNavigation(_:)``, on `View`
- ``SwiftUICore/View/insertionMark(_:level:)``, on `View`
- ``SwiftUICore/View/selected(_:)``, on `View`
- ``SwiftUICore/View/chosen(_:)``, on `View`
- ``SwiftUICore/View/dropTarget(_:)``, on `View`

## Options

- `level`, `Int`: a whole number, at least 0; by default `0`. The row's nesting level: 0 at the top of a tree, one more
  for each level below. The row is indented for each level and, with guides on, draws one guide per level above it.
- `guides`, `Bool`: by default `true`. Whether a row at level 1 or deeper draws its guides. A tree draws them; a picker
  that indents its rows by level to show where a choice stands, as the pilot's \"Move to…\" sheet does, may leave them
  out. A row at level 0 draws none either way.

## States

- `hover`: the system's, under a pointer: a Mac, an iPad with a pointer; touch never enters it. Never entered on
  watchOS.
- `focus`: the system's keyboard focus. Never entered on watchOS.
- `pressed`: the system's, while a press is held.
- `selected`: `.selected(_:)`, westron's modifier, on the component: the product passes its own state.
- `chosen`: `.chosen(_:)`, westron's modifier, on the component: the product passes its own state.
- `disabled`: `.disabled(_:)`, the system's.
- `dropTarget`: `.dropTarget(_:)`, westron's modifier, on the component: the product passes its own state. Never entered
  on watchOS.

## Accessibility

- Role: `button`. A person can activate it. Announced: `selected` as selected, `chosen` as selected, `disabled` as
  disabled.
- **The accessible name comes from the component's content**: no initializer takes a label, and the caller adds no
  `.accessibilityLabel` of its own over drawn words, which it would replace, every one. Where the content draws no words
  the instance has no name of its own; which instances then need one, given with `.accessibilityLabel`, what that label
  reaches on each platform, and which parts are read in what order: the rest of this section and the section On Apple.

These fields are the pressable form's. Such a row is one element with the role of a button: its name is the title, then
the second line, then the words of the trailing slot, such as a count, in reading order, so that a person hears \"Inbox,
12\"; activating it is the row's action, and a disabled row has no action to activate. It is announced as selected while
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
toggle in the trailing slot turned the row into a switch (decisions/0001, \"Measured\"). A task's check, whose name is
the task's title, is written with Checkbox's initializer that takes no drawn label, so its name is not drawn twice
(Checkbox's decisions/0002). An Icon with a label at the start, such as a list's kind, is its own element before the
row's, read before the row's name; decorative content of a slot, an IconTile or an Icon without a label, and the guides
are hidden. From level 1 on, the row carries its level as more content a person can ask for, \"Level\" and the level
counted from 1, not spoken unless asked (decisions/0001, Q8): a row at level 1 gives \"Level, 2\". Neither the insertion
mark nor dropTarget is announced. On a keyboard the pressable row is reached and activated as the platform's buttons
are; moving between rows with the arrow keys is the container's, a List's or the product's tree's, not the row's. A row
whose title is a labelled Rule is named by the Rule's words and is announced as a heading too, as a labelled Rule is. A
row whose content draws no words, such as a bare Rule, has no name of its own (decisions/0003); a pressable one needs a
name, as every control does (WCAG 4.1.2, Name, Role, Value), and the product gives it, by the means and with the limits
each platform's block under platforms records. So the name that label: required asks for is the words the row draws, or,
where it draws none, the name the product gives the row; a pressable row with neither is a button with an empty name,
which label: required rules out.

## On Apple

A view named ListRow, decisions/0003 point 2: SwiftUI has no row outside a List, and in a List a row is the List's
content, not a control with a style. ListRow(level: 1, action: { open(list) }) { Text(list.title) } leading: {
IconTile(list.icon) } trailing: { Text(count) }, and without an action ListRow(level: 2) { Text(subtask.title) }
leading: { Toggle(…).toggleStyle(.check) }: level an Int, 0 by default, guides a Bool, true by default, the title the
first closure and every other slot optional (spec/conventions.md, \"Own components\"). The pressable row is a system
Button whose label is the whole drawn row, drawn by a ButtonStyle of the row's, so hover, focus, pressed and disabled
are the system's: hover from onHover, never on watchOS; disabled from .disabled(\_:). The controls of the slots, the
check at the start and the chevron's cell at the end, are nested in the Button's label and each takes its own press, the
inner gesture winning, without pressing the row (decisions/0001, \"Revision of Q1 at implementation\"). A Button merges
its label into one element, so to assistive technology the row is its accessibilityRepresentation: the same layout with
the leading slot's elements as they are, then the words, the title, the second line and the trailing slot, combined into
one element (accessibilityElement(children: .combine)) with the button trait, isSelected while selected or chosen, the
level as custom content and, while the row is enabled, an activate action that runs the row's action, its frame the
words' column at the row's height, at least size.target.minimum, then the chevron's cell. The representation lays the
title out in the role the drawn row draws it in, body.strong while selected. The static row's representation is the
same, its words one element without the button trait. selected, chosen and dropTarget, which the system does not carry,
are shared state modifiers through the environment, named as the states: .selected(\_:), .chosen(\_:) and
.dropTarget(\_:), each a Bool, cascading as .disabled(\_:) does (spec/conventions.md, \"States the system control
lacks\"); the product passes the List's or its own selection, whether the row holds the current value of a choice, and
the isTargeted of its .dropDestination; the representation's words carry isSelected while the row is selected or chosen,
and only selected reaches the drawing. The mark is .insertionMark(\_ edge: ListRowInsertionEdge?, level: Int = 0), nil
for none, which overlays Rule(purpose: .insertion) on that edge at that level, one overlay for each edge so that the
mark fades and never slides, with a zIndex above the rows beside it (decisions/0001, Q4). The mark is no element of
XCUITest's hierarchy where its test looks, in a plain stack inside a ScrollView, in a lazy stack and in a List's cells:
an element of type other with no name, with no size or as thin as the mark's line. On iOS, before #205, hidden alone,
beside each marked row of a lazy stack and in each marked List cell the edge's place was such an element with no size
and the mark's line one 2 pt tall, and none was recorded in the plain stack (iOS 26.3). On macOS, where it is hidden
alone, the CI runner, macOS 27.0.1, saw no such element (runs 46349297499 and 46385622583, in both of which that test
passed, while its class failed on another test, #163's testPressOnTheCheckDoesNotPressTheRow). The level, as more
content, is accessibilityCustomContent with the default importance and a localized \"Level\". The horizontal spacing
scales with @ScaledMetric relative to the title's text style, read under a dynamicTypeSize of at most xxxLarge; the
vertical spacing at the person's size. The leading and trailing slots stand on the title's first line by the first text
baseline, which IconTile and the check give at their centre line. The focus ring is the system's, on the highlight's
shape (contentShape .focusEffect at container.radius), as Button's is; the drawn row's accessibility shape is the
highlight's, and the words' element's its own rectangle at the row's height. The chevron's cell reaches the row through
the environment, package-internal: the Disclosure style sets it on its label, and the row reads it and clears it for its
own slots, so a row inside a slot draws none, tells the style it drew it through a preference, and names it by its
title; a leaf's hidden cell reaches it the same way from Disclosure's .disclosureAlignsLeaves(); no public API of
ListRow's (decisions/0001, \"The Disclosure chevron's place\"). The row outside a List, in a product's ScrollView,
LazyVStack or a sheet, is the pilot's case, and the only one where no system row exists. In a List the product hands the
row's look to ListRow and keeps the List's behaviors: .listRowInsets(EdgeInsets()), .listRowBackground(Color.clear) and
.listRowSeparator(.hidden) on the row, and no List selection binding, whose own highlight would draw a second selection;
the List keeps .swipeActions, .contextMenu's lift, onMove and .dropDestination, and its keyboard navigation
(decisions/0001, Q2 and \"Measured\"). A context menu is the system's .contextMenu on the row, never westron's. That a
row is announced as selected only while selected or chosen holds for an Icon in its slots, not for the adapters
Image(\_:) and Label(\_:icon:), whose check keeps the system's selected trait: a pressable row at rest with
Image(.check) at its end is announced as selected (Icon's decisions/0002, #210). What a row whose content draws no words
is, and what names it (decisions/0003), measured on the iPhone 17 simulator, iOS 26.3 (and on iOS 17.5 where said), not
on macOS. With no label it has no name: pressable, ListRow(action: { … }) { Rule() }, a button with an empty label,
selected while chosen; static, an element of type other with no label and no traits (the one-off probes of #171, iOS
26.3 and 17.5, not kept). SwiftUI's own .accessibilityLabel(\_:) on the row names it: the pressable row stays one button
with that name, selected while chosen and not enabled while disabled; the static row one element of type other with that
name (the same probes). Its limits, each measured on iOS 26.3: the label replaces every word the row draws, the title's
and the trailing slot's alike, so that a bare Rule's row with Text(\"3\") in its trailing slot and a label was one
button with the label and no element held \"3\", and the label must say them itself or the row draws none (a probe of
the review of #171, not kept); it reaches every element of the row, not only the words' element: a named Icon at the
start took the label in place of its own (the probes of #171), and so did the Disclosure chevron's cell of a branch's
row (the review's probe), other elements at the end not measured; and it sets the element's frame to the row's, its
padding included, where with no label it is the words' column (on iOS 17.5 the row's frame either way). No kept test
holds these; the kept tests hold the rows whose title is a labelled Rule. The context pinsTrailing is
.listRowPinsTrailing(\_: Bool = true), set through the environment and cascading: below the accessibility text sizes
each row's words take their natural horizontal width so deep branches widen an enclosing horizontal ScrollView, every
row expands to the widest row's width so highlights, selection bars, drop rings, insertion marks and hit areas span the
tree, and .listRowPinsTrailing() observes proxy.bounds(of: .scrollView) once at the container (falling back per row when
placed outside a scroll view) so each row pins its trailing slot and Disclosure chevron (or empty leaf cell) at the
visible inline-end edge via a leaf offset, clamped to the row's bounds and clear of the leading slot in both
left-to-right and right-to-left layouts (falling back to the row's trailing edge outside a scroll view). Scrolling words
fade clear of the pinned cluster over container.paddingHorizontal via an alpha mask only when intersecting the fade
zone, and ancestor guides fade analytically in a Canvas so rows work on any ground; at the accessibility text sizes the
trailing slot stacks under the title as usual. The context animatesFromField is .listRowAnimatesFromField(\_: Bool =
true), set through the environment and cascading: on iOS and macOS only the drawn row receives it while
accessibilityRepresentation stays at rest so assistive technology and XCUITest see resting frames immediately; the words
column offsets at inline-start by space.250 scaled relative to body (0 under accessibilityReduceMotion) and glides to 0
on motion.leave, a non-interactive, accessibility-hidden departing framed capsule centred vertically at height
max(size.control.m, wordsHeight) dissolves on motion.leave (motion.fade under accessibilityReduceMotion) and unmounts
via animation completion, and any trailing slot and Disclosure chevron cell fade from opacity 0 to 1 on motion.fade
(decisions/0005). The context navigation is .listRowNavigation(\_: Bool = true), set through the environment and
cascading: both the drawn row and accessibilityRepresentation resolve the resting title role to body.medium (body.strong
while selected), and on iOS the words column adds space.100 (scaled relative to body) to container.paddingVertical
(space.75 + space.100), while macOS and watchOS keep container.paddingVertical (decisions/0006). The context
animatesInsertion is .listRowAnimatesInsertion(\_: Bool = true) on View, applied directly to a newly inserted row view
(a ListRow or a product's inline field row standing in for a ListRow during creation): it wraps the modified row view
directly in a stateful Layout and vertical-only clip shape rather than cascading through the environment to descendant
rows. When mounted with animatesInsertion true (or toggled from false to true), reveal progress starts at 0 and animates
to 1 on motion.enter (motion.fade under accessibilityReduceMotion); while active, the Layout measures the child at
unconstrained height (caching per width within the pass), places it at topLeading with its full natural height from
frame 0 (preserving unbroken view identity), and reports revealedHeight = max(0, naturalHeight) \* max(0, progress)
(full max(0, naturalHeight) immediately under accessibilityReduceMotion), clips vertically only with horizontal bleed
space.800 (unclipped under accessibilityReduceMotion) so outer focus rings and leading tiles are never clipped
horizontally, and clamps opacity to [0, 1]. Once settled via animation completion or a structured fallback task
(motion.enter + motion.reveal, or motion.fade under accessibilityReduceMotion) or when animatesInsertion is false, the
layout passes sizeThatFits and placeSubviews straight through, the clip expands on all four sides by space.800, and
opacity is 1; setting animatesInsertion to false snaps progress to 1 and settled immediately with animations disabled so
clearing the flag after settle never reverse-animates (decisions/0007).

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
the title alone, and so is a row with a static Chip at its end (measured, decisions/0001, \"Revision after the review of
phase 4\"). The guides are stroke.thin. Keyboard focus follows the system's buttons, as Checkbox's and Chip's do: with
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
context modifier .listRowAnimatesFromField(\_:) compiles on the watch and is suppressed there;
.listRowAnimatesInsertion(\_:) compiles and runs on the watch as on iOS.

## Topics

### Its types

- ``ListRow``
- ``ListRowInsertionEdge``
