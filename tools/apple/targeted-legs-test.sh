#!/usr/bin/env bash
# Tests tools/apple/targeted-legs.sh, which checks the inputs of a targeted run of the nightly checks
# (.github/workflows/accessibility-audit.yml) and builds its matrices, against the repository as it stands: plain bash,
# perl, sed and awk, so tools/check.sh runs it on macOS and on Linux (step audit-scope, beside the test of
# audit-scope.sh, whose --legs it uses). A few seconds.
#
#   tools/apple/targeted-legs-test.sh
#
# Cases:
#   - no input: both matrices empty, so the workflow takes its own, and the jobs of the full run: 16 audit legs and 3
#     behaviour legs, read from the workflow's fallback literals, and the job "Full run" that the release's check needs;
#   - the full run audits every entry once in each of the five tests: each test has one leg with no shard, or shards
#     1/n to n/n, each once, with n no more than the entries (CatalogShard deals every n-th entry from the i-th, so
#     such shards hold each entry exactly once; CatalogShardTests), and no leg has a field but test, shard and shards
#     (`entries` would narrow it, unseen in the jobs' names); the check is shown to fail on broken matrices;
#   - the audit, each leg its own list of entries and no shard: one entry, one leg; 4 light entries, two legs of 3 and
#     1; 4 with two heavy ones (tools/apple/audit-scope.sh, heavy_entries), three, each heavy one alone;
#     list-row,list-row-in-list,disclosure, three legs of one; Button's ten entries, five jobs, each named after its
#     own entries and "(<i>/<n>)"; every registered entry, the legs audit-scope.sh --legs gives for them; the tests
#     named go into each leg and its name; `none` and no entries in a targeted run, no audit;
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
mac Accessibility audit — testIncreasedContrast (1/3)
mac Accessibility audit — testIncreasedContrast (2/3)
mac Accessibility audit — testIncreasedContrast (3/3)
mac Accessibility audit — testDarkAppearance (1/3)
mac Accessibility audit — testDarkAppearance (2/3)
mac Accessibility audit — testDarkAppearance (3/3)
mac Accessibility audit — testDarkIncreasedContrast (1/3)
mac Accessibility audit — testDarkIncreasedContrast (2/3)
mac Accessibility audit — testDarkIncreasedContrast (3/3)
mac Behaviour UI tests (ios 1/2)
mac Behaviour UI tests (ios 2/2)
mac Behaviour UI tests (macos)
mac jobs: 19"
expect_jobs "$full_jobs" "" "" "" ""

# What is wrong with the audit legs in <jobs> (the output of --jobs) for <entries> entries and the tests <tests>, one
# line each; nothing when each test has one leg with no shard, or shards 1/n to n/n, each once, of one n ≤ <entries>.
# The legs are read from the jobs' names, as GitHub gives them: "testX" or "testX (i/n)".
cover_problems() {
  awk -v entries="$2" -v tests="$3" '
    BEGIN { count = split(tests, list, " "); for (k = 1; k <= count; k++) known[list[k]] = 1 }
    /^mac Accessibility audit — / {
      name = $0
      sub(/^mac Accessibility audit — /, "", name)
      test = name
      shard = ""
      if (match(name, / \([0-9]+\/[0-9]+\)$/)) {
        test = substr(name, 1, RSTART - 1)
        shard = substr(name, RSTART + 2, RLENGTH - 3)
      }
      if (!(test in known)) { print "a leg of no audit test: " name; next }
      legs[test]++
      if (shard == "") { whole[test]++; next }
      split(shard, part, "/")
      i = part[1] + 0
      n = part[2] + 0
      if ((test in of) && of[test] != n) print test ": shards of " of[test] " and of " n
      of[test] = n
      seen[test, i]++
      if (i < 1 || i > n) print test ": shard " shard " is not one of 1/" n " to " n "/" n
    }
    END {
      for (k = 1; k <= count; k++) {
        t = list[k]
        if (!(t in legs)) { print t ": no leg"; continue }
        if (t in whole) {
          if (legs[t] > 1) print t ": a leg of every entry and " legs[t] - 1 " more"
          continue
        }
        n = of[t]
        if (n > entries) print t ": " n " shards for " entries " entries, so a shard with none"
        for (i = 1; i <= n; i++) if (seen[t, i] != 1) print t ": shard " i "/" n " " (seen[t, i] + 0) " times, not once"
      }
    }' <<< "$1"
}

