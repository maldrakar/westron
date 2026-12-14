#!/usr/bin/env bash
# Tests tools/apple/ci-scope.sh, which decides the Mac work a change needs in CI (.github/workflows/ci.yml, the job
# `mac-scope`): plain bash, grep and awk, so tools/check.sh runs it on macOS and on Linux (step ci-scope). A second or
# two.
#
#   tools/apple/ci-scope-test.sh
#
# Cases:
#   - a table of changed path sets and the names the script sets true for them: documents only (no Mac job), one
#     component's WestronUI file (package, package-ios, platforms, snapshots, and the tools' tests, which read
#     WestronUI's sources, but not the catalog), its catalog page, its contract, tools/ only, the references only
#     (snapshots and nothing else), long generated lists of references alone or among documents (snapshots, several
#     runs each), the snapshot matrix's scripts, the simulator's, check.sh and what it sources, the audit's retry
#     machinery and the record of passes (a11y-retry.sh, check-cache.sh, placed by a rule, not by failing open; their
#     tests run on Linux only), the toolchain, Git LFS's settings (snapshots and web), the other workflows, the web
#     (platforms/web/ and spec/icons/web/: its sources, generated files, catalog, tests, script, toolchain's pins,
#     references, glyphs and any file no list names take the job `web` and no Mac work, its Markdown nothing, and a
#     Swift path beside them what it takes alone; the contracts, tokens, icon registry and generators take `web` too),
#     the prototypes (spec/prototypes/ and the prototype skill: no job), the raw-values lint (its core, executable and
#     plugin take no snapshots; its settings package and the tools' tests, not package-ios), the DocC documentation
#     (the sources of WestronUI, WestronContract and WestronTokens take docs with the rest, their catalogs docs alone,
#     a Swift file in one format too, and a catalog in another target what its folder takes),
#     and fail open:
#     ci.yml, this scope or the hook's rules, an unknown top-level path or an unknown file in a known directory, each
#     alone or among documents, run everything;
#   - --everything (no base) sets every name, and the base script's changes run everything;
#   - the base of a push (tools/apple/ci-scope-base.sh), with the lookup's answer stubbed: the last successful push
#     run's head when the checkout has it, and nothing (so everything runs) when there is no such run, the lookup
#     failed, it answered something that is not a SHA, or the commit cannot be fetched (all transports refused); in a
#     checkout without git, the cases that need it are skipped;
#   - ci.yml uses only the names the script prints, and the job `mac-scope` passes each of them on from its step;
#   - the script fails, rather than selecting nothing, when the hook prints none of the rules it reads;
#   - the local gate's choice of `package` (the hook's dry run, --branch, in a scratch repository): every test for what
#     the test target WestronUITests reads (WestronUI, WestronTokens, WestronContract, its tests, the contracts, the
#     manifest, check.sh, the toolchain), without that target for the other package inputs alone (the catalog, the
#     snapshot and catalog tests, a pattern, the lint), none for the web, whose generated tokens select the step
#     generate and the web's tests, which run only where their toolchain is installed, as Playwright's registry
#     answers (stubbed; and, where node is on the PATH, the hook's own query against a stand-in registry that resolves
#     a browser to an overridden revision), else one line on stderr says why, and the step audit-scope of tools/check.sh for check.sh;
#     the steps of tools/check.sh for the web's sources, library, catalog and generated tests, the prototypes, the
#     prototype skill and the lint's settings (raw-values for what westron-lint.json lists, generate for what it reads
#     or writes, tools for what the tools' tests read); a DocC catalog docs and neither package nor platforms, and the
#     package without WestronUITests beside a catalog page; and in the Stop hook's own mode
#     (`git status`), a staged rename out of WestronUI counted under its old name too;
#   - every repository file a test of WestronUITests reads at run time is placed by that target's rule, and no test of
#     it reads one in another way a grep can see (#filePath with no path literal, contentsOfFile, FileManager, a
#     relative fileURLWithPath:);
#   - check.sh's package_skip: nothing by default, WestronUITests off CI only, another value fails;
#   - the settings of the Antigravity CLI (agy: .agents/, .agy/), its plugin's files and the test of the plugin's lint
#     hook (#316) start no Mac job, and select the hook's checks they need (a manifest parsed, the tools' tests);
#   - the two hooks both agents run, with Claude Code's input and agy's, in scratch trees: the Stop hook (its own mode)
#     lets go with `{}` on stdout for agy when it already sent the agent back in this turn or the turn ended otherwise
#     than normally, prints only that object when the checks pass or a dry run lists them, and one object
#     `{"decision": "continue", …}` with exit 0 when a check fails (Claude Code: exit 2, the failure on stderr); the
#     post-edit hook prints `{}` for agy when the tool call failed or the file is not one it checks, and overwrites the
#     tool's result with the lint's violations or the missing Xcode's note (Claude Code: exit 2, stderr).
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"
script=tools/apple/ci-scope.sh
workflow=.github/workflows/ci.yml
failures=0

fail() {
  echo "ci-scope-test: FAIL: $*" >&2
  failures=$((failures + 1))
}
ok() { echo "ci-scope-test: ok: $*"; }

mac="apple format package package_ios tools_macos platforms catalog docs snapshots"
all="$mac web"

# expect <label> <expected true names, space-separated, or "nothing"> <path>…: feeds the paths to the script and
# compares the names it sets true, in its order.
expect() {
  local label="$1" expected="$2" output got
  shift 2
  if ! output="$(printf '%s\n' "$@" | "$script" 2> /dev/null)"; then
    fail "$label: the script failed"
    return
  fi
  got="$(awk -F= '$2 == "true" { printf "%s%s", sep, $1; sep = " " }' <<< "$output")"
  [ "$expected" = nothing ] && expected=""
  if [ "$got" = "$expected" ]; then
    ok "$label → ${expected:-nothing}"
  else
    fail "$label → \"$got\", expected \"$expected\""
  fi
}

ui=platforms/apple/Sources/WestronUI
catalog=platforms/apple/Sources/WestronCatalog

# Documents only: no Mac job.
expect "documents only" nothing \
  AGENTS.md CHANGELOG.md decisions/0008-apple-toolchain-and-catalog.md reports/final-report.md \
  .claude/rules/tools.md .claude/agents/spec-reviewer.md .claude/settings.json .claude/test-command \
  spec/components/chip/decisions.md platforms/apple/README.md platforms/apple/Snapshots/README.md tools/README.md
expect "the other workflows" nothing \
  .github/workflows/accessibility-audit.yml .github/workflows/snapshot-references.yml .github/workflows/docs.yml
expect "Linux-only scripts and their tests" nothing \
  tools/apple/audit-scope.sh tools/apple/audit-scope-test.sh tools/apple/lock-test.sh tools/apple/ci-scope-test.sh \
  tools/apple/catalog-screenshot.sh
