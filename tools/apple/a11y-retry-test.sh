#!/usr/bin/env bash
# Tests tools/apple/a11y-retry.sh, the accessibility audit's retry machinery that tools/apple/check.sh a11y loads, with
# no simulator and no Xcode: plain bash and awk, so tools/check.sh runs it on macOS and on Linux (step a11y-retry).
# About 40 s, nearly all of it the restart's time limits, which it waits out.
#
#   tools/apple/a11y-retry-test.sh
#
# Cases:
#   - a11y_plan against xcodebuild's own lines, copied from CI logs: a test runner that failed to initialize for UI
#     testing (run 46730947369) and one that crashed while bootstrapping (run 47061167790) are retried whole; the
#     runner's own "Failed to initialize" line without xcodebuild's is not, nor is the runner's line in a run whose
#     test started and found something; a11y_run's filter prints xcodebuild's line and not the runner's;
#   - a11y_whole_retry_estimate for legs of 1, 3 and 15 entries (a pull request's leg, its own list with no shard,
#     among them), for shards of a list of entries, and for an unknown
#     count (no WESTRON_ENTRY, as on a nightly leg, sharded or not), which takes half the budget;
#   - restart_simulator with xcrun and the end of CoreSimulatorService stubbed (the real service is never ended), on a
#     CI runner (GITHUB_ACTIONS set): a restart that works prints each phase's time; a shutdown that fails without
#     hanging goes on to the boot; a shutdown that hangs, and a boot that hangs once, are recovered (every simulator
#     shut down, the service ended, the boot again) and the restart succeeds; a boot that hangs every time fails the
#     restart at its limit, recovered once and no more; a boot that fails without hanging is not recovered and says
#     it failed, not that it ran out of time; a recovery with no time left to boot ends no service;
#   - the same on a Mac (GITHUB_ACTIONS unset): a restart works, and a shutdown or a boot that hangs fails the restart
#     with no recovery, saying the recovery is CI's alone.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/westron-a11y-retry-test.XXXXXX")"
trap 'rm -rf "$work"' EXIT
# shellcheck source=tools/apple/a11y-retry.sh
source "$root/tools/apple/a11y-retry.sh"
failures=0

fail() {
  echo "a11y-retry-test: FAIL: $*" >&2
  failures=$((failures + 1))
}
ok() { echo "a11y-retry-test: ok: $*"; }

# Compares <got> with <want> for the case <name>.
expect() {
  if [ "$2" = "$3" ]; then ok "$1: $2"; else fail "$1: got \"$2\", want \"$3\""; fi
}

# --- a11y_plan: xcodebuild's lines for a test runner that did not start.

# testDefaultSettings 3/3 of the nightly run 46730947369 (2026-12-01): the runner's own line, then xcodebuild's.
runner_line='2026-12-01 20:41:28.677798+0000 CatalogUITests-Runner[9948:33937] [Default] Failed to initialize for UI testing: Error Domain=XCTDaemonErrorDomain Code=18 "Timed out waiting for AX loaded notification" UserInfo={NSLocalizedDescription=Timed out waiting for AX loaded notification}'
xcodebuild_line='	CatalogUITests-Runner (9948) encountered an error (The test runner failed to initialize for UI testing. (Underlying Error: Timed out waiting for AX loaded notification))'
# A pull request's leg 3/4 of run 47061167790 (2026-12-03), testAccessibilityDynamicType.
bootstrap_line='	CatalogUITests-Runner (23751) encountered an error (Early unexpected exit, operation never finished bootstrapping - no restart will be attempted. (Underlying Error: The test runner crashed while preparing to run tests: CatalogUITests-Runner at -[XCTWaiter(StallHandling) handleStalledWait:]))'

printf '%s\n' '2026-12-01 20:40:17.767066+0000 CatalogUITests-Runner[9948:33937] [Default] Running tests...' \
  "$runner_line" '' 'Testing failed:' "$xcodebuild_line" '' '** TEST EXECUTE FAILED **' > "$work/initialize.log"
expect "a runner that failed to initialize for UI testing" "$(a11y_plan "$work/initialize.log" testDefaultSettings)" \
  "retry *"

printf '%s\n' 'Testing failed:' "$bootstrap_line" '' '** TEST EXECUTE FAILED **' > "$work/bootstrap.log"
expect "a runner that crashed while bootstrapping" \
  "$(a11y_plan "$work/bootstrap.log" testAccessibilityDynamicType)" "retry *"

