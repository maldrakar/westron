# 0003. A section that is a choice, and the name of a row whose title draws no words

Date: 2026-11-30 (#171). Status: decided by the coordinating agent under the owner's delegation of 2026-11-28, for the
owner to confirm. It changes no API and no code of ListRow's or Rule's: it records in the contract's text
(`accessibility` and `platforms.apple`) what the platform already gives, and narrows the gap G3 of the pattern
`spec/patterns/choice-list-sheet.md`, which asked for this issue.

## Context

In the pattern's sheet a section that can itself be chosen is a pressable `ListRow` whose title is the section's
labelled `Rule(name)`, and a section that is only a heading is a static one. The issue named two open points:

1. **Unmeasured:** what assistive technology meets for the pressable section. A labelled Rule carries the heading
   trait (Rule's contract), and whether it joins the row's one element was not known; the issue's first text wanted
   "WORK, button" for it.
2. **Missing:** a name for a row whose title draws no words, an unnamed section's bare line, `ListRow { Rule() }`. No
   initializer of ListRow takes a label, and the pattern told the product to draw words instead ("Untitled area").

Both were measured before anything was decided, on the catalog. Since #205 (PR #211) the Rule's line is no element,
so the row titled by a Rule lists no child element under its button.

## Measured

XCUITest's hierarchy, read as `ChoiceListSheetTests` reads it: the element's type, label, value, selected and enabled,
its frame, and on iOS the UIKit traits from the element's snapshot, which macOS does not hold. A hierarchy holds what
the platform hands assistive technology, not what VoiceOver speaks: what VoiceOver says for these traits, in which
order, and how it speaks a label in capitals, was not listened to, and nothing here claims it. Xcode 27.1, on
2026-11-30, the iPhone 17 simulator with iOS 26.3 and, for the probe, also the iPhone 15 simulator with iOS 17.5. The
Mac's screen was locked, so no UI test ran on macOS: the kept tests carry the Mac's expectation as a branch of their
own, unproven until the CI runner runs them.

### A section that is a choice (kept: `ChoiceListSheetTests.testASectionIsOneElement`)

| Row | As written | Type | Label | Traits (iOS) | Frame (iOS 26.3) | Under it |
|---|---|---|---|---|---|---|
| WORK | `ListRow(level:guides:action:) { Rule("WORK") } trailing: { check }`, pressable | button | "WORK" | button, staticText, header | 338 × 44 pt | nothing |
| PERSONAL | `ListRow(level:guides:) { Rule("PERSONAL") }`, static | staticText | "PERSONAL" | staticText, header | | nothing |

One element each, with the label as the product writes it. The Rule's heading trait joins the pressable row's one
element: it is a button and a heading at once. The same was measured on iOS 17.5 by the audit of PR #211.

### A row whose title draws no words (a probe; kept: `ChoiceListSheetTests.testAnUnnamedSectionIsNamedByItsLabel`)

A throwaway section at the end of the `list-row` entry, in a `LazyVStack` as the pattern's sheet holds its rows, drew
the rows below, each with a text before it to find it by; a throwaway UI test, `UnnamedSectionProbeTests`, launched the
entry scrolled to its end and printed every element after the first. None of the probe is committed; the class was
added to `behavior_tests` in `tools/apple/check.sh` for the run only.

```sh
tools/apple/check.sh behavior ios UnnamedSectionProbeTests                                       # iOS 26.3; exit 0
WESTRON_SIM_DEVICE="iPhone 15 (westron iOS 17)" tools/apple/check.sh behavior ios UnnamedSectionProbeTests  # iOS 17.5; exit 0
```

Every row is `ListRow { Rule() }`, pressable (`action: {}`) or static, with what the row says added to it; the check is
`Icon(.check)`, decorative, in the trailing slot. Frames are the element's width × height in points, on iOS 26.3 (in a
column 370 pt wide whose rows pad their content 12 pt, `container.paddingHorizontal`) and on iOS 17.5 (361 pt).

| | Written | Type | Label | Traits | Width 26.3 | Width 17.5 |
|---|---|---|---|---|---|---|
| 1 | pressable, no label | button | "" | button | 346 | 361 |
| 2 | pressable, no label, the check, `.chosen(true)` | button | "" | button, selected | 346 | 361 |
| 3 | static, no label | other | "" | none | 346 | 361 |
| 4 | pressable, the check, `.chosen(true)`, `.accessibilityLabel(_:)` | button | the label | button, selected | 370 | 361 |
| 5 | pressable, `.accessibilityLabel(_:)` | button | the label | button | 370 | 361 |
| 6 | static, `.accessibilityLabel(_:)` | other | the label | none | 370 | 361 |
| 7 | pressable, `Icon(.flag, label: "Flagged")` at the start, `.accessibilityLabel(_:)` | image and button | the label, on both | image; button | 15; 315 | 15; 306 |
| 8 | pressable, title `Text("Drawn")`, `.accessibilityLabel(_:)` | button | the label, not "Drawn" | button, staticText | 370 | 361 |
| 9 | pressable, `.accessibilityLabel(_:)`, `.disabled(true)` | button | the label | button, notEnabled | 370 | 361 |
| 10 | pressable, title `Rule("AREA")`, `.accessibilityLabel(_:)` | button | the label, not "AREA" | button, header, staticText | 370 | 361 |
| 11 | pressable, `.accessibilityLabel(_:)`, `.accessibilityAddTraits(.isHeader)` | button | the label | button, header | 370 | 361 |
| 12 | static, `.accessibilityLabel(_:)`, `.accessibilityAddTraits(.isHeader)` | staticText | the label | header | 370 | 361 |
| 13 | as 4, `.accessibilityLabel(_:)` before `.chosen(true)` | button | the label | button, selected | 370 | 361 |

Every element is 44 pt high and has nothing under it. The traits are the same on both systems. What it says:

- **With no name** (1 to 3) the row is an element with nothing to say: the pressable one a button with an empty label,
  selected when chosen; the static one an element of type other with no label and no traits. The line is no element
  (#205), so there is no word anywhere in it.
- **SwiftUI's own `.accessibilityLabel(_:)` on the row names it** (4, 5, 6, 9, 13): one element with that name, which
  keeps the row's role and its states, a button, selected while chosen, not enabled while disabled, in either order of
  the modifiers; the static one stays one element of type other.
- **The label sets the element's frame to the row's**, its padding included: 370 pt, where with no label the element is
  the words' column, 346 pt, on iOS 26.3; on iOS 17.5 the element is the row's frame with a label or without. The row's
  frame is its hit area and its highlight's, so the element stands where the row is drawn.
- **The label names every element of the row** (7): a named Icon at the start took the row's label too, in place of its
  own. So it is for a row whose start holds no element of its own; this is the leak decisions/0002 measured for a trait
  written on the row, which turned that candidate down.
- **The label replaces the drawn words** (8, 10): a row with words takes its name from them, and a label would say
  something else than what is drawn.
- **The heading trait a labelled Rule gives** comes with `.accessibilityAddTraits(.isHeader)` (11, 12): the pressable
  row a button and a heading, as WORK is; the static one text with the heading trait, as PERSONAL is, its type
  staticText.

The kept test holds row 11 as the pattern writes it, an unnamed section that can be chosen, in the pattern's own sheet:
the example's sample (`ChoiceListSheetSample`) holds it, "Untitled area", and the test presses it to take it (row 4 with
the heading trait). On iOS 26.3 it is one button with that name, nothing under it, 362 × 44 pt, the row's frame (WORK's
element, the words' column, is 338), the traits button and header, and button, header and selected once taken. The
sample stands on the pattern's entry rather than on `list-row`, which draws no Rule of its own: a Rule there would make
one more entry that a change to Rule puts in a pull request's audit, past `tools/apple/audit-scope-test.sh`'s count. The
static row (6 and 12) is measured in the probe alone; the pattern's sheet has no unnamed heading. A first version of the
kept test, on a section of the `list-row` entry, measured rows 4 with the heading trait and 12 on iOS 26.3 (370 × 44 pt;
traits button, header and selected; and staticText with header) and on iOS 17.5 (361 × 44 pt, the same traits), and was
moved for that reason.

## Decision

1. **A section that is a choice keeps what the platform gives**: one button labelled by the section's words as
   written, with the heading trait the labelled Rule brings, nothing under it. The measurement shows no defect: one
   element, one name, the button's role and the heading's trait. A person who moves by headings reaches the section as
   they reach a static one, and pressing it takes it, as a button does. The pattern's wording is corrected to what was
   measured, the label and the traits, and no longer quotes speech that was not listened to. Rule and ListRow are not
   changed for it.
2. **A row whose title draws no words is named by SwiftUI's `.accessibilityLabel(_:)` on the row**, with no API of
   ListRow's: the contract's `platforms.apple` records it, with its limits: for a row whose start holds no element of
   its own, since the label reaches every element of the row; its frame then the row's. A section adds
   `.accessibilityAddTraits(.isHeader)`, the trait a labelled Rule would give it, so that a named section and an
   unnamed one are the same to assistive technology. decisions/0002's consequence, that a product writes no
   accessibility trait on a westron row, is about the selected trait, which `.chosen(_:)` gives; it stands, and the
   name and the heading trait of a row with no words are the one place where the product writes on the row, a row with
   nothing at its start for them to leak to.
3. **The pattern**: an unnamed section either draws words ("Untitled area") or keeps the bare line the screen draws and
   names its row so; which of the two is the pattern's open choice.

## Considered and not taken

- **A label parameter on ListRow**, `ListRow(label:action:) { Rule() }`. A public interface change that needs its own
  contract step (decisions/0005), and the measurement shows that the system's modifier already does what it would do.
- **A name on the Rule**, `Rule().accessibilityLabel(_:)`, inside the row. Not measured: the line is hidden from
  assistive technology since #205, and the row's words are what the row combines.
- **Hiding the static bare line** (`.accessibilityHidden(true)`). Right for a line that only separates, wrong for a
  section, which heads the rows under it. Not measured.
- **Drawn words only**, the pattern's earlier rule. It stays one of the two ways; it is no longer the only one.

## Consequences and what stays open

- No public API changes; the contract's text and the pattern change, and `tools/westron generate` copies them into the
  plugin's context.
- **macOS is not measured.** Both kept tests carry the Mac's expectation (one button WORK and one text PERSONAL; one
  button with the unnamed section's name, selected once taken), unproven until the CI runner runs them. The unnamed
  section makes the Mac's sheet one row taller than the pattern's rule 7 measured it.
- **Speech is not measured**: what VoiceOver says for a button that is also a heading, and how it speaks a label in
  capitals, was not listened to.
- Seen on the way, outside this decision: a static row whose slots hold no words, `ListRow { Rule() }` with no label, is
  an element of type other with no name and no traits on iOS (row 3), an empty stop for VoiceOver. A product names it
  as above; whether ListRow should leave such a row out of the hierarchy is ListRow's, reported, not decided here.