# What is wrong with the fields of the full run's audit legs <legs> (its fallback literal, one JSON object a line), one
# line for each leg with a field but test, shard and shards, the ones the full run's legs have: any other (`entries`, a
# `label`, a `slug`) narrows or renames the leg, which its job's name need not show ({"test": "testDarkAppearance",
# "entries": "chip", "shard": 3, "shards": 3} is the job "testDarkAppearance (3/3)" and audits at most one entry).
leg_field_problems() {
  perl -ne 'chomp; my @bad = grep { !/^(test|shard|shards)$/ } /"([^"]+)"\s*:/g;
    print "a leg of the full run with a field but test, shard and shards (", join(", ", @bad), "): $_\n" if @bad' \
    <<< "$1"
}

# The full run's audit legs cover every entry once in each test; and the check says so of broken matrices.
workflow_legs="$(sed -n "/outputs\\.audit-legs || '\\[\$/,/^ *\\]') }}\$/p" .github/workflows/accessibility-audit.yml |
  grep -E '^ *\{' | sed -E 's/^ *//; s/,$//')" || workflow_legs=""
audit_tests="$(sed -nE 's/^ *func (test[A-Za-z0-9_]*)\(.*/\1/p' \
  platforms/apple/Catalog/CatalogUITests/CatalogAccessibilityAuditTests.swift | paste -sd' ' -)"
entry_count="$(tools/apple/audit-scope.sh --registry | wc -l | tr -d ' ')"
if ! jobs_now="$("$script" --jobs "" "" "" "" 2> /dev/null)"; then
  fail "--jobs of the full run failed"
elif [ -z "$workflow_legs" ]; then
  fail "no audit leg read from the full run's matrix in .github/workflows/accessibility-audit.yml"
elif problems="$(
  cover_problems "$jobs_now" "$entry_count" "$audit_tests"
  leg_field_problems "$workflow_legs"
)" && [ -z "$problems" ]; then
  ok "the full run's audit legs hold each of the $entry_count entries once in each test ($audit_tests)," \
    "with no field that narrows a leg"
else
  fail "the full run's audit legs do not hold each entry once in each test:"$'\n'"$problems"
fi
# <pattern> the problem expected of the jobs <jobs> and the legs <legs> (by default the full run's): broken copies of
# the full run's expected above (its legs as the jobs name them), not of the workflow's, so that these cases say the
# same whatever the workflow holds.
full_legs="$(sed -nE \
  's|^mac Accessibility audit — (test[A-Za-z]+) \(([0-9]+)/([0-9]+)\)$|{"test": "\1", "shard": \2, "shards": \3}|p' \
  <<< "$full_jobs")"
expect_cover_problem() {
  local pattern="$1" problems
  problems="$(
    cover_problems "$2" "$entry_count" "$audit_tests"
    leg_field_problems "${3:-$full_legs}"
  )"
  if grep -qE "$pattern" <<< "$problems"; then
    ok "a broken matrix is caught: $(grep -E "$pattern" <<< "$problems" | head -1)"
  else
    fail "a broken matrix was not caught (expected /$pattern/), the check said: ${problems:-nothing}"
  fi
}
expect_cover_problem 'testDarkAppearance: shard 2/3 0 times' "$(grep -v 'testDarkAppearance (2/3)' <<< "$full_jobs")"
expect_cover_problem 'testIncreasedContrast: shard 1/3 2 times' \
  "$(sed 's|testIncreasedContrast (3/3)|testIncreasedContrast (1/3)|' <<< "$full_jobs")"
expect_cover_problem 'testDarkIncreasedContrast: shards of 3 and of 4' \
  "$(sed 's|testDarkIncreasedContrast (3/3)|testDarkIncreasedContrast (3/4)|' <<< "$full_jobs")"
expect_cover_problem 'testDarkAppearance: a leg of every entry and 3 more' \
  "$(printf '%s\nmac Accessibility audit — testDarkAppearance\n' "$full_jobs")"
expect_cover_problem 'testDefaultSettings: no leg' "$(grep -v 'testDefaultSettings' <<< "$full_jobs")"
expect_cover_problem "testIncreasedContrast: $((entry_count + 1)) shards for $entry_count entries" \
  "$(printf 'mac Accessibility audit — testIncreasedContrast (%s)\n' \
    $(seq 1 $((entry_count + 1)) | sed "s|\$|/$((entry_count + 1))|"))"
expect_cover_problem 'a leg of no audit test: testDarkContrast \(1/3\)' \
  "$(sed 's|testDarkAppearance (1/3)|testDarkContrast (1/3)|' <<< "$full_jobs")"