expect "the audit's retry test" nothing tools/apple/a11y-retry-test.sh
expect "the record of passes' test" nothing tools/apple/check-cache-test.sh
expect "a targeted nightly run's legs and their test" nothing \
  tools/apple/targeted-legs.sh tools/apple/targeted-legs-test.sh
expect "the generated agent context" nothing \
  plugins/westron/skills/westron/context/tokens.md llms.txt
# The Antigravity CLI's (agy) settings, its subagents' wrappers and its gate's command, and the post-edit hook both
# agents run: no Mac job.
expect "agy's manifests" nothing .agents/hooks.json .agents/rules.json .agents/skills.json .agents/agents.json
expect "agy's subagents and its gate's command" nothing .agents/agents/spec-reviewer.md .agy/test-command
expect "the post-edit hook" nothing .claude/hooks/post-edit.sh
# The plugin as agy loads it and the test of its lint hook (#316): the tools' tests read them, on Linux (the job
# `tools`), and no Mac job.
expect "agy's plugin manifest" nothing plugins/westron/plugin.json
expect "agy's plugin hooks" nothing plugins/westron/hooks.json
expect "agy's plugin installer" nothing plugins/westron/install-agy.sh
expect "the test of the plugin's lint hook" nothing tools/westron-lint-hook-test.sh
expect "agy's plugin files and a WestronUI file" "apple format package package_ios tools_macos platforms docs snapshots" \
  plugins/westron/plugin.json tools/westron-lint-hook-test.sh "$ui/Chip/ChipStyles.swift"
expect "nothing changed" nothing ""
# The web (phase 6): the Linux job `web` and no Mac work, whatever the hook's rules place the glyphs under.
expect "the web's generated tokens" web platforms/web/generated/tokens.css
expect "the web's README" nothing platforms/web/README.md
expect "a web source" web platforms/web/src/components/button.css
expect "a web test" web platforms/web/tests/button.spec.mjs
expect "a web glyph" web spec/icons/web/check.svg
expect "the web's dist, catalog, script, pins and settings" web \
  platforms/web/dist/westron.css platforms/web/catalog/index.html platforms/web/check.sh platforms/web/package.json \
  platforms/web/package-lock.json platforms/web/playwright.config.mjs platforms/web/.nvmrc
expect "the web's references" web \
  platforms/web/Snapshots/chromium/button.default.light.png platforms/web/Snapshots/environment.json
expect "the web's README and a web source" web platforms/web/README.md platforms/web/src/base.css
expect "the Design System artifact" web platforms/web/design-system/project/tokens.json
# Anything else under platforms/web/ but Markdown, which no list names yet, takes the job `web` too, and no Mac work.
expect "an unknown web file: .npmrc" web platforms/web/.npmrc
expect "an unknown web file: a build script" web platforms/web/scripts/build.mjs
expect "an unknown web file: tsconfig.json" web platforms/web/tsconfig.json
expect "the web's Markdown anywhere under it" nothing platforms/web/docs/notes.md spec/icons/web/README.md
expect "a web path and a WestronUI file" "apple format package package_ios tools_macos platforms docs snapshots web" \
  platforms/web/generated/tokens.css "$ui/Chip/ChipStyles.swift"
expect "the icon registry" "apple tools_macos web" spec/icons/icons.yaml
# The prototypes (decisions/0020): the Linux job `tools` checks them, and they select no Mac work, though the hook's
# rules give them to the tools' tests and to generate.
expect "the prototypes' handoff format" nothing spec/prototypes/README.md
expect "a prototype example and its brief" nothing \
  spec/prototypes/examples/lists-empty.html spec/prototypes/examples/lists-empty.brief.md
expect "the prototype skill and its generated library" nothing \
  plugins/westron/skills/prototype/SKILL.md plugins/westron/skills/prototype/westron/westron.css \
  plugins/westron/skills/prototype/reference/handoff-format.md

# One component.
expect "a component's WestronUI file" "apple format package package_ios tools_macos platforms docs snapshots" \
  "$ui/Chip/ChipStyles.swift"
expect "a component's catalog page" "apple format package package_ios platforms catalog snapshots" \
  "$catalog/Components/ChipPages.swift"
expect "a component's contract" "apple package package_ios tools_macos web" spec/components/chip/chip.spec.yaml
expect "a component: contract, code, generated, page, documents" \
  "apple format package package_ios tools_macos platforms catalog docs snapshots web" \
  spec/components/chip/chip.spec.yaml spec/components/chip/decisions.md "$ui/Chip/ChipStyles.swift" \
  "$ui/Generated/Chip+Contract.swift" "$catalog/Generated/Chip+Matrix.swift" "$catalog/Components/ChipPages.swift" \
  decisions/0014-core-components-and-composition.md
expect "a token file" "apple tools_macos web" tokens/color.json
expect "the design language" "apple tools_macos" design-language/03-color.md
expect "a pattern" "apple package package_ios tools_macos" spec/patterns/empty-state.md
expect "a unit test of WestronUI" "apple format package package_ios" \
  platforms/apple/Tests/WestronUITests/ChipTests.swift
expect "a snapshot test" "apple format package package_ios catalog snapshots" \
  platforms/apple/Tests/WestronSnapshotTests/SnapshotMatrixRenderTests.swift
expect "the catalog app" "apple catalog snapshots" platforms/apple/Catalog/Catalog.xcodeproj/project.xcproj
# The raw-values lint's plugin and settings: the hook's rules give them to the tools' tests too (decisions/0019).
expect "the lint's plugin" "apple format package package_ios tools_macos" \
  platforms/apple/Plugins/WestronLintPlugin/WestronLintPlugin.swift
# The lint's core and executable draw nothing: no snapshots, but the builds for iOS and watchOS (platforms,
# package-ios), which compile every target of the package.
expect "the lint's core" "apple format package package_ios tools_macos platforms" \
  platforms/apple/Sources/WestronLint/RawValues+CSS.swift
expect "the lint's executable" "apple format package package_ios tools_macos platforms" \
  platforms/apple/Sources/westron-lint/main.swift

# The DocC documentation (decisions/0021, point 5.2): the three modules' sources select docs with the rest; their
# catalogs, platforms/apple/Sources/<Module>/<Module>.docc/, docs alone, whatever the file (an article, a picture).
expect "a WestronUI Swift file: docs with package" \
  "apple format package package_ios tools_macos platforms docs snapshots" "$ui/Button/ButtonStyles.swift"
expect "a WestronContract file" "apple format package package_ios tools_macos platforms docs snapshots" \
  platforms/apple/Sources/WestronContract/Generated/ButtonVariant.swift
expect "a WestronTokens file" "apple format package package_ios tools_macos platforms docs snapshots" \
  platforms/apple/Sources/WestronTokens/Westron.swift
