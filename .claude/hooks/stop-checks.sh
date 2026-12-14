#!/usr/bin/env bash
# Stop: does not let the agent finish its work until the checks of the affected parts pass.
#
# Affected means uncommitted changes and new files, a renamed file under both names, and each check runs only when
# they touch what it reads (below).
# The result is remembered by a fingerprint of the changes (.build/agent/): after a success, stopping again without
# new edits reruns nothing. If a check failed and the agent stops again without changing anything, it is let go: it
# could not fix the failure and must explain the reason to the human. Exit code 2 returns the failed check and the tail
# of its output to the agent.
#
# The Stop hook of two agents, told apart by the input JSON on stdin: Claude Code's (.claude/settings.json; its input has
# `session_id`, `stop_hook_active`) and the Antigravity CLI's, agy (.agents/hooks.json; `hookEventName` "Stop" with
# `terminationReason`, `conversationId` or `continuationActive`). agy reads stdout as one JSON object and ignores the
# exit code, so for it the script always exits 0 and prints only that object: `{}` to let the agent stop, or
# `{"decision": "continue", "reason": "<the failed check and the tail of its output>"}` to send it back; everything
# else it prints goes to stderr. It runs nothing when a Stop hook already sent the agent back in this turn
# (`continuationActive`) or when the turn ended otherwise than normally (a `terminationReason` other than
# NO_TOOL_CALL: canceled, an error, a limit). The input JSON is read with jq, else python3, else plutil.
#
# --branch [<base>] (default base: main) is the same selection for work that is already committed, as the
# orchestrator's test gate runs it (.claude/test-command) in an implementer's worktree before it hands back. It works
# in the git checkout of the current directory, not in CLAUDE_PROJECT_DIR (the gate's points at the main checkout).
# Affected means everything since the merge base of HEAD with <base>, committed or not, and new files; a renamed
# file counts under both names. A missing base or merge base fails, and so does a missing Xcode. A failure fails
# every time (exit 1): there is no "unchanged since the last failure" release. A success is remembered by its own
# fingerprint (HEAD, the merge base, the uncommitted changes and new files), apart from the Stop hook's.
#
# WESTRON_STOP_CHECKS_DRY_RUN=1 prints the checks it would run, one per line, and exits 0 without running them or
# writing the fingerprint, in either mode.
#
# --rules prints what each check reads, a line `<check><TAB><extended regex of paths>` each (format, package,
# platforms, catalog, docs, `docc-catalogs`, the DocC catalogs that package and platforms leave out, `package-target
# WestronUITests`, what that test target reads, web, what the web's tests read, and `tools-step <step>` for each step
# of tools/check.sh, the tools and the toolchain included),
# and exits 0 without looking at any change. CI's scope of its Mac and web jobs (tools/apple/ci-scope.sh) reads them,
# so the hook and CI select from one set of rules: a change of them here changes both.
#
# The web's tests (platforms/web/check.sh test, about 30 s) run when a change touches what they read, and only where
# the person has installed their toolchain once (platforms/web/README.md, "Checks"): the packages in
# platforms/web/node_modules, `node` on the PATH and the browsers that Playwright pins. Otherwise one line on stderr says
# that they were not run and why; the hook installs nothing.
set -uo pipefail

mode=stop
base=main
case "$#:${1:-}" in
  0:) ;;
  1:--branch) mode=branch ;;
  2:--branch) mode=branch base="$2" ;;
  1:--rules) mode=rules ;;
  *)
    echo "usage: stop-checks.sh [--branch [<base>] | --rules]" >&2
    exit 64
    ;;
esac

# field <dotted key>: the value at that key of the input JSON, a string as it is, anything else as JSON (`true`);
# nothing when the key is missing or null. json_string <text>: the text as a JSON string literal, control characters but
# newline, return and tab dropped. (The same as in post-edit.sh.)
field() {
  if command -v jq > /dev/null 2>&1; then
    jq -r --arg key "$1" 'try (getpath($key | split(".") | map(tonumber? // .))
      | if . == null then empty elif type == "string" then . else tojson end) catch empty' <<< "$input" 2> /dev/null
  elif command -v python3 > /dev/null 2>&1; then
    python3 -I -c '
