<!-- Generated from spec/patterns/choice-list-sheet.md by `tools/westron generate`. Do not edit: change the source and
generate again (decisions/0016). -->
<!-- One of westron's patterns, copied without its front matter. Links to the rest of westron's repository are left as
their text, and a reference such as "decisions/0014", "design-language/06" or "#171" points into westron's repository;
the chapters are in `../design-language/`, the cards in `../components/`. -->

# A list of choices in a sheet

`choice-list-sheet` · approved · used by todo-app/lists-screen · composes [ListRow](../components/list-row.md),
[IconTile](../components/icon-tile.md), [Icon](../components/icon.md), [Rule](../components/rule.md) and
[Text](../components/text.md)

Approved by the owner on 2026-11-25, with decisions/0018 (#35, stage 1).

Argued again on 2026-11-29, after it merged, on the owner's word of that day: todo-app is the pilot, not a reference.
Each rule stands on westron's design language, Apple's guidance, a component's contract or a measurement on the
catalog's entry `choice-list-sheet`, or on the owner's own decision, which the rule names; the pilot is the evidence of
what a product needs and the source of the sample words. Where neither decides, the rule says that its answer is an
open choice. Apple's guidance quoted here was read on 2026-11-29, through the data the pages render
(`/tutorials/data/design/human-interface-guidelines/<page>.json` and `/tutorials/data/documentation/swiftui/<path>.json`
on the same site): the HIG's [Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets),
[Modality](https://developer.apple.com/design/human-interface-guidelines/modality),
[Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables),
[Menus](https://developer.apple.com/design/human-interface-guidelines/menus),
[Pickers](https://developer.apple.com/design/human-interface-guidelines/pickers) and
[Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars), and SwiftUI's documentation of
[`cancellationAction`](https://developer.apple.com/documentation/swiftui/toolbaritemplacement/cancellationaction),
[`PresentationSizing.automatic`](https://developer.apple.com/documentation/swiftui/presentationsizing/automatic) and
[`fitted`](https://developer.apple.com/documentation/swiftui/presentationsizing/fitted).

Where the pattern differs from the pilot today (todo-app, `MovePickerSheet.swift`):

- The hint is the first item of the scrolling content and scrolls away (Parts). The pilot pins it under the bar, on a
  ground of its own, with `safeAreaInset(edge: .top)`.
- The sheet keeps the system's ground (Parts, the container). The pilot sets its paper on the sheet,
  `.presentationBackground(Color(.paper))`.
- Only the current row has anything at its end (rule 3). The pilot keeps the check's room on every row, so that the
  rows end in one column (its owner's word on todo-app's #163).
- On the Mac the sheet takes the system's size, with no frame of the product's (rule 7). The pilot gives it a least
  size of its own, `.frame(minWidth: 320, minHeight: 400)`.
- The scroll content takes the page margin on every side (rule 9). The pilot's has no margin at its top or its end.

The title in the bar beside Cancel, Cancel at `.cancellationAction`, the check on the current row, the unavailable
places dimmed and "Top level" first are the pilot's own today.

## When to use

A person picks one destination or value out of a list or a tree, and one tap takes it: the pilot's "Move to…" sheet
(todo-app's lists screen), a list's parent, a task's list. The sheet is for the tree's shape more than for its
length: its levels, the tiles a person knows from the screen, and the places the item cannot go, shown where they
stand (rule 4). Length alone does not call for it: the HIG's Pickers, of "a very large set of items", says "consider
using a list or table", while its Menus allows a long menu of what people add themselves ("People expect such a menu
to accommodate all the items they add to it, so a long menu is fine, and scrolling is acceptable"). Where a flat list
would do, a menu may (Not covered); where the line between them falls is an open choice of this pattern. Not a
SwiftUI `Picker`, which stays where the system draws its own control, a menu or a wheel (the skill's rule 4).

## Parts

| Part | Built from | Why |
|---|---|---|
| The container | `.sheet`, a `NavigationStack`, `.navigationTitle`, the title inline on iOS, Cancel a system `Button` with `role: .cancel` at `.cancellationAction` | The system's (decisions/0014, 0015; chapter 09): no westron surface, ground, shadow, glass or button style on the sheet or its bar. The title names the task (the HIG's Modality: "When you provide a title that names the modal view’s task … you can help people keep their place in your app"). Cancel where the HIG puts it on iOS: "for sheets with a single view, the Cancel button belongs on the leading edge of the top toolbar" (its Sheets), which `.cancellationAction` gives ("In iOS, iPadOS, tvOS, and watchOS, the system places cancellationAction items on the leading edge of the navigation bar"; on macOS "on the trailing edge of the sheet"). The title inline rather than large is an open choice of this pattern: no guidance found decides it for a sheet of one view |
| The rows' container | `ScrollView` and `LazyVStack(alignment: .leading, spacing: 0)`, padded on every side `space.page.narrow` in the compact horizontal size class and `space.page.wide` otherwise and on the Mac (rule 9); choice rows abut, while a section or heading row after an earlier row takes `space.between-groups` above it outside the row's frame (rule 10) | The rows as ListRow draws them and the page margin the product's (design-language/06); a row pads its own content and is at least `size.target.minimum` high. Not a `List`: iOS sets its rows 8 pt apart (ListRow's decisions/0001) and the margin would go into its insets; the cost is that the Mac moves between rows with Tab when keyboard navigation is on, not with the arrow keys |
| The hint | `Text` in `footnote.regular` and `text.secondary`, the first item of the scrolling content, centred, `space.within-group` above the rows | The HIG's Modality counts "additional text that describes the task or provides guidance" among what keeps a person's place. `footnote.regular` is the role for a hint (design-language/03). It scrolls away, so it needs no ground over the system's sheet; pinned above the rows it would need one, which westron does not draw on a system sheet (design-language/00, principle 1). Centred is an open choice of this pattern |
| A choice | A pressable `ListRow` at the item's `level`, `guides: false`; `IconTile(icon).category(category)` at the start; the name the title, in the row's own role | ListRow's `guides` names this case: the indent shows where a choice stands, and nothing folds here |
| The option that stands apart | The same row, first, at level 0: a neutral `IconTile` (`.category(nil)`) with the product's glyph (the pilot: `divider`) and words ("Top level") | A list without a color gets the neutral tile (IconTile's decisions/0001). Its tile and its place set it apart: no Rule under it, and the tree keeps its own levels rather than becoming its children, every row a level further in |
| The current choice | `Icon(.check)`, decorative, in its row's trailing slot, in `text.primary`, and `.chosen(true)` on the row, not `.selected`; no other row has anything at its end | The check alone marks it, the owner's decision (rule 2), and the platform's mark for a current value (the HIG's Lists and tables: "a table that lists options often highlights a row only briefly before adding an image — such as a checkmark — indicating that the item is selected"); `.chosen` announces the row as selected and draws nothing (ListRow's decisions/0002, #176). An icon takes its text's color (design-language/07) |
| A section that can be chosen | A pressable `ListRow` whose title is the section's labelled `Rule(name)`; an unnamed one draws the product's words for it, `Rule("UNTITLED")` (rule 6); padded `space.between-groups` above it outside the row when another row stands before it (rule 10) | The tree's look, the row's press, height and states; the top gap sits outside the row's frame so groups show through space before the `Rule` (design-language/06) without widening the button's hit area into it |
| A section that is only a heading | A static `ListRow`, no action, whose title is `Rule(name)`; padded `space.between-groups` above it outside the row when another row stands before it (rule 10) | Lines up with the rows' content at every text size and keeps the same `space.between-groups` separation above the `Rule` (design-language/06); a bare `Rule(name)` between the rows would start at the page margin unless the product repeated the row's padding, which ListRow scales |
| A choice that cannot be taken | `.disabled(true)` on its row | The row dims whole at `opacity.disabled`, its tile with it, and takes no press |

## Rules

1. One tap takes a choice and the product closes the sheet; Cancel closes it with nothing changed (the HIG's Sheets:
   "The Cancel (or Close) button dismisses a sheet without saving any changes"). The current choice stays enabled:
   taking it again changes nothing. The sheet has no Done: one choice is the whole task, and a Done would add a second
   step to it. That is an open choice of this pattern; the HIG's Sheets keeps Done for a sheet that dismisses "after
   completing a task or explicitly saving changes", and asks only that a Done never stand without a Cancel or a Back.
2. The current choice is marked by the check alone, decorative, with no label, and its row is `.chosen(_:)`, which
   announces it as selected and draws nothing (ListRow's decisions/0002, #176); its row is not `.selected`. The
   selected highlight, bar and strong title would be a second and a third mark of what the check already says, and
   `.selected` means the row that is open, as in a sidebar, not the current value. The owner first chose `.selected`
   with a decorative check and changed it on seeing it drawn in the catalog's example (2026-11-25); until #176 the
   check carried the label "Current", which brought the selected trait from the system's `checkmark` symbol, and the
   owner approved `.chosen` on 2026-11-27. A label on the check would say the trait again in words, so it has none.
   The HIG's Lists and tables names a checkmark as the mark of the selected option in a list of options (Parts), and
   its Menus: "Consider using a checkmark to show that an attribute is currently in effect". westron's design language
   says the same, as the owner decided on 2026-11-29: the selection the accent marks is the item open on the screen,
   the state `selected`, and "A current value in a list of options is marked by a check alone, in its text's color"
   (design-language/00, principle 3; design-language/02). The check here is `text.primary`, not the accent, by the
   rule that an icon takes its text's color (design-language/07).
3. Only the current row has a check. With nothing else in the slot, the check stands at the row's end on whichever row
   has it; a hidden check on every other row would keep the titles to one column, but at the accessibility sizes,
   where a trailing slot moves under the title, every row would grow by a hidden line. The pilot today: it keeps that
   room on every row.
4. A place the item cannot go, such as the item itself and what is inside it, is disabled, not left out, so that the
   sheet keeps the shape of the tree a person knows from the screen; the HIG's Menus does the same for a command:
   "Show people when a menu item is unavailable. An unavailable menu item often appears dimmed and doesn’t respond to
   interactions." The row does not say why it is dimmed, though design-language/01 asks that "A disabled option says
   how to enable it": nothing enables a move of a list into itself. Whether the sheet says why, in its hint or on the
   row, is an open choice of this pattern.
5. The check is a glyph, not a Checkbox: one choice of many is no row's on or off (Checkbox's decisions/0001, P12).
6. The words are the product's: a title that names what moves ("Move “Core” to…", design-language/01; the HIG's
   Modality, Parts), a section's label in capitals written by the product (Rule's contract), which a Rule draws on one
   line at every text size, so that a name longer than the row truncates as the text grows, "HOUSEHOLD AND GARDEN"
   from accessibility2 up and a longer name sooner, a failure of WCAG 1.4.4 that Rule owns (G5), and drawn words for
   an unnamed section that can be chosen, `Rule("UNTITLED")`, in capitals as any section's and short: a Rule draws its
   label on one line and truncates it at its end (Rule's contract), and the accessibility audit reported "UNTITLED AREA"
   clipped at accessibility5 on the iPhone 17 simulator (iOS 26.3, 2026-11-30), where "UNTITLED" stays whole. Drawn
   words, for two reasons. A bare line alone would be the only visible sign of a control, and in the standard themes its
   color, `border.default`, stands 1.20 to 1.33:1 off the grounds in light and 1.34 to 1.53:1 in dark (`tools/westron
   tokens contrast --all`), under the 3:1 that WCAG 2.2's 1.4.11 asks of the boundary of a control with no other visual
   sign ("Having a visual boundary indicating the hit area is only required when there is no other visual way to
   identify the presence of the control – and in those cases, the boundary must have sufficient non-text contrast",
   [Understanding 1.4.11](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html), read 2026-11-30); the
   accepted deviations of design-language/08 do not include it. And drawn words give the row its name and, through the
   labelled Rule, the heading trait, as a named section's, with nothing written on the row by the product. A bare line's
   row has no name: a button with an empty label (measured, ListRow's decisions/0003). Whether an unnamed section that
   is a choice may be a bare line at all is the owner's open question (G3).
   The HIG's Toolbars asks to "keep the title under 15 characters long so you leave enough room for other controls";
   a title that names a list reaches it already ("Move “Core” to…" is 15 characters) and runs past it with a longer
   name ("Move “Groceries” to…", 20). The name stays, since it is what lets the person check which item moves; how an
   inline title that long draws beside Cancel is not measured.
7. On the Mac the sheet takes the system's size: the product gives it no frame and no `.presentationSizing(_:)`. The
   HIG's Sheets, on macOS: "Present a sheet in a reasonable default size. People don’t generally expect to resize
   sheets, so it’s important to use a size that’s appropriate for the content you display." From macOS 15 the system
   gives that size by default: "On macOS, `.automatic` resolves to `.form.fitted(horizontal: false, vertical: true)`"
   (SwiftUI's `PresentationSizing.automatic`), the width of a form and the height of what the sheet holds, a scroll
   view's rows included, up to what the window allows: on the CI runner (macOS 27.0.1, below) the system kept the sheet
   36 pt from the window's top edge and 36 pt from its bottom one, and what does not fit scrolls. So the sheet shows its
   rows with no scroll only when they fit in its window, which is the product's and the person's, not the pattern's; a
   list that can grow scrolls in a sheet as tall as the window allows, Cancel in reach. Measured on the catalog's entry
   with no frame, in the catalog's app bundle: an executable built by `swift build` with no bundle ignored
   `.presentationSizing(_:)` and sized every sheet by its content's ideal size, 320 pt wide, so a product measures its
   own sheets in its app. On the CI runner (macOS 27.0.1, 2026-11-30, `ChoiceListSheetTests`), in the catalog's window
   of 720 × 540 pt, the sheet is 549 × 468 pt, 36 pt inside the window's top and bottom, its scroll view 355 pt tall
   above the bar with Cancel; before rule 10 added 3 × 24 = 72 pt of `space.between-groups` above the sample's three
   section and heading rows, the sample's content with its margins measured 397 pt, so its last row, "Reading", ended
   10 pt below the scroll view's edge and came into view by a scroll (with rule 10, the sample is 469 pt, so "Home" and
   "Reading" scroll into view on macOS). The same runner showed the sample before the unnamed
   section was added, 369 pt, in the same sheet, with only its bottom margin below the scroll view's edge. On macOS
   27.2.1 (2026-11-29, before the unnamed section), in a larger window, the sheet was 549 × 482 pt, its scroll view
   369.5 pt tall, and showed every row of the sample whole, with no scroll. The rest was measured before rule 9 gave the
   content its margin at the top and the end, which made the sheet 64 pt taller, from 549 × 418 pt: with 40 rows, in a
   probe build of the entry, it stopped at 724 pt in a window 796 pt tall, 72 pt shorter than the window (on macOS
   27.2.1 only that sum was measured; 36 pt at each end, as on the runner, is inferred), the rows scrolled and Cancel
   stayed in reach; the pattern `form`'s quick entry, in the same probe, took 549 × 184 pt, as tall as its form. The
   person cannot resize it: a drag on its bottom edge, its right edge or its bottom-right corner left it 549 × 418 pt,
   while the same drag on the window's corner resized the window (a probe UI test). So the note on `fitted`'s page, "On
   macOS, presentations with `.fitted` sizing are user-resizable by default. Because of this, is best practice to define
   a presentation frame with any of the `frame` modifiers, either specifying a fixed frame or minimum/maximum bounds",
   does not reach the default sizing, which is fitted only vertically, as measured here. A size of the product's only
   adds room: the least size of 320 × 400 pt the first version of this pattern wrote made this sheet 549 × 465 pt, its
   width still the system's, and quick entry's 240 made its sheet taller than its form. The system's other sizings fit
   less well, in the same probe: `.form` is 549 × 400 pt whatever the sheet holds, 216 pt of it empty under quick
   entry's actions; `.page` is 704 × 724 pt; `.fitted`, "dictated by the ideal size of the content", is 320 pt wide,
   216 pt for quick entry, and left the sample's last row below the sheet's edge. So westron has no token for a sheet's
   size: it is a screen-level measure (design-language/06), and on the Mac the system's. This answers the first
   version's gap G4 (#172), which asked for a token for a least size; none is needed from macOS 15. macOS 14, westron's
   least version and the pilot's, has no presentation sizing and was not measured, as no Mac here runs it. There a sheet
   presumably takes its content's ideal size, as `.fitted` does from macOS 15, and then both its sides may fail as
   `.fitted`'s did: 320 pt wide, 216 for quick entry; the sample's last row below the sheet's edge; and with 40 rows a
   sheet 957 pt tall, past its window, its Cancel near the screen's edge. So a product that supports macOS 14 gives its
   sheet there, and only there, a least size and, for a list that can grow, a greatest one: in the `else` branch of `if
   #available(macOS 15, *)`, or under `if #unavailable(macOS 15)`, marked `// westron-lint: allow <reason>`, as a
   screen-level measure of its own (design-language/06), and checks the sheet on macOS 14. westron gives no numbers for
   it, since none was measured; the pattern's example has no such branch.
8. A product with views of its own named `Icon` or `Rule` writes `WestronUI.Icon` and `WestronUI.Rule`.
9. The scroll content takes the page margin on every side, at its top and its end as well as at its sides: the
   owner's decision of 2026-11-29, which changes iOS as well as the Mac. design-language/06: "A `ScrollView`, a stack
   or a grid that the product lays out takes westron's page margin." With the margin at the sides alone, the hint
   stood against the separator under the bar, and on the Mac, where the sheet is as tall as what it holds up to its
   window (rule 7), the last row stood on the bottom bar's separator. Every side rather than the end alone, since the
   pattern `form` pads its sheet's form on every side, and the catalog's screenshot on macOS 27.2.1 shows the same room
   above the hint and below the last row (2026-11-29).
10. Choice rows abut (`spacing: 0` in the `LazyVStack`), and any section or heading row after an earlier row takes
    `space.between-groups` (24 pt) above it, outside the row's frame. Because a ListRow's vertical padding is only
    `space.75`, without that gap a section's `Rule` sits tightly against the preceding group's last tile, against
    design-language/06 ("Groups show through space. The gap between groups is twice the gap inside one, so a person
    sees the grouping before any line"). The first item in `choices` takes no top padding, since the hint already sets
    `space.within-group` above the rows. Placing the padding outside ListRow keeps the gap out of a selectable
    section's highlight and hit area.

## Accessibility

Measured on the catalog's entry `choice-list-sheet` by its UI test `ChoiceListSheetTests` (2026-11-25, the iOS 26.3
simulator and macOS 26.7; the traits on iOS alone, where the hierarchy holds them, the selected state on both; the
current choice measured again with `.chosen` on 2026-11-27, below). The title and Cancel are the system's; on iOS the
title is the bar's heading. The hint is text. Each choice is one button labelled by its words, "Inbox": the tile adds
no word. The current one is the button whose label is "Project" alone and which is selected: `.chosen` gives the
row's element the selected trait, and no other row has it; the check adds no word (iOS 26.3, 2026-11-27: the label
"Project", the traits button, selected and static text, the frame the words' column; still the words' column on iOS
27.0 and 27.1, while on iOS 27.2, the CI runner's iPhone 17 on 2026-12-06, a row's frame is the whole row, 362 pt from
x 20, its tile included, #290). On macOS nothing of `.chosen` was
measured in this code: the pattern's test was run there on 2026-11-27 and the catalog opened no window; the prototype
of ListRow's decisions/0002 measured a chosen row a button, selected, on macOS 26.7.1. The decorative check is no
element: on iOS no image of it stands in the hierarchy, under the row's button or anywhere (2026-11-29); until #182 it
was an image with no label under the row's button, with the selected trait, the system's for the symbol `checkmark`.
How VoiceOver speaks the trait was not listened to. When a press takes another row, the check
and the selected state move to it. An unavailable one is a button labelled "Core" that is not enabled, with the trait
notEnabled on iOS. A nested
row's level is ListRow's custom content, "Level, 2", which the hierarchy a UI test reads does not hold; ListRow's unit
tests hold it. A section that can be chosen is one element, a button labelled by its words as written, "WORK", with
nothing under it: on iOS its traits are button, static text and header, the Rule's heading trait joined to the row's
one element, 338 × 44 pt on the iPhone 17 simulator (iOS 26.3, 2026-11-30; `testASectionIsOneElement`). So it is a
button and a heading at once: a person who moves by headings reaches it as they reach a static section, and a press
takes it. The pattern keeps this, the platform's own reading, and changes no component for it (ListRow's
decisions/0003). One that is only a heading is one element of text labelled "PERSONAL", with the traits static text and
header and no button. The unnamed section, drawn as "UNTITLED" (rule 6), is what WORK is: one button labelled
by its words, nothing under it, with the traits button, static text and header, and selected once a press takes it
(iOS 26.3, 2026-11-30, `testAnUnnamedSectionDrawsItsWords`). On macOS the same tests measured one button WORK and
one button "UNTITLED", each 444 × 28 pt with nothing under it, "UNTITLED" selected once a press took it, and one text
PERSONAL, 444 × 28 pt, with no element for either Rule's line (the CI runner, macOS 27.0.1, 2026-11-30, run
46367706321); the Mac's hierarchy holds no traits, so the heading is not told there.
The hierarchy holds labels and traits, not speech: what VoiceOver says for a button that is also a heading, in which
order, and how it speaks the capitals was not listened to; the name is the label as the product writes it. At the
accessibility text sizes the check moves under the title (ListRow's contract; the entry's screenshot at
accessibility3), and a choice's title wraps there. A section's name does not: it is a Rule's label, one line at
every size, and one longer than the row truncates at its end as the text grows, "HOUSEHOLD AND GARDEN" from
accessibility2 up and a longer one sooner, while VoiceOver's label stays whole (rule 6; G5). The decorative tiles are
no elements either: on iOS the sheet holds no image element at all (2026-11-29); until #174 each tile was an image
with no name beside its row's button, which the
audit's description check did not report. The accessibility audit fails Cancel's contrast on the CI
runner's iOS 27.0 simulator, in every theme and text size, and not on iOS 26.3, where its pixels are black on white
glass; the button and its ground are the system's, so the catalog suppresses the finding, and a product's audit of its
own sheet on iOS 27 may meet it too. On iOS 27.2 it may meet a second one, on rows whose tile has a list's color: with
the tile in the row's frame (above), the audit reports "Contrast failed" on amber's "Website" in the light themes and
"Contrast nearly passed" on violet's "Project" and pink's "Reading" in dark (the CI runner, 2026-12-06), and not on iOS
27.0 or 27.1. The frame's change is established; that the audit measures the tile's fill, 1.90, 3.85 and 4.11:1 on
the ground, is a correlation with exceptions. What the rows draw meets its minimum, the words and the glyphs on their
fills, and IconTile's contract holds the fill to none, so the catalog suppresses these findings for its entry (#290).

## Apple

The catalog's entry `choice-list-sheet` runs this code (decisions/0018, stage 2):
`platforms/apple/Sources/WestronCatalog/Patterns/ChoiceListSheet/ChoiceSheet.swift` is this block, character for
character, and `PatternExampleTests` fails when the two differ. On iOS the entry shows the sheet's content alone, on
macOS a real sheet over a page in the system's size: in the catalog's window of 720 × 540 pt it measures 549 × 468 pt,
as tall as the window allows, and its last row comes into view by a scroll (rule 7; the CI runner, macOS 27.0.1,
2026-11-30). The iOS entry draws no sheet's ground, so the contrast its audit and screenshots see
there is against the page's ground, not a sheet's.

```swift
import SwiftUI
import WestronUI

struct Choice: Identifiable {  // the product's model: words, a level and westron's vocabulary
    enum Kind { case item(Westron.Icon, Westron.Category?), section, heading }
    let id: String
    let kind: Kind
    let title: String  // a section's in capitals
    var level = 0
    var isCurrent = false
    var isAvailable = true
}

struct ChoiceSheet: View {
    let title: String
    let hint: String
    let choices: [Choice]  // "Top level" first, then the tree in order
    let choose: (Choice) -> Void
    let cancel: () -> Void
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Text(hint)
                        .textRole(.footnote.regular)
                        .foregroundStyle(.text.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, .space.withinGroup)
                    ForEach(choices) { row($0) }
                }
                .padding(pageMargin)
            }
            .navigationTitle(title)
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", role: .cancel, action: cancel) }
            }
        }
    }

    @ViewBuilder private func row(_ choice: Choice) -> some View {
        switch choice.kind {
        case .item(let icon, let category):
            ListRow(level: choice.level, guides: false, action: { choose(choice) }) {
                Text(choice.title)
            } leading: {
                IconTile(icon).category(category)
            } trailing: {
                check(choice)
            }
            .chosen(choice.isCurrent)
            .disabled(!choice.isAvailable)
        case .section:
            ListRow(level: choice.level, guides: false, action: { choose(choice) }) {
                Rule(choice.title)
            } trailing: {
                check(choice)
            }
            .chosen(choice.isCurrent)
            .disabled(!choice.isAvailable)
            .padding(.top, choice.id == choices.first?.id ? 0 : .space.betweenGroups)
        case .heading:
            ListRow(level: choice.level, guides: false) { Rule(choice.title) }
                .padding(.top, choice.id == choices.first?.id ? 0 : .space.betweenGroups)
        }
    }

    @ViewBuilder private func check(_ choice: Choice) -> some View {
        if choice.isCurrent { Icon(.check).foregroundStyle(.text.primary) }
    }

    private var pageMargin: CGFloat {
        #if os(iOS)
            sizeClass == .compact ? .space.page.narrow : .space.page.wide
        #else
            .space.page.wide
        #endif
    }
}
```

## Not covered

Several choices at once, or choices confirmed with Done; search in the sheet (`.searchable`, the system's); a list
short enough for a `Menu`; making a new destination from the sheet; a popover instead of a sheet; the sheet's size on
macOS 14, not measured, where a product sizes the sheet itself (rule 7); watchOS (#34); the web, deferred (#306).

## Gaps

Each is an issue against westron, opened at the owner's word on 2026-11-25, but G5, found in review on 2026-11-30;
none is designed here.

- **G3** (#171): on iOS the hierarchy is measured and held by tests (ListRow's decisions/0003, 2026-11-30): a
  section that can be chosen, named or drawn as "UNTITLED", is one button labelled by its words with the
  heading trait; one that is only a heading is text with the heading trait ("Accessibility" above). On macOS the
  same tests measured the buttons and the text on the CI runner (macOS 27.0.1, 2026-11-30), with no traits to read.
  Open: the heading on macOS, which its hierarchy does not hold; what VoiceOver speaks, on either OS; and, for the
  owner, whether an unnamed section that is a choice may be a bare line at all (rule 6) and whether a row with no
  drawn words may be given a heading trait by the product (ListRow's decisions/0003, "Open"). Issue: "ListRow and
  Rule: the name and traits of a section that is a choice".
- **G5** (#220): a section's name is a Rule's label, which Rule draws on one line at every text size, so a name
  longer than the row truncates at its end as the text grows, a longer name at a smaller size. Measured in review on the
  iPhone 17 simulator, iOS 26.3, 2026-11-30: "HOUSEHOLD AND GARDEN" shows "HOUSEHOLD AND GAR…" at accessibility2 and
  is whole at accessibility1; VoiceOver's label stays whole. Text truncated as it grows fails WCAG 2.2's 1.4.4 Resize
  Text ([F69](https://www.w3.org/WAI/WCAG22/Techniques/failures/F69), "resizing visually rendered text causes the
  text image to be clipped, truncated or obscured"). Owned by Rule, not this pattern; meanwhile a product keeps its
  sections' names short (rule 6). Issue: "Rule: a label longer than the row truncates at the accessibility text
  sizes".
