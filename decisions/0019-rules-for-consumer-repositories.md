# 0019. Rules for consumer repositories: a block for a product's AGENTS.md, and the raw-values lint as a package plugin

Date: 2026-11-28. Status: accepted on 2026-11-29 (#38) by the coordinating agent, to whom the owner delegated phase
5's decisions on 2026-11-28, with the recommended answer to each of the eight questions (below, "Questions answered").
Note of 2026-11-29: gap G4, which section 2 names twice, is answered with no token (below, "Note of
2026-11-29"). Note of 2026-12-06: the rules for CSS of point 2.7 are built (below, "Note of 2026-12-06"). Note of
2026-12-14: the plugin's lint hook and project-level setup also support Antigravity CLI (`agy`) (below, "Note of
2026-12-14").

## Context

Issue #38 asks for "rules for consumer repositories: a template for the 'UI only from westron' rule in a product's
`CLAUDE.md`, and the raw-values lint". decisions/0016 orders it last in phase 5 before the web and promises, in its
point 2, "a paragraph for the product's `AGENTS.md` (#38)", through which agents outside Claude Code reach the context.

What westron gives a product today, verified in this repository on 2026-11-28:

- **The context.** The Claude Code plugin `westron` (`plugins/westron/`, listed by `.claude-plugin/marketplace.json`):
  a hand-written `SKILL.md` with seven rules and "When westron lacks something", over the generated `context/`. Plain
  files for other agents through `llms.txt` at the root. A product installs the plugin with two commands
  (`README.md`, "For agents in a product"); nothing is written into the product's own instructions.
- **The lint.** `tools/westron lint raw-values [FILE.swift | DIRECTORY …]`, in the separate package `tools/`
  (`tools/Sources/WestronTools/RawValues.swift`, tests in `tools/Tests/WestronToolsTests/RawValuesTests.swift`). It
  matches nine patterns by kind: color (`Color(red:`, `UIColor(…`, `#colorLiteral(`, a hex string), font (`size:`,
  `.tracking(`), size or spacing (`CGFloat = n`, 19 layout labels such as `width:`, `spacing:`, `cornerRadius:`,
  `.padding(n)`), opacity or scale, animation (`duration:`, `response:` …); 0 is allowed, and 1 for opacity and scale.
  It skips comments. An exception is `// westron-lint: allow <reason>` on the line or on the comment line above; the
  reason is not checked (`rawLine.contains(allowMarker)`). Without arguments it reads `platforms/apple/Sources/WestronUI`
  (`RawValues.defaultRoots`), where it accepts 12 marked exceptions, every one with a reason. It prints
  `path:line:column: raw value (kind) …` to stderr and exits 1 on a violation, 0 otherwise. It runs in
  `tools/check.sh` (step `raw-values`, also on Linux in CI) and in the hook `.claude/hooks/post-edit.sh` after an edit
  of a file in `WestronUI`.
- **Can it be pointed at another directory?** Yes, without a code change: it takes files and directories as
  arguments. The script `tools/westron` changes to westron's root first, so a product's relative paths resolve there;
  `swift run --package-path <westron>/tools westron lint raw-values <paths>` from the product's directory keeps them
  relative to the product. Both were run against todo-app (Appendix).
- **The skill's last line** says "If westron's repository is at hand, `tools/westron lint raw-values <files or
  directories>` there finds raw values in a product's Swift files". It does not mention the marker.

What the pilot shows (todo-app at `0162887`, read only; the check of #37 on the branch `evidence/37-pilot-check`).
The pilot is evidence of what a product's UI code contains and needs (its targets, its CI, the kinds and counts of raw
values), not a reference: some of what it does today may be wrong (the owner, 2026-11-28). So no rule below follows
from "the pilot does it this way"; each is justified from westron's own decisions, and what the rules would flag as
wrong in the pilot is listed apart (point 2.8).

- **No westron dependency on `main` yet.** The check of #37 used a local path dependency in a copy; its answer plans a
  URL dependency in the root package (`todo-core`), whose shared code would import `WestronTokens` and
  `WestronContract`, and `Apps/Apple`'s `TodoAppleUI` importing `WestronUI`. westron has no tags, so a product pins a
  revision.
- **Instructions.** A `CLAUDE.md`, no `AGENTS.md`; no project `.claude/settings.json`, so no plugin and no hook.
- **Toolchain.** Swift 6.4.0 from swift.org through swiftly (`.swift-version`), Xcode 27.1 for the Apple SDKs. CI has a
  Linux job (build, tests, wasm32) and a macOS job. westron's `tools/westron` requires exactly the Xcode of westron's
  `.xcode-version` (`tools/apple/xcode-env.sh`); that rule is westron's, not a product's.
- **Where its look lives.** In shared code that does not import SwiftUI: `Sources/DesignSystem` (its colors as
  `RGB(hex:)`, fonts, motions, shadows) and the per-layout metrics of the features (`Sources/Features/*/…+Metrics.swift`,
  "the numbers the screen's components are drawn with … in points"), handed to SwiftUI views in
  `Apps/Apple/Sources/TodoAppleUI`. The lint finds 12 raw values in those views, 167 in `Sources/Features`, 30 in
  `Sources/DesignSystem`, 205 in `Apps/Apple/Tests` (Appendix, M1).
- **The check of #37 could not run the lint** (its Q15): "it would build inside westron's checkout, which this spike
  must not touch", and "the skill never says how a product marks a deliberate raw value". The agent knew the marker
  only from westron's `AGENTS.md`, which the harness happened to load.

## Decision

Proposed by the coordinating agent's implementer, 2026-11-28.

### 1. The block for a product's AGENTS.md

1. **Its text, in full.** Short, since a product's agents read it on every task; the rules' reasons are in the skill.

   ```markdown
   <!-- westron:begin (from westron's plugins/westron/skills/westron/product-agents.md; refresh it there, do not edit it here) -->
   ## UI from westron

   This product's UI is built from westron (https://github.com/maldrakar/westron), a design system: components,
   tokens and patterns; on Apple, the Swift modules `WestronUI`, `WestronTokens` and `WestronContract`.

   - **Read westron's context before writing UI.** In Claude Code it is the skill `westron` of the plugin
     `westron@westron`. Other agents read `llms.txt` of the westron checkout the package resolved
     (`.build/checkouts/westron/llms.txt`), else https://github.com/maldrakar/westron/blob/main/llms.txt. Where the
     context and the pinned package differ, the package's declarations win.
   - **Only westron's components, tokens and patterns.** A westron component where its card fits the job; else the
     system's control as it is; else a view of the product's own, composed of westron's components and laid out in
     its tokens. Never a control of the product's own that redraws or imitates one of westron's.
   - **No raw values**: no literal color, font size, padding, spacing, frame size, corner radius, line width,
     opacity, shadow, duration or spring in UI code or in the models it reads; use the token. A deliberate exception
     carries `// westron-lint: allow <why no token fits>` on its line or alone on the line above.
     `swift package westron-lint` checks the paths `westron-lint.json` lists; CI runs it.
   - **Models keep westron's vocabulary, not its values.** Shared code that cannot import SwiftUI names the option
     enums of `WestronContract` and `Westron.Icon` and `Westron.Category` of `WestronTokens`, and holds no size,
     color, font, radius, spacing or duration.
   - **When westron lacks something,** compose it from westron's core components where their cards allow it, or use
     the system's control; do not add a component of the product's own that imitates a westron one. The gap goes to
     westron as an issue (https://github.com/maldrakar/westron/issues): the product, the screen, what it needs and
     what stands in for now. Draft it; open it when a person asks.
   <!-- westron:end -->
   ```

   It covers what #38 asks: UI only from westron (decisions/0003, 0014), where the context is (decisions/0016), what to
   do when westron lacks something (decisions/0014's composition, then an issue, as `SKILL.md` says), the exception
   marker and how to run the lint (point 2), and the models' vocabulary (decisions/0017, point 4). It repeats the
   skill's rules 1, 2 and 7 in one line each, because an agent outside Claude Code may read nothing but this block, and
   because the check of #37 showed that the marker reached the agent only by accident.
2. **Where it lives.** `plugins/westron/skills/westron/product-agents.md`, hand-written, beside `SKILL.md` and outside
   the generated `context/` (which the generator owns: a file it does not write there is stale). It ships with the
   plugin, since an installed plugin is its directory copied (decisions/0016, open point 1 as built). `context/index.md`
   and `llms.txt` link it (generated).
3. **How it is held true.** By `tools/westron generate --check`, which `tools/check.sh` already runs: the context
   generator (`AgentContext`) reads the file and fails when the text between the markers is missing or longer than 30
   lines; when a backticked westron name (`WestronContract`, `Westron.Icon` …) is not in `ContextNames`, the names
   generation already looks up in the token model and WestronUI's reviewed API; when the marker it writes is not
   `RawValues.allowMarker` followed by a reason; when the command, the configuration file's name or the issues URL is
   not the one the lint and `SKILL.md` use; or when a path into the plugin does not exist. A rename on either side then
   fails CI, as a renamed name in the generator's own prose does today. Generating the whole text from Swift strings was
   weighed and not taken: it is prose a person reviews, as `SKILL.md` is, and only its names need the check.
4. **How a product takes it.** Two ways, one text:
   - *In Claude Code:* `/westron:adopt`, a command of the plugin that only a person starts. It writes the block into
     the product's `AGENTS.md`, or replaces the text between the markers where the block is already there. Where the
     product has no `AGENTS.md` (todo-app has only a `CLAUDE.md`), it proposes creating one with the block and adding
     `@AGENTS.md` to `CLAUDE.md`, as westron's own `CLAUDE.md` does. The reason is westron's, not the product's habit:
     decisions/0016, point 2, sends agents outside the Claude family to "a paragraph for the product's `AGENTS.md`",
     and a block only in `CLAUDE.md` reaches Claude Code alone. It proposes a `westron-lint.json` (point 2) from the
     product's packages and asks which paths to list; shows the diff, and commits nothing. Where both `AGENTS.md` and
     `CLAUDE.md` exist and `CLAUDE.md` has no line `@AGENTS.md`, it also proposes adding that line, so that Claude
     Code reads the block too (added on 2026-11-29, from the review of the pull request).
   - *By hand:* copy the block from the file at the revision the product pins. To refresh, replace what stands between
     the two markers.
   The markers make the block a unit a tool can find and replace, and say where it comes from; the product's own text
   stays outside them.

### 2. The lint for a product

1. **A SwiftPM command plugin of the root package: `swift package westron-lint`.** The lint's core (its rules, the
   file walk, the configuration) moves from `tools/` into a target `WestronLint` of the root package, with no
   dependency beyond Foundation, as `RawValues.swift` already is. An executable target `westron-lint` and a command
   plugin with the verb `westron-lint` run it; the plugin is a product (`.plugin`), so a package that depends on
   westron can run it. Reasons, measured (Appendix):
   - *It runs the lint of the revision the product pins*, with no path to find: SwiftPM builds it from the same
     checkout as `WestronUI`. This answers decisions/0016's open point 2 for the lint.
   - *It is light.* The core alone builds cold in 4.8 s and fetches nothing (M3); a product that never runs the plugin
     builds little more: SwiftPM compiles the plugin's one source file into `.build/plugins/cache/` on every build of a
     package that depends on westron, and builds neither `WestronLint` nor the executable until the plugin runs
     (corrected on 2026-11-29: it read "builds nothing more, since SwiftPM builds only the targets a command needs",
     which piece 1's measurement disproved; "Consequences" says the same). The `westron` executable of `tools/`
     takes 59 s cold, fetches 255 MB of four packages (swift-syntax, Yams, swift-json-schema, swift-collections) and
     writes 1.0 GB, on macOS with swift-syntax's prebuilt libraries (M2); on Linux it was not measured.
   - *It needs nothing but Swift*, which every product with a Swift package has, on macOS and on Linux: the plugin was
     run from a dependent package with Xcode 27.1's Swift; westron's exact-Xcode rule (AGENTS.md, "Commands") stays
     westron's own, since the plugin does not go through `tools/westron`.
   - *CI without Claude runs it* as a step of the product's existing jobs (the pilot: its Linux job, after `swift
     build`).
   - *tools/ stays what it is.* `tools/` is separate so that its dependencies never reach products (`tools/Package.swift`,
     decisions/0009); the lint is the one tool a product runs, and its core has no dependencies, so it moves to where
     products already are. `tools/` keeps `westron lint raw-values` and the lint's tests by depending on the root
     package by path and on a library product `WestronLint`, whose comment says it is for tools, not for products'
     code (as `WestronCatalog` is for the catalog app). The tests keep running on Linux in `tools/check.sh`.
   - *Verified limits* (M4): the plugin of a package is available to the packages that depend on it directly, not
     transitively; a direct dependency with no product used is enough. A command plugin may read outside its package's
     directory under macOS's plugin sandbox. In todo-app the plugin runs from the root package, which will depend on
     westron directly, and `Apps/Apple`, which will depend on it for `WestronUI`, can run it as well.
2. **What it reads: `westron-lint.json`**, at the root of the package that depends on westron, in the product's
   repository:

   ```json
   {
     "rawValues": {
       "paths": ["Apps/Apple/Sources/TodoAppleUI/ListsScreen", "Sources/Features/TaskViewList/MovePicker.swift"],
       "exclude": ["Apps/Apple/Sources/TodoAppleUI/ListsScreen/ListsDragGesture.swift"]
     }
   }
   ```

   Paths are files or directories relative to the file's directory; a directory is read recursively; `exclude` takes
   the same forms. JSON, because Foundation reads it, so the core keeps no dependency. The product lists the code that
   has moved to westron, its views and the models they read, and widens the list screen by screen. The reason is
   westron's: its rules hold UI built from westron (decisions/0016, point 5, moves a product screen by screen, and
   its check is "the raw-values lint passes on the moved screens"); code still drawn by a product's own design system
   uses no westron token, so every literal in it is a finding with no token to take its place yet. The pilot shows the
   scale of that (420 raw values in its sources and tests, M1), not the reason. Tests are left out because they are
   not UI: a test may assert a number a token resolves to. With no arguments the plugin reads the listed paths; with
   files as arguments it reads those of them the list covers and skips the rest, so a hook can pass every edited file.
   westron itself gets a
   `westron-lint.json` listing `platforms/apple/Sources/WestronUI`, which replaces `RawValues.defaultRoots`, so westron
   runs its lint the way a product does.
   *Links and hidden names (added on 2026-11-29, from the review of the pull request):* one rule for the whole run and
   for files given as arguments, since they disagreed (a linked file in a listed directory that points outside was
   read by the one and skipped by the other, and a link `Screens/loop -> ..` made a directory of 7 files report 254).
   A file is covered by where it really is: every path, listed, excluded, given or met in a directory, is taken with
   its symbolic links resolved, and a file is covered when that real path is inside a listed path, below it in no
   hidden directory, and inside no excluded path. The walk of a directory skips hidden names (`.build`, `.git`, which
   it read before) and does not follow a link to a directory, so each real file is read once and a loop reads nothing
   twice. The plugin's hook resolves a linked file the same way before it looks for the configuration.
3. **What counts as a raw value: the same rules as in `WestronUI`.** No looser set for products. The reason is
   westron's own: a product's screen built from westron takes its color, type, space, shape and motion from the same
   tokens as westron's components (design-language chapters 02 to 06, decisions/0013), so the literal that is wrong in
   `WestronUI` is wrong in a product's view; decisions/0014 makes a product's own row or header a composition "laid
   out in westron's tokens", and decisions/0017, point 4, takes sizes, colors, fonts, radii, spacing and durations out
   of models. Where no token fits, westron already has the answer it uses itself: the marker with a reason, as
   `WestronUI`'s 12 exceptions and the pattern `choice-list-sheet` (the Mac sheet's least size, gap G4, #172) write it.
   Each exception is then countable, reviewable and a candidate gap for westron. A product tier that allows some
   labels unmarked (`minWidth:`, `idealWidth:`, `CGFloat` constants) would hide exactly the values westron wants to
   hear about.
   The pilot is the evidence of what such numbers are in a product, not of the rule: in its SwiftUI views the lint
   finds 12, of which 5 are numbers westron has no token for and arguably should not (three window and sheet sizes, a
   drag zone, a scroll anchor's fraction), and 7 are look values westron's tokens carry (point 2.8). The few that
   remain after a screen moves are what the marker is for.
   The lint is a floor, not a proof: it knows SwiftUI's labels, not a product's own. In the pilot's features 733
   labelled numeric arguments stand, of which it flags 167 (`topMargin:`, `leadingPadding:`, `glyphSize:` pass). The
   block's rule on models and review hold the rest.
4. **The marker.** `// westron-lint: allow <reason>` on the line, or alone on the line above; the reason is required:
   the lint reports a marker with no reason after it as a violation of its own. A marker covers one line; there is no
   marker for a file or a block, so every exception is counted where it stands. The lint prints the count of accepted
   exceptions with the files checked. For CSS (phase 6) the same words in that language's comment,
   `/* westron-lint: allow <reason> */`.
5. **Exit codes.** The executable: 0, nothing found; 1, raw values or a marker without a reason; 2, a usage or
   configuration error (no `westron-lint.json`, a listed path that does not exist, a file that is not JSON). Through the
   plugin, `swift package` exits 0 or non-zero; the message says which. Output: `path:line:column: raw value (kind)
   `text`: use a token; for a deliberate exception: // westron-lint: allow <reason>`, paths relative to the
   configuration's directory, then the summary line.
6. **After an edit, in Claude Code: a hook shipped in the plugin.** `plugins/westron/hooks/hooks.json` adds a
   `PostToolUse` hook on `Edit|Write|MultiEdit` that runs a script of the plugin. It does nothing unless the edited file
   is a `.swift` file under the nearest `westron-lint.json` above it (within the project) and that file's list covers
   it; then it runs `swift package westron-lint <file>` in that directory and, on a non-zero exit, returns the output to
   the agent with exit 2, as westron's own `post-edit.sh` does. If `swift` is missing it prints a note and exits 0. So
   the hook is opt-in by the product's configuration, and products that installed the plugin without one see nothing.
   A warm run took 0.7 s in the measured package (M4).
   *When the check cannot run (added on 2026-11-29, from the review of the pull request).* The hook's run uses the
   product's own `.build`, so while the product's `swift build` or `swift test` held SwiftPM's lock, every edit of a
   listed file waited for it, and SwiftPM's line "Another instance of SwiftPM (PID …) is already running using
   '…/.build', waiting…" came back to the agent as a finding (the reviewer: a build started 3 s before the hook, the
   hook returned after 13 s with that line; here, 14.0 s). Now the hook runs `swift package westron-lint` in a process
   group of its own and watches its output; when that line has stood alone for 3 s, long enough for a second hook's
   warm run of 0.7 s to finish, it stops the run and returns a note through `hookSpecificOutput.additionalContext`,
   exit 0: the check did not run because another SwiftPM process holds the package, and `swift package westron-lint`
   is to be run later (measured: 3.7 s, against 14.0 s before). A run over 100 s is stopped with a note as well, and
   the hook's timeout in `hooks.json` drops from 300 s to 120 s. A first cold run, in a package where neither the
   plugin nor the core is built yet, resolves the package and builds both, and gives the lint's own answer: 3.9 s with
   westron as a path dependency, 9.0 s with two remote dependencies (swift-syntax, Yams) resolved from SwiftPM's cache.
   Two other ways were measured and not taken. A scratch path of the hook's own (`--scratch-path`) avoids the lock but
   clones and resolves every dependency again into it: 138 MB more for a package with swift-syntax and Yams, and the
   plugin and core built twice. Running the built executable in `.build` directly takes 11 ms but depends on SwiftPM's
   layout (`.build/<host triple>/debug/westron-lint-tool`), does not exist before the first run, and stays the old
   revision's after the product moves its pin until something rebuilds it.
   A package that has a `westron-lint.json` but does not depend on westron directly is misconfigured (SwiftPM:
   "Unknown subcommand or plugin name 'westron-lint'"), and blocking every edit on it helps nobody: the hook says that
   the check could not run and why in a note, exit 0, once per session and directory while the error stays the same
   (when its state directory, `$TMPDIR/westron-lint-hook-<uid>`, mode 700, is the user's own and not a symbolic link;
   otherwise every time); so does a configuration the lint rejects (exit 2, such as a listed path that does not
   exist). Only raw values or a marker without a reason, the lint's exit 1, return exit 2. Every note escapes control
   characters, so a file name with a quote or a line break cannot break the hook's JSON.
7. **The web, later.** The configuration and the marker are language-neutral by construction: the core picks a rule
   set by file extension and skips files whose extension has none, so phase 6 adds a set for `.css` (raw hex, `px` and
   `rem` outside `var(--westron-…)`) and its comment syntax. Whether a web product runs the same Swift executable or a
   package of its own ecosystem is phase 6's decision; nothing here assumes SwiftPM beyond the Apple entry point.
8. **What the rules would flag as wrong in the pilot**, once a screen is on westron and listed (M1; for todo-app to
   weigh, not changed from here):
   - *In its SwiftUI views (lint):* hairline and bar heights 1, 2 and 4 (`Accessories.swift`, `ListsScreen.swift`,
     `ListsSidebar.swift`), where westron has `stroke` and `size` tokens; paddings 52 and 14 (`ListsScreen.swift`,
     `ListsSidebar.swift`), where it has the space ladder; `.opacity(0.08)` on a glass edge (`Bar.swift`), where the
     bars are the system's glass (decisions/0015); a `UIColor(red:` (`Color+DesignSystem.swift`).
   - *Marked exceptions, not errors:* the sheet and window sizes (`MovePickerSheet.swift`, `QuickEntryView.swift`),
     the drag's edge zone (`ListsDragGesture.swift`, `CGFloat = 60`) and the scroll anchor (`ListsTree.swift`,
     `y: 0.5`), each with its reason; the sizes are westron's gap G4 already.
   - *In shared code (lint):* the 167 values of the features' metrics (61 in `TaskList+Metrics.swift`, 60 in
     `TaskList+PaneMetrics.swift`, 46 in `TaskViewList+Components.swift`), corner radii, heights, widths, spacing and
     font sizes in models, and the 30 in `Sources/DesignSystem` (22 durations and delays): decisions/0017, point 4.
   - *Wrong by the same rule, not seen by the lint:* the 14 colors written `RGB(hex: 0x…)` in
     `Sources/DesignSystem/Color.swift`, and the numbers under the product's own labels in its models (`topMargin:`,
     `trailingPadding:` …, most of the 733 labelled numbers of `Sources/Features`). The block's rule on models says so;
     review holds it.
   - *A rule of the pilot's that westron's rules invert,* found by the check of #37: "a component's look is its
     style" (`docs/style.md`): on a westron screen the look is westron's components' and tokens', not a model's.

