westron is a design system for several products, everyday and technical: one source of tokens, component contracts and
a design language, and a native library on each platform, SwiftUI on Apple first. This system is its web library, the
look every platform shares: a faintly cool ground with white cards raised on it, one cobalt accent, Onest headings
over the system font, capsule controls, and space on an 8 px ladder. A mockup or a prototype built here is written in
the names a product's code has, so an agent can implement it on a platform.

## Build a mockup or a prototype

- **Every preview here has westron loaded.** A page of your own links `components/bundle.css` and
  `components/bundle.js`, and nothing else of westron's: the stylesheet holds the tokens, the fonts, the components and
  the icons, and the script refuses the presses of a loading button. Load no other component library and no CSS
  framework beside them.
- **Write native elements with westron's classes.** A component is the HTML element its README names with the class
  `westron-<contract id>`, such as `<button type="button" class="westron-button" data-variant="primary">`, and its
  parts are children with `westron-<id>__<slot>` classes. Copy the markup from the component's README; never redraw
  or imitate a westron component with styles of your own.
- **Options are data attributes.** `data-variant="secondary"`, `data-size="s"`, `data-role="destructive"`; an absent
  attribute is the option's default. A true/false option is present for true, `data-icon-only`, and absent for false.
- **States are the element's own.** Hover, pressed and focus are the browser's `:hover`, `:active` and
  `:focus-visible`; disabled is the native `disabled` attribute; loading is `aria-busy="true"`. In a still frame,
  `data-westron-state="hover"`, `"pressed"` or `"focus"`, or several of them, draws the state without a pointer or a
  keyboard.
- **Everything around the components takes tokens only.** The layout, the gaps, a card of your own, a heading: every
  color, size, space, radius, line, shadow, opacity, duration and curve is a `var(--westron-…)` token, by the names in
  the token tables. A raw value you mean to keep carries the comment `/* westron-lint: allow <reason> */`, so the
  platform agent knows it is deliberate.
- **Text takes a text role, its five parts together.** On the element that holds the words, Text does it:
  `<h2 class="westron-text" data-role="heading.medium">Lists</h2>`, the element keeping its own meaning. Where a rule
  of your own must set the font, take all five parts of one role. For body text: `font-family:
  var(--westron-typography-body-regular-font-family); font-size: var(--westron-typography-body-regular-font-size);
  font-weight: var(--westron-typography-body-regular-font-weight); line-height:
  var(--westron-typography-body-regular-line-height); letter-spacing:
  var(--westron-typography-body-regular-letter-spacing)`. The Typography table lists the seventeen roles.
- **Four themes, and none of them yours to tint.** `light`, `dark`, `light-hc` and `dark-hc`. Every mockup and
  prototype sets `data-theme` on its `<html>` element, and any element may set another for an island of what it
  holds: this page loads its own copy of the color and shadow tokens, which holds the `light` values wherever no
  `data-theme` is set, so a page without one stays light in a person's dark setting while the browser draws its own
  parts dark. (westron's stylesheet alone, in a product, follows the person's light or dark setting and
  `prefers-contrast: more` when no `data-theme` is set.) Every color token changes with the theme by itself, so never
  choose colors per theme.
- **Icons.** `<span class="westron-icon" data-glyph="check" aria-hidden="true"></span>` draws a glyph at the text's
  size in its color; the section "Icons" lists the names and which have a web glyph today.
- **Motion.** Transitions take westron's motion tokens, `var(--westron-motion-fade-duration)` and its delay and
  timing function, never durations of your own; the section "Motion" lists them.

## Control heights follow the pointer

These tokens are declared by `components/bundle.css` alone, not in the token tables: a page value would pin one
pointer's height. Write them as tokens, `min-height: var(--westron-size-target-minimum)`. A phone's or a tablet's
screen drawn in a desktop's browser takes a finger's values with `data-pointer="coarse"` on its frame or root, and a
desktop's screen a mouse's with `data-pointer="fine"`; the nearest one wins, whatever the device's pointer.

