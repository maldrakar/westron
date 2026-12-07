#!/usr/bin/env bash
# The legs of a targeted run of the nightly checks (.github/workflows/accessibility-audit.yml): a run started by hand
# on a branch, limited by the workflow's inputs to what the branch needs. The full run, every leg, is for the night on
# main and for a release (the owner's decision of 2026-12-04).
#
#   tools/apple/targeted-legs.sh <entries> <tests> <behavior> <classes>
#   tools/apple/targeted-legs.sh --jobs <entries> <tests> <behavior> <classes>
#
# The arguments are the workflow's four inputs, in that order, each possibly empty:
#   entries   catalog entry ids, separated by commas or spaces (`chip,list-row`), as WESTRON_ENTRY takes them
#             (tools/apple/check.sh a11y); `none` for no audit
#   tests     some of the five tests of CatalogAccessibilityAuditTests, separated by commas or spaces (default: all
#             five); only with entries
#   behavior  the platform of the behaviour UI tests: ios, macos, both or none
#   classes   behaviour test classes, separated by commas or spaces (tools/apple/check.sh behavior <platform>
#             <class>…); only with a platform
# All four empty is the full run: both matrices are printed empty, and the workflow takes its own (its fallbacks in
# `fromJSON(… || '[…]')`). Any one given makes the run targeted, and what it does not ask for does not run:
#   - the audit: with entries, the legs of the pull request's audit in ci.yml (`tools/apple/audit-scope.sh --legs`),
#     each with its own list of entries and no shard: a heavy entry alone in its leg, the light ones at most 3 a leg,
#     so that list-row,list-row-in-list,disclosure takes three and Button's ten entries five; each running the tests
#     given or all five, its job named after its own entries (`label`, "(<i>/<n>)" added when there are more legs than
#     one) and its artifacts `entries[-leg<i>of<n>]` (`slug`); with none, no leg;
#   - the behaviour tests: on the platform given (both: iOS and macOS); with classes, one leg a platform running them,
#     no shards; without, the platform's legs of the full run, read from the workflow's matrix (iOS in its shards);
#     with no platform, or none, no leg.
# Prints two lines for $GITHUB_OUTPUT, the matrices of the workflow's jobs `accessibility-audit` and `behavior` as JSON:
# `audit-legs=<JSON>` and `behavior-legs=<JSON>`, `[]` for a job that does not run; what the run holds goes to stderr.
# With --jobs, prints instead the jobs the run starts, one a line, "<runner> <name>" (linux, mac, or skipped), as
# GitHub names them, and then the number of Mac jobs: what the release skill's check and the 5 Mac jobs that run at
# once see.
#
# Invalid input fails it, exit 2, naming what is valid, so that a targeted run fails in its Linux job, before any Mac
# job starts: an entry id the registry does not hold (the names `tools/apple/audit-scope.sh --registry` reads and the
# ids the catalog's pages declare for them, the entries the audit test runs), a test not one of the five, a class that
# is not a behaviour test class (below), a platform not one of the four, tests with no entries, classes with no
# platform, `none` beside a name, and a targeted run with nothing to run. The behaviour test classes are read as
# tools/apple/check.sh reads them (behavior_test_counts), more simply, since that script needs Xcode and this one runs
# on Linux: every `class <Name>: XCTestCase` declared on one line in Catalog/CatalogUITests, but the audit's and the
# screenshots'. tools/apple/targeted-legs-test.sh holds the two readers to the same list on macOS, where check.sh runs.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"

workflow=.github/workflows/accessibility-audit.yml
catalog=platforms/apple/Sources/WestronCatalog
ui_tests=platforms/apple/Catalog/CatalogUITests
audit_tests="testDefaultSettings testAccessibilityDynamicType testIncreasedContrast testDarkAppearance \
testDarkIncreasedContrast"

fail() {
  echo "targeted-legs: $*" >&2
  exit 2
}

jobs=""
if [ "${1:-}" = --jobs ]; then
  jobs=1
  shift