import json, sys
try:
    value = json.load(sys.stdin)
    for key in sys.argv[1].split("."):
        value = value[int(key)] if isinstance(value, list) and key.isdigit() else value[key]
except Exception:
    sys.exit(0)
if value is not None:
    sys.stdout.write(value if isinstance(value, str) else json.dumps(value))
' "$1" <<< "$input" 2> /dev/null
  else
    plutil -extract "$1" raw -o - - <<< "$input" 2> /dev/null
  fi
}
json_string() {
  local text="$1"
  text="${text//\\/\\\\}"
  text="${text//\"/\\\"}"
  text="${text//$'\n'/\\n}"
  text="${text//$'\r'/\\r}"
  text="${text//$'\t'/\\t}"
  printf '"%s"' "$(LC_ALL=C tr -d '\001-\010\013\014\016-\037' <<< "$text")"
}

agy=false
if [ "$mode" = branch ]; then
  fail() {
    echo "stop-checks --branch: $1" >&2
    exit 1
  }
  root="$(git rev-parse --show-toplevel 2> /dev/null)" || fail "$PWD is not in a git checkout"
  cd "$root" || fail "cannot enter $root"
  git rev-parse --verify --quiet "$base^{commit}" > /dev/null || fail "the base ref '$base' does not exist in $root"
  merge_base="$(git merge-base HEAD "$base")" || fail "HEAD and '$base' have no merge base in $root"
  tracked="$(git -c core.quotePath=false diff --name-only --no-renames "$merge_base" --)" ||
    fail "git could not list the changes since $merge_base in $root"
  untracked="$(git -c core.quotePath=false ls-files --others --exclude-standard)" ||
    fail "git could not list the new files in $root"
  changed="$(printf '%s\n%s\n' "$tracked" "$untracked" | grep -v '^$' | sort -u)"
elif [ "$mode" = stop ]; then
  # Claude Code's input is not needed: a repeat without edits is recognized by the fingerprint. agy's tells it apart.
  input="$(cat)"
  if [ "$(field hookEventName)" = Stop ] && [ -z "$(field stop_hook_active)$(field session_id)" ] &&
    [ -n "$(field terminationReason)$(field conversationId)$(field continuationActive)" ]; then
    agy=true
    agy_result='{}'
    exec 3>&1 1>&2
    trap 'printf "%s\n" "$agy_result" >&3; exit 0' EXIT
    [ "$(field continuationActive)" != true ] || exit 0
    termination="$(field terminationReason)"
    [ -z "$termination" ] || [ "$termination" = NO_TOOL_CALL ] || exit 0
  fi
  root="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
  cd "$root" || exit 0

  # --no-renames: a staged rename is listed under both names (a delete and an add), as in --branch, so that a file
  # moved out of what a check reads still selects it; a copy (status.renames=copies) as the file it adds, its source
  # unchanged.
  changed="$(git -c core.quotePath=false status --porcelain --no-renames --untracked-files=all | cut -c4-)"
fi
[ "$mode" = rules ] || [ -n "$changed" ] || exit 0

has() { grep -qE "$1" <<< "$changed"; }

# What each check reads. A change of the toolchain (the pinned Xcode and the script that finds it) touches every
# check; a change of the tools themselves (their package, sources, tests, schemas and scripts) every check of
# tools/check.sh, since each runs them.
toolchain='^(\.xcode-version|tools/apple/xcode-env\.sh)$'
tools_package='^tools/(Package\.swift|Package\.resolved|Sources/|Tests/|Schemas/|westron$|check\.sh$)'
package_manifest='^Package\.(swift|resolved)$'
westron_ui='^platforms/apple/Sources/WestronUI/'
westron_contract='^platforms/apple/Sources/WestronContract/'