{{sizes}}

## The look, in rules

- **The ground and the cards.** The page is `var(--westron-color-background-canvas)`. A card or a panel on it is
  `var(--westron-color-background-surface)`, with `var(--westron-radius-card)` corners, `var(--westron-space-card)`
  padding and `var(--westron-shadow-raised)`; in the dark themes a raised card is lighter instead of shadowed. It
  needs no outline, but on a fill, where its tone does not set it off, it takes an edge of
  `var(--westron-color-border-default)` at `var(--westron-stroke-hairline)`; in the high-contrast themes every raised
  card is outlined in `var(--westron-color-border-default)` at `var(--westron-stroke-thin)` instead. A well below the
  content, a sidebar or a code block, is `var(--westron-color-background-sunken)`.
- **Two inks for words.** Words are `var(--westron-color-text-primary)` or `var(--westron-color-text-secondary)`,
  never lighter; `var(--westron-color-icon-tertiary)` is for chevrons and grips, never for words. Each color's note in
  the table names the grounds its contrast is declared on.
- **One accent, used once.** `var(--westron-color-background-accent)` fills the one primary action on a screen; the
  words on it are `var(--westron-color-text-on-accent)`. Do not fill large areas with it or put two filled controls on
  one screen. A selected row lays `var(--westron-color-background-selected)` under it.
- **A status is a word and an icon, not a color alone.** Danger, warning, success, info and neutral each have a
  `background`, `icon`, `text`, `border`, `fill` and `on-fill` color, such as
  `var(--westron-color-status-danger-text)`; show the word beside its icon.
- **Groups show through space.** Inside a group, `var(--westron-space-within-group)`; between groups,
  `var(--westron-space-between-groups)`; the page margin, `var(--westron-space-page-narrow)` on a narrow window and
  `var(--westron-space-page-wide)` on a wide one. A separator is `var(--westron-color-border-default)` at
  `var(--westron-stroke-thin)`, and a screen needs few.
- **A corner by what it is.** `var(--westron-radius-control)`, `var(--westron-radius-row)`,
  `var(--westron-radius-card)`, `var(--westron-radius-overlay)` and `var(--westron-radius-sheet)`; a button and a
  one-line field are capsules. Take the role, not a step of the ladder.
- **Depth for three things only.** `var(--westron-shadow-raised)` for a card, `var(--westron-shadow-overlay)` for a
  popover, a menu or a floating button, `var(--westron-shadow-dragged)` for what a drag carries. A row, a field or a
  tag casts none.
- **Words.** Plain, exact and short, with no persona: say what happened and what it left, never invent a cause, no
  apology, no exclamation marks, no "we". Labels are verbs for actions ("Add task") and nouns for places ("Inbox").
  Use curly quotes and the ellipsis character. The section "01. Tone" has the rest.

## Components

These westron components are on the web; each has a README with its markup, options, states, rules and
accessibility, and a table of what a platform writes for each attribute.

{{components}}

## Not in westron, or not on the web yet

{{missing}}

## Patterns

A pattern is how components, the system's containers and tokens do one job on a screen. Before composing a screen for
one of these jobs, read its section, follow its rules, and mark the instance's root with
`data-westron-pattern="<id>"`. Its examples are SwiftUI; on the web, take each component's markup from its README.

{{patterns}}

## Handing a prototype off

A prototype is handed to an agent that implements it on a platform, which reads its markup screen by screen: each
`westron-<id>` to the component's contract, each token to the platform's accessor, each pattern to its rules. So it is
handed off only when every component in it is westron's, written as its README shows; every value of its own is a
token; and it carries the `data-westron-*` annotations, screens, navigation, system parts, patterns, the product's own
parts and gaps, with what markup cannot say in `<aside data-westron-notes>`. The section "Prototype handoff" lists
them, and `spec/prototypes/README.md` in westron's repository is the whole format, which `tools/westron prototype
check` holds a prototype to and from which `tools/westron prototype describe` prints the platform agent's brief.
