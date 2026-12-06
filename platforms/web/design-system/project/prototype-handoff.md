# Prototype handoff

A prototype's markup is a statement of which westron components, options, states, tokens and patterns a screen uses,
because the web's names are the contracts' ids, options and values. An agent that implements the screen on a platform
reads it screen by screen, with westron's skill: each `westron-<id>` to that component's card and the call its
platform gives (`data-variant="primary" data-size="m"` to `.buttonStyle(.primary, size: .m)`, `aria-busy="true"` to
`.loading(true)`), each token to its accessor, each pattern to its rules, each system part to the platform's own
container, each part of the product's own to a view composed from westron, and each gap to an issue draft. It then
compares a screenshot of its screen with the prototype by eye. Issue #273 in westron's repository builds this
channel; this section is its contract so far.

## When a prototype can be handed off

- **Every component is westron's**, written as its README shows: the class `westron-<id>`, options as data
  attributes, states as the element's own (`:hover`, `disabled`, `aria-busy="true"`, `aria-expanded`), slots as
  `westron-<id>__<slot>` children. Nothing redraws or imitates a westron component.
- **Every value in its own CSS is a token**, `var(--westron-…)`: the layout around the components, its gaps, margins,
  colors and text. A raw value it keeps on purpose carries `/* westron-lint: allow <reason> */`.
- **Its theme is set**: `data-theme="light"`, `"dark"`, `"light-hc"` or `"dark-hc"` on its `<html>` element, so that
  the frame it is drawn in, whose own copy of the tokens holds the light values where no theme is set, draws the
  theme the prototype means.
- **It is annotated** with the attributes below. westron's stylesheet ignores them, but for
  `data-westron-state`, which draws a forced state.
- **What markup cannot say**, a gesture, an animation's intent, a rule about the data, is written in
  `<aside data-westron-notes>` beside the screen it is about.

## The annotations

| Attribute | On | Says |
|---|---|---|
| `data-westron-screen="<name>"` | each screen's root, one section per screen | which screen this is |
| `data-westron-screen-state="empty"`, `"loading"` or `"error"` | a screen's root, beside its name | which state of the screen this section shows |
| `data-westron-to="<screen>"` | a link or a button that navigates | the screen it opens; that screen's root says how it is presented |
| `data-westron-system="<part>"` | a plain stand-in for what the platform's system draws | `navigation-bar`, `toolbar`, `tab-bar`, `sidebar`, `sheet`, `popover`, `alert`, `menu`, `context-menu`, `search` or `swipe-actions`: the platform agent writes the system's own container |
| `data-westron-pattern="<id>"` | the root of a pattern's instance | which pattern it follows: `choice-list-sheet`, `empty-state`, `errors`, `form` or `loading` |
| `data-westron-product="<name>"` | a composition of the product's own, built inside from westron's components | a part the product composes, not a westron component |
| `data-westron-gap="<what is missing>"` | where westron lacks something, such as a component not on the web yet | a gap, which becomes an issue draft |

Bars, sheets, menus and alerts are the system's on every platform: draw them as plain stand-ins marked with
`data-westron-system`, never as westron components.

## An example

```html
<html lang="en" data-theme="light">
…
<section data-westron-screen="Lists">
  <header data-westron-system="navigation-bar">Lists</header>
  <div data-westron-pattern="empty-state">
    <p>Nothing here yet</p>
    <button type="button" class="westron-button" data-variant="primary" data-westron-to="New list">
      <span class="westron-button__label">Add list</span>
    </button>
  </div>
  <aside data-westron-notes>Pull to refresh reloads the lists.</aside>
</section>
```

<!-- Generated from platforms/web/design-system/source/prototype-handoff.md by `tools/westron generate`. Do not edit: change the source and generate again (platforms/web/design-system/README.md). -->
