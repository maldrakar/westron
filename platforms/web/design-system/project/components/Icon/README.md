# Icon

An icon of westron's registry, drawn as the platform's own glyph image: westron adds the names, how a glyph is drawn and
what assistive technology hears of it (design-language/07, decisions/0011).

## Markup

A native element with the class `westron-icon`; westron's stylesheet draws it, and nothing of the page's own may redraw
or imitate it. The options are data attributes on it, an absent one meaning its default, but `data-glyph`, which has
none: every instance writes it.

```html
<span class="westron-icon" data-glyph="tray" aria-hidden="true"></span>
```

## Options

- `glyph`, `data-glyph`: a name of the icon registry, the section "Icons". Required: every instance names one. No
  default: every use names its glyph. The values are the names of the icon registry, spec/icons/icons.yaml, in its
  order, so the contract and the registry cannot drift. A name says what the glyph draws, never what it means on a
  screen, and a released name is never renamed or removed; a name this version does not know draws the registry's
  default, bullets (design-language/07, "Names").
- `scale`, `data-scale`: `"small"`, `"medium"`, `"large"`. Absent: `"medium"`. The platform's relative scale against the
  text the icon takes its size from: medium is the text's own size. It is never a size in points (design-language/07,
  "Size relative to text").

## Slots

- `label`: `role="img"` and `aria-label="…"` on the element in place of `aria-hidden="true"`, when the glyph means
  something no text beside it says.

## Accessibility

- Role: `image`. Label: optional.
- An icon without a label is decorative and hidden from assistive technology: beside its own words it would only repeat
  them, and the system's name for a glyph ("tray", "pencil") is not what it means on the screen. A meaningful standalone
  icon is made with a label, which names what it means there, not what it draws ("Today", not "Sun"); it is then
  announced as an image with that label. An icon-only control is labeled by the control, not by its icon (Button,
  iconOnly). An icon is never the only signal of a status: a status glyph comes with a word or a value
  (design-language/07, 08). An icon is never announced as selected of its own, whatever its glyph and its label: a
  selection is said by the state of the component that holds it, a ListRow's selected or chosen, so a labeled check that
  means done or verified is read by its label and leaves the row it stands in as it is (#183, the owner's decision of
  2026-11-29, decisions/0002).

## On the web

The class westron-icon on an element of the product's, a `<span>`:
`<span class="westron-icon" data-glyph="tray" aria-hidden="true">``</span>` is decorative, and
`<span class="westron-icon" data-glyph="sun" role="img" aria-label="Today">``</span>` is announced as an image labeled
"Today" (decisions/0020, point 3.3). The glyph is a mask of the registry glyph's SVG over background-color:
currentColor, generated into icons.css, so the icon takes the color of its context; a name this version does not know,
and a name with no web glyph (list), draws the registry's default, bullets. Under forced colors the glyph takes
CanvasText whatever its context, a link, a disabled or a selected row among them, which each component with such a
context corrects for its own glyphs, as Button does (ButtonText, GrayText). The glyph is printed: the mask's background
is set to print exactly (print-color-adjust). The box is 1 em, the font size of the text around it, and scale is
data-scale, small or large (medium when absent), 0.8 em and 1.29 em, SF Symbols' image scales measured on Apple's
references. Inline, the box is centered on the middle of the text's capital letters, 0.5cap, as SF Symbols sit beside
text; a flex or grid item, as in Button's icon slot, is placed by its container. Differences from Apple: the glyphs are
westron's web set, from Lucide (ISC) with Tabler (MIT) for the filled ones (decisions/0011, note of 2026-12-06), not SF
Symbols, so they draw alike but not the same; a glyph is a picture in a 24-unit box at a fixed stroke, so its weight
does not follow the text's, at rest or under a heavier role, where an SF Symbol takes the weight of the role around it.
The drawing is smaller than the SF Symbol beside the same text: Lucide keeps a margin of 2 units, so a glyph draws at
most 20/24, about 0.83 em, of its square 1 em box, where an SF Symbol at medium has a width of its own, about 1.0 to
1.18 em (measured at medium beside body.regular, in em, Apple against the web: tray 1.14 × 0.82 and 0.88 × 0.71, sun
1.04 × 1.06 and 0.88 × 0.88, week 1.18 × 0.98 and 0.85 × 0.88; the check's height 1.17 and 0.75 of the capitals'
height); the drawing is not enlarged: the glyphs keep Lucide's size, and newWindow keeps Lucide's app-window-plus, both
decided by the coordinator under the owner's delegation on 2026-12-06 (decisions/0020, the notes of 2026-12-06 on Text
and Icon and on Surface, Rule and IconTile). Inline, the box is centered as an SF Symbol is, within a device pixel of
it; in Button's icon slot it is the box that sits on the label's first baseline, so a glyph drawn high in its box, the
check, floats above it (Button's platforms.web). data-scale is set on each icon, where .imageScale(_:) on a container
reaches every icon inside it; a container's font size scales every icon in it alike. The web has no platform icon set,
so westron's set covers standard actions too (decisions/0011).

## Behaviour

Next to text, an icon takes that text's role for its size and its weight, so it sits on the line like a letter and grows
with the person's text size; without text, it takes the role of its control's label; it never has a size of its own.
Where it must be smaller or larger than its text, it takes the platform's relative scale, small, medium or large. It has
no color option: it draws in the color its context gives it, and that is one of the roles chapter 07 lists, the color of
the text it goes with, color.status.`<name>`.icon for a status glyph, color.category.`<name>`.icon for a list's glyph,
color.icon.tertiary for a chevron or a grip, or the on-fill color of a solid fill it sits on (on-accent, a status's
on-fill, a list's on-fill). It is drawn in one color, outlined at rest; a filled glyph marks a state. The component has
no states. An icon inside a shape, such as a list's tile, is a component of its own (phase 4).

## On the platforms

What a platform agent writes for each attribute, generated from the contract; the westron skill's card for `icon` has
the rest.

| Contract | HTML | SwiftUI |
|---|---|---|
| `glyph` | `data-glyph` | `Westron.Icon` |
| `scale`: `small` | `data-scale="small"` | `.imageScale(.small)`, the system's `SwiftUI.Image.Scale` |
| `scale`: `large` | `data-scale="large"` | `.imageScale(.large)`, the system's `SwiftUI.Image.Scale` |

<!-- Generated from spec/components/icon/icon.spec.yaml, platforms/web/src/components/icon.css and tools/Sources/WestronTools/Web/WebMatrixCells.swift by `tools/westron generate`. Do not edit: change the sources and generate again (platforms/web/design-system/README.md). -->