### 3. What was considered and rejected

- **(a) The `westron` executable of `tools/`, run from the product's checkout of westron**
  (`swift run --package-path .build/checkouts/westron/tools --scratch-path .build/westron-tools westron lint
  raw-values …`). It works today without a change (M1), and runs the pinned revision. Rejected as the product's entry
  point: 59 s, 255 MB and 1.0 GB cold for a regex lint (M2); the checkout's place depends on the resolver (SwiftPM's
  `.build/checkouts/`, Xcode's DerivedData, none at all for a local path dependency, as in the check of #37); and the
  product builds westron's whole tool chain, which `tools/` is separate to avoid.
- **(b′) A SwiftPM build-tool plugin.** It would run the lint on every build and show violations as build errors in
  Xcode. Rejected: a build-tool plugin exists to produce a target's build commands, and a check that fails the build
  through it runs on every build of every target that adopts it, including the wasm32 and watchOS builds of the
  pilot's shared code; an Xcode project asks to trust each plugin; and neither CI nor a hook needs the lint inside
  `swift build`. The command plugin can be run from Xcode's package menu too.
- **(c) A script shipped in the Claude Code plugin as the lint.** A second implementation of the rules, in shell, to
  keep in step with the Swift one; and a product's CI, which runs without Claude, has no plugin directory. The plugin
  ships the hook (point 2.6), which calls the real lint, not the rules.
