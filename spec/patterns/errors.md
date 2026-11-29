---
id: errors
title: Errors beyond a field
status: approved
summary: How a screen says that something failed, or asks before what cannot be undone; the system's alert with a destructive action and Cancel for a confirmation, on every platform, and a status line in place, with a retry where one can mend it, for a failure.
consumers: [todo-app/lists-screen, todo-app/list-screen, todo-app/quick-entry]
components: [icon, text, button]
tokens: [typography.body.regular, color.status.danger.icon, color.status.danger.text, color.status.danger.background,
  color.status.danger.border, space.100, space.within-group, space.card, radius.card, stroke.thin]
icons: [xmarkCircleFill]
gaps: [G1, G2]
---

# Errors beyond a field

Approved by the coordinating agent on 2026-11-28 under the owner's delegation of 2026-11-27 (decisions/0018). The
fourth pattern of #35 (decisions/0018, point 6: "`errors` beyond a field: an alert, a confirmation, a status line, the
pilot's delete confirmation").

Argued again on 2026-11-29, before its pull request merged, on the owner's word of that day: todo-app is the pilot, not
a reference. Each rule stands on westron's design language, Apple's guidance or a measurement on the catalog's entry
`errors`; the pilot is the evidence of what a product needs and the source of the sample words, and where the pattern
differs from what the pilot does today, the rule says so ("The pilot today"), so that the pilot can be corrected later.
Where neither guidance nor a measurement decides, the rule says that its answer is an open choice. Apple's guidance
quoted here was read on 2026-11-29: the HIG's
[Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts) and
[Action sheets](https://developer.apple.com/design/human-interface-guidelines/action-sheets), through the data those
pages render (`/tutorials/data/design/human-interface-guidelines/alerts.json` and `action-sheets.json` on the
same site), and SwiftUI's documentation of
[`alert(_:isPresented:presenting:actions:message:)`](https://developer.apple.com/documentation/swiftui/view/alert(_:ispresented:presenting:actions:message:)-8584l)
and
[`confirmationDialog(_:isPresented:titleVisibility:presenting:actions:message:)`](https://developer.apple.com/documentation/swiftui/view/confirmationdialog(_:ispresented:titlevisibility:presenting:actions:message:)-8y541).

Where the pattern differs from the pilot today:

- The status line shows danger's glyph and its colors, on a band of its own (Parts; design-language/08: "A status
  always has an icon and a word"). The pilot's sentence is plain text in its ink on a strip of material or of the
  screen's paper, with no glyph (todo-app, `sentenceStrip` in `RootView.swift`, `listsSentence` in `ListsTree.swift`).
- The line is announced as it appears (rule 7). The pilot posts no announcement.
- A form's save that failed is a status line, set apart from a field's error (rule 8). The pilot's quick entry shows
  "The task could not be saved." as the same plain text, in the same place, as its refusal of the title.

The confirmation is the pilot's own: the system's alert, its act destructive, Cancel, the words of design-language/01.

## When to use

Something the person did, or a screen's read, did not happen as asked, or the person is about to do what cannot be
undone. There are three ways to say it, and each job takes one:

- **A confirmation**, before an act that cannot be undone: the system's alert, which asks with the product's words and
  offers the act and Cancel. The pilot's delete of a list or an area (todo-app's lists screen, `ListsDialogs`,
  `docs/specs/lists-screen.md`, section 6): "Delete “Groceries”?" over "One list inside it goes with it. No task is
  deleted.", Delete and Cancel.
- **A status line**, for a failure: a band in the screen, where the failure happened, with the product's sentence and,
  where trying again can mend it, the action that does. The pilot needs one on each of its screens and says its
  failures as a sentence under the screen's content (todo-app's list and lists screens, `TaskList.Problem` and the
  lists' `problem`): "The change could not be saved, so nothing was written.", "The task could not be moved, so it may
  have moved only in part."; its quick entry says "The task could not be saved." in its form. The pilot has no retry
  anywhere; a technical product's screen whose read failed, "The deployments could not be loaded." with "Try again",
  is this pattern's example of one.
- **An alert for a failure**, only where no screen is left to hold the line (rule 9). The pilot has none, and the
  pattern's example shows none.

Not for:

- **A field's error.** A value the product refuses stands under its field: the pattern `form`, rule 10. A form's save
  that failed is this pattern's (rule 8).
- **An empty screen.** A read that answered nothing is the pattern `empty-state`; a read that failed is this one's,
  and never shows an empty state, which would say something false (design-language/01, "Never invent a cause").
- **A wait.** A read or a save still running is the pattern `loading`; the retry's own loading is rule 6.
- **A delete that can be undone.** It does not ask (rule 2).

## Parts

| Part | Built from | Why |
|---|---|---|
| The confirmation | The system's `.alert(_:isPresented:presenting:actions:message:)`, on iOS, iPadOS and macOS alike: the title, the message as a `Text`, a `Button` with `role: .destructive` named by the act's verb, then a `Button("Cancel", role: .cancel)` | The HIG asks for an alert before an act that cannot be undone, with a Cancel button (rule 3), and alerts stay the system's (design-language/09). It centres itself, dims the screen behind it, orders and sets apart its buttons, and on the Mac gives Esc to Cancel (measured, rule 4). westron styles nothing in it (rule 1) |
| The command that asks | The product's own: a menu item, a swipe action or a westron `Button`, each with `role: .destructive`, named by the same verb, with no ellipsis | The verb the person chose is the verb the alert offers, so they see they are about to do what they asked for; the HIG asks for an act's button titled by "a specific button title like “Erase,” “Convert,” “Clear,” or “Delete”". It asks no more input, only a yes, so no ellipsis (design-language/01) |
| The status line | An `HStack(alignment: .firstTextBaseline, spacing: .space100)`: `Icon(.xmarkCircleFill)` in `status.danger.icon`, decorative, and the product's sentence in `status.danger.text`, both in `body.regular`; padded `space.card`, on `status.danger.background` in a `RoundedRectangle` of `radius.card`, outlined in `status.danger.border` at `stroke.thin` | A failure is danger's status, and a status shows its glyph and its words (design-language/02, 07, 08); the words carry it, so color is not its only signal (design-language/08). The quiet ground is "the ground of a banner" and the border "of a banner" (the tokens' own words); the text and the glyph on that ground, and the border on the canvas, are declared contrast pairs in every theme (`tools/westron tokens contrast`). `body.regular` is main text (design-language/03), the size of the pilot's sentence too; `space.card` and `radius.card` are a panel's |
| The retry, where there is one | A `Button` beside the sentence, `.buttonStyle(.secondary, size: .m)` with `.loading(_:)`, named by a verb, "Try again"; under the sentence at the accessibility text sizes (`AnyLayout`) | Labels are verbs for actions (design-language/01). secondary sits beside the screen's own primary action without a second accent; `m` is the size westron's buttons take elsewhere. Loading keeps its label and takes no second press (Button's contract) |
| Where the line stands | Where the failed thing is: in the content's place when the screen has nothing else to show; under the screen's content, outside its scroll view and above its bars, when the screen still shows what it showed; in a form, above its actions (rules 5 and 8) | A person reads a failure where it happened, and a scroll does not take it away; under the content, the content keeps its place as the line comes and goes (measured, rule 5) |

## Rules

1. **System containers stay the system's.** The confirmation is SwiftUI's `.alert`: on Apple alerts stay with the
   system (design-language/09, "What stays with the system"), so no westron style, surface, color or font goes in it,
   and none could: on iOS an alert takes only buttons whose labels are text ("On iOS, tvOS, and watchOS, alerts only
   support controls with labels that are Text"), and draws them itself. The destructive action takes the system's red
   and Cancel the system's look, on iOS and on the Mac, and westron's colors do not reach them (design-language/09:
   whether westron's accent becomes the app's tint, so that alerts show it, is open). westron styles what stands in the
   product's own views: the command that asks and the status line.
2. **Ask only before what cannot be undone, and always before it.** The HIG: "Avoid displaying alerts for common,
   undoable actions, even when they’re destructive", and "when people take an uncommon destructive action that they
   can’t undo, it’s important to display an alert in case they initiated the action accidentally". The pilot's two
   cases are the example: its task, which goes to the Trash and comes back from it, does not ask (todo-app,
   `docs/specs/list-screen.md`, section 6, the owner's decision of 2026-11-01); its list and its area, whose lists go
   with them, always ask (`docs/specs/lists-screen.md`, section 6). The pilot today: the same.
3. **A confirmation is the system's alert, with the product's words, on every platform.** Its title asks, in a few
   words, naming the thing with curly quotes: "Delete “Groceries”?", "Delete the “Home” area?" (design-language/01; the
   HIG: "Write a title that clearly and succinctly describes the situation", and avoid "overly long titles that wrap to
   more than two lines"). Its message says what goes and what stays, which is what lets a person say yes
   (design-language/01): "One list inside it goes with it. No task is deleted.", "Its lists stay.". The HIG asks for
   informative text "only if it adds value", and this is the value: no "Are you sure?", no "This cannot be undone.",
   since the question is only ever put before what cannot be undone (rule 2), so it says so by being there. The act is
   named by its verb, the command's own, "Delete", never "OK" or "Yes" (the HIG: "The meaning of “OK” can be unclear
   even in alerts that ask people to confirm that they want to do something"); Cancel is "Cancel" ("Always use the
   title “Cancel” for a button that cancels an alert’s action"), with `role: .cancel`. The alert has these two buttons
   and no third.

   The act takes `role: .destructive`. That is westron's own choice, made against the HIG's example that is closest to
   this question, and it stays open. Danger is the status of "an action [that] destroys data" (design-language/02).
   The HIG keeps the destructive style for "a destructive action people didn’t deliberately choose", and its example
   of the other case is Empty Trash: "when people deliberately choose a destructive action — such as Empty Trash — the
   resulting alert doesn’t apply the destructive style to the Empty Trash button because the button performs the
   person’s original intent", since "the convenience of pressing Return to confirm the deliberately chosen Empty Trash
   action outweighs the benefit of reaffirming that the button is destructive". A person who chooses Delete on a list
   has chosen it as deliberately as Empty Trash, so read by that example the act would take no destructive style and
   Return would confirm it. westron puts the style on it all the same: the question is asked because the act cannot
   be undone (rule 2), which the HIG gives as the reason to ask at all, "in case they initiated the action
   accidentally", and for a person who may not have meant it the HIG advises: "If you want to encourage people to
   read an alert and not just automatically press Return to dismiss it, avoid making any button the default button."
   With the destructive role the Mac's alert has no default button, and Return presses nothing (measured, rule 4).
   The cost is the Return that the HIG's example keeps. The pilot today: the same.

   It is the alert on the iPhone, the iPad and the Mac, and not `.confirmationDialog`. The HIG asks for an alert here
   (rule 2), and: "If there’s a destructive action, include a Cancel button to give people a clear, safe way to avoid
   the action." It keeps the action sheet, which SwiftUI's dialog is ("you can offer action sheet functionality in all
   platforms by specifying a presentation modifier for a confirmation dialog"), for "choices related to an intentional
   action", and an alert "doesn’t provide additional choices related to the action": this question has none, only the
   act and Cancel. Measured on the same question (the catalog's entry, `-WestronErrorsContainer`, `ErrorsTests`,
   2026-11-29): on iOS 26.3 the dialog is a popover hanging from the command, on the iPhone 17 as on the iPad Pro
   11-inch (M5), though SwiftUI's documentation names only "regular size classes in iOS" for it; it has no Cancel
   button, since the system drops the one whose role is cancel and leaves a press anywhere outside as the only way out;
   and it shows its title only where the product asks with `titleVisibility: .visible`. The alert stands in the screen's
   centre on both, with its title, its message, Cancel and Delete, and nothing outside it answers a tap. On macOS
   27.2.1 the dialog is the alert's own sheet, alike in every measured respect, so it would gain nothing there. The
   pilot today: an alert, as here. A dialog is for a choice among several acts a person started, a choice this pattern
   does not cover ("Not covered").
4. **Nothing changes until the act is pressed, and every other way out is Cancel.** The product puts the question up
   and does nothing else; the act runs only from its button. Cancel takes the question away and changes nothing, and so
   does Esc on the Mac. A tap or a click anywhere outside the alert does nothing, on the iPhone, the iPad and the Mac.
   Return presses neither button on the Mac: the alert has no default button (rule 3), so a Return meant for the screen
   never deletes. All measured ("Accessibility"). The HIG lists Esc and Command-Period on an attached keyboard among the
   ways to cancel an alert on iOS and iPadOS too; not measured, since the iOS simulator's `typeKey` reaches no key of an
   alert or a popover, as it reaches no default button's shortcut (`ButtonBehaviorTests`). A product sets no
   `.keyboardShortcut(.defaultAction)` on the act: SwiftUI makes such a button the default one ("You can influence the
   default button by assigning it the defaultAction keyboard shortcut"), which rule 3 keeps away.
5. **A failure is a status line, where it happened.** Not an alert: the HIG asks to "avoid using an alert merely to
   provide information", since "people don’t appreciate an interruption from an alert that’s informative, but not
   actionable", and "if you need to provide only information, prefer finding an alternative way to communicate it
   within the relevant context", such as "a nonintrusive label that describes the problem". The product's sentence
   says what failed and what it left (design-language/01): "The change could not be saved, so nothing was written.",
   "The tasks could not be read, so this list may be out of date.". The general sentence where the cause is not known,
   never a cause it may not be; no "Error:", no codes, no apology, no exclamation mark (design-language/01; the HIG
   asks to avoid a title "like “Error” or “Error 329347 occurred”"). When the screen still shows what it showed, a
   write that failed or a read that could not bring it up to date, the line stands under the screen's content, outside
   its scroll view and above its bars: a scroll does not take it away, and the content keeps its place as the line comes
   and goes, since the scroll view gives way at its bottom edge (measured: the list's text stands where it stood when
   the line goes). Under the content rather than over it is this pattern's choice, which no guidance found decides, and
   it stays open: whether a person sees a line at the bottom as soon as one at the top has not been measured. The pilot
   today: under its content too. When the screen has nothing else to show, its first read failed, the line stands in
   the content's place, under the screen's header, and the screen shows no empty state.
6. **A retry only where trying again can mend it.** A person should "never have to guess whether to try again"
   (design-language/01): the sentence says what the data's state is, and "Try again" says that trying again can change
   it, so it stands in the line only where the product can make the same request again as it was: a read, or a write
   it still holds. Where it cannot, a "Try again" would promise what it cannot do, and the person's next action is the
   way on. The pilot today: no line of it has a retry, and none could, since its module keeps no change that failed
   ("so nothing was written"). While the retry runs, its button loads and takes no second press; one that succeeds
   takes the line away, and the content takes its place; one that fails again leaves the line, with the product's
   sentence, old or new. `run` returns only when the request has ended and the product has updated or removed the line:
   a product whose `send` only starts the work elsewhere, as the pilot's does, awaits its request's end in `run`, since
   `{ send(.retry) }` would return at once, announce the old sentence as failed again and load for a frame.
7. **The line stays until the failure is mended or the person acts again.** It does not go by itself after a time: a
   person who reads slowly, or who hears the screen, would lose it (WCAG 2.2.1). It has no close button: the line says
   the state the data is in now (design-language/01), so it goes when that state changes, when the failure is mended
   or the person's next action on the screen makes a new one, and a close button would be one more control in every
   line, beside its retry. That is this pattern's choice, which no guidance found decides, and it stays open. The pilot
   today: its module clears its sentence with the person's next action (`TaskList`, `state.problem = nil`), as here. A
   line that appears, and a retry that fails again, are announced once with the sentence
   (`AccessibilityNotification.Announcement`), so that a person on another part of the screen hears it: a failure is a
   status message, "a change in content that is not a change of context" telling "on the existence of errors", which
   WCAG 2.2 (4.1.3, written for markup) asks assistive technologies to present "without receiving focus". The line
   announces itself as it appears, with its screen too, since the failure is news then; a product that shows the line
   in a `List` or a lazy stack, where it appears again each time it scrolls back into view, announces from its model
   when the failure happens instead, and drops the line's `onAppear`. The pilot today: no announcement.
8. **A form's save that failed is the form's line, above its actions.** The draft stays as typed, the line stands under
   the last field and above Cancel and the primary action, and the primary action is the retry: the line has no "Try
   again" of its own. No field is wrong, so the sentence takes neither a field's place nor a field's look: a field's
   error stands under its field as that field's refusal (the pattern `form`, rule 10), and a failed save drawn so would
   say a field is wrong, a cause it is not (design-language/01, "Never invent a cause"). The pilot today: its quick
   entry shows "The task could not be saved." as the same plain text, in the same place, as its refusal "A title
   cannot be empty.". Not in this pattern's example and not measured.
9. **An alert for a failure only where no screen is left to hold the line.** A failure that comes after the screen
   that started it has gone, such as a save that failed as its window closed, has nowhere to stand: then the system's
   alert, its title the product's sentence, and its one button the system's own OK (an empty `actions`: "If no actions
   are present, the system includes a standard “OK” action"; the HIG allows "OK" "in informational alerts only"), or
   the verb that tries again beside Cancel. Anywhere a screen can hold the line, the line it is (rule 5). The pilot has
   no such case; not measured.
10. **Every text size.** The sentence wraps and never shortens: the line under the content takes the height its words
    need and the content above it gives way, so at accessibility5 the pilot's sentence, seven lines, takes about half
    an iPhone's screen. The retry moves under the sentence at the accessibility sizes, as the form's actions do, in one
    `AnyLayout`. Keep the sentence to one sentence.

## Accessibility

Measured on the catalog's entry `errors` by its UI test `ErrorsTests` and the accessibility audit: the iOS 26.3
simulator, iPhone 17 (2026-11-28 and 2026-11-29) and iPad Pro 11-inch (M5) (2026-11-29), and macOS 27.2.1.

On iOS each line's sentence is one static text, "The deployments could not be loaded.", read after the section's
heading, "Deployments, heading"; the retry is one button after it, "Try again", 36 pt high at `size: .m`, and while it
runs its value is "Loading". The command is one button named by what it does and to what, "Delete “Groceries”". The
glyph of the line inside the scroll view adds no element; the glyph of the line under the content, outside the scroll
view, is an unnamed image element, though Icon hides a decorative glyph (G2, #188; with an action in that line, a
probe, the same; on the iPad the same). The alert is an alert named by its title, "Delete “Groceries”?", in the
screen's centre, with its title and message as texts and two buttons, "Cancel" and "Delete", Cancel at the leading
side. On macOS the sentences are texts whose value is the words; the alert is a sheet in the window's centre, named by
the system's word for an alert, with the same title, message and two buttons in the same order, the act drawn in the
system's red and neither button blue; the glyphs add no element.

The order: the line under the content stands after the content in the hierarchy, on both platforms: the page's stack
holds the scroll view, then the line, and the hierarchy's containers hold "Groceries", "Deployments", the first line's
sentence and then the second's, in that order (`ErrorsTests` asserts it). On iOS, XCUITest's list of every static text
puts the line under the content first; it lists elements by their depth, and that line stands a level above the
content's texts, which the scroll view holds. The containers hand assistive technology the hierarchy's order, which
is the reading order here, so the page needs no sort priority. Whether VoiceOver reads them in the hierarchy's
order has not been listened to.

What the pattern promises, measured by the same test on both platforms: the command puts the alert up and changes
nothing; Cancel takes it away and the list stays, twice in a row; Delete takes it away and deletes the list once; a tap
or a click outside the alert leaves it up and changes nothing. On the Mac, Esc is Cancel and changes nothing, and Return
presses nothing: the alert stays up for 3 s and the list stays, and Esc then takes it away. The retry loads while it
runs; the page's first try fails again, and the line stays and the retry ends; the second succeeds, and the
deployments take the line's place. The line under the content goes with the person's next action on the page, and the
list's text stands where it stood. Not measured: what VoiceOver says of the announcement, since a UI test hears
nothing; whether VoiceOver stops on G2's image; Esc and Return in an iOS alert with a keyboard (rule 4); whether the
alert shows an empty title while it goes away, as its title is read from the binding, which turns nil then; a form's
line (rule 8) and an alert for a failure (rule 9).

The rejected dialog, measured beside the alert by the same test (`testTheRejectedDialog`, rule 3): on iOS, the iPhone
and the iPad alike, a popover under the command, its contents a sheet element with the title and the message as texts
and one button, "Delete", and no "Cancel"; the system's dismiss region covers the screen, an element named in the
system's language ("закрыть всплывающее меню" on the measuring simulator, set to Russian), and a tap outside the
popover takes the question away and changes nothing. With `titleVisibility` left to the system the title is no element
at all and the sheet has no name. On the Mac the dialog is the alert's sheet: the title shown either way, Cancel at the
leading side, a click outside answered by nothing, Esc its Cancel.

The retry on danger's ground, measured from the tokens on 2026-11-29. A secondary Button keeps its own fill,
`background.muted`, opaque, and its label, `text.primary`, stands on that fill, a declared pair: 12.92, 11.19, 14.41
and 12.98:1 at rest in light, dark, light-hc and dark-hc (`tools/westron tokens contrast --all`), and at least 8.41:1
on the fill under the pointer and pressed. No pair is declared for the fill against the band it stands on,
`status.danger.background`; computed from the tokens' colors with WCAG 2's formula, it stands 1.04:1 off the band in
light and 1.08:1 in dark at rest, 1.17 and 1.23 under the pointer, 1.33 and 1.44 pressed, the same in the
high-contrast themes, where the button also draws its outline in `border.strong`: 4.94:1 on the band in light-hc and
5.44:1 in dark-hc, above the 3:1 of WCAG 1.4.11. So no declared target fails, and no gap is recorded. In the standard
themes the fill is under 3:1 on the band as it is on the canvas (1.11:1 in light) and on the sunken ground (1.04:1),
the deliberate deviation of design-language/08, limited to the standard themes, where the button is found by its
words; on the band it is as faint as on the sunken ground, which that deviation's numbers cover but do not name.

The iOS audit passes its five tests (the default settings, the dark and both high-contrast themes, the accessibility
text sizes) with no suppression. Before the sentence took the height its words need (rule 10), it reported "Text
clipped" on the line under the content at the default and the accessibility sizes, and at accessibility5 the line
showed "so nothin…"; and with the command beside "Groceries" at accessibility5, the command's word broke letter by
letter, so the page stacks the two there. The macOS audit reports the three findings it reports on every entry of this
Mac, none on the entry's elements: "Contrast failed" on the window's title, "Westron Catalog", and "Element has no
description" on the window's group and on the menu bar, in three of its five tests (both dark themes pass); they are
the catalog window's and the system's, and are not suppressed (the pattern `form`, "Accessibility").

## Apple

The catalog's entry `errors` runs this code (decisions/0018, stage 2):
`platforms/apple/Sources/WestronCatalog/Patterns/Errors/Errors.swift` is this block, character for character, and
`PatternExampleTests` fails when the two differ. The entry shows three samples on the canvas, at the page margin: the
pilot's list "Groceries" with a destructive Button, "Delete", that asks, in the place of the pilot's menu item, so that
a UI test presses it; a technical product's deployments whose read failed, the line in the content's place with "Try
again"; and the pilot's write that failed, its line under the page's scroll view. No Rule parts them, as on the other
pattern entries: drawn here, Rule would put the entry in the pull-request audit of every change to Rule, which already
selects 4 entries, and take the last place under the limit (`fan_out_limit` in `tools/apple/audit-scope.sh`). Launched
with `-WestronErrorsContainer dialog`, the entry asks the same question in the rejected `.confirmationDialog` from the
command, for the measurement of rule 3; that code is the catalog page's, not the pattern's.

A product asks from its own command, here a menu item, as the pilot's lists screen does: `.contextMenu {
Button("Delete", role: .destructive) { confirmation = Confirmation(title: "Delete “\(list.title)”?", message: words,
action: "Delete") { delete(list) } } }`, and once on the screen, `.confirmation($confirmation)`. It lays the line under
its content in the screen's own stack, `VStack(spacing: 0) { ScrollView { … }; if let problem { StatusLine(sentence:
problem).padding(.horizontal, .space.page.narrow) } }`, and in the content's place where it has nothing else to show,
`StatusLine(sentence: problem, action: StatusAction(title: "Try again") { await reload() })`, where `reload` clears the
problem when the read succeeds. `Confirmation`'s title, message and action are `String`s, which are never looked up,
so the product passes its own localized words (`String(localized:)`), as it does for `StatusLine`'s sentence;
`Button("Cancel")` and `StatusAction`'s title are keys.

```swift
import SwiftUI
import WestronUI

/// The question a product asks before something that cannot be undone, in its own words (design-language/01).
struct Confirmation {
    let title: String  // asks, and names the thing: "Delete “Groceries”?"
    let message: String  // what goes and what stays: "One list inside it goes with it. No task is deleted."
    let action: String  // the verb of what it does, the command's own word: "Delete"
    let confirm: () -> Void  // does it; Cancel, and every other way out of the alert, does nothing
}

extension View {
    /// The system's alert, on every platform, while `confirmation` holds a question: its title and message, the
    /// destructive action, then Cancel. Either button, or Esc on the Mac, takes the question away; nothing outside it.
    func confirmation(_ confirmation: Binding<Confirmation?>) -> some View {
        alert(
            confirmation.wrappedValue?.title ?? "",
            isPresented: Binding(
                get: { confirmation.wrappedValue != nil },
                set: { isUp in if !isUp { confirmation.wrappedValue = nil } }),
            presenting: confirmation.wrappedValue
        ) { asked in
            Button(asked.action, role: .destructive, action: asked.confirm)
            Button("Cancel", role: .cancel) {}  // the system sets it apart, and presses it for Esc on the Mac
        } message: { asked in
            Text(asked.message)
        }
    }
}

/// The one action that can mend a failure, where there is one: the same request again.
struct StatusAction {
    let title: LocalizedStringKey  // a verb: "Try again"
    // Asks again, and returns only once the request has ended and the product has updated or removed the line.
    let run: () async -> Void
}

/// A failure told where it happened: its glyph, the product's sentence and, where one makes sense, the action that
/// mends it; beside the sentence, and under it at the accessibility text sizes.
struct StatusLine: View {
    // What failed and what it left, in the product's words: "The change could not be saved, so nothing was written."
    // A String, not a key: the product makes it at run time, in the person's language.
    let sentence: String
    var action: StatusAction? = nil
    @State private var mending: String?  // while the action runs, the sentence it set out to mend
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        // One layout or the other around the same views, so that they keep their identity as the text size changes.
        let layout =
            textSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: .space.withinGroup))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: .space.withinGroup))
        layout {
            HStack(alignment: .firstTextBaseline, spacing: .space100) {
                Icon(.xmarkCircleFill).foregroundStyle(.status.danger.icon)
                Text(sentence)
                    .foregroundStyle(.status.danger.text)
                    .fixedSize(horizontal: false, vertical: true)  // every word, though the room above gives way
            }
            .textRole(.body.regular)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let action {
                Button(action.title) {
                    guard mending == nil else { return }
                    mending = sentence
                    Task {
                        await action.run()
                        mending = nil
                    }
                }
                .buttonStyle(.secondary, size: .m)
                .loading(mending != nil)
            }
        }
        .padding(.space.card)
        .background(.status.danger.background, in: RoundedRectangle(cornerRadius: .radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: .radius.card, style: .continuous)
                .strokeBorder(.status.danger.border, lineWidth: .stroke.thin)
        }
        .onAppear(perform: announce)
        .onChange(of: sentence) { announce() }  // once, whether or not an action runs
        // An action that ended with the line still standing and the same sentence failed again: say so; a new
        // sentence has said so above.
        .onChange(of: mending) { asked, now in if now == nil && asked == sentence { announce() } }
    }

    private func announce() {
        AccessibilityNotification.Announcement(sentence).post()
    }
}
```

## Not covered

A confirmation with more than one way forward ("Delete the list only" or "with its tasks"), or a choice among acts,
the system's `.confirmationDialog`, the HIG's action sheet; asking before a sheet with typed text is swiped away; an
undo after an act, a toast or a snackbar; warnings, successes and news, the other statuses, in a line of their own;
the detail of a failure, a code or a log line, on request (design-language/01, its question 2); a failure of the whole
app, at launch, before any screen (the HIG: "Avoid showing an alert when your app starts"); watchOS (#34); the web,
with phase 6.

## Gaps

Each is an issue against westron, opened on 2026-11-28; none is designed here.

- **G1** (#187): westron has no status line of its own. The pilot asks for one: its lists screen draws its sentence
  "whose look no component's model holds yet" (todo-app, `ListsScreen.swift`), and each screen of it draws the
  sentence its own way, a material strip under the window and a strip on the screen's paper. Meanwhile a product
  composes the line as this pattern does, from Icon, Text, Button and the danger tokens, and posts its announcement
  itself, so each product repeats the layout at the accessibility sizes and the announcement, and may forget either.
  Issue: "A status line: a failure's sentence with its glyph and an action, announced".
- **G2** (#188): a decorative `Icon` beside its words outside a scroll view is an unnamed image element on iOS, against
  Icon's contract, which hides a decorative glyph: the line under the content shows one, the same line inside the
  scroll view none (measured on the iOS 26.3 simulator, the iPhone 17 on 2026-11-28 and the iPad Pro 11-inch (M5) on
  2026-11-29; `ErrorsTests` pins it). The audit reports nothing on it, and whether VoiceOver stops on it has not been
  listened to. It looks like the first pattern's G5 (#174), a decorative tile in a row. Meanwhile a product does
  nothing more: the glyph is hidden as the contract says, and the sentence carries the failure. Issue: "Icon: a
  decorative glyph outside a scroll view is an unnamed image element on iOS".
