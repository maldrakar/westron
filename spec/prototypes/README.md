# Prototypes: the handoff format

A prototype is a page built on westron's web library that shows one or more screens of a product. It is an
exploration and a reference, not a source of truth (decisions/0020, point 5.2): what it decides is captured back as a
contract, a pattern or the product's own decision. This file is the format a prototype is handed off in, to an agent
that implements its screens on a platform (decisions/0020, point 5.3; #273). `tools/westron prototype check` holds a
prototype to it, and `tools/westron prototype describe` prints the brief the platform agent reads.

Two skills of the plugin `westron` use it: `westron:prototype` writes a prototype
(`plugins/westron/skills/prototype/SKILL.md`), and `westron:implement-prototype` builds its screens on a platform
(`plugins/westron/skills/implement-prototype/SKILL.md`). The worked example is
[`examples/lists-empty.html`](examples/lists-empty.html), the pilot's Lists screen with no list yet, in light and dark,
with its brief [`examples/lists-empty.brief.md`](examples/lists-empty.brief.md) beside it.

## The record is the markup

The markup is the record: there is no manifest beside it. Each westron component is written with the class that
draws it, so what the page shows and what it says it uses are one text and cannot drift apart. What the page cannot
draw, which screen this is, where a button goes, what the system draws, which pattern is followed, what is missing,
is said by `data-westron-*` attributes on the elements it is about, which the stylesheet ignores (decisions/0020,
points 2.3 and 5.3). A JSON manifest would repeat the markup in a second file that nothing keeps true.

## The files

- **One HTML file** per prototype, UTF-8, `*.html`, with a `<title>` that names it: `todo-app: Lists, empty`.
- **westron's library beside it**, linked by a relative path, not inlined: `<link rel="stylesheet"
  href="westron/westron.css">`, and `<script src="westron/westron.js" defer></script>` where it needs the script (the
  refusal of a click on a loading button, and a Disclosure's fold by `data-westron-toggle`); no scheme,
  host, query or leading `/`. In a product the skill copies the plugin's
  `skills/prototype/westron/`, a copy of `platforms/web/dist/` that `tools/westron generate` keeps, beside the
  prototype; in westron's repository the examples link `platforms/web/dist/` itself. No other stylesheet, no other
  script file, no `@import`, no `@font-face` and no `url()`: the page draws with westron's library and its own
  `<style>`. A script written in the page is allowed and not checked; it may switch screens or themes, but the
  screens it shows are in the markup, and its controls stand outside every screen.
- **Its theme on its `<html>`**: `data-theme="light"`, `"dark"`, `"light-hc"` or `"dark-hc"` (decisions/0020, point
  2.5), always. A frame the page is shown in, such as the Design System's, holds its own copy of the tokens with the
  light values where no theme is set; the page's own theme makes it draw the one the prototype means.
- **Each theme the prototype is shown in is a copy of the screen** with its own `data-theme`, side by side, which
  wins over the page's inside it. The copies of one screen must draw the same; the brief names the screen once,
  "Drawn in: light, dark". A device the page draws a screen in, its outline, height and rounded corners, is a wrapper
  outside the screen's root, as the example's `.device`: on the root, the brief would give them to the screen.
- **The pointer each screen is drawn for**, `data-pointer="coarse"` around a phone's or a tablet's screen, so that a
  desktop's browser draws it at a finger's sizes, the smallest target and the control heights of iOS (44 px where a
  mouse's is 28 px) and ListRow's guides, and `data-pointer="fine"` around a desktop's screen, so that a touch screen
  draws it at a mouse's (`platforms/web/README.md`, "Sizes by input"). It goes on `<html>`, on a wrapper such as the
  example's `.device`, or on the screen's root, never inside a screen; the closest one wins, the theme copies of a
  screen are drawn for one pointer, and the brief names it under the themes. With none, a screen takes the pointer of
  whatever shows it.
- **The page around the screens is `var(--westron-color-background-muted)`** on its `<html>`, a step off the screens'
  canvas on every side. `sunken` is a sidebar's own ground, so a sidebar would not stand off it, and around a device
  frame it makes the canvas inside look washed out.

## The components

Every westron component is written as `platforms/web/README.md` and its card show (decisions/0020, point 2.2):

- the class `westron-<contract id>` on the native element, one component per element, or, where the native control
  cannot hold the component's slots, on a `<label>` around it, the control inside being the part
  `westron-<id>__input`: a check with its label drawn, a selectable chip, a field with a glyph (decisions/0020, note
  of 2026-12-06 on Checkbox, Chip and TextField, point 1);
- each option as `data-<option in kebab case>="<value>"`, a value the contract allows; an absent attribute is the
  option's default, and an option with no default is written; a bool option is present (or `"true"`) or `"false"`;
- the states as the native element's own, on the control itself: `disabled`, `checked`, `aria-busy="true"`,
  `aria-expanded`, `aria-current` or `aria-checked`, or `data-<state>`; a still frame of hover, pressed or focus
  forces it with `data-westron-state="hover"` on the element that carries the class: a pressable ListRow's row, never
  its action or a static row, which enters none, and a Disclosure's chevron, not its group;
- a ListRow's action is a `<button type="button">` or a link, `<a href>`, and a row that can be disabled a `<button>`;
  a chosen row is `role="radio"` on the action of every row of the choice, `aria-checked="true"` on the chosen one and
  `"false"` on the others, in a named `role="radiogroup"` (`check` refuses `aria-selected` on the action); a disabled
  row's check at its start is `disabled` too; a row with no words is named by `aria-label` on its action;
- a Disclosure chevron's `aria-controls` and `aria-labelledby` name elements of the page;
- each slot as a child `westron-<id>__<slot>`; a glyph as `<span class="westron-icon" data-glyph="<name>"
  aria-hidden="true"></span>`, a name of the icon registry (a name with no web glyph yet draws the default);
- a list's color, which a component that reads it takes from its context (IconTile, Checkbox and a lit Chip), as
  `data-category="<name>"` on the component or an element around it, the closest one winning: one of the twelve list
  colors, `blue`, `sky`, `teal`, `emerald`, `green`, `olive`, `amber`, `orange`, `red`, `pink`, `violet` or `indigo`,
  the names of the tokens `color.category.<name>`; `check` refuses any other, and the brief gives it in Apple's
  spelling, `.category(.teal)`;
- a label wherever the contract requires one: words inside, or `aria-label`; where a `<label>` wraps the control,
  the label's words around it or the control's own `aria-label` or `aria-labelledby`, never an `aria-label` on the
  `<label>`, which names no control.

In a list or a tree, the rows of a group abut, with no gap, so that their highlights and a tree's guides join; a
section's divider after a group, a Rule or a ListRow holding a labelled Rule, takes `space.between-groups` above it,
`margin-top: var(--westron-space-between-groups)`, so that the grouping shows through space, not only through the line
(`design-language/06-layout.md`).

Only components the web library draws can be written so: the plugin's `skills/prototype/reference/README.md` lists
them, generated from what `westron.css` draws, and `check` names them in its message. For any other, and for anything
westron lacks, the page draws a **stand-in**: a plain element, styled with tokens, that shows the words **Not a
westron component yet** where a reader sees them (not in an element that is `hidden`, `aria-hidden="true"` or
`display: none`), and carries `data-westron-gap="<what is missing>"`. A stand-in never imitates the component's look
closely enough to pass for it. A gap is one of two kinds:

- **A contract's component, missing only on the web**, written `<id>: not on the web yet`, as
  `data-westron-gap="<id>: not on the web yet"`. Every contract westron has is on the web today (#42); a contract
  approved before its web implementation is such a gap until it lands. westron has it, and usually so
  does the platform: the platform agent builds it with that component from its card, never from the stand-in's
  parts. The stand-in shows its content (a glyph, words); its options, which the stand-in cannot show, go in the
  notes, or the platform agent asks. The brief names the contract and its card, and prints no call. `check` refuses a
  gap that names a component the web library draws: write the component.
- **A component westron does not have**, any other words: `data-westron-gap="calendar: not in westron"`. The platform
  agent asks the person what it is to become, and it becomes an issue draft.

A **native control or picture** that is no westron component, `input`, `select`, `textarea`, `button`, `a` with an
`href`, `img`, `canvas`, `iframe`, `object`, `embed`, `video`, `audio`, `details`, `summary`, `dialog`, `progress` or
`meter`, stands only inside a stand-in: an element marked `data-westron-gap`, `data-westron-system` (but a screen's
root) or `data-westron-product`, or the stand-in itself. A `<button class="chip">` among the screen's parts is a
lookalike, and a problem. System bars (`data-westron-system="toolbar"`, `"navigation-bar"`, `"tab-bar"`) become the
platform's native bars (SwiftUI `.toolbar`, `ToolbarItem(placement: .bottomBar)`, `Menu`, and `.searchable` /
`DefaultToolbarItem(kind: .search)` for `data-westron-system="search"` inside a bar, taking the system's own Liquid
Glass from OS 26), never a custom `safeAreaInset` bar or `floating: true` buttons (`decisions/0015`); `check` refuses
`data-floating` on a `westron-button` inside a `toolbar`, `navigation-bar` or `tab-bar`. Inside a
`data-westron-system="toolbar"` stand-in on the web, draw token-styled native `<button>`s and
`<div data-westron-system="search">` stand-ins with real `<span class="westron-icon" data-glyph="…">` glyphs
(`ellipsis`, `magnifier`, `plus`), and reserve a raw native `<button>` inside `data-westron-system` for chrome the
platform itself draws with no westron style (a system bar's items, an alert's choices, a menu's items, or a sheet
navigation bar's Cancel). `westron-button` with `data-floating` is strictly for controls floating over content *outside*
any system bar (wrapped in `<div data-westron-system="menu">` when it opens a system menu, such as a floating "…" over
a hidden navigation bar).

## The annotations

| Attribute | On | Says |
|---|---|---|
| `data-westron-screen="<name>"` | each screen's root; screens do not nest | which screen this is |
| `data-westron-screen-state="empty"`, `"loading"` or `"error"` | a screen's root, beside its name | which state of the screen it shows; a screen's states are sections of their own |
| `data-westron-to="<screen>"` | a link or a button that navigates | the screen it opens; one the prototype does not draw becomes a question |
| `data-westron-system="<part>"` | a plain stand-in for what the system draws; on a screen's root, how the screen is presented | `navigation-bar`, `toolbar`, `tab-bar`, `sidebar`, `sheet`, `popover`, `alert`, `menu`, `context-menu`, `search` or `swipe-actions` |
| `data-westron-pattern="<id>"` | the root of a pattern's instance | a pattern of `spec/patterns/` |
| `data-westron-product="<name>"` | a composition of the product's own, built inside from westron's components | a part the product composes, not a westron component |
| `data-westron-gap="<what is missing>"` | a stand-in that says "Not a westron component yet" | a gap: `<id>: not on the web yet` is built with that contract's component from its card; one that names no contract becomes a question to the person and an issue draft |
| `<aside data-westron-notes>` | beside the screen it is about, inside its root | what markup cannot say: a gesture, an animation's intent, a rule about the data, an assumption; `hidden` keeps it off the picture |
| `data-westron-state` | a westron component | a forced state of a still frame: `hover`, `pressed`, `focus` |
| `data-westron-toggle` | a Disclosure's chevron, `<button class="westron-disclosure__chevron">` | `westron.js` folds and unfolds the group: a click flips the chevron's `aria-expanded` and the `hidden` of what its `aria-controls` names; `check` refuses it on any other element, and a chevron without `aria-expanded`, `aria-controls` or a name; a prototype that keeps the state in a script of its own leaves it out |

Every component, gap, pattern, product part and system part stands inside a screen. No other `data-westron-*`
attribute is allowed.

A system part's stand-in, and a screen's root presented as one (`data-westron-system="sheet"` on the root of a sheet's
screen, `"sidebar"`, `"popover"`, `"alert"`), draws a ground from the tokens so that the picture reads on the web:
`canvas`, `sunken` or `surface`. On the platforms the container keeps the system's own ground and material, a
sheet's, a sidebar's, a toolbar's, an alert's or a menu's, and the brief says so: a stand-in's values are the
stand-in's, and a presented root's `background` is the prototype's stand-in for the system's ground, never set on the
native container.

## Its own CSS

The layout around the components is the page's own, in its `<style>` and `style` attributes, and every value in it is
a token, `var(--westron-<token path>)`, a name `platforms/web/generated/tokens.css` declares:

- no raw color: `#hex`, `rgb()`, `oklch()`, `light-dark()`, a named color or a system color (`Canvas`,
  `CanvasText`);