- **(d) SwiftLint custom rules generated from the tokens.** SwiftLint is a third-party tool that neither westron nor
  the pilot uses, against the toolchain rule ("Xcode from `.xcode-version`; nothing else"); its rules are regexes too,
  so it buys no precision; and it serves Swift only, while the web needs the same rule.
- **The block generated whole from Swift strings, or kept only in the README.** Point 1.3.
- **A looser rule set for products.** Point 2.3.

### 4. Not done now, deliberately

- No rule set for CSS or any other language (phase 6, point 2.7). CSS's was added on 2026-12-06 (the note below).
- No check that a product's block matches the revision it pins (a `westron-lint` mode that compares the text between
  the markers with the pinned `product-agents.md`). It is cheap later; until a second product exists, `/westron:adopt`
  refreshes it.
- No rules for a product's own types and labels (`RGB(hex:)`, `topMargin:`); a product's configuration cannot add
  patterns. The models' rule and review cover them (point 2.3).
- No check that a token exists for a flagged value; the lint flags any literal of a kind, as in `WestronUI`.
- No marker for a file or a block.
- No change to todo-app from westron's side: the pilot adopts the block, the configuration and the CI step in its own
  repository, by its own process, with its owner (piece 4).
- No MCP server (decisions/0016), no change to the contract schema.

