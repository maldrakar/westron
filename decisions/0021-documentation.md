# 0021. Documentation: DocC for the Swift package and a site written in westron, both generated

Date: 2026-12-06. Status: accepted on 2026-12-06 (#36) by the coordinating agent under the owner's standing permission
of 2026-12-06, recorded in CLAUDE.md ("Standing permission (the owner, 2026-12-06), for the work of a phase"); pending
the owner's confirmation when the coordinator shows him what it decided. Written by an implementer of the coordinating
agent from the issue and the sources as they stand at `8f8d5b10`; the coordinating agent accepted it as written and
answered four of its open questions under the delegation, and the three that make something public or change a
repository setting stay the owner's ("Open questions for the owner"); the owner answered those three on 2026-12-07
("Note of 2026-12-07: publication (piece 4)"). The toolchain facts below were measured in a
scratch copy of the repository with Xcode 27.2 (Swift 6.4.2) on 2026-12-06; the commands and their output are in
"Appendix: measurements".

## Context

Issue #36 "Documentation" says only: "DocC for the Swift package and a site, both generated from the contracts and
tokens." It is the last open piece of phase 6 beside the web components (#42) and the focus ring's tokens (#156).
decisions/0016, point 4, put it after the web library, "whose site also wants live web examples", and
decisions/0020, point 6.1, after the Design System artifact and the prototypes: "#36, documentation, whose site takes
the web catalog's pages". The research report's work plan names "DocC, a static site or Storybook" and asks that
"documentation and agent context are generated and checked in CI" (`reports/westron-design-system-research.md`, the
table of phases, phase 5).

What already exists, by reader:

- **An agent in a product** has the plugin's skill and the context generated from the sources
  (`plugins/westron/skills/westron/context/`), `llms.txt` and the block for a product's `AGENTS.md` (decisions/0016,
  0019). #36 adds nothing for it: the context is made for it.
- **A designer, or an agent designing in Claude,** has the Design System artifact (`platforms/web/design-system/`,
  decisions/0020, point 5.1) and the prototype skill. #36 adds nothing for them either.
- **A person building a product in SwiftUI** has Quick Help in Xcode, which shows the doc comments of the generated
  and hand-written Swift, `platforms/apple/README.md`, and the Markdown on GitHub. What they lack is an overview of
  the package: which call is which component, grouped. DocC with no catalog puts westron's main calls under
  "Extended Modules > SwiftUICore > View" (measured), where nobody looks first.
- **A person building a web page** has `platforms/web/README.md` and the web catalog (`platforms/web/catalog/`),
  which needs a server for its fonts and is not hosted: CI uploads it as the artifact `catalog-web`. What they lack is
  a page per component with its markup and the component drawn live, at an address.
- **The owner**, at the second gate and after, downloads the CI artifacts `snapshot-matrix-*` and `catalog-web` per
  run. What he lacks is one address where the design language, the components on every platform, the tokens and the
  icons are seen together, drawn by westron itself.

So DocC and the site are for people. Every text they show already has one source: a contract (its summary, options,
states, accessibility and platform blocks), a token's `$description` (already copied into the doc comments of
`WestronTokens`), a design-language chapter, a pattern, the icon registry, and the sections of the READMEs that say
how a product adds westron. Neither DocC nor the site may write any of these a second time by hand.

What the measurements found (Appendix):

- The pinned toolchain has DocC (`xcrun --find docc` finds it in Xcode 27.2) and SwiftPM's built-in
  `swift package dump-symbol-graph`. `swift package generate-documentation` is not there without the
  swift-docc-plugin dependency ("Unknown subcommand or plugin name"). The built-in tools build the documentation of
  all three public modules **without any package dependency**: about 10 s for the symbol graphs in a fresh build
  directory on this Mac, under a second for each `docc convert`, half a second for `docc merge`.
- `xcodebuild docbuild -scheme WestronUI` also works with no dependency, in 11.4 s, but writes 4,147 pages for
  WestronUI, most of them members SwiftUI's protocols give every type; the symbol graph dumped with
  `--skip-synthesized-members` gives 509.
- The doc comments that exist give no DocC diagnostic: `--warnings-as-errors` passes on all three modules and
  `--analyze` prints none. A broken symbol link or a missing image fails the build under `--warnings-as-errors`
  (exit 1).
- **WestronUI's symbol graph carries the modules it re-exports.** Of the 396 public symbols in its main graph, 375
  are WestronTokens' (330) and WestronContract's (45), pulled in by `@_exported import`, with no source location and
  **no doc comment**; 21 are its own, of which only the four `body` properties of Icon, IconTile, ListRow and Rule
  have none. So WestronUI's archive shows the tokens and the option enums as undocumented (15 % of its types and 23 %
  of its members with an abstract, by DocC's experimental coverage report), though their own modules document them.
  Copying each such symbol's doc comment from its own module's graph before `docc convert` (266 symbols) raises that
  to 85 % and 73 %, and keeps symbol links such as ``` ``ButtonVariant`` ``` in WestronUI's articles working.
  Removing the re-exported symbols instead leaves those links unresolved: DocC's experimental links between archives
  (`--dependency`, `--enable-experimental-external-link-support`) answered "doesn't exist" for a symbol link and "No
  external resolver registered" for a `doc://` link.
- What no module documents: 34 of WestronContract's members (its enum cases and generated initializers, which the
  enum's own comment explains) and 75 of WestronTokens' (56 of them hand-written in `Westron.swift`, such as
  `RGB.space` and `Color.light`).
- A documentation catalog (`.docc`) inside a target's directory builds with `swift build` with no warning, is not
  copied into the resource bundle, and is what `xcodebuild docbuild` (and so Xcode's Build Documentation in a
  product) reads. A catalog anywhere else is read only by a `docc convert` that names it.
- WestronUI's public API is the same on every OS: its `#if os(…)` blocks are imports, bodies and internal
  extensions, so a symbol graph built for macOS documents iOS and watchOS too.
- CI's scope (`tools/apple/ci-scope.sh`) today: a Markdown file under
  `platforms/apple/Sources/WestronUI/WestronUI.docc/` starts `package`, `package_ios`, `tools_macos` and
  `platforms`, the job `apple` at about 32 minutes; a Markdown file under a new `platforms/apple/Documentation/`
  starts nothing; any other file there, or anything under a new root directory such as `docs/`, is "no rule places
  it, everything runs".

