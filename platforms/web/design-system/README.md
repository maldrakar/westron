# The Design System artifact

westron as a Design System artifact for Claude (#272, decisions/0020, point 5.1): a published system from which a
designer, with Claude, builds mockups and prototypes in westron's real look, written in the names a product's code
has, then hands them to an agent that implements them on a platform (#273).

## What is here

- `project/`: the artifact's file tree, in the type's format. **Generated** by `tools/westron generate` (the generator
  `DesignSystemArtifact`, `tools/Sources/WestronTools/DesignSystem/`); `generate --check` holds it, so never edit it:
  change a source and generate again.
- `source/README.md` and `source/prototype-handoff.md`: the hand-written brand book and handoff section. The generator
  fills their `{{placeholders}}` (the components, the ones not on the web yet, the patterns, the pointer's sizes) and
  fails when they name a `--westron-…` property westron's stylesheet does not declare, a `westron-<id>` class no
  contract has, or a `data-glyph` the icon registry lacks.

The tree:

| Path | From |
|---|---|
| `README.md` | the brand book: `source/README.md`, filled |
| `design-language-<nn>-<name>.md`, `pattern-<id>.md`, `icons.md`, `motion.md`, `prototype-handoff.md` | the sections, in path order: the chapters of `design-language/`, the approved patterns of `spec/patterns/` (their examples are SwiftUI), the icon registry, the motion tokens and `source/prototype-handoff.md`; at most 24, or the generator fails |
| `tokens.json` | the tokens in four themes, in the type's grammar: each token named as westron's custom property without `--`, its usage note from its description, use and contrast grounds; text roles as type styles; shadows per theme |
| `fonts/` | `dist/fonts/`: Onest and Geist Mono, WOFF2, with their OFL texts |
| `components/bundle.css`, `bundle.js` | `dist/westron.css`, its font URLs pointed at `../fonts/`, and `dist/westron.js` with the namespace `window.westron` the type asks for |
| `components/index.d.ts` | each component's options, states and slots as types, for documentation |
| `components/<Comp>/README.md`, `preview.html` | each contract with a web implementation (`src/components/<id>.css`): its markup, options, states, rules, accessibility and SwiftUI spelling; the preview draws the web catalog's own cells |
| `components/Cover/preview.html` | the cover |
| `components/licenses/` | the glyphs' licenses, which `bundle.css`'s notice names |
| `assets/Icons/` | the web glyphs, uploads, and the group's `README.md` naming their ink |
| `design-system.json` | the index, with no asset records and no `lastChange` (below) |

What the tree leaves out, and why: the control heights and the hit target (`size.control.*`, `size.target.minimum`),
which follow the pointer under `@media (pointer: coarse)`, so a value in the page's unlayered `tokens.css` would pin
one pointer's (the README lists them, and `bundle.css` declares them); and motion, which the type has no family for (the
section "Motion" lists it, and `bundle.css` declares it). The page compiles `tokens.css` from `tokens.json`, unlayered,
so it wins over westron's `westron.tokens` layer. Within a theme set by `data-theme` the values are the same
(`platforms/web/tests/design-system.spec.mjs` checks every color, shadow, space, radius, stroke and opacity in each
theme), so a reader's edit of a token on the page reaches westron's components too. Where no `data-theme` is set they
are not: the page's `:root` block holds the first theme's values, `light`, while westron's own follow the person's
light or dark setting and `prefers-contrast: more`, and `color-scheme: light dark` still lets the browser draw its own
parts dark. So a Design artifact or a prototype built on this system always sets `data-theme` on its root, as the
brand book and `prototype-handoff.md` say, and the same test records the unset case, so that these documents cannot
drift from it.

## Publishing

Only the coordinating agent or the owner publishes, with the artifact type's tool; a generator never does, and the
tree holds nothing that changes per publication. At publication:

1. Generate on the commit to publish (`tools/westron generate`), from `main` while westron has no tags.
2. Upload each `project/assets/Icons/<name>.svg` to the group `Icons`, and write its record into the index:
   `assetGroups.Icons.files.<name>.svg` = `{"name", "blob", "size", "type"}`, the blob's id from the upload.
3. Set the index's `lastChange`: `by`, `at` (the time of publication), `via` (such as `westron@<commit>`) and a
   one-line `note`.
4. Publish `project/` as the system; `createdOnFiles.at` stays the date the system was first made.

The look is checked locally, before publishing, by `platforms/web/check.sh test`: it renders each preview as the page
frames it, with the tree's own `tokens.json`, bundle and fonts, in the four themes, and writes screenshots to
`platforms/web/.build/design-system/`.
