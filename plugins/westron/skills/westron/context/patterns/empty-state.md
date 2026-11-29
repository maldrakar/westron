<!-- Generated from spec/patterns/empty-state.md by `tools/westron generate`. Do not edit: change the source and
generate again (decisions/0016). -->
<!-- One of westron's patterns, copied without its front matter. Links to the rest of westron's repository are left as
their text, and a reference such as "decisions/0014", "design-language/06" or "#171" points into westron's repository;
the chapters are in `../design-language/`, the cards in `../components/`. -->

# An empty state

`empty-state` · approved · used by todo-app/list-screen · composes [IconTile](../components/icon-tile.md),
[Text](../components/text.md) and [Button](../components/button.md)

Approved by the owner on 2026-11-27 (#35, decisions/0018, point 6: the second pattern), with the recommended answer to
each of the four questions an agent proposed it with on 2026-11-26: the tile at `.imageScale(.large)`, the action at
`size: .m`, a search or a filter that leaves nothing in this pattern, and a title that is not a heading.

Argued again on 2026-11-29, after it merged, on the owner's word of that day: todo-app is the pilot, not a reference.
Each rule stands on westron's design language, Apple's guidance, a component's contract, a measurement on the
catalog's entry `empty-state` or the owner's own decision, which the rule names; the pilot is the evidence of what a
product needs and the source of the sample words. Where neither decides, the rule says that its answer is an open
choice. Apple's guidance quoted here was read on 2026-11-29, through the data the pages render
(`/tutorials/data/design/human-interface-guidelines/<page>.json` and `/tutorials/data/documentation/swiftui/<path>.json`
on the same site): the HIG's [Writing](https://developer.apple.com/design/human-interface-guidelines/writing) and
[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons), and SwiftUI's documentation of
[`ContentUnavailableView`](https://developer.apple.com/documentation/swiftui/contentunavailableview).

Where the pattern differs from the pilot today (todo-app, `EmptyScreenView.swift`, `TaskList.emptyWords`):

- The empty state is the system's `ContentUnavailableView` (Parts). The pilot draws its own stack of a tile, a title
  and a line.
- Its tile is about 52 pt at the default text size (G1). The pilot's is 64 pt.
- A filter that leaves nothing shows the neutral tile with `magnifier`, a title that names the filter and a message
  that says how to widen it (rule 8). The pilot shows the list's own tile and words, "Nothing here yet" over what fills
  the list, when its tag bar's filter leaves no row.

Its place under the header, its words for an empty list and its having no action are the pilot's own today.

## When to use

A screen, or the whole content of a pane, has nothing to show, and that is its state, not a failure and not a wait:
the pilot's list with no task in it (todo-app's list screen, `TaskList.emptyWords`: "Nothing here yet" over "Add a
task here, or drag one in."; Trash's "Trash is empty"; Logbook's "Nothing done yet"; a new list's "A new list"), a
service with no deployments yet, a search or a filter that leaves nothing (the pilot's list when its tag bar's filter
leaves no row; rule 8). The screen keeps its own header and bars; the empty state stands where its content would.

Not for:

- **Content that is still loading.** A read that has not finished is not empty: the screen shows the system's
  `ProgressView` until it has (the pattern `loading`, decisions/0018, point 6), and only an answer of nothing shows an
  empty state. "Nothing here yet" before the read ends would be a false sentence (design-language/01, "Never invent a
  cause").
- **A failure.** A read that failed says what failed and what state the data is in (design-language/01, "Say what
  happened and what it left"), in the pattern `errors`; an empty state would hide it. SwiftUI's documentation counts
  "a network error" among the uses of `ContentUnavailableView`; westron gives a failure the pattern `errors`' line
  instead, for the reason just given.
- **An empty section of a list.** A block, a group or a column with nothing in it keeps its header and the row that
  adds to it, as the pilot's empty blocks keep "+ Add task" so that a list just added has a place to put a task. A
  tile and a title there would be a screen's state drawn inside one part of a screen, and would push the sections
  after it down by a screenful.

## Parts

| Part | Built from | Why |
|---|---|---|
| The container | The system's `ContentUnavailableView`, its label, description and actions | The system's (decisions/0014, "What stays the system's"; chapter 09), and the one its documentation names for this case: "It is recommended to use ContentUnavailableView in situations where a view’s content cannot be displayed. That could be caused by a network error, a list without items, a search that returns no results etc." It centres its parts, spaces them and sets their reading order. westron gives it its content, not a style: SwiftUI has no style for it |
| The mark | `IconTile(icon)` in the label's icon, decorative, in the `.category(_:)` of the empty thing; `.imageScale(.large)` on it | The tile is the empty thing's own mark, the one its rows and header show (IconTile's contract names the empty screen). In the icon slot it takes the font the system gives that icon: at `medium` it measured 39 pt at the default text size, at `large` 52, which the owner chose on 2026-11-27; no guidance found sets an empty screen's mark at a size (G1) |
| The title | `Text` in the label's title, `.textRole(.heading.medium)` and `.foregroundStyle(.text.primary)` | `heading.medium` is the role of "the title of … an empty state" (design-language/03). The system sets its own font and color on the slot; the role and the color written on the `Text` are what hold |
| The message | `Text` in the description, `.textRole(.subheadline.regular)` and `.foregroundStyle(.text.secondary)` | `subheadline.regular` is supporting text (design-language/03); `text.secondary` meets the text contrast on the canvas, which the system's own gray for the slot is not held to |
| The action, where there is one | A `Button` in the actions, `.buttonStyle(.primary, size: .m)` | The one thing that fills the screen is its main action, and primary is "the one main action on a screen" (Button's contract; design-language/00, principle 3: "on one screen, the accent fills one action, the primary one"). The system sets a small control size in the slot, which drew size `s` (28 pt on iOS); the size written holds `m`, the size westron's buttons take elsewhere, so the action matches the screen's other buttons (the owner's answer of 2026-11-27; the HIG's Buttons: "placing two buttons of different sizes near each other can make the interface look confusing and inconsistent") |

## Rules

1. **The screen keeps what it has.** The empty state takes the content's place, not the screen's: the header, the
   bars and the floating buttons stay. SwiftUI's documentation gives the view to "situations where a view’s content
   cannot be displayed": the content, not the screen around it, and the header is what names the empty thing (rule
   2). In a screen whose content scrolls under its header, it stands under the header in the same scroll view, where
   the content would be, as in the pilot's list today, and on a board above the columns; over a `List` that has no
   rows it is the list's `.overlay`, so the list keeps its bars (rule 6 says what an overlay does at the largest text
   sizes). It is laid out in the room it is given and centred there.
2. **The tile is the thing's own, and decorative.** A list's empty screen shows the list's tile in the list's color,
   `IconTile(list.icon).category(Westron.Category(rawValue: list.color))`. A screen that is no list's has the neutral
   tile, `.category(nil)`, with the glyph of what would fill it (`tray` for a service's deployments). The tile carries
   no label: the title names the state and the screen's header names the thing, so a label would only repeat them
   (IconTile's contract). Never the accent, and never a symbol of the system's spelled out: the glyph is a name of the
   registry. IconTile's contract gives a tile a list's color or the neutral ground and nothing else; design-language/02
   says that "`background.selected` and `accent-subtle` lay the accent lightly under a selected row or an empty
   state's tile", a ground no component draws today. The contract decides here, and the sentence in the chapter is
   an open question for the owner.
3. **The words are the product's, and say two things** (design-language/01, "An empty screen names its state and
   says what will fill it"). The title names the state in a few words, in sentence case, with no period: "Nothing
   here yet", "Trash is empty", "No deployments yet". The message says what fills the screen, in one or two
   sentences that end with a period, naming what a person does or what will arrive: "Add a task here, or drag one
   in.", "Tasks that match this list’s rule will show up here.", "Each deployment of this service will show up here."
   No apology, no exclamation mark, no "we", and "you" only where the sentence needs it; curly quotes and apostrophes.
   A message about what a person can do names the control they will use as it is labelled on the screen. The HIG's
   Writing: "An empty screen can be daunting if it isn’t obvious what to do next, so guide people on actions they can
   take", and "Remember that empty states are usually temporary, so don’t show crucial information that could then
   disappear".
4. **At most one action, and only where the screen offers no other way.** The HIG's Writing goes on: "and give them a
   button or link to do so if possible". Where the screen already shows that button, the empty state's words point to
   it (rule 3) and it gives no second one: a second button doing the same thing would be a second primary action,
   and "A screen with more than one accent-filled button is a review finding" (design-language/00, principle 3). The
   pilot's list is that case: its "+" floats over the screen and "+ Add task" ends every block, and its empty state
   has no action, as here. A screen whose only way to be filled would otherwise be a menu or another screen gives
   that one action here, labelled with a verb (design-language/01, "Labels are verbs for actions"; the HIG's Writing:
   "When labeling buttons and links, it’s almost always best to use a verb"): "Deploy", "Add task", "New list". A
   command that asks for more before it acts ends with an ellipsis, "Import…". Whether a screen whose button stands
   elsewhere, out of sight, should repeat it here as a secondary button is an open choice of this pattern. Two
   actions, or a link to help beside the action, are not covered.
5. **Every `Text` writes its role and its color.** The system styles the label's title and the description itself;
   westron reaches into a system view only through what the product puts in its slots (decisions/0014). Leave out
   `.textRole(_:)` or `.foregroundStyle(_:)` and the slot draws the system's own font or gray. The button writes its
   variant and its size for the same reason.
6. **Every text size.** The tile, the title and the message grow with Dynamic Type, and the system wraps the words;
   at the accessibility sizes a tile and three lines fill a phone's screen, so the empty state stands in a scroll
   view, since text is never clipped (design-language/03); the pilot's list today does the same. As a `List`'s
   `.overlay` it is not part of the list's scroll content, and the
   system's view keeps it whole by itself: measured on 2026-11-27 on the iOS 26.3 simulator (iPhone 17) at
   accessibility5, the deployments sample over an empty `List`, the whole screen its room, fits with its tile, and a
   probe with its message three times over scrolls within the view, from the title to the action, with the tile left
   out. So a long message keeps its words there but loses its tile; macOS is not measured.
7. **The empty state goes when content comes.** The product shows it when its read answers nothing and removes it on
   the first row; it is never shown beside rows.
8. **A search or a filter that leaves nothing is an empty state too**, built the same way, not the system's
   `ContentUnavailableView.search(text:)`, whose words take the system's font and gray, which are not held to
   westron's contrast on the canvas. What is empty is the result, not a list: the tile is the neutral one with
   `magnifier`, `.category(nil)`. The title names what was searched or filtered, "No tasks tagged #home"; the message
   says how to widen it, "Clear the filter to see every task.". The action that clears the filter is given only where
   the screen shows no other way to clear it (rule 4): the pilot's tag bar stays on its list's screen, so its filtered
   list has none, and neither does a search, whose field stays on the screen. The pilot today: a filter that leaves
   nothing shows the list's own empty state, its tile and "Nothing here yet", which says the list is empty when it is
   not (design-language/01, "Never invent a cause").

## Accessibility

Measured on the catalog's entry `empty-state` by its UI test `EmptyStateTests` and the accessibility audit
(2026-11-26 and 2026-11-27, the iOS 26.3 simulator; macOS: see below). The empty state is read in its order, title,
message, action. The label is one text element named by the title, "Nothing here yet": its frame holds the tile and
the title, and the tile adds no word; no image element stands beside it, so the decorative tile is hidden here, unlike
beside a row's title (the first pattern's G5, #174). The title has the static text trait and no heading trait: the
screen's own title is its heading, and the system gives the empty state's title none, which the owner left so on
2026-11-27. The message is a text of its own, "Add a task here, or drag one in.". The action is one button named by
its words, "Deploy, button", 90 × 36 pt at `size: .m` (76 × 28 pt with no size, as the system's slot sets it), and a
press runs it once.

The accessibility audit of the entry passes its five tests (the default settings, the dark and both high-contrast
themes, the accessibility text sizes) with one finding suppressed: "Contrast failed" on the label of each sample with
the neutral tile, "No deployments yet" in the four themes at the default text size, "No tasks tagged #home" in the same
four and at accessibility5. Why is inferred from a probe, not read from the audit, which reports no colors: the
label's element is named by the title and its frame holds the tile; the finding goes when the same tile takes a list
color (teal, a probe on each of the two samples), and never comes on the first sample's teal tile. So the audit is
taken to measure the neutral tile's ground, `background.muted` on the canvas, which IconTile's contract holds to no
contrast minimum, while the title is `text.primary` on the canvas. A product's own audit of an empty state with the
neutral tile may meet the same finding.

On macOS the entry is not measured yet. On 2026-11-27 one screenshot, light, showed it: the three samples centred in
the window, the title in `heading.medium` and the message in `subheadline.regular` with more room between them than on
iOS, the list's tile in teal drawn lighter than on iOS, and the action below the window's first screen. Every other
run that day, while the Mac's screen was in use, launched the catalog with no window at all (the hierarchy the UI test
read held the application and nothing in it), for this entry and for `icon-tile` alike, so the dark screenshot,
`EmptyStateTests` and the macOS audit ran against nothing; on 2026-11-26 the same happened for every entry. They are
still to be taken on a free screen.

## Apple

The catalog's entry `empty-state` runs this code (decisions/0018, stage 2):
`platforms/apple/Sources/WestronCatalog/Patterns/EmptyState/EmptyState.swift` is this block, character for
character, and `PatternExampleTests` fails when the two differ. The entry shows three samples one under the other on
the canvas: the pilot's empty list, with its tile in teal and no action; the same list when its tag filter leaves no
row (rule 8), with the neutral tile, `magnifier`, and no action, since the tag bar stays on that screen; and a technical
product's screen of deployments, with the neutral tile and the action "Deploy". A product calls it in place of its
content, under its header (rule 1): `if tasks.isEmpty { EmptyState(icon: list.icon, category:
Westron.Category(rawValue: list.color), title: words.title, message: words.text) }`.

```swift
import SwiftUI
import WestronUI

struct EmptyAction {  // the one action that fills the screen, where the screen shows no other way to
    let title: String  // a verb: "Add task", "Deploy"
    let run: () -> Void
}

struct EmptyState: View {
    let icon: Westron.Icon  // the empty thing's own glyph, as the product stores it
    let category: Westron.Category?  // its list color; nil draws the neutral tile
    let title: String  // names the state: "Nothing here yet"
    let message: String  // says what will fill it
    var action: EmptyAction? = nil

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(title)
                    .textRole(.heading.medium)
                    .foregroundStyle(.text.primary)
            } icon: {
                IconTile(icon)
                    .imageScale(.large)
                    .category(category)
            }
        } description: {
            Text(message)
                .textRole(.subheadline.regular)
                .foregroundStyle(.text.secondary)
        } actions: {
            if let action {
                Button(action.title, action: action.run)
                    .buttonStyle(.primary, size: .m)
            }
        }
    }
}
```

## Not covered

Loading (the pattern `loading`) and failures (the pattern `errors`); an empty section of a list, which keeps its
header and its add row ("When to use"); two actions, or help beside the action; an illustration in the tile's place,
which design-language/01 leaves open (its question 5); an empty sidebar, menu or picker; watchOS (#34); the web, with
phase 6.

## Gaps

None is an issue yet: a gap becomes one only at the owner's word (decisions/0018, "Consequences").

- **G1**: IconTile has no size of its own, only the relative scale against the text role around it, and in
  `ContentUnavailableView`'s icon slot it takes the font the system gives that icon: 39 pt at `medium` and 52 pt at
  `large` at the default text size on the iOS 26.3 simulator, measured on the entry's screenshots. No option or token
  sets an empty screen's tile at a size of its own, and no guidance found says what that size is; the pilot's canvas
  draws its tile at 64 pt (todo-app, `TaskList.Metrics`, "the tile 64 across"), which shows the need, not the answer.
  Meanwhile a product writes `.imageScale(.large)` on the tile, as the owner decided on 2026-11-27, which keeps the
  tile larger than the title below it. Issue, if the owner opens one: "IconTile: the size of an empty screen's tile".