expect "an article of WestronUI's catalog" "apple docs" "$ui/WestronUI.docc/WestronUI.md"
expect "WestronUI's catalog: articles and a picture" "apple docs" \
  "$ui/WestronUI.docc/Components/Button.md" "$ui/WestronUI.docc/Resources/button.png"
expect "the catalogs of WestronContract and WestronTokens" "apple docs" \
  platforms/apple/Sources/WestronContract/WestronContract.docc/WestronContract.md \
  platforms/apple/Sources/WestronTokens/WestronTokens.docc/WestronTokens.md
# A Swift file in a catalog (a tutorial's code) is linted by format, as the hook selects it; a Markdown article is not.
expect "a Swift file in WestronUI's catalog: format with docs" "apple format docs" \
  "$ui/WestronUI.docc/Resources/step1.swift"
expect "a Markdown article of WestronUI's catalog: docs alone" "apple docs" "$ui/WestronUI.docc/Articles/Theming.md"
expect "a catalog and documents" "apple docs" \
  "$ui/WestronUI.docc/WestronUI.md" AGENTS.md decisions/0021-documentation.md
expect "a catalog and a WestronUI file" "apple format package package_ios tools_macos platforms docs snapshots" \
  "$ui/WestronUI.docc/WestronUI.md" "$ui/Chip/ChipStyles.swift"
# A catalog in any other target is no documentation's: it takes what its folder takes (no snapshots for Markdown).
expect "a catalog in WestronCatalog" "apple package package_ios platforms catalog" \
  "$catalog/WestronCatalog.docc/WestronCatalog.md"

# tools/ only.
expect "the tools' Swift" "apple format tools_macos web" tools/Sources/WestronTools/Generate.swift \
  tools/Tests/WestronToolsTests/GenerateTests.swift
expect "the tools' schemas and check.sh" "apple tools_macos" tools/Schemas/contract.schema.json tools/check.sh

# The references only: snapshots and nothing else on a Mac.
expect "the references only" snapshots \
  platforms/apple/Snapshots/ios/chip.default.light.png platforms/apple/Snapshots/ios/environment.json \
  platforms/apple/Snapshots/macos/chip.default.light.png platforms/apple/Snapshots/macos/environment.json
expect "the references and documents" snapshots platforms/apple/Snapshots/ios/chip.default.light.png AGENTS.md
# Long lists, as a re-recording of the references gives (up to about 3400 PNGs): a reader that stops at its first match
# behind a pipe made the scope fail under pipefail, now and then at 300 paths and every time from 600. Names generated
# here, several runs each, since the failure was intermittent.
references() { # references <count> <prefix>: that many reference paths
  awk -v n="$1" -v p="$2" 'BEGIN { for (i = 1; i <= n; i++) printf "platforms/apple/Snapshots/%s/c%04d.light.png\n", p, i }'
}
documents() { # documents <count>: that many Markdown paths, half of them under what the render reads
  awk -v n="$1" 'BEGIN { for (i = 1; i <= n; i++) printf "%s/note-%04d.md\n", (i % 2 ? "decisions" : "platforms/apple/Snapshots"), i }'
}
for run in 1 2 3; do
  # shellcheck disable=SC2046 # one path a word: the generated names have no spaces
  expect "1000 references, run $run" snapshots $(references 1000 ios)
  # shellcheck disable=SC2046
  expect "3400 references, run $run" snapshots $(references 1700 ios) $(references 1700 macos)
  # shellcheck disable=SC2046
  expect "2000 documents and 1500 references, run $run" snapshots $(documents 2000) $(references 1500 ios)
done

# The scripts in tools/apple/.
expect "the snapshot matrix's script" snapshots tools/apple/snapshot-matrix.sh
expect "the comparison and its test" snapshots tools/apple/snapshot-pages.swift tools/apple/snapshot-pages-test.sh
expect "the simulator and the lock" "apple package_ios snapshots" tools/apple/simulator.sh tools/apple/lock.sh
expect "check.sh" "apple format package package_ios platforms catalog docs" tools/apple/check.sh
# Sourced by check.sh: what check.sh runs, by a rule and not by failing open.
expect "the audit's retry machinery" "apple format package package_ios platforms catalog docs" tools/apple/a11y-retry.sh
expect "the audit's retry machinery and its test" "apple format package package_ios platforms catalog docs" \
  tools/apple/a11y-retry.sh tools/apple/a11y-retry-test.sh
expect "the record of passes" "apple format package package_ios platforms catalog docs" tools/apple/check-cache.sh
expect "the record of passes and its test" "apple format package package_ios platforms catalog docs" \
  tools/apple/check-cache.sh tools/apple/check-cache-test.sh
expect "the input source tool" "apple format package package_ios" tools/apple/input-source.swift
expect "the swift-format settings" "apple format" .swift-format
expect "the lint's settings" "apple package tools_macos" westron-lint.json

# What every check reads.
expect "the pinned Xcode" "$mac" .xcode-version
expect "the Xcode script" "$mac" tools/apple/xcode-env.sh
expect "the package manifest" "apple format package package_ios tools_macos platforms catalog docs snapshots" \
  Package.swift
expect "Git LFS's settings" "snapshots web" .lfsconfig .gitattributes

# Fail open.
expect "ci.yml" "$all" .github/workflows/ci.yml
expect "ci.yml among documents" "$all" AGENTS.md .github/workflows/ci.yml
expect "this scope" "$all" tools/apple/ci-scope.sh
expect "the base of a push" "$all" tools/apple/ci-scope-base.sh
expect "the hook's rules" "$all" .claude/hooks/stop-checks.sh
expect "an unknown top-level path" "$all" Makefile
expect "an unknown top-level directory among documents" "$all" AGENTS.md docs/guide.txt
expect "an unknown file in tools/apple/" "$all" tools/apple/new-tool.sh
expect "an unknown file under platforms/apple/" "$all" platforms/apple/Brewfile

# No base: everything.
got="$("$script" --everything < /dev/null 2> /dev/null)" || got="the script failed"
got="$(awk -F= '$2 == "true" { printf "%s%s", sep, $1; sep = " " }' <<< "$got")"
if [ "$got" = "$all" ]; then
  ok "--everything → $all"
else
  fail "--everything → \"$got\", expected \"$all\""
fi

# The base of a push, the lookup stubbed (WESTRON_CI_SCOPE_LAST_GOOD).
base_script=tools/apple/ci-scope-base.sh
expect_base() {
  local label="$1" answer="$2" expected="$3" got
  if ! got="$(WESTRON_CI_SCOPE_LAST_GOOD="$answer" GIT_ALLOW_PROTOCOL=none "$base_script" 2> /dev/null)"; then
    fail "base: $label: the script failed"
  elif [ "$got" = "$expected" ]; then
    ok "base: $label → ${expected:-nothing, everything runs}"
  else
    fail "base: $label → \"$got\", expected \"$expected\""
  fi
}
expect_base "no successful run" "" ""
expect_base "the lookup failed" error ""
expect_base "an answer that is not a SHA" "null" ""
if head="$(git rev-parse --verify --quiet HEAD 2> /dev/null)"; then
  expect_base "the last successful run's head, in the checkout" "$head" "$head"
  expect_base "a head that cannot be fetched" 0123456789abcdef0123456789abcdef01234567 ""
