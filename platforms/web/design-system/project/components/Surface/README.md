# Surface

The ground a card or a panel stands on, which westron draws behind content the product lays out: a background, a corner
and, where it stands off what is under it, a shadow.

## Markup

A native element with the class `westron-surface`; westron's stylesheet draws it, and nothing of the page's own may
redraw or imitate it. The options are data attributes on it, an absent one meaning its default, but `data-variant`,
which has none: every instance writes it.

```html
<div style="padding: var(--westron-space-150)"><div class="westron-surface" data-variant="raised"><div style="display: grid; gap: var(--westron-space-25); padding: var(--westron-space-card)"><p class="westron-text" data-role="body.strong" style="color: var(--westron-color-text-primary)">Card</p><p class="westron-text" data-role="footnote.regular" style="color: var(--westron-color-text-secondary)">on the canvas</p></div></div></div>
```

## Options

- `variant`, `data-variant`: `"raised"`, `"dragged"`, `"sunken"`. Required: every instance names one. No default: every
  use names its kind. The kinds differ by height: sunken lies below the canvas, raised barely lifts, dragged is
  unmistakable (design-language/04, "Shadows").
- `outlined`, `data-outlined`: present, empty or `"true"`, is true; absent is false, the default. The hairline for a
  surface that sits on a fill rather than on the canvas. In the high-contrast themes a raised or dragged surface draws
  the thicker high-contrast line in any case, an outlined one included.

## Slots

- `content`: the element's content.

## Accessibility

- Role: `none`.
- A surface adds no role, trait or label of its own: assistive technology reads its content as if the surface were not
  there. Where a card is one thing to a screen reader, the product groups it, as it would without a surface.

## On the web

The class westron-surface on the element the product chooses, a `<div>`, `<section>`, `<article>` or `<li>`, so the
element keeps its own role, layout and padding, as Apple's modifier lays nothing out:
`<article class="westron-surface" data-variant="raised">`. The options are data-variant, required, since the contract
gives it no default, and data-outlined, true when present and empty or "true"; without one of data-variant's three
values the class draws nothing (decisions/0020, point 2.2). It sets background-color, border-radius and box-shadow, and
nothing that takes room: no padding, no border, no display. Differences from Apple: the corners are circular, a
border-radius of radius.card, where Apple's are continuous; the line, outlined or the high-contrast one, is the first
layer of an inset box-shadow, inside the edge, so it takes no room, where Apple strokes the shape's edge; under
prefers-contrast: more or a -hc data-theme a raised or dragged surface draws stroke.thin in border.default, the larger
of it and the hairline when outlined, and a sunken one only its hairline, as the contract's description says
(decisions/0020, note of 2026-12-06 on Surface, Rule and IconTile). The line is painted under the element's children,
where Apple's stroke is drawn over the content: a child that paints its own background to the edge, an image or a band,
covers the line there, so the product keeps such content inside the edge (an open question for the owner,
decisions/0020). Under forced colors the background and the shadows are the system's to drop, and every variant draws an
outline of stroke.thin in CanvasText inside its edge, so the edge stays visible; a focused one leaves it out and keeps
the browser's focus ring.

## Behaviour

raised is a card or a panel raised off the canvas, such as an open task card; dragged is what a drag carries, such as a
card lifted off its column; sunken is a well below the content, such as a board column. A surface has no padding of its
own: the product pads its content with a token, space.card for a card. It draws its role's radius, radius.card, with
continuous corners on Apple and circular ones elsewhere. A shape nested inside it keeps its own role's radius, except
one that sits within the surface's corner, closer to its edge than the surface's radius, which takes max(outer − inset,
4) so the two corners share a center; the product applies that rule where it nests such a shape, and the contract
computes no pair (design-language/04, "Nested corners share a center"). In the standard themes a raised or dragged
surface is set off from the canvas by its tone and, in light, by its shadow; dark draws no raised shadow, since the
surface is lighter than the canvas, and keeps the dragged one. outlined adds a hairline, color.border.default at
stroke.hairline, for a surface on a fill, where tone does not set it off (design-language/04, "Lines"). In the
high-contrast themes every raised or dragged surface draws a line in color.border.default at stroke.thin, whether or not
outlined is set, because a shadow alone does not mark an edge (decisions/0013); an outlined surface then draws that line
instead of its hairline. The bindings below cannot say this, since a case has no contrast key, so this description is
the contract for it. westron's shadow never goes on what the system draws itself, a sheet, a popover, a menu or glass,
and a surface never takes glass (design-language/04, "Shadows"; 09, "Liquid Glass"): it is the ground of content, and
glass is the layer of controls above it. The glass under a group of controls is the system's: a toolbar's or a bar's own
group, from OS 26, or the system's GlassEffectContainer that a product writes around floating Buttons, from OS 26 too; a
single control over content is a floating Button (decisions/0015). It has no states.

## On the platforms

What a platform agent writes for each attribute, generated from the contract; the westron skill's card for `surface` has
the rest.

| Contract | HTML | SwiftUI |
|---|---|---|
| `variant`: `raised` | `data-variant="raised"` | `SurfaceVariant` |
| `variant`: `dragged` | `data-variant="dragged"` | `SurfaceVariant` |
| `variant`: `sunken` | `data-variant="sunken"` | `SurfaceVariant` |
| `outlined`: `true` | `data-outlined` | `Bool` |

<!-- Generated from spec/components/surface/surface.spec.yaml, platforms/web/src/components/surface.css and tools/Sources/WestronTools/Web/WebMatrixCells.swift by `tools/westron generate`. Do not edit: change the sources and generate again (platforms/web/design-system/README.md). -->
