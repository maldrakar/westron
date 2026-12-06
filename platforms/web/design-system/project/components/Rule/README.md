# Rule

A straight line that separates two groups, or marks where a dragged item would land: westron's own line, the same on
every platform, rather than the system's separator, whose thickness and color the system fixes.

## Markup

A native element with the class `westron-rule`; westron's stylesheet draws it, and nothing of the page's own may redraw
or imitate it. The options are data attributes on it, an absent one meaning the default.

```html
<div style="display: grid; gap: var(--westron-space-100); inline-size: 12em"><p class="westron-text" data-role="body.regular" style="color: var(--westron-color-text-primary)">Above</p><hr class="westron-rule" aria-hidden="true"><p class="westron-text" data-role="body.regular" style="color: var(--westron-color-text-primary)">Below</p></div>
```

## Options

- `axis`, `data-axis`: `"horizontal"`, `"vertical"`. Absent: `"horizontal"`. horizontal runs along the width and
  separates groups stacked one above the other; vertical runs along the height and separates groups side by side. A
  vertical rule takes no label.
- `purpose`, `data-purpose`: `"separator"`, `"insertion"`. Absent: `"separator"`. separator divides two groups and is
  quiet; insertion marks where a dragged item would be dropped, between two items of a list (horizontal) or of a row of
  items side by side (vertical), and must be found at once. An insertion rule takes no label.

## Slots

- `label`: a child `<span class="westron-rule__label">` of the product's own heading element, `<h2>` to `<h6>`, which
  carries the class in place of the `<hr>`:
  `<h3 class="westron-rule"><span class="westron-rule__label">Work</span></h3>`.

## Rules

- **Never**: a filled `label` slot with `data-axis` other than `"horizontal"` or `data-purpose` other than
  `"separator"`. Only a horizontal separator takes a label: no consumer has a vertical one, which in a bar is about as
  tall as one line of text, and an insertion rule marks a place, it names nothing.

## Accessibility

- Role: `heading`. Label: optional.
- A rule without a label is decorative, whatever its purpose: it is hidden from assistive technology, which already
  reads the groups it separates by their own content, and learns of a drop's place from the drag, not from the line. A
  labelled rule names the group under it, so its label is announced as a heading with that text, and a person can move
  from one group to the next by headings; the line itself is not announced. The label is read whole, also where it is
  truncated on screen.

## On the web

An unlabelled rule is a native `<hr class="westron-rule" aria-hidden="true">`, with data-axis="vertical" and
data-purpose="insertion" (horizontal and separator when absent, decisions/0020, point 2.2); aria-hidden is the
product's, since an `<hr>` is a separator in the accessibility tree. The line is the element's background, its height
the thickness, as wide as its block, or as a flex or grid column, centred or not (align-self and justify-self: stretch);
a vertical rule is as wide as the thickness and as tall as the row of a flex or grid container it stands in, so it needs
such a row, as Apple's needs a length offered along its axis; in a block it has no height to fill. Along a flex
container's main axis a rule takes no length of its own, so a horizontal rule in a flex row, or a vertical one in a flex
column, draws nothing until the product gives it flex: 1 there, where Apple's takes the length offered. The line prints
(print-color-adjust). An insertion rule's capsule is a border-radius larger than half the thickness. A labelled rule is
the product's own heading, `<h2>` to `<h6>`, with the class, and its label a child span:
`<h3 class="westron-rule">``<span class="westron-rule__label">`Work`</span>` `</h3>`, which the CSS finds with :has();
the label is in heading.overline and text.secondary, on one line, cut with an ellipsis when the heading is narrower than
it and read whole, container.gap after it, and the line is the heading's ::after, filling the rest and centered across
the label's line, drawing nothing when no room is left. Differences from Apple: the heading has a level, the product's
choice of element, where Apple's has none; the markup does not refuse data-axis or data-purpose on a labelled rule,
where Apple's initializers with a label take neither, so the product leaves them out; with no label to show, an empty
one among them, the product writes the unlabelled `<hr>`, where Apple treats an empty label that is not localized as
none; container.gap is space.100 as the token gives it and follows the root font size, where Apple scales it with the
label's text style (@ScaledMetric); ListRow's title keeps its own markup (ListRow's contract). Under forced colors the
line draws CanvasText.

## Behaviour

A separator is color.border.default at stroke.thin; in the standard themes it is decoration, since space and alignment
also show the grouping, and in the high-contrast themes its color reaches 3:1 and its width stays (design-language/02,
04). A horizontal separator may carry a label at its leading end, the name of the group under it, such as an area's line
across the Lists screen's tree: the label on one line, then the line across the rest. An insertion rule marks the point
where a dragged row would be dropped, at stroke.thick in color.border.insertion, which a person finds at once
(design-language/04, "Lines"); where it stands, and when, is the list's or the product's, which follows the drag. A
horizontal rule spans the width it is given, a vertical one the height; the product gives it that length and the space
around it with its stack and spacing tokens. Only straight rules: a tree's nesting guides go with ListRow (#119), and
the slot a dragged row opens on a phone, a dashed outline, is not a Rule. It has no states.

## On the platforms

What a platform agent writes for each attribute, generated from the contract; the westron skill's card for `rule` has
the rest.

| Contract | HTML | SwiftUI |
|---|---|---|
| `axis`: `vertical` | `data-axis="vertical"` | `RuleAxis` |
| `purpose`: `insertion` | `data-purpose="insertion"` | `RulePurpose` |

<!-- Generated from spec/components/rule/rule.spec.yaml, platforms/web/src/components/rule.css and tools/Sources/WestronTools/Web/WebMatrixCells.swift by `tools/westron generate`. Do not edit: change the sources and generate again (platforms/web/design-system/README.md). -->