## Decision

### 1. Who reads what

1. **DocC is the reference of the Swift API, for a person in Xcode or in a browser.** It lists every public symbol of
   `WestronUI`, `WestronContract` and `WestronTokens` with its doc comment, and a landing page per module that groups
   the calls by component, so that `.buttonStyle(_:size:iconOnly:floating:)` is found under Button and not under
   "Extended Modules". It does not explain the design language, the tokens' intent or the web: it links to the site
   for them.
2. **The site is the front door for people**, written in westron's own web library: the design language, a page per
   component with its contract's text, its SwiftUI call linked into DocC, its web markup and the component drawn
   live, the tokens with their values drawn in four themes, the icons, the patterns, and how to add westron to a
   product. It hosts the web catalog and the DocC output beside it, under one address.
3. **Agents and designers keep what they have.** The plugin's context stays the agents' source and the Design
   System artifact the designers'. Neither links to the site, and `llms.txt` does not point at it: an agent reads
   files from the revision its product pins (decisions/0016, 0019), and a published site shows one revision.
4. **What is written by hand for #36**: the site's page template and its layout CSS, and the generators' own
   sentences, whose westron names are held as the context's are (`ContextNames`, decisions/0016, open point 1 as
   built). Nothing else. Where a person-facing text exists only in a README, the README stays its source and the
   generators copy its section by heading, as the context's `swiftui.md` copies sections of `spec/conventions.md`:
   "Adding the package" from `platforms/apple/README.md`, "Using it" from `platforms/web/README.md`, and "The idea"
   from `README.md`. A heading that is renamed fails generation.

### 2. DocC for the Swift package

1. **Three catalogs, one per public module**: `WestronUI`, `WestronContract`, `WestronTokens`. Not `WestronCatalog`
   (the catalog app's), `WestronLint` (the tools'), `westron-lint` or the plugin, which are not a product's API. A
   product that imports WestronUI reads WestronUI's archive, which documents what the import gives, the re-exported
   tokens and enums included (point 2.5); shared code that imports WestronContract or WestronTokens alone
   (decisions/0017) reads theirs. The re-exported symbols therefore appear in two archives, each time with the same
   doc comment.
2. **Where: inside each target's directory**, `platforms/apple/Sources/<Module>/<Module>.docc/`, so that a product's
   Xcode, which builds the documentation of its dependencies from the checkout it pins, shows the landing pages and
   articles of exactly that revision. That answers decisions/0016's open point 2 for people as decisions/0019
   answered it for the lint. The cost, a change to a catalog starting the job `apple`, is removed by a scope rule
   (point 5.2).
3. **Generated, wholly, by `tools/westron generate`**: a new generator `DocCCatalogs` in
   `tools/Sources/WestronTools/DocC/`, which owns the three `.docc` directories; `generate --check` holds them. It
   writes:
   - `<Module>.md`, the landing page: the module's abstract and its Topics. For WestronUI, one group per component in
     the contracts' order, each with the component's article; then the token accessors by kind; then the icons. For
     WestronContract, one group per contract with its option enums. For WestronTokens, one group per token kind.
   - `Components/<Name>.md` in WestronUI, one article per contract, `<Name>` its Swift name (`ListRow`): the
     contract's summary, its options, states and accessibility, and the Apple rows of its platforms block, built from
     the same model as the plugin's card and details file (`ComponentCard`), so that the two never say different
     things; then a Topics section linking the symbols of its call, such as
     ``` ``SwiftUICore/View/buttonStyle(_:size:iconOnly:floating:)`` ```, ``` ``ButtonVariant`` ``` and
     ``` ``ButtonSize`` ```; and a link to its page on the site.
   - `GettingStarted.md` in WestronUI: `platforms/apple/README.md`'s "Adding the package", copied (point 1.4).
   - No design-language chapter, pattern or picture. They are the site's, and copying a chapter into a catalog would
     make every chapter edit start a Mac job (point 5.3).
   The symbol links come from the API the parity lint reads (`tools/westron lint api-parity`) and the contracts, never
   typed by hand. The module prefixes of the system's types, such as `View`, which is SwiftUICore's in this SDK
   (measured), are a small table in the generator: it runs on Linux and cannot read a symbol graph, so the DocC build
   with `--warnings-as-errors` (point 2.5) holds the table, and a wrong path fails it.
4. **Symbol documentation stays in the Swift it documents.** Generated Swift takes its doc comments from the contracts
   and the tokens, as it already does for WestronContract's enums and WestronTokens' values, and hand-written public
   API keeps hand-written doc comments, reviewed with its code. What has none today (the Context, "What no module
   documents") is left as it is unless the owner wants a floor (open question 6): an enum case gains its own
   doc comment only where its contract describes that value alone, and the contract schema has no description per
   value, so adding one is a contract change (gate 1) left to a contract that needs it. The check prints DocC's
   coverage summary (point 2.5), so that a drop is seen.
5. **How it is built: SwiftPM's symbol graph and `docc`, no package dependency.** `tools/apple/check.sh docs`:
   1. `swift package dump-symbol-graph --skip-synthesized-members` (macOS only: WestronUI imports SwiftUI);
   2. into a copy of WestronUI's main graph, each symbol that has no doc comment and whose precise identifier is in
      WestronTokens' or WestronContract's graph takes that symbol's doc comment, with `jq` (which ships with macOS,
      `/usr/bin/jq`; `.claude/rules/tools.md`);
   3. for each module, `xcrun docc convert <catalog> --additional-symbol-graph-dir <its graphs>
      --warnings-as-errors --output-path .build/docs/<Module>.doccarchive`, its coverage summary printed;
   4. `xcrun docc merge` of the three into `.build/docs/westron.doccarchive`, its landing page named "westron";
   5. `xcrun docc process-archive transform-for-static-hosting` with `--hosting-base-path <base>/swift` (default
      `westron/swift`, the project site's path, point 4) into `.build/docs/swift/`.
   It needs only the Xcode of `.xcode-version`, takes the record of passes like every check of the script, and holds
   no lock (no simulator, no screen). The transform leaves the archive's root `index.html` on the base `/` (measured:
   one file of 888), so the site links to `swift/documentation/` and replaces that root page with a redirect to it.