else
  echo "ci-scope-test: skipped: the base cases that need a git checkout"
fi

# ci.yml uses only the names the script prints, and the job mac-scope passes each on from its step `scope`.
names="$(printf '%s\n' AGENTS.md | "$script" | cut -d= -f1)"
printed="$(tr '\n' ' ' <<< "$names")"
[ "$printed" = "$all " ] || fail "the script prints \"$printed\", expected \"$all \""
used="$(grep -oE 'needs\.mac-scope\.outputs\.[A-Za-z_]+' "$workflow" | sed 's/.*\.//' | sort -u)"
[ -n "$used" ] || fail "$workflow uses no needs.mac-scope.outputs"
for name in $used; do
  grep -qx "$name" <<< "$names" || fail "$workflow uses needs.mac-scope.outputs.$name, which the script does not print"
done
for name in $names; do
  if grep -qE "^      $name: \\$\\{\\{ steps\\.scope\\.outputs\\.$name \\}\\}$" "$workflow"; then
    ok "mac-scope passes $name on"
  else
    fail "the job mac-scope in $workflow does not pass on $name (\"$name: \${{ steps.scope.outputs.$name }}\")"
  fi
done

# Without the hook's rules the script fails: CI then runs every Mac job.
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
mkdir -p "$scratch/tools/apple" "$scratch/.claude/hooks"
cp "$script" "$scratch/tools/apple/"
printf '#!/usr/bin/env bash\nexit 0\n' > "$scratch/.claude/hooks/stop-checks.sh"
chmod +x "$scratch/.claude/hooks/stop-checks.sh"
if printf 'AGENTS.md\n' | "$scratch/tools/apple/ci-scope.sh" > /dev/null 2>&1; then
  fail "the script passed with no rules from the hook"
else
  ok "no rules from the hook → the script fails"
fi

