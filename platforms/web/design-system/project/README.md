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

| Token | A mouse or a trackpad | Touch, `pointer: coarse` | Use |
|---|---|---|---|
| `--westron-size-control-s` | 24px | 28px | The height of a control at size s: 24 on macOS, 28 on iOS and iPadOS, 32 on watchOS. It is below the recommended target on every platform, so its hit area stays size.target.minimum, except where a contract records otherwise (chapter 08). Use for: small button, small field, control in a toolbar or a table row. Avoid: The default size: use size.control.m. A row's height: rows have heights of their own. |
| `--westron-size-control-m` | 32px | 36px | The height of a control at the default size m: a button, a field, a segmented control. 32 on macOS, westron's control (decisions/0013); 36 on iOS and iPadOS, beside the system's own 34 (decisions/0013, revision of 2026-11-20); 44 on watchOS. A hit area takes size.target.minimum, not this height. Use for: button, field, segmented control. Avoid: A row's height: rows have heights of their own. A fixed height where text can grow: the height is a minimum. A hit area: use size.target.minimum. |
| `--westron-size-control-l` | 40px | 50px | The height of a control at size l: the one prominent action of a form, a sheet or an empty state. 40 on macOS, 50 on iOS and iPadOS, 52 on watchOS. Use for: prominent button, call to action. Avoid: Every control on a screen: the large size marks the one action that leads. |
| `--westron-size-target-minimum` | 28px | 44px | The least side of the area that takes a touch or a click on a control, whatever the control draws: 44 on iOS, iPadOS and watchOS, the recommended touch target; 28 on macOS, the recommended target for a pointer (chapter 08). A contract may record a control whose hit area is smaller, as Button's size s on macOS. Use for: hit area of a control, hit area of a check. Avoid: A drawn size: use size.control.*. A row's height: rows have heights of their own. |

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

- **Button** (`westron-button`, `components/Button/README.md`): A push button that runs an action: westron's style on
  the platform's own button, with a label and a leading icon.
- **Checkbox** (`westron-checkbox`, `components/Checkbox/README.md`): The round check that marks a task or a subtask
  done: westron's style on the platform's own toggle, which keeps its role, its value and its keyboard.
- **Chip** (`westron-chip`, `components/Chip/README.md`): A compact capsule with a short label and an optional leading
  icon: a tag, a filter, a value.
- **Disclosure** (`westron-disclosure`, `components/Disclosure/README.md`): The collapse chevron of a group that folds
  and unfolds: westron's style on the platform's own disclosure group, which keeps its role, its expanded or collapsed
  value and its binding.
- **Icon** (`westron-icon`, `components/Icon/README.md`): An icon of westron's registry, drawn as the platform's own
  glyph image: westron adds the names, how a glyph is drawn and what assistive technology hears of it
  (design-language/07, decisions/0011).
- **IconTile** (`westron-icon-tile`, `components/IconTile/README.md`): A list's mark: a rounded square in the list's
  color with the list's glyph on it, which stands beside a list's title in a row, a screen header, a picker and the card
  a drag carries, and alone above the words of an empty screen.
- **ListRow** (`westron-list-row`, `components/ListRow/README.md`): The core row of a list or a tree: a title, a second
  line under it, a leading slot and a trailing slot, at a nesting level with guide lines, on a highlight that shows
  hover, pressed, selected and a drop onto it.
- **Rule** (`westron-rule`, `components/Rule/README.md`): A straight line that separates two groups, or marks where a
  dragged item would land: westron's own line, the same on every platform, rather than the system's separator, whose
  thickness and color the system fixes.
- **Surface** (`westron-surface`, `components/Surface/README.md`): The ground a card or a panel stands on, which westron
  draws behind content the product lays out: a background, a corner and, where it stands off what is under it, a shadow.
- **Text** (`westron-text`, `components/Text/README.md`): A text role on the platform's own text view: westron adds no
  text type of its own, only the role.
- **TextField** (`westron-text-field`, `components/TextField/README.md`): A field a person types text into: westron's
  style on the platform's own text field, which keeps editing, selection, input methods, the keyboard and the system's
  text input.

## Not in westron, or not on the web yet

Every westron component is on the web. Where a screen needs one westron does not have, do not imitate a platform's:
compose a stand-in from the tokens, write on it, visibly, "Not a westron component yet", and mark it with
`data-westron-gap="<what is missing>"`, so that the platform agent asks the person (spec/prototypes/README.md, "The
components").

## Patterns

A pattern is how components, the system's containers and tokens do one job on a screen. Before composing a screen for
one of these jobs, read its section, follow its rules, and mark the instance's root with
`data-westron-pattern="<id>"`. Its examples are SwiftUI; on the web, take each component's markup from its README.

- **A list of choices in a sheet** (`choice-list-sheet`, the section "Pattern: A list of choices in a sheet"): Pick one
  place or value from a list or a tree in a system sheet; the current choice checked, one tap takes one.
- **An empty state** (`empty-state`, the section "Pattern: An empty state"): What a screen shows when it has nothing;
  the system's ContentUnavailableView with the thing's IconTile, a title, a line that says what fills it and at most one
  action.
- **Errors beyond a field** (`errors`, the section "Pattern: Errors beyond a field"): How a screen says that something
  failed, or asks before what cannot be undone; the system's alert with a destructive action and Cancel for a
  confirmation, on every platform, and a status line in place, with a retry where one can mend it, for a failure.
- **A form** (`form`, the section "Pattern: A form"): Fields a person fills and the product keeps; framed fields with a
  label above, an error or a hint under each, Cancel and one primary Button at the end, or inline fields kept as they
  are typed.
- **Loading** (`loading`, the section "Pattern: Loading"): How a screen shows that something is in progress, and when it
  shows nothing; the button that started work loads with .loading(_:) from the press, a first read shows the system's
  ProgressView in the content's place only after a second, and a refresh keeps what is shown where it stands.

## Handing a prototype off

A prototype is handed to an agent that implements it on a platform, which reads its markup screen by screen: each
`westron-<id>` to the component's contract, each token to the platform's accessor, each pattern to its rules. So it is
handed off only when every component in it is westron's, written as its README shows; every value of its own is a
token; and it carries the `data-westron-*` annotations, screens, navigation, system parts, patterns, the product's own
parts and gaps, with what markup cannot say in `<aside data-westron-notes>`. The section "Prototype handoff" lists
them, and `spec/prototypes/README.md` in westron's repository is the whole format, which `tools/westron prototype
check` holds a prototype to and from which `tools/westron prototype describe` prints the platform agent's brief.

<!-- Generated from platforms/web/design-system/source/README.md and westron's sources by `tools/westron generate`. Do not edit: change the source and generate again (platforms/web/design-system/README.md). -->