6. **Rejected.**
   - *swift-docc-plugin in the root `Package.swift`*, for `swift package generate-documentation`. Every product that
     depends on westron would resolve and fetch it and its own dependency, for a command no product runs; the
     built-in tools do the same (measured). A product that wants the plugin adds it to its own manifest.
   - *`xcodebuild docbuild` in the check and on CI.* It works, but documents every inherited protocol member (4,147
     pages against 509), builds into a derived-data directory, and leaves the symbol graph's options and the step of
     point 2.5.2 out of reach. It remains what Xcode runs for a product, from the same catalogs.
   - *Removing the re-exported symbols from WestronUI's graph* instead of filling their doc comments. Each symbol
     would then be documented once, but WestronUI's articles could not link to `ButtonVariant` or `Westron.Color`:
     the experimental links between archives did not resolve (measured), and plain URLs are not checked.
   - *The catalogs outside the targets* (`platforms/apple/Documentation/`). Cheaper for CI by default, but a
     product's Xcode would then show no landing page and no article, and Xcode is DocC's main reader; the scope rule
     of point 5.2 gives the same CI cost from inside.
   - *Catalogs generated at build time, not committed.* The Mac step would then build `tools/` first, minutes with
     SwiftSyntax on a cold runner, and a product's Xcode would see no catalog at all.
   - *Everything in DocC*, the design language and the web included. DocC draws Apple's look and cannot show a live
     HTML component, and a web or GTK reader would read the Swift reference to learn the system.

### 3. The site

1. **Made of the sources the context is made of, rendered as HTML in westron.** A command of the tools,
   `tools/westron site --out <dir> [--base <path>] [--swift <dir>]`, written in `tools/Sources/WestronTools/Site/`:
   - it takes the Markdown the context generator produces, in memory from the same functions (`AgentContext`), not
     by reading the generated files: the index, each component's card and details, the token pages, the icons, the
     SwiftUI page, the design-language chapters and the approved patterns;
   - it renders that Markdown to HTML with swift-markdown, Apple's CommonMark and GFM parser, pinned exactly in
     `tools/Package.swift` only (decisions/0009; open question 4), since the chapters and the token pages use GFM
     tables that a reader of our own would have to match;
   - it adds what Markdown cannot say: on each component page the component drawn live from the same markup as the
     Design System artifact's `preview.html` (which takes it from the web catalog, decisions/0020, point 5.1), a link
     to each of its catalog pages, and its SwiftUI call linked to its DocC page; on the token pages a swatch per
     color in the four themes, drawn by `var(--westron-…)` under `data-theme`; on the icons page each glyph drawn by
     `icons.css`; and a theme switch on every page;
   - the pages are written in westron's web library (`dist/westron.css`, `dist/westron.js`, its fonts): the site is
     the library's third consumer after the catalog and the artifact. Its layout CSS,
     `platforms/web/site/site.css`, is hand-written with tokens only and listed in `westron-lint.json`, so the
     raw-values lint holds it (rule 2); the page template is `platforms/web/site/page.html`.
   A component not yet on the web (8 of 11 today; #42 brings the rest) gets its page without the live part and with
   a line that says so; no Apple picture stands in for it (open question 3).
2. **The output is built, not committed.** The site is a rendering of sources that are already committed and checked,
   nothing in the repository or the plugin reads it, and committing it would add a second copy of the context and the
   catalog to every contract's diff. The command is deterministic like a generator, so two builds of one commit are
   equal; it writes the commit it was built from into each page's footer, which a committed file could not hold.
3. **The site's layout**, relative to its base (`/westron/` on the project site):
   ```
   index.html                  "The idea" from README.md, the platforms, where to start
   start/apple.html, web.html  "Adding the package" and "Using it", copied from the READMEs
   design-language/<nn>.html   the chapters 00–09
   components/<id>.html        one per contract
   tokens/<kind>.html          the token pages, with swatches
   icons.html, patterns/<id>.html
   catalog/, dist/             platforms/web/catalog/ and dist/ as they are, so the catalog's ../dist/ links hold
   swift/                      the DocC output of point 2.5
   ```
4. **Rejected.**
   - *Storybook, VitePress, Docusaurus or Astro.* A Node build of the documentation, where Node is for the web's tests
     only (decisions/0020, point 4.2); a second renderer and theme beside westron's own; Storybook would also repeat
     the catalog.
   - *GitHub's own Markdown rendering (Jekyll on Pages, or the repository's pages).* It already shows every file, but
     draws nothing live, has no check, and looks like GitHub, not westron.
   - *The site committed as a generated tree*, like the Design System artifact's. The artifact is committed because a
     publisher uploads exactly that tree and `generate --check` holds what was reviewed; the site is built for its
     publication from the commit it publishes (point 4), so nothing gains from the copy.
   - *DocC's output as the whole site.* Point 2.6.

### 4. Where it is published

Publishing is the owner's decision (open question 1). The repository is public and has no Pages site today
(`gh api repos/maldrakar/westron --jq '.visibility,.has_pages'` prints `public` and `false`), and no workflow mentions
Pages (`tools/check.sh`'s step `pages` tests the snapshot matrix's comparison pages, not GitHub Pages). The options:

1. **GitHub Pages from a workflow.** A workflow `.github/workflows/docs.yml`, run by hand (`gh workflow run docs.yml`)
   on `main`: a Mac job runs `tools/apple/check.sh docs` and uploads `.build/docs/swift/`; a Linux job in
   `swift:6.4-noble` builds the tools, runs `tools/westron site --out _site --swift <the Mac job's artifact>`, and
   uploads `_site` with `actions/upload-pages-artifact`; a job `deploy` runs `actions/deploy-pages` in the
   environment `github-pages`, on `main` only. It needs the owner to set the repository's Pages source to "GitHub
   Actions" (Settings, Pages, "Build and deployment", per GitHub's "Configuring a publishing source"), a setting no
   agent changes. GitHub's limits ("GitHub Pages limits", read 2026-12-06): a published site of at most 1 GB, a soft
   100 GB of bandwidth a month, a deployment that times out after 10 minutes; the soft limit of 10 builds an hour
   does not apply to a site published by a custom workflow. The site today would be about 12 MB: 10 MB of DocC
   output (measured), 1.1 MB of catalog and 0.3 MB of `dist/`, and the generated pages. Its address would be
   `https://maldrakar.github.io/westron/`. It costs one Mac job per publication.