# The local gate's choice of `package` (.claude/hooks/stop-checks.sh --branch, dry run) in a scratch repository: with
# WestronUITests skipped only for package inputs that target does not read, and the step audit-scope for check.sh.
# The scratch repository's git sees no configuration of the person's or the system's (commit signing would stop it).
# hook_checks --stop-rename <old> <new>: the checks the Stop hook (its own mode, `git status`) would run after `git mv`
# of a committed file, staged.
hook_checks() { # hook_checks <path>…: the checks the hook would run for a branch that adds these files, one a line
  (
    repo="$scratch/repo"
    export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
    rm -rf "$repo"
    mkdir -p "$repo"
    git -C "$repo" -c init.defaultBranch=main init -q
    git -C "$repo" -c user.name=test -c user.email=test@example.invalid commit -q --allow-empty -m base
    if [ "$1" = --stop-rename ]; then
      mkdir -p "$repo/$(dirname "$2")" "$repo/$(dirname "$3")"
      echo "struct Moved {}" > "$repo/$2"
      git -C "$repo" add -A
      git -C "$repo" -c user.name=test -c user.email=test@example.invalid commit -q -m file
      git -C "$repo" mv "$2" "$3"
      git -C "$repo" status --porcelain | grep -q '^R ' || echo "the scratch repository shows no rename" >&2
      cd "$repo" && CLAUDE_PROJECT_DIR="$repo" WESTRON_STOP_CHECKS_DRY_RUN=1 "$root/.claude/hooks/stop-checks.sh" < /dev/null
      return
    fi
    for path in "$@"; do
      mkdir -p "$repo/$(dirname "$path")"
      : > "$repo/$path"
    done
    # A setup of the scratch repository's environment a case asks for (web_toolchain below), run here.
    "${hook_setup:-:}" "$repo"
    cd "$repo" && WESTRON_STOP_CHECKS_DRY_RUN=1 "$root/.claude/hooks/stop-checks.sh" --branch main < /dev/null
  )
}
skip_package="WESTRON_PACKAGE_SKIP=WestronUITests tools/apple/check.sh package"
expect_package() { # expect_package <label> full|skip <path>…
  local label="$1" want="$2" got checks
  shift 2
  checks="$(hook_checks "$@" 2>&1)" || true
  if grep -qx "$skip_package" <<< "$checks"; then
    got=skip
  elif grep -qx "tools/apple/check.sh package" <<< "$checks"; then
    got=full
  else
    got=none
  fi
  if [ "$got" = "$want" ]; then ok "the hook's package: $label → $want"; else fail "the hook's package: $label → $got, expected $want"; fi
}
if command -v git > /dev/null 2>&1; then
  expect_package "a component's WestronUI file" full "$ui/Chip/ChipStyles.swift"
  expect_package "the TextField style" full "$ui/TextField/TextFieldVariantStyle.swift"
  expect_package "a generated token file" full platforms/apple/Sources/WestronTokens/Generated/Icons.swift
  expect_package "WestronContract" full platforms/apple/Sources/WestronContract/Generated/ButtonVariant.swift
  expect_package "a unit test of WestronUI" full platforms/apple/Tests/WestronUITests/ChipStyleTests.swift
  expect_package "a contract" full spec/components/chip/chip.spec.yaml
  expect_package "the manifest" full Package.swift
  expect_package "check.sh" full tools/apple/check.sh
  expect_package "the pinned Xcode" full .xcode-version
  expect_package "a catalog page and WestronUI" full "$catalog/Components/ChipPages.swift" "$ui/Chip/ChipStyles.swift"
  expect_package "a catalog page" skip "$catalog/Components/ChipPages.swift"
  expect_package "a snapshot test" skip platforms/apple/Tests/WestronSnapshotTests/FieldHeightsTests.swift
  expect_package "a catalog test" skip platforms/apple/Tests/WestronCatalogTests/CatalogRegistryTests.swift
  expect_package "a pattern" skip spec/patterns/empty-state.md
  expect_package "the lint's plugin and settings" skip \
    platforms/apple/Plugins/WestronLintPlugin/WestronLintPlugin.swift westron-lint.json
  expect_package "the input source tool" skip tools/apple/input-source.swift
  expect_package "documents" none AGENTS.md
  expect_package "a DocC catalog" none "$ui/WestronUI.docc/WestronUI.md"
  expect_package "a DocC catalog and a catalog page" skip "$ui/WestronUI.docc/WestronUI.md" \
    "$catalog/Components/ChipPages.swift"
  expect_package "the web" none platforms/web/generated/tokens.css platforms/web/README.md
  # The Stop hook's own mode reads `git status`: a staged rename counts under both names.
  expect_package "a staged rename out of WestronUI (Stop hook)" full \
    --stop-rename "$ui/Chip/Moved.swift" "$catalog/Components/Moved.swift"
  expect_package "a staged rename within the catalog (Stop hook)" skip \
    --stop-rename "$catalog/Components/Moved.swift" "$catalog/Components/Renamed.swift"
  # The web's tests run only where their toolchain is installed: in the scratch repository it is not, so the hook
  # lists the steps tools (whose tests read the generated tokens), generate and site (which reads them for its swatches)
  # alone and says on stderr why the tests did not run.
  web_checks="$(hook_checks platforms/web/generated/tokens.css platforms/web/README.md 2> /dev/null)" || true
  web_reason="$(hook_checks platforms/web/generated/tokens.css platforms/web/README.md 2>&1 > /dev/null)" || true
  if [ "$web_checks" = "tools/check.sh tools generate site" ]; then
    ok "the hook: the web's generated tokens select the steps tools, generate and site, and no web test without its" \
      "toolchain"
  else
    fail "the hook: the web's paths select \"$(tr '\n' ' ' <<< "$web_checks")\"," \
      "expected \"tools/check.sh tools generate site\""
  fi
  if grep -q '^stop-checks: not run: platforms/web/check\.sh test: no packages in platforms/web/node_modules' \
    <<< "$web_reason"; then
    ok "the hook: one line says why the web's tests did not run"
  else
    fail "the hook: without the web's toolchain, stderr is \"$web_reason\""
  fi
  # With the toolchain in place, whether the browsers are there is Playwright's registry's answer, which the hook asks
  # through node. Stubbed first (the packages' runner, and a node that prints what the query would: the directories of
  # the browsers whose executable is missing, or fails): the web's tests run when it names none; a browser it names, or
  # a query that fails, keeps them from running, and the one line says so.
  web_toolchain() {
    local modules="$1/platforms/web/node_modules"
    mkdir -p "$modules/.bin" "$scratch/bin"
    printf '#!/bin/sh\nexit 0\n' > "$modules/.bin/playwright"
    printf '#!/bin/sh\nprintf "%%s" "${WEB_STUB_OUTPUT:-}"\nexit "${WEB_STUB_STATUS:-0}"\n' > "$scratch/bin/node"
    chmod +x "$modules/.bin/playwright" "$scratch/bin/node"
  }
  web_hook() { # web_hook <setup> <path>: the hook's checks and its stderr for a branch that adds the path
    hook_setup="$1" PLAYWRIGHT_BROWSERS_PATH="$scratch/browsers" hook_checks "$2" 2>&1
  }
  install_hint="(\`npx playwright install chromium webkit firefox\` in platforms/web)"
  web_ready="$(PATH="$scratch/bin:$PATH" web_hook web_toolchain platforms/web/src/components/button.css)" || true
  if [ "$web_ready" = $'platforms/web/check.sh test\ntools/check.sh tools raw-values generate site' ]; then
    ok "the hook: a web source with the browsers installed selects the web's tests, and tools, raw-values, generate" \
      "and site"
  else
    fail "the hook: a web source with the browsers installed selects \"$(tr '\n' ' ' <<< "$web_ready")\""
  fi
  web_ready="$(WEB_STUB_OUTPUT="$scratch/browsers/webkit-2388" PATH="$scratch/bin:$PATH" \
    web_hook web_toolchain platforms/web/tests/button.spec.mjs)" || true
  expected="stop-checks: not run: platforms/web/check.sh test: Playwright's browsers are not installed:"
  if [ "$web_ready" = "$expected $scratch/browsers/webkit-2388 $install_hint" ]; then
    ok "the hook: a missing browser keeps the web's tests from running, and the one line names it"
  else
    fail "the hook: with WebKit missing, the hook says \"$web_ready\""
  fi
  web_ready="$(WEB_STUB_OUTPUT="Error: Cannot find module" WEB_STUB_STATUS=1 PATH="$scratch/bin:$PATH" \
    web_hook web_toolchain platforms/web/tests/button.spec.mjs)" || true
  expected="stop-checks: not run: platforms/web/check.sh test: Playwright could not say whether its browsers are"
  if [ "$web_ready" = "$expected installed (node exited 1: Error: Cannot find module)" ]; then
    ok "the hook: a query that fails keeps the web's tests from running, and the one line says so"
  else
    fail "the hook: with the query failing, the hook says \"$web_ready\""
  fi
  # Then the hook's own query, where node is on the PATH (not in the Linux job's Swift image), against a stand-in for
  # Playwright's registry that resolves WebKit to the revision browsers.json overrides its pinned one with on this
  # system (2251 for 2388, as Playwright 1.65.2 does on macOS 14): installed there, the tests run, though no directory
  # of the pinned revision exists; gone, the line names that directory.
  web_registry() {
    local modules="$1/platforms/web/node_modules"
    mkdir -p "$modules/.bin" "$modules/playwright-core/lib"
    printf '#!/bin/sh\nexit 0\n' > "$modules/.bin/playwright"
    chmod +x "$modules/.bin/playwright"
    printf '{ "name": "playwright-core" }\n' > "$modules/playwright-core/package.json"
    cat > "$modules/playwright-core/lib/coreBundle.js" << 'EOF'
const { join } = require("node:path");
const directories = {
  chromium: "chromium-1255", "chromium-headless-shell": "chromium_headless_shell-1255",
  firefox: "firefox-1572", webkit: "webkit-2251",
};
const executable = (name) => {
  const directory = join(process.env.PLAYWRIGHT_BROWSERS_PATH, directories[name]);
  return { directory, executablePath: () => join(directory, "run") };
};
exports.registry = { registry: { findExecutable: (name) => (name in directories ? executable(name) : undefined) } };
EOF
  }
  if command -v node > /dev/null 2>&1; then
    rm -rf "$scratch/browsers"
    for browser in chromium-1255 chromium_headless_shell-1255 firefox-1572 webkit-2251; do
      mkdir -p "$scratch/browsers/$browser"
      : > "$scratch/browsers/$browser/run"
    done
    web_ready="$(web_hook web_registry platforms/web/tests/button.spec.mjs)" || true
    if [ "$web_ready" = "platforms/web/check.sh test" ]; then
      ok "the hook's query: WebKit at its overridden revision counts as installed"
    else
      fail "the hook's query: with WebKit at its overridden revision, the hook says \"$web_ready\""
    fi
    rm "$scratch/browsers/webkit-2251/run"
    web_ready="$(web_hook web_registry platforms/web/tests/button.spec.mjs)" || true
    expected="stop-checks: not run: platforms/web/check.sh test: Playwright's browsers are not installed:"
    if [ "$web_ready" = "$expected $scratch/browsers/webkit-2251 $install_hint" ]; then
      ok "the hook's query: WebKit missing at its overridden revision, the line names it"
    else
      fail "the hook's query: with WebKit missing, the hook says \"$web_ready\""
    fi
  else
    echo "ci-scope-test: skipped: the hook's own query of Playwright's registry, which needs node"
  fi
  expect_hook() { # expect_hook <label> <expected checks, "; " between them> <path>…: the hook's stdout, not stderr
    local label="$1" want="$2" got
    shift 2
    got="$(hook_checks "$@" 2> /dev/null | awk '{ printf "%s%s", sep, $0; sep = "; " }')" || true
    if [ "$got" = "$want" ]; then ok "the hook: $label → $want"; else fail "the hook: $label → \"$got\", expected \"$want\""; fi
  }
  # What westron-lint.json lists (the web's CSS), what generate reads or writes (the web's sources, library, catalog,
  # generated tests, the prototypes and the prototype skill), what the tools' tests read (PrototypeTests: the
  # examples, their briefs, the skill's SKILL.md; the web's CSS), and what westron's site reads or copies (the web's
  # sources, library and catalog; its own template and layout, which the lint holds too).
  expect_hook "a web source" "tools/check.sh tools raw-values generate site" platforms/web/src/components/button.css
  expect_hook "the web's library" "tools/check.sh tools generate site" platforms/web/dist/westron.css \
    platforms/web/dist/westron.js
  expect_hook "the web's catalog and generated tests" "tools/check.sh generate site" \
    platforms/web/catalog/index.html platforms/web/tests/generated/matrix.json
  expect_hook "the prototypes' handoff format" "tools/check.sh tools generate" spec/prototypes/README.md
  expect_hook "a prototype example and its brief" "tools/check.sh tools generate" \
    spec/prototypes/examples/lists-empty.html spec/prototypes/examples/lists-empty.brief.md
  expect_hook "the prototype skill" "tools/check.sh tools generate" plugins/westron/skills/prototype/SKILL.md
  expect_hook "the prototype skill's generated library" "tools/check.sh tools generate" \
    plugins/westron/skills/prototype/westron/westron.css
  expect_hook "the lint's settings" "$skip_package; tools/check.sh tools raw-values" westron-lint.json
  expect_hook "the site's layout" "tools/check.sh tools raw-values site" platforms/web/site/site.css
  # agy's manifests are parsed; its subagents' wrappers and its gate's command select nothing; the post-edit hook is
  # parsed and tested here (step ci-scope); the plugin's files for agy and the test of its lint hook (#316) select the
  # tools' tests, which read or run them, and a script is parsed.
  expect_hook "agy's manifests" "jq -e . .agents/agents.json > /dev/null; jq -e . .agents/hooks.json > /dev/null;\
 jq -e . .agents/rules.json > /dev/null; jq -e . .agents/skills.json > /dev/null" \
    .agents/hooks.json .agents/rules.json .agents/skills.json .agents/agents.json
  expect_hook "agy's subagents and its gate's command" "" .agents/agents/spec-reviewer.md .agy/test-command
  expect_hook "the post-edit hook" "bash -n .claude/hooks/post-edit.sh; tools/check.sh ci-scope" .claude/hooks/post-edit.sh
  expect_hook "agy's plugin manifest" "tools/check.sh tools" plugins/westron/plugin.json
  expect_hook "agy's plugin hooks" "tools/check.sh tools" plugins/westron/hooks.json
  expect_hook "agy's plugin installer" "bash -n plugins/westron/install-agy.sh; tools/check.sh tools" \
    plugins/westron/install-agy.sh
  expect_hook "the test of the plugin's lint hook" "bash -n tools/westron-lint-hook-test.sh; tools/check.sh tools" \
    tools/westron-lint-hook-test.sh
  docc_checks="$(hook_checks "$ui/WestronUI.docc/WestronUI.md" 2> /dev/null)" || true
  if grep -qx "tools/apple/check.sh docs" <<< "$docc_checks" &&
    ! grep -qE '^tools/apple/check\.sh (package|platforms)$' <<< "$docc_checks"; then
    ok "the hook: a DocC catalog selects docs, and neither package nor platforms"
  else
    fail "the hook: a DocC catalog selects \"$(tr '\n' ' ' <<< "$docc_checks")\""
  fi
  expect_hook "a WestronTokens file: docs with the rest" "tools/apple/check.sh format; tools/apple/check.sh package;\
 tools/apple/check.sh platforms; tools/apple/check.sh docs; tools/check.sh tools site" \
    platforms/apple/Sources/WestronTokens/Westron.swift
  if [ -z "$(hook_checks platforms/web/README.md 2>&1)" ]; then
    ok "the hook: the web's README selects no check"
  else
    fail "the hook: the web's README selects \"$(hook_checks platforms/web/README.md 2>&1 | tr '\n' ' ')\""
  fi
  if grep -qE '^tools/check\.sh .*audit-scope' <<< "$(hook_checks tools/apple/check.sh)"; then
    ok "the hook: check.sh selects the step audit-scope"
  else
    fail "the hook: check.sh does not select the step audit-scope"
  fi

  # The Stop hook in its own mode, run for real in a scratch repository whose base commit has a stand-in for
  # tools/apple/xcode-env.sh (the Xcode is always found) and whose work tree adds the paths given, each a broken script
  # (`fi` alone), so that a changed tools/broken.sh fails its check, `bash -n`. stop_hook <input JSON> [<path>…]: the
  # hook's stdout, then a line `exit <status>`; its stderr in $scratch/stop-stderr.
  stop_hook() {
    (
      local repo="$scratch/stop-repo" input="$1" output status=0
      shift
      export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
      rm -rf "$repo"
      mkdir -p "$repo/tools/apple"
      git -C "$repo" -c init.defaultBranch=main init -q
      printf ':\n' > "$repo/tools/apple/xcode-env.sh"
      printf '.build/\n' > "$repo/.gitignore"
      git -C "$repo" add -A
      git -C "$repo" -c user.name=test -c user.email=test@example.invalid commit -q -m base
      for path in "$@"; do
        mkdir -p "$repo/$(dirname "$path")"
        printf 'fi\n' > "$repo/$path"
      done
      cd "$repo" || exit 1
      output="$(CLAUDE_PROJECT_DIR="$repo" "$root/.claude/hooks/stop-checks.sh" <<< "$input" 2> "$scratch/stop-stderr")" ||
        status=$?
      printf '%s\nexit %s\n' "$output" "$status"
    )
  }
  expect_stop() { # expect_stop <label> <expected stdout and status> <input JSON> [<path>…]
    local label="$1" want="$2" got
    shift 2
    got="$(stop_hook "$@")"
    if [ "$got" = "$want" ]; then ok "the Stop hook: $label"; else fail "the Stop hook: $label → \"$got\", expected \"$want\""; fi
  }
  claude_stop='{"session_id": "s", "stop_hook_active": false, "hook_event_name": "Stop"}'
  agy_stop() { # agy_stop <continuationActive> <terminationReason>: agy's input to a Stop hook
    printf '{"conversationId": "c", "hookEventName": "Stop", "executionNum": 0, "continuationActive": %s,' "$1"
    printf ' "terminationReason": "%s", "fullyIdle": true, "workspacePaths": ["%s"]}' "$2" "$scratch/stop-repo"
  }
  expect_stop "Claude Code, a clean tree → exit 0" ""$'\n'"exit 0" "$claude_stop"
  expect_stop "Claude Code, a failing check → exit 2" ""$'\n'"exit 2" "$claude_stop" tools/broken.sh
  if grep -q '^Check failed: bash -n tools/broken\.sh$' "$scratch/stop-stderr"; then
    ok "the Stop hook: Claude Code, a failing check is told on stderr"
  else
    fail "the Stop hook: Claude Code, a failing check: stderr is \"$(cat "$scratch/stop-stderr")\""
  fi
  if command -v jq > /dev/null 2>&1 || command -v python3 > /dev/null 2>&1 || command -v plutil > /dev/null 2>&1; then
    expect_stop "agy, a clean tree → {}" $'{}\nexit 0' "$(agy_stop false NO_TOOL_CALL)"
    expect_stop "agy, sent back already in this turn → {}, no check" $'{}\nexit 0' "$(agy_stop true NO_TOOL_CALL)" \
      tools/broken.sh
    expect_stop "agy, a turn canceled → {}, no check" $'{}\nexit 0' "$(agy_stop false USER_CANCELED)" tools/broken.sh
    expect_stop "agy, a turn that ended in an error → {}, no check" $'{}\nexit 0' "$(agy_stop false ERROR)" \
      tools/broken.sh
    got="$(WESTRON_STOP_CHECKS_DRY_RUN=1 stop_hook "$(agy_stop false NO_TOOL_CALL)" tools/broken.sh)"
    if [ "$got" = $'{}\nexit 0' ] && grep -qx 'bash -n tools/broken\.sh' "$scratch/stop-stderr"; then
      ok "the Stop hook: agy, a dry run → {} on stdout, the checks on stderr"
    else
      fail "the Stop hook: agy, a dry run → \"$got\", stderr \"$(cat "$scratch/stop-stderr")\""
    fi
    got="$(stop_hook "$(agy_stop false NO_TOOL_CALL)" tools/broken.sh)"
    want='{"decision": "continue", "reason": "Check failed: bash -n tools/broken.sh\n'
    if [ "$(grep -c '' <<< "$got")" = 2 ] && [[ "$got" == "$want"* ]] &&
      [[ "$got" == *'If it cannot be fixed, explain the reason to the human."}'$'\n''exit 0' ]]; then
      ok "the Stop hook: agy, a failing check → {\"decision\": \"continue\", \"reason\": …} alone on stdout, exit 0"
    else
      fail "the Stop hook: agy, a failing check → \"$got\""
    fi
    if command -v jq > /dev/null 2>&1; then
      if [ "$(head -n 1 <<< "$got" | jq -r '.decision + " " + (.reason | split("\n") | .[0])')" = \
        "continue Check failed: bash -n tools/broken.sh" ]; then
        ok "the Stop hook: agy, the failing check's object is JSON"
      else
        fail "the Stop hook: agy, the failing check's object is not the JSON expected: $(head -n 1 <<< "$got")"
      fi
    fi
  else
    echo "ci-scope-test: skipped: the Stop hook's cases for agy, which need jq, python3 or plutil"
  fi