### 5. Order of the implementation

One pull request for #38 (decisions/0005), in pieces that can each be checked:

1. **The core in the root package, and the command plugin.** Targets `WestronLint`, `westron-lint` and the plugin;
   products `WestronLint` (library, for `tools/`) and the plugin; `tools/` depends on the root package by path and its
   `lint raw-values` and tests use `WestronLint`; `westron-lint.json` at westron's root; the reason required, the
   exceptions counted, the exit codes of point 2.5. `.claude/hooks/post-edit.sh` and `tools/check.sh` keep their
   commands. *Done:* `tools/check.sh` exit 0 (with new tests for the configuration, a marker without a reason, and
   exit 2); `tools/apple/check.sh package platforms` exit 0 (the root package still builds for iOS and watchOS);
   `swift package westron-lint` at westron's root prints `files checked: N, exceptions: 12, no violations`; a scratch
   package with a path dependency on the branch gets exit non-zero on a seeded raw value and 0 once it is marked; CI's
   Linux job green.
2. **The block and its check.** `plugins/westron/skills/westron/product-agents.md` with the text of point 1.1; the
   check of point 1.3 in `AgentContext`; the links in `context/index.md` and `llms.txt`; the last paragraph of
   `SKILL.md` replaced by the command, the configuration and the marker; the README's "For agents in a product" names
   the block and the lint. *Done:* `tools/check.sh` exit 0; a test in which a renamed name, a changed marker or a block
   over 30 lines fails generation; `claude plugin validate .` passes.