2. **An artifact of CI only.** The job `tools` uploads the site as `site-web` on each pull request that changes what it
   reads, and the job `apple`'s documentation step uploads `docs-swift`; a person downloads them as the catalog is
   downloaded today. Nothing is public beyond the repository, and no setting changes.
3. **Nothing published yet.** `tools/westron site` and `tools/apple/check.sh docs` are run locally, and DocC reaches
   products only through Xcode.

**Recommended: 2 as the pieces land, then 1 once the owner turns Pages on**, published by hand from `main` while
westron has no tags, as the Design System artifact is (decisions/0020, "Note of 2026-12-06: open point 5"), and at
each release once there are tags. Publishing on every push to `main` is rejected: it would run a Mac job for each
push that changes a source, where the Design System artifact already set publication by a person's choice.

### 5. Checks and the cost on CI

1. **What holds the documentation to the sources.**
   - `tools/westron generate --check` holds the three catalogs (point 2.3), on Linux in the job `tools`, as every
     generated file.
   - `tools/apple/check.sh docs` (point 2.5) builds the DocC documentation with `--warnings-as-errors`: a symbol link
     that a rename broke, a missing resource or a malformed doc comment fails it. It runs in the job `apple` as a step
     "Documentation (DocC)", and locally in the Stop hook and the test gate, by a rule `docs` of
     `.claude/hooks/stop-checks.sh` over `platforms/apple/Sources/(WestronUI|WestronContract|WestronTokens)/`.
   - `tools/check.sh site`, a new step on Linux in the job `tools`: builds the site into `.build/site/` without its
     `swift/` part and checks that every internal link and anchor resolves, and the links into `swift/` against the
     symbol pages the DocC catalogs' Topics name; a hook rule places it over what the site reads.
   - The raw-values lint holds `platforms/web/site/site.css` (point 3.1).
   - Not now: an accessibility check of the site's pages with axe in the web's Playwright tests. The job `web` has no
     Swift to build the site; adding it is a later piece if the owner wants it (its components are already checked in
     the catalog).
2. **The scope rule.** `tools/apple/ci-scope.sh` gains an output `docs`, and the job `apple` a variable `RUN_DOCS`:
   true when a change touches WestronUI's, WestronContract's or WestronTokens' sources, `Package.swift`, the
   toolchain's pin, or `tools/apple/check.sh`. Paths under `platforms/apple/Sources/*/*.docc/` are taken out of the
   changes before the other Mac names are chosen, as the web's paths are now, so a catalog alone selects `docs` and
   nothing else; `ci-scope-test.sh` holds both cases. The hook's rules `package` and `platforms` leave `.docc/` out
   the same way.
3. **The cost.**
   - *A pull request that changes Swift sources or a contract*: one more step in the job `apple`, which runs anyway.
     The symbol graph took about 10 s here (45 s of CPU) and DocC under 2 s; on the runner it is an estimate, 1–3
     minutes, which the first pull request to run it measures and records in `ci.yml`'s capacity comment.
   - *A pull request whose only Mac-read change is a catalog* (a README section the catalogs copy, or a generator's
     sentence): the job `apple` with only "Xcode and Swift" and the documentation step, an estimated 3–5 minutes of
     one Mac runner, against the 30–50 minutes such a change would start without point 5.2.
   - *Documents alone* (decisions, design-language chapters, patterns, the READMEs' other sections): no Mac job, as
     today. That is why the catalogs copy no chapter and no pattern (point 2.3).
   - *The site*: Linux only, a step of the job `tools`, which builds the tools on every pull request anyway; the step
     is not measured (it does not exist yet) and is expected under a minute.
   - *Publication* (option 1 of point 4): one Mac job and two Linux jobs per run, by hand.
   - *The pull request that adds the rules* (piece 1 below) changes `ci-scope.sh`, the hook and `ci.yml`, which runs
     every Mac job once, about 50 minutes.

### 6. The pieces, in order

Each is one pull request (decisions/0005), with its done check. "Mac CI" says what its pull request starts.

1. **The check and its scope.** `tools/apple/check.sh docs` (point 2.5), the hook's rule `docs`, `ci-scope.sh`'s
   output `docs` and the `.docc/` rule (point 5.2), the step in `ci.yml`'s job `apple` uploading `docs-swift`, and
   AGENTS.md's command list. No catalog yet: it builds the symbol documentation alone. *Done when*
   `tools/check.sh ci-scope` passes with cases for a `.docc/` Markdown file (`docs=true`, every other Mac name false)
   and a WestronUI Swift file (`docs=true` with `package`), and `WESTRON_CHECK_CACHE=0 tools/apple/check.sh docs`
   exits 0 and prints the three coverage summaries, WestronUI's members at 73 % or more (the filled graph, point
   2.5.2). *Mac CI*: everything once (the rules change). Under the standing permission of 2026-12-04 (CI and local
   checks).
2. **The catalogs.** The generator `DocCCatalogs` (point 2.3), its tests in `tools/Tests/`, the three `.docc`
   directories generated. *Done when* `tools/check.sh tools generate` passes, `tools/apple/check.sh docs` passes with
   `--warnings-as-errors`, and the merged archive's WestronUI landing page lists eleven components, each article
   linking its call; a screenshot of the Button article in a browser is in the pull request. *Mac CI*: the
   documentation step alone, if piece 1 is merged.
3. **The site.** `tools/westron site`, `platforms/web/site/page.html` and `site.css`, swift-markdown in
   `tools/Package.swift`, the step `site` of `tools/check.sh` and its hook rule, `westron-lint.json`'s new path, the
   artifact `site-web` from the job `tools`. *Done when* `tools/check.sh tools site raw-values` passes and the built
   site, served from `.build/site/` by any static server with the DocC output of piece 1 at `swift/`, shows every
   page in the four themes; screenshots of the index, the Button page and a token page are in the pull request.
   *Mac CI*: none (the tools' sources run on Linux; `platforms/web/site/` starts the Linux job `web` by its
   directory).