else
  echo "ci-scope-test: skipped: the hook's cases, which need git"
fi

# The post-edit hook (.claude/hooks/post-edit.sh) in a scratch tree with stand-ins for tools/apple/xcode-env.sh (the
# Xcode is found unless STUB_NO_XCODE is set) and tools/westron (the lint fails, naming the file, when STUB_LINT_STATUS
# is 1): Claude Code's input and agy's, a CSS file of the web's sources, which it lints and does not format.
edit_repo="$scratch/edit-repo"
mkdir -p "$edit_repo/tools/apple" "$edit_repo/platforms/web/src"
printf '27.2\n' > "$edit_repo/.xcode-version"
printf '[ -z "${STUB_NO_XCODE:-}" ]\n' > "$edit_repo/tools/apple/xcode-env.sh"
printf '#!/bin/sh\nprintf "raw value at %%s:1\\n" "$3"\nexit "${STUB_LINT_STATUS:-0}"\n' > "$edit_repo/tools/westron"
chmod +x "$edit_repo/tools/westron"
css="$edit_repo/platforms/web/src/button.css"
printf 'a { color: #fff; }\n' > "$css"
edit_hook() { # edit_hook <input JSON> [<VAR=value>…]: the hook's stdout, then a line `exit <status>`
  local input="$1" output status=0
  shift
  output="$(env CLAUDE_PROJECT_DIR="$edit_repo" "$@" "$root/.claude/hooks/post-edit.sh" <<< "$input" 2> "$scratch/edit-stderr")" ||
    status=$?
  printf '%s\nexit %s' "$output" "$status"
}
expect_edit() { # expect_edit <label> <expected stdout and status> <input JSON> [<VAR=value>…]
  local label="$1" want="$2" got
  shift 2
  got="$(edit_hook "$@")"
  if [ "$got" = "$want" ]; then ok "the post-edit hook: $label"; else fail "the post-edit hook: $label → \"$got\", expected \"$want\""; fi
}
agy_edit() { # agy_edit <argument> <file> [<more JSON fields>]: agy's input to a PostToolUse hook for edit_file
  printf '{"conversationId": "c", "hookEventName": "PostToolUse", "stepIdx": 3, "cwd": "%s",' "$edit_repo"
  printf ' "toolCall": {"id": "t", "name": "edit_file", "args": {"%s": "%s"}}%s}' "$1" "$2" "${3:-}"
}
expect_edit "Claude Code, a file it does not check → exit 0" $'\nexit 0' \
  "{\"tool_input\": {\"file_path\": \"$edit_repo/README.md\"}}"
