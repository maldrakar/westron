# 0002. An icon never says a selection of its own

Date: 2026-11-30 (#183). Status: the rule, that Icon removes the trait and a selection is said by the state of the row,
decided by the owner on 2026-11-29 ("The owner's answer", below); what this record adds beyond his answer, marked
where it stands, decided by the coordinating agent under the owner's delegation of 2026-11-28, for the owner to
confirm. It amends the approved contract, `icon.spec.yaml`: its accessibility and its `platforms.apple`. It answers what
ListRow's decisions/0002 reported and left open ("Consequences").

## Context

On Apple the system gives the SF Symbols of the check family the selected trait when they are not hidden, and an
element that combines one with its words, a ListRow's, takes it. ListRow's decisions/0002 measured it on 2026-11-26, on
the iPhone 17 simulator with iOS 26.3 and on macOS 26.7.1: a pressable row with `Icon(.check, label: "Current")`,
`Icon(.check, label: "Chosen")` or `Icon(.checkCircle, label: "Done")` at its end was a button announced as selected on
both, with no state written on it (its rows Alpha, Sierra, Uniform); with `Icon(.flag, label: "Flagged")` it was not
(Tango); `Image(Westron.Icon.check)`, the adapter, made it selected too (Lima). Since #178 a current value is said by
the state `chosen` and its check is decorative, hidden, and gives nothing; but a product that puts a labeled check in a
row for another meaning, "done" or "verified", gets a row announced as selected without asking for it.

The question of #183: does Icon remove the trait, so that a selection is said by `.selected(_:)` and `.chosen(_:)`
alone, or does the contract record the system's behaviour and leave it to the product?

## Measured

On 2026-11-30, Xcode 27.1, on the iPhone 17 simulator with iOS 26.3, in XCUITest's hierarchy (`isSelected`). The
catalog's `icon` entry, launched with `-WestronIconEveryGlyph`, drew every glyph of the registry, 36, labeled
(`Icon(glyph, label: "<name>, labeled")`): alone, at a pressable ListRow's start, at its end. `IconAccessibilityTests`
read it and printed a line per glyph, `MEASURE selected trait`.

| Glyph (SF Symbol) | alone | the image at a row's start | that row | the row with it at its end |
|---|---|---|---|---|
| check (`checkmark`) | selected | selected | not | selected |
| checkCircle (`checkmark.circle`) | selected | selected | not | selected |
| checkCircleFill (`checkmark.circle.fill`) | selected | selected | not | selected |
| the other 33 | not | not | not | not |

With a labeled check: a static row at rest with it at its end was selected (a static row was measured with `check`
only); rows chosen or selected were selected, with it at their end or their start; the check at a chosen row's start
was an image of its own, selected.

With `.accessibilityRemoveTraits(.isSelected)` after the label in `Icon(_:label:)`, the same run gave no selected
element for any glyph in any place, and the chosen and selected rows stayed selected. Removal on the Icon is enough for
the combined row: the row's representation draws the slots' views again, Icon's modifier among them, and the row's own
`isSelected` is added after the combination. A trait the product adds to the Icon itself
(`Icon(.check, label:).accessibilityAddTraits(.isSelected)`) stays, measured by the auditor of #209 and held by the
test.

The adapters that keep the system's `Image` keep the trait (measured by the auditor of #209, the same simulator):
`Image(.check)` alone, with or without `.accessibilityLabel(_:)`, is selected, and so is a pressable ListRow at rest
with it at its end; a system menu item built from `Label("Mark done", icon: .check)` or `.checkCircle` is a button
announced as selected, not with `.flag`. Not selected: a ListRow with `Label("Done", icon: .check)` or
`Text("\(Image(.check)) 3")` at its end, and a Button whose label is `Label("Save", icon: .check)`. It was a one-off
probe whose source is not kept (#210). The adapters are not measured on macOS, except that ListRow's decisions/0002
measured a row with `Image(.check)` at its end as selected there (its row Lima, macOS 26.7.1).

To repeat the measurement before the fix, remove the modifier from `Icon.swift` and run
`tools/apple/check.sh behavior ios IconAccessibilityTests`, then read the `MEASURE selected trait` lines of its log.

On macOS, the CI runner (macOS 27.0.1, Xcode 27.1), on 2026-11-30, run 46332320342 of the workflow
`accessibility-audit.yml` on this branch's first commit, c5c612b: `IconAccessibilityTests` passed with the removal.
Every glyph was not selected alone, at a pressable row's start and at its end; the icon at a row's start was an image
of its own, as on iOS, and the samples below the window were listed; a static row at rest with a labeled check at its
end was not selected; a chosen row stayed selected with the check at its start or its end, a selected one with it at
its end. The measurement before the removal was not repeated on macOS; ListRow's decisions/0002 measured the trait
there on macOS 26.7.1 (its rows Alpha, Sierra, Uniform, Lima). The samples added after that commit (a static row per
glyph, a selected row with the check at its start, a static selected row, a decorative check at the end of a row at
rest, the trait a product writes) were not yet run on macOS.

Not measured: iOS 17 and 18, watchOS, and what VoiceOver speaks.

## Decision

An Icon never carries the selected trait of its own, whatever its glyph and its label: a selection is said by the
state of the component that holds it, a ListRow's `selected` or `chosen`. On Apple, `Icon(_:label:)` removes the trait
the system gives the check family's symbols. A decorative Icon is hidden and carries nothing.

Decided by the coordinating agent under the owner's delegation of 2026-11-28, for the owner to confirm: a product that
wants a labeled icon itself announced as selected writes the trait on it, and it stays.

Decided by the coordinating agent under the owner's delegation of 2026-11-28, for the owner to confirm, after the audit
of #209 found it once the owner had answered: the adapters `Image(_: Westron.Icon)` and `Label(_:icon:)` are not the
Icon component and keep the system's `Image` as it is, the trait included. The contract records that as an exception,
and #210 asks what to do with it, since a `Label<Text, Image>` cannot take a modifier on its icon and keep its type,
and an icon other than an `Image` leaves a menu item unreachable (decisions/0001, "The Apple view").

## Considered and rejected

- **The contract records the behaviour and the product works around it.** It would hang an announced state on the SF
  Symbol behind a registry name, which no contract states, and change when the registry or the system changes the
  glyph; and every product with a "done" check in a row would have to know it.
- **Removal in ListRow** (dropping the trait from its slots). It would cover rows alone, and leave a labeled check
  selected beside them; the trait is the glyph's, so the glyph is where it is removed. Rejected by the coordinating
  agent under the owner's delegation of 2026-11-28, for the owner to confirm.

## Consequences

- A labeled check that means done or verified is read by its label and leaves the row it stands in as it is.
- `.selected(_:)` and `.chosen(_:)` are the only way a westron row is announced as selected, unless an adapter's check
  stands in it (#210).
- The adapters' exception stays until #210 decides it.

## The owner's answer

On 2026-11-29 the owner answered #183: measure which icons of the registry carry the trait, and Icon removes it;
selection is said by `.selected(_:)` and ListRow's `chosen` alone.

## Note of 2026-12-01: the later samples, run on macOS

The samples the section "Measured" says were not yet run on macOS ran there in run 46342895575 of the workflow
`accessibility-audit.yml` (2026-11-30, the CI runner, macOS 27.0.1, Xcode 27.1, on this decision's branch at
b44c174), where `IconAccessibilityTests` passed on macOS, its menu test skipped as iOS's alone. The lines of its log
(the artifact `behavior-macos`): every glyph at a static row's end not selected ("the static row with it at its end
false"); "row selected, the check at its start: true" and "the check at a selected row's start: false"; "row static
selected, the check at its end: true"; "row at rest, a decorative check at its end: false"; "the check the product
marks selected: true". The macOS job of that run failed in `ListRowBehaviorTests` alone, a press of #163. The body
above is unchanged.
