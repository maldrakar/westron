# Rule

<!-- Generated from spec/components/rule/rule.spec.yaml by `tools/westron generate`. Do not edit: change the source and
generate again (decisions/0021). -->

A straight line that separates two groups, or marks where a dragged item would land: westron's own line, the same on
every platform, rather than the system's separator, whose thickness and color the system fixes.

From westron's contract `rule`, approved: on Apple, westron's own view. The symbols of its call are linked under In
SwiftUI. Its page on westron's site, with the whole contract and the component on each platform:
[Rule](https://maldrakar.github.io/westron/components/rule.html).

What the text below cites is in westron's repository: a reference such as `decisions/0001` or `#120` points to the
component's own decisions, in `spec/components/rule/decisions/`, to westron's decisions, in `decisions/`, or to an
issue; `spec/conventions.md` maps the contracts to each platform's API; a chapter is one of the design language's,
`design-language/`; and a dotted name such as `container.padding` is a binding of the contract to a token.

## In SwiftUI

- ``Rule``
- ``Rule/init(axis:purpose:)``, of `Rule`
- ``Rule/init(_:)-(LocalizedStringKey)``, of `Rule`, taking `LocalizedStringKey`
- ``Rule/init(_:)-(S)``, of `Rule`, taking `S`

## Options

- `axis`, `RuleAxis`: `.horizontal`, `.vertical`; by default `.horizontal`. horizontal runs along the width and
  separates groups stacked one above the other; vertical runs along the height and separates groups side by side. A
  vertical rule takes no label.
- `purpose`, `RulePurpose`: `.separator`, `.insertion`; by default `.separator`. separator divides two groups and is
  quiet; insertion marks where a dragged item would be dropped, between two items of a list (horizontal) or of a row of
  items side by side (vertical), and must be found at once. An insertion rule takes no label.

## Accessibility

- Role: `heading`.
- The accessible name is the drawn text, the initializer's first argument; an instance without it has none.

A rule without a label is decorative, whatever its purpose: it is hidden from assistive technology, which already reads
the groups it separates by their own content, and learns of a drop's place from the drag, not from the line. A labelled
rule names the group under it, so its label is announced as a heading with that text, and a person can move from one
group to the next by headings; the line itself is not announced. The label is read whole, also where it is truncated on
screen.

## On Apple

A view named Rule: Rule(), Rule(axis: .vertical), Rule(purpose: .insertion), and Rule(\"Work\") with a label, or
Rule(area.name) for a label that is not localized, as Text and Label take their titles. The initializers with a label
take no axis and no purpose, so a labelled rule is a horizontal separator by construction. A type named Divider would
collide with SwiftUI.Divider in every file that imports SwiftUI (decisions/0003, point 3). The line is a filled
rectangle across its axis, rounded as a Capsule for an insertion rule, that fills the length it is offered along it, so
it needs no stack to orient it, unlike the system Divider. A label is a Text in .textRole(.heading.overline), on one
line, truncated at its end with an ellipsis when the rule is narrower than it, carrying the trait isHeader;
container.gap after it, a @ScaledMetric relative to the label's text style so that it keeps its proportion at every text
size, the line fills the rest, centred across the label's line, and draws nothing when no length is left (a truncated
label may leave it a few points). The heading has no level. An empty label that is not localized, such as an unnamed
area's empty name, is no label: the rule is drawn alone. An unlabelled rule is hidden from accessibility, and so is a
labelled rule's line: on iOS the line is no element of XCUITest's hierarchy wherever it stands, where hidden alone it
stayed an element of type other with no name, as large as the line, outside a plain stack in a scroll view: directly in
the window, in a lazy stack, in a List's cell and inside an element that combines its children, a choice's section among
them (iOS 26.3, #205); on macOS, where the line is hidden alone, it is no element in any of those placements either (the
CI runner, macOS 27.0.1, run 46377596595, 2026-11-30). Hidden, the line still counts in the frame of an element that
combines it with words, which takes the whole combined view's frame, as a decorative Icon's place does (Icon's and
IconTile's contracts, #182), so that frame spans the line's place: a section that can be chosen, a pressable ListRow
whose title is Rule(\"WORK\"), is one element of 338 × 44 pt on the iPhone 17 simulator, the frame of the row's words'
column, which ListRow lays out across the row's width inside its padding and slots, with a line in it or without. On
watchOS a rule is drawn as on the other OSes.

## Topics

### Its types

- ``Rule``
- ``RuleAxis``
- ``RulePurpose``
