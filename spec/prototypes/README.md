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
- **westron's library beside it**, linked, not inlined: `<link rel="stylesheet" href="westron/westron.css">`, and
  `<script src="westron/westron.js" defer></script>` where it needs the script (a disclosure that folds). In a product
  the skill copies the plugin's `skills/prototype/westron/`, a copy of `platforms/web/dist/` that `tools/westron
  generate` keeps, beside the prototype; in westron's repository the examples link `platforms/web/dist/` itself. No
  other stylesheet, no other script file, no `@import` and no `@font-face`: the page draws with westron's library and
  its own `<style>`. A script written in the page is allowed and not checked; it may switch screens or themes, but
  the screens it shows are in the markup.
- **Each theme the prototype is shown in is a copy of the screen** with its own `data-theme`, side by side: `light`,
  `dark`, `light-hc` or `dark-hc` (decisions/0020, point 2.5). A screen with no `data-theme` follows the person's
  setting. The copies of one screen must draw the same; the brief names the screen once, "Drawn in: light, dark".

## The components

Every westron component is written as `platforms/web/README.md` and its card show (decisions/0020, point 2.2):

- the class `westron-<contract id>` on the native element, one component per element;
- each option as `data-<option in kebab case>="<value>"`, a value the contract allows; an absent attribute is the
  option's default, and an option with no default is written; a bool option is present (or `"true"`) or `"false"`;
- the states as the element's own: `disabled`, `aria-busy="true"`, `aria-expanded`, `aria-pressed`, `aria-current`,
  `aria-selected` or `aria-checked`, or `data-<state>`; a still frame of hover, pressed or focus forces it with
  `data-westron-state="hover"`;
- each slot as a child `westron-<id>__<slot>`; a glyph as `<span class="westron-icon" data-glyph="<name>"
  aria-hidden="true"></span>`, a name of the icon registry (a name with no web glyph yet draws the default);
- a label wherever the contract requires one: words inside, or `aria-label`.

Only components the web library draws can be written so; today that is Button and Icon. For any other, and for
anything westron lacks, the page draws a **stand-in**: a plain element, styled with tokens, that shows the words
**Not a westron component yet** where a reader sees them, and carries `data-westron-gap="<what is missing>"`. For a
contract not yet on the web, `<id>: not on the web yet`: `data-westron-gap="icon-tile: not on the web yet"`, so the
brief points to its card. A stand-in never imitates the component's look closely enough to pass for it.

## The annotations

| Attribute | On | Says |
|---|---|---|
| `data-westron-screen="<name>"` | each screen's root; screens do not nest | which screen this is |
| `data-westron-screen-state="empty"`, `"loading"` or `"error"` | a screen's root, beside its name | which state of the screen it shows; a screen's states are sections of their own |
| `data-westron-to="<screen>"` | a link or a button that navigates | the screen it opens; one the prototype does not draw becomes a question |
| `data-westron-system="<part>"` | a plain stand-in for what the system draws; on a screen's root, how the screen is presented | `navigation-bar`, `toolbar`, `tab-bar`, `sidebar`, `sheet`, `popover`, `alert`, `menu`, `context-menu`, `search` or `swipe-actions` |
| `data-westron-pattern="<id>"` | the root of a pattern's instance | a pattern of `spec/patterns/` |
| `data-westron-product="<name>"` | a composition of the product's own, built inside from westron's components | a part the product composes, not a westron component |
| `data-westron-gap="<what is missing>"` | a stand-in that says "Not a westron component yet" | a gap, which becomes a question to the person and an issue draft |
| `<aside data-westron-notes>` | beside the screen it is about, inside its root | what markup cannot say: a gesture, an animation's intent, a rule about the data, an assumption; `hidden` keeps it off the picture |
| `data-westron-state` | a westron component | a forced state of a still frame: `hover`, `pressed`, `focus` |
| `data-westron-toggle` | a disclosure's button | `westron.js` folds its region (platforms/web/README.md) |

Every component, gap, pattern, product part and system part stands inside a screen. No other `data-westron-*`
attribute is allowed.

## Its own CSS

The layout around the components is the page's own, in its `<style>` and `style` attributes, and every value in it is
a token, `var(--westron-<token path>)`, a name `platforms/web/generated/tokens.css` declares:

- no raw color (`#hex`, `rgb()`, `oklch()`, `light-dark()`, a named color), no length with a unit other than `%` and
  `fr`, no time, no curve; `0`, `auto`, keywords, `%`, `fr` and plain numbers (`1fr 1fr`, `flex: 1`) are fine;
