#!/usr/bin/env bash
# Which Mac work, and whether the Linux job `web`, a change needs in CI (.github/workflows/ci.yml, the job
# `mac-scope`): reads changed paths on stdin, one
# per line, and prints `<name>=true|false` lines for $GITHUB_OUTPUT. Plain bash and grep, so it runs on the Linux runner
# and in tools/check.sh (step ci-scope, tools/apple/ci-scope-test.sh).
#
#   tools/apple/ci-scope.sh < changed-paths.txt
#   tools/apple/ci-scope.sh --everything < /dev/null   every name true: there is no base to compare with
#                                                       (tools/apple/ci-scope-base.sh found none)
#
# The names, each true when the changes touch what it reads:
#   format       the step Format of the job `apple` (tools/apple/check.sh format)
#   package      Build and tests (macOS) (check.sh package)
#   package_ios  Package tests on the iOS simulator (check.sh package-ios): what package reads but the lint's settings,
#                westron-lint.json, which only package's `swift package westron-lint` reads, and the simulator and
#                the lock it takes (tools/apple/simulator.sh, lock.sh)
#   tools_macos  Tools tests on macOS (swift test --package-path tools)
#   platforms    Compile for iOS and watchOS (check.sh platforms)
#   catalog      Catalog and UI tests (check.sh catalog)
#   docs         Documentation (DocC) (check.sh docs): the sources of WestronUI, WestronContract and WestronTokens,
#                their documentation catalogs, the manifest, check.sh and the toolchain (decisions/0021, point 5.2)
#   apple        any of the seven above: the job `apple` runs at all
#   snapshots    the job `snapshots`, both its legs (macOS and iOS)
#   web          the job `web`, on Linux: the web's tests and its snapshot matrix against platforms/web/Snapshots/
#                (not a Mac job, but decided here, so that one script maps a change to every job it needs)
#
# The web's own paths, platforms/web/ and the web glyphs spec/icons/web/, and the prototypes', spec/prototypes/ and the
# prototype skill plugins/westron/skills/prototype/, and the plugin's files for agy (its plugin.json, hooks.json and
# install-agy.sh at the plugin's root) with the test of its lint hook, tools/westron-lint-hook-test.sh (#316), select no
# Mac work, whatever the hook's rules place them under
# (they are in its rule of the tools' tests, which the Linux job `tools` runs on every change, and the hook's
# generate): they are taken out of the changes before the Mac names are chosen. The job `web` reads what the hook's rule `web`
# names (the web's tests, `--rules`) and what CI alone checks: the references, platforms/web/Snapshots/, and Git LFS's
# settings, which fetch them; and, since the web's generated files come from them, the contracts, their schema, the
# icon registry, the tokens and the generators (tools/Sources, tools/westron, the tools' manifest). Any other file of
# the web's own paths, which no list names yet (an .npmrc, a build script), starts it too, as the web's README says:
# so it fails open there, as the Mac names do for a path no rule places. Markdown never.
#
# The DocC catalogs of the three public modules, platforms/apple/Sources/<Module>/<Module>.docc/ (the hook's line
# `docc-catalogs`), are read by docs, and of the other Mac checks by format alone, which lints a Swift file in one (a
# tutorial's code; swift format lint --recursive platforms/apple, as the hook selects it): they are taken out of the
# changes before the other Mac names are chosen, as the web's paths are, and docs and format are chosen with them in, so
# a catalog alone starts the job `apple` with its documentation step and nothing else (and format for a Swift file),
# about 3–5 minutes of one runner where it would otherwise start the whole job.
#
# One source of the rules: format, package, platforms, catalog, docs and the tools' tests (the step `tools` of
# tools/check.sh) select as the agent's Stop hook does, from the regexes it prints (.claude/hooks/stop-checks.sh
# --rules), but for two scripts tools/apple/check.sh sources, a11y-retry.sh and check-cache.sh (since #250 and #254):
# a change to either selects here what a change to check.sh selects (sourced_by_check below), since every Mac job that
# runs check.sh loads them, while the hook runs for them only `bash -n` and their own test steps (a11y-retry,
# check-cache). Only what the hook never runs is ruled here: the simulator's scripts of package-ios, and the snapshot
# matrix's render and check, which reads everything its two renders build or read (tools/apple/snapshot-matrix.sh:
# `swift build --build-tests` and `swift test --filter WestronSnapshotTests` on macOS, the catalog app's
# build-for-testing and CatalogSnapshotTests on iOS), the references and how Git LFS fetches them, and the comparison's
# own test, which the job runs first. Markdown never changes a render. The other test targets and the raw-values lint
# (its core WestronLint, its executable westron-lint and its plugin), which the macOS render compiles but which draw
# nothing (no target the render's tests import depends on them, Package.swift), are left to `package`; the lint's
# sources still take package-ios and platforms, which build every target of the package for iOS and watchOS.
#
# Fails open. Everything is true when a change touches the rules themselves (this script, the choice of the base a
# push is compared with, ci-scope-base.sh, the hook, ci.yml), when there is no base (--everything), or a path
# that no rule places: every path must be read by a Mac check above or be named below as read by none (documents, the
# Linux-only data and scripts, the other workflows); a new kind of path runs everything until a rule names it. Each
# reason goes to stderr. If the script fails (the hook's rules are missing), CI runs every Mac job (ci.yml).
set -euo pipefail

