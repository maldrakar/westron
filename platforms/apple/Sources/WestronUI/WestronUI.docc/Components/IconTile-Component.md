# IconTile

<!-- Generated from spec/components/icon-tile/icon-tile.spec.yaml by `tools/westron generate`. Do not edit: change the
source and generate again (decisions/0021). -->

A list's mark: a rounded square in the list's color with the list's glyph on it, which stands beside a list's title in a
row, a screen header, a picker and the card a drag carries, and alone above the words of an empty screen.

From westron's contract `icon-tile`, approved: on Apple, westron's own view. The symbols of its call are linked under In
SwiftUI. Its page on westron's site, with the whole contract and the component on each platform:
[IconTile](https://maldrakar.github.io/westron/components/icon-tile.html).

What the text below cites is in westron's repository: a reference such as `decisions/0001` or `#120` points to the
component's own decisions, in `spec/components/icon-tile/decisions/`, to westron's decisions, in `decisions/`, or to an
issue; `spec/conventions.md` maps the contracts to each platform's API; a chapter is one of the design language's,
`design-language/`; and a dotted name such as `container.padding` is a binding of the contract to a token.

## In SwiftUI

- ``IconTile``
- ``IconTile/init(_:)``, of `IconTile`
- ``IconTile/init(_:label:)-(Westron.Icon,LocalizedStringKey)``, of `IconTile`, taking
  `Westron.Icon, LocalizedStringKey`
- ``IconTile/init(_:label:)-(Westron.Icon,S)``, of `IconTile`, taking `Westron.Icon, S`
- ``SwiftUICore/View/category(_:)``, on `View`

## Options

- `glyph`, `Westron.Icon`: a name of the icon registry; every use names one. No default: every use names its glyph, the
  list's icon as the product stores it. The values are the names of the icon registry, spec/icons/icons.yaml, in its
  order, as Icon's are; a name this version does not know draws the registry's default, bullets.
- `scale`, the system's `SwiftUI.Image.Scale`: the values `small`, `medium`, `large`; by default `medium`. The
  platform's relative scale against the text role the tile takes its size from: medium is the role's own tile. It scales
  the tile and its glyph together, so the glyph keeps its proportion to the tile. It is never a size in points
  (design-language/07, \"A relative scale is the only size choice\").

## Accessibility

- Role: `image`.
- The accessible name is the initializer's `label:`. Give it when the instance means something on the screen; without it
  the instance is decorative and hidden from assistive technology. Name what it does or holds, never what it looks like.

A tile without a label is decorative and hidden from assistive technology, as an icon without one is: beside its list's
title, in a row, a header, a picker or an empty screen's title, it would only repeat it, and neither the system's name
for the glyph nor the color name says what the list is. A tile that stands without its list's name is made with a label,
the list's name, and is announced as an image with that label. Color is never the only signal of a list: it has a glyph
and a name too (design-language/02, 08).

## On Apple

IconTile(.tray) draws a decorative tile, hidden from assistive technology; IconTile(.folder, label: list.title) is one
element announced as an image labeled with the list's name, with a localized twin, IconTile(.sun, label: \"Today\"), as
Icon takes its label. An empty label that is not localized, a list's title not given yet, is no label: the tile is
decorative and hidden. On iOS a decorative tile is no element of XCUITest's hierarchy wherever it stands, but its place
counts in the frame of an element a product builds around it and its words with .accessibilityElement(children:
.combine), which takes the whole combined view's frame: a tile beside a name is one element of 58 × 31 pt, where the
name alone is 16 × 20 pt (iOS 26.3, #182; not measured on macOS). The list's color reaches it through the environment,
from the shared .category(\_:) modifier Checkbox reads (spec/conventions.md, \"Context a style reads\"): set once around
a list's rows or a screen, .category(Westron.Category(rawValue: list.color)), the closest one winning; nil, the default,
is the neutral tile, IconTile's own default under the conventions' \"nil being the contract's default\", where a checked
check draws the accent. IconTile adds no modifier and no initializer argument for the color. The glyph is the registry's
SF Symbol, resizable and fitted into its square, drawn monochrome in the glyph color, whatever foregroundStyle the
context sets; a resizable symbol keeps the weight of the font in the environment. The side follows the line height of
the font in the environment, measured on a hidden line of text as Checkbox measures its circle, so the tile follows
.textRole(\_:) and Dynamic Type; scale is SwiftUI's own Image.Scale, which the product sets with .imageScale(\_:) on the
tile or its container, and the tile takes the step from the ratio of one reference symbol's height at that scale to its
height at medium, the same symbol for every tile so that tiles of different glyphs in a column keep one side, measured
on two hidden symbols, so IconTile takes no scale argument and no enum is generated. The tile's text baseline is that of
the hidden line centered in it, so in a row aligned on the first text baseline its center sits on the middle of the
title's first line. Inside ContentUnavailableView, the empty screen's system view (decisions/0014), the tile stands in
the label's icon and takes the font the system gives that icon. The shape is a continuous rounded rectangle. The name is
no SwiftUI type; SwiftUI has no tile, so westron builds its own view, as it does Icon (decisions/0003, point 2).

### watchOS

Drawn as on the other OSes, always in the dark themes; nothing restricted, since an own component takes no restriction
yet. What a list's tile is on the watch is part of the watchOS subset, decided separately (#34).

## Topics

### Its types

- ``IconTile``
- ``Westron/Icon``
- ``Westron/Category``