4. **Publication**, only if the owner chooses option 1 of point 4: `.github/workflows/docs.yml`, and the README's
   line with the address. *Done when* the workflow, dispatched on the branch, uploads the site artifact and skips
   `deploy`, and the artifact opens; then, once the owner has set the Pages source, a dispatch on `main` deploys and
   the address answers. *Mac CI*: none for the pull request (another workflow); one Mac job per publication.
5. **A coverage floor**, only if the owner wants one (open question 6): doc comments for WestronTokens' hand-written
   members in `Westron.swift`, and for whatever the floor names; Swift in `WestronTokens`, so its pull request starts
   the job `apple` and `snapshots`, about 50 minutes, with no reference change.

Pieces 1 and 2 may ship as one pull request if the coordinator prefers one Mac round to two; piece 3 needs piece 2
for its links into DocC.

### 7. Not done now, deliberately

- DocC's theme in westron's colors and fonts (`theme-settings.json` in each catalog, generated from the tokens): the
  reference reads like Apple's own until someone asks.
- Pictures of the Apple components on the site or in DocC: the references are the CI runner's, in Git LFS, kept out
  of a plain clone (decisions/0008).
- Versions of the site per release: one site, the published commit in its footer, until westron has tags.
- A search over the site: DocC has its own, and the site's pages are few.

## Consequences

- Three directories appear under `platforms/apple/Sources/`, generated; a product's Xcode shows them with the package.
- The tools gain a generator, a command `site` and a dependency, swift-markdown, in `tools/Package.swift` only; the
  root package gains none.
- `tools/apple/check.sh` gains `docs`, `tools/check.sh` gains `site`, the hook two rules, `ci-scope.sh` an output and a
  rule, the job `apple` a step and an artifact, the job `tools` an artifact; AGENTS.md's commands and table of paths
  change with them.
- The web library gains its third consumer, the site, whose layout CSS the raw-values lint holds.
- A rename in the API or a contract that leaves a symbol link stale fails a pull request's documentation step, not a
  reader.
- If the owner chooses Pages, the repository has a public site at one address and a workflow that deploys it, with
  one repository setting changed by the owner.

## Open questions for the owner

The coordinating agent answered questions 3 to 6 on 2026-12-06 as recommended, under the owner's standing permission,
pending the owner's confirmation: no picture for a component not yet on the web (3); swift-markdown, pinned exactly,
in `tools/Package.swift` only (4); the READMEs' sections copied by heading (5); the coverage printed, with no floor
(6). Questions 1, 2 and 7 were left to the owner, since they make something public and change a repository setting;
until they were answered, option 2 of point 4 held (CI artifacts only), pieces 1 to 3 of point 6 were built, and
piece 4 waited. The owner answered them on 2026-12-07 as recommended: GitHub Pages, the project site's address, by
hand from `main` ("Note of 2026-12-07: publication (piece 4)"). Piece 5 is not built.

1. **Publish the site, and where?** The options are in point 4. *Recommended:* CI artifacts while the pieces land,
   then GitHub Pages from a workflow run by hand on `main`, once #42 puts the eleven components on the web, since the
   live components are what the site adds. It needs you to set the Pages source to "GitHub Actions". *Answered on
   2026-12-07:* GitHub Pages from a workflow (option 1 of point 4).
2. **The address.** The project site `https://maldrakar.github.io/westron/`, or a domain of your own (a CNAME and its
   DNS; DocC's base path changes with it). *Recommended:* the project site. *Answered on 2026-12-07:* the project site.
3. **Apple's components that are not on the web yet.** Their site pages without a picture, or with pictures from the
   Apple references, which the publishing job would fetch from Git LFS. *Recommended:* no picture; #42 makes the gap
   short, and a picture of one theme at one size says less than the catalog.
4. **swift-markdown in `tools/`.** A pinned dependency of the tools only, or a Markdown reader of our own for the
   subset the sources use. *Recommended:* swift-markdown; the sources' GFM tables and nested lists are what a reader
   of our own would get subtly wrong, and decisions/0009 takes a library when things are noticeably worse without it.
5. **The READMEs as the source of "getting started".** The catalogs and the site copy their sections by heading
   (point 1.4), so a README's heading becomes an input of a generator. *Recommended:* yes; the alternative is a second
   hand-written text.
6. **A floor of documentation coverage.** Fail the documentation step when a public symbol has no abstract, or only
   print the coverage. *Recommended:* print it. After the fill of point 2.5.2 what remains undocumented is enum cases,
   which their enum explains, generated initializers and the value types' stored properties in `Westron.swift`; a
   floor would ask for text the contracts do not have.
7. **When a publication happens.** By hand from `main`, on every push to `main` that changes a source, or at releases.
   *Recommended:* by hand until westron has tags, then as a step of `/release` (gate 3), yours. *Answered on
   2026-12-07:* as recommended, by hand from `main`.

## Appendix: measurements

All in a copy of the tree at `8f8d5b10` made by `git archive`, under the session's scratch directory, with
`DEVELOPER_DIR=/Applications/Xcode_27_2.app/Contents/Developer` as `tools/apple/xcode-env.sh` sets it, on 2026-12-06.
The copy and its build products were removed afterwards. Each item gives the command, then what it printed or made.

- `xcodebuild -version` and `swift --version`: Xcode 27.2, build 27B52; Apple Swift 6.4.2 (swiftlang-6.4.2.1.9).
- `xcrun --find docc`: `…/Xcode_27_2.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/docc`, with
  the subcommands `convert`, `preview`, `process-archive`, `process-catalog`, `init` and `merge`.
- `swift package generate-documentation`: `error: Unknown subcommand or plugin name 'generate-documentation'`.
- `swift package dump-symbol-graph --emit-extension-block-symbols` in a fresh `.build`: `Build complete! (8,80 secs)`,
  real 10.04 s, user 45.50 s; the graphs in `.build/out/Products/Debug/arm64/<Module>.symbolgraphs/`.
- `xcrun docc convert --additional-symbol-graph-dir … --output-path …` per module, no catalog: exit 0; WestronTokens
  386 pages (0.10 s), WestronContract 101 (0.04 s), WestronUI 4,147 (0.64 s, 51 MB).
- The same after `swift package dump-symbol-graph --skip-synthesized-members`: WestronUI 509 pages, 5.9 MB;
  `View.buttonStyle(_:size:iconOnly:floating:)` under `swiftuicore/view/`.
- `docc convert` per module with `--warnings-as-errors`, and again with `--analyze`: exit 0 on all three; no
  diagnostic printed.
- A catalog with ``` ``NoSuchSymbol`` ``` and a missing image, with `--warnings-as-errors`: exit 1,
  `error: 'NoSuchSymbol' doesn't exist at '/WestronUI/Button'` and `error: Resource 'button-light.png' couldn't be
  found`. Fixed, linking ``` ``SwiftUICore/View/buttonStyle(_:size:iconOnly:floating:)`` ```,
  ``` ``ButtonVariant`` ```, ``` ``Westron/Color`` ``` and an image in `Resources/`: exit 0 in 0.08 s.
- `docc convert … --experimental-documentation-coverage`, abstracts: WestronTokens types 43/43, members 212/287;
  WestronContract types 11/11, members 0/34; WestronUI types 12/78, members 100/426.
- A script over WestronUI's main graph: 396 public symbols, 375 with no location, 330 of them WestronTokens' and 45
  WestronContract's by precise identifier, none with a doc comment; of its own 21, four without one (`Icon.body`,
  `IconTile.body`, `ListRow.body`, `Rule.body`). WestronTokens has 75 public members without one (56 in
  `Westron.swift`, 12 in `Tokens.swift`; 42 enum cases), WestronContract 34 (23 enum cases, 11 initializers).
