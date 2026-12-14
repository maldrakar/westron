# westron

A design system for everyday and technical products with a cross-platform core and a native UI on each platform.

**Status:** phases 1 "Design language and tokens", 2 "Contract and Button on Apple", 3 "Primitives and forms (Apple)", 4 "Pilot components (Apple)", 5 "Patterns, documentation, agent context" and 6 "Web" are done; the next, 7 "Linux (GNOME)" and 8 "Android", are milestones on GitHub. Phase 6, closed on 2026-12-07 (decisions/0020), gave the web library's decision (#40), the tokens as CSS custom properties (#39), Button on the web with its catalog, Playwright tests, CI and snapshot references (#41), the raw-values lint's rules for CSS (#277), the Design System artifact's tree for Claude (#272), prototypes with their handoff to a platform agent (#273), the other ten components on the web (#42), the focus ring's tokens, `stroke.focus` and `space.focus-offset` (#156), and documentation (#36, decisions/0021): the DocC catalogs and the site, published at https://maldrakar.github.io/westron/. Phase 5, closed on 2026-12-01, gave five patterns, compositions of components for one job, as sources in `spec/patterns/` (decisions/0018); the Claude Code plugin for products, its skill and the reference generated from the sources (decisions/0016); `WestronContract`, the contracts' option enums for a product's shared code (decisions/0017); and the raw-values lint as a package plugin a product runs, `swift package westron-lint`, with a block for a product's `AGENTS.md` (decisions/0019). There are DTCG tokens in four themes with a palette generator and a contrast check, the Apple token output (`WestronTokens`, `WestronUI`), the component contract schema with its checks, the generator of API names, with the option enums in `WestronContract`, a module with no imports for shared code (decisions/0017), the public API parity lint, eleven components in SwiftUI (Button, Text, Icon, Surface, Rule, TextField, Checkbox, Chip, IconTile, ListRow and Disclosure; iOS and macOS, and compiled for watchOS except Disclosure, which has no system control there), a catalog app for iOS and macOS with screenshots, the accessibility audit and the snapshot matrix, CI and a Claude Code setup. The pilot product is [todo-app](https://github.com/maldrakar/todo-app): its screens decide which components come first, and it is the first to adopt westron's look.

## The idea

- **One design language and one data source.** Tokens, component contracts and design language documents live in this repository and belong to no single platform.
- **A native library for each platform.** Apple (iOS, iPadOS, macOS, watchOS) in SwiftUI, web, Linux (GNOME: GTK4 + libadwaita), later Android (Compose).
- **Identical names.** The values of variants, sizes and states are generated from the contract, so they match on every platform.
- **System controls over custom ones.** If a platform has a native component, westron gives it a style and extensions, not a replacement.

```swift
Button("Save") { save() }
    .buttonStyle(.primary, size: .m)
```

## How the work goes

The pilot platform is Apple. Components appear in SwiftUI first, then move to web and Linux from the same contracts.

Phases are tracked as [milestones](../../milestones), tasks as [issues](../../issues). Each component passes three approval gates, all held by the human: contract, screenshot matrix, release.

## What lives where

| Path | Contents |
|---|---|
| `decisions/` | Accepted decisions (ADR) |
| `design-language/` | Design language (phase 1) |
| `tokens/` | DTCG tokens and the mode resolver (phase 1) |
| `spec/components/` | Component contracts (phase 2) |
| `spec/patterns/` | Patterns: compositions of components, system containers and tokens for one job on a screen, with rules and an example; Markdown with front matter (decisions/0018), held by `tools/westron patterns check` |
| `platforms/apple/` | SwiftUI library and catalog app |
| `tools/` | Generators, checks and scripts |
| `plugins/westron/` | The plugin for products (Claude Code and Antigravity CLI `agy`): the skill, its generated reference, and the raw-values lint hook (decisions/0016, 0019) |
| `westron-lint.json` | What the raw-values lint checks: `platforms/apple/Sources/WestronUI`; a product keeps one of its own at the root of the package that depends on westron (decisions/0019) |
| `reports/` | Final research report |
| `research_notes/` | Research notes with sources |

Build and check commands are in [AGENTS.md](AGENTS.md).

## For agents in a product

westron's plugin gives an agent that builds a product's UI the rules and a reference generated from the contracts, tokens, icons and design language (decisions/0016). It ships manifests for both Claude Code and Antigravity CLI (`agy`).

In **Claude Code**, this repository is its marketplace. From a shell in the product's repository, for everyone who works in it (commit the `.claude/settings.json` it writes):

```sh
claude plugin marketplace add maldrakar/westron --scope project
claude plugin install westron@westron --scope project
```

The repository is public, so neither command needs credentials.

In **Antigravity CLI (`agy`)**, workspace `.agents/plugins.json` loads plugins only from inside the product's repository root (skipping `../`, absolute paths, and external symlinks) and scans each listed directory one level deep. `plugins/westron/install-agy.sh` sets it up at the project level from the product's repository root without touching global `~/.gemini/config/`:

1. **Self-contained copy mode** (works immediately in any repository — SwiftPM, Xcode project, web, or local path dependency):

   ```sh
   <path-to-westron>/plugins/westron/install-agy.sh
   ```

   (or `.build/checkouts/westron/plugins/westron/install-agy.sh` once SwiftPM has resolved westron). Copies the plugin into `.agents/plugins/westron` and lists `{"path": ".agents/plugins", "include_only": ["westron"]}` in `.agents/plugins.json` (merging into an existing `.agents/plugins.json`). Re-run it after bumping the westron revision to refresh the copy.

2. **SwiftPM checkout mode** (no copy in the repository; reads SwiftPM's resolved checkout directly):

   ```sh
   .build/checkouts/westron/plugins/westron/install-agy.sh --checkout
   ```

   Lists `{"path": ".build/checkouts/westron/plugins", "include_only": ["westron"]}` in `.agents/plugins.json`.

Agents outside Claude Code and `agy` read [`llms.txt`](llms.txt).

The product's own `AGENTS.md`, which every agent reads, takes [the block](plugins/westron/skills/westron/product-agents.md) between its `westron:begin` and `westron:end` markers: the rules in short, where the context is, and how to run the lint (decisions/0019). Copy it from the revision the product pins, or run `/westron:adopt` in Claude Code (`/adopt` in `agy`), which writes or refreshes it and proposes a `westron-lint.json`; where the product has only a `CLAUDE.md`, that file imports `AGENTS.md` with a line `@AGENTS.md`.

The raw-values lint runs in the package that depends on westron directly, over the paths its `westron-lint.json` lists:

```sh
swift package westron-lint
```

It is the lint of the westron revision the package pins and needs nothing but Swift, so the product's CI runs it after its build. It has rules for Swift and for CSS. A deliberate exception carries `// westron-lint: allow <reason>` (in CSS `/* westron-lint: allow <reason> */`) on its line or alone on the line above; the reason is required. In both Claude Code and `agy`, the plugin's hook (`plugins/westron/hooks/westron-lint.sh`) runs the lint after each edit of a listed Swift or CSS file and returns what it finds (in `agy`, via `overwriteResult` JSON); when it cannot check, for instance while the product's own build holds the package, it says so in a note and does not block the edit. A product without a `westron-lint.json` sees nothing of it.

## License

Code, tokens and contracts: [MIT](LICENSE). Design language texts in `design-language/`: [CC BY 4.0](design-language/LICENSE).

## Decisions

- [0001. A shared contract instead of a shared UI library](decisions/0001-shared-contract-not-shared-ui.md)
- [0002. Platforms and stacks](decisions/0002-platforms-and-stacks.md)
- [0003. Styles on top of system controls, and the API shape](decisions/0003-styles-on-system-controls.md)
- [0004. Data source formats](decisions/0004-source-formats.md)
- [0005. Workflow](decisions/0005-workflow.md)
- [0006. Pilot product: todo-app](decisions/0006-pilot-product.md)
- [0007. Licenses](decisions/0007-license.md)
- [0008. Apple: versions, toolchain, catalog and screenshots](decisions/0008-apple-toolchain-and-catalog.md)
- [0009. Tools in Swift](decisions/0009-tools-in-swift.md)
- [0010. Token structure, modes and the Apple output](decisions/0010-token-structure-and-modes.md)
- [0011. Icons and fonts](decisions/0011-icons-and-fonts.md)
- [0012. Color](decisions/0012-color.md)
- [0013. Typography, space, shape and motion](decisions/0013-typography-space-shape-motion.md)
- [0014. A small core of components; products compose the rest](decisions/0014-core-components-and-composition.md)
- [0015. Glass: a floating Button on the system's glass; the bars are the system's](decisions/0015-glass.md)
- [0016. Agent context: skills and generated files, no MCP server; two channels](decisions/0016-agent-context.md)
- [0017. WestronContract: the contracts' option enums, no imports, for shared code](decisions/0017-westron-contract.md)
- [0018. Patterns: compositions of components for one job, written as sources in `spec/patterns/`](decisions/0018-patterns.md)
- [0019. Rules for consumer repositories: a block for a product's AGENTS.md, the raw-values lint as a package plugin](decisions/0019-rules-for-consumer-repositories.md)