# The Apple package and its catalog (tools/apple/check.sh). The package's unit tests also read the contracts
# (`contractFile` in platforms/apple/Tests), and the catalog's tests the patterns, whose Apple example the catalog runs
# (PatternExampleTests); the catalog app and its UI tests import WestronCatalog alone, and a
# change of WestronUI that breaks WestronCatalog fails `package` first. The catalog also compiles the snapshot tests
# (platforms/apple/Tests/WestronSnapshotTests, its hosted bundle CatalogSnapshotTests). These four checks and docs
# (below) are targets of tools/apple/check.sh, so a change of that script runs all five; simulator.sh serves only its
# targets the hook does not run (package-ios, a11y), and so does a11y-retry.sh, which every target loads but only those
# and behavior use; check-cache.sh, the record of passes every target goes through, is held by its own test, which runs
# it as a target does, and a change of it is in the files' key, so the five would find no record and run in full
# anyway (CI runs them for it: tools/apple/ci-scope.sh). Any
# other script in tools/apple/ (snapshot-matrix.sh, catalog-screenshot.sh, audit-scope.sh) runs none of them, only the
# syntax check below; the lock and its test (lock.sh, lock-test.sh) also run the step locks of tools/check.sh,
# audit-scope.sh, targeted-legs.sh and their tests the step audit-scope, the audit's retry machinery and its test
# (a11y-retry.sh, a11y-retry-test.sh) the step a11y-retry, the record of passes every target goes through and its test
# (check-cache.sh, check-cache-test.sh) the step check-cache, and the snapshot matrix's page builder and its test
# (snapshot-pages.swift, snapshot-pages-test.sh) the step pages. `package` also runs the
# raw-values lint through the package's command plugin, which reads westron-lint.json, and type-checks the keyboard
# input source tool of behavior macos (input-source.swift), which it formats too; that tool is also type-checked
# alone below, a second or two, as the page builder is.
#
# The snapshot matrix itself is not rendered here. It is cheap on macOS (about 15 s) and repeatable, but a local render
# has nothing to be checked against: the references are the CI runner's (platforms/apple/Snapshots/), and `check`
# says the environment differs. The CI job `snapshots` checks it; an agent compares renders before and after a change
# (/visual-check). What the hook checks of it: the page builder compiles, and a reference environment file is JSON.
apple_script='^tools/apple/check\.sh$'
swift_sources='^(Package\.swift|platforms/apple/.*\.swift|tools/(Package\.swift|Sources/.*\.swift|Tests/.*\.swift|apple/input-source\.swift))$'
format_inputs="$swift_sources|^\.swift-format$|$apple_script|$toolchain"
package_inputs="$package_manifest|^platforms/apple/(Sources|Tests|Plugins)/|^westron-lint\.json$|^tools/apple/input-source\.swift$|^spec/components/[^/]+/[^/]+\.spec\.yaml$|^spec/patterns/|$apple_script|$toolchain"
platforms_inputs="$package_manifest|^platforms/apple/Sources/|$apple_script|$toolchain"
# What the test target WestronUITests reads, 190 of the package's 247 macOS tests and 114 s of its 129 in one process
# (2026-12-05): what its target graph in Package.swift builds (WestronUI, which depends on WestronTokens and
# WestronContract, and its own folder), the files its tests read at run time (the contracts, `contractFile`; the icon
# registry, by its generated code), the manifest, check.sh and the toolchain. A change of package inputs that touches
# none of it, the catalog, the snapshot or catalog tests, the lint, the patterns alone, runs `package` without that
# target (WESTRON_PACKAGE_SKIP, decisions/0008, note of 2026-12-05); the rest of its tests, about 15 s, run, and CI
# runs them all. Within the target no suite is skipped: WestronUI is one module, so no folder of it can be shown not to
# reach another's tests. tools/apple/ci-scope-test.sh holds the run-time reads of its tests to this rule.
westron_ui_tests_inputs="$package_manifest|^platforms/apple/(Sources/(WestronUI|WestronTokens|WestronContract)|Tests/WestronUITests)/|^spec/(components|icons)/|$apple_script|$toolchain"
snapshot_tests='^platforms/apple/Tests/WestronSnapshotTests/'
catalog_inputs="$package_manifest|^platforms/apple/Catalog/|^platforms/apple/Sources/WestronCatalog/|$snapshot_tests|$apple_script|$toolchain"
# The DocC documentation of the three public modules (tools/apple/check.sh docs, decisions/0021, point 2.5): their
# sources, whose doc comments it builds, and their documentation catalogs,
# platforms/apple/Sources/<Module>/<Module>.docc/, which it reads too; the manifest, check.sh and the toolchain. Nothing
# that the package's build or tests do reads a catalog (one in a target's folder builds with no warning and is no
# resource; decisions/0021, measured), so the rules package and platforms, and WestronUITests' choice of package,
# leave the catalogs out (docc_catalogs). format does read one's Swift files (a tutorial's code: swift format lint
# --recursive platforms/apple), so it keeps them. A change of a catalog alone runs, of the Apple checks, docs alone,
# with format for a Swift file, here and on CI (tools/apple/ci-scope.sh reads both lines of --rules); here the quick
# steps of tools/check.sh whose rules take the module's folder (tools, raw-values, api-parity, audit-scope) run too.
docs_modules='^platforms/apple/Sources/(WestronUI|WestronContract|WestronTokens)/'
docs_inputs="$package_manifest|$docs_modules|$apple_script|$toolchain"
docc_catalogs="$docs_modules[^/]+\\.docc/"

