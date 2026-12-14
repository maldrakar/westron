# westron: instructions for agents

westron is a design system for several products, everyday and technical: a single source (tokens, component
contracts, design language) and a native library on each platform. Its look is its own (decisions/0011, 0012, 0013).
The pilot platform is Apple (SwiftUI), the pilot product is [todo-app](https://github.com/maldrakar/todo-app)
(decisions/0006): its screens decide which components come first, and it is the first to adopt westron's look.

Phases 1 to 6 are done; phases are GitHub milestones, tasks are issues. Phase 3 "Primitives and forms (Apple)" gave
six components (Text, Icon, Surface, Rule, TextField, Checkbox), and their snapshot matrices passed the second gate
(decisions/0005). Phase 4 "Pilot components (Apple)", closed by the owner on 2026-11-24, gave the small core the pilot
composes its screens from (decisions/0014): Chip (#117), IconTile (#118), ListRow (#119) and Disclosure (#120), and
TextField's icon slots (#115), Rule's label (#116) and glass (#121), which is Button's option `floating` and no glass
Surface (decisions/0015). One pull request per issue, each contract approved under the owner's delegation and each
pull request merged by the owner, who holds the second gate. westron has eleven components on Apple. Phase 5
"Patterns, documentation, agent context", closed by the owner on 2026-12-01, gave what an agent building a product's
UI reads and runs (decisions/0016): the Claude Code plugin `westron` in `plugins/westron/`, its skill and the context
generated from the sources (#37), with `llms.txt` for other agents; five patterns in `spec/patterns/` (#35,
decisions/0018); `WestronContract`, the contracts' option enums for a product's shared code (#162, decisions/0017); and
the rules for consumer repositories (#38, decisions/0019): `WestronLint` and its package plugin, `swift package
westron-lint`, and the block for a product's `AGENTS.md`. Phase 6 "Web", led by the coordinator under the owner's
standing permission (CLAUDE.md) and closed by the owner on 2026-12-07, gave the decision on the web library and the
design channel (#40, decisions/0020); the tokens as CSS custom properties (#39); all eleven components on the web, with
the catalog, the Playwright tests, CI's job `web` and its snapshot references (#41, #42); the raw-values lint's rules
for CSS (#277); the focus ring's tokens, `stroke.focus` and `space.focus-offset` (#156); the web's glyphs and their
place in the icon registry (decisions/0011, notes of 2026-12-06 and 2026-12-07); the Design System artifact's tree
(#272); prototypes with their handoff to a platform agent (#273); and documentation (#36, decisions/0021): the DocC
catalogs and the site, published at `https://maldrakar.github.io/westron/`. The next phases are GitHub milestones,
phase 7 "Linux (GNOME)" and phase 8 "Android".
Order matters more than speed:
tokens (phase 1), then the contract schema, API generation, the parity lint, the snapshot matrix and the end-to-end
Button slice on Apple (phase 2), before a second component (`reports/`, section "Work plan").

## Where things are

| Path | What is there |
|---|---|
| `decisions/` | Accepted decisions (ADR). Read them before you change the approach |
| `design-language/` | Design language, chapters `00–09` (phase 1) |
| `tokens/` | DTCG 2025.10 tokens, the mode resolver `westron.resolver.json` (decisions/0010) and `palette.json`, the anchors the color ramps are generated from (decisions/0012) |
| `spec/components/<id>/` | Component contract `<id>.spec.yaml`, its decisions and reference screenshots (phase 2) |
| `spec/patterns/<id>.md` | Patterns: compositions of components, system containers and tokens for one job on a screen, with rules and an example; Markdown with front matter (decisions/0018), held by `tools/westron patterns check`; the approved ones are copied into the plugin's `context/patterns/` |
| `spec/conventions.md` | How each contract concept maps to platform API: SwiftUI authoritative, the web as implemented for the eleven components, GTK and Compose provisional |
| `spec/icons/icons.yaml` | Icon registry: westron's icon names, what each glyph draws, its SF Symbol, its web glyph (`lucide/shopping-bag`, or `none`), the default (decisions/0011) |
| `platforms/apple/Sources/WestronTokens/` | Token values as plain Swift with no imports, generated (decisions/0010) |
| `platforms/apple/Sources/WestronContract/` | The contracts' vocabulary: the generated option enums (`ButtonVariant`, `RuleAxis`), with no imports, for a product's shared code; `WestronUI` re-exports it (decisions/0017) |
| `platforms/apple/Sources/WestronUI/` | SwiftUI styles, components and token accessors: what products import |
| `platforms/apple/Sources/<Module>/<Module>.docc/` | The DocC catalogs of `WestronUI`, `WestronContract` and `WestronTokens`, generated wholly by `tools/westron generate` (`DocCCatalogs`, decisions/0021): landing pages, an article per contract in WestronUI, `Components/<Name>-Component.md`, and `GettingStarted.md`, copied from `platforms/apple/README.md`; built by `tools/apple/check.sh docs` |
| `platforms/apple/Sources/WestronCatalog/` | Registry of catalog entries and its host, and the snapshot matrices generated from the contracts; a pattern's Apple example runs there as an entry of its own, `Patterns/<Name>/`, its source the pattern's swift block (decisions/0018) |
| `platforms/apple/Sources/WestronLint/` | The raw-values lint's core, Foundation only (decisions/0019): its rules, picked by file extension (Swift's and CSS's, which list what they take as raw; JavaScript has none), the file walk and `westron-lint.json`; the library product `WestronLint` is for `tools/`, not for a product's code |
| `platforms/apple/Sources/westron-lint/`, `platforms/apple/Plugins/WestronLintPlugin/` | The lint's executable and the command plugin that runs it: `swift package westron-lint` in westron or in a package that depends on westron directly |
| `westron-lint.json` | What the raw-values lint checks: `platforms/apple/Sources/WestronUI` and the web's hand-written `platforms/web/src` (its CSS; not `generated/`) and the site's layout, `platforms/web/site`; a product keeps one of its own at the root of the package that depends on westron (decisions/0019, point 2.2) |
| `platforms/apple/Tests/WestronSnapshotTests/` | The snapshot matrix rendered in-process: a package test on macOS, and the catalog's hosted unit-test bundle `CatalogSnapshotTests` on iOS |
| `platforms/apple/Snapshots/` | The matrix's references, recorded on the CI runner: PNGs in Git LFS and the environment they were made in |
| `platforms/apple/Catalog/` | Catalog app (iOS + macOS) and its UI tests: screenshots, the accessibility audit, behaviour; the project is `project.xcproj` in Xcode 27 format, not `project.pbxproj` |
| `platforms/web/` | The web (phase 6, decisions/0020): plain CSS on native HTML elements, in the cascade layers `westron.tokens`, `westron.base`, `westron.components`. `dist/westron.css` and `dist/westron.js` are what a product takes, generated from `generated/tokens.css` (the semantic tokens as custom properties `--westron-<path>`, themes by `light-dark()`, `prefers-contrast` and `data-theme` on any element, control sizes by `pointer`, #39), the hand-written `src/base.css`, `src/components/<id>.css` (one per contract) and `src/westron.js`, and `generated/icons.css`; `dist/fonts/` holds the WOFF2 fonts. `catalog/` is the static catalog, one page per sheet of each contract's snapshot matrix in four themes, and `tests/` the Playwright tests, run by `check.sh`; both generated from the contracts where they can be. Its `README.md` says how it is used and checked |
| `platforms/web/Snapshots/` | The web matrix's references in Chromium and WebKit, recorded on the CI runner in Playwright's pinned container image: PNGs in Git LFS and the environment they were made in |
| `platforms/web/site/` | westron's documentation site's template, `page.html`, and layout, `site.css` (tokens only, in `westron-lint.json`): the site is built by `tools/westron site` (`tools/Sources/WestronTools/Site/`) from the agent context's sources into `.build/site/`, every component, token group, chapter and pattern a page, the components on the web drawn live; not committed (decisions/0021, point 3); it is published to GitHub Pages by running `.github/workflows/docs.yml` by hand from `main`, with DocC's output at `swift/` (`gh workflow run docs.yml --ref main`; point 4); its address is `https://maldrakar.github.io/westron/` |
| `platforms/web/design-system/` | The Design System artifact for Claude (#272, decisions/0020, point 5.1), from which designers build mockups and prototypes in westron's look: `project/`, the tree in the artifact type's format, generated by `tools/westron generate` from the tokens, the contracts with a web implementation, the design language, the approved patterns, the icons and `dist/`, and `source/`, its hand-written brand book and handoff section. Published by the coordinator or the owner, never by a generator; its `README.md` says how |
| `spec/prototypes/` | The handoff format of a prototype, a page on the web library that a platform agent implements (`README.md`, #273, decisions/0020, point 5.3), and its worked examples in `examples/`, each with its brief `<name>.brief.md`, which a test of `tools/` holds to `tools/westron prototype describe` |
| `spec/icons/web/` | The web's glyphs, one SVG per registry name, from Lucide (ISC), the filled ones from Tabler (MIT), with their licenses and `sources.json`, the sets' versions and licenses and the Feather notes; which glyph a name draws is the registry's `web` (decisions/0011, notes of 2026-12-06 and 2026-12-07); every name has one but `list`, `web: none`, which neither set draws and which draws the registry's default on the web until westron draws its own |
| `tools/` | Generators and checks: a separate SwiftPM package with the `westron` executable, and scripts for Apple; it depends on the root package by path, for `WestronLint` alone |
| `plugins/westron/` | The plugin for agents that build UI in a product with westron (decisions/0016), shipping both Claude Code's manifest (`.claude-plugin/plugin.json`, `hooks/hooks.json`, listed by `.claude-plugin/marketplace.json` at the root) and Antigravity CLI's native root manifest (`plugin.json`, `hooks.json`), with `install-agy.sh` for project-level `agy` setup (copy mode into `.agents/plugins/westron` or `--checkout` into `.build/checkouts/westron/plugins`). Its skill `skills/westron/`: the hand-written `SKILL.md`, the rules, and `context/`, generated by `tools/westron generate` from the contracts, tokens, icon registry, `spec/conventions.md`, design language and approved patterns: an index, a card and a details file per component, token and icon tables, the chapters, the patterns (`context/patterns/<id>.md`); beside `SKILL.md`, the hand-written `product-agents.md`, the block for a product's `AGENTS.md`, which `generate --check` holds to the names it writes (decisions/0019). `llms.txt` at the root points into it. The plugin's hook `hooks/westron-lint.sh` runs `swift package westron-lint` after an edit in a product whose `westron-lint.json` lists the file, handling both Claude Code and `agy` (`overwriteResult` JSON) payloads and tested end-to-end by `tools/westron-lint-hook-test.sh` in `tools/check.sh`; its skill `skills/adopt/` is `/westron:adopt` in Claude Code (`/adopt` in `agy`), which only a person starts. Its skills `skills/prototype/`, which writes a prototype on the web library and ships, generated, a copy of `platforms/web/dist/` in `westron/` and in `reference/` the handoff format, its example, the web markup of the components on the web and their list, and `skills/implement-prototype/`, which builds one on a platform from its brief (#273). `claude plugin validate .` checks the Claude Code manifests; `agy plugin validate plugins/westron` checks the `agy` manifest |
| `.claude/`, `.agents/` | Repository authoring setup for Claude Code and Antigravity CLI (`agy`): `.claude/` holds the skills (`/new-component`, `/implement-platform`, `/visual-check`, `/release`), path rules (`rules/apple.md`, `rules/tools.md` carrying both `paths:` and `trigger: glob` / `globs:`), subagents (`agents/spec-reviewer.md`, `agents/a11y-auditor.md`) and hook scripts (`hooks/post-edit.sh`, `hooks/stop-checks.sh`); `.agents/` mirrors them for `agy` without duplicating prose (`skills.json` -> `.claude/skills`, `rules.json` -> `.claude/rules`, `agents.json` -> `.agents/agents/` pointing to `.claude/agents/`, `hooks.json` -> `post-edit.sh` on `PostToolUse` and `stop-checks.sh` on `Stop`), with both hook scripts handling both tools' JSON contracts |
| `Package.swift` | SwiftPM manifest; it sits at the root because SwiftPM requires it |

## Commands

Toolchain: Xcode from `.xcode-version` (27.2, Swift 6.4.2), and for the web's tests, Node from `platforms/web/.nvmrc`
with the locked packages; nothing else. Scripts look in `/Applications` for an Xcode with exactly this version (27.2.1
will not do) or use `DEVELOPER_DIR` if it is set, and do not touch `xcode-select`. If you call `swift` or `xcodebuild`
directly, run `source tools/apple/xcode-env.sh` first.

```sh
tools/apple/check.sh package      # swift build + swift test (macOS), swift package westron-lint, and a type-check of
                                  # tools/apple/input-source.swift; locally the tests in three processes side by side,
                                  # on CI in one (WESTRON_PACKAGE_SHARDS=1 here too); the local gate leaves out
                                  # WestronUITests when a change touches nothing it reads (WESTRON_PACKAGE_SKIP); a
                                  # second package run in one checkout waits for the first
tools/apple/check.sh package-ios  # the same unit tests on the iOS simulator (boots iPhone 17 or $WESTRON_SIM_DEVICE)
tools/apple/check.sh platforms    # compile for iOS and watchOS
tools/apple/check.sh catalog      # build the catalog app and the UI tests
tools/apple/check.sh docs         # the DocC documentation of WestronUI, WestronContract and WestronTokens (decisions/
                                  # 0021): symbol graphs, docc convert --warnings-as-errors with each module's coverage
                                  # printed, a catalog <Module>.docc/ in its target's folder when there is one, merged
                                  # and made static in .build/docs/swift/ (WESTRON_DOCS_BASE_PATH, default
                                  # westron/swift); no simulator, no screen
tools/apple/check.sh a11y         # accessibility audit of every catalog entry on the iOS simulator (macOS: a11y macos);
                                  # a11y ios <test>… runs some of its five tests, WESTRON_ENTRY=<id>,… some entries
                                  # WESTRON_ENTRY_SHARD=<i>/<n> then every n-th of those entries, from the i-th
tools/apple/check.sh behavior     # the behaviour UI tests (Button, Checkbox, TextField, Icon, IconTile, Rule, Chip,
                                  # ListRow, Disclosure, the patterns choice-list-sheet, empty-state, form, errors and
                                  # loading)
                                  # on the simulator; behavior macos on the Mac, behavior ios <Class>… some classes,
                                  # --list the classes; WESTRON_BEHAVIOR_SHARD=<i>/<n> a shard of them (CI: nightly,
                                  # iOS in two shards)
tools/apple/check.sh format       # swift format lint; to fix: tools/apple/check.sh fix-format
tools/apple/check.sh all          # everything at once but a11y and behavior (package-ios included: boots the simulator)
tools/apple/check.sh forget       # forget the remembered passes: a check that passed in any worktree here on the same
                                  # files, arguments, toolchain and WESTRON_* settings is not run again, and one line
                                  # says when and where it passed; WESTRON_CHECK_CACHE=0 runs it anyway; never on CI

tools/apple/catalog-screenshot.sh ios   --entry environment --appearance dark   # prints the path to the PNG
tools/apple/catalog-screenshot.sh macos --entry environment                     # the same on macOS

tools/apple/snapshot-matrix.sh ios [--component button]   # every combination of every contract in four themes, and
                                                          # light at xSmall and accessibility5, with the supplements,
                                                          # rendered in-process (about 1 min); prints the path to
                                                          # index.html; --component rule,surface: those only
tools/apple/snapshot-matrix.sh macos                      # the same on macOS (about 15 s)
tools/apple/snapshot-matrix.sh compare <dirA> <dirB>      # pixel diff of two renders, one level of tolerance
                                                          # (--tolerance); exit 1 when one differs, but not for
                                                          # pictures a supplement marks not compared (glass on
                                                          # iOS): presence and size only; --strict compares them
tools/apple/snapshot-matrix.sh check ios|macos            # against the references; locally: exit 4, "the environment
                                                          # differs" (they are the CI runner's), so compare instead
git diff --name-only main...HEAD | tools/apple/audit-scope.sh  # the catalog entries a pull request's audit
                                                          # covers, from the branch's commits (not uncommitted ones)

tools/check.sh                    # build and test tools/, then the checks below (CI runs it on Linux)
tools/check.sh spec api-parity    # some of its steps: tools raw-values generate tokens contrast icons spec patterns
                                  # api-parity site locks audit-scope ci-scope a11y-retry check-cache pages web-image
                                  # (web-image: the workflows' Playwright image is the version package.json pins;
                                  # site: tools/westron site --out .build/site, its pages and links checked)
tools/westron lint raw-values     # no raw values in what westron-lint.json lists (WestronUI, platforms/web/src's and
                                  # platforms/web/site's CSS);
                                  # files given: those the list covers; prints the files checked and the exceptions;
                                  # exit 2: a usage or configuration error
swift package westron-lint        # the same lint through the root package's command plugin, as a product runs it
tools/westron lint api-parity     # WestronUI's and WestronContract's public API is exactly what the contracts give
tools/westron generate            # regenerate code from the sources: Apple's, the web's (platforms/web/generated/,
                                  # dist/westron.css and .js, catalog/, tests/generated/), the Design System
                                  # artifact's tree (platforms/web/design-system/project/), the prototype skill's copy
                                  # of dist/ and its reference (plugins/westron/skills/prototype/westron/ and
                                  # reference/), the agent context, the DocC catalogs (platforms/apple/Sources/<Module>/
                                  # <Module>.docc/)
tools/westron generate --check    # generated code matches a fresh generation
tools/westron icons check         # the icon registry spec/icons/icons.yaml is valid, and the web's glyphs in
                                  # spec/icons/web/ and its sources.json agree with it
tools/westron spec check          # every contract spec/components/*/*.spec.yaml passes the schema and its rules
tools/westron patterns check      # every pattern spec/patterns/*.md: front matter, sections, gaps, and its components,
                                  # tokens, icons and the names its example writes held to the sources and the API
tools/westron prototype check [FILE.html …]  # a prototype held to the handoff format (spec/prototypes/README.md):
                                  # classes, options, glyphs, annotations, tokens only; none given: the examples
tools/westron prototype describe FILE.html   # its brief for a platform agent: per screen, the contracts' names with
                                  # SwiftUI's spelling, the tokens' Swift members, the gaps, notes and questions
tools/westron site --out .build/site [--swift .build/docs/swift]  # westron's documentation site (decisions/0021,
                                  # point 3), in the web library, from the agent context's sources; then checks that
                                  # every page is there and every link and anchor resolves; --swift copies DocC's
                                  # output (check.sh docs) into swift/; not committed; CI's artifact site-web
tools/westron tokens check        # token files and the resolver: schema, subset, every mode combination
tools/westron tokens contrast     # WCAG 2 contrast of every declared pair in every theme (--all for the table)

platforms/web/check.sh test       # the web's computed styles against the tokens, behaviour, axe and ARIA snapshots in
                                  # headless Chromium, WebKit and Firefox (about 30 s); then Playwright's arguments
                                  # (--project=webkit, -g <title>); once before: npm ci there, then npx playwright
                                  # install chromium webkit firefox (platforms/web/README.md, "Checks"); the Stop hook
                                  # and the test gate run it for a change to the web where those are installed, and
                                  # otherwise say in one line that they did not, and why
platforms/web/check.sh render     # the web's snapshot matrix in Chromium and WebKit, four themes and two root font
                                  # sizes (about 10 s); prints the path to index.html; --out <dir> elsewhere
platforms/web/check.sh compare <dirA> <dirB>  # two renders, picture by picture; exit 1 when one differs
platforms/web/check.sh check      # against platforms/web/Snapshots/; locally: exit 4, "the environment differs" (the
                                  # references are the CI runner's), so compare instead
platforms/web/check.sh record     # write into platforms/web/Snapshots/ what changed beyond the tolerance, remove what
                                  # the matrix no longer makes; CI only (snapshot-references.yml), else exit 4
```

The scripts that use the iOS simulator or the Mac's screen (`check.sh package-ios`, `a11y`, `behavior`,
`catalog-screenshot.sh`, the iOS render of `snapshot-matrix.sh`) queue for it across every worktree on this Mac: a
second run prints once whom it waits for and waits, at most `WESTRON_LOCK_TIMEOUT` seconds (default 5400), then fails
saying so. Start them and let them queue; add no sleeps, retries or checks for other runs of your own
(`platforms/apple/README.md`, "One run at a time"). There is one simulator and one screen, so run the narrowest check
that covers the change, never a long one "to be sure": `WESTRON_ENTRY=<id>,… tools/apple/check.sh a11y ios <test>…`
for the entries a change touches (`audit-scope.sh` names them), `tools/apple/check.sh behavior ios <Class>` for a
component's class; the whole audit or every behaviour class holds the simulator, and every worktree queued for it, far
longer. A check of `tools/apple/check.sh` that already passed on identical files does not queue or run again: it
prints `check.sh: <check>: not run; it passed on these same files …`, a remembered pass, not fresh evidence; for a
real run set `WESTRON_CHECK_CACHE=0` (README, "Remembered passes").

A screenshot is how you see your work: open the PNG and look at it before you say "done".
Parameters: `--entry <id>` (default `environment`), `--appearance light|dark`, `--contrast standard|high`,
`--dynamic-type xSmall…accessibility5`, `--device "<simulator>"` (default `iPhone 17` or `$WESTRON_SIM_DEVICE`),
`--out <file.png>`. Without `--out` the PNG goes to `.build/screenshots/<platform>-<id>[-<theme>][-hc][-<size>].png`,
the log to `.build/logs/`. Bold Text and a scroll position have no option yet: set
`TEST_RUNNER_WESTRON_LEGIBILITY_WEIGHT=bold` or `TEST_RUNNER_WESTRON_SCROLL_ANCHOR=<0…1>` before the command, with
`--out`, since the file name does not show them. The test runner inherits them: set them on the command only, since an
exported value silently applies to every later capture. On macOS, screenshots need Automation Mode enabled once
(`platforms/apple/README.md`).
The snapshot matrix (#24, #92): `tools/westron generate` writes each component's matrix from its contract into
`WestronCatalog/Generated/`, unit tests render it in-process, and the render goes to
`.build/snapshot-matrix/<platform>/` (`--out <dir>` elsewhere). The text sizes, the parts of a sheet that does not fit
at one, and the supplementary sheets for what no contract option sets ("not a contract option") are hand-written in
the catalog, not generated (`platforms/apple/README.md`, "Snapshot matrix"). Compare only renders from the same
environment (decisions/0008): locally, render before and after a change and `compare` them. The references in
`platforms/apple/Snapshots/` are the CI runner's and are recorded only there. The second approval gate's review
surface is the CI job `snapshots`, a leg a platform: its report of what changed against the references and the full
page of the render (the job summaries and the artifacts `snapshot-diff-<platform>` and `snapshot-matrix-<platform>`).
CI (decisions/0008, notes of 2026-11-20, 2026-11-21 and 2026-12-04): `.github/workflows/ci.yml` on every pull request
and push to `main`. The tools run on Linux every time; the Mac jobs only for what a change touches, as `mac-scope`
decides from the changed paths (`tools/apple/ci-scope.sh`, with the Stop hook's rules, `stop-checks.sh --rules`; a
change to ci.yml, the scope scripts `ci-scope.sh` and `ci-scope-base.sh`, the hook or a path no rule places runs
everything, another script only the jobs that run it, if any): on a pull request the Apple package and catalog, each
step for its own inputs, among them "Documentation (DocC)" (`check.sh docs`, its site one tar in the artifact
`docs-swift`), which a change to a documentation catalog, `platforms/apple/Sources/<Module>/<Module>.docc/`, takes
alone, with `format` for a Swift file in one (decisions/0021, point 5.2), and the accessibility audit of the
components it changes;
`snapshots`, which checks the matrix against the references in two legs side by side, macOS and iOS (about 20 min,
decisions/0008, the note of 2026-12-05 on #263), on a pull request that changes what the render reads, and on a push to
`main` when it changed since the head of the last push run on `main` that succeeded (`tools/apple/ci-scope-base.sh`), so
that a cancelled or failed run is checked again. Documents alone take no Mac job, nor does the web (`platforms/web/` and
`spec/icons/web/`), the references alone `snapshots` alone, and a push to `main` never repeats `apple` (the jobs'
comments say why). The web has a Linux job of its own, `web` (#41, decisions/0020, point 4), in Playwright's
container image pinned to the version `platforms/web/package.json` pins (the step `web-image` of `tools/check.sh`
holds the two together): `check.sh test`, then the matrix rendered (the artifact `snapshot-matrix-web`) and checked
against `platforms/web/Snapshots/` (on a failure `snapshot-diff-web`, Playwright's report; the job summary says what
changed, was added or removed; the catalog goes up as `catalog-web`), about 5 min. `mac-scope` decides it too, its
output `web`: a change to the web but its Markdown, to its references, the contracts, the icon registry, the tokens,
the generators or Git LFS's settings, on a pull request and on a push to `main` as `snapshots`. Without references, or
with references from another environment, a pull request passes with a warning and a push to `main` fails;
`accessibility-audit.yml`, the full audit and the behaviour UI tests on iOS and macOS, every night on `main` and by hand
with no inputs for a release, and on a branch only as a targeted run of what the branch needs, the entries and the
classes it names (`gh workflow run accessibility-audit.yml --ref <branch> -f entries=chip -f behavior=ios -f
classes=ChipBehaviorTests`; the inputs are in the workflow's header); `snapshot-references.yml` records the references
and commits them to that branch: by the label `record-snapshots` on a pull request every platform's (the web's first,
in its Linux job, then Apple's), by the label `record-snapshots-web` the web's alone, with no Mac job, or by hand
(`gh workflow run snapshot-references.yml --ref <branch> [-f platforms=all|apple|web]`). Record them on the pull
request that changes what the render draws, run its checks again (a commit a workflow pushes starts none: close and
reopen the pull request), and merge only then, or the push to `main` fails.
`docs.yml` publishes westron's documentation site to GitHub Pages, `https://maldrakar.github.io/westron/`, only by
hand, `gh workflow run docs.yml --ref main` (decisions/0021, point 4): a Mac job builds DocC (`check.sh docs`), a
Linux job the site with it (`tools/westron site --swift`) and uploads it with `actions/upload-pages-artifact`, and a
job `deploy` publishes it, on `main` only; on a branch the run builds the artifact `github-pages` and deploys nothing.
It costs one Mac job a run; nothing on a pull request runs it, so a change to it takes no Mac job. The
repository's Pages source is "GitHub Actions".
Before you push, know what the push will cost: `git fetch origin main && git diff --name-only --no-renames
origin/main...HEAD | tools/apple/ci-scope.sh` prints the Mac jobs a pull request of the branch's commits starts
(`apple` and its steps, `snapshots`, and `web`, the Linux job of the web; on stderr, why everything runs, when the
rules change, a path no rule places or there is no base), as `mac-scope` decides on CI, and the same paths into
`tools/apple/audit-scope.sh` the entries its audit takes. Documents alone are green in about 3 minutes; a change to Swift sources or the scripts a Mac check runs
waits 30–50 minutes for Mac jobs. So documents that can go apart from code go in a pull request of their own, rather
than wait for the code's Mac jobs.

## Rules

1. **Contract before code.** A component is implemented from an approved contract in `spec/components/`.
   If implementation reveals a gap, fix the contract first, then the code (decisions/0005).
2. **Tokens only.** `WestronUI` and the web's CSS in `platforms/web/src` have no raw colors, sizes, spacing, radii,
   opacity or animations. A deliberate exception is marked `// westron-lint: allow <reason>` (in CSS
   `/* westron-lint: allow <reason> */`); a marker with no reason is a violation of its own.
3. **A system control beats our own.** If the platform has a native component, westron provides a style
   and extensions, not a wrapper; there are no prefixes like `WButton` (decisions/0003).
4. **Identical names are generated.** Values of variants, sizes and states come from the contract
   through the generator. Generated files are not edited by hand.
5. **Parity is recorded.** A difference between platforms without an entry in the contract's `platforms` block is a bug.
6. **A new component only for a pilot need.** The contract has its `consumers` field filled in.
7. **Evidence, not claims.** Instead of "tests passed": the command and its output, or a screenshot. A check that
   `tools/apple/check.sh` answered from its record is quoted as its line, a remembered pass, not as a run.
8. **Minimum OS matches the pilot:** iOS 17, macOS 14, watchOS 10. Newer APIs go behind
   `if #available` (decisions/0008).
9. **Language.** Everything written in the repository is in English: documents, decisions, comments, messages,
   UI strings, commit messages, issues and pull requests. Proper names keep their spelling (the pilot's canvas
   "Todo — дизайн"). Talk to the human in their language.

## Decisions

- [0001](decisions/0001-shared-contract-not-shared-ui.md) a shared contract instead of a shared UI library
- [0002](decisions/0002-platforms-and-stacks.md) platforms and stacks
- [0003](decisions/0003-styles-on-system-controls.md) styles on top of system controls and the shape of the API
- [0004](decisions/0004-source-formats.md) source data formats
- [0005](decisions/0005-workflow.md) workflow and the three approval gates
- [0006](decisions/0006-pilot-product.md) the pilot product and its screens
- [0007](decisions/0007-license.md) licenses
- [0008](decisions/0008-apple-toolchain-and-catalog.md) Apple: versions, toolchain, catalog and screenshots
- [0009](decisions/0009-tools-in-swift.md) tools in Swift
- [0010](decisions/0010-token-structure-and-modes.md) token structure, modes and the Apple output
- [0011](decisions/0011-icons-and-fonts.md) icons and fonts: Onest, the system font, Geist Mono; platform and own icons
- [0012](decisions/0012-color.md) color: the cobalt palette, solved into ramps for each theme
- [0013](decisions/0013-typography-space-shape-motion.md) typography, space, shape and motion of direction B
- [0014](decisions/0014-core-components-and-composition.md) a small core of components; products compose the rest
- [0015](decisions/0015-glass.md) glass: a floating Button on the system's glass; the bars are the system's
- [0016](decisions/0016-agent-context.md) agent context: skills and generated files, no MCP server; two channels
- [0017](decisions/0017-westron-contract.md) WestronContract: the contracts' option enums, no imports, for shared code
- [0018](decisions/0018-patterns.md) patterns: compositions of components for one job, written as sources in `spec/patterns/`
- [0019](decisions/0019-rules-for-consumer-repositories.md) rules for consumer repositories: a block for a product's AGENTS.md, the raw-values lint as a package plugin
- [0020](decisions/0020-web-library-and-design-channel.md) the web library: styles on native elements, no custom elements; the design channel built on it, the Design System artifact, prototypes and their handoff
- [0021](decisions/0021-documentation.md) documentation: DocC catalogs generated inside the three public targets, built with the toolchain's own docc, no package dependency; a site written in westron's web library, built by the tools, not committed

The final research report, with sources: `reports/`.