- text through a text role's five parts together, `--westron-typography-<role>-font-family`, `-font-size`,
  `-font-weight`, `-line-height` and `-letter-spacing`; no font, size, weight or opacity of its own;
- no `--westron-*` property declared again;
- on a westron component or part, only where it stands: margins, width, grid and flex placement, `order`; never its
  colors, borders, padding or font, which are the component's.

A raw value kept on purpose carries `/* westron-lint: allow <reason> */` on its line or alone on the line above
(decisions/0019's marker); a marker with no reason is a problem. The brief lists each as a **question**, and the
platform agent never copies it into code.

## The subset of HTML

The checker reads a strict subset of HTML with its own small reader, Foundation only (decisions/0009), rather than a
browser's error-correcting parser: every element but the void ones (`meta`, `link`, `input`, `br`, `hr`, `img` and the
rest of HTML's list) has its end tag written, nothing closes implicitly (`<p>` without `</p>` is a problem), attributes
are quoted, unquoted or bare, no attribute twice, and the character references are `&amp;`, `&lt;`, `&gt;`, `&quot;`,
`&apos;`, `&nbsp;` and numeric ones; write typographic characters as themselves. `<svg>` is not allowed: a glyph is a
registry name. Its CSS is read as rules and declarations by braces; a rule's subject is matched by element, classes and
attributes only, and rules under `@media` and other at-rules are checked but do not enter the brief.

## The checks

```sh
tools/westron prototype check [FILE.html …]   # none given: spec/prototypes/examples/*.html
tools/westron prototype describe FILE.html    # the brief, on stdout, when the check passes
```

`check` reports every problem as `file:line: message` and exits 1; warnings (a `data-westron-to` that names no screen
of the prototype, a constraint the contract advises against) do not fail it. It reads westron's sources: the contracts,
the web library generated from them, the icon registry, the tokens and the patterns, all from the checkout it runs
in, with no network. In a product, run it from westron's checkout that SwiftPM keeps for the package
(`.build/checkouts/westron/tools/westron prototype check "$PWD/prototype.html"`), or from any clone of westron.

## The brief

`describe` prints, deterministically, a Markdown brief: per screen, the themes it is drawn in, its root's ground, and
its outline: each system part, pattern, product part and gap, each text with its text role and color, each layout
container with the tokens it takes, and each westron component under its contract's name with its card, the options
written with their SwiftUI spelling (the same mapping as the Design System's table "On the platforms"), its states,
the screen it opens and its placement; then the gaps, the notes and the questions. Each token is given with its path
and its Swift member. The worked example's brief is committed beside it, `<name>.brief.md`, and a test of
`tools/` holds the two equal: after a change to the example or to westron's sources, run
`tools/westron prototype describe spec/prototypes/examples/<name>.html > spec/prototypes/examples/<name>.brief.md`.

## What the brief does not say

The platform agent still asks, or reads elsewhere:

- what a gap is to become, and how a screen the prototype does not draw is presented;
- the product's data, its real words in every case, and what a screen shows while loading or failing, unless the
  prototype draws those states;
- behaviour beyond the notes: gestures, animation, focus order, keyboard, what a button does besides navigating;
- sizes at other text sizes and windows: a prototype is a still picture at one size;
- the SwiftUI spelling of an option whose contract maps it to a system API, and every option left at its default,
  which the brief does not list (the card and the pattern do).
