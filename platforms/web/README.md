# westron on the web

westron on the web is plain CSS on native HTML elements, with one small script (decisions/0020). This directory holds
the hand-written sources in `src/`, the generated files in `generated/`, `dist/`, `catalog/` and `tests/generated/`,
and the checks. Button was the first component (#41); Text and Icon followed (#42), then Surface, Rule and IconTile,
Checkbox, Chip and TextField, and ListRow and Disclosure: every contract is on the web.

## Using it

A page links the stylesheet and the script from `dist/`, which hold everything else:

```html
<link rel="stylesheet" href="westron/dist/westron.css">
<script src="westron/dist/westron.js" defer></script>

<button type="button" class="westron-button" data-variant="primary">
  <span class="westron-button__icon"><span class="westron-icon" data-glyph="check" aria-hidden="true"></span></span>
  <span class="westron-button__label">Save</span>
</button>
```

No npm package is published yet (decisions/0020, point 3.1): a product copies `dist/` at a pinned commit, or links it at
that commit from a CDN that serves GitHub files, never `main`. `dist/` needs no Node, no bundler and no framework.

### Files

| Path | What it is |
|---|---|
| `src/base.css` | hand-written: the fonts' `@font-face` rules, and the layer `westron.base`: the page's colors on `:root` and every `[data-theme]`, the list's color that `data-category` sets ("The list's color" below), the resets of the native looks westron replaces, the focus ring |
| `src/components/<id>.css` | hand-written, one file per contract, in the layer `westron.components`: `button.css`, `text.css`, `icon.css`, `surface.css`, `rule.css`, `icon-tile.css`, `checkbox.css`, `chip.css`, `text-field.css`, `list-row.css`, `disclosure.css` |
| `src/westron.js` | hand-written: the behaviour a contract asks for and HTML lacks (below) |
| `generated/tokens.css` | the tokens (below) |
| `generated/icons.css` | the glyphs of `spec/icons/web/` as masks (below) |
| `dist/westron.css` | generated: the layer order, then the tokens, the base, the components and the icons, concatenated |
| `dist/westron.js` | generated: a copy of `src/westron.js` |
| `dist/fonts/` | Onest SemiBold and Bold, Geist Mono Regular and SemiBold, as WOFF2 subsets, with their OFL licenses |
| `dist/licenses/` | generated: the licenses of the third-party glyphs `dist/westron.css` holds, copied from `spec/icons/web/` |
| `catalog/` | generated: the static catalog, `index.html` and one page per sheet of each contract's snapshot matrix |
| `tests/` | the Playwright tests; `tests/generated/matrix.json`, the matrix's cells and the tokens each binds, generated |
| `check.sh` | the checks' one entry (below) |
| `package.json`, `package-lock.json`, `.nvmrc` | the tests' toolchain, never a dependency of `dist/` |
| `design-system/` | the Design System artifact for Claude (#272): `source/`, its hand-written brand book and handoff section, and `project/`, its tree, generated; its `README.md` says how it is published |

The generated files are written by `tools/westron generate` (`tools/Sources/WestronTools/Web/`) and held by
`tools/westron generate --check`: change their sources and generate again, never the files.

### Layers and a reset

Everything westron writes is in three cascade layers, in this order: `westron.tokens`, `westron.base`,
`westron.components`. Styles a product writes outside a layer win over all of them, whatever their specificity. A
product with layers of its own, a reset among them, places westron whole in its order, the reset before it, so that
the reset never undoes westron's look:

```css
@layer reset, westron, product;
```

### Base

`westron.base` gives `:root` and every element with `data-theme` the theme's `color` (`color.text.primary`) and
`background-color` (`color.background.canvas`), so that a themed island draws its own ground and text (the rule in
"Themes" below). It sets a flag, `--westron-high-contrast`, 1 under `prefers-contrast: more` or in a `-hc` theme and 0
otherwise, which a component multiplies a width by where high contrast adds a line (Button's outline). It resets the
native look of the elements westron styles, and draws westron's focus ring: an outline of `stroke.focus` in
`color.border.focus`, offset by `space.focus-offset`, on `:focus-visible` (decisions/0020, point 6.2, taken in #156),
never a shadow, so it stays under forced colors.

### Button

`<button class="westron-button">`, its options as `data-variant`, `data-size`, `data-role`, `data-icon-only` and
`data-floating`, absent meaning the default, its slots `westron-button__icon` and `westron-button__label`, disabled the
native `disabled`, loading `aria-busy="true"`. Its contract's `platforms.web` block,
`spec/components/button/button.spec.yaml`, says what the web does and where it differs from Apple. `data-variant` has
no default: a button without one of its three values draws only `westron.base`, its reset and its focus ring. The
label's lines and the icon sit in a grid, the icon on the label's first baseline, so a label that wraps grows the
button by its lines alone. Under a coarse pointer the button is its drawn area, at iOS's heights, and the browser's own
touch adjustment does the rest. An icon-only button keeps its label, which the CSS hides visually and which stays its
accessible name:

```html
<button type="button" class="westron-button" data-variant="secondary" data-icon-only>
  <span class="westron-button__icon"><span class="westron-icon" data-glyph="bullets" aria-hidden="true"></span></span>
  <span class="westron-button__label">Show as list</span>
</button>
```

### Text

`class="westron-text"` on any element that holds text, its role as `data-role`, the token's path:
`<h2 class="westron-text" data-role="heading.medium">Lists</h2>`. A role sets the typography token's five parts,
family, size, weight, line height and letter spacing, and nothing else: the color is the context's, and the element
keeps its own semantics, so a heading is an `<h2>` and a paragraph a `<p>`, whatever role draws it. The class resets
the element's margins to 0. `data-role` is required: without it the element draws the font it has without westron,
the one it inherits or, for a heading, the browser's own size and weight, a misuse `tools/westron prototype check`
reports. Its contract's `platforms.web` block,
`spec/components/text/text.spec.yaml`, says where it differs from Apple.

### Icon

`<span class="westron-icon" data-glyph="tray" aria-hidden="true"></span>`, decorative, or with `role="img"` and
`aria-label` in place of `aria-hidden` when it means something no text beside it says. Its box is 1 em, the text's own
size, and `data-scale="small"` or `"large"` makes it 0.8 em or 1.29 em, SF Symbols' image scales. Inline, its box is
centred on the middle of the text's capitals (`0.5cap`), as an SF Symbol sits beside text; a flex or grid item, as in
Button's icon slot, is placed by its container instead. The glyph and its color are `generated/icons.css`'s ("Icons"
below); `src/components/icon.css` adds the scale and the alignment.

### Surface

`class="westron-surface"` on the element the product chooses, which keeps its role, layout and padding:
`<article class="westron-surface" data-variant="raised">`. `data-variant`, raised, dragged or sunken, is required:
without it the class draws nothing. `data-outlined` adds the hairline. The class sets the background, the corner and
the shadow, and nothing that takes room: the line, outlined or the high-contrast one, is an inset `box-shadow`, and
under forced colors an outline in `CanvasText` marks the edge, but a focused surface's, which keeps the browser's focus
ring. A box-shadow is painted under the element's children, where Apple strokes over its content: a child that paints
its own background to the edge, an image or a header band, covers the line there, so the product keeps such content
inside the edge (Surface's `platforms.web`).

### Rule

`<hr class="westron-rule" aria-hidden="true">`, with `data-axis="vertical"` and `data-purpose="insertion"` when not the
defaults. A horizontal rule is as wide as its block, or as a flex column or a grid column, centred or not; a vertical
one is as tall as the row of the flex or grid container it stands in, and needs one. Along a flex container's main
axis a rule takes no length of its own: a horizontal rule in a flex row, or a vertical one in a flex column, draws
nothing until the product gives it `flex: 1` there. A labelled rule is the product's own heading with the class and a
label inside: `<h3 class="westron-rule"><span class="westron-rule__label">Work</span></h3>`, the label in
`heading.overline`, cut with an ellipsis and read whole, the line on the heading's `::after`. With no label to show,
an empty one among them, the product writes the unlabelled `<hr>`. The line prints, as a border would.

### IconTile

`<span class="westron-icon-tile" data-glyph="folder" aria-hidden="true"></span>`, decorative, or with `role="img"`
and `aria-label` when it stands without its list's name. Its side is 1.5 times the line height of the text around it
(`1.5lh`), `data-scale` multiplying it as Icon's does; its glyph is `generated/icons.css`'s, drawn on its `::before`.
Beside a title on its first baseline, or inline in a line of text, its centre sits on the middle of the line. With
no label to give, an empty one among them, the product writes the decorative tile.

### Checkbox

A native `<input type="checkbox">`, drawn round. With its label beside it:
`<label class="westron-checkbox" data-variant="check"><input type="checkbox" class="westron-checkbox__input"><span
class="westron-checkbox__label">Buy milk</span></label>`; with the label hidden, as in a row whose title is a separate
text, the bare `<input type="checkbox" class="westron-checkbox" data-variant="check" aria-label="Buy milk">`. The
circle is 1.2 line heights of the text around it, set its role on the check or an ancestor; the input's box is the hit
area, a square of at least the target. The list's color comes from `data-category`. Its motions are transitions: a
check drawn checked, or put into the page again, does not move; only checking and unchecking do.

### Chip

Three forms, by the element: selectable, `<label class="westron-chip" data-variant="chip">` around `<input
type="checkbox" class="westron-chip__input">`, the optional `westron-chip__icon` and `westron-chip__label`; pressable,
`<button type="button" class="westron-chip" data-variant="chip">` with the same slots; static, a `<span>` with them.
The hit area of the first two reaches the target above and below the capsule as a margin, so a wrapping bar's rows
move apart. A lit chip shows the check in the icon's place, the two cross-fading, or before a label of text alone,
which takes its room at once and gives it back at once; its fill is the list's from `data-category`, or the accent.

### TextField

A bare `<input class="westron-text-field" data-variant="framed" aria-label="List name" placeholder="Untitled">`, or a
`<textarea>` for several lines. A field with a glyph is a `<label class="westron-text-field" data-variant="framed"
data-leading-icon="magnifier">` around `<input class="westron-text-field__input" aria-label="Search">`: the label
draws the fill, the glyphs (its `::before` and `::after`, from `generated/icons.css`) and the ring, and a press on a
glyph focuses the field. The field is named by `aria-label` or the product's `<label for>`; the placeholder is no name.
Several lines fill the width they are given, so that a `<textarea>` grows in lines and not in width as the person
types, where the browser has `field-sizing`: the product may set its own `inline-size` or flex basis, and gives the
field a width where its container sizes itself by its content (an auto grid column, an inline-block, a float). A
product's `max-block-size`, on the `<textarea>` itself, limits its lines, and it scrolls past them. A layout that offers
less height does not squeeze a framed field of one line below container.height; one of several lines it squeezes, as
any `<textarea>`, a framed one down to container.height, and the lines scroll (a difference from Apple, recorded in
the contract): give it room, or a `max-block-size`.

### ListRow

A row of a list or a tree, on the product's element, an `<li>` in a `<ul role="list">` or a `<div>` alone:

```html
<li class="westron-list-row" data-level="1">
  <span class="westron-list-row__leading"><span class="westron-icon-tile" data-glyph="tray" aria-hidden="true"></span></span>
  <button type="button" class="westron-list-row__action">
    <span class="westron-list-row__title">Inbox</span>
    <span class="westron-list-row__subtitle">Due today</span>
    <span class="westron-list-row__trailing">12</span>
  </button>
</li>
```

The action, a `<button>` or an `<a href>`, makes the row pressable: its name is the row's words, its `::after` the
whole row's hit area, and the leading slot and a Disclosure chevron stand beside it as elements of their own. A static
row has no action, its words children of the row, as a subtask's row beside its check: `<div class="westron-list-row"
data-level="2"><span class="westron-list-row__leading"><input type="checkbox" class="westron-checkbox"
data-variant="check" aria-labelledby="t1"></span><span class="westron-list-row__title" id="t1">Buy
milk</span></div>`. A row with no words is named by `aria-label` on its action, which replaces every word the action
holds, the trailing slot's too (`aria-label="Inbox, 12 due"`); a static row that needs a name has words, as
`aria-label` is prohibited on a `<div>`. The level is `data-level`, 1 to 10, or `style="--westron-list-row-level: 12"`
for any, which the rows inside that element inherit unless they set the custom property themselves (their `data-level`
does not win over it); `data-guides="false"` leaves the guides
out. selected is `aria-current` on the action (on a static row, on the row), announced as "current"; chosen, a single
choice's current value, is `role="radio"` on the action of every row of the choice, `aria-checked="true"` on the chosen
one and `aria-checked="false"` on the others, the rows in a named `role="radiogroup"`, whose arrow keys and single Tab
stop are the product's (a static row: `data-chosen`); disabled the action's `disabled`, which a link cannot take, so a
row that can be disabled has a `<button>` (a static row: `aria-disabled="true"`). The row's disabled does not reach a
check at its start: the product sets `disabled` on the check too, and the row dims it once. A drop target is
`data-drop-target`. The insertion mark is `data-list-row-insertion="top"` or `"bottom"`, at
`data-list-row-insertion-level`. Moved to another edge or level of the same row, the mark moves there at once, where
Apple fades the old one out and the new one in; moved to another row, the old row's mark fades out and the new row's
fades in, as on Apple. A link action takes a page's own unlayered color for links, as
does its trailing slot, which inherits it; the title and the second line keep their colors. A section that is a
choice, whose title is a labelled Rule, is a row on the product's heading, `<h3 class="westron-list-row">`, the Rule a
`<span class="westron-rule">` inside the title.

The row's height follows its words, the target and what its slots hold: a row of one line with an IconTile keeps
`space.50` clear above and below the tile, 1.5 lines high, so that the tiles of rows one under another stand apart:
at the default font size 41 px under a fine pointer, where a row with a title alone is 34 px, and 44 px under a coarse
one, the target's. A row of two lines keeps its padding. The guides are `stroke.regular` under a coarse pointer and
`stroke.thin` otherwise; `data-pointer` on the row or around it sets them as it sets the sizes ("Sizes by input").

### Disclosure

A group that folds, ARIA's disclosure pattern, only the chevron toggling it:

```html
<div class="westron-disclosure" data-variant="chevron">
  <span class="westron-disclosure__label" id="groceries">Groceries</span>
  <button type="button" class="westron-disclosure__chevron" aria-expanded="false" aria-controls="groceries-items"
    aria-labelledby="groceries" data-westron-toggle></button>
  <div class="westron-disclosure__content" id="groceries-items" hidden>…</div>
</div>
```

In a tree, the group is the branch's `<li>`, its first child the branch's ListRow with the chevron as the row's last
child, named by the row's title, and its content a `<ul role="list">` of the child rows; `data-disclosure-aligns-leaves`
on the tree keeps a leaf's chevron column empty, so the counts line up. `westron.js` folds a chevron with
`data-westron-toggle` (below); without it, the product sets `aria-expanded` and the content's `hidden` itself. Either
way the content fades in when it appears after a press, the chevron hovered or focused, and appears at once when it is
drawn expanded with the page or unhidden otherwise. A chevron with `disabled` or `aria-disabled="true"` is dimmed and
still, and `westron.js` toggles neither. Outside a ListRow, the header is at least as high as the chevron's cell.

### The list's color: `data-category`

`data-category="teal"`, one of the twelve list colors, on a tile or any element around it gives the list's color to
every component inside that reads it, the closest one winning (`spec/conventions.md`, "Context a style reads"). An
unknown name, or none, is each reader's default: the neutral tile, the accent of a check or a lit chip, and so is the inside of any element with a
`data-category` of the product's own. `base.css` maps the names to private custom properties,
`--_westron-category-fill`, `--_westron-category-on-fill`, `--_westron-category-control` and
`--_westron-category-on-control`; IconTile reads the fill, Chip the fill when checked, Checkbox the control. A
`data-theme` set inside that element still switches light and dark, but not contrast: the list's color keeps the
contrast resolved where `data-category` stands. The twelve names are the tokens' `color.category.<name>`, and a test
of `tools/` holds `base.css`, the catalog and the tests to them.

### The script

`westron.js` is a classic script with no dependencies. For Button it adds one capture-phase `click` listener on
`window` that cancels and stops a click on a `button[aria-busy="true"]`, so a loading button takes no press from the
pointer, Space, Return or a form's implicit submission, before any handler of the page or a framework sees it. For
Disclosure it adds a `click` listener on `window` that, for a button with `data-westron-toggle` that is not disabled
(natively or by `aria-disabled="true"`) and whose click no handler before it cancelled with `preventDefault()`, flips
`aria-expanded` and sets `hidden` on each element `aria-controls` names, in the document or in the chevron's shadow
root; the fade is the stylesheet's. HTML has no element whose state is a
button's `aria-expanded`, and `<details>` toggles on its whole summary, where only the chevron folds here. Loaded
twice, it listens once. Without it a loading button draws loading but takes presses, and a chevron folds nothing.

### Forcing a state: `data-westron-state`

`data-westron-state="hover pressed focus"`, any of the three, draws those states without the pointer or the keyboard,
wherever the CSS matches `:hover`, `:active` or `:focus-visible`. It goes on the element that carries the class, also
where that is a `<label>` around the native control (Checkbox, a selectable Chip, a TextField with a glyph) and on a
pressable ListRow's row, around its action (a static row enters none, and forces none); a Disclosure's goes on its
chevron, not on the group. The catalog and the snapshot matrix
draw their rows with it; a mockup's still frame may too. It is the one `data-westron-*` attribute westron's CSS matches (decisions/0020,
point 2.3). Disabled, checked and loading are not forced: they are `disabled`, `checked` and `aria-busy="true"`, on the native
control, as in a product.

### Fonts

`base.css` declares Onest (600, 700) and Geist Mono (400, 600), the weights the text roles use, from `dist/fonts/`,
with `font-display: swap` and the subsets' `unicode-range`. The WOFF2 files are converted once from the instances cut
for Apple, `platforms/apple/Sources/WestronUI/Fonts/` (decisions/0011), and committed, not regenerated; on 2026-12-06
with fontTools 4.55.3 and brotli 1.1.0, in a virtual environment outside the repository:

```sh
TEXT="U+0000-00FF,U+0100-017F,U+0300-036F,U+0400-04FF,U+2000-206F,U+20A0-20CF,U+2100-214F,U+2190-21FF,U+2200-22FF"
MONO="$TEXT,U+2500-259F,U+25A0-25FF"
pyftsubset Onest-SemiBold.ttf --unicodes="$TEXT" --layout-features='*' --flavor=woff2 \
  --output-file=Onest-SemiBold.woff2          # and Onest-Bold; Geist Mono's two with --unicodes="$MONO"
```

The ranges are Latin, Latin Extended-A, the combining marks, Cyrillic, punctuation, currency, letterlike symbols,
arrows and mathematical operators, and for Geist Mono box drawing and geometric shapes too; `unicode-range` repeats
them, so a character outside falls back to the stack's next family. Onest ExtraBold, which no text role uses, is not
converted.

### Icons

`generated/icons.css` draws Icon, `<span class="westron-icon" data-glyph="<name>" aria-hidden="true"></span>`, or with
`role="img"` and `aria-label` when it has a label, as the glyph's SVG masked over `currentColor`, at 1 em, and in
`CanvasText` under forced colors (`ButtonText` inside a Button, `GrayText` in a disabled one). An Icon without
`data-glyph` draws nothing. Its glyphs are the SVGs of `spec/icons/web/`, one per registry name: every name has one
but `list`, which neither set draws as the registry describes it and whose `web` the registry gives as `none`
(decisions/0011, notes of 2026-12-06 and 2026-12-07). A name without
a glyph, and one this version does not know, draws the registry's default, `bullets`, and the file's header lists the
names without one. Each SVG is one `<svg>` on the 24-unit grid, `viewBox="0 0 24 24"`, drawn in `currentColor` alone
(Lucide's as strokes of 2 units, Tabler's as fills); the generator refuses one that holds another color, a style, a
script, an animation, an event handler, a namespace prefix or any reference, `<use>` and `href` included, and `tests/icons.spec.mjs` holds that every registry name resolves
to a mask the browser decodes.

The glyphs are third-party, and `dist/westron.css` carries them as data URIs: the outlined ones from Lucide
(`lucide-static` 1.88.0) under Lucide's ISC license, ten of them deriving from Feather (MIT), and the filled ones,
`…Fill`, from Tabler's filled set (`@tabler/icons` 3.55.0) under Tabler's MIT license. The registry's `web` names each
glyph's set and its name there (`lucide/shopping-bag`), and `spec/icons/web/sources.json` each set's version, address
and license and the Feather notes; `tools/westron icons check` and the generator fail when the registry, the SVGs and
that file disagree. It
writes the notice where the glyphs travel, a `/*!`
comment, which minifiers keep, in `icons.css` and at the head of `dist/westron.css`, and copies the license texts into
`dist/licenses/`. So `dist/` holds third-party material of two kinds: those glyphs, with `dist/licenses/`, and the
fonts, with their OFL licenses in `dist/fonts/`. A product that ships `dist/` ships those files with it.

## Catalog

`catalog/index.html` lists a page per sheet of each contract's snapshot matrix: the same combinations, sheets and
sheet names as Apple's generated matrix, with the combinations a constraint forbids marked, and the supplements of
the web (Button's `label-without-icon`, a label with no icon, where the loading indicator widens the button; Icon's
`beside-text` and `color-roles`, as Apple's, the icon in four text roles and in five colors of its context, each on
one page of its own rows). A contract with an icons option and no states, Icon, has its glyphs as the rows, as on
Apple; any other has rest and each state alone. Each
page draws the sheet four times, a section per theme, `data-theme="light"`, `dark`, `light-hc` and `dark-hc`. The
pages need a server for their fonts' URLs; `check.sh` starts one for the tests, and any static server at
`platforms/web/` opens them, `python3 -m http.server -d platforms/web` among them.

## Site

westron's documentation site (decisions/0021, point 3) is written in this library, its third consumer after the
catalog and the Design System artifact. `site/page.html` is the template of every page (the navigation, the theme
switch, which sets `data-theme` on the page and keeps the choice in `localStorage`, and the footer with the commit),
and `site/site.css` the layout, hand-written with tokens only and held by the raw-values lint as `src/` is. The site
loads `site.css` before `dist/westron.css` and declares its layer, `site`, below westron's, so a component's own rules
win wherever they meet the site's. The tools build it, not Node:

```sh
tools/westron site --out .build/site                            # without swift/
python3 -m http.server -d .build/site                           # any static server opens it
tools/westron site --out .build/site --swift .build/docs/swift  # with DocC's output, from tools/apple/check.sh docs
```

It copies `catalog/` and `dist/` as they are, draws each component on the web live from the Design System artifact's
preview tables, and checks every link after it builds (`tools/check.sh site`). The output is not committed; CI keeps
the build of its job `tools` as the artifact `site-web`.

It is published to GitHub Pages by running, by hand from `main`, `gh workflow run docs.yml --ref main`; its address is
`https://maldrakar.github.io/westron/` (`.github/workflows/docs.yml`, decisions/0021, point 4). A Mac job builds the
DocC output (`tools/apple/check.sh docs`, for the base path `westron/swift`), a Linux job builds the site with it at
`swift/` for the commit the run is on, and a job `deploy` publishes it, on `main` only; on another ref the run stops
before `deploy`, and its artifact `github-pages` (a tar inside the zip) is the site as it would be published. The
repository's Pages source is "GitHub Actions".

## `generated/tokens.css`

westron's semantic tokens as CSS custom properties, generated from `tokens/` and `tokens/westron.resolver.json` by
`tools/westron generate` (`tools/Sources/WestronTools/Web/`). Do not edit it: change the tokens and generate again;
`tools/westron generate --check` fails when the file and the tokens disagree. `dist/westron.css` holds it
(decisions/0020, point 3.1); a page that takes the tokens alone links it once, before any other westron stylesheet:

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
- **`data-pointer="coarse"` or `"fine"` on any element sets either input's sizes for it and what it holds,** whatever
  pointer the device has, as `data-theme` sets a theme: a phone's or a tablet's screen drawn in a desktop's browser,
  in a prototype or a mockup, takes a finger's heights with `data-pointer="coarse"` around it, and a desktop's screen
  on a touch screen a mouse's with `"fine"`. Each declares every size that differs by input on itself, after the
  `@media (pointer: coarse)` block, so the nearest `data-pointer` wins over the device's pointer and over another
  `data-pointer` around it. A component that draws something of its own by the pointer follows it too: ListRow's
  guides.

  ```html
  <div class="device" data-pointer="coarse">…</div>   <!-- a phone's screen: 44 px targets on a Mac too -->
  ```

### Cascade layers

The file declares the order of westron's layers once, then puts every property in the first (decisions/0020, point
2.6):

```css
@layer westron.tokens, westron.base, westron.components;
```

All three are sublayers of one layer, `westron`, so a product with layers of its own places westron whole in its
order ("Layers and a reset" above). `westron.base` and `westron.components` are `src/`'s. Styles a product writes
outside a layer win over all three, whatever their specificity, so a product overrides a token by declaring it again
in its own stylesheet. Two limits: a `:root` override of a color that high contrast changes does not reach an island,
an element inside the page with `data-theme`, which declares that color again on itself, so declare it on
`[data-theme]` too; and a color written as a plain value stops switching between light and dark, unless it is written
as `light-dark(<light>, <dark>)`.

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
instead of inheriting them from outside; `westron.base` does that for `:root` and `[data-theme]`.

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
  is missing, text falls back to the system font. The WOFF2 subsets and their `@font-face` rules are `base.css`'s
  ("Fonts" above).

### Motion

- **Durations in `ms`, curves as `cubic-bezier()`.**
- **A spring is sampled into `linear()`** (decisions/0013, "One spring for every platform"). A motion with
  `dev.westron.spring` takes SwiftUI's `Spring(duration:bounce:)`: stiffness `(2π / duration)²`, damping ratio
  `1 − bounce`, released at rest. A CSS transition stops at its duration, so the web's `-duration` is the time the
  spring takes to settle within 0.1 % of its target (`motion.press`, 0.15 s without bounce, is `221ms`), and
  `-timing-function` is `linear()` through the spring's position at 41 evenly spaced times across it, more where 41
  would leave the easing more than 1 % from the spring at any millisecond (`SpringCurve`). A bounce overshoots on the
  web by the same amount as on Apple.
- Reduce Motion (decisions/0013: a spring loses its bounce) is the components': the file has no
  `prefers-reduced-motion` block. Under `prefers-reduced-motion: reduce` Button drops its press scale, as Apple's
  does, keeps the fill's fades, and stops its spinner, which then stands still with its spokes drawn.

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

## Checks

The checks run headless and need, once, Node from `.nvmrc` (an LTS line, decisions/0020, point 4.2), the locked
packages and Playwright's browsers; installing them is a person's step, not a check's:

```sh
cd platforms/web
npm ci                                            # the packages package-lock.json locks, into node_modules/
npx playwright install chromium webkit firefox    # the browsers this Playwright pins, into ~/Library/Caches/ms-playwright
```

`npx playwright uninstall` removes the browsers again. Then `check.sh`, from any directory:

| Command | What it does |
|---|---|
| `platforms/web/check.sh test` | every `tests/*.spec.mjs` but the matrix's and compare's, so a component's spec runs once it exists: Text's five font parts held to its role's token in every cell and theme, its color the context's, its semantics kept, its sizes following the root font size (`tests/text.spec.mjs`); Icon's box at its scale of the text, centred on the capitals, in its context's color, a labeled one an image, forced colors (`tests/icon.spec.mjs`); Surface's fill, corner, line and shadow by its bindings in every theme, every shadow token's value a valid layer after the line, its role the element's, forced colors and a focused surface's ring under them (`tests/surface.spec.mjs`); Rule's thickness, length, color and capsule on both axes, across centred columns and grids, a labelled rule's label, gap and line whatever its attributes, hidden or a heading named whole, print, forced colors (`tests/rule.spec.mjs`); IconTile's side, corner and its own glyph by the line height and scale, an unknown glyph the default, the twelve list colors and the closest `data-category`, centred on a title's line and inline, labeled an image, print and forced colors (`tests/icon-tile.spec.mjs`); Checkbox's ring, disc, mark, motion and hit area by its bindings in every cell and theme, its circle following its text, the list colors, the label, the keyboard, disabled, reduced motion, print and forced colors (`tests/checkbox.spec.mjs`); Chip's three forms, each its element, held to its bindings in every cell, lit in the accent's steps or the list's fill, the check, the ellipsis, the hit area's margin and a tap in it, the keyboard, hover and press, disabled, print and forced colors (`tests/chip.spec.mjs`); TextField's fill, shape, padding, text, placeholder, glyphs and ring by its bindings in every cell, an inline field's context, the glyphs' place right to left, typing, a press on a glyph, a growing `<textarea>`, disabled, print and forced colors (`tests/text-field.spec.mjs`); ListRow's rows on every catalog page held to their bindings in every theme, the indent and guides of each level, the slots centred on the first line, the hit area, each state's highlight, bar, ring, dimming and motion, the keyboard, a press anywhere on the row and the controls beside it taking their own, the insertion mark, levels past ten, a section that is a heading, right to left, a larger root font, a tile's clearance, a finger and `data-pointer`, print and forced colors (`tests/list-row.spec.mjs`); Disclosure's chevron, its cell, circle, glyph, turn and press by its bindings in every cell, the content's fade, the keyboard, a press and `data-westron-toggle`, a product that keeps the state, disabled, reduced motion, right to left, a larger root font, print and forced colors (`tests/disclosure.spec.mjs`); Button's computed styles held to the tokens its contract binds, in every cell of every catalog page, by `data-theme` and by the person's preferences (`emulateMedia`: color scheme, contrast, reduced motion, forced colors); the keyboard, the pointer, a tap at a button's edge under touch, the focus ring, disabled, the loading refusal, a wrapped label, no `data-variant`, forced colors; axe-core (WCAG 2.2 A and AA) on every page, an ARIA snapshot of every button and `aria-busy` asserted, and each component's accessibility block on its cells; and the Design System artifact (`design-system/README.md`): every `project/components/*/preview.html` framed as the artifact's page frames it, from the tree alone, in the four themes, every token it declares computing as westron's own, no error, its fonts loaded, a screenshot of each in `.build/design-system/`, and the page's light values where no `data-theme` is set; and the glyphs (`tests/icons.spec.mjs`): every registry name resolves to a mask the browser decodes. In Chromium, WebKit and Firefox, about 30 s; Playwright's own arguments follow (`--project=webkit`, `-g <title>`) |
| `platforms/web/check.sh render [--out <dir>]` | the snapshot matrix in Chromium and WebKit: each page's four theme sections, and its light section at a root font size of 12 px and 32 px, as `<dir>/<browser>/<component>.<sheet>.<theme>[.root-<n>px].png`, about 10 s. Each picture is its section alone, the page's other elements taken out of the layout, at whole pixels; its edges are held to the section's canvas, so nothing of a neighbour or a cut shadow reaches it, and no element or run of text of the section may reach past its box, which clips it, so a sheet wider than the page fails rather than being cut (a section is never narrower than the least its table takes, and grows past the page at a large root font size); prints the path to an `index.html` of every picture. Default `<dir>`: `.build/snapshot-matrix` |
| `platforms/web/check.sh compare <before> <after>` | two renders, picture by picture, with Playwright's comparator (threshold 0.1, no differing pixel allowed); exit 1 when a picture differs or is missing, with a diff for each under `.build/test-results/` |
| `platforms/web/check.sh check` | the matrix against the references in `Snapshots/`; only in the environment they were recorded in, elsewhere exit 4: "the environment differs" |
| `platforms/web/check.sh record` | writes into `Snapshots/` the pictures with no reference or beyond the tolerance of theirs (Playwright's `--update-snapshots=changed`, with the thresholds above), removes the references the matrix no longer makes, and writes `environment.json` again; refuses outside CI |
| `platforms/web/check.sh environment` | the environment a render is made in: the Playwright image (`WESTRON_PLAYWRIGHT_IMAGE`), the system and Playwright's version |

The tests' server is `tests/serve.mjs`, which Playwright starts on 127.0.0.1 at a port derived from the checkout's
path (`WESTRON_WEB_PORT` sets one) and stops at the end, so worktrees side by side do not collide. Locally, render
before and after a change and compare the two, as on Apple: the references are recorded on the CI runner only, in
Playwright's container image pinned to the package's version (decisions/0020, point 4.3), and a render on a Mac never
matches them. Firefox runs `test` alone, with no picture references (decisions/0020, point 4.4).

The agent's Stop hook and the test gate (`.claude/hooks/stop-checks.sh`) run `check.sh test` when a change touches
what it reads (`src/`, `dist/`, `generated/`, `catalog/`, `tests/`, `check.sh`, the toolchain's pins and settings,
`spec/icons/web/`), but only where the steps above were taken: without `node_modules/`, `node` or the browsers this
Playwright pins, one line says it did not run and why. The hook installs nothing.

### On CI

The job `web` of `.github/workflows/ci.yml` runs on Linux in `mcr.microsoft.com/playwright:v<version>-noble`, the
version `package.json` pins; `tools/check.sh web-image` fails when the workflows' image and the package's version
differ, so a Playwright update changes the package, the lock, both workflows and the references together. The image's
Node must be the line `.nvmrc` pins (26 in v1.65.2's image); the job checks it rather than install another. It runs
`npm ci`, `check.sh test`, `check.sh render` and `check.sh check`, about 5 minutes, when a change touches this
directory but its Markdown, the references, `spec/icons/web/`, the contracts, the icon registry, the tokens, the
generators or Git LFS's settings (`tools/apple/ci-scope.sh`, its output `web`), on a pull request and on a push to
`main`. A web-only change starts no Mac job.

- **Pass:** every picture within the tolerance of its reference.
- **Fail:** a picture changed, one has no reference, or a reference has no picture in the render (Playwright's check
  does not see that one; the job does). The artifact `snapshot-diff-web` holds Playwright's report
  (`platforms/web/.build/report/index.html`: each picture's expected, actual and diff), and the job summary lists
  what changed, was added and was removed.
- **Nothing compared:** no references yet, or references from another environment (`check.sh` exits 4; the image,
  the system or Playwright's version differ from `Snapshots/environment.json`). A pull request passes with a warning;
  a push to `main` fails, so that a check that compares nothing does not stay green there.

Every run uploads the render as `snapshot-matrix-web` (its `index.html`, the second gate's review surface for the web,
decisions/0020, point 4.5) and the catalog with the `dist/` it links as `catalog-web`, to open through any static
server.

The references are recorded by `.github/workflows/snapshot-references.yml`, its job `web`, in the same image:
`check.sh record`, which writes only a picture with no reference or one beyond the tolerance of its reference (one
within it stays as it was, as on Apple, so a recording commits only what looks different) and removes a reference
whose picture the matrix no longer makes; it
commits `Snapshots/` through Git LFS to the branch and checks the render against the new references. Ask for it on the
pull request that changes what the matrix draws, with the label `record-snapshots-web` (the web alone, no Mac job) or
`record-snapshots` (every platform), or by hand, `gh workflow run snapshot-references.yml --ref <branch> -f
platforms=web` (on `main` also `-f allow-main=true`). A commit a workflow pushes starts no checks: close and reopen the
pull request, then merge. `.lfsconfig` keeps the references out of a plain clone, as Apple's; the jobs pull them.

### Raw values

The hand-written CSS, `src/base.css` and `src/components/*.css`, takes its values from the tokens, `var(--westron-…)`
(AGENTS.md, rule 2). The raw-values lint holds it: westron's `westron-lint.json` lists `platforms/web/src`, and
`tools/westron lint raw-values` (a step of `tools/check.sh`, which CI runs) reads its `.css` files with `WestronLint`'s
CSS rules (decisions/0019, point 2.7; decisions/0020, point 4.1), and the repository's post-edit hook after each edit
of one. `src/westron.js` is not linted: the lint has no rules for JavaScript, and the script sets no look. The
generated files, `generated/` and `dist/`, are not listed. The site's layout, `site/site.css`, is listed too
(`platforms/web/site`), and `tools/check.sh raw-values` holds it; the post-edit hook does not run on it.

A value no token can carry takes the marker, with its reason, on its line or alone on the line above:

```css
border-radius: 9999px; /* westron-lint: allow the contract's capsule, a shape and no token */
```

What the rules take as raw: a hex, a color function (`rgb()`, `oklch()`, …) or a named color, and a share in
`color-mix()` but `0%` and `100%`; a system color (`Canvas`, `ButtonText`, …) outside a `@media` block, at any depth,
that holds only under forced colors (`(forced-colors: active)`); a length or any other dimension and a percentage, in a custom property of a component's own (`--_gap: 4px`)
and in a `var()` fallback too, and a bare number in `stroke-width`, `stroke-dasharray` and `stroke-dashoffset`; a
duration, an easing function, and an easing keyword in `transition*`, `animation*` or a custom property; an angle but
a whole turn; a font family, in `font` every name, quoted or not; a bare number in `opacity`, `scale`,
`font-weight`, `line-height`, `z-index` and inside `scale()`, an axis's value in `font-variation-settings`, a filter
function's amount (`opacity(0.5)`, `brightness(0.8)`, …) but 0, 1, `0%` and `100%`, and a number in `matrix()` or
`matrix3d()` but 0, 1 and -1; a weight or size keyword (`bold`, `bolder`, `lighter`, `xx-small` to `xxx-large`,
`smaller`, `larger`); a bare number but 0, 1 and -1 in a component's own custom property (`--_o: 0.5`), which would
carry it past those rules; and a breakpoint in `@media`, `@container` or `@import`'s media list, where a custom
property cannot stand, so it carries the marker. Escapes are decoded first (`r\65 d` is `red`). What they do not: 0 in
any unit; `100%` and `50%`, the whole and the half, outside `color-mix()`; `1` for an opacity or a scale; `fr`;
keywords (`none`, `auto`, `inherit`, `normal`, layout's, and the system fonts in `font`, `caption`, `menu`, …),
`currentColor`, `transparent`, and the system colors under forced colors, which they draw in (`ButtonText`,
`GrayText`); `var()` of any custom property; `calc()` and other functions, whose arguments are checked; bare numbers
elsewhere (`aspect-ratio: 1`, a multiplier in `calc()`, `font-feature-settings: "tnum" 1`, any in a `--westron-…`
property such as the flag `--westron-high-contrast`); strings, `url()`, selectors, the preludes of `@supports`,
`@layer` and `@keyframes`, and the descriptors of `@font-face`. The full list is in
`platforms/apple/Sources/WestronLint/RawValues+CSS.swift`.
