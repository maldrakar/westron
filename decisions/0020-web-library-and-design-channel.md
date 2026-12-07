# 0020. The web library: styles on native elements; and the design channel built on it

Date: 2026-12-06. Status: accepted on 2026-12-06 by the coordinating agent under the owner's standing permission of
2026-12-06, recorded in CLAUDE.md ("Standing permission (the owner, 2026-12-06), for the work of a phase"): "Давай
переходить к фазе 6. Ты можешь самостоятельно ее вести, мержить PR-ы по готовности. Утром покажи что получилось."
("Let's move on to phase 6. You may lead it on your own and merge the pull requests when they are ready. In the
morning, show me what came of it."); pending the owner's confirmation when the coordinator shows him what it decided.
Proposed by the coordinating agent's implementer the same day, from the coordinator's position, and revised after the
coordinator's review; where the implementer's reading of the sources changed that position, the point says so and why.

## Context

Phase 6, "Web", starts. Its first issue, #40 "Decide the shape of the web library", asks: "Web Components on Lit, or
styles on top of native elements. Take into account the difficulties of forms inside shadow DOM." decisions/0002 left
the web row open ("CSS custom properties; Web Components in Lit or styles on top of native elements. To be settled in
the web phase"), and decisions/0003 already leaned one way ("by the same logic, a native `<button>` with westron styles
is preferred"). The phase's other issues wait for this one: #39 (the CSS token generator, "Custom properties with
`light-dark()`, cascade layers", implemented in parallel with these names), #41 (Button on the web and Playwright
snapshots), #42 (the other components), #156 (no focus ring tokens for the web) and #36 (documentation).

On 2026-12-06 the owner widened the phase (translated): "not just an implementation for the Web, but, as we discussed
earlier, the ability to make mockups and prototypes, by analogy with Claude Design, which can then be handed to an
agent for implementation on our platforms". decisions/0016, point 2, had put that channel "after phase 6": an artifact
of the "Design System" type in Claude, which Claude's Design and Slides artifacts read, whose previews are HTML and so
wait for the web library. It is now part of phase 6.

What is already known:

- **The Button prototype on the web** (#26, commit `ae57b04`, pull request #64): a native `<button>` with CSS, no
  framework and no build step, rendered and probed in WebKit; its findings are
  [spec/components/button/decisions/0002-portability-to-web-and-gtk.md](../spec/components/button/decisions/0002-portability-to-web-and-gtk.md)
  and its files [spec/components/button/prototypes/](../spec/components/button/prototypes/README.md). What it showed
  that this decision rests on:
  - options carry over as attributes (`data-variant`, `data-size`, `data-icon-only`), and the option `role` cannot be
    an attribute named `role`, which is ARIA's (`data-role` was verified);
  - every state draws from native pseudo-classes and ARIA attributes in four themes, two of them forced by
    `data-theme`, with a forced-state attribute for a static capture (`data-state`);
  - a native element draws the browser's own look until westron resets it, so "no value" in a binding has to mean
    "nothing drawn" (its C10);
  - a loading button is still an enabled `<button>`: WebKit dispatched clicks, Space and Return to it, and only a
    capture-phase listener in the page refused them, implicit form submission included. "Presses are not accepted"
    is behaviour, and CSS cannot refuse a press;
  - the slots need a fixed inner structure (an icon wrapper, a label wrapper), not free content;
  - the focus ring drawn without an offset measured 1.13–1.48:1 against a primary fill, so it needs one (its C1).
  The prototype counted the last three as arguments for a custom element in #40. This decision weighs them below and
  answers them without one.
- **The eleven contracts' `platforms.web` blocks**, all provisional "until phase 6 (#40)": Button, Checkbox, Chip,
  Disclosure and TextField name a native element (`button`, `input`) as their base; Icon, IconTile, ListRow, Rule,
  Surface and Text are `planned`. Disclosure's says "Not `<details>` and `<summary>`: a summary toggles on the whole
  header, while only the chevron toggles here" (its decisions/0001, Q1). Checkbox has no `mixed` state (its
  decisions/0001, P5), so no indeterminate property is needed.
- **The web column of [spec/conventions.md](../spec/conventions.md)** is provisional and names a custom element for an
  own component, with its namespace, a heading's level and several attribute names "decided in #40".
- **The facts of the Design System artifact type**, which the coordinating agent read from the type's own
  instructions on 2026-12-06, and which this decision treats as the contract for its generator (point 5.1).
- **The research** ([research_notes/westron-design-system-research/ai_agent_workflow.md](../research_notes/westron-design-system-research/ai_agent_workflow.md),
  section 3): for a developer-led, agent-implemented system the evidence favours code-first truth, with a canvas as
  "an exploration and review surface, not the canonical source"; Claude Design "hands off to Claude Code" and has "no
  version history yet", and explorations "feed decisions back as spec edits, never as the canonical source".

## Decision

### 1. The shape: styles on native HTML elements, no Lit, no shadow DOM

1. **westron on the web is a stylesheet over native elements.** A product writes the HTML element the platform has
   for the job, `<button>`, `<input>`, `<textarea>`, `<hr>`, `<h2>`, `<ul>`, and puts westron's class on it; westron
   draws it. An own component (decisions/0003, point 2: Surface, Rule, Icon, IconTile, ListRow) is a class on the
   element the product chooses, not a custom element, so the conventions' "a custom element, whose name must contain
   a hyphen" does not apply. Text, an extension of the system's `Text` on Apple, is a class on the product's own text
   element (`<p>`, `<span>`, `<h2>`). Reasons:
   - *decisions/0003.* On the web the native element is the system control: it keeps its role, its keyboard
     behaviour, its focus, its form value and its next browser release, as SwiftUI's `Button` does on Apple. A custom
     element that wraps it is the `WButton` decisions/0003 rejects.
   - *Forms and accessibility work as the platform gives them.* An `<input>` inside a shadow root is not in the
     page's form: a custom element takes part in a form only through `ElementInternals` and `formAssociated`, which
     is Baseline widely available only since 2025-09-27, Safari since 16.4
     ([web-features: form-associated custom elements](https://web-platform-dx.github.io/web-features-explorer/features/form-associated-custom-elements/),
     read 2026-12-06), and which re-implements validity, labels and reset by hand. ID references do not cross a
     shadow boundary: `<label for>` and `aria-labelledby` from the page cannot name an element inside a component.
     The fix, Reference Target, had an intent to ship in Chrome 151 on 2026-06-23, with Gecko positive and "WebKit: No
     signal" ([blink-dev, Intent to Ship: Reference Target](https://groups.google.com/a/chromium.org/g/blink-dev/c/eBx3sXIfJnw),
     read 2026-12-06): not in every engine, so not something westron can rest on. TextField's label, Checkbox's
     hidden label (`aria-label` with no `<label>`), Disclosure's `aria-labelledby` and `aria-controls` and ListRow's
     control beside its button all reference across elements; in the light DOM they simply work.
   - *Nothing to run and nothing to build.* A product links one CSS file. It needs no JavaScript runtime, no bundler
     and no framework, and the same classes serve a static page, a server-rendered one and any framework.
   - *Its first consumers are HTML documents.* The Design System artifact's previews are small HTML documents that
     preload a stylesheet (point 5.1), and a Design artifact or a prototype in Claude Code is HTML and CSS, which is
     what a designing agent writes most reliably; markup with classes and attributes is also what the handoff reads
     (point 5.3). A custom element would make each of them depend on a script loading before anything draws.
2. **Where a contract asks for behaviour HTML lacks, one small script, `westron.js`.** It is a classic script with no
   dependencies and no custom elements, which attaches delegated listeners to the light DOM and holds no state of its
   own beyond the attributes. Each contract records in its `platforms.web` block what the script does for it. The
   contracts were checked one by one:
   - *Button, loading* (the contract: "presses are not accepted"): needs it. A capture-phase `click` listener on
     `window` refuses a click on a `button[aria-busy="true"]` (`preventDefault` and `stopImmediatePropagation`), which
     the prototype verified for pointer, Space, Return and implicit submission. The capture phase starts at `Window`
     ([DOM Standard, dispatching events](https://dom.spec.whatwg.org/#concept-event-dispatch), read 2026-12-06), so it
     runs before any handler a framework attaches to its root or to the element, and only ever refuses. westron on
     Apple refuses the press itself too
     (`platforms/apple/Sources/WestronUI/Button/ButtonVariantStyle.swift`), so leaving it to each product would be a parity
     gap (rule 5).
   - *Disclosure*: needs it where the page holds no state of its own. The contract's web pattern, a `<button>` with
     `aria-expanded` and `aria-controls`, kept here (its Q1 rules out `<details>`; the coordinator's position had
     `<details>`/`<summary>`, which the contract contradicts), draws expanded and collapsed from the attribute, the
     content hidden by CSS while collapsed; but a button flips nothing by itself. On Apple a `DisclosureGroup` either
     takes the product's binding or keeps its own state; on the web the same two: a product with state binds
     `aria-expanded` from it, and a chevron button marked `data-westron-toggle` is flipped by `westron.js`, the group's
     own state. The mark is opt-in, so that a framework that renders `aria-expanded` from its state never meets a
     second writer of it.
   - *Chip, selectable*: the same as Disclosure if its form stays a `<button aria-pressed>`; none if #42 makes it an
     `<input type="checkbox">`, whose state, keyboard and form value are native (open point 1).
   - *Checkbox* (a native `<input type="checkbox">`, no `mixed`), *TextField* (an `<input>` or `<textarea>`, a field
     with glyphs an element around it, drawn on `:focus-within`), *ListRow* (a native `<button>` or `<a>` over the
     row's words, its hit area stretched over the row by CSS, the control at its start a sibling above it; selected,
     chosen and dropTarget set by the product, which knows the selection and the drag; but see open point 8 on the
     tree role), *Rule*, *Surface*, *Text*, *Icon* and *IconTile*: none.
   The script stays optional for a page that uses neither loading nor a self-held disclosure, and is safe to load on
   any page, a framework's included: it refuses, and it writes only where markup asks it to.
3. **What a product with a framework does.** It writes the same elements and classes from its components (React's
   `className`, Vue's `class`) and binds the state attributes (`aria-expanded`, `aria-pressed`, `aria-busy`,
   `aria-current`) from its own state, as a SwiftUI product passes `isExpanded:` or `.loading(_:)`. Wrappers for a
   framework, a `<Button variant="primary">` in React, are not westron's until a product needs them (rule 6), and
   would then be thin: markup with westron's classes, no look of their own.
4. **Rejected.**
   - *Web Components on Lit with shadow DOM.* The form and cross-root problems above; a runtime every page loads
     before it draws; a server-rendered page that wants its shadow roots before any script runs writes them as
     Declarative Shadow DOM, a `<template shadowrootmode>` in each component's markup
     ([MDN, Using shadow DOM, "Declaratively with HTML"](https://developer.mozilla.org/en-US/docs/Web/API/Web_components/Using_shadow_DOM),
     read 2026-12-06); and the styles inside a shadow root are out of a product's reach except through parts and
     custom properties.
   - *Custom elements in the light DOM* (Lit can render without a shadow root). It keeps forms and ARIA working but
     still needs a script to draw, for components that need none: of eleven contracts, one needs a refusal and two an
     optional toggle (point 1.2).
   - *A component library for one framework* (React). It serves one framework's products, not a static page, a
     prototype or the artifact's previews, and decisions/0001 keeps a shared contract, not a shared UI library.
   - *Utility classes* (Tailwind and the like). A screen written in utilities says which values it uses, not which
     component it is, so the handoff (point 5.3) could not read a component from it; and it would be a second
     vocabulary beside the tokens.

### 2. Names, tokens, themes and layers

1. **Where it lives: `platforms/web/`.** The tools stay Swift (decisions/0009): `tools/westron generate` writes every
   generated web file, with no Node build step (point 4.2 names what Node is for).
2. **The names come from the contracts** (rule 4), by one mapping that the generator, the parity check, the catalog
   and the handoff share:

   | Contract | On the web | Button | ListRow |
   |---|---|---|---|
   | The component id | the class `westron-<id>` on the component's outermost element | `class="westron-button"` | `class="westron-list-row"` |
   | A slot, or a part the CSS needs | an element inside with the class `westron-<id>__<slot or part>` | `westron-button__icon`, `westron-button__label` | `westron-list-row__action`, `__title`, `__subtitle`, `__leading`, `__trailing` |
   | An enum or tokens option | `data-<option in kebab-case>="<value as written>"` | `data-variant="primary" data-size="m" data-role="destructive"` | |
   | An icons option | `data-<option in kebab-case>="<registry name>"`, drawn as below: Icon's `data-glyph="tray"`, TextField's `data-leading-icon="magnifier"` | | |
   | A bool option | `data-<option>`, `true` when present and empty or `"true"`, `"false"` written out | `data-icon-only` | `data-guides="false"` |
   | An integer option | `data-<option>="<n>"`, and for an unbounded one the custom property `--westron-<id>-<option>` (below) | | `data-level="2" style="--westron-list-row-level: 2"` |
   | A state the element has | its pseudo-class: `:hover`, `:active`, `:focus-visible`, `:checked` | | |
   | Disabled | the native `disabled` attribute, matched as `:disabled`, where the element has one (`<button>`, `<input>`, `<textarea>`); otherwise `aria-disabled="true"` | `disabled` | `aria-disabled="true"` on a static row |
   | A state ARIA names | the ARIA attribute: loading `aria-busy`, expanded `aria-expanded`, a selectable chip's checked `aria-pressed`, selected `aria-current`, chosen `aria-selected` or `aria-checked` (#42) | `aria-busy="true"` | `aria-current="true"` |
   | Any other state | `data-<state in kebab-case>` | | `data-drop-target` |
   | Context a style reads (`reads`) | `data-<name>` on any ancestor | (Chip, Checkbox and IconTile read `category`) | `data-category="blue"` on the list |
   | Context a component sets (`context`) | `data-<id>-<name>` on the container | | `data-disclosure-aligns-leaves` |
   | A mark (`marks`) | `data-<id>-<mark>="<first parameter>"`, its other parameters `data-<id>-<mark>-<parameter>` | | `data-list-row-insertion="bottom" data-list-row-insertion-level="1"` |

   The rules the table leaves out:
   - *Defaults.* An absent option attribute means the contract's default, for every option type. An option with no
     default, every `variant` and every icons option of Icon and IconTile, is required: the check reports its absence
     (point 5.3), and the element draws only `westron.base`'s reset. An optional icons option (TextField's two)
     absent draws no glyph, as its contract says of none.
   - *Which element carries the class.* The component's outermost element carries `westron-<id>` and its options.
     Where the contract's base native element is not that element, it is a part, `westron-<id>__<part>`, which the
     contract's web block names: Disclosure's group is the outer element and its chevron, the native `<button>`, is
     `westron-disclosure__chevron`, beside its slots `__label` and `__content`; ListRow's row is the outer element
     and its action, the `<button>` or `<a>`, is `westron-list-row__action`. TextField follows its web block, "an `<input>`
     takes no children, so a field with a glyph is an element around it": without a glyph the field is the bare
     `<input>` or `<textarea>` with the class and the options; with one, the element around it carries them and the
     input inside is `westron-text-field__input`. Button, Checkbox and Chip are their native element itself.
   - *Integer options.* An integer has one source. Where the contract bounds it to a small range, the data attribute
     alone, and generated selectors set the custom property the CSS computes with, one per value. Where it is
     unbounded, the attribute and the custom property `--westron-<id>-<option>` both, because CSS cannot read an
     attribute as a number until a typed `attr()` is Baseline, and the check holds the two equal. ListRow's `level`
     and its insertion mark's `level` have a minimum of 0 and no maximum, so today both take the second form; a
     maximum in the contract would move them to the first. Whether `level` also sets `aria-level` is #42's, with the
     tree role (open point 8).
   - *How a glyph named by an icons option is drawn.* `icons.css` is generated from the registry: for each name a
     custom property holding the glyph's SVG as a data URI, and for each icons option of each contract, selectors
     from the option's attribute and value to that property (`[data-glyph="tray"]`,
     `.westron-text-field[data-leading-icon="magnifier"]`), with the registry's `default` glyph for a name the
     version does not know, as on Apple. westron's CSS draws the glyph as a `mask-image` over `currentColor` (point
     3.3), on the element itself where the component is the glyph (Icon), and otherwise on a pseudo-element of the
     element that carries the option: IconTile's `::before`, over its tile; TextField's `::before` at the start and
     `::after` at the end of the element around the input. A pseudo-element takes no press and is not in the
     accessibility tree, which is what all three contracts ask: Icon's label, when it has one, is on the element
     (`role="img"`, `aria-label`), IconTile's on the tile, and TextField's glyphs are decoration that never act ("a
     glyph that acts when it is pressed … is not this option"). So the product never writes a glyph's element for an
     option.
   - *A slot that holds an icon.* A slot is markup the product writes, an option is a value: Button's `icon` slot is
     the child `westron-button__icon`, and what it holds is an Icon, `<span class="westron-icon" data-glyph="tray"
     aria-hidden="true">`, as on Apple the slot holds the label's icon. The slot's element places and sizes it; the
     Icon draws the glyph by the rule above.

   Options become data attributes rather than classes so that the option's name and its value survive as written: a
   handoff reads `data-size="m"` as `size: .m` with no parsing, and the browser's `dataset` maps `data-icon-only` to
   `iconOnly`, the contract's name. A bool attribute can say `"false"`, which answers the conventions' open question 1
   for the web without forcing every bool option's default to `false`. Data attributes are not prefixed with
   `westron-`: they mean something only on an element with a westron class, and the short form is what agents write
   most reliably; a check knows each component's options, so a misspelt one is reported (point 5.3). A heading's level
   is the product's: a labelled Rule, or a ListRow's title that is one, is the native `<h2>`…`<h6>` the product
   chooses, with westron's class, and westron's CSS does not depend on the level (the conventions' "level decided in
   #40").
3. **`data-westron-*` attributes are annotations westron's stylesheet ignores, with one exception,
   `data-westron-state`, which it matches.** `data-westron-state="hover pressed"` forces states for the catalog, the
   snapshot matrix and a mockup's still frame, matched wherever the CSS matches the pseudo-class, as the prototype's
   `data-state` was; it draws, so a check must not treat it as inert. The others draw nothing: `data-westron-toggle`
   (point 1.2), which `westron.js` reads, and the handoff's annotations (point 5.3).
4. **Tokens are CSS custom properties `--westron-<token path joined with dashes>`**: `color.text.secondary` is
   `--westron-color-text-secondary`, `space.within-group` is `--westron-space-within-group`. Semantic tokens only:
   the primitives, the color ramps among them, are left out, as every platform generator leaves them (decisions/0010).
   They come from the same resolver; #39 writes them.
5. **Themes: the four of decisions/0010, by preference and by attribute.**
   - With no attribute, the person's settings choose: `color-scheme: light dark` and `light-dark()` for light and
     dark, and `@media (prefers-contrast: more)` for the high-contrast values.
   - `data-theme="light|dark|light-hc|dark-hc"` on any element sets both, for it and everything inside it: its
     `color-scheme`, which `light-dark()` follows, and its contrast set, so that an explicit theme overrides both
     preferences. The catalog, the snapshot matrix, the prototypes and the artifact's preview frame, which sets
     `<html data-theme="<first theme id>">` (point 5.1), all need it. The attribute is `data-theme`, unprefixed,
     because the artifact's frame writes exactly that name with the theme ids westron gives it.
   - Shadows switch with the theme as colors do (decisions/0013).
   - The forced colors of Windows draw the system's colors: westron keeps a transparent border where a fill marks an
     edge, so that every control keeps an outline there (the prototype's practice), and its focus ring is an outline,
     never a shadow (design-language/04, "Shadows").
6. **Cascade layers: `@layer westron.tokens, westron.base, westron.components;`**, sublayers of one layer `westron`.
   A product's unlayered styles win over every westron rule whatever their specificity, and a product with layers of
   its own places westron whole in its order, `@layer reset, westron, product;`. `westron.base` resets the native looks
   westron replaces (a button's fill, border and font, an input's `appearance`, an `<hr>`'s border), so "no value" in a
   binding draws nothing (the prototype's C10), and draws the focus ring (point 6.2).
7. **The browser baseline: Baseline widely available on the day of a release.** Baseline is a feature supported by
   the core browsers, Chrome, Edge, Firefox and Safari on desktop and mobile, and "widely available" is "30 months have
   passed since the newly interoperable date" ([web.dev/baseline](https://web.dev/baseline), read 2026-12-06). What
   westron uses, as of 2026-12-06 (the web-features explorer, each page read 2026-12-06):

   | Feature | Widely available since | First versions |
   |---|---|---|
   | [`light-dark()`](https://web-platform-dx.github.io/web-features-explorer/features/light-dark/) | 2026-11-13 | Chrome and Edge 123, Firefox 120, Safari and iOS Safari 17.5 |
   | [`:has()`](https://web-platform-dx.github.io/web-features-explorer/features/has/) | 2026-06-19 | Chrome and Edge 105, Firefox 121, Safari 15.4 |
   | [`linear()` easing](https://web-platform-dx.github.io/web-features-explorer/features/linear-easing/) | 2026-06-11 | Chrome 113, Firefox 112, Safari 17.2 |
   | [Masks](https://web-platform-dx.github.io/web-features-explorer/features/masks/) (`mask-image`) | 2026-06-07 | Chrome and Edge 120, Firefox 53, Safari 15.4 |
   | [`prefers-contrast`](https://web-platform-dx.github.io/web-features-explorer/features/prefers-contrast/) | 2024-11-30 | Chrome 96, Firefox 101, Safari 14.1 |
   | [Cascade layers](https://web-platform-dx.github.io/web-features-explorer/features/cascade-layers/) | 2024-09-14 | Chrome 99, Firefox 97, Safari 15.4 |

   So the floor today is Chrome and Edge 123, Firefox 121 and Safari 17.5, set by `light-dark()`. **How it relates to
   rule 8.** Rule 8 names Apple's OSes for SwiftUI; the web's floor is browsers. Safari 17.5 covers macOS 14 and
   iOS 17 from 17.5: Safari on iOS 17.0–17.4 has no `light-dark()`. There a token property holding it is still set,
   since a custom property takes any value, but a property that reads it through `var()` is "invalid at
   computed-value time" and behaves as `unset`, the inherited value for an inherited property and the initial one
   otherwise ([CSS Custom Properties, level 1](https://www.w3.org/TR/css-variables-1/), read 2026-12-06): a fill
   drawn transparent, text in the inherited color. #39 therefore also writes a fallback, the light theme's values
   under `@supports not (color: light-dark(#000, #fff))`, a condition true where the browser does not take that
   declaration ([MDN, @supports, "The not operator"](https://developer.mozilla.org/en-US/docs/Web/CSS/@supports),
   read 2026-12-06), so such a Safari draws westron in light rather than not at all; this costs one generated block
   and asks for no other feature. A feature that is not widely
   available, such as `prefers-reduced-transparency` (Chrome 119 only;
   [web-features](https://web-platform-dx.github.io/web-features-explorer/features/prefers-reduced-transparency/),
   read 2026-12-06), is used only as an enhancement whose absence still meets the contract, and the contract's
   `platforms.web` block says so.
8. **Two token questions for #39**, which the prototype raised and this decision answers as a proposal for #39 to
   take or change:
   - *Control heights by input* (the prototype's C8). The `platform` modifier has no `web` context, and a web page meets
     a mouse and a finger. The web output takes `size.control.*` and `size.target.minimum` from the `macos` context, a
     fine pointer, and the `ios` values under `@media (pointer: coarse)`, reading the two contexts that exist. This
     departs from decisions/0010, whose `platform` modifier has "`web`, `gnome`, `android` arrive with their phases"
     and whose consequences say "Adding a platform adds a context to `platform`": the web adds none for now. The
     reason is that the web has no values of its own to put in one; the page's pointer, not the platform, decides
     between the two sets that exist, and a `web` context would copy them.
     A `web` context is added when a web value differs from both, and decisions/0010 then holds again.
   - *Text sizes in `rem`* of 16 px, so that text follows the person's font size setting, the web's nearest to Dynamic
     Type (the prototype's practice, design-language/08); other lengths in `px`.

### 3. Distribution and files

1. **The stylesheets are files committed in the repository**, hand-written or generated, with the generated ones held
   by `tools/westron generate --check` as all generated code is. No npm package is published until a web product needs
   one (rule 6). Today a product copies `platforms/web/dist/` at a pinned commit, or links it at that commit from a
   CDN that serves GitHub files: jsDelivr serves "any GitHub release, commit, or branch", caches a commit's file for
   good and a branch's for 12 hours ([jsDelivr README](https://raw.githubusercontent.com/jsdelivr/jsdelivr/master/README.md),
   read 2026-12-06), so a product links a commit, never `main`.
2. **The layout of `platforms/web/`** (a proposal; #39 and #41 settle the paths as they land, and this list follows
   them):

   ```
   platforms/web/
     README.md                      how to use the library, run its checks, record its references
     src/base.css                   hand-written: the resets, the focus ring, the forced-state hooks
     src/components/<id>.css        hand-written, one file per contract
     src/westron.js                 hand-written: the behaviour of point 1.2
     generated/tokens.css           tokens/ through the resolver (#39); not edited by hand
     generated/icons.css            the icon registry's glyphs as masks (#42, Icon)
     dist/westron.css               generated: the layer order, then tokens, base, components and icons, concatenated
     dist/westron.js                generated: a copy of src/westron.js
     dist/fonts/                    Onest and Geist Mono as WOFF2, with their licenses (decisions/0011)
     catalog/                       the static catalog: index.html and one page per entry
     tests/                         Playwright: the snapshot matrix, the accessibility checks, the behaviour tests;
                                    the matrix's axes and cells generated from the contracts
     Snapshots/                     the matrix's references, PNGs in Git LFS, and the environment they were made in
     design-system/project/         the Design System artifact, generated (point 5.1)
     package.json, package-lock.json, .nvmrc   the test toolchain (point 4.2), never a dependency of dist/
   ```

   `dist/` is what a product takes. The fonts are converted from the static instances already cut for Apple
   (`platforms/apple/Sources/WestronUI/Fonts`, decisions/0011) to subset WOFF2 by a documented one-off command, as the
   instances were, and committed, not regenerated on each build.
3. **Icons as masks over `currentColor`** (#42 decides; recommended here). A glyph is `<span class="westron-icon"
   data-glyph="tray" aria-hidden="true"></span>`, the contract's option `glyph` as point 2.2 maps it, or with
   `role="img"` and `aria-label` when it has a label, drawn by `icons.css` as a `mask-image` of the glyph's SVG in a
   data URI over `background-color: currentColor`, at 1 em; the other icons options, IconTile's and TextField's, are
   drawn by the same masks on a pseudo-element (point 2.2, "How a glyph named by an icons option is drawn"). The
   markup names the glyph as SwiftUI's `Icon(.tray)` does, so a prototype and a handoff carry the registry's name,
   not a copied path; it works in a self-contained file and in the artifact's `bundle.css`. Under forced colors the
   glyph takes `CanvasText`. The contracts' provisional "inline SVG" changes with #42. The glyphs themselves are
   westron's own set, from Lucide (ISC) with Tabler (MIT) for its gaps, since the web has no platform set
   (decisions/0011, "Consequences"); the registry, `spec/icons/icons.yaml`, gains the web glyph of each name with #42.

### 4. Checks, and the second gate for the web

1. **What is checked.** Issue #41 builds these with Button; #42 extends them per component.
   - *A static catalog:* one HTML page per catalog entry, with the entry ids of the Apple catalog where an entry
     exists on both, so that the same id opens the same thing on every platform; a theme switch through `data-theme`.
   - *A snapshot matrix generated from the contracts:* the generator writes each contract's axes and cells, with the
     same combinations, sheets and sheet names as Apple's generated matrix (forbidden combinations left out, the
     supplements hand-written), and a hand-written cell per component draws one cell's markup, as Apple's
     `<Component>MatrixCell` does. It is rendered in the four themes and at a small and a large text size (the root
     font size, point 2.8), states forced through `data-westron-state`.
   - *Accessibility per catalog entry:* axe-core through `@axe-core/playwright` for the rules automation can check,
     which Playwright's own guide recommends while saying "automated testing cannot detect all types of WCAG
     violations" ([Playwright, accessibility testing](https://playwright.dev/docs/accessibility-testing), read
     2026-12-06); and the contract's accessibility block held by ARIA snapshots, `toMatchAriaSnapshot()`, which record
     roles, names and the attributes "checked, disabled, expanded, invalid, level, pressed, or selected"
     ([Playwright, ARIA snapshots](https://playwright.dev/docs/aria-snapshots), read 2026-12-06), as Apple's behaviour
     tests hold its traits. A snapshot records neither `aria-busy` nor `aria-current`, so Button's loading and
     ListRow's selected are held by plain assertions on the attribute (`toHaveAttribute`). Each runs in the four
     themes; `page.emulateMedia` sets `colorScheme`, `contrast` (since 1.51), `reducedMotion` and `forcedColors`
     ([Playwright, page.emulateMedia](https://playwright.dev/docs/api/class-page#page-emulate-media), read 2026-12-06).
     The contrast of token pairs stays `tools/westron tokens contrast`'s.
   - *Behaviour:* keyboard and pointer tests per component, the loading refusal and the toggles of `westron.js`
     among them.
   - *The raw-values lint for CSS* (decisions/0019, point 2.7): a rule set for `.css` in `WestronLint`, raw hex, `px`
     and `rem` outside `var(--westron-…)`, with the marker `/* westron-lint: allow <reason> */`; westron's
     `westron-lint.json` lists `platforms/web/src`. Rule 2 then holds on the web as on Apple.
2. **The toolchain for the tests: Node and Playwright, pinned, for development only.** Node is for running the tests
   and nothing else: `platforms/web/package.json` is private, has only `devDependencies` at exact versions
   (`@playwright/test`, `@axe-core/playwright`), with its `package-lock.json`, and `.nvmrc` names the Node line.
   `dist/` never needs Node. The line is an LTS one: Node 26 has been LTS since 2026-10-28, and Node 25 reached its
   end of life on 2026-06-01 ([nodejs/Release, schedule.json](https://raw.githubusercontent.com/nodejs/Release/main/schedule.json),
   read 2026-12-06), its last release v25.9.0 of 2026-04-01
   ([Node.js 25 changelog](https://raw.githubusercontent.com/nodejs/node/main/doc/changelogs/CHANGELOG_V25.md), read
   2026-12-06); so the v25.2.1 on this Mac is not the pinned line, and #41 pins Node 26. #41 pins the Playwright
   release current then: on 2026-12-06 npm's `latest` for `@playwright/test` is 1.65.2, published 2026-12-01
   ([npm registry](https://registry.npmjs.org/@playwright/test), read 2026-12-06). AGENTS.md's "Toolchain: Xcode from `.xcode-version`; nothing else" becomes, with #41, "and for the web's
   tests, Node from `platforms/web/.nvmrc` with the locked packages"; decisions/0009's "Node has no reason left to be
   in the repository" stays true of the tools, which remain Swift. Installing Node, the packages and Playwright's
   browsers on a machine is a step of #41's README, done by the person, not by an agent's check.
3. **Where references are recorded: on the CI runner only**, as on Apple (decisions/0008: compare only renders from
   one environment). The web job runs on Linux, in Playwright's container image pinned to the same version as the
   package, `mcr.microsoft.com/playwright:v<version>-noble`; Playwright says to "always pin your Docker image to a
   specific version" and the image holds "the Playwright browsers and browser system dependencies"
   ([Playwright, Docker](https://playwright.dev/docs/docker), read 2026-12-06). The references are PNGs in Git LFS
   under `platforms/web/Snapshots/`, beside the environment they were made in (the image, Playwright's version and
   its browsers' builds), as `platforms/apple/Snapshots/` holds them, and recorded by the same workflow,
   `snapshot-references.yml`, through a web leg. Locally a person or an agent renders before and after a change and
   compares the two, as on Apple; a local render is never compared with the references.
4. **Browsers: references in Chromium and WebKit; Firefox runs the functional checks.**
   - *Chromium* is the engine of Chrome, Edge and most Android browsers.
   - *WebKit* is Safari's and, by App Store guideline 2.5.6, every iOS browser's, except where an entitlement allows
     another engine in the EU and Japan ([App Store Review Guidelines](https://developer.apple.com/app-store/review/guidelines/),
     read 2026-12-06): the pilot's people are on Apple's devices first. Playwright's WebKit is "derived from the
     latest WebKit main branch sources" and is not Safari, and its Linux build differs from the Mac's
     ([Playwright, browsers](https://playwright.dev/docs/browsers), read 2026-12-06), so the references show the
     engine, not Safari; a release is looked at in Safari on the Mac by hand.
   - *Firefox* runs the accessibility, ARIA snapshot and behaviour tests, which catch an engine's differences in
     behaviour, with no picture references: each engine's references are re-recorded with every Playwright update,
     whose browsers change, and a third set would add a third column of pictures to every review for the engine with
     the smallest share. If a Firefox-only look bug reaches a product, its references are added then.
5. **The second gate for the web** (decisions/0005): the CI job `snapshots` gains a web leg beside macOS and iOS,
   with the same report, what changed against the references and the full page of the render, as the artifacts
   `snapshot-diff-web` and `snapshot-matrix-web` and the job summary; the catalog is uploaded as a static site beside
   them, so the owner can open the pages in his own browser. The owner reviews that matrix for each component, as for
   Apple.

### 5. The design channel

decisions/0016, point 2, names it; the owner's word of 2026-12-06 moves it into phase 6. One library serves both of
its parts: the Design System artifact and the prototypes draw with the same `westron.css`.

1. **The Design System artifact in Claude, generated from the sources.** `tools/westron generate` writes
   `platforms/web/design-system/project/` in the artifact type's file format, and the coordinating agent or the owner
   publishes it, private to the owner at first. Facts about the type as of 2026-12-06, from its instructions, which
   the generator takes as its contract:
   - *`project/README.md`*, the brand book, which every reading agent reads first. It is generated from a hand-written
     source beside the generator, as `SKILL.md` stands over the generated context, with names held to the sources as
     `product-agents.md`'s are (decisions/0019, point 1.3). It says: use westron's classes and tokens only, never a
     look of the page's own for something a westron component draws; component names are the contract ids
     (`westron-list-row`), options and states as point 2.2 maps them; tokens by their `--westron-` names; the patterns
     and when each applies; and how a prototype is handed off (point 5.3).
   - *Further `*.md` sections*, at most 24: the design-language chapters 00–09, the five patterns of `spec/patterns/`,
     the handoff contract, the icon table and the motion tokens (below), 18 in all today; the generator fails past
     24.
   - *`tokens.json`*, not DTCG: the browsable table, generated from the same resolution as `tokens.css`. Its names
     are westron's CSS names without the two dashes, `westron-color-text-secondary`, so that the page's own compiled
     `tokens.css`, which defines `--<name>`, defines exactly westron's properties with the same values, and an agent
     that copies a name from the table writes the name a product has. Today's semantic tokens fit its limits: 162
     colors in four themes (at most 600 and 8 themes), 18 spacing, 13 radius, 4 stroke, 2 opacity, 3 shadow and 4
     size tokens (at most 60 a family, 12 families), the 17 text roles as `type.groups`, and the longest name, 46
     characters, under the 64 allowed; the generator checks the limits and the name pattern. The type has no motion
     family, so the eight motion tokens live in `bundle.css` and in a section of their own. The page's `tokens.css`
     is unlayered and so wins over westron's `westron.tokens` layer, which is harmless only because the values are
     identical; a test holds them identical.
   - *`components/bundle.css`*, at most 2 MB: `dist/westron.css` as it is, westron's `tokens.css` included, following
     the same `[data-theme]` switch the frame sets. *`components/bundle.js`*: `dist/westron.js`, one classic script,
     so that a preview's disclosure folds.
   - *`components/<Comp>/README.md` and `preview.html`*, one per component, `<Comp>` the contract id in UpperCamelCase,
     an ASCII identifier (`ListRow`, `TextField`, `IconTile`); the README's first sentence is the contract's summary,
     then its options, states, accessibility and its web markup, from the same source as the plugin's card. The
     preview's first line is `<!-- @dsCard group="<group>" height=<n> -->`, then a small document rendering the
     component in a few states, its markup taken from the web catalog's page for the component, not written again, so
     that what the preview shows is what the snapshot matrix checks (decisions/0016, point 3, rejected a second
     rendering). Proposed groups: Actions (Button, Chip), Inputs (TextField, Checkbox), Lists (ListRow, Disclosure),
     Content (Text, Icon, IconTile, Rule, Surface); `components/Cover/preview.html` is the cover.
   - *`fonts/<file>`* the WOFF2 files of point 3.2, listed in `tokens.json`'s `type.fonts`; *`assets/Icons/<name>.svg`*
     the glyphs.
   - *`design-system.json`*, the index, written last, with its marker `createdOnFiles`.
   - *Held true* by `tools/westron generate --check`, and its previews rendered in the four themes by the web tests,
     so that a broken preview fails CI before it is published.
2. **Prototypes and mockups.** Two ways, one library:
   - *In Claude*, a Design artifact that reads the Design System artifact, which the person starts there.
   - *In Claude Code*, a skill of the plugin `plugins/westron/` that writes a prototype as one self-contained HTML file
     with westron's stylesheet, script and the fonts it uses inlined, which opens in any browser and can be published
     as an artifact. The plugin copies `dist/` into the skill's directory, since an installed plugin is its directory
     copied (decisions/0016, open point 1 as built).
   A prototype is an exploration and a reference, not a source of truth: it has no version history, and what it
   decides is captured back in the repository, as a contract, a pattern or a product's own decision (the research,
   section 3).
3. **The handoff to an agent that implements on a platform.** Because the web library's names are the contracts' ids,
   option names and values (point 2.2), a prototype's markup is a machine-readable statement of which westron
   components, options, states, tokens and patterns a screen uses. A prototype can be handed off when:
   - every component in it is westron's, written as point 2.2 maps it: class `westron-<id>`, options as data
     attributes, states as pseudo-classes, ARIA or `data-<state>`, slots as `westron-<id>__<slot>`; nothing redraws or
     imitates a westron component;
   - every value in its own CSS, the layout around the components, is a token, `var(--westron-…)`, and a deliberate
     raw value carries `/* westron-lint: allow <reason> */`, the marker of decisions/0019;
   - it is annotated with `data-westron-*` attributes, which the stylesheet ignores (all but `data-westron-state`,
     which forces a state and so draws, point 2.3):
     - `data-westron-screen="<name>"` on each screen's root, one section per screen and per state of a screen
       (`data-westron-screen-state="empty|loading|error"`);
     - `data-westron-to="<screen>"` on a link or a button that navigates, the target screen's root saying how it is
       presented;
     - `data-westron-system="navigation-bar|toolbar|tab-bar|sidebar|sheet|popover|alert|menu|context-menu|search|swipe-actions"`
       on what the platform's system draws, which the prototype draws as a plain stand-in and the platform agent
       writes as the system's container (decisions/0014; the skill's rule 4);
     - `data-westron-pattern="<pattern id>"` on the root of a pattern's instance;
     - `data-westron-product="<name>"` on a composition of the product's own, built inside from westron's components
       (decisions/0014);
     - `data-westron-gap="<what is missing>"` where westron lacks something, which becomes an issue draft, as the
       skill's "When westron lacks something" says;
   - what markup cannot say, a gesture, an animation's intent, data rules, is written in `<aside data-westron-notes>`.
   Annotations are data attributes rather than classes because they describe and draw nothing; the components are
   written with the classes that draw them, so the statement and the picture cannot drift apart. The implementing
   agent, with the westron skill, reads the prototype screen by screen: each `westron-<id>` to its card,
   `context/components/<id>.md`, and the call its platform gives (`data-variant="primary" data-size="m"` to
   `.buttonStyle(.primary, size: .m)`, `aria-busy="true"` to `.loading(true)`); each token to its accessor; each
   pattern to `context/patterns/<id>.md`; each system part to the platform's container; each product part to a
   product view composed from westron; each gap to an issue draft; anything it cannot map, said in its answer. It
   then runs the platform's own checks and compares a screenshot with the prototype's render by eye, not by pixels.
   What the generated context gains for this, as work items of the second new issue (point 6): a web section in each
   card with its markup, and a table from each web attribute to the platform's argument, generated from the contract;
   the `--westron-` name beside each token in the token pages; a handoff section in `SKILL.md`, or a skill of its own,
   with the steps above; and a check of a prototype against the contracts (open point 6).
4. **Rejected.**
   - *Figma or another canvas as the source.* The research (section 3) favours code-first truth for a team without a
     designer; Code Connect is upkeep for one person, and the platform agents would read a second vocabulary.
   - *The standalone Claude Design project through `/design-sync`.* It closes by 2026-12-14 (decisions/0016,
     "Context"); Claude Design lives in Claude, where the Design System artifact is what it reads.
   - *An MCP server* for the design channel: decisions/0016, point 1, holds; files serve it.

### 6. Order of the phase, focus rings, and the issues

1. **Order.** #40, this decision; #39, the tokens; #41, Button, the catalog, the snapshot matrix and CI, with the
   glyph mechanism of point 3.3 for the glyphs Button's catalog draws; #42, the other ten components, with #156; then
   two new issues, "Design System artifact generated from the web library" and "Prototypes and the handoff to a
   platform agent"; then #36, documentation, whose site takes the web catalog's pages. One pull request per issue
   (decisions/0005). Each contract's `platforms.web` block is rewritten with its component and approved by the
   coordinating agent under the delegation, pending the owner's confirmation; the snapshot matrix of each passes the
   second gate in the web leg (point 4.5).
2. **The focus ring on the web: a proposal, which #156's pull request decides, its token names included.** The
   browser's own ring differs between engines and the contracts already bind westron's on the web; the prototype
   measured the ring without an offset at 1.13–1.48:1 against a primary fill. The proposal: the ring becomes one set of
   three semantic tokens, which every focusable westron element draws from one rule in `westron.base`,
   `:focus-visible` with `outline` and `outline-offset`:
   - `color.border.focus`, which exists;
   - `stroke.focus`, the ring's width, an alias of `stroke.thick` (2 px);
   - `space.focus-offset`, the gap between the control's edge and the ring, an alias of `space.25` (2 px), as the
     prototype's offset of `stroke.thick`'s 2 px put it on the canvas.
   What it does to the approved bindings, recommended as part of the proposal (a contract change, gate 1, in #156's
   pull request): Button, Checkbox, Chip and Disclosure bind `focusRing.color: color.border.focus` and
   `focusRing.width: stroke.thick`, which the shared rule draws exactly; their bindings go, and each web block says
   it draws the shared ring, so that the contracts do not repeat one value that could drift. TextField's framed
   field differs, its ring at offset 0 so that it touches the field's edge: it keeps its bindings, its width
   re-pointed to `stroke.focus`, and its web block keeps the offset of 0. Apple is untouched: the focusRing bindings
   do not apply there (the system draws its rings). Two departures, stated:
   - from ListRow's provisional web block, ":hover, :active and :focus-visible are the native element's", read as the
     browser's own ring: ListRow, which binds no ring, takes the shared one, which is what #156 asks;
   - from the prototype's C1, a `focusRing.offset` in each contract: one offset token instead, because every ring but
     TextField's sits on the same ground, the canvas outside the control, which its contrast is declared against.

### Open points

1. **The selectable Chip on the web**: a `<button aria-pressed>`, a toggle button as on Apple, whose state the page or
   `westron.js` flips; or an `<input type="checkbox">`, native in state, keyboard and form value, announced as a
   checkbox. #42 decides with the Chip contract's web block.
2. **A floating secondary Button on the web**: `backdrop-filter` over content, opaque under `prefers-contrast: more`
   and where `prefers-reduced-transparency` is not supported, or the opaque surface everywhere (Button's web block);
   #41.
3. **ListRow's chosen**: `aria-selected` in a listbox or `aria-checked` in a radio group (its web block); #42.
4. **The lint for a web product** (decisions/0019, point 2.7): westron's own CSS takes `WestronLint`'s CSS rules now;
   whether a web product runs the Swift executable or a tool of its own ecosystem waits for a web product (rule 6).
5. **The artifact's open format questions**: whether `tokens.json`'s shadow family takes a value per theme, what its
   `version` holds while westron has no tags, and whether the artifact is published from `main` after each change or
   at releases; the first new issue settles them against the type's instructions.
6. **The check of a prototype**: a script that runs in any browser, generated from the contracts, which lists every
   unknown class, option, value, token, pattern or annotation in a prototype, needs no toolchain in a product and can
   run in westron's Playwright tests; or a command of `tools/westron`, which would need an HTML parser the tools lack
   (decisions/0009 keeps them on Foundation and a few pinned libraries). The second new issue decides.
7. **The order of the artifact**: the coordinator's order puts it after #42; its generator reads the same sources and
   could be built beside #42 and published once the eleven components are there.
8. **ListRow's tree role**: its web block names `role="tree"`, `treeitem` and `aria-level` for a tree, and a tree
   needs arrow-key navigation, which HTML lacks, while point 1.2 finds that ListRow needs no script. #42 decides
   whether the tree role survives, with `westron.js` gaining the tree's keyboard, or the rows stay a list of buttons
   whose nesting the level draws and their names or descriptions say.
9. **A product's own reset**: a reset such as normalize.css written unlayered wins over every westron layer and
   overrides westron's look (point 2.6). `platforms/web/README.md` (#41) tells a product to put its reset in a layer
   before westron's, `@layer reset, westron, product;`, and the catalog's tests include such a reset to hold it.

## Consequences

- decisions/0002's web row is settled (its note of 2026-12-06): styles on native elements, with CSS custom
  properties; Lit and custom elements are rejected.
- spec/conventions.md's web column is read through this decision until #41 and #42 rewrite it: wherever a cell
  differs from point 2.2, point 2.2 holds, such as a cell that names a custom element, a namespace or a choice
  "decided in #40", the size row's "a `size` attribute (`size="m"`) or a class" and the bool row's "an absent
  attribute is `false`".
- The contracts' `platforms.web` blocks are rewritten with their components; Button's records the loading refusal of
  `westron.js`, Disclosure's its opt-in toggle, Icon's the mask.
- `platforms/web/` appears, with a Node toolchain for its tests only; AGENTS.md's toolchain line, its table of paths
  and its commands change with #41. The repository's CI gains a Linux web job, and `snapshots` and
  `snapshot-references.yml` a web leg; the Mac jobs are unaffected by a web-only change once `ci-scope.sh` places
  `platforms/web/`.
- Git LFS gains the web references, two engines' worth; Apple's 2,523 references take 9.9 MB today.
- The token set gains `stroke.focus` and `space.focus-offset` if #156 takes the proposal of point 6.2, and #39 is
  asked to add the `@supports` fallback and the input-dependent control heights of points 2.7 and 2.8.
- The icon registry gains a web glyph per name, and westron's own glyphs are drawn for the web (decisions/0011,
  "Consequences", which already expected it).
- The plugin gains a prototype skill and a handoff section, and its cards a web section; the plugin's bundle grows by
  a copy of `dist/`.
- The design channel of decisions/0016 is no longer "after phase 6" but its last part, before #36.

## Note of 2026-12-06: the web's CI (#41)

The checks of point 4 run on CI as written, with these departures, accepted by the coordinating agent under the
owner's standing permission of 2026-12-06 (CLAUDE.md), pending the owner's confirmation:

1. **A job `web` of its own, not a leg of `snapshots`** (point 4.5). `snapshots` runs on macOS runners, and its legs
   share its matrix, its scope and its timeout; the web needs a Linux runner in Playwright's container image, runs its
   functional tests before the render, and takes about 5 minutes against the Mac legs' 20. So `ci.yml` has a job
   `web`, decided by `mac-scope` through an output `web` of `tools/apple/ci-scope.sh`, and a web-only change starts no
   Mac job. The review surface is the one point 4.5 names: the artifacts `snapshot-matrix-web` and `snapshot-diff-web`
   and the job summary, the catalog beside them as `catalog-web`. The second gate's reviewer opens the job `web`
   rather than a third leg of `snapshots`.
2. **Recording by a label of its own too.** `snapshot-references.yml`'s web leg (point 4.3) runs for the label
   `record-snapshots`, before Apple's job, and alone for the label `record-snapshots-web` or a dispatch with
   `-f platforms=web`, so that recording the web's references starts no Mac runner.
3. **The references stay out of a plain clone**, as Apple's: `.lfsconfig` excludes `platforms/web/Snapshots/**`, and
   the jobs that need them pull them.
4. **The image's Node, not `actions/setup-node`.** Playwright's v1.65.2 image ships Node 26, the line `.nvmrc` pins
   (point 4.2); the job checks that the two agree instead of installing a second Node, and a Playwright update whose
   image moves to another line fails there until `.nvmrc` follows.
5. **The environment beside the references** holds the image, the system and Playwright's version, not the browsers'
   builds point 4.3 lists: the builds follow from the version, which pins them, and the image from the version too
   (`tools/check.sh web-image` holds the workflows' image to `package.json`'s pin).

## Note of 2026-12-06: open point 5, the artifact's format, as built

The first new issue, #272, built the Design System artifact's tree (`platforms/web/design-system/`) and settles open
point 5 against the type's instructions:

- **Shadow per theme.** `tokens.json`'s `shadow` family takes a value per theme, as its colors do, which the type's
  grammar allows; westron's `shadow.raised` is `none` in the dark themes, where a raised card is lighter instead.
- **`version`.** `tokens.json` has none. The type's grammar names no `version` key (another top-level key is kept with
  a note), and the tree is generated deterministically from the sources so that `generate --check` holds it: a commit
  or a date written into it would change with every generation. What was published from which commit goes into the
  index's `lastChange` at publication instead (`via`, such as `westron@<commit>`), which the publisher sets and the
  generator does not (`platforms/web/design-system/README.md`, "Publishing").
- **Published from `main`** while westron has no tags, on the commit the coordinator or the owner chooses
  (`platforms/web/design-system/README.md`, "Publishing", step 1); whether it moves to releases once there are tags is
  decided then.

Three departures from point 5.1 as written, recorded:

- The control heights and the hit target, `size.control.*` and `size.target.minimum`, are not in `tokens.json`: they
  follow the pointer under `@media (pointer: coarse)`, and a value in the page's unlayered `tokens.css` would pin one
  pointer's. `components/bundle.css` declares them, and the brand book lists them in a table.
- Motion is not in `tokens.json`, which has no motion family; `bundle.css` declares it and the section "Motion" lists
  it, as point 5.1 foresaw.
- "The values are identical" holds per theme, where `data-theme` is set. Where none is, the page's `tokens.css` holds
  the first theme's values, `light`, on `:root` and wins over the layer `westron.tokens`, which would follow the
  person's setting, while `color-scheme: light dark` still lets the browser draw its own parts dark. So a Design
  artifact or a prototype built on westron always sets `data-theme` on its root; the brand book and the handoff
  section say so, and `platforms/web/tests/design-system.spec.mjs` records the unset case. The body above is
  unchanged.

## Note of 2026-12-06: prototypes and their handoff (#273)

#273 builds point 5.2's skill and point 5.3's handoff; the format is `spec/prototypes/README.md`. Its implementer
made these choices, which the coordinating agent reviewed and merged as pull request #280 on 2026-12-06 under the
owner's standing permission of 2026-12-06 (CLAUDE.md), pending the owner's confirmation:

1. **Open point 6 is settled: a command of `tools/westron`**, `prototype check` and `prototype describe`, not a
   browser script. The command reads the contracts, the cards of the agent context, the web library, the icon
   registry, the tokens and the patterns in one process, and prints a brief whose option spellings come from the same
   mapping as the Design System's table "On the platforms" (`ComponentCard.swiftUISpelling`), which a browser script
   would have to generate again. The HTML parser the open point feared is a small reader of a strict subset, written
   in Foundation (decisions/0009 holds: no new dependency). The cost the open point named stays, and is larger than
   "a Swift product has it": the command runs from a clone of westron, and the clone a product has is SwiftPM's
   `.build/checkouts/westron/` only for a package built from the command line; an Xcode project keeps its checkouts
   in DerivedData, and a local path dependency has none. It needs exactly the Xcode of westron's `.xcode-version`,
   and its first run builds the tools with the network, about a minute and a gigabyte cold: the cost decisions/0019,
   point 3(a), measured when it rejected the same executable as a product's lint. The skills therefore say plainly
   when the check or the brief did not run, and read the format, which the plugin ships, by hand. A browser script
   stays possible later, generated from the same sources.
2. **The record is the markup and its `data-westron-*` attributes, not a manifest** (point 5.3 as written): they sit
   on the elements they describe, so the statement cannot drift from the picture; the stylesheet ignores them; a
   manifest would repeat the markup in a file nothing keeps true. Two annotations are filled in: a stand-in for what
   westron lacks says, visibly, "Not a westron component yet", which the check requires of every
   `data-westron-gap`, and a component not yet on the web is the gap `<id>: not on the web yet`; and
   `data-westron-system` on a screen's root says how the screen is presented.
3. **Departure from point 5.2: the library is linked, not inlined.** A prototype is one HTML file beside a copy of
   `dist/` (`westron/westron.css`, `westron/westron.js`, the fonts), which the generator `prototype-skill-library`
   writes into `plugins/westron/skills/prototype/westron/` and the skill copies next to the page. The check reads one
   page and holds the link to `westron.css`; inlining the stylesheet, the script and the fonts into one file for
   publishing as an artifact is left to when a prototype is first published, and the check would then accept the
   inlined copy.
4. **Text is a plain element with a text role's five tokens**, not a gap, though Text is not on the web: the role is
   a token, and the brief names it with its Swift spelling, `.textRole(.heading.medium)`.
5. **Themes are copies of a screen side by side**, each root with its own `data-theme`; the check requires the
   copies to draw the same, and the brief names the screen once with the themes it is drawn in. The page's `<html>`
   carries a `data-theme` too, always (the artifact's rule that every mockup sets one, #272): a frame with its own
   copy of the tokens otherwise draws light.
6. **Not built from point 5.3's work items**: the web section of each card, the `--westron-` names in the token
   pages and a handoff section in `SKILL.md` (a skill of its own, `westron:implement-prototype`, takes its place).
   The brief names each token's custom property and Swift member instead, for the tokens a prototype uses.
7. **What the skills read ships with the plugin.** A product has no `spec/` and no Design System tree, so the
   generator `prototype-skill-library` also writes `plugins/westron/skills/prototype/reference/`: the format, its
   worked example and brief, the Design System's web markup of each component the stylesheet draws, and the list of
   those components, generated, so that no skill names them by hand.
8. **What may stand in a screen besides westron's components** is held, not only said: a native control or picture
   (`input`, `button`, `a href`, `img` and the rest of the format's list) only inside a gap, a system part or a part
   of the product's own, and no rule of the page's own that could select a westron component, by any selector, sets
   more than placement. The brief lists what it cannot name as "not read" instead of dropping it.

## Note of 2026-12-06: what the implementation found

Building #39, #41 and #273 showed five places where the body above says less, or other, than what was built. Each was
checked against the generated `platforms/web/generated/tokens.css`, `platforms/web/README.md` and
`platforms/web/tests/`. The body above is unchanged.

1. **The fallback without `light-dark()` is wider than point 2.7 says.** Point 2.7 gives such a browser the light
   theme's values. The block under `@supports not (color: light-dark(#000, #fff))` also holds the light high-contrast
   values under `@media (prefers-contrast: more)`, and the four `[data-theme]` blocks, each declaring every color that
   differs between themes, so on Safari 17.0 to 17.4 a page or an island with `data-theme="dark"` is dark and themes
   nest there too; only the system's dark is not followed (`platforms/web/README.md`, "Themes", point 4).
2. **Letter spacing is in `em` of the role's size, not in `px`** (point 2.8, "other lengths in `px`"): a token's
   `-0.34px` on a 34 px heading is `-0.01em`, so the tracking scales with the text as decisions/0013 means it
   (`platforms/web/README.md`, "Text").
3. **The floor's Firefox comes from `:has()`, not from `light-dark()`** (point 2.7): its table gives `light-dark()`
   Firefox 120 and `:has()` Firefox 121, so the floor "Chrome and Edge 123, Firefox 121 and Safari 17.5" is set by
   `light-dark()` in Chrome, Edge and Safari, and by `:has()` in Firefox.
4. **In the tests, WebKit moves focus by Tab only with Alt.** Playwright's WebKit, like Safari, moves Tab only between
   text fields unless "Press Tab to highlight each item" is on, so the keyboard tests press `Alt+Tab` there and `Tab`
   in Chromium and Firefox (`platforms/web/tests/button.spec.mjs`).
5. **A gap is one of two kinds**, which refines point 5.3, where every `data-westron-gap` becomes an issue draft. A
   gap that names a contract, `<id>: not on the web yet`, is westron's component, missing only on the web (the
   example's `icon-tile`, `IconTile` on Apple, which the empty-state pattern prescribes): the platform agent builds it
   with that component from its card, its options, which the stand-in cannot show, from the prototype's notes or
   asked, and never from the stand-in's parts. Only a gap that names no contract is a component westron does not
   have, a question to the person and an issue draft. The handoff format (`spec/prototypes/README.md`), the brief
   `tools/westron prototype describe` prints, the Design System's handoff section and the skill
   `westron:implement-prototype` say so.

## Note of 2026-12-06: the owner's confirmations

On 2026-12-06 the owner confirmed, on the coordinating agent's recommendation, what the coordinating agent had
accepted under the owner's standing permission in phase 6 so far. The body and the notes above, and the other
decisions' notes named below, are unchanged; where they say "pending the owner's confirmation" of these, read
"confirmed by the owner on 2026-12-06":

1. **This decision**, accepted by the coordinating agent (the status at its head), and its acceptance as the web row
   of decisions/0002 (its "Note of 2026-12-06": Web Components and custom elements rejected, styles on native
   elements).
2. **Button's `platforms.web` block** (`spec/components/button/button.spec.yaml`), approved by the coordinating agent
   with #41 (point 6.1). With it the owner confirmed that the web Button's label stays at label.font's size at every
   pointer, 15 px at m, also at the control heights a fine pointer gives, which are macOS's, though macOS draws the
   system's text style there, 11 pt: under a mouse the web's button is wider and its text larger than macOS's, and
   equal to iOS's. The block already records the difference; the contract does not change.
3. **The web's snapshot references** (`platforms/web/Snapshots/`), recorded on the CI runner and accepted at the second
   gate in the job `web` (point 4.5, the note on the web's CI above): 432 pictures in Chromium and WebKit.
4. **The departures of the note on the web's CI (#41)** above, its points 1 to 5: the job `web` of its own, recording
   by the label `record-snapshots-web` too, the references out of a plain clone, the image's Node, and the
   environment beside the references.
5. **The choices of the note on prototypes and their handoff (#273)** above, its points 1 to 8, among them the
   departure from point 5.2 (the library linked, not inlined); and the assumption of its worked example
   (`spec/prototypes/examples/lists-empty.html` and its brief) that the bar's "+" opens a menu, so that the empty
   state gives one action, New list.
6. **The other dated notes above**: open point 5, the artifact's format, as built, with its three departures from
   point 5.1, and what the implementation found.
7. **The choices of the raw-values lint's rules for CSS**, recorded in decisions/0019, "Note of 2026-12-06: the rules
   for CSS": `transparent`, `currentColor`, and `50%` and `100%` and their negatives outside `color-mix()` are not
   raw; a system color is raw outside a `@media` block that holds only under forced colors; the numbers in
   `font-feature-settings` are not checked; and JavaScript is not linted (`westron.js` is skipped). That note does
   not mark them pending; this records the owner's confirmation of them.

The web's icon set, which point 3.3 leaves to #42, is the owner's decision of the same day, recorded in
decisions/0011, "Note of 2026-12-06: the web's icon set".

## Note of 2026-12-06: Text and Icon on the web

#42's first piece brought Text and Icon to the web, and the generators' groundwork for the components after them. It
made the choices below, which the body above leaves open or does not foresee. Each is accepted under the owner's
standing permission of 2026-12-06, pending the owner's confirmation. The body and the notes above are unchanged.

1. **Text sets a role's five parts and resets the margins.** Point 1.1 puts Text's class on the product's own
   element, and point 2.2 maps its tokens option to `data-role="heading.medium"`. The role sets the family, the size,
   the weight, the line height and the letter spacing of its token, and no color: the element keeps the color it
   inherits, as Apple's `.textRole(_:)` sets no color. The class also sets the element's margins to 0, since Apple's
   Text has none, and the product spaces its text with the space tokens. Without a role, the element keeps the font it
   inherits. The line height is the token's, where Apple draws the font's own, because CSS's `normal` differs between
   browsers (`spec/components/text/text.spec.yaml`, `platforms.web`).
2. **Icon's scale is 0.8 em and 1.29 em.** Point 3.3 draws a glyph at 1 em, and the contract's `scale` is
   `data-scale`, small or large (medium when absent). The factors are SF Symbols' image scales, measured on Apple's
   references, `platforms/apple/Snapshots/`, as the ratio of a glyph's width at small and at large to its width at
   medium.
3. **An inline Icon is centred on the text's capitals.** Its box is centred on the middle of the capital letters,
   `vertical-align: calc(0.5cap - <its size> / 2)`, as an SF Symbol sits beside text. A flex or grid item ignores
   `vertical-align`, so in Button's icon slot the grid places it and Button draws exactly as before; the compare of the
   matrix before and after found its 432 pictures equal. What sits on the line is the box, not the drawing: a glyph
   drawn high or low in its 24-unit box sits that much higher or lower than its SF Symbol.
4. **Point 3.3's masks are taken as #42's decision.** As point 3.3 recommends, `icons.css` draws the glyph, and
   `src/components/icon.css` adds the scale and the alignment. The glyph's weight is the set's fixed stroke, which
   does not follow the role around it. Icon's `platforms.web` block records it as a difference from Apple.
5. **Button's glyph is settled.** Button's `platforms.web` block said #42 would decide its glyph's baseline and
   weight. With Icon, both are recorded differences, not open work: the slot puts the glyph's box on the label's first
   baseline, and its weight does not follow `icon.font`.
6. **The catalog has a row axis, as Apple's matrix does.** A contract with an icons option and no states runs the
   registry's names down the rows: Icon's sheets are `all_rows-1` to `all_rows-6`, with scale as the columns. Any
   other contract keeps rest and each state alone as its rows. On a contract with a row axis, a supplement may give
   rows of its own, values of that axis, drawn on one page, `<supplement>_<sheet>`, with the sheet's `_rows-N`
   dropped; on a contract without one, whose rows are rest and its states, the generator refuses a supplement with
   rows of its own. Icon's two are Apple's: `beside-text`, the icon in four text roles, and `color-roles`, in five
   colors of its context. A supplement may also add a note to its page.
7. **Point 4 of the note on prototypes is superseded.** That point wrote text as a plain element with a role's five
   tokens, because Text was not on the web. Text is on the web now, so a prototype writes Text, `class="westron-text"`
   with `data-role`, or the five parts in a rule of its own. `tools/westron prototype check` holds `data-role` to the
   typography tokens, and reports a Text without one: the role has no default (point 2.2, "Defaults").
8. **`check.sh test` runs every spec in `tests/`** except the matrix's and compare's. A component's spec runs once
   it exists, with no edit to the script. `a11y.spec.mjs` holds each component's accessibility block, and fails on a
   catalog page of a component that has none.
9. **The library now relies on the `cap` unit**, for Icon's alignment (point 3 above). MDN's browser-compat-data
   (`css.types.length.cap`, read 2026-12-06) gives it Chrome 118, Edge 118, Firefox 97 and Safari 17.2, all under
   point 2.7's floor, Chrome and Edge 123, Firefox 121 and Safari 17.5.
10. **A glyph prints.** The glyph is a mask over a background color, and browsers leave backgrounds out of a printed
    page, so an icon vanished from print. `icons.css` sets `print-color-adjust: exact` on the glyph, with
    `-webkit-print-color-adjust` beside it: MDN's browser-compat-data (`css.properties.print-color-adjust`, read
    2026-12-06) gives the unprefixed property Chrome and Edge 136, Firefox 97 and Safari 15.4, and the `-webkit-` one
    Chrome 17 and Safari 6, so together they cover the floor.
11. **Under forced colors a glyph draws `CanvasText`, whatever its context.** A link, a disabled row or a selected
    one keeps its own system color, but its icon does not. It is a known limit, and each component with such a
    context corrects its own glyphs, as Button does (`ButtonText`, `GrayText`). `forced-color-adjust:
    preserve-parent-color` gave the context's color in Chromium, but it is not verified in the other engines, so the
    CSS keeps `CanvasText`.
12. **The web's glyph draws smaller than the SF Symbol beside the same text.** Lucide keeps a margin of 2 units, so a
    glyph draws at most 20/24 of its 1 em box, about 0.83 em, where an SF Symbol at medium is about 1.0 to 1.18 em
    wide (the measures are in Icon's `platforms.web`). The drawing is not enlarged here: that would change Button's
    references. Whether to enlarge it was an open question for the owner; the coordinator decided it under the
    owner's delegation on 2026-12-06: the glyphs keep Lucide's size (the note of 2026-12-06 on Surface, Rule and
    IconTile, point 20).

Open, not decided here:
- whether the registry's SF Symbols flip in a right-to-left layout on Apple where the web's masks do not;
- a labelled icon in the web catalog, which today draws only decorative ones (the tests check a labelled one);
- generating `text.css`'s seventeen rules from the tokens, which are hand-written now and checked by the tests;
- widening the WOFF2 font subsets, which draw fewer characters than Apple's instances (the difference recorded in
  Text's `platforms.web`): the owner's to decide.

## Note of 2026-12-06: Surface, Rule and IconTile on the web

#42's second piece brought Surface, Rule and IconTile to the web. It made the choices below, which the body above
leaves open or does not foresee. Each is accepted under the owner's standing permission of 2026-12-06, pending the
owner's confirmation. The body and the notes above are unchanged, but point 12 of the note on Text and Icon, which
now says how its question was decided (point 20 below).

1. **Surface is a class on the product's element and takes no room.** `class="westron-surface"` goes on a `<div>`,
   `<article>`, `<li>` or any element, which keeps its role, layout and padding, as Apple's modifier lays nothing out.
   `data-variant` is required, since the contract gives it no default; without it the class draws nothing. The line,
   outlined or the high-contrast one, is the first layer of an inset `box-shadow`, so it takes no room, where Apple
   strokes the shape's edge. The contract's role `none` adds no `role="none"`: that would take away the role the
   product chose, an `<article>`'s among them (`spec/conventions.md`, "Accessibility: role", web column).
2. **Under forced colors a Surface draws an outline.** The system drops backgrounds and shadows, so a raised card would
   vanish into the page. Every variant draws an outline of `stroke.thin` in `CanvasText` inside its edge, but a
   focused one (`:focus-visible`), which keeps the browser's focus ring: the outline would replace it.
3. **An unlabelled Rule is an `<hr>`, on both axes.** The contract's web block left the vertical rule's element open.
   It is an `<hr data-axis="vertical">` too, with no separator semantics left, since `aria-hidden="true"` is on every
   unlabelled rule. A vertical rule takes its height from the row of a flex or grid container that stretches it; in a
   block it has none to fill. An insertion rule's capsule is a `border-radius` larger than half its thickness, a raw
   value marked for the lint, since no token is a capsule.
4. **A labelled Rule is the product's own heading.** Point 2.2's `role="heading"` with `aria-level` is replaced by the
   native element: `<h3 class="westron-rule"><span class="westron-rule__label">Work</span></h3>`, `<h2>` to `<h6>`, the
   level the product's. The CSS finds the form by `:has(> .westron-rule__label)`, already under the floor (the note of
   2026-12-06 on what the implementation found, point 3); the line is the heading's `::after`. `container.gap` is
   `space.100` as the token gives it, where Apple scales it with the label's text style.
5. **The list's color is `data-category` on the component or any ancestor.** The contracts' `reads: category` maps
   to an attribute named after it, the closest one winning, as `.category(_:)` cascades on Apple. `westron.base`
   (`base.css`) maps each of the twelve names to two private custom properties, which inherit; every
   `[data-category]` resets them first, so an unknown name is each reader's default, not an ancestor's color. Checkbox
   adds its control color there. A `data-theme` set inside the element that carries `data-category` still switches
   light and dark, since the token's `light-dark()` resolves where the color is used, but not contrast, which keeps
   the values resolved there: open below.
6. **IconTile's side is `1.5lh`.** The contract's side is 1.5 times the line height of the text around it, and CSS's
   `lh` unit is that line height. MDN's browser-compat-data (`css.types.length.lh`, read 2026-12-06) gives it Chrome
   and Edge 109, Firefox 120 and Safari 16.4, all under point 2.7's floor. The glyph fits 0.6 of the side, the corner
   is a quarter of it, and `data-scale` multiplies all three by Icon's factors, 0.8 and 1.29, where Apple measures one
   reference symbol at each scale.
7. **IconTile's baseline is an empty line centred in it.** The tile is an inline grid whose first item, its `::after`,
   is a zero-width space in the text around it, centred, so in a row aligned on the first baseline the tile's centre
   sits on the middle of the title's line, as Apple's hidden line does. The glyph is the tile's `::before`, a mask over
   its color.
8. **Icon and IconTile share the glyph property.** `generated/icons.css` sets `--_westron-icon-glyph` on
   `:is(.westron-icon, .westron-icon-tile)[data-glyph="<name>"]`, and each component's CSS draws it. The generator
   holds the list of carriers (`WebIcons.carriers`), so TextField's icon options add their attributes there.
9. **Apple's `empty-screen` sheet of IconTile has no web page.** It draws the tile in iOS's ContentUnavailableView,
   which the web has no counterpart of; the empty-state pattern composes the tile, a Text and a Button on the web.
10. **A binding's own `token` beside its cases** is what the web's tests resolve when no case matches, as the schema
    already says (Rule's `line.color`, `color.border.default` for a separator). The tests' matrix gave none before.
11. **The catalog's frame no longer styles a cell's headings**, since a labelled Rule is one: `catalog.css`'s heading
    rule is `h2:not(td *), h3:not(td *)`. The matrix's cut check skips what an element inside the section clips on
    purpose, a truncated label among them; it sees boxes and text, not pseudo-elements, outlines or shadows, which
    the edges' colors catch.
12. **A cell may set its preview's row height** for the Design System artifact (`WebMatrixCell.previewRowHeight`),
    since a surface or a column with a rule is taller than a control: the preview's marker must hold all of it.

The coordinator's review of this piece added the points below, accepted the same way.

13. **Surface's line is painted under its content.** A `box-shadow` is painted under the element's children, where
    Apple's `strokeBorder` is drawn over the content, so a child that paints its own background to the edge, an image
    or a header band, covers the line there. The drawing is kept: painting the line over the content would take a
    positioned pseudo-element, an outline or a border, each of which changes the layout or the focus ring. Surface's
    `platforms.web` and `platforms/web/README.md` record it: the product keeps such content inside the edge. Open
    below.
14. **A rule stretches across a centred column.** Every rule sets `align-self` and `justify-self` to `stretch`, so a
    horizontal rule is as wide as a flex column with `align-items: center` or a grid with `justify-items: center`, as
    a block's width, and a vertical one as tall as a grid row with `align-items: center`. Along a flex container's
    main axis a rule takes no length of its own (`flex: none`): a horizontal rule in a flex row draws nothing until
    the product gives it `flex: 1`, which Rule's `platforms.web` and the README say.
15. **A shadow token with no layer is `0 0 transparent`, not `none`.** Where `light-dark()` is missing, `tokens.css`
    gives each theme its own value, and `shadow.raised` has no layer in the dark themes. `none` is no valid layer
    after Surface's line, so `box-shadow: inset …, none` was dropped whole and a raised surface lost its hairline and
    its high-contrast line there (Safari 17.0 to 17.4). The generator writes `0 0 transparent` for a shadow with no
    layer: it draws nothing, as `none` does, and stays valid in a list, Button's too, so no component has to keep its
    line and its shadow apart. No picture changes; the Design System's token tables still say `none`.
16. **Rule's line prints**, as IconTile's tile does (`print-color-adjust: exact` with `-webkit-` beside it, point 10
    of the note on Text and Icon): it is a background, which a printed page leaves out.
17. **`tools/westron prototype` reads the list's color.** `check` refuses a `data-category` that is not one of the
    tokens' list colors and allows it on any component; `describe` gives a component that reads the color the closest
    one in Apple's spelling, `.category(.teal)`, on it or on the element around it. `check` refuses a gap that names a
    contract the web now draws: the component is written instead. The worked example draws the empty state's tile as
    IconTile, in a text role of its own around it, and has no gap; the handoff format's example of a contract's gap is
    `list-row: not on the web yet`.
18. **The twelve names of the list colors are held to the tokens.** `base.css`, the catalog's cell
    (`WebMatrixCell.categories`) and `tests/icon-tile.spec.mjs` write them by hand; a test of `tools/` compares each
    with the tokens' `color.category.<name>`, in order, rather than generating `base.css`'s block.
19. **An empty label is no label.** Where Apple treats an empty label that is not localized as none, the product
    writes the unlabelled rule or the decorative tile; the markup has no form of an empty label.
20. **The coordinator's decisions under the owner's delegation of 2026-12-06** (the owner: "пункты 1-3 можешь сделать
    на твое усмотрение", "points 1 to 3 you may do at your discretion"): the web's glyphs keep Lucide's size, not
    enlarged (point 12 of the note on Text and Icon), and `newWindow` keeps Lucide's `app-window-plus`. Icon's
    `platforms.web` records both.
21. **A labelled rule's `data-axis` and `data-purpose` are settled.** `tools/westron prototype check` refuses either
    on a labelled rule through the contract's constraint (a test holds it), and the CSS draws a labelled rule as a
    horizontal separator whatever they say.

Open, not decided here:
- a `data-theme` inside an element that carries `data-category`, whose list color keeps the contrast resolved outside
  it, though light and dark follow;
- a product's own `data-category` on an element, which resets the list's color inside it, any value;
- Surface's line under its content (point 13): whether the web should draw it over the content, as Apple does, at
  the cost of a positioned pseudo-element; the owner's question;
- the tile's glyph weight, the web set's fixed stroke, where Apple's follows the text (Icon's open question).

## Note of 2026-12-06: Checkbox, Chip and TextField on the web

#42's third piece brought Checkbox, Chip and TextField to the web. It made the choices below, which the body above
leaves open or does not foresee. Each is accepted under the owner's standing permission of 2026-12-06, pending the
owner's confirmation. The body and the notes above are unchanged, but open point 1, which point 3 decides, and the
table of point 2.2, whose `aria-pressed` for a selectable chip point 3 corrects.

1. **A native control that cannot hold the slots goes inside a `<label>` that carries the class.** An `<input>` takes
   no children, so a check with its label drawn, a selectable chip and a field with a glyph are a `<label
   class="westron-<id>">` around the native control, the part `westron-<id>__input`, and the other slots beside it.
   The label makes a press anywhere on it one on the control and adds no role; point 2.2's "Button, Checkbox and Chip
   are their native element itself" holds for Button, a pressable or static Chip, a check with a hidden label and a
   field with no glyph. `spec/conventions.md`, "Slots", says so.
2. **Checkbox has two forms, by whether its label is drawn.** With it, the `<label>` around `<input type="checkbox"
   class="westron-checkbox__input">` and `<span class="westron-checkbox__label">`; with `hiddenLabel`, the bare
   `<input type="checkbox" class="westron-checkbox" aria-label="…">`. The circle and the mark are the input's
   `::before` and `::after`, so they take presses as the input does and are in no accessibility tree; the circle is
   `1.2lh` of the text around it, the mark 0.55 of it, the input's box the hit area, a square of at least
   size.target.minimum and size.control.m. The label stands space.50 from the hit area, its first line centred on
   the circle.
3. **The selectable Chip is an `<input type="checkbox">` in a `<label>` (open point 1).** Its state, keyboard and
   form value are the browser's, with no script, and it is announced as a checkbox, checked or not, as macOS's
   representation of the chip is; a `<button aria-pressed>` would need the page or `westron.js` to flip it. Chip's
   `bases` on the web are `input`, `button` and `span`. So no form of a westron control needs a script: `westron.js`
   still serves Button's loading alone, and `data-westron-toggle` stays Disclosure's. The table of point 2.2, which
   names `aria-pressed` for a selectable chip's checked state, reads for it the input's own `checked` (point 5).
4. **TextField's lines is the element**: a `<textarea>` is multiple, an `<input>` single, as on Apple it is the
   system field's axis; no attribute carries it. A field with a glyph is the `<label>` of point 1 with
   `data-leading-icon` or `data-trailing-icon`, which `WebIcons.carriers` turns into the label's `::before` and
   `::after` glyphs; the ring is drawn on the label when the control inside has `:focus-visible`, which a text field
   matches whenever it has focus, the body's `:focus-within` in effect. The control keeps its own name, `aria-label`
   or the product's `<label for>`. Several lines, the bare `<textarea>` or the `<label>` around one, fill the width
   they are given (`inline-size: 100%`), so that a `<textarea>` grows with `field-sizing: content` where the browser
   has it, a line at a time and not in width, and keeps the product's rows elsewhere; it is never resized by hand. A
   product's own width or flex basis wins; in a container that sizes itself by its content, an auto grid column, an
   inline-block or a float, the product gives the field or the container a width. A product's `max-block-size`, on
   the bare `<textarea>` or the one inside the `<label>`, limits a field of several lines, which scrolls past it. A
   framed field's minimum is `min-block-size`, container.height or a line, which replaces a flex or grid item's
   automatic minimum, so that a layout that offers less height does not squeeze one line. Several lines get no
   minimum of their content: one (`min-block-size: min-content`) would beat a product's `max-block-size` in Chromium
   and WebKit, and would not hold in a grid row of a fixed height anyway. So a layout that offers a field of several
   lines less height than its lines, a flex column or a grid row of a fixed height, squeezes it as it does any
   `<textarea>`, a framed one down to container.height, an inline one to the height offered (Firefox keeps an inline
   one's lines in a flex column), and its lines scroll; the product gives it room, or limits it with
   `max-block-size`. Apple's field takes its text's height there, and TextField's `platforms.web` records the
   difference.
5. **A state's attributes go where the native control is** (`WebMatrixCell.stateAttributes(_:on:)`): checked and
   disabled on the input, `data-westron-state` on the element that carries the class, which is the same element for
   Button. `checked` is a state a native element shows by its own attribute, as disabled is, and the Design System's
   README lists it among the live states.
6. **The list's control color.** `base.css` adds `--_westron-category-control` and `--_westron-category-on-control`
   beside the fill and on-fill; Checkbox's disc reads the control, a lit Chip the fill, which stays under the pointer
   and pressed, as the contract says. An unknown name, or none, is the accent.
7. **A binding's case of all its states** (`when: { state: { all: [checked, pressed] } }`, Chip's fill) is read by
   `WebBindings` and matches only that combination, which no sheet's single state is; the tests hold a lit chip's
   steps on the supplement `lit`, which draws a checked chip in every row's state, as Apple's does.
8. **Chip's hit area is a margin.** The selectable and pressable forms reach size.target.minimum above and below the
   capsule as a vertical margin, which the input, stretched over the chip and its margin, or the button's `::after`
   takes presses in, so the rows of a wrapping bar move apart; the capsule is at least size.target.minimum wide,
   which widens the drawn chip, where Apple widens only its hit area. Hover begins in the margin, where macOS tests the
   pointer against the drawn capsule.
9. **A lit chip's check** replaces the icon in its place, which keeps the width, or stands before a label of text
   alone, which the chip grows by with the gap, as Apple's. It is a mask on a pseudo-element. In the icon's place
   the icon and the check cross-fade with motion.fade both ways; before a label of text alone checking gives the check
   its room at once and fades it in, and unchecking takes both away at once, as Apple's chip does under Reduce
   Motion, since the room is a track of the chip's grid with the gap, which no transition takes below nothing. The
   motions of the check and of Checkbox's disc and mark are CSS transitions, which only a change of the checked state
   starts, not animations bound to `:checked`, which ran again whenever a checked control was drawn or put into the
   page; Checkbox's disc grows by a registered number, `--_checkbox-pop`, so that its ring at rest keeps its size. A
   chip's fill returns in motion.fade on release from a press, not motion.press, as Button's does.
10. **The focus ring is Button's**: an outline of stroke.thick in color.border.focus, around Checkbox's circle and
    Chip's capsule space.25 off them, touching a framed field and space.50 off an inline one, where Apple's inline
    ring lies space.100 across and space.50 up and down. No new token: the ring's tokens are #156's. Forced colors
    keep the outline; a check's is Highlight.
11. **An inline field's hit area** is its text's box and is not extended to the target; its context gives its text
    role, so a field in a heading takes the heading's size. **A framed field's hit area** is the field, as Button's
    is: a size drawn below size.target.minimum takes presses only in what it draws (s under a fine pointer, 24 px
    against 28 px; s and m under a coarse one), where Apple keeps a hit area of the target's height, and under a
    coarse pointer the browser's touch adjustment does the rest. TextField's `platforms.web` records both.
12. **Firefox sets a one-line `<input>` no tighter than its font's normal line**: an inline field in heading.small
    (Onest, 1.294) is a pixel taller there. The test of TextField allows it in Firefox on an `<input>` alone, and
    TextField's `platforms.web` records it.
13. **The contract asks for no helper or error text.** TextField's accessibility block requires a label and names
    the placeholder no label; it has no helper, error or invalid state, so the web draws none, and a product's own
    text beside the field is the product's.
14. **`tools/westron prototype check` takes the wrapper's name from its control**: a component whose contract
    requires a label is named by its words or its `aria-label`; where it is a `<label>` around a
    `westron-<id>__input`, by that control's own `aria-label` or `aria-labelledby` or by the label's words around it,
    and never by an `aria-label` on the `<label>`, which names no control. Its example of a component not on the web
    is now ListRow.
15. **The catalog's cells** stand two fields apart by space.200, more than two of an inline field's rings reach
    outside it, so that no two focus rings in a cell touch; the supplements are Apple's, drawn on the sheets' rows,
    and their notes say what each draws.
16. **No JavaScript.** Every state of the three is native or a CSS pseudo-class.

Open, not decided here:
- Chip's horizontal minimum, which widens the drawn capsule on the web (point 8), against Apple's wider hit area;
- a check inside a disabled row, which Apple dims through the row: ListRow is not on the web yet (#42);
- a `<textarea>` that does not grow with its text in WebKit and Firefox until they ship `field-sizing`.

## Note of 2026-12-07: ListRow and Disclosure on the web

#42's last piece brought ListRow and Disclosure to the web, so all eleven contracts are there. It made the choices
below, which the contracts' provisional web blocks and the body above leave open. Each is accepted under the owner's
standing permission of 2026-12-06, pending the owner's confirmation. The two web blocks are rewritten to what was
built (gate 1); the body and the notes above are unchanged, but open points 3 and 8, which points 3 and 2 decide, and
point 2.2's rule for integer options, which point 4 departs from.

1. **ListRow is an own component on the web** (`strategy: own-component`): the class on the product's element, an
   `<li>` in a list or a `<div>` alone, with the slots as children. Its forms are its markup: the pressable row holds
   the action, a child `<button type="button" class="westron-list-row__action">` or `<a href>`, around the title, the
   second line and the trailing slot, so that the action's name is their words in reading order; the static row has
   none. The leading slot and a Disclosure chevron stay siblings of the action, elements of their own. A row with no
   words is named by `aria-label` on its action, which replaces every word the action holds, the trailing slot's too.
   A static row has no name every reader gives: `aria-label` is prohibited on a generic `<div>`, and Playwright's
   computation of the name and its ARIA snapshot drop it; on an `<li>` they name the list item with it in the three
   engines, but a screen reader need not read it. So a static row that needs a
   name has words. A link cannot be disabled, so a row that can be disabled has a `<button>`; a link takes a page's
   own unlayered color for links, as does its trailing slot, which inherits it, while the title and the second line
   keep theirs.
2. **No tree role (open point 8).** A tree is a `<ul role="list">` of rows whose branches are Disclosure groups,
   their content a list again; the row adds no role. The tree role needs the arrow keys and one tab stop, which HTML
   lacks and which would make `westron.js` a tree's keyboard; the rows stay a list of buttons, each reached by Tab.
   The level is drawn, not announced: the row writes no `aria-level`, where Apple gives "Level, 2" as more content.
3. **chosen is a checked radio (open point 3)**: `role="radio"` on the action of every row of the choice,
   `aria-checked="true"` on the chosen one and `aria-checked="false"` on the others, the rows in a named
   `role="radiogroup"`; the group's arrow keys and its single Tab stop, which ARIA's radio group asks for, are the
   product's, as `westron.js` keeps no focus. The native `<button>` keeps its own Tab stop and activation, Space, Enter and a
   press, with no script, and the choice is announced as checked, as macOS's own list of choices is a radio group
   (ListRow's decisions/0002); an `option` in a `listbox` would need the script to move focus and selection. Apple's
   row is a button announced as selected; ListRow's `platforms.web` records the difference. A static row's chosen is
   `data-chosen`, which draws and announces nothing. selected is `aria-current`, announced as "current", where Apple's
   is selected; recorded too. `tools/westron prototype check` refuses `aria-selected` on the action.
4. **The level's attribute alone sets it, to 10.** `data-level` 1 to 10 sets the level by a rule per value; a deeper
   one is written as `style="--westron-list-row-level: 12"`, which wins where both are written. Point 2.2 asks both
   for an unbounded integer, held equal; but a product that writes `data-level="3"` should get level 3 without
   writing it twice, and ten levels are more than the pilot's tree. The custom property is inherited: the rows
   inside the element that sets it take its level unless they set the custom property themselves; their
   `data-level` does not win over it, as the custom property wins wherever it reaches. The insertion mark's level is
   the same, `data-list-row-insertion-level` and `--westron-list-row-insertion-level`. Each row draws its mark on its
   own `::after`, its opacity a transition in motion.fade, so a mark moved to another row fades out on the old row
   and in on the new one, as on Apple. Moved to another edge or level of the same row, the mark moves there at once,
   where Apple fades the old one out and the new one in: one pseudo-element cannot be drawn in two places, and the
   difference is recorded rather than built. `tools/westron prototype check` accepts both custom properties
   in a page's `style`, as parameters a component's CSS reads and does not declare.
5. **One hit area, two controls above it.** The action's `::after` covers the whole row; the leading slot stands
   above it and lets presses through but for a control in it, and the chevron stands above it too, so a press on
   the check or the chevron is theirs alone, as on Apple.
6. **No baseline alignment.** The row is a grid: the leading slot, the words, the trailing slot and the chevron's
   cell across, the action a subgrid of the middle columns. The slots and the chevron stand on a band one line of the
   row's text high, centred on the title's first line. A row with a control at the start or a chevron is padded, above
   and below alike, to hold the largest frame such a control takes, the target, size.control.m or Checkbox's 1.2
   lines, so a row of one line with a check, a static chip, a tile or a chevron is as high as one without. Apple
   aligns the slots on the first baseline; on the web a box's height then follows each font's metrics, and the
   matrix must render the same twice and in each browser alike.
7. **The guides** are a repeating gradient on a pseudo-element, one line per ancestor level, under that level's
   leading slot; `stroke.regular` under `(pointer: coarse)` stands in for the compact size class the web has not got,
   `stroke.thin` otherwise.
8. **The selected bar and the drop target's ring** are the title's `::before` and `::after`, the row their containing
   block, so a title cut to one line does not cut them. The selected title's `body.strong` is matched with no
   specificity, so a role the product sets on the title, Text's `data-role`, wins.
9. **A disabled row dims each child once but the chevron** at opacity.disabled, and its selected tint and guides by
   `color-mix` at the same opacity; a Checkbox at the start and a row inside a slot are not dimmed again, which
   answers the note above's open item on a check inside a disabled row. The row's disabled does not reach the check:
   HTML has no environment that disables what a row holds, so the product sets `disabled` on the check too, and the
   row's reset wins over the check's own dimming, so it stands at opacity.disabled once and takes no press. Apple's
   `.disabled(_:)` reaches it; recorded. The catalog's disabled task row writes its check disabled. The chevron takes
   its look from its group: a row disabled alone keeps a chevron that folds.
10. **The focus ring is westron.base's shared outline**, drawn around the row inside its edge (`outline-offset:
    calc(-1 * stroke.thick)`), as rows abut and one outside would pass under the next row's highlight, and around the
    chevron's round cell. No new token: the ring's tokens are #156's.
11. **Hover only under `(hover: hover)`**, for the row and the chevron, as Chip's: a finger's tap leaves the element
    matching `:hover` in Chromium, and a tint stayed behind. A pressable row's hover is the row's own `:hover`, so the
    whole row tints under the pointer, the slots beside the action too. `data-westron-state` forces hover, pressed and
    focus on a pressable row and on a chevron only: a static row enters none of them, and its forced state draws
    nothing, as the selectors ask for a direct child action; `tools/westron prototype check` refuses a forced state on
    a static row, on the action and on a Disclosure group.
12. **A section that is a choice** (spec/patterns/choice-list-sheet.md), whose title is a labelled Rule, is a row on
    the product's heading, `<h3 class="westron-list-row">`, the action inside it and the Rule a `<span
    class="westron-rule">` with its label inside the title: a heading inside a `<button>` loses its role, a button's
    children being presentational, and is not valid HTML; the Rule's class on the title itself would draw its line on
    the title's `::after`, which is the row's ring. The provisional block's `role="heading"` is replaced by the
    product's own heading element, as for a labelled Rule (point 2.2). It reads "heading, level 3, button Work"; Apple's
    row is one button announced as a heading too.
13. **Disclosure is ARIA's disclosure pattern on a native `<button>`**, as its provisional block said: the group the
    element with the class and `data-variant="chevron"`, the label any element with `westron-disclosure__label`, the
    chevron an empty button after it, named by `aria-labelledby`, with `aria-expanded` and `aria-controls`, and the
    content `westron-disclosure__content`, hidden by the native `hidden` while collapsed, with no margin, padding or
    marker of its own, as a tree's content is a `<ul>`. With a ListRow label the row is the group's first child and
    the chevron the row's last, named by the row's title. `data-variant="chevron"` is written because the option has
    no default, not because the stylesheet needs it: it draws the same without. `aria-disabled="true"` on the chevron
    is disabled as `disabled` is, dimmed and still, rather than a state only the script knows.
14. **`data-westron-toggle` (point 1.2) is built**: a `click` listener of `westron.js` on `window` that, for a chevron
    with the attribute, not disabled and whose click no earlier handler cancelled, flips `aria-expanded` and sets
    `hidden` on what `aria-controls` names. Space and Enter are the native button's. The platform cannot do it alone:
    no HTML element keeps a button's `aria-expanded`, and `<details>` toggles on its whole `<summary>`, where only the
    chevron folds (Disclosure's Q1). A product that keeps the state leaves the attribute out or calls
    `preventDefault()`. The listener reads the pressed element from `event.composedPath()`, so a chevron in an open
    shadow root folds too. `tools/westron prototype check` now refuses the attribute on anything but a chevron, a
    chevron without `aria-expanded`, `aria-controls` or a name, and one whose `aria-controls` or `aria-labelledby`
    names an id the page lacks.
15. **The fold is a fade.** The content's opacity fades in content.revealMotion, kept in the layout until it ends by
    a transition of `display` (`allow-discrete`); the group's height changes at once, where Apple grows it in
    motion.move. The reveal starts from opacity 0 by an `@starting-style` of the stylesheet, not by the script, so a
    product that unhides the content itself fades the same; it holds only while the chevron is hovered or focused, a
    person's press, since an unscoped one faded every expanded group in at load and with it the contrast the page is
    checked for. Content drawn expanded with the page, or unhidden while the chevron is neither, appears at once. Under
    reduced motion the chevron points its new way at once, the press loses its scale and the content fades in
    motion.fade. Firefox has no transition of `display`, so it folds at once, with no fade out; it unfolds with the
    fade, as Chromium and WebKit do.
16. **The chevron's cell** is `max(size.target.minimum, 1lh)` square, a capsule, its circle `max(size.control.s,
    1lh)`, the glyph a 0.8em mask turned by `rotate` to the trailing side by `:dir()`: the contract's minimum, and a
    line of a larger text where that is more, as the contract scales it with the text; with no cap at xxxLarge, where
    Apple's stops, and a mask of one stroke that does not follow the label's weight, where Apple's symbol does. It is
    centred on the header's first line, its line box, where Apple sits it on the first text baseline (point 6's
    reason). Outside a ListRow the header is at least the cell's height: the label's first line is padded down by
    `max(0px, (cell - 1lh) / 2)`, so the cell, which stood half a target above and below a short line, stays inside
    the header and above the content and takes no press meant for them. All four are recorded in Disclosure's
    `platforms.web`.
17. **alignsLeaves is `data-disclosure-aligns-leaves`** on the tree's element (point 2.2's table): a leaf row below
    keeps an empty chevron column.
18. **The catalog prefixes a cell's ids with its theme's section**, so each of a page's four sections names and
    toggles its own elements; every chevron of a Disclosure cell carries the cell's state. The Design System's
    ListRow preview is 64 px high, to hold its cell.
19. **The prototype check and brief** know both: the states are read from the element and from its action or
    chevron; the attributes a component's CSS matches beyond its options (`data-drop-target`, `data-chosen`,
    `data-list-row-insertion`) are accepted. No example in `spec/prototypes/examples/` writes a row yet: the only one,
    `lists-empty.html`, draws an empty list. The Design System's README and the reference say every component is on
    the web; the gap of a contract not on the web stays in the format, for a later contract.
20. **Playwright's Firefox crashes its page** when axe and an ARIA snapshot both read a button named by
    `aria-labelledby` in one load, in either order; the accessibility test loads the page again in Firefox between
    the two. Not a product's concern; the tests say so where they do it.
21. **One assertion beyond the piece**: `tests/text-field.spec.mjs` now holds the field's label to its role's
    line-height, which the review of #294 asked for and which this piece added.

The points above were revised in the piece's review round, where the review found the content's list kept the
browser's padding, a disabled row dimmed its check twice and the catalog drew that check enabled, the chevron's cell
reached above and below a bare label's header, the reveal faded only through the script, and a forced state drew on a
static row; each fix has a test that fails without it.

Open, not decided here:
- a tree's keyboard (role `tree`, the arrow keys) and the level announced, for a product that needs them;
- a chosen static row, which the web does not announce, and the arrow keys of a radio group of rows, which are the
  product's;
- the trailing slot under the title at large text, which Apple does at the accessibility sizes and the web, whose
  spacing is the tokens' pixels at every size, does not;
- the group's height in motion.move, and the fade out in Firefox;
- the focus ring's tokens (#156).

## Note of 2026-12-07: the focus ring's tokens (#156)

Point 6.2's proposal is taken as written for #156, by the coordinating agent under the owner's standing permission
(CLAUDE.md), pending the owner's confirmation; its contract changes are gate 1's and recorded as approved under the
same delegation. No value changes, so no picture does: the web's matrix and Apple's TextField matrix on macOS were
rendered before and after and compared equal.

1. **Two tokens.** `stroke.focus`, the ring's width, an alias of `stroke.thick` (2 px), and `space.focus-offset`, the
   gap between a control's edge and its ring, an alias of `space.25` (2 px). `stroke.thick` keeps its other jobs, a
   drop indicator, a selection ring and a selected row's bar; the focus ring is `stroke.focus`'s. On the web they are
   `--westron-stroke-focus` and `--westron-space-focus-offset`, on Apple `.stroke.focus` and `.space.focusOffset`.
2. **One rule in `westron.base`** draws the ring of Button, Chip, Disclosure's chevron and a pressable ListRow: an
   outline of `stroke.focus` in `color.border.focus`, `space.focus-offset` off the element, on `:focus-visible`.
   The documentation site's layout (`platforms/web/site/site.css`) draws its links' and selects' ring with the same
   tokens.
3. **Bindings.** Button, Checkbox, Chip and Disclosure no longer bind `focusRing.color` and `focusRing.width`; each
   web block says it draws the shared ring, by its tokens, and their Apple and Linux blocks say only that the ring is
   the system's. TextField keeps its bindings, the width re-pointed to `stroke.focus`, and its web block keeps the
   framed field's offset of 0.
4. **Where the proposal left a choice, the smaller change:**
   - an inline TextField's ring keeps its offset of `space.50` on the web, which the proposal does not name: the
     field's own, recorded in its web block, not `space.focus-offset`;
   - ListRow takes the shared ring with the offset it already drew, the negative of the ring's width, now
     `stroke.focus`, inside the row's edge: rows abut, and a ring outside would pass under the next row's highlight.
     Its web block records the ring's tokens, which is what #156 asked; it gains no bindings, as no component that
     draws the shared ring keeps them;
   - Checkbox, which the proposal counts among those the shared rule draws exactly, draws its ring around the circle,
     a pseudo-element of its input that `westron.base`'s rule cannot reach; `checkbox.css` draws it with the same
     three tokens in a rule of its own, and its web block says so.
5. **What the proposal got wrong.** "Apple is untouched: the focusRing bindings do not apply there" holds for
   Button, Checkbox, Chip and Disclosure, not for TextField, whose ring westron draws on iOS and macOS (the owner's
   decision of 2026-11-18, spec/components/text-field). Its re-pointed width reaches Apple: `TextFieldTokens` reads
   `.stroke.focus`, the same 2 pt, and its tests hold it to the contract.
6. **The web's tests** hold the shared ring to the three tokens themselves, its offset included, where they held it
   to the bindings that went.
7. **Left as it was: the catalog's note** on a sheet with a focus row, "an outline in focusRing.color and
   focusRing.width", which now names bindings only TextField has. The note is drawn inside each theme's section, so
   new words would change every such picture of the web's matrix (1,152 of them, in both engines) and need its
   references recorded again; it changes with the next piece that records them.

## Note of 2026-12-07: westron's own glyphs are deferred

"Consequences" above expected the icon registry to gain a web glyph per name and westron's own glyphs to be drawn for
the web. The registry gained its web glyphs, Lucide's and Tabler's, one per name but `list`, which draws the
registry's default (#303, decisions/0011, notes of 2026-12-06 and 2026-12-07). westron's own glyphs were not drawn:
phase 6 closed on 2026-12-07 without them, and the owner decided that day to defer them, to no phase yet; issue #307
holds them. The body above is unchanged.
