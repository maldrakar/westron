---
name: implement-prototype
description: Implements the screens of a westron prototype (an HTML page on westron's web library with data-westron-* annotations) in a product on a platform, such as SwiftUI. Use when asked to build, port or implement a prototype, mockup or HTML screen made with westron.
---

# Implement a westron prototype on a platform

A westron prototype says, in its markup, which westron components, options, states, tokens and patterns each screen
uses, and with its `data-westron-*` annotations which screen is which, where buttons go, what the system draws and
what westron lacks (the handoff format, `../prototype/reference/handoff-format.md`, a copy of westron's
`spec/prototypes/README.md`). Build its screens from that statement, never from its pixels or its CSS. Use this skill
together with the skill `westron`, whose rules hold throughout; paths here are relative to this file.

## Steps

1. **Get the brief.** Run `tools/westron prototype describe <file.html>` from a clone of westron, with the
   prototype's absolute path. In a Swift package built from the command line, SwiftPM keeps a checkout at
   `.build/checkouts/westron/`: `.build/checkouts/westron/tools/westron prototype describe "$PWD/<file.html>"`. An
   Xcode project keeps its checkouts in DerivedData, not there, and a product that depends on westron by a local path
   has none: use that path, or a clone. `tools/westron` needs exactly the Xcode that westron's `.xcode-version` names,
   and its first run builds westron's tools, fetching their dependencies over the network: about a minute and a
   gigabyte, cold (westron's decisions/0019, point 3(a)). The brief gives, per screen, its outline under the
   contracts' names with the SwiftUI call of each component's options, each text's role and color and each layout's
   tokens with their Swift members, then the gaps, the notes and the questions. If it reports problems instead, the
   prototype is not ready: say so and list them; do not guess around them. Where it cannot run, read the markup by
   the handoff format yourself (`../prototype/reference/handoff-format.md`, its worked example and brief in
   `../prototype/reference/examples/`) and say plainly that the brief was not generated.
2. **Map each part through westron's reference.** Read `../westron/context/index.md`, then the card of every
   component the brief names (`../westron/context/components/<id>.md`): take the call from the card, with the options
   the brief gives, and the options it leaves at their defaults as the card and the pattern say. Each token to its
   accessor (`../westron/context/tokens/*.md`); each text to `Text` with its text role and color.
3. **Follow the patterns.** For each `pattern` in the brief, read `../westron/context/patterns/<id>.md` and follow its
   rules and example, which win over the prototype's layout where they differ: a pattern says which system container
   holds the parts, which the prototype only stands in for.
4. **The system's parts are the system's.** Each `system` part becomes the platform's own container (a navigation
   bar, a toolbar, a tab bar, a sheet, a menu), not a drawing of the stand-in; each product part a view of the
   product's own composed from westron's components. System bars (`toolbar`, `navigation-bar`, `tab-bar`) become the
   platform's native bars (SwiftUI `.toolbar`, `ToolbarItem(placement: .bottomBar)`, `Menu`, and `.searchable` /
   `DefaultToolbarItem(kind: .search)` for `system` `search` inside a bar, taking the system's own Liquid Glass from
   OS 26), never a custom `safeAreaInset` bar or `floating: true` buttons (`decisions/0015`). Use `floating: true` only
   for controls floating over content *outside* any system bar.
5. **A gap is one of two kinds.** One that names a contract, `<id>: not on the web yet`, is westron's component,
   missing only on the web: build it with that component from its card (`../westron/context/components/<id>.md`),
   with the content the stand-in shows (a glyph, words), never from the stand-in's parts; its options, which the
   stand-in cannot show, come from the notes, or ask. One that names no contract is a component westron does not have:
   ask what it is to become (an existing component, a composition, or a westron issue draft).
6. **Ask before you guess.** Before building, put to the person, in one message: each gap that names no contract,
   each option of a contract's gap the notes leave open, each question (a raw value kept on purpose, a screen the
   prototype opens but does not draw), and each note that leaves a choice. Build the rest meanwhile if they allow.
7. **Never copy CSS values into code.** No size, color, spacing, radius, font or duration from the prototype's CSS, a
   question's raw value included: the token named in the brief, or the card's own look, or ask.
8. **Check by the product's rules.** Run the product's own checks, westron's raw-values lint where the product has
   `westron-lint.json` (`swift package westron-lint`), its tests and its accessibility checks; then take a screenshot
   of each screen in each theme the prototype shows and compare it with the prototype's by eye, not by pixels. Say
   where they differ and why (a system container, a platform's own look, a gap).

## What to report

Each screen built and where; each gap and question, asked or answered; each difference from the prototype and its
reason; the checks run with their output; the screenshots' paths.
