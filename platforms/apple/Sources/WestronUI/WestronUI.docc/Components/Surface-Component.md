# Surface

<!-- Generated from spec/components/surface/surface.spec.yaml by `tools/westron generate`. Do not edit: change the
source and generate again (decisions/0021). -->

The ground a card or a panel stands on, which westron draws behind content the product lays out: a background, a corner
and, where it stands off what is under it, a shadow.

From westron's contract `surface`, approved: on Apple, westron's own modifier. The symbols of its call are linked under
In SwiftUI. Its page on westron's site, with the whole contract and the component on each platform:
[Surface](https://maldrakar.github.io/westron/components/surface.html).

What the text below cites is in westron's repository: a reference such as `decisions/0001` or `#120` points to the
component's own decisions, in `spec/components/surface/decisions/`, to westron's decisions, in `decisions/`, or to an
issue; `spec/conventions.md` maps the contracts to each platform's API; a chapter is one of the design language's,
`design-language/`; and a dotted name such as `container.padding` is a binding of the contract to a token.

## In SwiftUI

- ``SwiftUICore/View/surface(_:outlined:)``, on `View`

## Options

- `variant`, `SurfaceVariant`: `.raised`, `.dragged`, `.sunken`; no default. No default: every use names its kind. The
  kinds differ by height: sunken lies below the canvas, raised barely lifts, dragged is unmistakable
  (design-language/04, \"Shadows\").
- `outlined`, `Bool`: by default `false`. The hairline for a surface that sits on a fill rather than on the canvas. In
  the high-contrast themes a raised or dragged surface draws the thicker high-contrast line in any case, an outlined one
  included.

## Accessibility

- Role: `none`.

A surface adds no role, trait or label of its own: assistive technology reads its content as if the surface were not
there. Where a card is one thing to a screen reader, the product groups it, as it would without a surface.

## On Apple

A view modifier on the content, .surface(.raised) or .surface(.sunken, outlined: true), rather than a container type: it
lays nothing out, so the product keeps its own stack and padding. SwiftUI's GroupBox is not the base: it is not
available on watchOS, so a style on it could not hold on every Apple OS, and it brings a padding and a label of its own.
The background is clipped to a continuous rounded rectangle of radius.card, the shadow is View.shadow(\_:), which picks
the layers of the environment's theme, and the high-contrast line follows colorSchemeContrast. On watchOS a surface is
drawn as on the other OSes, always in the dark themes.

## Topics

### Its types

- ``SurfaceVariant``