# The steps of tools/check.sh, each with what its command reads by default (tools/Sources, but for locks). The data:
# the token files, the resolver and the palette; the contracts, their schema and the icon registry; not the Markdown
# beside them, but for the two documents the agent context reads, spec/conventions.md and the design language, the
# patterns (spec/patterns/, decisions/0018), which it checks and copies, and its output, the plugin's
# plugins/westron/skills/westron/context/ and llms.txt, and the web's generated files, platforms/web/generated/, and
# the Design System artifact, platforms/web/design-system/, its hand-written sources and its tree, and what the web's
# library, catalog and the prototype skill are generated from and into (web_generate below) (generate). The rest
# of platforms/web/ is the web's tests' (web_inputs below, and CI's job `web`), but for its toolchain's pins,
# package.json and package-lock.json, which the step web-image holds to the Playwright image the workflows pin (ci.yml
# and snapshot-references.yml, which it reads too). The tools' own tests read the repository too
# (`repositoryRoot` in tools/Tests: the tokens, the contracts and their schema, the icon registry, the two documents,
# the patterns, the skill's hand-written SKILL.md, the sources of WestronUI and WestronContract and the generated
# Swift, .xcode-version; the web's hand-written CSS, its generated files and the artifact's tree; the prototypes'
# handoff format, their examples and briefs, and the prototype skill's SKILL.md and generated library), so they run for
# those as well. The step patterns reads the patterns and, to hold them, the
# contracts, the tokens and the icon registry. The lint api-parity reads WestronUI and WestronContract, the
# module of the contracts' enums (decisions/0017). The step locks reads only the lock and its test, plain bash; the
# step audit-scope reads the two scripts, their tests and the sources they map (the catalog, the components of WestronUI
# and WestronContract, the contracts, the patterns, the UI tests' classes and the nightly workflow's matrices), plain
# bash too, and tools/apple/check.sh, whose `behavior ios --list` targeted-legs-test.sh compares its own class reader
# with (on macOS only), so that a change of check.sh that drops a behaviour class fails here (#257); the step ci-scope
# reads the scope of CI's Mac jobs, the base a push is compared with and their test (tools/apple/ci-scope.sh,
# ci-scope-base.sh, ci-scope-test.sh), this hook, whose rules (--rules) the scope reads, and .github/workflows/ci.yml,
# whose jobs use its outputs, plain bash too, and check.sh, whose skip of a test target (package_skip) its test runs; the
# step a11y-retry reads only the audit's retry
# machinery and its test, plain bash with xcrun stubbed; the step check-cache reads only the record of passes and its
# test, plain bash and git; the step pages reads the snapshot matrix's page builder and
# its test, which compiles it (macOS only; skipped on Linux); the step site (decisions/0021, point 3) reads what the
# agent context is generated from, the web library and its catalog, which it copies, and its own template and
# layout, platforms/web/site/; not the READMEs whose sections it copies, so that a document alone selects no check, as
# for the DocC catalogs' copy of platforms/apple/README.md (CI's job tools runs every step). A change of the tools
# or of the toolchain selects them all the same, as it selects every step, and the hook then runs plain
# tools/check.sh.
tokens='^tokens/.*\.json$'
spec='^spec/(components/[^/]+/[^/]+\.spec\.yaml$|schema/|icons/)'
generated='^(platforms/apple/Sources/(WestronTokens/Generated/|WestronContract/Generated/|WestronUI/Generated/|WestronUI/Tokens\.xcassets/|WestronCatalog/Generated/)|platforms/web/(generated|design-system)/)'
# The agent context (decisions/0016): the generator also reads the platform conventions, the design language and the
# patterns, and writes the bundle into the skill of westron's Claude Code plugin and llms.txt at the root; the tools'
# tests read the skill's SKILL.md.
agent_context_inputs='^(spec/conventions\.md|design-language/|spec/patterns/)'
agent_context_outputs='^(plugins/westron/skills/westron/context/|llms\.txt$)'
skill='^plugins/westron/skills/westron/SKILL\.md$'
# The block for a product's AGENTS.md (decisions/0019), which the generator checks against SKILL.md, the plugin's
# manifest and the marketplace's; the tools' tests also hold the names the plugin's hook and /westron:adopt write.
plugin_block='^(plugins/westron/(skills/westron/product-agents\.md|\.claude-plugin/plugin\.json)|\.claude-plugin/marketplace\.json)$'
plugin_sources="$plugin_block|^plugins/westron/(skills/adopt/SKILL\.md|hooks/)"
# The plugin as agy loads it (#316): its manifest and hooks at the plugin's root, its installer, and the test of the
# plugin's lint hook, which the tools' tests read or run.
agy_plugin='^(plugins/westron/(plugin\.json|hooks\.json|install-agy\.sh)|tools/westron-lint-hook-test\.sh)$'
# The raw-values lint (decisions/0019): its core, which tools/ compiles from the root package (whose manifest tools/
# depends on by path) and whose names the generator's check of the block reads; its executable and command plugin,
# whose sources the tools' tests read; and westron-lint.json, what the step raw-values reads, `package` too (through
# the plugin), and the tools' tests (LintConfigurationTests, westronsOwn, loads it). What it lists: WestronUI and the
# web's hand-written CSS, platforms/web/src/.
lint_core='^platforms/apple/Sources/WestronLint/'
lint_entry_code='^platforms/apple/(Sources/westron-lint|Plugins)/'
lint_entry="$lint_entry_code|^westron-lint\.json$"
web_src='^platforms/web/src/'
# westron's site (decisions/0021, point 3): its page template and its layout CSS, which the raw-values lint holds too.
web_site='^platforms/web/site/'
site_inputs="$web_site|^platforms/web/(src|dist|catalog|generated)/"
# The web and the prototypes (decisions/0020): the generator reads the web's hand-written sources and the web glyphs
# (under spec/icons/) and writes the library (dist/), the catalog and the tests' generated matrix; it reads the
# prototypes' handoff format and examples and writes the prototype skill's copy of dist/ and its reference/. The web's
# tests load dist/ and never regenerate it, so an edit of src/ is held to it here. The tools' tests read the web's CSS
# and generated files, dist/ (DesignSystemTests run the artifact's generator, which reads dist/fonts/), the prototypes
# (PrototypeTests: the examples, their briefs) and the prototype skill's SKILL.md.
web_generate='^(platforms/web/(src|dist|catalog|tests/generated)/|spec/prototypes/|plugins/westron/skills/prototype/)'
web_tools_reads='^(platforms/web/(src|dist|generated|design-system)/|spec/prototypes/|plugins/westron/skills/prototype/)'
tools_steps=(
  "tools|$tokens|$spec|$westron_ui|$westron_contract|^platforms/apple/Sources/WestronTokens/|$agent_context_inputs|$skill|$plugin_sources|$agy_plugin|$lint_core|$lint_entry|$web_tools_reads|$web_site|^Package\.swift$"
  "raw-values|$westron_ui|$web_src|$web_site|$lint_core|$lint_entry"
  "generate|$tokens|$spec|$generated|$web_generate|$agent_context_inputs|$agent_context_outputs|$skill|$plugin_block|$lint_core"
  "tokens|$tokens"
  "contrast|$tokens"
  "icons|^spec/icons/"
  "spec|$spec|$tokens"
  "patterns|^spec/patterns/|$spec|$tokens"
  "api-parity|$westron_ui|$westron_contract|$spec"
  "site|$tokens|$spec|$agent_context_inputs|$skill|$westron_ui|$westron_contract|^platforms/apple/Sources/WestronTokens/|$site_inputs"
  "locks|^tools/apple/lock(-test)?\.sh$"
  "audit-scope|^tools/apple/(audit-scope|targeted-legs)(-test)?\.sh$|$apple_script|^platforms/apple/Catalog/CatalogUITests/|^\.github/workflows/accessibility-audit\.yml$|^platforms/apple/Sources/(WestronCatalog|WestronUI|WestronContract)/|^spec/(components|patterns)/"
  "ci-scope|^tools/apple/ci-scope(-base|-test)?\.sh$|^\.claude/hooks/(stop-checks|post-edit)\.sh$|^\.github/workflows/ci\.yml$|$apple_script"
  "a11y-retry|^tools/apple/a11y-retry(-test)?\.sh$"
  "check-cache|^tools/apple/check-cache(-test)?\.sh$"
  "pages|^tools/apple/snapshot-pages(-test\.sh|\.swift)$"
  "web-image|^platforms/web/package(-lock)?\.json$|^\.github/workflows/(ci|snapshot-references)\.yml$"
)

