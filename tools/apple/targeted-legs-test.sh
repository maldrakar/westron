#!/usr/bin/env bash
# Tests tools/apple/targeted-legs.sh, which checks the inputs of a targeted run of the nightly checks
# (.github/workflows/accessibility-audit.yml) and builds its matrices, against the repository as it stands: plain bash,
# perl, sed and awk, so tools/check.sh runs it on macOS and on Linux (step audit-scope, beside the test of
# audit-scope.sh, whose --legs it uses). A few seconds.
#
#   tools/apple/targeted-legs-test.sh
#
# Cases:
#   - no input: both matrices empty, so the workflow takes its own, and the jobs of the full run: 10 audit legs and 3
#     behaviour legs, read from the workflow's fallback literals, and the job "Full run" that the release's check needs;
#   - the audit: one entry, one leg with no shard; 4 entries, two shards; every registered entry, one shard per 3; the
#     tests named go into each leg; `none` and no entries in a targeted run, no audit;
#   - the behaviour tests: classes, one leg a platform; a platform with no classes, its legs of the full run; both;
#   - the brief's targets: an entry and a class on iOS start at most 3 Mac jobs, a class on macOS 1; a targeted run
#     always skips "Full run";
#   - invalid input fails with exit 2 and names what is valid: an unknown entry, test, class or platform, tests with no
#     entries, classes with no platform, `none` beside a name, nothing to run;
#   - the names it knows are the repository's: the five tests are the `func test…(` of CatalogAccessibilityAuditTests,
#     and on macOS, where tools/apple/check.sh runs, its classes are those of `check.sh behavior ios --list`.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"
script=tools/apple/targeted-legs.sh
failures=0

fail() {
  echo "targeted-legs-test: FAIL: $*" >&2
  failures=$((failures + 1))
}
ok() { echo "targeted-legs-test: ok: $*"; }

# Runs the script on the four inputs and compares its two lines with <audit> and <behavior>.
expect() {
  local audit="$1" behavior="$2" got want
  shift 2
  want="audit-legs=$audit"$'\n'"behavior-legs=$behavior"
  if ! got="$("$script" "$@" 2> /dev/null)"; then
    fail "$(printf '"%s" ' "$@"): the script failed"
  elif [ "$got" = "$want" ]; then
    ok "$(printf '"%s" ' "$@")→ ${audit:-full}, ${behavior:-full}"
  else
    fail "$(printf '"%s" ' "$@")→"$'\n'"$got"$'\n'"expected"$'\n'"$want"
  fi
}

# Runs the script with --jobs on the four inputs and compares what it prints with <jobs>.
expect_jobs() {
  local want="$1" got
  shift
  if ! got="$("$script" --jobs "$@" 2> /dev/null)"; then
    fail "--jobs $(printf '"%s" ' "$@"): the script failed"
  elif [ "$got" = "$want" ]; then
    ok "--jobs $(printf '"%s" ' "$@")→ $(tail -1 <<< "$got")"
  else
    fail "--jobs $(printf '"%s" ' "$@")→"$'\n'"$got"$'\n'"expected"$'\n'"$want"
  fi
}

# Expects the script to fail on the four inputs with exit 2 and a message that matches <pattern>.
expect_failure() {
  local pattern="$1" output status=0
  shift
  output="$("$script" "$@" 2>&1)" || status=$?
  if [ "$status" -ne 2 ]; then
    fail "$(printf '"%s" ' "$@"): exit $status, expected 2: $output"
  elif grep -qE "$pattern" <<< "$output"; then
    ok "$(printf '"%s" ' "$@")fails: $(cut -c1-120 <<< "$output")…"
  else
    fail "$(printf '"%s" ' "$@")failed with: $output"
  fi
}

# The full run.
expect "" "" "" "" "" ""
full_jobs="linux Accessibility audit — anything new
linux Full run
mac Accessibility audit — testDefaultSettings (1/3)
mac Accessibility audit — testDefaultSettings (2/3)
mac Accessibility audit — testDefaultSettings (3/3)
mac Accessibility audit — testAccessibilityDynamicType (1/4)
mac Accessibility audit — testAccessibilityDynamicType (2/4)
mac Accessibility audit — testAccessibilityDynamicType (3/4)
mac Accessibility audit — testAccessibilityDynamicType (4/4)
mac Accessibility audit — testIncreasedContrast
mac Accessibility audit — testDarkAppearance
mac Accessibility audit — testDarkIncreasedContrast
mac Behaviour UI tests (ios 1/2)
mac Behaviour UI tests (ios 2/2)
mac Behaviour UI tests (macos)
mac jobs: 13"
expect_jobs "$full_jobs" "" "" "" ""

# The audit.
chip='{"test":"","entries":"chip","label":"chip","slug":"entries"}'
expect "[$chip]" "[]" chip "" "" ""
expect "[$chip]" "[]" " chip, chip " "" "" ""
expect '[{"test":"testDarkAppearance testIncreasedContrast","entries":"chip,rule","label":"chip, rule: testDarkAppearance, testIncreasedContrast","slug":"entries"}]' \
  "[]" "chip rule" "testDarkAppearance,testIncreasedContrast" "" ""