- The re-exported symbols removed from WestronUI's graph (396 to 21): `docc convert --warnings-as-errors` exit 0, 134
  pages, members 100/105; but a WestronUI article's ``` ``ButtonVariant`` ``` then fails (`'ButtonVariant' doesn't
  exist at '/WestronUI/Button'`), and with WestronContract and WestronTokens built with
  `--enable-experimental-external-link-support` and passed as `--dependency`, ``` ``WestronContract/ButtonVariant`` ```
  fails (`'WestronContract' doesn't exist`) and
  `<doc://dev.westron.WestronContract/documentation/WestronContract/ButtonVariant>` fails (`No external resolver
  registered for 'dev.westron.WestronContract'`).
- Their doc comments filled from their own modules' graphs instead (266 symbols): `docc convert` of WestronUI with the
  catalog and its plain symbol links, `--warnings-as-errors`, exit 0, 510 pages; abstracts on types 66/78, members
  312/426.
- `xcrun docc merge <three archives> --synthesized-landing-page-name westron -o …`: exit 0, real 0.50 s;
  `documentation/westroncontract`, `westrontokens`, `westronui`.
- `xcrun docc process-archive transform-for-static-hosting … --hosting-base-path westron/swift`: exit 0, real 0.66 s;
  10 MB in 1,825 files; 887 `index.html` with `baseUrl = "/westron/swift/"`, the root one with `"/"`.
- `xcodebuild docbuild -scheme WestronUI -destination 'generic/platform=macOS' OTHER_DOCC_FLAGS=--warnings-as-errors`:
  `** BUILD DOCUMENTATION SUCCEEDED **`, real 11.42 s; three archives, WestronUI 4,147 pages.
- `swift build --target WestronUI` with `WestronUI.docc/` inside `platforms/apple/Sources/WestronUI/`: exit 0, no
  warning about it, no file of it in the build's products; `xcodebuild docbuild` with it in place succeeded and the
  archive holds its article (`data/documentation/westronui/button.json`).
- `printf '%s\n' <path> | tools/apple/ci-scope.sh`: for `…/WestronUI/WestronUI.docc/Button.md`, `apple`, `package`,
  `package_ios`, `tools_macos` and `platforms` true; for a Markdown file under `platforms/apple/Documentation/`, all
  false; for `platforms/apple/Documentation/…/x.png` and `docs/site/index.html`, "no rule places it, everything runs".
- `gh api repos/maldrakar/westron --jq '.visibility,.has_pages'`: `public`, `false`.

## Note of 2026-12-06: the catalogs as built (piece 2)

What building `DocCCatalogs` found that point 2.3 did not say, or said in a way DocC refuses:

- **An article is `Components/<Name>-Component.md`, not `Components/<Name>.md`.** DocC refuses an article whose file
  name is a symbol's (`Article 'Icon.md' (Icon) would override structure 'Icon'. [ArticleCollideWithSymbol]`), which
  `Icon`, `IconTile`, `ListRow` and `Rule` would be. The landing page links each as `<doc:Button-Component>`; its title
  stays the component's name.
- **The generated notice stands after the title.** DocC wants a page to start with its title ("An article is expected
  to start with a top-level heading title"), so the comment that says a file is generated is its second block, where
  it is invisible and leaves the abstract the paragraph after it (`.claude/rules/tools.md` asks it first).
- **The prose has no code span with a backtick inside and no line that starts with `@`.** DocC reads
  ``` `` .`default` `` ``` as a symbol link and fails on it, and a line that starts with `@ScaledMetric` as a directive.
  The generator writes such a span as `` `.default` `` and wraps a paragraph again so that no line starts with `@`;
  the card's constraints, which carry most such spans, are not in the article (they are in the agent context's card).
- **The prose is escaped, not put in code spans.** The contracts write Swift's spellings in their prose, outside code
  spans (`Text.textRole(_:)`, `@Environment(\.isFocused)`, `Text("\(name)")`), and DocC reads them as Markdown: `_`
  and `*` as emphasis, a backslash as an escape, `<` as markup, `"` as a quote to curl. In the articles, and in them
  alone, the generator escapes each of these outside code spans, links and the symbol links' lines
  (`DocCCatalogs.escapingMarkup`), and wraps a paragraph again where that made a line too long; the contracts and the
  agent context keep their bytes. Code spans would have needed the generator to tell Swift from English in the prose,
  which nothing in the contracts marks. What stays markup is the generator's own `**` before an accessibility
  requirement, the one strong span six articles have; no article has an emphasis. DocC's typography also turns three
  dots into an ellipsis, so each dot of a run is escaped too, and TextField's `.dynamicTypeSize(...xxxLarge)` and
  `lineLimit(1...4)` render with three dots (measured in the rendered JSON).