fi
if [ $# -ne 4 ]; then
  echo "usage: tools/apple/targeted-legs.sh [--jobs] <entries> <tests> <behavior> <classes>" >&2
  exit 2
fi
entries_in="$1" tests_in="$2" behavior_in="$3" classes_in="$4"

# The words of <list>, separated by commas or white space, each once, in their order.
words() { tr -s ', \t\n' '\n\n\n\n' <<< "$1" | sed '/^$/d' | awk '!seen[$0]++'; }

# The registry's entry ids, in its order, one a line.
entry_ids() {
  local names declared
  names="$(tools/apple/audit-scope.sh --registry)"
  declared="$(find "$catalog" -name '*.swift' -print0 | LC_ALL=C sort -z | xargs -0 perl -0777 -ne \
    'while (/static\s+let\s+(\w+)\s*=\s*CatalogEntry\(\s*id:\s*"([^"]+)"/g) { print "$1 $2\n" }')"
  awk 'NR == FNR { id[$1] = $2; next } $1 in id { print id[$1] }' <(echo "$declared") <(echo "$names")
}

# The behaviour test classes, sorted, one a line (see above).
behavior_classes() {
  sed -nE 's/^[[:space:]]*(@[A-Za-z_][A-Za-z0-9_.]*(\([^)]*\))?[[:space:]]+)*([a-z]+[[:space:]]+)*class[[:space:]]+([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*:[[:space:]]*XCTestCase([^A-Za-z0-9_].*)?$/\4/p' \
    "$ui_tests"/*.swift | grep -vxE 'CatalogAccessibilityAuditTests|CatalogScreenshotTests' | LC_ALL=C sort
}

# The legs of the full run's matrix <output> (audit-legs or behavior-legs) in the workflow, its fallback literal: one
# JSON object a line, compacted.
full_legs() {
  local legs
  legs="$(sed -n "/outputs\\.$1 || '\\[\$/,/^ *\\]') }}\$/p" "$workflow" | grep -E '^ *\{' | tr -d ' ' | sed 's/,$//')"
  [ -n "$legs" ] || fail "no leg read from the full run's matrix ($1) in $workflow: its shape changed; teach this script"
  echo "$legs"
}

# The value of the field <key> in the JSON object <leg>, a string or a number; empty when it has none.
field() { sed -nE "s/.*\"$2\":(\"([^\"]*)\"|([0-9]+)).*/\\2\\3/p" <<< "$1"; }

# The jobs a run starts (see --jobs above), from its two matrices; "" is the full run's.
print_jobs() {
  local audit="$1" behavior="$2" full=1 leg shard name count=0
  if [ -n "$audit$behavior" ]; then full=""; fi
  echo "linux Accessibility audit — anything new"
  if [ -n "$full" ]; then echo "linux Full run"; else echo "skipped Full run"; fi
  [ -n "$audit" ] || audit="$(full_legs audit-legs)"
  [ -n "$behavior" ] || behavior="$(full_legs behavior-legs)"
  if [ "$audit" = "[]" ]; then
    echo "skipped Accessibility audit (one skipped check under the matrix's unexpanded name)"
  else
    while IFS= read -r leg; do
      shard="$(field "$leg" shard)"
      name="$(field "$leg" label)"
      echo "mac Accessibility audit — ${name:-$(field "$leg" test)}${shard:+ ($shard/$(field "$leg" shards))}"
      count=$((count + 1))
    done < <(sed -E 's/^\[//; s/\]$//; s/\},\{/}\n{/g' <<< "$audit")
  fi
  if [ "$behavior" = "[]" ]; then
    echo "skipped Behaviour UI tests (one skipped check under the matrix's unexpanded name)"
  else
    while IFS= read -r leg; do
      shard="$(field "$leg" shard)"
      name="$(field "$leg" classes)"
      echo "mac Behaviour UI tests ($(field "$leg" platform)${shard:+ $shard/$(field "$leg" shards)}${name:+: $name})"
      count=$((count + 1))
    done < <(sed -E 's/^\[//; s/\]$//; s/\},\{/}\n{/g' <<< "$behavior")
  fi
  echo "mac jobs: $count"
}

# The full run: the workflow's own matrices.
if [ -z "$entries_in$tests_in$behavior_in$classes_in" ]; then
  echo "targeted-legs: no input: the full run, every leg of the workflow's own matrices" >&2
  if [ -n "$jobs" ]; then
    print_jobs "" ""
  else
    echo "audit-legs="
    echo "behavior-legs="
  fi
  exit 0
fi

# The audit.
entries="$(words "$entries_in")"
tests="$(words "$tests_in")"
if grep -qx none <<< "$entries"; then
  [ "$entries" = none ] || fail "entries: \"none\" beside entry ids ($(paste -sd, - <<< "$entries")); give one or the other"
  entries=""
fi
if [ -n "$tests" ] && [ -z "$entries" ]; then
  fail "tests ($(paste -sd' ' - <<< "$tests")) with no entries: name the entries to audit (input entries)"
fi
if [ -n "$entries" ]; then
  valid="$(entry_ids)"
  [ -n "$valid" ] || fail "no entry id read from the registry; tools/apple/audit-scope.sh --registry and the pages differ"
  while IFS= read -r entry; do
    grep -qxF "$entry" <<< "$valid" ||
      fail "no catalog entry \"$entry\"; the entries: $(paste -sd' ' - <<< "$valid")"
  done <<< "$entries"
fi
while IFS= read -r test; do
  [ -n "$test" ] || continue
  [[ " $audit_tests " == *" $test "* ]] || fail "no audit test \"$test\"; the tests: $audit_tests"
done <<< "$tests"

audit_legs="[]"
if [ -n "$entries" ]; then
  entry_list="$(paste -sd, - <<< "$entries")"
  test_list="$(paste -sd' ' - <<< "$tests")"
  # Each leg's own entries, as audit-scope.sh --legs gives them, one list a line.
  leg_lists="$(tools/apple/audit-scope.sh --legs <<< "$entry_list" | grep -oE '"entries":"[^"]*"' | cut -d'"' -f4)"
  n="$(wc -l <<< "$leg_lists" | tr -d ' ')"
  audit_legs="" i=0
  while IFS= read -r leg; do
    i=$((i + 1))
    # The job's name: the leg's own entries, the tests named, and which leg of how many.
    label="${leg//,/, }"
    if [ -n "$test_list" ]; then label+=": ${test_list// /, }"; fi
    slug=entries
    if [ "$n" -gt 1 ]; then
      label+=" ($i/$n)"
      slug+="-leg${i}of$n"
    fi
    audit_legs+="${audit_legs:+,}{\"test\":\"$test_list\",\"entries\":\"$leg\",\"label\":\"$label\",\"slug\":\"$slug\"}"
  done <<< "$leg_lists"
  audit_legs="[$audit_legs]"
  summary="audit $entry_list, ${test_list:-every test}"
else
  summary="no audit"
fi

# The behaviour tests.
case "$behavior_in" in
  "" | none) platforms="" ;;
  ios | macos) platforms="$behavior_in" ;;
  both) platforms="ios macos" ;;
  *) fail "behavior \"$behavior_in\": ios, macos, both or none" ;;