expect_edit "Claude Code, a clean CSS file → exit 0" $'\nexit 0' "{\"tool_input\": {\"file_path\": \"$css\"}}"
expect_edit "Claude Code, a raw value → exit 2" $'\nexit 2' "{\"tool_input\": {\"file_path\": \"$css\"}}" \
  STUB_LINT_STATUS=1
if [ "$(cat "$scratch/edit-stderr")" = "raw value at $css:1" ]; then
  ok "the post-edit hook: Claude Code, a raw value is told on stderr"
else
  fail "the post-edit hook: Claude Code, a raw value: stderr is \"$(cat "$scratch/edit-stderr")\""
fi
if command -v jq > /dev/null 2>&1 || command -v python3 > /dev/null 2>&1; then
  expect_edit "agy, a tool call that failed → {}" $'{}\nexit 0' "$(agy_edit Path "$css" ', "error": "exit status 1"')" \
    STUB_LINT_STATUS=1
  expect_edit "agy, a file it does not check → {}" $'{}\nexit 0' "$(agy_edit Path "$edit_repo/README.md")" \
    STUB_LINT_STATUS=1
  expect_edit "agy, a file that is not there → {}" $'{}\nexit 0' "$(agy_edit Path "$edit_repo/platforms/web/src/gone.css")" \
    STUB_LINT_STATUS=1
  expect_edit "agy, a clean CSS file → {}" $'{}\nexit 0' "$(agy_edit Path "$css")"
  expect_edit "agy, a raw value → the result overwritten, exit 0" \
    '{"overwriteResult": "Edited '"$css"'.\n\nraw value at '"$css"':1"}'$'\nexit 0' "$(agy_edit Path "$css")" \
    STUB_LINT_STATUS=1
  expect_edit "agy, a raw value after the tool's result → both, exit 0" \
    '{"overwriteResult": "The file was \"edited\".\n\nraw value at '"$css"':1"}'$'\nexit 0' \
    "$(agy_edit TargetFile "$css" ', "result": "The file was \"edited\"."')" STUB_LINT_STATUS=1
  expect_edit "agy, no Xcode → the result overwritten with a note, exit 0" \
    '{"overwriteResult": "Edited '"$css"'.\n\npost-edit: Xcode 27.2 not found, so '"$css"' is neither linted nor'\