- **The article's pointers are its own.** The card's sections point to the agent context's other files
  (`../tokens/…`, `../icons.md`, "the details file", "that component's card"); in the article a token or icon option
  names its group alone, the accessibility prose and the Apple rows follow in the article itself, and another
  component is "that component's article". What the contracts' prose cites stays as written, and one generated
  sentence of each article's overview places it in westron's repository, as the agent context's details file does: a
  reference such as `decisions/0001` or `#120` points to the component's own decisions, in
  `spec/components/<id>/decisions/`, to westron's decisions, in `decisions/`, or to an issue; `spec/conventions.md`; a
  chapter of `design-language/`; a dotted name, a binding of the contract to a token. The sentence says of no
  reference which folder it is in: the contracts spell the repository's decisions and a component's own alike,
  `decisions/NNNN` (Checkbox's `decisions/0003` is the repository's, ListRow cites `decisions/0003` for both).
- **Order and symbols.** "The contracts' order" is the order of their paths, as the agent context lists them (Button,
  Checkbox, Chip, Disclosure, Icon, IconTile, ListRow, Rule, Surface, Text, TextField). A component's group on the
  landing page holds its article, its own views and its values (its option enums, then the `Westron.*` types its call
  takes). The symbols of its call (its views and their initializers, its modifiers, its hidden-label initializers) are
  linked in its article, under "In SwiftUI", the first section after its overview, before "Options", and curated
  nowhere. DocC shows a symbol link by its last segment alone, so each item of these lists, and of "Token accessors",
  says whose member it is, from the type the declaration extends (`textRole(_:), on Text`, `init(_:), of Color`), and
  an overload adds its parameter types (`taking Westron.RGB`). The token kinds are a table of the generator over
  the types WestronTokens declares in `Westron` (Colors, List colors, Text roles, Lengths, Numbers, Motion, Shadows,
  Themes, Icons last); each kind's Topics group holds its types, and the landing page's section "Token accessors"
  links, under a heading per kind, WestronUI's generated statics at the top of its tree (`CGFloat.space100`,
  `CGFloat.radius`), the reviewed adapters of `TokenAdapters.swift` that take its values, and a component's
  one-argument modifier that does (`.category(_:)`, `.textRole(_:)`). A type added to `Westron`, or a system type
  extended with no module in the table, fails generation until the tables place it, on every path that builds a link.
  Overloads that share a path take DocC's parameter types, `` ``Icon/init(_:label:)-(Westron.Icon,S)`` ``.
- **Members of the system's types are linked, not curated.** Curated in Topics, every member of an extended type
  (`View`, `Text`, `Color`, `CGFloat`, `Toggle`, `Label`, twelve types in all) leaves DocC nothing to curate on that
  type's extension page, and DocC drops it and its module's page (`SwiftUICore`, `SwiftUI`, `CoreFoundation`,
  `Swift`), while each member's breadcrumb still points there: a 404 on the published site. A Topics section on such a
  page is refused as an empty extension page. A link in prose curates nothing, so the call and the accessors are links
  there, and the sixteen pages stay, curated by DocC under "Extended Modules", each member under its type, as on
  `main`.
- **A component's values are curated twice.** A value type stands in every group that takes it, so `Westron/Icon` and
  `Westron/Category` appear under several components and under their kind in the navigator. Chosen so that each group
  lists what its call takes; each type still has one page of its own.
- **The site's address.** A component's page is `https://maldrakar.github.io/westron/components/<id>.html`, from one
  constant (`DocCCatalogs.siteURL`), the recommended answer to open question 2; nothing answers there until piece 4.
- **Measured.** `WESTRON_CHECK_CACHE=0 tools/apple/check.sh docs` with the catalogs: exit 0; abstracts unchanged
  (WestronUI types 66/78, members 73 %, WestronTokens 74 %, WestronContract 0 %), with the twelve extension pages of
  the system's types still counted among WestronUI's 78 types; curated WestronUI types 33 % (26/78) and members 0 %,
  since the members are linked in prose, WestronContract types 100 %, WestronTokens types 26 %.

## Note of 2026-12-06: the site as built (piece 3)

What building `Site` (`tools/Sources/WestronTools/Site/`) settled that point 3 did not say, or said otherwise:

- **No `--base`; a `--commit`.** Every link between the site's pages is relative, so the site works under any base,
  `/westron/` on the project site or a file server's root, and the option point 3.1 named has nothing to set. The
  command is `tools/westron site --out <dir> [--swift <dir>] [--commit <sha>]`; without `--commit` the footer's commit
  is `GITHUB_SHA` on CI, otherwise `git rev-parse HEAD`. The output directory is cleared only when a build of the site
  wrote it (the file `.westron-site` in it), so a wrong `--out` never deletes anything else.
- **The context's index is not a page.** It lists the context's files for an agent; the site's own `index.html` (the
  tagline, "The idea" from `README.md`, the platforms with how many components the web has, where to start) and the
  navigation on every page do its work. The SwiftUI page is `swiftui.html`, under "Platforms" in the navigation with
  the Swift documentation and the web catalog.
- **A component's details are on its page**, under `#details`, after its card and its part on the web, not a page of
  their own; the card's last paragraph, which points to the details file, is left out, and the details' first
  paragraph, which speaks of the context's bundle, is rewritten for the page. A component on the web also shows, under
  "On the web", the Design System artifact's sections of its readme (Markup, Options, Slots, States, and "What the
  contract says of the web"), after the live part and the links to its catalog pages.
- **Links to the rest of the repository.** A link of the context to a file the site has no page of is written as its
  text, as the context writes it. In the README sections the start pages copy, a file the site has a page of links
  there (a chapter, a pattern, a contract, the icon registry, the conventions, `catalog/`, `dist/`), and any other
  links to GitHub at the commit (`blob/<sha>/<path>`, or `main` without a commit). A code span that names a context
  file the site renders, `components/icon.md`, links to its page; one that names a product's file does not.
- **The checks.** The links into `swift/` are held to the modules' pages, the getting-started article and the
  component articles, the pages the site links; not to every symbol page the Topics name, which the site does not
  link. The hook's rule `site` runs the step over what it reads: the tokens, the contracts and the icon registry, the
  agent context's inputs and the skill, the three Swift modules' sources and `platforms/web/` (`site/`, `src/`,
  `dist/`, `catalog/`, `generated/`); not the READMEs whose sections it copies, so that a document alone selects no
  local check, as for the DocC catalogs' copy of the Apple README (the job `tools` on CI runs every step). The
  post-edit hook does not lint `site.css`; the step `raw-values` does.
