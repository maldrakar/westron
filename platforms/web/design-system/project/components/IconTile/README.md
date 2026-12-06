# IconTile

A list's mark: a rounded square in the list's color with the list's glyph on it, which stands beside a list's title in a
row, a screen header, a picker and the card a drag carries, and alone above the words of an empty screen.

## Markup

A native element with the class `westron-icon-tile`; westron's stylesheet draws it, and nothing of the page's own may
redraw or imitate it. The options are data attributes on it, an absent one meaning its default, but `data-glyph`, which
has none: every instance writes it.

```html
<span class="westron-icon-tile" data-glyph="tray" aria-hidden="true"></span>
```

## Options

- `glyph`, `data-glyph`: a name of the icon registry, the section "Icons". Required: every instance names one. No
  default: every use names its glyph, the list's icon as the product stores it. The values are the names of the icon
  registry, spec/icons/icons.yaml, in its order, as Icon's are; a name this version does not know draws the registry's
  default, bullets.
- `scale`, `data-scale`: `"small"`, `"medium"`, `"large"`. Absent: `"medium"`. The platform's relative scale against the
  text role the tile takes its size from: medium is the role's own tile. It scales the tile and its glyph together, so
  the glyph keeps its proportion to the tile. It is never a size in points (design-language/07, "A relative scale is the
  only size choice").

## Slots

- `label`: `role="img"` and `aria-label="…"` on the tile in place of `aria-hidden="true"`, when it stands without its
  list's name.

## Accessibility

- Role: `image`. Label: optional.
- A tile without a label is decorative and hidden from assistive technology, as an icon without one is: beside its
  list's title, in a row, a header, a picker or an empty screen's title, it would only repeat it, and neither the
  system's name for the glyph nor the color name says what the list is. A tile that stands without its list's name is
  made with a label, the list's name, and is announced as an image with that label. Color is never the only signal of a
  list: it has a glyph and a name too (design-language/02, 08).

## On the web

The class westron-icon-tile on a `<span>`:
`<span class="westron-icon-tile" data-glyph="tray" aria-hidden="true">``</span>` is decorative, and
`<span class="westron-icon-tile" data-glyph="folder" role="img" aria-label="Reports">``</span>` is announced as an image
labeled "Reports". data-glyph is required and has no default; a name this version does not know draws the registry's
default, as Icon's does (generated/icons.css gives both one glyph property). The glyph is the tile's ::before, a mask of
westron's web glyph over its color, so it is in no accessibility tree. The list's color is data-category="`<name>`" on
the tile or any ancestor, the closest one winning, one of the twelve list colors; an unknown name, or none, is the
neutral tile, the bindings' background.muted and text.secondary (westron.base, spec/conventions.md, "Context a style
reads"). A data-theme set inside the element that carries data-category still switches light and dark, but the list's
color keeps the contrast resolved where data-category stands. With no label to give, an empty one among them, the
product writes the decorative tile, where Apple treats an empty label that is not localized as none. The side is 1.5
times the line height of the text around it, 1.5lh, its glyph fitted into 0.6 of the side, its corner a quarter of the
side; scale is data-scale, small or large (medium when absent), which multiplies all three by Icon's factors, 0.8 and
1.29. Its baseline is that of an empty line of the text around it centered in the tile, so on that text's first
baseline, inline or in a flex row aligned on it, the tile's center sits on the middle of the line. The tile and its
glyph print (print-color-adjust). Differences from Apple: the corners are circular, where Apple's are continuous; the
glyphs are westron's web set, at a fixed stroke, so their weight does not follow the text's (Icon's platforms.web); the
scale's factors are Icon's fixed ones, where Apple measures one reference symbol at each scale, and they are set on each
tile, where .imageScale(_:) reaches every tile in a container. Under forced colors the fill is the system's to drop and
the glyph draws CanvasText.

## Behaviour

Its color comes from the context, as the checked Checkbox's does: with a list's color in its context the tile is
color.category.`<name>`.fill and its glyph color.category.`<name>`.on-fill, for each of the twelve list colors, the
glyph meeting the text contrast on the fill, 4.5:1 and 7:1 in high contrast (the declared pairs of decisions/0012);
tags, tiles and statuses keep fill, which is not held to the non-text contrast on the ground, since the glyph and the
list's name carry the meaning (design-language/02; the owner's choice, decisions/0001, question 3). With no list color
in its context the tile is neutral, color.background.muted with its glyph in color.text.secondary, the colors of a tag
or a badge without a color; it never takes the accent, which marks the primary action and the selection, not a thing a
person named (design-language/00, principle 3). The bindings below are the neutral tile's, since the list's color is the
context's and not an option of the contract; this text is the contract for a list's color. It is a rounded square, not a
circle, so a solid tile is not read as a checked check, a disc in the list's control color. It draws no line in any
theme: the glyph carries the tile's meaning, and its color pair holds in high contrast on the same ground. The tile has
no size of its own: it is sized by the text role of its context, as an icon and the check are, and grows with the
person's text size. Its side is 1.5 times the line height of that role; its glyph is fitted into a square of 0.6 of the
side, in the role's weight; its corner is a quarter of the side, westron's ratio of a corner to a height
(design-language/04), and scales with it: an off-ladder corner that belongs to this component, so no radius token is
bound; continuous on Apple, circular elsewhere (design-language/07, "Inside a shape, an icon is sized by the shape").
Where it must be smaller or larger than its text, it takes the platform's relative scale, which scales the tile and its
glyph together by the steps the platform scales a symbol by. The bindings below cannot say the side, the glyph's size or
the corner, so this text is the contract for them, as Checkbox's is for its diameter. It has no states and no motion: a
row that cannot be chosen dims the tile with the rest of the row.

## On the platforms

What a platform agent writes for each attribute, generated from the contract; the westron skill's card for `icon-tile`
has the rest.

| Contract | HTML | SwiftUI |
|---|---|---|
| `glyph` | `data-glyph` | `Westron.Icon` |
| `scale`: `small` | `data-scale="small"` | `.imageScale(.small)`, the system's `SwiftUI.Image.Scale` |
| `scale`: `large` | `data-scale="large"` | `.imageScale(.large)`, the system's `SwiftUI.Image.Scale` |

<!-- Generated from spec/components/icon-tile/icon-tile.spec.yaml, platforms/web/src/components/icon-tile.css and tools/Sources/WestronTools/Web/WebMatrixCells.swift by `tools/westron generate`. Do not edit: change the sources and generate again (platforms/web/design-system/README.md). -->