- no dimension: a number followed by any unit, in any case and with an exponent too (`12px`, `12PX`, `50cqw`,
  `1e1px`, `200ms`, `45deg`), but `fr`; `0`, `auto`, keywords, `%`, `fr` and plain numbers (`1fr 1fr`, `flex: 1`)
  are fine;
- no curve: `cubic-bezier()`, `steps()`, `linear()`, and in a transition or an animation the keywords `ease`,
  `ease-in`, `ease-out`, `ease-in-out`, `linear`, `step-start` and `step-end`;
- no file: `url()`, `image-set()`, which no marker allows;
- text through Text, `class="westron-text" data-role="<role>"`, or, in a rule of the page's own, a text role's five
  parts together, `--westron-typography-<role>-font-family`, `-font-size`,
  `-font-weight`, `-line-height` and `-letter-spacing`; no font, size, weight or opacity of its own;
- a custom property of the page's own (`--gap`) holds tokens and nothing else: `--gap: var(--westron-space-200)`;
  the brief names the token where the property is used; `--o: 0.4` is a raw value like any other;
- no `--westron-*` property declared again, and none of the custom properties westron's stylesheet reads of its own
  (`--_button-fill`, `--_button-padding`; `prototype check` names each), on any element: custom properties inherit,
  so `main { --_button-fill: … }` redraws every button in it; a page's own property takes a name the stylesheet does
  not read;
