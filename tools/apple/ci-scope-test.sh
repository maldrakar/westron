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
#     references and glyphs take the job `web` and no Mac work, its README nothing, and a Swift path beside them what
#     it takes alone; the contracts, tokens, icon registry and generators take `web` too), and fail open:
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
#     generate and the web's tests, which run only where their toolchain is installed (else one line on stderr says
#     why), and the step audit-scope of tools/check.sh for check.sh; and in the Stop hook's own mode
#     (`git status`), a staged rename out of WestronUI counted under its old name too;
#   - every repository file a test of WestronUITests reads at run time is placed by that target's rule, and no test of
#     it reads one in another way a grep can see (#filePath with no path literal, contentsOfFile, FileManager, a
#     relative fileURLWithPath:);
#   - check.sh's package_skip: nothing by default, WestronUITests off CI only, another value fails.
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

mac="apple format package package_ios tools_macos platforms catalog snapshots"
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
  .github/workflows/accessibility-audit.yml .github/workflows/snapshot-references.yml
expect "Linux-only scripts and their tests" nothing \
  tools/apple/audit-scope.sh tools/apple/audit-scope-test.sh tools/apple/lock-test.sh tools/apple/ci-scope-test.sh \
  tools/apple/catalog-screenshot.sh
expect "the audit's retry test" nothing tools/apple/a11y-retry-test.sh
expect "the record of passes' test" nothing tools/apple/check-cache-test.sh
expect "a targeted nightly run's legs and their test" nothing \
  tools/apple/targeted-legs.sh tools/apple/targeted-legs-test.sh
expect "the generated agent context" nothing \
  plugins/westron/skills/westron/context/tokens.md llms.txt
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
expect "a web path and a WestronUI file" "apple format package package_ios tools_macos platforms snapshots web" \
  platforms/web/generated/tokens.css "$ui/Chip/ChipStyles.swift"
expect "the icon registry" "apple tools_macos web" spec/icons/icons.yaml

# One component.
expect "a component's WestronUI file" "apple format package package_ios tools_macos platforms snapshots" \
  "$ui/Chip/ChipStyles.swift"
expect "a component's catalog page" "apple format package package_ios platforms catalog snapshots" \
  "$catalog/Components/ChipPages.swift"
expect "a component's contract" "apple package package_ios tools_macos web" spec/components/chip/chip.spec.yaml
expect "a component: contract, code, generated, page, documents" \
  "apple format package package_ios tools_macos platforms catalog snapshots web" \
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
expect "check.sh" "apple format package package_ios platforms catalog" tools/apple/check.sh
# Sourced by check.sh: what check.sh runs, by a rule and not by failing open.
expect "the audit's retry machinery" "apple format package package_ios platforms catalog" tools/apple/a11y-retry.sh
expect "the audit's retry machinery and its test" "apple format package package_ios platforms catalog" \
  tools/apple/a11y-retry.sh tools/apple/a11y-retry-test.sh
expect "the record of passes" "apple format package package_ios platforms catalog" tools/apple/check-cache.sh
expect "the record of passes and its test" "apple format package package_ios platforms catalog" \
  tools/apple/check-cache.sh tools/apple/check-cache-test.sh
expect "the input source tool" "apple format package package_ios" tools/apple/input-source.swift
expect "the swift-format settings" "apple format" .swift-format
expect "the lint's settings" "apple package package_ios tools_macos" westron-lint.json