esac
classes="$(words "$classes_in")"
if [ -n "$classes" ] && [ -z "$platforms" ]; then
  fail "classes ($(paste -sd' ' - <<< "$classes")) with no platform: set behavior to ios, macos or both"
fi
if [ -n "$classes" ]; then
  valid="$(behavior_classes)"
  while IFS= read -r class; do
    grep -qxF "$class" <<< "$valid" ||
      fail "no behaviour test class \"$class\"; the classes: $(paste -sd' ' - <<< "$valid")"
  done <<< "$classes"
fi

behavior_legs=""
class_list="$(paste -sd' ' - <<< "$classes")"
for platform in $platforms; do
  if [ -n "$class_list" ]; then
    behavior_legs+="${behavior_legs:+,}{\"platform\":\"$platform\",\"classes\":\"$class_list\"}"
  else
    legs="$(full_legs behavior-legs | { grep -F "\"platform\":\"$platform\"" || true; } | paste -sd, -)"
    [ -n "$legs" ] || fail "no $platform leg in the full run's behaviour matrix in $workflow"
    behavior_legs+="${behavior_legs:+,}$legs"
  fi
done
behavior_legs="[$behavior_legs]"
if [ -n "$platforms" ]; then
  summary+="; behaviour tests on $platforms, ${class_list:-every class}"
else
  summary+="; no behaviour tests"
fi

if [ "$audit_legs$behavior_legs" = "[][]" ]; then
  fail "a targeted run with nothing to run: name entries (input entries) or a platform (input behavior)"
fi
echo "targeted-legs: a targeted run: $summary" >&2

if [ -n "$jobs" ]; then
  print_jobs "$audit_legs" "$behavior_legs"
else
  echo "audit-legs=$audit_legs"
  echo "behavior-legs=$behavior_legs"
fi