printf '%s\n' "$runner_line" '** TEST EXECUTE FAILED **' > "$work/runner-only.log"
expect "the runner's own line alone" "$(a11y_plan "$work/runner-only.log" testDefaultSettings)" \
  "fail the test did not start"

c='-[CatalogUITests.CatalogAccessibilityAuditTests testDefaultSettings]'
printf '%s\n' 'a11y: testDefaultSettings: entries chip' 'a11y: testDefaultSettings: started chip' \
  'a11y: testDefaultSettings: failure in chip (finding): Contrast failed' \
  "/x/CatalogAccessibilityAuditTests.swift:1: error: $c : Contrast failed" "$xcodebuild_line" > "$work/finding.log"
expect "the runner's line in a run with a finding" "$(a11y_plan "$work/finding.log" testDefaultSettings)" \
  "fail a finding in chip"

expect "a11y_run prints xcodebuild's line, not the runner's" \
  "$(grep -E "$a11y_runner_failures" "$work/initialize.log")" "$xcodebuild_line"

# --- a11y_whole_retry_estimate: a whole test's retry, from the leg's entry count.

budget=3000 # a pull request's leg, WESTRON_A11Y_RETRY_BUDGET=50
whole() { a11y_whole_retry_estimate "$work/initialize.log" "$1" "$2" "$3" "$budget"; }
fifteen="a,b,c,d,e,f,g,h,i,j,k,l,m,n,o"
expect "1 entry of testDefaultSettings (90 + 1 × 90 s)" "$(whole testDefaultSettings chip "")" 180
expect "3 entries of testDefaultSettings" "$(whole testDefaultSettings chip,rule,icon "")" 360
expect "15 entries of testDefaultSettings" "$(whole testDefaultSettings "$fifteen" "")" 1440
expect "3 entries of testAccessibilityDynamicType (run 47061167790)" \
  "$(whole testAccessibilityDynamicType button-states,button-floating,chip "")" 480
expect "3 entries of testDarkAppearance" "$(whole testDarkAppearance chip,rule,icon "")" 204
# A pull request's leg since 2026-12-07: its own list (audit-scope.sh --legs), no shard; a heavy entry alone.
expect "a leg's own list of 3, no shard" \
  "$(whole testDefaultSettings button-states-destructive-disabled,button-behavior,button-floating-sizes "")" 360
expect "a heavy entry alone in its leg, no shard" "$(whole testAccessibilityDynamicType button-states "")" 220
expect "shard 1/3 of 7 entries: 3" "$(whole testDefaultSettings a,b,c,d,e,f,g 1/3)" 360
expect "shard 3/3 of 7 entries: 2" "$(whole testDefaultSettings a,b,c,d,e,f,g 3/3)" 270
expect "shard 3/3 of 2 entries: none" "$(whole testDefaultSettings a,b 3/3)" 90
expect "an unknown count: the whole catalog" "$(whole testDefaultSettings "" "")" 1500
expect "an unknown count: a shard of the whole catalog" "$(whole testDefaultSettings "" 2/3)" 1500
expect "an unknown count: a malformed shard" "$(whole testDefaultSettings a,b,c 4/3)" 1500

# --- restart_simulator, with xcrun and the end of CoreSimulatorService stubbed.

udid=SIM-UDID
# What the stubs do, by files in $work: shutdown-fails, shutdown-hangs, all-hangs (the shutdown of every simulator),
# boot-fails, boot-hangs (how many boots hang). The service's end is only recorded: the real one is never ended here.
xcrun() {
  echo "xcrun $*" >> "$work/calls"
  case "$*" in
    "simctl shutdown $udid")
      if [ -e "$work/shutdown-hangs" ]; then exec sleep 60; fi
      if [ -e "$work/shutdown-fails" ]; then return 149; fi
      ;;
    "simctl shutdown all")
      if [ -e "$work/all-hangs" ]; then exec sleep 60; fi
      ;;
    "simctl bootstatus $udid -b")
      if [ -e "$work/boot-fails" ]; then return 1; fi
      if [ "$(cat "$work/boot-hangs" 2> /dev/null || echo 0)" -gt 0 ]; then
        echo $(($(cat "$work/boot-hangs") - 1)) > "$work/boot-hangs"
        exec sleep 60
      fi
      ;;
  esac
  return 0
}
simulator_service_stop() { echo "service ended" >> "$work/calls"; }
restart_shutdown_limit=2 restart_all_limit=2 restart_recovery_reserve=4