# What every check reads.
expect "the pinned Xcode" "$mac" .xcode-version
expect "the Xcode script" "$mac" tools/apple/xcode-env.sh
expect "the package manifest" "apple format package package_ios tools_macos platforms catalog snapshots" Package.swift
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
  expect_package "the web" none platforms/web/generated/tokens.css platforms/web/README.md
  # The Stop hook's own mode reads `git status`: a staged rename counts under both names.
  expect_package "a staged rename out of WestronUI (Stop hook)" full \
    --stop-rename "$ui/Chip/Moved.swift" "$catalog/Components/Moved.swift"
  expect_package "a staged rename within the catalog (Stop hook)" skip \
    --stop-rename "$catalog/Components/Moved.swift" "$catalog/Components/Renamed.swift"
  # The web's tests run only where their toolchain is installed: in the scratch repository it is not, so the hook
  # lists the step generate alone and says on stderr why the tests did not run.
  web_checks="$(hook_checks platforms/web/generated/tokens.css platforms/web/README.md 2> /dev/null)" || true
  web_reason="$(hook_checks platforms/web/generated/tokens.css platforms/web/README.md 2>&1 > /dev/null)" || true
  if [ "$web_checks" = "tools/check.sh generate" ]; then
    ok "the hook: the web's generated tokens select the step generate, and no web test without its toolchain"
  else
    fail "the hook: the web's paths select \"$(tr '\n' ' ' <<< "$web_checks")\", expected \"tools/check.sh generate\""
  fi
  if grep -q '^stop-checks: not run: platforms/web/check\.sh test: no packages in platforms/web/node_modules' \
    <<< "$web_reason"; then
    ok "the hook: one line says why the web's tests did not run"
  else
    fail "the hook: without the web's toolchain, stderr is \"$web_reason\""
  fi
  # With the toolchain in place (stubbed: the packages' runner and browsers.json, node on the PATH, the browsers'
  # directories), the web's tests run; with a browser missing, they do not, and the line names it.
  web_toolchain() {
    local modules="$1/platforms/web/node_modules"
    mkdir -p "$modules/.bin" "$modules/playwright-core" "$scratch/bin" "$scratch/browsers"
    printf '#!/bin/sh\nexit 0\n' > "$modules/.bin/playwright"
    printf '#!/bin/sh\nexit 0\n' > "$scratch/bin/node"
    chmod +x "$modules/.bin/playwright" "$scratch/bin/node"
    # The layout of Playwright 1.65.2's file, a key a line.
    cat > "$modules/playwright-core/browsers.json" << 'EOF'
{
  "comment": "Do not edit this file, use utils/roll_browser.js",
  "browsers": [
    {
      "name": "chromium",
      "revision": "1255",
      "installByDefault": true
    },
    {
      "name": "chromium-headless-shell",
      "revision": "1255",
      "installByDefault": true
    },
    {
      "name": "firefox",
      "revision": "1572",
      "installByDefault": true,
      "revisionOverrides": {
        "mac14": "1500"
      }
    },
    {
      "name": "webkit",
      "revision": "2388",
      "installByDefault": true
    },
    {
      "name": "ffmpeg",
      "revision": "1013",
      "installByDefault": true
    }
  ]
}
EOF
  }
  rm -rf "$scratch/browsers"
  mkdir -p "$scratch/browsers/chromium-1255" "$scratch/browsers/chromium_headless_shell-1255" \
    "$scratch/browsers/firefox-1572" "$scratch/browsers/webkit-2388"
  web_ready="$(hook_setup=web_toolchain PATH="$scratch/bin:$PATH" PLAYWRIGHT_BROWSERS_PATH="$scratch/browsers" \
    hook_checks platforms/web/src/components/button.css 2>&1)" || true
  if [ "$web_ready" = "platforms/web/check.sh test" ]; then
    ok "the hook: a web source with the toolchain installed selects the web's tests alone"
  else
    fail "the hook: a web source with the toolchain installed selects \"$(tr '\n' ' ' <<< "$web_ready")\""
  fi
  rmdir "$scratch/browsers/webkit-2388"
  web_ready="$(hook_setup=web_toolchain PATH="$scratch/bin:$PATH" PLAYWRIGHT_BROWSERS_PATH="$scratch/browsers" \
    hook_checks spec/icons/web/check.svg 2>&1 > /dev/null)" || true
  if grep -q "not run: platforms/web/check\.sh test: Playwright's browsers are not in .*: webkit-2388 " <<< "$web_ready"
  then
    ok "the hook: a missing browser keeps the web's tests from running, and the line names it"
  else
    fail "the hook: with WebKit missing, stderr is \"$web_ready\""
  fi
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
else
  echo "ci-scope-test: skipped: the hook's cases, which need git"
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

if [ "$failures" -gt 0 ]; then
  echo "ci-scope-test: $failures failed" >&2
  exit 1
fi
echo "ci-scope-test: all passed"