- **The layout CSS.** `site.css` is loaded before `dist/westron.css` and declares the layer `site` below westron's, so
  that a component's rules win wherever they meet the site's. Two values in it are no token, each with its marker: the
  width at which the navigation goes beside the text (60rem) and the measure of the text (48rem), both a product's
  layout choices (design-language/06). The theme switch is a native `select` (System and the four themes) that sets
  `data-theme` on the page and keeps the choice in `localStorage`.
- **Not drawn.** The swatches are the semantic colors', each in the four themes; the list colors (`color.category`)
  are listed by role, not per color, as the context lists them, so they have none. The text roles, the space, the
  radii and the motion are listed, not drawn.
- **What escapes.** The contracts', the tokens' and the icon registry's prose is plain text that the agent context puts
  into Markdown as it stands. On a component's page and on the token and icon pages the site escapes it before it
  parses it, as the DocC catalogs do (`DocCCatalogs.escapingMarkup`), so that `Text.textRole(_:)`,
  `color.category.<name>.fill` and `@Environment(\.isFocused)` read as written; the chapters, the patterns, the
  conventions and the READMEs are Markdown and stay so. Raw HTML in any source is written as text; a comment is left
  out. A code span that names a page of the site links it by the page's title, not by its path.
- **The keyboard.** The navigation follows the content in the page's order, so the header has a link to it,
  "Contents", beside the skip link. The live preview of a component stays in the page's order and in the accessibility
  tree, not `inert`: it shows the component as a person meets it, focus ring and all, which `inert` would take away.
- **Mac CI.** Point 6.3's "Mac CI: none" does not hold for this piece: its pull request runs every Mac job once, since
  it changes `ci.yml` and the hook's rules, and a change to any Swift file of `tools/` starts `apple`, its step
  `format` and `tools_macos` anyway. The artifact `site-web` of the job `tools` is built without `swift/`, so its
  "Swift documentation" links lead nowhere until the site is published with DocC's output (point 4).

## Note of 2026-12-07: publication (piece 4)

The owner answered open questions 1, 2 and 7 on 2026-12-07, in Russian: "публикуй на GitHub Pages, адрес как
рекомендуешь" ("publish on GitHub Pages, the address as you recommend"). So option 1 of point 4: GitHub Pages from a
workflow, at the project site `https://maldrakar.github.io/westron/` (no domain of westron's own, so DocC's base path
stays `westron/swift`), published by hand from `main`, as question 7 recommended, now that #42 has put the components on
the web. What was built, `.github/workflows/docs.yml`:

- **Run by hand only**, `gh workflow run docs.yml --ref main` (`workflow_dispatch`, no other trigger), one run at a time
  (the concurrency group `docs-pages`, whichever ref, never cancelling a run in progress).
- **Three jobs, as point 4 option 1 has them.** `swift`, on a Mac (`xcode-27`, the Xcode of `.xcode-version`), runs
  `tools/apple/check.sh docs` with `WESTRON_DOCS_BASE_PATH=westron/swift` and uploads `.build/docs/swift/` as one tar in
  the artifact `docs-swift`, as ci.yml's documentation step does (DocC's file names with a colon). `site`, on Linux in
  `swift:6.4-noble` as ci.yml's job `tools`, unpacks it and runs `tools/westron site --out .build/site --swift
  .build/docs/swift --commit "$GITHUB_SHA"`, which checks every page and link after it builds, then uploads
  `.build/site` with `actions/upload-pages-artifact`. `deploy` runs `actions/deploy-pages` in the environment
  `github-pages`, only when the ref is `main`; on another ref the build jobs run and the artifact `github-pages` (a tar
  inside the zip) is the site as it would be published, and nothing deploys.
- **Why the site is built on Linux, not on the Mac.** One Mac job could build both, but it would also build the tools
  (swift-syntax and swift-markdown among them) on a Mac runner, of which five run at once for the whole repository; and
  `upload-pages-artifact` archives with GNU tar on macOS (`gtar`), which this Mac does not have and the `xcode-27` image
  may not either. The DocC output crosses between the jobs as the 11 MB tar.
- **Permissions.** The workflow's token reads the contents only; `deploy` alone has `pages: write` and
  `id-token: write`, the two that `actions/deploy-pages` asks for. The actions are pinned by major version, as in the
  other workflows: `checkout@v7`, `upload-artifact@v7`, `download-artifact@v8`, `upload-pages-artifact@v5`,
  `deploy-pages@v5` (their latest releases on 2026-12-07).
- **Its scope on a pull request.** Nothing on a pull request runs this workflow, so `tools/apple/ci-scope.sh` places it
  with the other workflows that no Mac job of ci.yml reads, and `ci-scope-test.sh`'s case "the other workflows" holds
  it; without that it would be "a path no rule places" and run every Mac job. The pull request that adds it changes
  `ci-scope.sh`, so it runs every Mac job once.
- **Measured locally** (2026-12-07, on the Mac of this repository, at `5b96e572`): `WESTRON_CHECK_CACHE=0
  WESTRON_DOCS_BASE_PATH=westron/swift tools/apple/check.sh docs`, 13 s, `docs: 1850 files, 11M in .build/docs/swift,
  for the base path /westron/swift`; the tar unpacked into a scratch folder and `tools/westron site --out .build/site
  --swift <it> --commit 5b96e572…`, 38 s with the tools' package resolved, `site: .build/site: 36 pages of its own,
  3087 files, swift/ from …, every page is there and every link resolves`; the output 15 MB (11 MB `swift/`, 2.4 MB
  `catalog/`, 0.4 MB `dist/`), 2,012 files, with `index.html`, `components/button.html` and
  `swift/documentation/westronui/index.html`. Within GitHub's limits of point 4.
- **What the first publication needs.** The repository's Pages source set to "GitHub Actions" (Settings, Pages, "Build
  and deployment"), which the owner sets and no agent changes; until then `deploy` fails and the build jobs pass. The
  environment `github-pages` that setting creates allows deployments from `main`. Piece 4's done check is then a
  dispatch on a branch (the artifact uploads, `deploy` is skipped, the artifact opens), and a dispatch on `main` once
  the source is set (the address answers); neither has run yet. The DocC articles' links to the site
  (`DocCCatalogs.siteURL`) and the site's "Swift documentation" links resolve once it has.