# Runs restart_simulator with WESTRON_SIM_RESTART_LIMIT=<seconds>, on a CI runner when <where> is ci and on a Mac
# when it is local, with the stubs set up by <files…>; prints its output indented on stderr, then its status and the
# calls on one line, ";" apart.
restart() {
  local limit="$1" where="$2" file status=0
  shift 2
  rm -f "$work/calls" "$work/shutdown-fails" "$work/shutdown-hangs" "$work/all-hangs" "$work/boot-fails" \
    "$work/boot-hangs"
  touch "$work/calls"
  for file in "$@"; do echo "${file#*=}" > "$work/${file%%=*}"; done
  if [ "$where" = ci ]; then export GITHUB_ACTIONS=true; else unset GITHUB_ACTIONS; fi
  WESTRON_SIM_RESTART_LIMIT="$limit" restart_simulator "$udid" > "$work/out" 2>&1 || status=$?
  sed 's/^/    /' "$work/out" >&2
  echo "$status $(paste -sd ';' "$work/calls")"
}

# Whether the last restart's output has a line matching <pattern>, for the case <name>.
said() {
  if grep -q "$2" "$work/out"; then ok "$1"; else fail "$1: no line matches \"$2\""; fi
}
# Whether the last restart's output has no line matching <pattern>, for the case <name>.
not_said() {
  if grep -q "$2" "$work/out"; then fail "$1: a line matches \"$2\""; else ok "$1"; fi
}

shutdown="xcrun simctl shutdown $udid" boot="xcrun simctl bootstatus $udid -b"
recovery="xcrun simctl shutdown all;service ended"

echo "== restart on a CI runner"
expect "a restart that works" "$(restart 8 ci | tail -1)" "0 $shutdown;$boot"
said "the shutdown prints its time" "^== restart: the shutdown took [0-9]* s$"
said "the boot prints its time" "^== restart: the boot took [0-9]* s$"
said "the restart prints its time" "^== the simulator $udid restarted in [0-9]* s$"
expect "a shutdown that fails without hanging goes on to the boot" "$(restart 8 ci shutdown-fails | tail -1)" \
  "0 $shutdown;$boot"
expect "a shutdown that hangs is recovered" "$(restart 8 ci shutdown-hangs | tail -1)" "0 $shutdown;$recovery;$boot"
said "the hung shutdown is named" "the shutdown did not end within 2 s"
expect "a boot that hangs once is recovered" "$(restart 8 ci boot-hangs=1 | tail -1)" \
  "0 $shutdown;$boot;$recovery;$boot"
expect "a boot that hangs every time fails, recovered once" "$(restart 8 ci boot-hangs=9 | tail -1)" \
  "1 $shutdown;$boot;$recovery;$boot"
said "the timeout says so" "did not restart within 8 s (WESTRON_SIM_RESTART_LIMIT)"
said "the second hang is not recovered" "not recovered: recovered once already"
expect "a boot that fails without hanging is not recovered" "$(restart 8 ci boot-fails | tail -1)" \
  "1 $shutdown;$boot"
said "the failed boot says so" "did not restart: its boot failed with status 1"
not_said "the failed boot is no timeout" "did not restart within"
expect "a hung shutdown that takes the whole limit: no recovery, the service left alone" \
  "$(restart 2 ci shutdown-hangs | tail -1)" "1 $shutdown"
said "no time left is said" "not recovered: no time left"
result="$(restart 3 ci shutdown-hangs all-hangs | tail -1)"
if [ "${result%% *}" = 1 ] && [[ "$result" != *"service ended"* ]]; then
  ok "a recovery whose shutdown of every simulator leaves no time to boot ends no service: $result"
else
  fail "a recovery with no time left to boot: got \"$result\", want status 1 and no service ended"
fi

echo "== restart on a Mac (no GITHUB_ACTIONS)"
expect "a restart that works" "$(restart 3 local | tail -1)" "0 $shutdown;$boot"
expect "a shutdown that hangs is not recovered" "$(restart 3 local shutdown-hangs | tail -1)" "1 $shutdown"
said "the shutdown has the whole limit" "the shutdown did not end within 3 s"
said "the recovery is said to be CI's" "not recovered: the recovery runs only on a CI runner (GITHUB_ACTIONS)"
expect "a boot that hangs is not recovered" "$(restart 3 local boot-hangs=1 | tail -1)" "1 $shutdown;$boot"
said "the recovery is said to be CI's" "not recovered: the recovery runs only on a CI runner (GITHUB_ACTIONS)"
said "the timeout says so" "did not restart within 3 s (WESTRON_SIM_RESTART_LIMIT)"

if [ "$failures" -ne 0 ]; then
  echo "a11y-retry-test: $failures failed" >&2
  exit 1
fi
echo "a11y-retry-test: all passed"