# The web's tests (platforms/web/check.sh test): the library's sources and its generated files, which they load
# through the catalog, the catalog, the tests and their generated matrix, the script, the toolchain's pins and
# Playwright's settings, the Design System artifact's tree, design-system/project/, whose previews they frame, and the
# web glyphs, which reach them only through generated/ and dist/ but are the web's alone. Not the README, nor the
# references (Snapshots/), which `test` does not read: CI's job `web` checks them.
web_inputs='^platforms/web/(src/|dist/|generated/|design-system/project/|catalog/|tests/|check\.sh$|package(-lock)?\.json$|playwright\.config\.mjs$|\.nvmrc$)|^spec/icons/web/'

if [ "$mode" = rules ]; then
  printf '%s\t%s\n' format "$format_inputs" package "$package_inputs" platforms "$platforms_inputs" \
    catalog "$catalog_inputs" docs "$docs_inputs" docc-catalogs "$docc_catalogs" \
    "package-target WestronUITests" "$westron_ui_tests_inputs" web "$web_inputs"
  for entry in "${tools_steps[@]}"; do
    printf 'tools-step %s\t%s\n' "${entry%%|*}" "${entry#*|}|$tools_package|$toolchain"
  done
  exit 0
fi

checks=()
# Every changed shell script of the tools, the hooks and the plugins is parsed (`bash -n`, a fraction of a second): most of them
# no other check runs.
while IFS= read -r script; do
  [ -f "$script" ] && checks+=("bash -n $(printf '%q' "$script")")