- a token scaled by a number, `calc(var(--westron-space-200) * 2)`, is allowed, and the brief asks about it: no token
  holds the result;
- on a westron component or part, only where it stands: margins, width, grid and flex placement, `order`, and
  `box-sizing: border-box`, which the components set themselves (so a reset `* { box-sizing: border-box; }` is
  fine); never its colors, borders, padding or font, which are the component's. This holds for every rule that
  could select one, whatever its selector says: `.cta` on a `westron-button`, `main button`, `[data-variant]`, a
  class on a `westron-button__label`, under `@media` too, and its `style`.

A raw value kept on purpose carries `/* westron-lint: allow <reason> */` on its line or alone on the line above
(decisions/0019's marker); a marker with no reason is a problem. The brief lists each as a **question**, and the
platform agent never copies it into code.

## The subset of HTML

The checker reads a strict subset of HTML with its own small reader, Foundation only (decisions/0009), rather than a
browser's error-correcting parser: every element but the void ones (`meta`, `link`, `input`, `br`, `hr`, `img` and the
rest of HTML's list) has its end tag written, nothing closes implicitly (`<p>` without `</p>` is a problem), attributes
are quoted, unquoted or bare, no attribute twice, and the character references are `&amp;`, `&lt;`, `&gt;`, `&quot;`,
`&apos;`, `&nbsp;` and numeric ones; any other, `&hellip;`, is a problem: write typographic characters as themselves.
`<svg>` is not allowed: a glyph is a registry name. Its CSS is read as rules and declarations by braces. For the
brief, a rule's subject is matched by element, classes and attributes only, and rules under `@media` and other
at-rules are checked but do not enter it. For the rule that nothing redraws a westron component, a rule is read
conservatively: its subject, the rightmost compound, is taken to select every element its element name, classes,
ids and attribute names allow, whatever its pseudo-classes and the compounds to its left say.

## The checks

```sh
tools/westron prototype check [FILE.html …]   # none given: spec/prototypes/examples/*.html
tools/westron prototype describe FILE.html    # the brief, on stdout, when the check passes
```

`check` reports every problem as `file:line: message` and exits 1; warnings (a `data-westron-to` that names no screen
of the prototype, a constraint the contract advises against) do not fail it. It reads westron's sources: the contracts,
the web library generated from them, the icon registry, the tokens and the patterns, all from the checkout it runs
in, with no network.

In a product it runs from a clone of westron, with the prototype's absolute path. A Swift package built from the
command line has one: SwiftPM keeps its checkout at `.build/checkouts/westron/`, so
`.build/checkouts/westron/tools/westron prototype check "$PWD/prototype.html"`. An Xcode project keeps its checkouts
in DerivedData instead, and a product that depends on westron by a local path has none: there, that path or another
clone. `tools/westron` needs exactly the Xcode of westron's `.xcode-version`, and its first run builds the tools,
fetching their dependencies over the network: about a minute and a gigabyte, cold (decisions/0019, point 3(a)). Where
none of this is at hand, the skills check the page by this format themselves and say that the check did not run.

## The brief

`describe` prints, deterministically, a Markdown brief: per screen, the themes it is drawn in, the pointer it is drawn
for where `data-pointer` says, its root's ground, and
its outline: each system part, pattern, product part and gap, each text with its text role and color, each layout
container with the tokens it takes, and each westron component under its contract's name with its card, the style's
call with the options written (`.buttonStyle(.primary, size: .m)`), each option with its SwiftUI spelling (the same
mapping as the Design System's table "On the platforms"), its states, the screen it opens and its placement; then the
gaps, the notes and the questions. Each token is given with its path and its Swift member, also where a custom
property of the page's own holds it. A gap that names a contract gives its card and what the stand-in shows as the
component's content, never a call, neither the component's nor its parts': the platform agent builds it with that
component from the card. A gap that names none is listed with its stand-in's contents, and the brief says to ask. A native control of a stand-in is named as one, and an element
the brief cannot name is listed as "not read", never dropped. The worked example's brief is committed beside it,
`<name>.brief.md`, and a test of
`tools/` holds the two equal: after a change to the example or to westron's sources, run
`tools/westron prototype describe spec/prototypes/examples/<name>.html > spec/prototypes/examples/<name>.brief.md`.

## What the brief does not say

The platform agent still asks, or reads elsewhere:

- what a gap that names no contract is to become, a gap's options that the notes do not give, and how a screen the
  prototype does not draw is presented;
- the product's data, its real words in every case, and what a screen shows while loading or failing, unless the
  prototype draws those states;
- behaviour beyond the notes: gestures, animation, focus order, keyboard, what a button does besides navigating;
- sizes at other text sizes and windows: a prototype is a still picture at one size;
- the SwiftUI spelling of an option whose contract maps it to a system API, and every option left at its default,
  which the brief does not list (the card and the pattern do).
