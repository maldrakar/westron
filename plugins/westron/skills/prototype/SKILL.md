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

- **The web library**: `westron/` beside this file, a copy of westron's `platforms/web/dist/` (`westron.css`,
  `westron.js`, `fonts/`, `licenses/`). Copy the whole directory next to the prototype you write, as `westron/`.
- **The components on the web and their markup**: westron's `platforms/web/README.md`, and each component's card,
  `../westron/context/components/<id>.md`. Today the web draws Button and Icon; every other component is a gap.
- **The tokens**: `../westron/context/tokens/*.md`; on the web each is `var(--westron-<path with dashes>)`,
  `color.text.secondary` as `var(--westron-color-text-secondary)`.
- **The patterns**: `../westron/context/patterns/<id>.md`; **the glyphs**: `../westron/context/icons.md`.
- **The Design System in Claude**, to browse the same components, tokens and patterns:
  <!-- PLACEHOLDER: the published Design System artifact's link, which the coordinator fills in when it is published. -->
  *not published yet.*
- **The handoff format**, whole: westron's `spec/prototypes/README.md`; a worked example:
  `spec/prototypes/examples/lists-empty.html` and its brief, `lists-empty.brief.md`.

In westron's own repository, link `platforms/web/dist/` instead of a copy.

## Rules

1. **Native elements with westron's classes.** Each component is the native element with `westron-<contract id>`,
   its options as `data-<option>="<value>"` with values its card allows, its states as the element's own (`disabled`,
   `aria-busy="true"`, `aria-expanded`), its slots as `westron-<id>__<slot>` children, its label in words or
   `aria-label`. A glyph is `<span class="westron-icon" data-glyph="<registry name>" aria-hidden="true"></span>`.
2. **Tokens only.** Every value in the page's own `<style>` is `var(--westron-…)`: layout, gaps, colors, radii,
   borders. Text takes a text role's five parts together (`--westron-typography-<role>-font-family`, `-font-size`,
   `-font-weight`, `-line-height`, `-letter-spacing`). No other stylesheet, font, SVG or library. A raw value you keep
   on purpose carries `/* westron-lint: allow <reason> */`; it becomes a question in the brief.
3. **Never restyle or imitate a westron component.** On a westron element, set only where it stands: margins, width,
   grid and flex placement. Where westron lacks a component, draw a plain stand-in from tokens that says, visibly,
   **Not a westron component yet**, and mark it `data-westron-gap="<what is missing>"`; for a contract not on the web
   yet, `data-westron-gap="<id>: not on the web yet"`. Never draw a lookalike.
4. **The system's containers are stand-ins.** Bars, sheets, menus, alerts, search and swipe actions are the
   platform's own: draw a plain stand-in marked `data-westron-system="<part>"`.
5. **The themes as copies.** Show each screen in the themes asked for, at least light and dark, as copies side by
   side, each root with its own `data-theme` (`light`, `dark`, `light-hc`, `dark-hc`). The copies draw the same.
6. **Follow the patterns.** Where a pattern covers the job, mark its root `data-westron-pattern="<id>"` and keep its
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

1. Check it: `tools/westron prototype check <file.html>` in a clone of westron, or in a Swift product from the
   checkout SwiftPM keeps, `.build/checkouts/westron/tools/westron prototype check "$PWD/<file.html>"`. Fix every
   problem; read the warnings. Where no westron checkout and no Swift toolchain is at hand, say that the check did not
   run.
2. Look at it in a browser, every theme copy: open the page, or take a screenshot with whatever the product has
   (Playwright, a headless browser), and look at the picture. A screen you have not looked at is not done.
3. Print its brief, `tools/westron prototype describe <file.html>`, and read it as the platform agent will: every
   gap, note and question there is something they will ask.
4. Give the person the file's path, the screenshots, and the gaps and questions in a few lines.