done < <(grep -E '^(tools/.*\.sh|tools/westron|\.claude/hooks/.*\.sh|plugins/.*\.sh|platforms/web/check\.sh)$' <<< "$changed")
# The snapshot matrix's page builder and comparison, compiled by snapshot-matrix.sh only when it runs: type-checked
# here. A reference set's environment file, which `check` and `record` read with jq: parsed.
if has '^tools/apple/snapshot-pages\.swift$|'"$toolchain"; then
  checks+=("source tools/apple/xcode-env.sh && xcrun --sdk macosx swiftc -typecheck tools/apple/snapshot-pages.swift")
fi
# The same for the keyboard input source tool, compiled by check.sh only in a macOS behaviour run.
if has '^tools/apple/input-source\.swift$|'"$toolchain"; then
  checks+=("source tools/apple/xcode-env.sh && xcrun --sdk macosx swiftc -typecheck tools/apple/input-source.swift")
fi
while IFS= read -r file; do
  [ -f "$file" ] && checks+=("jq -e . $(printf '%q' "$file") > /dev/null")
done < <(grep -E '^platforms/apple/Snapshots/[^/]+/environment\.json$|^\.agents/[^/]+\.json$' <<< "$changed")
has "$format_inputs" && checks+=("tools/apple/check.sh format")
# The changes but the DocC catalogs, which only docs reads (above). Into a variable, not piped into `grep -q`, whose
# early exit would fail the pipe under pipefail.
code_changed="$(grep -vE "$docc_catalogs" <<< "$changed" || true)"
has_code() { [ -n "$code_changed" ] && grep -qE "$1" <<< "$code_changed"; }
if has_code "$package_inputs"; then
  if has_code "$westron_ui_tests_inputs"; then
    checks+=("tools/apple/check.sh package")
  else
    checks+=("WESTRON_PACKAGE_SKIP=WestronUITests tools/apple/check.sh package")
  fi