# A leg whose job keeps its name but audits at most one entry.
expect_cover_problem \
  'field but test, shard and shards \(entries\): \{"test": "testDarkAppearance", "entries": "chip", "shard": 3' \
  "$full_jobs" "$(sed 's|"testDarkAppearance", "shard": 3|"testDarkAppearance", "entries": "chip", "shard": 3|' \
    <<< "$full_legs")"

# The audit.
chip='{"test":"","entries":"chip","label":"chip","slug":"entries"}'
expect "[$chip]" "[]" chip "" "" ""
expect "[$chip]" "[]" " chip, chip " "" "" ""
expect '[{"test":"testDarkAppearance testIncreasedContrast","entries":"chip,rule","label":"chip, rule: testDarkAppearance, testIncreasedContrast","slug":"entries"}]' \
  "[]" "chip rule" "testDarkAppearance,testIncreasedContrast" "" ""
# More than one leg: each its own entries, no shard, named after them and "(<i>/<n>)", its artifacts its own.
leg() { echo "{\"test\":\"$1\",\"entries\":\"$2\",\"label\":\"$3\",\"slug\":\"entries-leg$4\"}"; }
expect "[$(leg "" icon,icon-tile,surface "icon, icon-tile, surface (1/2)" 1of2),$(leg "" rule "rule (2/2)" 2of2)]" "[]" \
  icon,icon-tile,surface,rule "" "" ""
# A heavy entry alone (tools/apple/audit-scope.sh, heavy_entries), the light ones packed around it.
expect "[$(leg "" icon,empty-state "icon, empty-state (1/3)" 1of3),$(leg "" list-row "list-row (2/3)" 2of3),$(leg \
  "" disclosure "disclosure (3/3)" 3of3)]" "[]" icon,list-row,disclosure,empty-state "" "" ""
expect "[$(leg testDarkAppearance list-row "list-row: testDarkAppearance (1/3)" 1of3),$(leg testDarkAppearance \
  list-row-in-list "list-row-in-list: testDarkAppearance (2/3)" 2of3),$(leg testDarkAppearance disclosure \
  "disclosure: testDarkAppearance (3/3)" 3of3)]" "[]" list-row,list-row-in-list,disclosure testDarkAppearance "" ""
# Button's ten entries, two of them heavy: five legs, each job naming its own entries only.
button="button,button-destructive,button-states,button-states-destructive,button-states-destructive-disabled,\
button-behavior,button-floating,button-floating-sizes,button-floating-states,button-floating-before-26"
expect_jobs "linux Accessibility audit — anything new
skipped Full run
mac Accessibility audit — button, button-destructive, button-states-destructive (1/5)
mac Accessibility audit — button-states (2/5)
mac Accessibility audit — button-states-destructive-disabled, button-behavior, button-floating-sizes (3/5)
mac Accessibility audit — button-floating (4/5)
mac Accessibility audit — button-floating-states, button-floating-before-26 (5/5)
skipped Behaviour UI tests (one skipped check under the matrix's unexpanded name)
mac jobs: 5" "$button" "" "" ""
# Every registered entry: the legs are audit-scope.sh --legs's, each with its own entries.
all_ids="$(tools/apple/audit-scope.sh --registry | wc -l | tr -d ' ')"
every="$(find platforms/apple/Sources/WestronCatalog -name '*.swift' -print0 | xargs -0 perl -0777 -ne \
  'while (/static\s+let\s+\w+\s*=\s*CatalogEntry\(\s*id:\s*"([^"]+)"/g) { print "$1\n" }' | paste -sd, -)"
legs="$("$script" "$every" "" "" "" 2> /dev/null | sed -n 's/^audit-legs=//p' | grep -oE '"entries":"[^"]*"')" ||
  legs=""
want="$(tools/apple/audit-scope.sh --legs <<< "$every" 2> /dev/null | grep -oE '"entries":"[^"]*"')" || want=""
if [ -n "$want" ] && [ "$legs" = "$want" ]; then
  ok "every entry the catalog declares ($all_ids) is accepted, in the $(wc -l <<< "$legs" | tr -d ' ') legs" \
    "audit-scope.sh --legs gives, each with its own entries"
else
  fail "every entry the catalog declares ($all_ids): legs"$'\n'"$legs"$'\n'"expected audit-scope.sh --legs's"$'\n'"$want"
fi
if grep -q '"shard"' <<< "$("$script" "$every" "" "" "" 2> /dev/null)"; then
  fail "a targeted run's audit legs have a shard; each names its own entries"
else
  ok "a targeted run's audit legs have no shard"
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
