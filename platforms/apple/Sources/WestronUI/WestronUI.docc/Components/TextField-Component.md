# TextField

<!-- Generated from spec/components/text-field/text-field.spec.yaml by `tools/westron generate`. Do not edit: change the
source and generate again (decisions/0021). -->

A field a person types text into: westron's style on the platform's own text field, which keeps editing, selection,
input methods, the keyboard and the system's text input.

From westron's contract `text-field`, approved: on Apple, a style on `SwiftUI.TextField`. The symbols of its call are
linked under In SwiftUI. Its page on westron's site, with the whole contract and the component on each platform:
[TextField](https://maldrakar.github.io/westron/components/text-field.html).

What the text below cites is in westron's repository: a reference such as `decisions/0001` or `#120` points to the
component's own decisions, in `spec/components/text-field/decisions/`, to westron's decisions, in `decisions/`, or to an
issue; `spec/conventions.md` maps the contracts to each platform's API; a chapter is one of the design language's,
`design-language/`; and a dotted name such as `container.padding` is a binding of the contract to a token.

## In SwiftUI

- ``SwiftUICore/View/textFieldAnimatesFromRow(_:)``, on `View`
- ``SwiftUICore/View/textFieldStyle(_:size:leadingIcon:trailingIcon:)``, on `View`

## Options

- `variant`, `TextFieldVariant`: `.framed`, `.inline`; no default. No default: every use names its variant. The system's
  own style names (automatic, plain, roundedBorder, squareBorder, bordered) are not values: westron's overload would
  shadow them (decisions/0003).
- `size`, `TextFieldSize?`: `.s`, `.m`, `.l`; left out, the size comes from `controlSize` (`regular` is `.m`). framed:
  the height is size.control.s, m or l, 24, 32 and 40 with a pointer (macOS), 28, 36 and 50 on iOS and iPadOS, 44 on
  watchOS, as a minimum, so the field grows with its text; its padding follows the size, and its text is body.regular at
  every size. A field drawn below size.target.minimum, the platform's recommended target, 28 pt on macOS and 44 pt on
  iOS, keeps a hit area of that height (design-language/08): at s on macOS, at s and m on iOS. inline takes its height
  and its text role from its context, so the size changes nothing on it. Where an OS lacks a value: on watchOS it draws
  `s` as `m` and `l` as `m`.
- `lines`, the system's `SwiftUI.Axis`: the values `single`, `multiple`; by default `single`. single is a field of one
  line, whose text scrolls sideways, such as a list's name; multiple is a field whose text wraps and which grows a line
  at a time, such as a card's notes. framed draws single as a capsule and multiple as a rounded rectangle, whose corners
  do not cut into its lines as a capsule's ends would, its lines held off its top and bottom edges by a padding that, at
  the default text size, makes a field of one line as tall as a single one of its size, and that does not grow with the
  text, as the minimum heights do not; inline draws both alike. On Apple it is the system field's own axis
  (platforms.apple.systemOptions).
- `leadingIcon`, `Westron.Icon?`: a name of the icon registry; by default `nil`, no glyph. The glyph at the field's
  start, a name of the icon registry that names what the field is for, never an action, or none, which draws no glyph
  there and gives the text that room. A search field's magnifier. It is decoration and says nothing to assistive
  technology, so the field's label still names the field.
- `trailingIcon`, `Westron.Icon?`: a name of the icon registry; by default `nil`, no glyph. The glyph at the field's
  end, a name of the icon registry that names what the field is for, never an action, or none, such as a number sign at
  the end of a field that holds a tag's name. Decoration, as the leading one. A glyph that acts when it is pressed, or
  draws an action, such as a clear mark or a microphone that starts dictation, is not this option
  (decisions/0003-icons-at-the-start-and-the-end.md).

## States

- `focus`: the system's keyboard focus. Never entered on watchOS.
- `disabled`: `.disabled(_:)`, the system's.

## Accessibility

- Role: `textField`. A person can edit it. Announced: `disabled` as disabled.
- **Every instance needs an accessible name**: the label the system's own initializer of `TextField` takes, its title or
  the view of its `label:`. westron adds no parameter for it. Name what it does or holds, never what it looks like.

Every field has an accessible label that names what it holds (\"List name\"), also where no label is visible; a
placeholder is not a label, since it disappears as the person types. The text is the field's value. In disabled, the
field is announced as unavailable. A glyph at the start or the end is decorative and hidden: it never names the field,
and a magnifier does not make it a search field. A field a person searches with is named for what it searches
(\"Search\", \"Search lists\") and announced as a search field wherever the platform has that role: the product says so,
as it gives the label, since westron cannot tell from a glyph what a field is for (platforms).

## On Apple

.textFieldStyle(.framed, size: .s) on the system TextField, and on SecureField, which takes the same modifier. lines is
the system field's own axis, so no enum is generated for it and the overload takes no lines: argument:
TextField(\_:text:axis:) with .vertical is multiple, any other field single. A TextFieldStyle has no public way to read
the axis, so the style reads it from the field it is given, the configuration, whose stored axis reflection (Mirror)
finds, measured with Xcode 27.1 on iOS 17.5, iOS 26.3 and macOS 26.7; where reflection finds no axis, the style draws
single (decisions/0002, pending the owner's confirmation). The shapes are SwiftUI's Capsule and a RoundedRectangle, both
with continuous corners, and the high-contrast outline follows colorSchemeContrast, as Button's does. The style fixes
the field's vertical size, so that it keeps its height: without it, offered 8 pt at accessibility5 on iOS 26.3, a framed
field of one line took 36 pt for its 65, a framed multiline one 36 for 142 and an inline multiline one 8 for 126. So a
multiline field takes its text's height, and a product's fixed-height frame does not squeeze it into scrolling: the
field spills past the frame. A product bounds a multiline field with lineLimit, not with a fixed-height frame; here
westron's field differs from the system's, which scrolls inside such a frame. The style is a TextFieldStyle, which
SwiftUI declares with only the underscored requirement \_body(configuration:). The probe of #30 with Xcode 27.1, run on
iOS 26.3 and macOS 26.7 and compiled for iOS 17, macOS 14 and watchOS 10 (no older runtime and no watch runtime to run
on): the requirement is not isolated to the main actor, so the conformance is @preconcurrency with a main-actor witness,
and the style applies; the configuration is the system field, drawn inside the style in the system's plain style, which
has no bezel and no focus ring of its own; focus is read with a @FocusState the style binds to the field,
since @Environment(\\.isFocused) in the style describes the field's ancestors and stays false, and a product's own
.focused(\_:) on the field keeps working beside it. A tap or a click on a framed field's padding focuses it. A call
without size: takes it from controlSize (spec/conventions.md). The placeholder is the system field's own prompt, and so
is a multiline field, TextField(\_:text:axis:) with .vertical, such as a card's notes. The label: on iOS 26.3, and on
macOS 26.7 outside a Form, the system field with a prompt exposes no accessibility label from its title, with westron's
style or without it, and the prompt is only its placeholder value (measured in #30; inside a macOS Form the title
becomes a static text and the field's title element in the accessibility tree), so the product gives the field its name
itself: TextField(\"List name\", text: $name, prompt: Text(\"Untitled\")).accessibilityLabel(\"List name\"). The
placeholder's color differs from the contract on Apple: a TextFieldStyle cannot set the prompt's color (neither
foregroundStyle at any level nor tint reaches it), so the prompt is drawn in the system's placeholder color, not
color.text.placeholder, which stays bound for the platforms that can apply it. Against background.canvas it measures
1.72:1 on iOS in light and 2.42:1 in dark, and about 3.9:1 on macOS in light, where color.text.placeholder gives 5.27:1
and 6.22:1: on Apple the placeholder misses chapter 08's contrast target for text. Decided on 2026-11-19 under the
owner's delegation of 2026-11-18, pending the owner's confirmation, as is the label above; westron drawing its own
prompt, an API change, stays open for the owner (decisions/0001). westron's focus ring is drawn outside the field's laid
out frame, so a focused field needs room around it that no clipping parent and no close neighbor takes: on framed
stroke.focus beyond the field's edge on every side, the ring touching the edge with no gap (the owner's decision of
2026-11-20, decisions/0002), on inline space.100 across and space.50 up and down beyond the field (a proposal of the
implementation, decisions/0001, I4). Corners are continuous. leadingIcon and trailingIcon are labeled arguments of the
overload, Westron.Icon? with nil as their default: .textFieldStyle(.framed, leadingIcon: .magnifier, trailingIcon:
.hash). They cannot come through the field's label, as Button's icon does: a TextFieldStyle is given the field alone,
whose label is its title, and has no public way to read the label's parts. Like the variant and the size they reach
every field the modifier is set on, in a container too. The style draws each glyph as Icon draws a decorative one,
hidden from assistive technology, at .imageScale(.medium), which it sets itself, as Button and Chip set their icons', so
a context's .imageScale(\_:) does not reach it. Each glyph stands beside the system field in one layout, which offers
the field the row's width less each glyph and its gap, sizes the row by the field alone and stands each glyph on the
field's first text baseline, inside the fill, the high-contrast outline, the focus ring and the area that focuses the
field on a tap or a click. The row fits a glyph to its room in the same layout pass: the fill reaches past the row, the
system field, by the field's vertical padding and, where the minimum height is more, half the rest, and an inline
field's first line is the box of a line of its text role on its first baseline. Every field with a glyph, framed or
inline, lays that line out and never draws it. It is no element of XCUITest's hierarchy where its test looks: an element
of type other with no value and nothing under it, with no name or a field's, and with no size or inside a field's frame.
On iOS, before #205, hidden alone, it was such an element in a lazy stack, directly in the window and in a List's cell,
with no name at the field's leading padding or with the name the product gave the field and no size, and none was
recorded in a plain stack inside a ScrollView (iOS 26.3). On macOS, where it is hidden alone, the CI runner, macOS
27.0.1, saw no such element (runs 46349297499 and 46385622583); there a framed field's frame is its text area alone, so
an element outside a field's frame is not measured on macOS: at a framed field's padding, or in a leading glyph's place,
framed or inline, where the line is laid at the row's origin, outside the system field. A fitted glyph is placed in the
room it is given at its own width, and its drawing is scaled to that room by a visual effect, which changes no layout.
On iOS an empty field of several lines gives a first baseline near its top; the row takes the lower of it and a line's
baseline at the field's top. The gap scales with Dynamic Type relative to the field's text style: framed's body.regular,
and on inline body's too, not the context's, since a TextFieldStyle cannot read the text style of its context (SwiftUI's
font in the environment is opaque, and .textRole(\_:) sets no value a style reads); so an inline field in heading.small
or footnote.regular has the gap a body field has at the same Dynamic Type size, while its glyph is the context's size.
The system field keeps one place in the style's views whether it has glyphs or not, so a product that adds or removes a
glyph while the person types, such as one shown only while the field is empty, keeps the same field and its focus. Each
glyph and its gap are drawn at the context's Dynamic Type size held to xxxLarge (.dynamicTypeSize(\.\.\.xxxLarge) on
them, not on the field), and the field leaves them the room they take there; at the accessibility sizes the glyph is
centred on the box of a line of the field's text role at the text's size, aligned on the field's first baseline. macOS
has no Dynamic Type, so nothing changes there. A search field on Apple is this field where the product places its search
itself, in a bar or a pane of its own, named and given the system's trait for a search field by the product, with its
prompt in color.text.placeholder, since a search field's only visible name is its placeholder (the system's own
placeholder color measures 1.69:1 on the fill in light and 2.43:1 in dark on iOS): TextField(\"Search\", text: $query,
prompt: Text(\"Search\").foregroundStyle(.text.placeholder)).textFieldStyle(.framed, leadingIcon: .magnifier)
.accessibilityLabel(\"Search\").accessibilityAddTraits(.isSearchField). macOS ignores the prompt's color (the macos
block), so there the placeholder stays the system's, the open point of decisions/0001. Where the system places the
search, SwiftUI's .searchable (the navigation bar, the toolbar, the top of a sidebar, and from iOS 26 a bottom toolbar),
the field is the system's, with its own magnifier, dictation and Cancel, and takes no westron style: SwiftUI has no
style for it, and westron leaves it to the system as it leaves a menu or an alert (decisions/0014). The context
animatesFromRow is .textFieldAnimatesFromRow(\_: Bool = true), set through the environment and cascading: on iOS and
macOS a single-line framed field initializes in the pre-entry pose on frame 0 and settles on appear, blooming its
capsule fill, high-contrast outline and focus ring from opacity 0 to 1 on motion.fade and gliding its inline-start
padding from 0 to container.paddingHorizontal on motion.toggle when leadingIcon is nil and accessibilityReduceMotion is
off; inline fields, multiline framed fields, fields with a leadingIcon (capsule and ring fade only) and watchOS do not
slide text horizontally (decisions/0005).

### iOS

Focus is the field being edited, with the keyboard up. There is no pointer to hover with on an iPhone, and the field
shows nothing on hover on an iPad either. At s, drawn 28 pt high, a tap 8 pt past the drawn edge, at the 44 pt target,
focuses the field, and one 24 pt past it does not; at m, drawn 36 pt high, a tap 4 pt past either edge, at the same
target, focuses it; a one-off probe of #30 found the reach ending between 16 and 18 pt. The style's tap gesture, which
focuses a field from its padding, is what takes these touches: with it removed, a tap on the padding and one at the
target missed. A tap on a glyph is taken by the same gesture and focuses the field. The style grows no frame of its own
on iOS. A product reaches color.text.placeholder by coloring its prompt itself: prompt:
Text(\"Untitled\").foregroundStyle(.text.placeholder). A field's accessibility frame is the whole field westron draws,
its padding and glyphs included, with a glyph or without, and an inline field's is the room it is laid out in, within a
point across and up and down; macOS differs (the macos block).

### macOS

westron's focus ring replaces the system's, so focus is drawn in color.border.focus rather than in the accent color the
person chose in System Settings. The system draws no ring because the style draws the field in the system's plain style,
which has none; focusEffectDisabled() does not turn off the ring of the default, bezeled field (the probe of #30). This
is the owner's decision for this component (its decisions/0001); design-language/08 (\"Keyboard and focus\"), 09 (\"What
stays with the system\", macOS) and spec/conventions.md (\"States the system control has\") record the exception. At s
the field takes clicks in at least 28 pt around its drawn 24 pt, as chapter 08 asks, with no exception like Button's.
macOS 26 ignores a color the product sets on its prompt, so there the placeholder is always the system's. A disabled
field's text is dimmed twice: the system field draws it in its own disabled text color under westron's opacity.disabled,
(57, 60, 66) against background.canvas (17, 19, 24) in dark where text.primary at opacity.disabled alone would be (96,
101, 108); the fill, westron's, is at opacity.disabled alone. Recorded on 2026-11-19 under the owner's delegation of
2026-11-18, pending the owner's confirmation. A defect of SwiftUI on macOS (#99, #113) can lay the system field out at
another font's line height: SwiftUI takes a field's line height from a cache of the three fonts it measured last, keyed
by the font object's address, so a font made where a freed one was takes that one's height, and a field of one line, or
of several lines held by its line limit (one line under lineLimit(1\.\.\.4)), comes out a point or more taller or
shorter than its lines; shorter cuts off the bottom of its text. SwiftUI holds the system field to that height whatever
it is offered, and the font object it measures is its own, which no public API returns. From macOS 26 the style holds a
field of one line to its line, and a field of several lines to a whole number of its lines: it measures its font's line
itself (AppKit's default line height of the font Font.resolve(in:) gives), gives a field of one line exactly that height
with the system field at its top, and where SwiftUI has laid the field out at another height it gives the field the same
font with leading(.standard) added once more, which draws the same pixels and which SwiftUI resolves and measures anew,
and offers it a width more by a part of a pixel at its right edge, so that SwiftUI sizes it anew; up to eight times in a
row, and again each time the field has been back at its lines, so a field on screen for long is held each time. A field
laid out at its own lines is unchanged, in layout and in pixels; a field it held keeps its frame, at 1x and 2x, left to
right and right to left; and editing in a field it holds keeps its text, its selection and an input method's marked
text. Not covered: a field of several lines held at another font's height that is a whole number of its own lines, which
the style takes for a field of that many lines (a framed body.regular field holding one line under lineLimit(1\.\.\.4)
laid out 32 pt high, two of its lines, in 1 to 26 of 750 layouts while plain fields in largeTitle and in Helvetica at 6
pt came and went); macOS 14 and 15, which have no API to resolve a font; a field whose axis the style cannot read, which
it leaves as SwiftUI lays it out; and a field with no font in its context, which the system draws in its control size's
font. Measured with Xcode 27.1 on macOS 26.7.1; the owner decided on 2026-11-22 that westron works around the defect
(#113). The hold is on the system field alone, inside the row of glyphs: the font it makes anew is the field's, not a
glyph's, and the width it offers the field more is taken back outside the field, so the glyphs keep their places while
it holds the field. Beside a trailing glyph the field's right edge stands where the glyph's width puts it, at any part
of a point; with a glyph at the end, framed fields at s and m on one line and on several, a SecureField and inline
fields keep their lines, their frames and every glyph's place in the forced state, a field that stays on screen too at
2x and at 1x left to right and right to left, and without the hold they lose them. That a glyph keeps its place shows
the field's first baseline reaching the row through the hold's frame. A framed field's accessibility frame on macOS is
the system field's, not the field westron draws: AppKit reports the text area of the system field inside the style, a
point wider than the text at each side, without westron's padding, the room above and below the line that the field's
height adds, or a glyph and its gap, for every framed field, with a glyph or without. So the frame is narrower and
shorter than the drawn field and westron's focus ring around it, 18 pt high against 24 or 32, centred in it up and down
but not across where a glyph stands at one side; from the frame, VoiceOver's cursor would be drawn that much smaller
than the ring, and VoiceOver's pointer tracking over the padding or a glyph would find no element there (inferred from
the frame, not checked with VoiceOver running); a click there still focuses the field, through the style's hit area. On
iOS the frame is the whole drawn field (the ios block). An inline field, which has neither padding nor glyphs, has a
frame as wide as the room it is laid out in within a point on both; on macOS the card's title and notes report frames
whose outer edges, the title's top and the notes' bottom, are within a point of their lines as measured (the title's a
point above its line, the notes' a point below theirs; the test allows two), and which are 6 pt apart where their lines
are 8 pt apart: the frames together are 4 pt taller than the lines, and how the 2 pt between them divide between the
title and the notes is not known. None of the public APIs tried moves it: an accessibility or an interaction content
shape on the field or on its fill leaves the frame as AppKit gives it, combining the field's children into one element
loses the field's value and placeholder (and, set on the style, its role), containing them takes the field out of the
tree, and an accessibility representation exposes a hidden copy of the field instead of the field. Setting the frame on
AppKit's field, found in SwiftUI's private view tree, works but goes stale as the window moves or the page scrolls
(decisions/0004). Recorded on 2026-11-23 under the owner's delegation (decisions/0014). The test fails when macOS starts
reporting the drawn field, and then this entry goes.

### watchOS

The watch's field is the system's as it is: a tap opens the system's text input, there is no focus to draw, and
roundedBorder, like westron's fill and capsule, has no place there. Both variants and both values of lines draw the
system field; the Swift enum keeps every size and the style falls back to m. leadingIcon and trailingIcon compile on the
watch and draw nothing there, a difference the contract cannot restrict, since no platform restriction names an option
whose values are icons; #34 decides the watch's subset. The context modifier .textFieldAnimatesFromRow(\_:) compiles on
the watch and changes nothing on the plain system field.

## Topics

### Its types

- ``TextFieldVariant``
- ``TextFieldSize``
- ``Westron/Icon``