four='"test":"","entries":"icon,list-row,disclosure,empty-state","label":"4 entries","slug":"entries"'
expect "[{$four,\"shard\":1,\"shards\":2},{$four,\"shard\":2,\"shards\":2}]" "[]" icon,list-row,disclosure,empty-state "" "" ""
all_ids="$(tools/apple/audit-scope.sh --registry | wc -l | tr -d ' ')"
every="$(find platforms/apple/Sources/WestronCatalog -name '*.swift' -print0 | xargs -0 perl -0777 -ne \
  'while (/static\s+let\s+\w+\s*=\s*CatalogEntry\(\s*id:\s*"([^"]+)"/g) { print "$1\n" }' | paste -sd, -)"
legs="$("$script" "$every" "" "" "" 2> /dev/null | sed -n 's/^audit-legs=//p' | grep -oE '"shard":[0-9]+' | wc -l |
  tr -d ' ')" || legs=""
if [ "$legs" = $(((all_ids + 2) / 3)) ]; then
  ok "every entry the catalog declares ($all_ids) is accepted, in $legs legs of at most 3"
else
  fail "every entry the catalog declares ($all_ids): \"$legs\" legs, expected $(((all_ids + 2) / 3))"
fi

# The behaviour tests.
ios_full='{"platform":"ios","shard":1,"shards":2},{"platform":"ios","shard":2,"shards":2}'
expect "[]" '[{"platform":"ios","classes":"ChipBehaviorTests FormTests"}]' none "" ios ChipBehaviorTests,FormTests
expect "[]" '[{"platform":"ios","classes":"ChipBehaviorTests FormTests"}]' "" "" ios "ChipBehaviorTests FormTests"
expect "[]" '[{"platform":"macos","classes":"ChipBehaviorTests"}]' "" "" macos ChipBehaviorTests
expect "[]" '[{"platform":"ios","classes":"FormTests"},{"platform":"macos","classes":"FormTests"}]' "" "" both FormTests
expect "[]" "[$ios_full]" "" "" ios ""
expect "[]" '[{"platform":"macos"}]' "" "" macos ""
expect "[]" "[$ios_full,{\"platform\":\"macos\"}]" "" "" both ""
expect "[$chip]" "[]" chip "" none ""

# The targets: an entry and a class on iOS, at most 3 Mac jobs; a class on macOS, 1. A targeted run skips "Full run".
expect_jobs "linux Accessibility audit — anything new
skipped Full run
mac Accessibility audit — chip
mac Behaviour UI tests (ios: ChipBehaviorTests)
mac jobs: 2" chip "" ios ChipBehaviorTests
expect_jobs "linux Accessibility audit — anything new
skipped Full run
skipped Accessibility audit (one skipped check under the matrix's unexpanded name)
mac Behaviour UI tests (macos: ChipBehaviorTests)
mac jobs: 1" "" "" macos ChipBehaviorTests

# Invalid input.
expect_failure 'no catalog entry "chipz"; the entries: .*chip' chipz "" "" ""
expect_failure 'no audit test "testDark"; the tests: testDefaultSettings' chip testDark "" ""
expect_failure 'tests \(testDarkAppearance\) with no entries' "" testDarkAppearance "" ""
expect_failure 'tests \(testDarkAppearance\) with no entries' none testDarkAppearance ios ""
expect_failure 'no behaviour test class "ChipTests"; the classes: .*ChipBehaviorTests' "" "" ios ChipTests
expect_failure 'no behaviour test class "CatalogAccessibilityAuditTests"' "" "" ios CatalogAccessibilityAuditTests
expect_failure 'behavior "watchos": ios, macos, both or none' "" "" watchos ""
expect_failure 'classes \(FormTests\) with no platform' "" "" "" FormTests
expect_failure 'classes \(FormTests\) with no platform' "" "" none FormTests
expect_failure '"none" beside entry ids' none,chip "" "" ""
expect_failure 'nothing to run' none "" none ""
expect_failure 'nothing to run' " " "" "" ""

# The names it knows are the repository's.
tests="$(sed -nE 's/^ *func (test[A-Za-z0-9_]*)\(.*/\1/p' \
  platforms/apple/Catalog/CatalogUITests/CatalogAccessibilityAuditTests.swift | paste -sd' ' -)"
expect_failure "the tests: $tests\$" chip testNone "" ""
if [ "$(uname -s)" = Darwin ] && listed="$(tools/apple/check.sh behavior ios --list 2> /dev/null)"; then
  read_here="$({ "$script" "" "" ios NoSuchClass 2>&1 || true; } | sed -nE 's/.*the classes: //p' | tr ' ' '\n')"
  if [ "$read_here" = "$(LC_ALL=C sort <<< "$listed")" ]; then
    ok "the behaviour classes are those of tools/apple/check.sh behavior ios --list ($(wc -l <<< "$listed" | tr -d ' '))"
  else
    fail "the behaviour classes differ from tools/apple/check.sh behavior ios --list:"
    diff <(LC_ALL=C sort <<< "$listed") <(echo "$read_here") >&2 || true
  fi
else
  echo "targeted-legs-test: skipped: the classes against tools/apple/check.sh behavior ios --list (macOS with Xcode only)"
fi

if [ "$failures" -gt 0 ]; then
  echo "targeted-legs-test: $failures failed" >&2
  exit 1
fi
echo "targeted-legs-test: all passed"