case "$#:${1:-}" in
  0:) everything=false ;;
  1:--everything)
    echo "ci-scope: no base to compare with, everything runs" >&2
    everything=true
    ;;
  *)
    echo "usage: ci-scope.sh [--everything] < changed-paths" >&2
    exit 64
    ;;
esac

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# The scripts tools/apple/check.sh sources and the hook's rules do not place under its targets count as check.sh
# itself, since every Mac job that runs check.sh loads them: the audit's retry machinery (a11y-retry.sh) and the record
# of passes (check-cache.sh), which CI never uses but which every check goes through. check.sh sources the lock too
# (lock.sh), yet it is left out of this on purpose and maps to package_ios and snapshots alone (simulator_scripts
# below; ci-scope-test.sh holds it): of the checks the job `apple` runs, only package-ios takes the lock, and the
# snapshot matrix's iOS render takes it too; format, package, platforms and catalog only load its functions, which its
# own test exercises (tools/check.sh locks, lock-test.sh) and the hook parses (`bash -n`), so a broken lock.sh fails
# there before any Mac job.
sourced_by_check='^tools/apple/(a11y-retry|check-cache)\.sh$'
changed="$(grep -v '^$' | sed -E "s#$sourced_by_check#tools/apple/check.sh#" | sort -u || true)"

rules="$("$root/.claude/hooks/stop-checks.sh" --rules)"
rule() {
  local found
  found="$(awk -F '\t' -v name="$1" '$1 == name { print $2 }' <<< "$rules")"
  if [ -z "$found" ]; then
    echo "ci-scope: the hook prints no rule \"$1\" (.claude/hooks/stop-checks.sh --rules)" >&2
    exit 1
  fi
  printf '%s' "$found"
}
format_rule="$(rule format)"
package_rule="$(rule package)"
platforms_rule="$(rule platforms)"
catalog_rule="$(rule catalog)"
docs_rule="$(rule docs)"
docc_catalogs="$(rule docc-catalogs)"
tools_rule="$(rule 'tools-step tools')"
web_rule="$(rule web)"

# CI's own rules.
rules_themselves='^(\.github/workflows/ci\.yml|tools/apple/ci-scope(-base)?\.sh|\.claude/hooks/stop-checks\.sh)$'
simulator_scripts='^tools/apple/(simulator|lock)\.sh$'
snapshot_code='^platforms/apple/(Sources|Snapshots|Catalog|Tests/WestronSnapshotTests)/|^Package\.(swift|resolved)$'
snapshot_scripts='^tools/apple/(snapshot-matrix\.sh|snapshot-pages(\.swift|-test\.sh)|(lock|simulator|xcode-env)\.sh)$'
snapshot_rule="$snapshot_code|$snapshot_scripts|^(\.xcode-version|\.lfsconfig|\.gitattributes)$"
# Read by no Mac check but through the hook's rules above (which place what they read under spec/, tokens/, plugins/
# and design-language/ first): Markdown, the decisions, reports and notes, the agent's and the plugin's files, the
# Linux-only checks' data, the scripts no Mac job runs (the audit's scope, a targeted nightly run's legs, the lock's
# test, the audit's retry test and the record of passes' test, run on Linux, and the agent's screenshots), the
# generated agent context, the web (platforms/web/: the Linux jobs `tools` and `web` check it), the other workflows.
other_workflows='^\.github/workflows/(accessibility-audit|snapshot-references|docs)\.yml$'
scripts_no_mac_job_runs='^tools/apple/(audit-scope|audit-scope-test|targeted-legs|targeted-legs-test|lock-test'
scripts_no_mac_job_runs+='|a11y-retry-test|check-cache-test|catalog-screenshot|ci-scope-test)\.sh$'
# The plugin as agy loads it and the test of its lint hook (#316): plain JSON and bash, which the hook's rule of the
# tools' tests places (they read or run them) but which no Mac job reads beyond what the Linux job `tools` checks on
# every change, taken out of the changes before the Mac names are chosen, as the prototypes are.
agy_plugin_only='^(plugins/westron/(plugin\.json|hooks\.json|install-agy\.sh)|tools/westron-lint-hook-test\.sh)$'
# The agents' own settings: Claude Code's (.claude/, .claude-plugin/) and the Antigravity CLI's (.agents/, .agy/).
mac_reads_none="\\.md\$|^(decisions|reports|research_notes|design-language|spec|tokens|plugins|platforms/web)/"
mac_reads_none+="|^\\.claude(-plugin)?/|^\\.agents/|^\\.agy/|$agy_plugin_only"
mac_reads_none+="|^(LICENSE|llms\\.txt|\\.gitignore)\$|$other_workflows|$scripts_no_mac_job_runs"

