---
name: prototype
description: Writes a prototype of a product's screens as an HTML page on westron's web library, in westron's handoff format, so that an agent can implement it on a platform. Use when asked to prototype, mock up or sketch a screen or flow of a product that uses westron, in Claude Code.
---

# Prototype a screen with westron

A prototype is a page that shows one or more screens of the product, drawn with westron's web library: the same
stylesheet, script, fonts and glyphs as westron's catalog. It is an exploration and a reference, not a source of
truth: what it decides is captured afterwards as a contract, a pattern or the product's own decision. It is written in
westron's handoff format, so that the skill `westron:implement-prototype` can build its screens on a platform from it.
Paths here are relative to this file.

## Where westron is

Everything below ships with this skill, generated from westron's sources; none of it needs westron's repository.

- **The web library**: `westron/` beside this file, a copy of westron's `platforms/web/dist/` (`westron.css`,
  `westron.js`, `fonts/`, `licenses/`). Copy the whole directory next to the prototype you write, as `westron/`.
- **The components on the web and their markup**: `reference/README.md` lists the components westron's stylesheet
  draws today, each with its card and, where it has one, its markup, options and states on the web in
  `reference/components/<Component>.md`. Every component not in that list is a gap.
- **The cards**: `../westron/context/components/<id>.md`, a component's options and values.
- **The tokens**: `../westron/context/tokens/*.md`; on the web each is `var(--westron-<path with dashes>)`,
  `color.text.secondary` as `var(--westron-color-text-secondary)`.
- **The patterns**: `../westron/context/patterns/<id>.md`; **the glyphs**: `../westron/context/icons.md`.
- **The handoff format**, whole: `reference/handoff-format.md`; a worked example, `reference/examples/lists-empty.html`
  and its brief, `lists-empty.brief.md`.
- **The Design System in Claude**, to browse the same components, tokens and patterns:
  <https://claude.ai/artifact/293RXk9fJaH5VEh7GxeoHC>. It is westron's owner's, shared privately, and may not open
  for you; where it does not, the copies above are what to read, and they say the same.

In westron's own repository, link `platforms/web/dist/` instead of a copy.

## Rules

1. **Native elements with westron's classes.** Each component is the native element with `westron-<contract id>`,
   its options as `data-<option>="<value>"` with values its card allows, its states as the element's own (`disabled`,
   `aria-busy="true"`, `aria-expanded`), its slots as `westron-<id>__<slot>` children, its label in words or
   `aria-label`. A glyph is `<span class="westron-icon" data-glyph="<registry name>" aria-hidden="true"></span>`.
   A list's color, which IconTile reads, is `data-category="<name>"` on the tile or an element around it, one of the
   twelve list colors (`blue`, `sky`, `teal`, `emerald`, `green`, `olive`, `amber`, `orange`, `red`, `pink`,
   `violet`, `indigo`); the closest one wins.
2. **Tokens only.** Every value in the page's own `<style>` is `var(--westron-…)`: layout, gaps, colors, radii,
   borders. Text takes a text role: Text, `<h2 class="westron-text" data-role="heading.medium">`, or in a rule of
   your own the role's five parts together (`--westron-typography-<role>-font-family`, `-font-size`,
   `-font-weight`, `-line-height`, `-letter-spacing`). No other stylesheet, font, SVG or library. A raw value you keep
   on purpose carries `/* westron-lint: allow <reason> */`; it becomes a question in the brief.
3. **Never restyle or imitate a westron component.** On a westron element, set only where it stands: margins, width,
   grid and flex placement. Where westron lacks a component, draw a plain stand-in from tokens that says, visibly,
   **Not a westron component yet**, and mark it `data-westron-gap="<what is missing>"`; for a contract not on the web
   yet, `data-westron-gap="<id>: not on the web yet"`, whose stand-in shows its content (a glyph, words) and whose
   options, which it cannot show, you write in the notes: the platform agent builds that component from its card.
   Never draw a lookalike.