' formatted; tools/check.sh and tools/apple/check.sh format will catch this later"}'$'\nexit 0' \
    "$(agy_edit file_path "$css")" STUB_NO_XCODE=1
else
  echo "ci-scope-test: skipped: the post-edit hook's cases for agy, which need jq or python3"
fi

# Every repository file a test of WestronUITests reads at run time (`appendingPathComponent("<path>")`) is a path the
# rule of that target places, so that a change of it never skips them.
target_rule="$(.claude/hooks/stop-checks.sh --rules | awk -F '\t' '$1 == "package-target WestronUITests" { print $2 }')"
if [ -z "$target_rule" ]; then
  fail "the hook prints no rule \"package-target WestronUITests\""
else
  reads="$(grep -rhoE 'appendingPathComponent\("[^"]+"\)' platforms/apple/Tests/WestronUITests |
    sed -E 's/.*\("(.*)"\)/\1/' | sort -u)"
  [ -n "$reads" ] || fail "no run-time read found in platforms/apple/Tests/WestronUITests: has the way they read changed?"
  unplaced="$(grep -vE "$target_rule" <<< "$reads" || true)"
  if [ -z "$unplaced" ]; then
    ok "the files WestronUITests reads at run time are its rule's ($(grep -c '' <<< "$reads"))"
  else
    fail "WestronUITests reads, at run time, what its rule in the hook does not place: $(tr '\n' ' ' <<< "$unplaced")"
  fi
  # The other ways to name a repository file that a grep can see fail, so that a test reading one is noticed: a source
  # that starts from #filePath or #file with no appendingPathComponent("…") literal, `contentsOfFile`, `FileManager`,
  # and `fileURLWithPath:` given a relative literal on its line or the next (an absolute one, as IconTests' plist of
  # the system's symbols, is outside the repository). What it cannot see: a path built from variables or
  # interpolation, or reached through another function or type; the target's resources are WestronUI's, which its
  # rule places.
  other="$(
    for source in $(grep -rlE '#file(Path)?([^A-Za-z]|$)' platforms/apple/Tests/WestronUITests); do
      grep -qE 'appendingPathComponent\("[^"]+"\)' "$source" || echo "$source: #filePath with no path literal"
    done
    grep -rnE 'contentsOfFile|FileManager' platforms/apple/Tests/WestronUITests || true
    grep -rhA1 'fileURLWithPath:' platforms/apple/Tests/WestronUITests | grep -oE '"[^"#][^"]*"' | grep -v '^"/' || true
  )"
  if [ -z "$other" ]; then
    ok "WestronUITests names no repository file in a way the check above cannot see"
  else
    fail "WestronUITests reads a file in a way the check of its rule cannot place: $(tr '\n' ' ' <<< "$other")"
  fi
fi

# check.sh's package_skip: WestronUITests left out only off CI; another value fails.
skip_of() { # skip_of <WESTRON_PACKAGE_SKIP> [CI]: package_skip's output and status, read from check.sh
  (
    unset GITHUB_ACTIONS CI
    [ -z "${2:-}" ] || export CI=true
    # The function alone, cut from check.sh (bash 3.2 cannot source a process substitution).
    eval "$(sed -n '/^package_skip() {$/,/^}$/p' tools/apple/check.sh)"
    WESTRON_PACKAGE_SKIP="$1" package_skip 2> /dev/null && echo "status 0" || echo "status $?"
  )
}
[ "$(skip_of "")" = "status 0" ] && ok "package_skip: nothing by default" || fail "package_skip by default: $(skip_of "")"
[ "$(skip_of WestronUITests)" = $'^WestronUITests\\.\nstatus 0' ] && ok "package_skip: WestronUITests" ||
  fail "package_skip WestronUITests: $(skip_of WestronUITests)"
[ "$(skip_of WestronUITests CI)" = "status 0" ] && ok "package_skip: nothing on CI" ||
  fail "package_skip WestronUITests on CI: $(skip_of WestronUITests CI)"
[ "$(skip_of WestronSnapshotTests)" = "status 2" ] && ok "package_skip: another value fails" ||
  fail "package_skip WestronSnapshotTests: $(skip_of WestronSnapshotTests)"

if command -v agy > /dev/null 2>&1; then
  # `agy agents` lists only user/plugin agents in this agy build; `agy --agent <unknown> --print ok` loads workspace
  # `.agents/agents/` and prints `(available: ...)` without starting a session.
  agy_agents_out="$(cd "$root" && agy --agent __nonexistent__ --print "ok" 2>&1 || true)"
  if grep -q "operation not permitted" <<< "$agy_agents_out"; then
    echo "ci-scope-test: skipped: agy agent check (sandboxed)"
  else
    for agent in spec-reviewer a11y-auditor; do
      if grep -qE "(^|[[:space:],(])$agent([[:space:],)]|$)" <<< "$agy_agents_out"; then
        ok "agy --agent lists $agent"
      else
        fail "agy --agent did not list $agent: $agy_agents_out"
      fi
    done
  fi
else
  echo "ci-scope-test: skipped: agy agent check (agy not installed)"
fi

if [ "$failures" -gt 0 ]; then
  echo "ci-scope-test: $failures failed" >&2
  exit 1
fi
echo "ci-scope-test: all passed"