web_only='^(platforms/web|spec/icons/web)/'
prototypes_only='^(spec/prototypes|plugins/westron/skills/prototype)/'
web_ci_rule="$web_rule|$web_only|^(\.lfsconfig|\.gitattributes)$"
web_ci_rule+="|^spec/(components/[^/]+/[^/]+\.spec\.yaml$|schema/|icons/)|^tokens/.*\.json$"
web_ci_rule+="|^tools/(Package\.(swift|resolved)$|Sources/|westron$)"

# The changes a Mac job could read: the web's, the prototypes' and agy's plugin's own paths taken out (above); and
# those docs and format read, the DocC catalogs taken out of the rest (above).
docs_changed="$(grep -vE "$web_only|$prototypes_only|$agy_plugin_only" <<< "$changed" || true)"
mac_changed="$(grep -vE "$docc_catalogs" <<< "$docs_changed" || true)"
has() { [ -n "$mac_changed" ] && grep -qE "$1" <<< "$mac_changed"; }

if has "$rules_themselves"; then
  grep -E "$rules_themselves" <<< "$changed" | sed 's/^/ci-scope: the rules change, everything runs: /' >&2
  everything=true
fi
placed="$format_rule|$package_rule|$platforms_rule|$catalog_rule|$docs_rule|$tools_rule|$simulator_scripts"
placed+="|$snapshot_rule"
unplaced="$(grep -vE "$placed|$mac_reads_none" <<< "$changed" || true)"
if [ -n "$unplaced" ]; then
  sed 's/^/ci-scope: no rule places it, everything runs: /' <<< "$unplaced" >&2
  everything=true
fi

flag() { # flag <rule> [<paths left out>]: from the changes but the DocC catalogs
  local paths="$mac_changed"
  [ -z "${2:-}" ] || paths="$(grep -vE "$2" <<< "$paths" || true)"
  if [ "$everything" = true ] || { [ -n "$paths" ] && grep -qE "$1" <<< "$paths"; }; then echo true; else echo false; fi
}
flag_with_catalogs() { # flag_with_catalogs <rule>: from the changes with the DocC catalogs in (docs and format)
  local paths="$docs_changed"
  if [ "$everything" = true ] || { [ -n "$paths" ] && grep -qE "$1" <<< "$paths"; }; then echo true; else echo false; fi
}
# What `package` alone reads of the package's inputs: the lint's settings (`swift package westron-lint`).
package_only='^westron-lint\.json$'
# The raw-values lint, which draws nothing (above).
lint_code='^platforms/apple/(Sources/(WestronLint|westron-lint)|Plugins)/'
format="$(flag_with_catalogs "$format_rule")"
package="$(flag "$package_rule")"
package_ios="$(flag "$package_rule|$simulator_scripts" "$package_only")"
tools_macos="$(flag "$tools_rule")"
platforms="$(flag "$platforms_rule")"
catalog="$(flag "$catalog_rule")"
docs="$(flag_with_catalogs "$docs_rule")"
snapshots=false
# Markdown under what the render reads draws nothing. Filtered into a variable, not piped into `grep -q`: that stops
# reading at its first match, the grep before it dies of SIGPIPE, and pipefail would fail the pipeline, so a long
# list (a re-recording of the references) would select nothing. GNU grep stops early with output to /dev/null too.
render_paths="$(grep -E "$snapshot_rule" <<< "$mac_changed" | grep -vE "$lint_code" || true)"
if [ "$everything" = true ] || { [ -n "$render_paths" ] && grep -qvE '\.md$' <<< "$render_paths"; }; then
  snapshots=true
fi
apple=false
case "$format$package$package_ios$tools_macos$platforms$catalog$docs" in *true*) apple=true ;; esac
# The same filter, the same reason: Markdown draws nothing on the web either.
web=false
web_paths="$(grep -E "$web_ci_rule" <<< "$changed" || true)"
if [ "$everything" = true ] || { [ -n "$web_paths" ] && grep -qvE '\.md$' <<< "$web_paths"; }; then
  web=true
fi

printf '%s\n' "apple=$apple" "format=$format" "package=$package" "package_ios=$package_ios" \
  "tools_macos=$tools_macos" "platforms=$platforms" "catalog=$catalog" "docs=$docs" "snapshots=$snapshots" "web=$web"
