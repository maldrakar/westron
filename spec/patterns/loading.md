---
id: loading
title: Loading
status: approved
summary: >-
  How a screen shows that something is in progress, and when it shows nothing; the button that started work loads with
  .loading(_:) from the press, a first read shows the system's ProgressView in the content's place only after a second,
  and a refresh keeps what is shown where it stands.
# Planned consumers, for rule 5 alone: the pilot's sync, designed and not built (todo-app,
# docs/specs/core-storage-and-search.md); no screen of the pilot waits today.
consumers: [todo-app/lists-screen, todo-app/list-screen]
components: [button]
tokens: []
icons: []
gaps: [G1, G2, G3, G4, G5]
---

# Loading

Approved by the coordinating agent on 2026-11-29 under the owner's delegation of 2026-11-27 (decisions/0018). The
fifth pattern of #35 (decisions/0018, point 6: "`loading`: Button's `.loading(_:)` and the system's `ProgressView`").

Written on the owner's word of 2026-11-29: todo-app is the pilot, not a reference. Each rule stands on westron's design
language, Apple's guidance, WCAG, Button's contract or a measurement on the catalog's entry `loading`; where neither
guidance nor a measurement decides, the rule says that its answer is an open choice. The guidance quoted here was read
on 2026-11-29: the HIG's [Loading](https://developer.apple.com/design/human-interface-guidelines/loading) and
[Progress indicators](https://developer.apple.com/design/human-interface-guidelines/progress-indicators), through the
data those pages render (`/tutorials/data/design/human-interface-guidelines/loading.json` and
`progress-indicators.json` on the same site); SwiftUI's documentation of
[`ProgressView`](https://developer.apple.com/documentation/swiftui/progressview), through
`/tutorials/data/documentation/swiftui/progressview.json`; WCAG 2.2's Understanding documents for
[2.2.2 Pause, Stop, Hide](https://www.w3.org/WAI/WCAG22/Understanding/pause-stop-hide.html) and
[4.1.3 Status Messages](https://www.w3.org/WAI/WCAG22/Understanding/status-messages.html); and Jakob Nielsen's
[Response Times: The 3 Important Limits](https://www.nngroup.com/articles/response-times-3-important-limits/), which
gives the limits measured by Miller (1968) and Card et al. (1991).

The pilot has no loading state today, and so nothing in this pattern differs from what it does: its store is local and
synchronous, and every read and write has ended when the view's `send` returns (todo-app,
`docs/specs/feature-module-architecture.md`: "`send` is synchronous and runs on the store's thread: when it returns,
`model` is already the new one"). It needs no indicator, no loading button and no delay. The pilot's consumers of this
pattern are planned, not built: its sync is designed and not built (`docs/specs/core-storage-and-search.md`: "The
sync transport itself (own server, CloudKit, WatchConnectivity), journal compaction and tombstone purging. Designed
for, not built."; "Every change is recorded as an operation that a future sync transport ships to other devices and
merges without asking the user"). Once it is built, it will change the lists screen and a list's screen from outside,
which is rule 5's case; those two screens are the front matter's consumers by that design document, for rule 5 alone.
No screen of the pilot shows a wait today, the pattern's other rules have no consumer in the pilot, and their example
is a technical product's.

## When to use

Something a screen shows, or something a person asked for, is not there yet, and the product is getting it. There are
three waits, and each takes one answer:

- **An action in flight**: a person pressed a button that starts work the product does not finish at once, a deploy,
  an export, a save that waits (the pattern `form`, rule 9). The button that started it loads (rule 2).
- **A first read**: a screen opened, or a pane changed what it shows, and its content is being read for the first
  time, so there is nothing yet to show. The content's place shows the system's indicator, after a second (rule 3).
- **A refresh over what is shown**: the screen has content and the product reads it again, because the person asked
  (a Refresh button, the system's pull to refresh) or on its own (a sync, a timer). What is shown stays (rules 4
  and 5).

Not for:

- **What the wait comes to.** Content takes the indicator's place; a read that answered nothing is the pattern
  `empty-state`; a read or an action that failed is the pattern `errors`, its status line in the content's place or
  under it (rule 6).
- **A wait whose length the product knows**, an upload of so many bytes, which the HIG gives a determinate indicator
  ("When possible, use a determinate progress indicator"), and a wait of more than about ten seconds ("Not covered").
- **A launch**, before any screen: the system's launch screen.

## Parts

| Part | Built from | Why |
|---|---|---|
| The action's button | The `Button` that started the work, its variant and size as the screen gives them, with `.loading(_:)` from the press until the work has ended (`WorkButton`, `perform(_:showing:)`) | Button's contract: loading "puts a progress indicator in the icon's place", "the label stays, presses are not accepted, and the button does not dim", and it is announced as busy. The indicator is where the person looked when they pressed (the HIG: "Display a progress indicator in a consistent location"; on the Mac, a spinner "next to a specific control, such as a button") |
| The first read's indicator | The system's `ProgressView()`, indeterminate, with no label, tint or style, centred in the content's place, shown after a second (`FirstRead`) | The system's (decisions/0003, 0014; design-language/09: "the system control as it is"). Indeterminate, since a read does not know its length (the HIG: "Indeterminate, for unquantifiable tasks, such as loading or synchronizing complex data"). No label: the HIG asks to "avoid vague terms like loading" and, on the Mac, to "avoid labeling a spinning progress indicator"; the screen's own title names what is read |
| What is shown during a refresh | The content as it was, where it was | The HIG: "Show something as soon as possible", and "Let people do other things in your app or game while they wait" |
| A person's refresh | A `Button` "Refresh" with `.loading(_:)`, and on iOS the system's `.refreshable` on the screen's scroll view, both running the same refresh and loading the same button | The HIG's refresh control is "hidden by default, becoming visible when people drag down the view"; the button is the way on the Mac, which has no pull, and the one a person can see. The system draws the pull's own indicator, westron nothing |
| What the wait comes to | The content; the pattern `empty-state`; the pattern `errors` | Each is its own pattern, and none is repeated here (rule 6) |

## Rules

1. **A wait a person would not notice shows nothing.** The HIG: "The best content-loading experience finishes before
   people become aware of it." Nielsen gives the limit: "1.0 second is about the limit for the user's flow of thought
   to stay uninterrupted", and "Normally, no special feedback is necessary during delays of more than 0.1 but less
   than 1.0 second"; past it, "For delays of more than 1 second, indicate to the user that the computer is working on
   the problem, for example by changing the shape of the cursor". The HIG gives progress indicators to "situations
   where loading takes more than a moment or two". So nothing of a wait is drawn in the content's place before it has
   run for a second (rule 3), and a refresh the product starts on its own draws nothing in the content (rule 5). The
   one sign a wait shows at once is the button's loading, since the press needs its answer (rule 2).
2. **The button that started work loads, from the press until the work has ended.** `.loading(isRunning)` on that
   button, set as the press starts the work and cleared when it has ended, whatever it ended in. It loads at once,
   with no delay: loading is the state in which the button takes no second press (Button's contract, "presses are not
   accepted"), and a second deploy started in the first second would be the one thing the person did not ask for. It
   stays enabled and keeps its label: a disabled button is announced as unavailable and drawn at `opacity.disabled`
   (Button's contract), and would say the action cannot be taken rather than that it is being taken. The rest of the
   screen stays as it was and takes presses: no overlay, no indicator of its own over the screen, no other control
   disabled for the wait (the HIG: "Let people do other things … while they wait"); a second action starts its own
   wait (measured: Refresh runs while Deploy loads). A button with an icon keeps its width, the indicator in the
   icon's place; one with only words widens by the indicator and the gap (Button's contract, P13), so it stands where
   its growth moves nothing a person reads: at the end of its line, as the catalog's samples put it (measured, G4).
   In a form, Cancel stays enabled while the primary action loads (the pattern `form`, rule 9): the HIG, "If people
   can interrupt a process without causing negative side effects, include a Cancel button", so Cancel stops the save
   where the product can stop it with nothing written, and closes the form; a save that cannot be stopped once begun
   ends unseen, and if it fails it is the pattern `errors`' rule 9, an alert where no screen is left. Not in this
   pattern's example, and not measured.
3. **A first read shows the system's indicator in the content's place, after a second.** The screen keeps its title, its
   bars and its controls; where the content will stand, nothing for the first second, then `ProgressView()`, centred in
   that place, until the read ends. The indicator takes its room from the start, drawn clear and hidden from assistive
   technology, so that nothing on the screen moves when it shows: this holds by construction, since `.opacity` and
   `.accessibilityHidden` change no layout, and it is measured on iOS (the next section's heading stands where it stood
   before the delay, "Accessibility"). One second is rule 1's limit; it is this
   pattern's number, which no token holds (G3), and the choice of it is open. It weighs two pieces of guidance: the HIG
   asks to "show something as soon as possible", since people who wait with nothing on screen "can interpret the lack of
   content as a problem with your app or game", which is why the title and the bars stand from the start; and a sign
   that comes and goes within a second only flickers, the "flashing changes on the screen so rapidly that the user
   cannot keep pace" Nielsen counts against a percent-done indicator for operations of two to ten seconds. The indicator
   is the system's, as it is: no label, no tint, no style of westron's (Parts). Its color is the system's, which no
   westron token names (G1), and it has no name of its own for assistive technology (G5). The pattern sets no shortest
   time for the indicator to stay once it shows; whether a read that ends just after the second should keep it up a
   little longer is an open choice.
4. **A refresh keeps what is shown, where it stands.** The content stays readable and usable while it is read again, and
   nothing is drawn over it or in its place: no indicator, no dimming, no placeholder (measured: the builds keep their
   place, and no indicator shows). A refresh the person asked for shows its wait on the control they used: the Refresh
   button loads (rule 2), and the system's pull to refresh draws its own control while the refresh runs, on iOS, as
   `.refreshable` gives it. Both run the same refresh and load the same button, so a pull loads the button too (measured
   once, "Accessibility"), and a refresh runs once at a time. At its end the new content takes its place in the list as
   it comes: the new build at the top.
5. **A refresh the product starts on its own leaves the content alone.** A sync, a timer, a change that arrives from
   another device: it never takes the content's place, never covers or blocks it, and never loads a button the person
   did not press; in the content itself it shows nothing, and the content changes in place when the answer comes. The
   HIG asks for such refreshes: "Perform automatic content updates. Although people appreciate being able to do an
   immediate content refresh, they also expect automatic refreshes to occur periodically. Don’t make people
   responsible for initiating every update. Keep data fresh by updating it regularly" (Progress indicators, "Refresh
   content controls"). A refresh keeps what is shown (rule 4), and one the person did not ask for has less reason
   still to take it from them; a button that loads says that the person's own action is being taken (rule 2), and
   takes no press meanwhile (Button's contract, "presses are not accepted"), which is false of work they did not
   start. Whether a product also shows the system's small indicator in a place it has for status, outside the
   content, is an open choice of this pattern until a product has such a refresh. The HIG's Mac note leans towards
   one: "Prefer an activity indicator (spinner) to communicate the status of a background operation or when space is
   constrained. Spinners are small and unobtrusive, so they’re useful for asynchronous background tasks, like
   retrieving messages from a server. Spinners are also good for communicating progress within a small area, such as
   within a text field or next to a specific control, such as a button." But no westron screen has a place for status
   yet, the pilot's sync is not built, and none of it is measured: not such an indicator, not a refresh the product
   starts on its own (the catalog's entry has none), and not what VoiceOver says when the content changes under it. A
   refresh that failed is the pattern `errors`' line under the content (its rule 5). The pilot's sync, once built, is
   this rule's consumer (the front matter).
6. **Every wait ends in what it came to, in the indicator's place.** The content takes the indicator's place, with no
   transition of westron's. A read that answered nothing is an empty state, and never before the read has ended (the
   pattern `empty-state`, "Not for": "“Nothing here yet” before the read ends would be a false sentence"). A read that
   failed is the failure's status line in the content's place, with its retry, and no empty state (the pattern
   `errors`, rules 5 and 6); its retry loads its own button and does not bring the first read's indicator back
   (measured while the retry runs, past the delay), since the line, and what it says, stays until the retry has
   ended. An action's end shows its result where the result belongs, the service now running the version deployed,
   and the button stops loading.
7. **A wait's end is announced where a person would not see it.** WCAG's status messages include information "on the
   success or results of an action" and "on the waiting state of an application", to be presented by assistive
   technology "without receiving focus" (4.1.3, written for markup). The button's own state is its value, "Loading",
   while it runs (Button's contract), which a person reads on the button; its result, the deploy done, lands elsewhere
   on the screen, so the product posts it as one announcement in its own words, "Deployed 9b3d07.", "1 new build."
   (`perform(_:showing:)`, `AccessibilityNotification.Announcement`). A work whose end tells itself returns nil: a
   failure's status line announces itself (the pattern `errors`, rule 7). A first read announces neither its wait nor
   its end, and that is an open choice of this pattern. What speaks for it: the content that arrives is itself what a
   person reads, not a status message, as WCAG's own example has it ("the list of results obtained from a search are
   not considered a status update", 4.1.3's Understanding document), and the indicator is an element where the
   reading goes, not a message. What speaks against it: the same document says that when a sign of waiting is
   removed, "non-sighted users would be unaware of this change, unless the end of the waiting state results in a
   change of context", and a pane that changed what it shows, or the catalog's "Reopen", is no change of context. What
   VoiceOver says when the indicator it stands on gives way to the content has not been listened to (G5).
8. **The indicator moves only while a person waits.** It is the one thing of a wait that moves on its own, and it is
   the system's: westron's motion covers "what westron draws", and leaves the system its own (design-language/05).
   WCAG 2.2.2 asks for a way to pause, stop or hide moving information that "(1) starts automatically, (2) lasts more
   than five seconds, and (3) is presented in parallel with other content". A first read's indicator is in parallel
   with other content, since the screen's title and controls stay usable (rule 3), so the criterion's note 4 on a
   preload phase, whose condition is that "interaction cannot occur during that phase for all users", is not its case.
   What does apply: it does not start automatically in the criterion's sense, which "broadly refers to
   animations/updates that are not the direct result of a user's intentional activation, for example, selecting a
   link or button", since it follows the person's opening the screen or choosing what a pane shows; and it stops
   itself when the wait ends, which is the point of it. It shows only after a second (rule 1) and goes when the read
   ends (rule 6), so it lasts more than five seconds only when the read does, and it keeps moving while it lasts, as
   the HIG asks ("Keep progress indicators moving so people know something is continuing to happen"). A first read
   that starts with no action of the person's and runs past five seconds would need a way to stop or hide it, which
   this pattern does not give: it goes with the long wait ("Not covered"). Rules 1 and 5 keep the indicator from every
   other wait. westron adds no motion of its own to a wait: the indicator shows, and the content comes, without a
   transition, so Reduce Motion has nothing of westron's to reduce. What the system's indicator does under Reduce
   Motion is not measured: the catalog has no switch for the setting, and a test changes no setting of the system.
9. **Every text size.** The indicator does not grow with Dynamic Type, and the place keeps it centred; the action's
   button grows as Button's contract says, and the catalog's lines put it under its words at the accessibility text
   sizes, in one `AnyLayout`, as the pattern `errors` puts its retry.

## Accessibility

Measured on the catalog's entry `loading` by its UI test `LoadingTests` and the accessibility audit on 2026-11-29: the
iOS 26.3 simulator, iPhone 17 and iPad Pro 11-inch (M5), and macOS 27.2.1 at two pixels per point; and `LoadingTests`
on the CI runner's macOS 27.0.1, a virtual machine at one pixel per point (the nightly workflow's runs 46211013754 and
46214528781).

The first read's indicator is one element where the content will stand, read after the section's heading and before
the next section, on both platforms (`LoadingTests` asserts the order in the hierarchy). On iOS it is an activity
indicator with no label, the value "1" and the trait "updates frequently", 20 × 20 pt, holding a second activity
indicator of the same frame; on macOS one activity indicator with no label and the value "0", 32 × 32 pt. So the
system's indicator has no name of its own in the hierarchy on either platform (G5); the audit reports nothing on it,
and what VoiceOver says when it reaches it, or when it goes, has not been listened to. Before the delay the place holds
no element: in one snapshot of the window 0.32–0.36 s after the press on iOS (0.58 s on the Mac; the first look the
test can take, almost all of it the synthesized press), the old content is gone and the section's heading is followed
by the next section's; the indicator is first seen 1.16–1.29 s after the press on iOS and 1.69 s on the Mac, polling
every tenth of a second. The clock starts before the press, so a look it times within the second was taken before the
delay ended; a first look that comes later, as it may on a slower runner, is logged as not measured and not asserted
on. Nothing moves when the indicator shows: the next section's heading, "Builds", has the same frame before the delay
and with the indicator, (20, 265, 47.7 × 22) on the iPhone. Once the read has ended no indicator is left, whether it
came to the content, the empty state (one element named by its title, "No deployments yet") or the failure's line with
its "Try again"; that retry brings no indicator back: 1.53 s after its press returned, past the delay, with the line
standing and "Try again" loading, the window holds no indicator, and then the content takes the line's place. On this
Mac the next section's frame and the look during the retry were not measured (its screen was locked when the test ran
again); the CI runner's Mac measured both: "Builds" keeps its frame, 37 × 17 pt, before the delay and with the
indicator, and 1.66 s after the retry's press returned the window holds no indicator, the line standing and "Try
again" loading. There the first look came 0.66 s after the press and the indicator was first seen after 1.73 s.

The action's button stays one button named by its words, "Deploy", enabled, with the value "Loading" from the press
(seen 0.33 s after it on iOS, 0.58 s on the Mac, the first look) until the work has ended, and the value empty at rest
and after; a second press while it loads deploys nothing more, looked at once the test has ended the deploy and then
Refresh, pressed after it: the page's "End the deploy" ends every deploy that waits, so a second deploy would have
ended with the first and shown its version (with the refusals removed, the button's and `perform(_:showing:)`'s, the
test fails there: "a second press while loading deployed again"). Its loading indicator is no element: the window holds
one indicator, the first read's, while Deploy, Refresh and the read all wait. Deploy, with only its words, widens
while it loads, its trailing edge where it was: from 90 to 108.3 pt on the iPhone, 90 to 108.5 on the iPad, 78 to
93 on the Mac and on the runner; Refresh from 95.7 to 114 and 82.5 to 97.5, 83 to 98 on the runner (G4). Refresh runs
while Deploy loads. A refresh keeps the builds where they stood, frame for frame, 1.2 s into it, and shows no
indicator; at its end "#42 · main" stands above them. On iOS the system's pull to refresh runs the same refresh, the
builds stay, and the refresh ends with no indicator left; the system's refresh control is no element of the hierarchy.
That the pull loads the Refresh button too was measured once, with a refresh that never ends: the button said
"Loading" beside the system's control. XCUITest returns from the pull only once the app is idle, after the refresh has
ended (5.4 s for a refresh of two seconds, 63 s for one that never ends), so the test does not repeat that measure.

The iOS audit of the entry passes its five tests (the default settings, the dark and both high-contrast themes, the
accessibility text sizes) with no suppression; the page appears still, so the audit waits for nothing. Its waits are
audited by `LoadingTests` instead, with every wait running at once (the read's indicator, Deploy and Refresh loading),
which the audit of the page as it appears never sees: on the iPhone and the iPad it reports nothing. The macOS audit
of the entry reports the three findings it reports on every entry of this Mac, none on the entry's elements: "Contrast
failed" on the window's title, "Westron Catalog", and "Element has no description" on the window's group and on the
menu bar; they are the catalog window's and the system's, and are not suppressed (the pattern `form`,
"Accessibility"). `LoadingTests`' audit of the waits on the Mac reports the two of them on the window's group and the
menu bar, and nothing inside the entry; it leaves out what stands outside the entry. On the CI runner's macOS 27.0.1 it
reports nothing on the indicator or the loading buttons either, but "Contrast failed" on the action sample's text,
"Running 4f2c1e": text.primary on background.canvas, 14.35:1 by the tokens and 14.36:1 by the pixels of the audit's
own screenshot of it, while the same role and colors pass on "#41 · main" below it. It is the page's one body text at
a half-point frame (set on the baseline of the Deploy button beside it), on a screen of one pixel per point; why the
audit fails it is not known. The test measures that text's pixels on every run and leaves that one finding out while
they give at least 4.5:1, printing the measure; any other finding fails. The second run reported the same finding on
the same frame, and the test measured 14.36:1 and passed. Not measured: what VoiceOver says
of the announcements (a UI test hears nothing), of the indicator, and when the indicator gives way to the content; the
system's indicator under Reduce Motion (rule 8); a form's Cancel during a save (rule 2); macOS's text sizes, which it
does not have.

## Apple

The catalog's entry `loading` runs this code (decisions/0018, stage 2):
`platforms/apple/Sources/WestronCatalog/Patterns/Loading/Loading.swift` is this block, character for character, and
`PatternExampleTests` fails when the two differ. The entry shows three samples of a technical product on the canvas,
at the page margin: the service "api-gateway" with its `WorkButton` "Deploy", primary, which loads for two seconds and
then runs the next version; the screen "Deployments", its content in a `FirstRead`; and "Builds" with its
`WorkButton` "Refresh", secondary, and on iOS the system's pull to refresh on the page's scroll view, both through one
`isRefreshing`. The page appears with every read done, so that its screenshots and the audit see it still; "Reopen
Deployments", the catalog's own control, shows that screen anew and starts its first read, which takes three seconds.
Launched with `-WestronLoadingEnds empty` or `failed`, that read ends in the pattern `empty-state`'s view or the
pattern `errors`' status line, the two patterns' own examples; `never` keeps every wait running, for a picture and an
audit of the waits. For the tests that read a work while it runs, the page's deploy, refresh, read and retry last until
a button of the page ends each (`-WestronLoadingWorkEndsOnRequest`), not their seconds: on GitHub's slow iOS runner
the deploy had ended by its own timer before the test read the service's line (run 46276917762, 2026-11-29), so
every look now reads a state that stays until the test moves on. That code is the catalog page's, not the pattern's.

A screen reads in its own `.task`, and puts the content's place in a `FirstRead`: `FirstRead(isReading: isReading) {
if let problem { StatusLine(sentence: problem, action: …) } else if items.isEmpty { EmptyState(…) } else { List(items)
{ … } } }`, with `isReading` true from the screen's first appearance until the read has ended. It starts work from a
`WorkButton(title: "Deploy", variant: .primary, isRunning: $isDeploying, work: deploy)`, where `deploy` returns the
sentence that says how it ended, or nil where a failure's line tells it; and a person's refresh from a
`WorkButton(title: "Refresh", variant: .secondary, isRunning: $isRefreshing, work: refresh)` with, on the scroll view,
`.refreshable { await perform(refresh, showing: $isRefreshing) }`. A refresh the product starts on its own calls
`refresh()` and nothing else. The words `work` returns are `String`s, the product's own localized sentences; a
`WorkButton`'s title is a key.

`isRunning` is the view's own `@State` here, which holds only while the work ends before its screen goes. A `@State`
starts anew when the screen comes back, so a deploy still running would leave a button that no longer loads and takes
a second press. Work that outlives its screen keeps its "running" in the product's model, which outlives the view, and
the view reads it from there: `isRunning` bound to the model's flag, and the model's own call refusing a second start,
as `perform(_:showing:)` does for the view.

```swift
import SwiftUI
import WestronUI

/// The content's place while a screen reads its content for the first time: nothing for the first second, then the
/// system's indicator where the content will stand; once the read has ended, what it came to: the content, an empty
/// state (the pattern `empty-state`) or the failure's status line (the pattern `errors`).
struct FirstRead<Content: View>: View {
    let isReading: Bool  // from the screen's first appearance until its read has ended
    @ViewBuilder let content: () -> Content  // what the read came to

    var body: some View {
        if isReading {
            ReadingIndicator()
        } else {
            content()
        }
    }
}

/// The system's indicator as it is, with no label, tint or style, centred in the room it is given. It takes that room
/// from the start, so that nothing moves when it shows, and shows only once the read has run for a second.
private struct ReadingIndicator: View {
    /// Under a second a person keeps their flow and needs no sign; a sign for a shorter wait only flickers.
    static let delay = Duration.seconds(1)  // westron-lint: allow no token holds this wait yet (G3, #194)
    @State private var isLong = false

    var body: some View {
        ProgressView()
            .opacity(isLong ? 1 : 0)
            .accessibilityHidden(!isLong)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .task {
                try? await Task.sleep(for: Self.delay)
                if !Task.isCancelled { isLong = true }
            }
    }
}

/// Runs work a person started and waits on, a deploy or a refresh, once at a time: `isRunning` holds true from the
/// start until the work has ended, for the `.loading(_:)` of the button that started it. The work returns how it
/// ended, in the product's words ("Deployed 9b3d07."), which is announced; or nil where the end tells itself, as a
/// failure's status line does (the pattern `errors`).
@MainActor
func perform(_ work: @MainActor () async -> String?, showing isRunning: Binding<Bool>) async {
    guard !isRunning.wrappedValue else { return }
    isRunning.wrappedValue = true
    let ending = await work()
    isRunning.wrappedValue = false
    if let ending { AccessibilityNotification.Announcement(ending).post() }
}

/// The button that starts work a person waits on. It loads from the press until the work has ended: it keeps its
/// label, takes no second press and says "Loading" (Button's contract), and the rest of the screen stays as it was.
struct WorkButton: View {
    let title: LocalizedStringKey  // a verb: "Deploy", "Refresh"
    let variant: ButtonVariant
    @Binding var isRunning: Bool  // the screen's own, so that a pull to refresh loads the same button
    let work: @MainActor () async -> String?

    var body: some View {
        Button(title) {
            Task { await perform(work, showing: $isRunning) }
        }
        .buttonStyle(variant, size: .m)
        .loading(isRunning)
    }
}
```

## Not covered

A determinate indicator, `ProgressView(value:total:)`, for a wait whose length the product knows, and switching an
indeterminate one to it (the HIG: "When possible, switch a progress bar from indeterminate to determinate"); a wait of
more than about ten seconds, which Nielsen gives "a percent-done indicator as well as a clearly signposted way for the
user to interrupt the operation", and its Cancel or Pause (the HIG: "When it’s feasible, let people halt processing");
placeholder content in the shape of what comes (G2); a wait inside one row or one field, such as a row that saves on
its own; the system's launch screen; a product's own loading animation, which the HIG keeps for games; watchOS (#34),
where the HIG asks to "avoid showing a loading indicator" as much as possible; the web, deferred (#306).

## Gaps

Each is an issue against westron, opened under the owner's delegation on 2026-11-29; none is designed here.

- **G1** (#192): westron names no color for the system's indicator outside a button. Button's contract colors its own
  (`progress.color`), and nothing holds the first read's indicator, drawn in the system's own gray, to a contrast pair
  on westron's canvas in its four themes. Meanwhile a product leaves it as the system draws it, and the audit is its
  check; it reports nothing on the indicator on iOS 26.3, macOS 27.2.1 and the CI runner's macOS 27.0.1
  ("Accessibility"), which is no measure of its colors. Issue: "A color for the system's progress indicator on
  westron's grounds, or the rule that it stays the system's".
- **G2** (#193): westron has no placeholder look, the shape of the content drawn before it comes, which the HIG suggests
  ("consider showing placeholder text, graphics, or animations as content loads"). SwiftUI's
  `.redacted(reason: .placeholder)` draws one from the content's own views, in their colors, which no token or contrast
  pair holds; it is not measured. Meanwhile a first read shows the indicator. Issue: "A placeholder for content being
  read: whether westron draws one, and in which tokens".
- **G3** (#194): no token holds the second before a sign of waiting; the pattern writes it as a number
  (`ReadingIndicator`), so each product repeats it, and may pick another. It is a sibling of design-language/05's open
  question 2, a token for a reading pause. Issue: "A token for the wait before a sign of waiting".
- **G4** (#195): the icon registry has no glyph for a refresh, so a Refresh button has only its word, and widens by its
  indicator while it loads (Button's contract, P13); with an icon it would keep its width. Measured in the entry
  (`LoadingTests`). Meanwhile the button stands at the end of its line, where its growth moves nothing a person reads
  (rule 2). Issue: "Icons: a glyph for refresh".
- **G5** (#196): the system's indicator has no name in the accessibility hierarchy: on iOS an activity indicator with no
  label and the value "1", holding another of the same frame, on macOS one with no label and the value "0"
  (measured, "Accessibility"). The audit reports nothing on it, and what VoiceOver says of it has not been listened to.
  Meanwhile a product leaves it as the system makes it, and the screen's title names what is read. Issue: "Listen to
  the system's progress indicator with VoiceOver, and decide whether a product names it".