3. **The plugin's hook and `/westron:adopt`.** *Done:* `claude plugin validate .`; in a scratch product with the plugin
   installed from the branch (`claude plugin marketplace add <path to the worktree>`): an edit of a listed file with a
   raw value returns it to the agent (exit 2), a marked one and an unlisted file pass, a product with no
   `westron-lint.json` runs nothing; `/westron:adopt` writes the block into a scratch `AGENTS.md`, creates one with
   `@AGENTS.md` in `CLAUDE.md` where only a `CLAUDE.md` exists, and refreshes an existing block in place. Output and
   screenshots in the pull request.
4. **The pilot, in todo-app (after #38's pull request, not in it).** With the next screen todo-app moves to westron:
   the block in an `AGENTS.md` its `CLAUDE.md` imports, a `westron-lint.json` listing that screen's views and models,
   the step in its Linux job. *Done:* todo-app's CI green with the step; recorded as a comment on #38.

## Consequences

- A product gets one block for its instructions and one command for its CI, both from the revision it pins; Claude
  Code agents also get the hook. The marker is in the block, so an agent no longer learns it by accident.
- The root package gains three targets and two products. `WestronLint` and the executable are built only when the
  plugin runs or `tools/` builds; the plugin's one source file is compiled into `.build/plugins/cache/` on every build
  of a package that depends on westron (corrected on 2026-11-29: it read "none is built unless the plugin runs or
  `tools/` builds", which piece 1's measurement disproved). The
  API parity lint reads `WestronUI` and `WestronContract` only, so it is unaffected; piece 1 confirms it.
- `tools/` depends on the root package by path. `RawValues.defaultRoots` gives way to westron's `westron-lint.json`.
- `SKILL.md`'s advice to run the lint in westron's checkout goes; the skill and the block name the command instead.
- An exception without a reason fails in `WestronUI` too; today's 12 all have one.
- decisions/0016's open point 2 is answered for the lint and for the plain files (the block sends other agents to the
  pinned checkout's `llms.txt`); the plugin a Claude Code agent reads is still the newest.

## Questions answered

The coordinating agent took the recommended answer to each, on 2026-11-29.

1. **Where the product's lint lives.** A command plugin of the root package over a dependency-free core (point 2.1),
   not the `tools/` executable from the product's checkout (rejected option (a)).
2. **How `tools/` keeps the lint's tests.** A library product `WestronLint` of the root package that `tools/` depends
   on by path, so the tests stay in `tools/` and run on Linux; no test target in the root package.
3. **Rules for products.** The same rules as `WestronUI`, every non-token number marked with a reason (point 2.3); no
   product tier.
4. **A reason after the marker.** Required, in `WestronUI` and in products.
5. **Which file takes the block.** `AGENTS.md`, created where a product has none and imported from `CLAUDE.md` with
   `@AGENTS.md` (decisions/0016, point 2).
6. **The hook.** Shipped in the plugin, opt-in by the product's `westron-lint.json` (point 2.6).
7. **The configuration.** `westron-lint.json` at the root of the package that depends on westron.
8. **When the pilot adopts it.** With the next screen todo-app moves to westron, in todo-app's own pull request
   (piece 4), not from here.

## Note of 2026-11-29: G4 is answered with no token

Section 2 names the pattern `choice-list-sheet` among those that write the raw-values marker, for the Mac sheet's least
size (gap G4, #172), and counts the pilot's sheet sizes as "westron's gap G4 already". #172 answered G4 on 2026-11-29
with no token: on macOS 15 and later the sheet takes the system's size, measured on the catalog's entry, so the pattern
writes no frame and no marker, and neither does the pattern `form` (`spec/patterns/choice-list-sheet.md`, rule 7). On
macOS 14, which was not measured, a product that supports it sizes its sheet there itself, as a screen-level measure of
its own, and writes the marker with its reason. The marker's form, the rule that every exception carries a reason, and
the pilot's sheet sizes as marked exceptions stand as written above.

## Note of 2026-12-06: the rules for CSS

Point 2.7 named the rule set for `.css` by three examples, raw hex, `px` and `rem` outside `var(--westron-…)`, and
decisions/0020 (point 4.1) has westron's `westron-lint.json` list `platforms/web/src`. Both are built: `WestronLint`
reads a `.css` file with rules of its own (`RawValues+CSS.swift`, Foundation only, through a small tokenizer, so that
comments, strings and `url(…)` are never values), and the list names `platforms/web/src`, whose `westron.js` the lint
skips (it has no rules for JavaScript). What the point left open was decided by one test: would the same value in Swift
be a violation of the Swift rules, or would it hide a value westron wants to hear about (point 2.3)?

- *Raw:* every class of the Swift rules in CSS's form: a hex, a color function or a named color, and a share in
  `color-mix()` but `0%` and `100%`; a length, any other dimension and a percentage, `em` too, and a bare number in
  `stroke-width`, `stroke-dasharray` and `stroke-dashoffset`, which SVG reads as a length; a duration and an easing (a
  function anywhere, a keyword in `transition*`, `animation*` or a custom property); a font family, in `font` every
  name, quoted or not; a bare number in the opacity properties, `scale`, `zoom`,
  `font-weight`, `line-height`, `z-index`, `font` and inside `scale()`, an axis's value in `font-variation-settings`
  (`"wght" 600`), the amount of a filter function (`opacity()`, `brightness()`, `saturate()`, `contrast()`,
  `grayscale()`, `invert()`, `sepia()`) but 0, 1, `0%` and `100%`, and a number in `matrix()` or `matrix3d()` but 0, 1
  and -1; a keyword that hides a weight or a size (`bold`, `bolder`, `lighter`; `xx-small` to `xxx-large`, `smaller`,
  `larger`); and an angle. A component's own custom property is checked like any declaration (`--_gap: 4px` is raw),
  and so is a `var()`'s fallback; its bare numbers, but 0, 1 and -1, are raw too (`--_o: 0.5`), since `opacity:
  var(--_o)` would carry one past the rules for opacity, weight and line height. A system color (`Canvas`,
  `ButtonText`, `AccentColor`, …) is raw outside a `@media` block, at any depth, that holds only under forced colors
  (`forced-colors: active` or the feature alone, with no `none`, `not`, `or` or comma), but in `font`, `font-family`,
  `transition`, `transition-property` and `will-change`, where `menu` and `background` name a font and a property.
  Names are read with their escapes decoded, so `r\65 d` is `red` and `#f\66 f` is `#fff`.
- *Not raw:* 0 in any unit, and 1 for an opacity or a scale, as in Swift; `100%` and `50%` and their negatives, the
  whole and the half, outside `color-mix()`, which layout and the visually hidden pattern need and no token could name;
  a whole turn; `fr`; keywords (`normal`, `inherit` and the like; in `font` its style, `small-caps`, its stretch and
  the system fonts, `caption`, `menu`, …), `currentColor`, `transparent` (the absence of a color, as `Color.clear` is,
  which `button.css` writes for a binding with no value), and the system colors under forced colors, which require
  them; bare numbers in other properties (`aspect-ratio: 1`, a multiplier in `calc()`, a feature's `1` in
  `font-feature-settings`), a component's custom property's 0, 1 and -1, and any in a `--westron-…` one (the flag
  `--westron-high-contrast`), as Swift's rules leave a number with no label alone; strings and `url(…)` but a
  family's name; selectors; the preludes of `@supports`, `@layer`, `@keyframes`, and of `@import` but its media list;
  and the descriptors of `@font-face`, which declare the fonts the typography tokens name rather than draw.
- *A breakpoint* in `@media`, `@container` or the media list of `@import` is raw: a custom property cannot stand in a
  media query, so no token can, and the marker counts each one; design-language/06 leaves the web's breakpoint to its
  phase.
- *The marker* is the same words in a comment, `/* westron-lint: allow <reason> */`, found in comments only (not in a
  string); it excuses its line, and the line below when nothing but comments stands on its own line, which is CSS's
  form of point 2.4's "alone on the line above".

westron's own CSS passed with no change: each of its 13 markers excuses a raw value on its line, and nothing else is
raw. The plugin's hook (point 2.6) now runs the lint after an edit of a listed `.css` file as well as a `.swift` one,
since a product's `westron-lint.json` may list CSS from now on; the repository's own post-edit hook does so for
`platforms/web/src`. Whether a web product runs this Swift executable or a tool of its own ecosystem stays
decisions/0020's open point 4.

## Appendix: measurements

Run on 2026-11-28 on this Mac, from westron's worktree at `25cb6f8`, against todo-app at `0162887` (read only:
`git status --short` in todo-app printed nothing after every run). Scratch packages lived in the session's scratchpad,
not in either repository.

**M1. The existing lint on the pilot.** Relative paths from todo-app's directory, through `swift run`, with no change
to the tools:

```
$ cd /Users/aabanschikov/todo-app
$ DEVELOPER_DIR=/Applications/Xcode_27_1.app/Contents/Developer swift run --quiet \
    --package-path <westron>/tools westron lint raw-values Apps/Apple/Sources/TodoAppleUI/ListsScreen/MovePickerSheet.swift
Apps/Apple/Sources/TodoAppleUI/ListsScreen/MovePickerSheet.swift:67:16: raw value (size or spacing) `minWidth: 320`: use a token; …
Apps/Apple/Sources/TodoAppleUI/ListsScreen/MovePickerSheet.swift:67:31: raw value (size or spacing) `minHeight: 400`: use a token; …
raw-values: violations: 2

$ time … westron lint raw-values Apps/Apple/Sources Sources      # warm
raw-values: violations: 209
… 2.324 total
```

Per directory, with `tools/westron lint raw-values /Users/aabanschikov/todo-app/<dir>` (absolute paths, since the
script changes to westron's root):

| Directory | Files | Raw values | By kind |
|---|---|---|---|
| `Apps/Apple/Sources` (SwiftUI) | 67 | 12 | 10 size or spacing, 1 opacity, 1 color |
| `Sources/Features` (shared, no SwiftUI) | 23 | 167 | 158 size or spacing, 9 font; 121 of them in `TaskList+Metrics.swift` and `TaskList+PaneMetrics.swift` |
| `Sources/DesignSystem` (shared) | 7 | 30 | 22 animation, 8 size or spacing |
| `Sources/DesignSystemComponents`, `FeatureModule`, `TodoCore` | 77, 9, 32 | 0 | |
| `Apps/Apple/Tests` | | 205 | |
| All of `Sources` and `Apps` | 249 | 420 | |

Not caught: the 14 hex colors of `Sources/DesignSystem/Color.swift`, written `RGB(hex: 0x…)`, the product's own type;
and of 733 labelled numeric arguments in `Sources/Features` (`grep -rEo '\b[a-zA-Z]+: -?[0-9]+(\.[0-9]+)?\b'`), all
but the 167 above, under the product's own labels (`topMargin:` 20, `trailingPadding:` 19, …).

**M2. The `tools/` executable, cold.** Fresh scratch and cache directories, so everything is fetched:

```
$ swift build --package-path tools --product westron --scratch-path <scratch>/cold-build --cache-path <scratch>/cold-cache
Fetched https://github.com/swiftlang/swift-syntax.git (24.29s)          # and Yams, swift-json-schema, swift-collections
Downloading package prebuilt https://download.swift.org/prebuilts/swift-syntax/604.0.0/swiftlang-6.4.0.34.1-macosx27.0-MacroSupport.zip
Build complete! (13,40 secs)
… 59.244 total
$ du -sh cold-build cold-cache
1.0G  cold-build
255M  cold-cache
```

In a new worktree with the user's SwiftPM cache warm, the first `tools/westron lint raw-values` took 33.1 s; later
runs 2.3–2.9 s.

**M3. The core alone, cold.** A scratch package with `RawValues.swift` copied unchanged and a 20-line `main.swift`:

```
$ swift build --package-path <scratch>/light
Build complete! (3,80 secs)
… 4.776 total
$ time <scratch>/light/.build/debug/lint Sources Apps        # from todo-app's directory, debug build
files: 249, violations: 420
… 1.805 total
```

**M4. A command plugin from a dependent package.** The same scratch package with a command plugin (verb
`westron-lint`, a `.plugin` product) that runs the core's executable; a package `prod` with a path dependency on it and
no product of it used; a package `app` that depends on `prod` only:

```
$ cd <scratch>/prod && swift package westron-lint Sources                  # cold: builds the plugin and the core
Build complete! (3,51 secs)
error: westron-lint: exit 1
files: 1, violations: 2
… 8.009 total
$ swift package westron-lint Sources/Prod/View.swift; echo "exit $?"      # warm
error: westron-lint: exit 1
files: 1, violations: 2
exit 1                                                                     # 0.659 total
$ swift package westron-lint /Users/aabanschikov/todo-app/Apps/Apple/Sources   # outside the package, under the sandbox
files: 67, violations: 12
$ cd <scratch>/app && swift package westron-lint Sources; echo "exit $?"   # a transitive dependency's plugin
error: Unknown subcommand or plugin name ‘westron-lint’
exit 64
```

All with `DEVELOPER_DIR=/Applications/Xcode_27_1.app/Contents/Developer`, Swift 6.4. Linux was not measured.

## Note of 2026-12-14: Antigravity CLI (agy) hook and installer

`plugins/westron/hooks/westron-lint.sh` (point 2.6) now handles both Claude Code and Antigravity CLI (`agy`) hook
payloads, returning findings and notes via `overwriteResult` JSON in `agy`, and is tested end-to-end (both payloads
plus `plugins/westron/install-agy.sh`) by `tools/westron-lint-hook-test.sh` in `tools/check.sh`. Project-level setup in
a product for `agy` uses `plugins/westron/install-agy.sh` (copy mode into `.agents/plugins/westron` or `--checkout`
pointing at `.build/checkouts/westron/plugins`) to configure `.agents/plugins.json` without modifying `~/.gemini/config/`.
