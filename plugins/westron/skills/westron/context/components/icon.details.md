<!-- Generated from spec/components/icon/icon.spec.yaml by `tools/westron generate`. Do not edit: change the source and
generate again (decisions/0016). -->

# Icon: details

The prose of westron's contract for `icon`, for the cases its card (`icon.md`) does not settle. A reference such as
"decisions/0001" or "#120" here points into westron's repository: to the component's own decisions, westron's decisions
or an issue, none of which is in this bundle. Names such as `container.gap` are the contract's bindings of westron's
tokens, how WestronUI draws the component; a product never sets them.

## Accessibility

An icon without a label is decorative and hidden from assistive technology: beside its own words it would only repeat
them, and the system's name for a glyph ("tray", "pencil") is not what it means on the screen. A meaningful standalone
icon is made with a label, which names what it means there, not what it draws ("Today", not "Sun"); it is then announced
as an image with that label. An icon-only control is labeled by the control, not by its icon (Button, iconOnly). An icon
is never the only signal of a status: a status glyph comes with a word or a value (design-language/07, 08). An icon is
never announced as selected of its own, whatever its glyph and its label: a selection is said by the state of the
component that holds it, a ListRow's selected or chosen, so a labeled check that means done or verified is read by its
label and leaves the row it stands in as it is (#183, the owner's decision of 2026-11-29, decisions/0002).

## Behavior

Next to text, an icon takes that text's role for its size and its weight, so it sits on the line like a letter and grows
with the person's text size; without text, it takes the role of its control's label; it never has a size of its own.
Where it must be smaller or larger than its text, it takes the platform's relative scale, small, medium or large. It has
no color option: it draws in the color its context gives it, and that is one of the roles chapter 07 lists, the color of
the text it goes with, color.status.<name>.icon for a status glyph, color.category.<name>.icon for a list's glyph,
color.icon.tertiary for a chevron or a grip, or the on-fill color of a solid fill it sits on (on-accent, a status's
on-fill, a list's on-fill). It is drawn in one color, outlined at rest; a filled glyph marks a state. The component has
no states. An icon inside a shape, such as a list's tile, is a component of its own (phase 4).

## On Apple

Icon(.tray) draws the glyph's SF Symbol and is hidden from assistive technology; Icon(.sun, label: "Today") is announced
as an image labeled "Today", and Icon(.folder, label: list.title) takes a label that is not localized, as Label(_:icon:)
takes its title. On iOS a decorative Icon is no element of XCUITest's hierarchy wherever it stands, but its place counts
in the frame of an element a product builds around it and its words with .accessibilityElement(children: .combine),
which takes the whole combined view's frame: a tile with its glyph and its name under it is one element of 88 × 58 pt,
where the name alone is 30 × 14 pt; and .accessibilityLabel(_:) on a decorative Icon gives an element of type other with
that label, not an image, so a label goes in label: (iOS 26.3, #182; neither measured on macOS). The system gives the SF
Symbols of the check family the selected trait when they are not hidden, and an element that combines one with its words
takes it, as ListRow's decisions/0002 measured on iOS 26.3 and macOS 26.7.1. Measured labeled on the iPhone 17
simulator, iOS 26.3, on 2026-11-30, every glyph of the registry alone, at a pressable ListRow's start and at its end:
check (checkmark), checkCircle and checkCircleFill were selected alone and at a row's start, and so was a pressable row
at rest with one at its end and a static row with check at its end; a row with one at its start was not; no other glyph
was. Icon(_:label:) removes the trait with .accessibilityRemoveTraits(.isSelected): then no glyph is selected in any of
those places nor at a static row's end, a row that is chosen or selected still is, with the check at its start or its
end, and a trait the product writes on the Icon itself stays (decisions/0002). On the CI runner, macOS 27.0.1, on
2026-11-30, with the removal, no glyph was selected alone, at a pressable row's start or at its end, the icon at a row's
start was an image of its own as on iOS, a static row at rest with a labeled check at its end was not selected, and a
chosen row stayed selected with the check at its start or its end, a selected one with it at its end; the measurement
before the removal was not repeated there. The samples added after, in run 46342895575 on the same runner (macOS 27.0.1,
2026-11-30): no glyph was selected at a static row's end, a selected row with the check at its start was selected and
that check was not, a static selected row was selected, a decorative check at the end of a row at rest was not selected,
and the trait a product writes on the check stayed, selected. Not measured: iOS 17 and 18, watchOS, and what VoiceOver
speaks. The rule holds for this view, not for the adapters below, which keep the system's Image and its trait: on iOS
26.3, in a one-off probe whose source is not kept (#210), Image(.check) alone, labeled or not, is announced as selected,
and so is a pressable ListRow at rest with it at its end; a system menu item built from Label("Mark done", icon: .check)
or .checkCircle is a button announced as selected, whatever it means, and with .flag it is not; a ListRow with
Label("Done", icon: .check) or a Text with Image(.check) interpolated at its end, and a Button whose label is
Label("Save", icon: .check), are not. The adapters are not measured on macOS, except that ListRow's decisions/0002
measured a row with Image(.check) at its end as selected there (its row Lima, macOS 26.7.1). How the adapters could drop
the trait is open in #210: a Label whose icon is an Image cannot take a modifier on it and keep its type, and an icon
other than an Image leaves a menu item unreachable. Icon is a view of westron's own, not an initializer of SwiftUI's
Image: an Image of an SF Symbol always carries the system's spoken name of the symbol ("Increase Brightness" for the
sun), and SwiftUI has no initializer of an Image of a symbol and no modifier returning an Image that hides it or names
it (decisions/0001, "The Apple view"). Image(_: Westron.Icon) stays an adapter, not this component, for where only an
Image fits, such as Text interpolation: it keeps the system's name. Label("Rename", icon: .pen) keeps the system Label,
as Label(_:systemImage:) makes it, so whether its icon is hidden beside its title is the system's choice: in a control
the title names it, and on its own iOS 26.3 has been seen both to read the symbol's system name before the title and to
read the title alone. Hiding its icon would hide a menu item built from the label as a whole, so westron leaves it as
the system makes it (decisions/0001, "The Apple view"). The glyph is the SF Symbol the registry names: a symbol takes
the font of its context (.textRole(_:)), which gives it the size and the weight of the text beside it, and the context's
foregroundStyle, which gives it its color; rendering is monochrome. scale is SwiftUI's own Image.Scale, which the
product sets with .imageScale(_:) on the icon or its container and the symbol inside reads from the environment, so Icon
takes no scale argument and no enum is generated. Weight, measured on iOS and macOS: at rest a symbol takes the weight
of the role around it, in the system font and in Onest and Geist Mono alike (Onest ExtraBold reads as regular, but no
role draws it at rest). Under Bold Text it differs from the text beside it: the symbol takes its font's weight and then
the system's Bold Text step, and a role in Onest or Geist Mono has already taken the heavier instance, so its icon steps
twice and draws heavier than its text, black beside heading.large's Onest ExtraBold, heavy beside code.regular's Geist
Mono SemiBold; beside a system-font role, text and icon take one step together (decisions/0001, open points). westron's
own glyphs become custom symbols built from a variable template, so they get the same weights, scales and alignment,
when design-language/07's open question 1 is answered; the owner deferred them on 2026-12-07, to no phase yet (#307). On
watchOS the icon is drawn as on the other OSes; every role there is the system font, so the Bold Text difference does
not arise.