4. **The system's containers are stand-ins.** Bars, sheets, menus, alerts, search and swipe actions are the
   platform's own: draw a plain stand-in marked `data-westron-system="<part>"`. System bars
   (`data-westron-system="toolbar"`, `"navigation-bar"`, `"tab-bar"`) become the platform's native bars (SwiftUI
   `.toolbar`, `ToolbarItem(placement: .bottomBar)`, `Menu`, and `.searchable` / `DefaultToolbarItem(kind: .search)`
   for `data-westron-system="search"` inside a bar, taking the system's own Liquid Glass from OS 26), never a custom
   `safeAreaInset` bar or `floating: true` buttons (`decisions/0015`); `prototype check` refuses `data-floating` on a
   `westron-button` inside a `toolbar`, `navigation-bar` or `tab-bar`. Inside a `data-westron-system="toolbar"`
   stand-in on the web, draw token-styled native `<button>`s and `<div data-westron-system="search">` stand-ins with
   real `<span class="westron-icon" data-glyph="…">` glyphs (`ellipsis`, `magnifier`, `plus`). `westron-button` with
   `data-floating` is strictly for controls floating over content *outside* any system bar (wrapped in
   `<div data-westron-system="menu">` when it opens a system menu). A native control or picture that is no westron
   component (`<input>`, `<button>`, `<a href>`, `<img>`, `<select>`, `<details>` and the like) stands only inside a
   stand-in, a gap, a system part or a part of the product's own; reserve a raw native `<button>` inside
   `data-westron-system` for chrome the platform itself draws with no westron style (a system bar's items, an alert's
   choices, a menu's items, or a sheet navigation bar's Cancel). A stand-in, or a screen's root presented as one
   (`data-westron-system="sheet"` on a sheet's screen), draws a ground from the tokens, `canvas`, `sunken` or `surface`,
   so the picture reads; on the platforms the container keeps the system's own ground and material, and the brief says
   so.
5. **The themes as copies.** Set the page's theme on its `<html>`, `data-theme="light"`. Show each screen in the
   themes asked for, at least light and dark, as copies side by side, each root with its own `data-theme` (`light`,
   `dark`, `light-hc`, `dark-hc`). The copies draw the same.
6. **The pointer each screen is for.** Put `data-pointer="coarse"` around a phone's or a tablet's screen (on its
   device wrapper or its root), so that a desktop's browser draws it at a finger's sizes, 44 px targets and touch
   row heights, and `data-pointer="fine"` around a desktop's screen; never inside a screen, and the same for each of
   its theme copies.
7. **The page around the screens** is `var(--westron-color-background-muted)` on `<html>`, a step off every screen's
   canvas; not `sunken`, a sidebar's own ground, which also makes the canvas inside a device frame look washed out.
8. **Lists and trees.** The rows of a group abut, with no gap, so their highlights and a tree's guides join; a
   section's divider after a group, a Rule or a ListRow holding a labelled Rule, takes
   `margin-top: var(--westron-space-between-groups)`, so the grouping shows through space.
9. **Follow the patterns.** Where a pattern covers the job, mark its root `data-westron-pattern="<id>"` and keep its
   rules: its words, its one action, its text roles.

## The handoff annotations

- `data-westron-screen="<name>"` on each screen's root, and `data-westron-screen-state="empty|loading|error"` for a
  state of a screen, as a section of its own.
- `data-westron-to="<screen>"` on a link or a button that navigates.
- `data-westron-system`, `data-westron-pattern`, `data-westron-product="<name>"` on a composition of the product's
  own built from westron's components, and `data-westron-gap`, as above.
- `<aside data-westron-notes hidden>` inside the screen it is about, for what markup cannot say: a gesture, an
  animation's intent, a rule about the data, an assumption you made.

## Before you say it is done

1. Check it with `tools/westron prototype check <file.html>`, from a clone of westron. Where that is:
   - **a clone of westron** anywhere on the machine: run it there, with the prototype's absolute path.
   - **a Swift package built from the command line** (`swift build`): SwiftPM keeps a checkout at
     `.build/checkouts/westron/`, so `.build/checkouts/westron/tools/westron prototype check "$PWD/<file.html>"`.
     An Xcode project keeps its checkouts in DerivedData, not there, and a product that depends on westron by a local
     path has no checkout at all: use that path, or a clone.
   - `tools/westron` needs exactly the Xcode that westron's `.xcode-version` names, and on its first run it builds
     westron's tools, which fetches their dependencies over the network: about a minute and a gigabyte, cold
     (westron's decisions/0019, point 3(a)).

   Fix every problem; read the warnings. Where none of these is at hand, or the build cannot run, do not stop: check
   the page by `reference/handoff-format.md` yourself, and say plainly that the check did not run.
2. Look at it in a browser, every theme copy: open the page, or take a screenshot with whatever the product has
   (Playwright, a headless browser), and look at the picture. A screen you have not looked at is not done.
3. Print its brief, `tools/westron prototype describe <file.html>`, where the check ran, and read it as the platform
   agent will: every gap, note and question there is something they will ask.
4. Give the person the file's path, the screenshots, and the gaps and questions in a few lines.
