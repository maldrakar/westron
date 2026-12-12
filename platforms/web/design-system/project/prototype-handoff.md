# Prototype handoff

A prototype's markup is a statement of which westron components, options, states, tokens and patterns a screen uses,
because the web's names are the contracts' ids, options and values. An agent that implements the screen on a platform
reads it screen by screen, with westron's skill: each `westron-<id>` to that component's card and the call its
platform gives (`data-variant="primary" data-size="m"` to `.buttonStyle(.primary, size: .m)`, `aria-busy="true"` to
`.loading(true)`), each token to its accessor, each pattern to its rules, each system part to the platform's own
container, each part of the product's own to a view composed from westron, each gap that names a contract (`<id>:
not on the web yet`) to that component from its card, and each other gap to a question and an issue draft. It then
compares a screenshot of its screen with the prototype by eye. The whole format is `spec/prototypes/README.md` in
westron's repository: `tools/westron prototype check` holds a prototype to it, and `tools/westron prototype describe`
prints the brief the platform agent works from. In Claude Code, the plugin's skills `westron:prototype` and
`westron:implement-prototype` write a prototype and build it on a platform.

## When a prototype can be handed off

- **Every component is westron's**, written as its README shows: the class `westron-<id>`, options as data
  attributes, states as the element's own (`:hover`, `disabled`, `aria-busy="true"`, `aria-expanded`), slots as
  `westron-<id>__<slot>` children. Nothing redraws or imitates a westron component: where one is missing, a plain
  stand-in drawn from tokens says, visibly, "Not a westron component yet" and carries `data-westron-gap`. A native
  control or picture that is no westron component (`<input>`, `<button>`, `<a href>`, `<img>`) stands only inside a
  stand-in: a gap, a system part or a part of the product's own.
- **Every value in its own CSS is a token**, `var(--westron-…)`: the layout around the components, its gaps, margins,
  colors and text. A raw value it keeps on purpose carries `/* westron-lint: allow <reason> */`.
- **Its theme is set**: `data-theme="light"`, `"dark"`, `"light-hc"` or `"dark-hc"` on its `<html>` element, so that
  the frame it is drawn in, whose own copy of the tokens holds the light values where no theme is set, draws the
  theme the prototype means.
- **It is annotated** with the attributes below. westron's stylesheet ignores them, but for
  `data-westron-state`, which draws a forced state.
- **What markup cannot say**, a gesture, an animation's intent, a rule about the data, is written in
  `<aside data-westron-notes>` inside the screen it is about.
- **Each theme it is shown in is a copy of the screen**, side by side, each root with its own `data-theme`; the copies
  draw the same.
- **Its pointer is set** for a phone's or a tablet's screen, `data-pointer="coarse"` on the device frame around it or
  on its root, so that a desktop's browser draws it at a finger's sizes (44 px targets, touch row heights), and
  `data-pointer="fine"` for a desktop's screen; never inside a screen, the same for each theme copy.
- **The page around the screens** is `var(--westron-color-background-muted)`, a step off every screen's canvas; not
  `sunken`, a sidebar's own ground, which also makes the canvas inside a device frame look washed out.
- **In a list or a tree** the rows of a group abut, with no gap, so their highlights and guides join; a section's
  divider after a group, a Rule or a row holding a labelled Rule, takes `var(--westron-space-between-groups)` above it.

## The annotations

| Attribute | On | Says |
|---|---|---|
| `data-westron-screen="<name>"` | each screen's root, one section per screen | which screen this is |
| `data-westron-screen-state="empty"`, `"loading"` or `"error"` | a screen's root, beside its name | which state of the screen this section shows |
| `data-westron-to="<screen>"` | a link or a button that navigates | the screen it opens; that screen's root says how it is presented |
| `data-westron-system="<part>"` | a plain stand-in for what the platform's system draws | `navigation-bar`, `toolbar`, `tab-bar`, `sidebar`, `sheet`, `popover`, `alert`, `menu`, `context-menu`, `search` or `swipe-actions`: the platform agent writes the system's own container |
| `data-westron-pattern="<id>"` | the root of a pattern's instance | which pattern it follows: `choice-list-sheet`, `empty-state`, `errors`, `form` or `loading` |
| `data-westron-product="<name>"` | a composition of the product's own, built inside from westron's components | a part the product composes, not a westron component |
| `data-westron-gap="<what is missing>"` | a stand-in that says "Not a westron component yet"; for a component not on the web yet, `"<id>: not on the web yet"` | a gap: one that names a contract is built on the platform with that component from its card (its options, which the stand-in cannot show, in the notes); any other is a component westron lacks, a question and an issue draft |

Bars, sheets, menus and alerts are the system's on every platform: draw them as plain stand-ins marked with
`data-westron-system`, never as westron components. Even so, write westron's own component wherever one serves: a
menu's trigger or a floating bar button over content is a real `westron-button` (with `data-floating` when it floats
over content outside a system bar, wrapped in `<div data-westron-system="menu">` when it opens a system menu), and a
search capsule is a framed `westron-text-field` (`data-leading-icon="magnifier"`), never a raw `<button>` or `<div>`
lookalike inside a `toolbar` stand-in. Reserve a raw native `<button>` inside `data-westron-system` only for chrome
the platform itself draws with no westron style (an alert's choices, a menu's items, or a sheet navigation bar's
Cancel). A stand-in, or a screen's root presented as one (`data-westron-system="sheet"` on a sheet's screen), draws a
ground from the tokens, `canvas`, `sunken` or `surface`, so the picture reads; on the platforms the container keeps
the system's own ground and material.

## An example

The pilot's Lists screen with no list yet, one theme's copy; its page's `<style>` gives each class its tokens
(`spec/prototypes/examples/lists-empty.html` in westron's repository).

```html
<html lang="en" data-theme="light">
…
<div class="device" data-pointer="coarse">
<section class="screen" data-westron-screen="Lists" data-westron-screen-state="empty" data-theme="light">
  <header class="bar" data-westron-system="navigation-bar">
    <h1 class="bar-title">Lists</h1>
  </header>
  <div class="empty" data-westron-pattern="empty-state">
    <div class="mark">
      <span class="westron-icon-tile" data-glyph="bullets" aria-hidden="true"></span>
    </div>
    <h2 class="empty-title">No lists yet</h2>
    <p class="empty-message">Lists you make with New list will show up here.</p>
    <button type="button" class="westron-button" data-variant="primary" data-size="m" data-westron-to="New list">
      <span class="westron-button__label">New list</span>
    </button>
  </div>
  <footer class="bottom-bar" data-westron-product="bottom-bar">
    <div data-westron-system="menu">
      <button type="button" class="westron-button" data-variant="secondary" data-size="m" data-icon-only data-floating aria-label="More">
        <span class="westron-button__icon"><span class="westron-icon" data-glyph="ellipsis" aria-hidden="true"></span></span>
      </button>
    </div>
    <label class="westron-text-field" data-variant="framed" data-leading-icon="magnifier">
      <input class="westron-text-field__input" type="search" placeholder="Search" aria-label="Search" readonly>
    </label>
    <div data-westron-system="menu">
      <button type="button" class="westron-button" data-variant="primary" data-size="m" data-icon-only data-floating aria-label="Add">
        <span class="westron-button__icon"><span class="westron-icon" data-glyph="plus" aria-hidden="true"></span></span>
      </button>
    </div>
  </footer>
  <aside data-westron-notes hidden>The floating bottom bar sits in safeAreaInset(edge: .bottom): More and Add are floating Buttons opening menus, Search is an inert framed TextField, so the empty state gives the one action.</aside>
</section>
</div>
```

<!-- Generated from platforms/web/design-system/source/prototype-handoff.md by `tools/westron generate`. Do not edit: change the source and generate again (platforms/web/design-system/README.md). -->