fi
has_code "$platforms_inputs" && checks+=("tools/apple/check.sh platforms")
has "$catalog_inputs" && checks+=("tools/apple/check.sh catalog")
has "$docs_inputs" && checks+=("tools/apple/check.sh docs")
# What the web's tests need that a person installs once (platforms/web/README.md, "Checks"): prints why they cannot
# run here, or nothing. Whether the browsers are there, Playwright itself answers: its registry gives the executable of
# each browser the tests start for this machine (its pinned revision, or the one browsers.json overrides it with for
# this system, in its cache or PLAYWRIGHT_BROWSERS_PATH), and the query prints, a line each, those whose executable is
# missing. Offline, with no download; at most 10 s (perl's alarm: macOS has no `timeout`), else it counts as not ready.
web_browsers_query='
  const { registry } = require("playwright-core/lib/coreBundle").registry;
  const { existsSync } = require("node:fs");
  for (const name of ["chromium", "chromium-headless-shell", "firefox", "webkit"]) {
    const executable = registry.findExecutable(name);
    const path = executable && executable.executablePath();
    if (!path || !existsSync(path)) console.log(executable ? executable.directory : name);
  }'
web_not_ready() {
  local modules=platforms/web/node_modules missing status=0
  if [ ! -x "$modules/.bin/playwright" ]; then
    echo "no packages in $modules (\`npm ci\` in platforms/web)"
    return
  fi
  if ! command -v node > /dev/null 2>&1; then
    echo "no node on the PATH (Node from platforms/web/.nvmrc)"
    return
  fi
  missing="$(cd platforms/web && perl -e 'alarm shift; exec @ARGV' 10 node -e "$web_browsers_query" 2>&1)" || status=$?
  if [ "$status" -ne 0 ]; then
    echo "Playwright could not say whether its browsers are installed (node exited $status: $(head -n 1 <<< "$missing"))"
  elif [ -n "$missing" ]; then
    echo "Playwright's browsers are not installed: $(tr '\n' ' ' <<< "$missing")(\`npx playwright install chromium webkit firefox\` in platforms/web)"
  fi
}
if has "$web_inputs"; then
  web_reason="$(web_not_ready)"
  if [ -z "$web_reason" ]; then
    checks+=("platforms/web/check.sh test")
  else
    echo "stop-checks: not run: platforms/web/check.sh test: $web_reason" >&2
  fi
