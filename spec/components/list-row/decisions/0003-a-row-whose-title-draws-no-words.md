# 0003. A section that is a choice, and a row whose content draws no words

Date: 2026-11-30 (#171). Status: decided by the coordinating agent under the owner's delegation of 2026-11-28, for the
owner to confirm; two questions are left open for the owner ("Open"). It changes no API and no code of ListRow's or
Rule's. It records in the contract's text (`accessibility` and `platforms.apple`) what was measured, sets the pattern
`spec/patterns/choice-list-sheet.md` on drawn words for an unnamed section, and narrows its gap G3, which asked for
this issue. It does not touch decisions/0002: its consequence that a product "never writes an accessibility trait on
a westron row" stands, unqualified.

## Context

In the pattern's sheet a section that can itself be chosen is a pressable `ListRow` whose title is the section's
labelled `Rule(name)`, and a section that is only a heading is a static one. #171 named two open points:

1. **Unmeasured:** what assistive technology meets for the pressable section. A labelled Rule carries the heading
   trait (Rule's contract), and whether it joins the row's one element was not known; the pattern wanted "WORK,
   button" for a section that is a choice and "WORK, heading" for a static one.
2. **Missing:** a row whose title draws no words, an unnamed section's bare line, `ListRow { Rule() }`, has no name,
   since no initializer of ListRow takes a label; the pattern told the product to draw words instead ("Untitled
   area").

Since #205 (PR #211) the Rule's line is no element, so a row titled by a Rule lists no child element under its button.

## Measured

XCUITest's hierarchy, read as `ChoiceListSheetTests` reads it: the element's type, label, value, selected and enabled,
its frame, and on iOS the UIKit traits from the element's snapshot, which macOS does not hold. A hierarchy holds the
label and the traits the platform hands assistive technology; what VoiceOver speaks for them, in which order, and how
it speaks a label in capitals, was not listened to, and nothing here claims it. Xcode 27.1, 2026-11-30. The Mac's
screen was locked, so no UI test ran on macOS here: the kept tests carry the Mac's expectation as a branch of their
own, which the CI runner then measured (macOS 27.0.1, run 46367706321, "Consequences").

### A section that is a choice (kept: `ChoiceListSheetTests`)

On the pattern's entry `choice-list-sheet`, by `testASectionIsOneElement` and `testAnUnnamedSectionDrawsItsWords`:

| Row | As written | OS | Type | Label | Traits | Frame | Under it |
|---|---|---|---|---|---|---|---|
| WORK | pressable, title `Rule("WORK")`, the check at the end when current | iOS 26.3 | button | "WORK" | button, staticText, header | 338 × 44 pt, the words' column | nothing |
| WORK | the same | iOS 17.5 | button | "WORK" | button, staticText, header | 353 × 44 pt | nothing |
| UNTITLED | the same, title `Rule("UNTITLED")` | iOS 26.3 | button | "UNTITLED" | button, staticText, header; and selected once a press takes it | 338 × 44 pt | nothing |
| PERSONAL | static, title `Rule("PERSONAL")` | iOS 26.3 | staticText | "PERSONAL" | staticText, header | 338 × 44 pt | nothing |

iOS 26.3 is the iPhone 17 simulator, `tools/apple/check.sh behavior ios ChoiceListSheetTests ListRowBehaviorTests
RuleAccessibilityTests`; iOS 17.5 the iPhone 15 simulator, `WESTRON_SIM_DEVICE="iPhone 15 (westron iOS 17)"
tools/apple/check.sh behavior ios ChoiceListSheetTests`, which passed at bfdf7aa. Each section is one element with the
label as the product writes it, and the Rule's heading trait joins the pressable row's one element: it is a button and
a heading, and its frame is the words' column.

### A row whose content draws no words (one-off probes, not kept)

A throwaway section at the end of the `list-row` entry, in a `LazyVStack` as the pattern's sheet holds its rows, drew
the rows below, each after a text to find it by; a throwaway UI test, `UnnamedSectionProbeTests`, launched the entry
scrolled to its end and printed every element after the first. None of it is committed; the class was added to
`behavior_tests` in `tools/apple/check.sh` for the run only.

```sh
tools/apple/check.sh behavior ios UnnamedSectionProbeTests      # iPhone 17, iOS 26.3; exit 0
WESTRON_SIM_DEVICE="iPhone 15 (westron iOS 17)" tools/apple/check.sh behavior ios UnnamedSectionProbeTests
                                                                 # iOS 17.5; exit 0
```

Every row is `ListRow { Rule() }`, pressable (`action: {}`) or static, with what the row says added to it; the check is
`Icon(.check)`, decorative, in the trailing slot. Widths in points: on iOS 26.3 in a column 370 pt wide whose rows pad
their content 12 pt (`container.paddingHorizontal`), on iOS 17.5 in one 361 pt wide.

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

Every element is 44 pt high and has nothing under it, and the traits are the same on both systems. The review of #171
measured three more rows in a probe of its own, on iOS 26.3: a bare Rule's pressable row with `Text("3")` in its
trailing slot and a label was one button with the label, and no element anywhere held "3"; on a branch's row (a
Disclosure label) with a label, the chevron's cell took the same label, and the heading trait, as it does under any
labelled Rule (the review's probe P5); a branch row of the same shape with no label was a button named "5", its count
alone, and the chevron's cell a button with an empty label. What it says:

- **With no label** (1 to 3) a row whose content draws no words has no name: the pressable one a button with an empty
  label, selected when chosen; the static one an element of type other with no label and no traits.
- **SwiftUI's own `.accessibilityLabel(_:)` on the row names it** (4, 5, 6, 9, 13): one element with that name, which
  keeps the row's role and states, a button, selected while chosen, not enabled while disabled.
- **The label replaces every word the row draws** (8, 10, and the review's "3"): the title's and the trailing slot's.
- **The label reaches every element of the row** (7, and the review's chevron's cell), not only the words' element.
- **The label sets the element's frame to the row's**, its padding included, on iOS 26.3 (370 pt, where with no label
  the element is the words' column, 346 pt); on iOS 17.5 the element is the row's frame either way.

## Decision

1. **A section that is a choice keeps what the platform gives**: one button labelled by the section's words as
   written, with the heading trait the labelled Rule brings, nothing under it, its frame the words' column. The
   measurement shows no defect, so Rule and ListRow are not changed for it. The pattern's wording is corrected to what
   was measured, the label and the traits, and quotes no speech.
2. **An unnamed section that can be chosen draws words**, the product's, `Rule("UNTITLED")`, as the pattern said before
   #171. Then it is what WORK is, measured: one button labelled by its words, with the heading trait, from the labelled
   Rule, with nothing written on the row by the product. Its words are short, as any section's label: a Rule draws its
   label on one line, truncated at its end (Rule's contract), and the accessibility audit reported a first sample,
   "UNTITLED AREA", clipped at accessibility5 on the iPhone 17 simulator (iOS 26.3, 2026-11-30); "UNTITLED" passes. A
   bare line would not do, for two reasons:
   - WCAG 2.2's 1.4.11: the line would be the only visible sign of the control, and its color, `border.default`,
     stands 1.20 to 1.33:1 off the grounds in light and 1.34 to 1.53:1 in dark (`tools/westron tokens contrast
     --all`), under 3:1. "Having a visual boundary indicating the hit area is only required when there is no other
     visual way to identify the presence of the control – and in those cases, the boundary must have sufficient
     non-text contrast" ([Understanding 1.4.11](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html),
     read 2026-11-30). design-language/08 lists the accepted deviations, and this is not one.
   - Its row has no name (1), and naming it with `.accessibilityLabel(_:)` would leave it without the heading trait
     that a labelled Rule gives, unless the product wrote the trait on the row, which decisions/0002 rules out.
3. **The contract records the measurements, not a recommendation**: a row whose content draws no words has no name,
   and `.accessibilityLabel(_:)` on the row names it, with all its limits (above), each with what holds it, a kept test
   or a one-off probe. This decision does not need a trait written on a row: the heading comes from the labelled Rule.

## Considered and not taken

- **The bare line, named by `.accessibilityLabel(_:)` and given `.accessibilityAddTraits(.isHeader)`**, as an equal
  option. The first version of this decision took it, and the coordinating agent turned it down after the review: it
  fails 1.4.11 in the standard themes (decision 2), and the trait written on the row amends decisions/0002, whose
  consequence is unqualified and whose grounds reach any trait: it leaks to every element of the row (measured here again, row 7), and "a system
  modifier on a westron view is no state of the contract, so nothing would carry it to the web, GTK or Android".
- **A label parameter on ListRow**, `ListRow(label:action:) { Rule() }`. Owned by ListRow, it could name the words'
  element alone, leaving a named element at the start and the chevron's cell their own names, which the system's
  modifier does not (row 7). It would be a required argument where it exists, as spec/conventions.md gives a name
  that an initializer takes ("the initializer takes the name as a required argument"), so an initializer of its own.
  Its cost is a change of ListRow's public interface, with its own contract step (decisions/0005), for a need the
  pattern now meets with drawn words. It stays the candidate for a later revision, in front of the owner.
- **A name on the Rule**, `Rule().accessibilityLabel(_:)`, inside the row. Not measured: the line is hidden from
  assistive technology since #205.

## Open, for the owner

- **May an unnamed section that is a choice be a bare line at all?** Only with a contrast deviation in
  design-language/08 for it, or not at all, as this decision sets (drawn words).
- **May a row with no drawn words be given a heading trait by the product?** It would amend decisions/0002, whose
  grounds are the leak to the row's other elements and that nothing carries a system modifier to the other platforms.

## Consequences and what stays open

- No public API changes. The contract's text and the pattern change, and `tools/westron generate` copies them into the
  plugin's context. The generated card of ListRow, which said that the caller adds no `.accessibilityLabel` of its
  own, now says it of drawn words and sends a row with none to the details file
  (`tools/Sources/WestronTools/Context/ComponentCard.swift`).
- **macOS, measured on the CI runner** (macOS 27.0.1, 2026-11-30, run 46367706321): the kept tests found one button
  WORK, one button "UNTITLED", selected once a press took it, and one text PERSONAL, each 444 × 28 pt with nothing
  under it; the Mac's hierarchy holds no traits, so the heading is not measured there. The sample's extra section
  makes the content taller than the sheet the catalog's window allows, so its last row comes into view by a scroll
  (the pattern's rule 7).
- **Speech is not measured**, on either OS.
- Seen on the way, outside this decision: a static `ListRow { Rule() }` with no label is an element of type other with
  no name and no traits on iOS (row 3). Whether ListRow should leave such a row out of the hierarchy is ListRow's,
  reported, not decided here.
