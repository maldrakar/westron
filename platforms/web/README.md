# westron on the web

Phase 6 brings westron to the web: plain CSS on native HTML elements (decisions/0020, the shape of the library, its
names, themes, layers and files). Today this directory holds this README and `generated/tokens.css`, the tokens (#39).
The rest of the layout decisions/0020 gives (point 3.2) arrives with Button (#41) and the other components (#42): the
hand-written sources in `src/`, the icons in `generated/icons.css`, `dist/`, which a product takes, the catalog and
the tests.

## `generated/tokens.css`

westron's semantic tokens as CSS custom properties, generated from `tokens/` and `tokens/westron.resolver.json` by
`tools/westron generate` (`tools/Sources/WestronTools/Web/`). Do not edit it: change the tokens and generate again;
`tools/westron generate --check` fails when the file and the tokens disagree. Until `dist/westron.css`, which will hold
it (decisions/0020, point 3.1), a page links it once, before any other westron stylesheet:

```html
<link rel="stylesheet" href="westron/generated/tokens.css">
```

### Names

A token is `--westron-` and its path joined with dashes:

| Token | Custom property |
|---|---|
| `color.text.secondary` | `--westron-color-text-secondary` |
| `space.100` | `--westron-space-100` |
| `shadow.overlay` | `--westron-shadow-overlay` |

- **A composite token is a property per part.** A text role (`typography.*`) is five, named by the CSS property each
  sets: `--westron-typography-body-regular-font-family`, `-font-size`, `-font-weight`, `-line-height` and
  `-letter-spacing`. A motion (`motion.*`) is three, as the `transition-*` properties name them: `-duration`,
  `-delay` and `-timing-function`. The components write the `font` and `transition` declarations from them.
- **Semantic tokens only.** Primitives (the color ramps, `font.*`, `easing.*`) are left out, as on Apple
  (decisions/0010); each property holds its resolved value, not a `var()` of a primitive.
- **Sizes by input.** The `platform` modifier has no `web` context, and a page meets a mouse and a finger. A token
  that differs by platform takes `macos`'s value, for a fine pointer, and `ios`'s under `@media (pointer: coarse)`,
  for a finger (decisions/0020, point 2.8, which departs from decisions/0010 here; chapter 06: the input decides
  them). Today that is `size.control.s`, `-m`, `-l`
  (24, 32, 40 px; 28, 36, 50 px for a finger) and `size.target.minimum` (28 px; 44 px). `watchos` is not read. Only
  a value the same in every theme may differ by platform; a color that did would fail generation. If the web ever
  needs values of its own, a `web` context in the resolver gives them, and then it alone is read.

### Cascade layers

The file declares the order of westron's layers once, then puts every property in the first (decisions/0020, point
2.6):

```css
@layer westron.tokens, westron.base, westron.components;
```

All three are sublayers of one layer, `westron`, so a product with layers of its own places westron whole in its
order, `@layer reset, westron, product;`. `westron.base` (element defaults) and `westron.components` (the components)
come with #41. Styles a product writes outside a layer win over all three, whatever their specificity, so a product
overrides a token by declaring it again in its own stylesheet. Two limits: a `:root` override of a color that high
contrast changes does not reach an island, an element inside the page with `data-theme`, which declares that color
again on itself, so declare it on `[data-theme]` too; and a color written as a plain value stops switching between
light and dark, unless it is written as `light-dark(<light>, <dark>)`.

### Themes

westron has four themes (decisions/0010, 0012): `light`, `dark`, `light-hc` and `dark-hc`. The file switches them
three ways, and an element takes the one nearest to it:

1. **Light and dark follow `color-scheme`.** `:root` has `color-scheme: light dark`, so a page follows the system.
   Every color, and the color of every shadow layer, is `light-dark(<light>, <dark>)`; a color the same in both is
   written once.
2. **High contrast follows `prefers-contrast: more`.** The colors high contrast changes are declared again in
   `@media (prefers-contrast: more)`, still as `light-dark()`.
3. **`data-theme` on any element sets a theme for it and what it holds,** over both media features. It sets
   `color-scheme` (`light` or `dark`) and declares again every color high contrast changes, with its own contrast's
   values:

   ```html
   <html data-theme="dark">           <!-- the page in dark, whatever the system prefers -->
   <section data-theme="light-hc">    <!-- this section in light high contrast -->
   ```

4. **A browser without `light-dark()`** (Safari 17.0 to 17.4, which iOS 17 includes, decisions/0008) would find every
   color that holds one invalid. `@supports not (color: light-dark(#000, #fff))` gives it each such color with one
   theme's value: the page is light (`color-scheme: light`), or light high contrast under `prefers-contrast: more`,
   whatever the system's light or dark; and `data-theme` gives any of the four themes, each declaring every color that
   differs between themes with its own value, so a `data-theme="dark"` page or island is dark and themes nest there
   too. Following the system's dark there would take two more blocks under `prefers-color-scheme`; light keeps the
   block as small as the explicit themes allow, for browsers that have had `light-dark()` since May 2024.

**Nested themes work** because a custom property is inherited as written, not as a color: `light-dark()` is resolved
where a property such as `background` uses it, by that element's `color-scheme`. An island with `data-theme="dark"`
inside a light page changes its `color-scheme`, and every `var(--westron-color-…)` used in it resolves to dark. The
contrast is not a property the browser knows, so each `data-theme` declares again the colors high contrast changes:
a `data-theme="dark"` island inside `data-theme="light-hc"` gets standard values, not the outer high-contrast ones.

One rule for the components and pages: a property the browser inherits as a computed value, such as `color`, is
resolved on the element that declares it. A themed element sets `color` and `background` from the tokens itself
instead of inheriting them from outside; `westron.base` (#41) will do that for `[data-theme]`.

Checked on 2026-12-06 in headless WebKit 26.0 and Chromium 143 (Playwright 1.57): the computed colors of the canvas,
a surface, primary text, a tertiary icon color and the accent fill with its label, and the overlay shadow's layers,
for no `data-theme` and each of the four values on `<html>`, each under a light or dark system with and without
`prefers-contrast: more`, and for a `data-theme="dark"` island holding a `data-theme="light-hc"` one, are the 8-bit
values of the Apple colorsets for that theme in all 120 cases. The same page with `light-dark()` made unknown to the
browser (renamed in a copy of the file) and the `@supports` condition true took the fallback: light, or light high
contrast, for no `data-theme`, and each `data-theme`'s theme, nested too, in all 120 cases; and under an emulated
touch screen (`pointer: coarse`) the control sizes were iOS's.

### Colors

A color is written as Apple's asset catalog stores it (`AppleTokenModel.colorValue`), so that both platforms draw
the same color: inside sRGB, within half an 8-bit step, the 8-bit sRGB value, `#2863D7`, or `rgb(0 0 0 / 0.06)` when
translucent; outside sRGB, Display P3, `color(display-p3 r g b)`, with the six decimals Apple writes. Every color the
palette solves today is inside sRGB (decisions/0012), so the file is hex and `rgb()`.

`oklch()`, which the ramps are solved in, is not written: Apple stores 8-bit sRGB, contrast is measured on that 8-bit
value (decisions/0012), and a browser would convert and gamut-map an `oklch()` itself, which is not guaranteed to give
the same byte. There is no `@media (color-gamut: p3)` fallback either: a browser that reads `light-dark()` also reads
`color()`, and maps a Display P3 color onto an sRGB display itself, as Apple's system does with a Display P3 colorset.

### Text

- **Sizes in `rem`, from a 16 px base:** a token's `17px` is `1.0625rem`. 16 px is every browser's default font size,
  so a page at that default draws Apple's iOS sizes, and text follows the font size a person sets in the browser, as
  it follows Dynamic Type on Apple. `dev.westron.apple.textStyle` has no web meaning and is not written.
- **Letter spacing in `em` of the role's size:** `-0.34px` on a 34 px heading is `-0.01em`, the 1 % tracking
  decisions/0013 gives headings, so it scales with the text.
- **Line height as the token's number** (`1.294`), a multiple of the size; **weights as numbers** (`600`).
- **Families as stacks** (decisions/0011): a family other than a generic one is quoted, and a stack with no generic
  family that every browser has ends with one, since `ui-monospace` is Safari's only: `"Onest", system-ui, sans-serif`,
  `system-ui, sans-serif`, `"Geist Mono", ui-monospace, monospace`. The file ships no fonts: where Onest or Geist Mono
  is missing, text falls back to the system font. The WOFF2 subsets and their `@font-face` rules come with #41.

### Motion

- **Durations in `ms`, curves as `cubic-bezier()`.**
- **A spring is sampled into `linear()`** (decisions/0013, "One spring for every platform"). A motion with
  `dev.westron.spring` takes SwiftUI's `Spring(duration:bounce:)`: stiffness `(2π / duration)²`, damping ratio
  `1 − bounce`, released at rest. A CSS transition stops at its duration, so the web's `-duration` is the time the
  spring takes to settle within 0.1 % of its target (`motion.press`, 0.15 s without bounce, is `221ms`), and
  `-timing-function` is `linear()` through the spring's position at 41 evenly spaced times across it, more where 41
  would leave the easing more than 1 % from the spring at any millisecond (`SpringCurve`). A bounce overshoots on the
  web by the same amount as on Apple.
- Reduce Motion (decisions/0013: a spring loses its bounce) is the components' (#41): the file has no
  `prefers-reduced-motion` block yet.

### Density

`compact` has no values yet (decisions/0010), so the file switches nothing by density, and a value that differed by
density would fail generation. When the dense components (#33) give it values, they go the way high contrast does: a
`[data-density="compact"]` rule that declares again what differs, on any element, for it and what it holds.

### Browser features

| Feature | Used for | Baseline |
|---|---|---|
| `light-dark()` | light and dark | widely available since 2026-11-13 (newly 2024-05-13: Chrome 123, Firefox 120, Safari 17.5) |
| `@layer` | the layers | widely available since 2024-09-14 (newly 2022-03-14) |
| `color-scheme` | following the system, `data-theme` | widely available since 2024-08-03 (newly 2022-02-03) |
| `prefers-contrast` | high contrast | widely available since 2024-11-30 (newly 2022-05-31) |
| `linear()` easing | springs | widely available since 2026-06-11 (newly 2023-12-11) |
| `color()` | a color outside sRGB, none today | widely available since 2025-11-09 (newly 2023-05-09) |
| custom properties, `rgb()` with `/` alpha | everything | widely available |

The dates are the web-features dataset's (version 3.49.0, the source of Baseline; per feature at
`https://web-platform-dx.github.io/web-features-explorer/features/<id>/`, ids `light-dark`, `cascade-layers`,
`color-scheme`, `prefers-contrast`, `linear-easing`, `color-function`, `custom-properties`, `rgb`). `light-dark()` is
the newest, so westron's web floor is the browsers that have it.