fi
steps=()
for entry in "${tools_steps[@]}"; do
  if has "${entry#*|}|$tools_package|$toolchain"; then steps+=("${entry%%|*}"); fi
done
if [ ${#steps[@]} -eq ${#tools_steps[@]} ]; then
  checks+=("tools/check.sh")
elif [ ${#steps[@]} -gt 0 ]; then
  checks+=("tools/check.sh ${steps[*]}")
fi
[ ${#checks[@]} -gt 0 ] || exit 0

if [ -n "${WESTRON_STOP_CHECKS_DRY_RUN:-}" ]; then
  printf '%s\n' "${checks[@]}"
  exit 0
fi

if [ "$mode" = branch ]; then
  (source tools/apple/xcode-env.sh) 2> /dev/null ||
    fail "Xcode $(cat .xcode-version) not found, so the checks cannot run: ${checks[*]}"

  mkdir -p .build/agent
  fingerprint="$( {
    echo "branch"
    printf '%s\n' "${checks[@]}"
    git rev-parse HEAD
    echo "$merge_base"
    git diff HEAD --no-ext-diff --binary
    git ls-files --others --exclude-standard -z | xargs -0 shasum 2> /dev/null
  } | shasum | cut -d' ' -f1)"
  passed=".build/agent/branch-checks.passed"
  if [ -f "$passed" ] && [ "$(cat "$passed")" = "$fingerprint" ]; then
    echo "stop-checks --branch: passed before with these changes: ${checks[*]}"
    exit 0
  fi

  for check in "${checks[@]}"; do
    log=".build/agent/branch-check.log"
    echo "stop-checks --branch: $check"
    if ! bash -c "$check" > "$log" 2>&1; then
      {
        echo "Check failed: $check"
        grep -v "\[MT\]" "$log" | tail -40
        echo "Changes since $base ($(git rev-parse --short "$merge_base")) in $root. Fix it and run again."
      } >&2
      exit 1
    fi
  done

  echo "$fingerprint" > "$passed"
  exit 0
fi

if ! (source tools/apple/xcode-env.sh) 2> /dev/null; then
  echo "stop-checks: Xcode $(cat .xcode-version) not found, so the Swift checks are skipped" >&2
  exit 0
fi

mkdir -p .build/agent
fingerprint="$( {
  printf '%s\n' "${checks[@]}"
  git diff HEAD --no-ext-diff
  git ls-files --others --exclude-standard -z | xargs -0 shasum 2> /dev/null
} | shasum | cut -d' ' -f1)"
passed=".build/agent/stop-checks.passed"
failed=".build/agent/stop-checks.failed"
[ -f "$passed" ] && [ "$(cat "$passed")" = "$fingerprint" ] && exit 0
[ -f "$failed" ] && [ "$(cat "$failed")" = "$fingerprint" ] && exit 0

for check in "${checks[@]}"; do
  log=".build/agent/last-check.log"
  if ! bash -c "$check" > "$log" 2>&1; then
    echo "$fingerprint" > "$failed"
    message="$(
      echo "Check failed: $check"
      grep -v "\[MT\]" "$log" | tail -40
      echo "Fix it and finish again. If it cannot be fixed, explain the reason to the human."
    )"
    if [ "$agy" = true ]; then
      agy_result="{\"decision\": \"continue\", \"reason\": $(json_string "$message")}"
      exit 0
    fi
    echo "$message" >&2
    exit 2
  fi
done

rm -f "$failed"
echo "$fingerprint" > "$passed"
exit 0
