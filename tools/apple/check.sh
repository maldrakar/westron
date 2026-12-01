#!/usr/bin/env bash
# Checks for the Swift part of westron. CI runs the checks of `all`, and a11y and behavior in jobs of their own; the
# agent's Stop hook runs format, package, platforms and catalog, each only when the changes touch what it checks.
#
#   tools/apple/check.sh package     swift build + swift test (macOS), swift package westron-lint, and a type-check of
#                                    tools/apple/input-source.swift
#   tools/apple/check.sh package-ios the package's unit tests on the iOS simulator (iPhone 17 or $WESTRON_SIM_DEVICE)
#   tools/apple/check.sh platforms   compile the package for iOS and watchOS
#   tools/apple/check.sh catalog     build the catalog and UI tests for the iOS simulator and macOS
#   tools/apple/check.sh a11y [ios|macos] [test …]
#                                    accessibility audit of every catalog entry (default: the iOS simulator), in the
#                                    configurations named (testDefaultSettings testAccessibilityDynamicType
#                                    testIncreasedContrast testDarkAppearance testDarkIncreasedContrast; default: all);
#                                    WESTRON_ENTRY=<id>[,<id>…] limits it to those entries, WESTRON_ENTRY_SHARD=<i>/<n>
#                                    then to every n-th of them from the i-th; each test runs in an xcodebuild run of
#                                    its own, and after one that failed the simulator restarts (#153); a run that
#                                    fails for infrastructure (a stalled simulator) is retried once for the entries
#                                    it hit, never for a finding (#74), and so is a run whose log gains no line for
#                                    WESTRON_A11Y_STALL_LIMIT=<seconds> (default 300); WESTRON_A11Y_FAIL_ONCE=<id>
#                                    fakes such a failure to show it; WESTRON_A11Y_DEADLINE=<minutes> stops it all at
#                                    that time
#   tools/apple/check.sh behavior [ios|macos] [--list] [class …]
#                                    the catalog's behaviour UI tests (default: the iOS simulator), the classes named
#                                    (default: every test class in Catalog/CatalogUITests but the audit's and the
#                                    screenshots'; --list prints them and runs nothing); WESTRON_BEHAVIOR_SHARD=<i>/<n>
#                                    keeps the i-th of n shards of them, dealt by their number of tests (#230); a run
#                                    that stops making progress (WESTRON_BEHAVIOR_STALL_LIMIT=<seconds>, default 300)
#                                    or fails for infrastructure runs once more what has not passed, never a test
#                                    XCTest reported a failure of its own for (#97); WESTRON_BEHAVIOR_DEADLINE=<minutes>
#                                    stops it all at that time; on macOS, when the keyboard input source cannot type
#                                    Latin text, it selects an enabled one that can for the run and the person's own
#                                    again at its end, an interrupted one too (#154)
#   tools/apple/check.sh format      swift format lint without changes, tools/ included
#   tools/apple/check.sh fix-format  swift format that rewrites the files, tools/ included
#   tools/apple/check.sh all         everything except fix-format, a11y and behavior (package-ios included)
#
# package-ios, a11y and behavior queue for the iOS simulator, and on macOS for the Mac's screen, while another run
# anywhere on this Mac uses it: they say whom they wait for and wait, at most WESTRON_LOCK_TIMEOUT seconds (default
# 5400; tools/apple/lock.sh).
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"
# shellcheck source=tools/apple/xcode-env.sh
source tools/apple/xcode-env.sh
# shellcheck source=tools/apple/lock.sh
source tools/apple/lock.sh

# WESTRON_STOP_DAEMON_LIMIT=<seconds> (stop_test_daemon) is checked here, before anything runs, rather than when the
# first test run ends.
if ! [[ "${WESTRON_STOP_DAEMON_LIMIT:-60}" =~ ^[1-9][0-9]*$ ]]; then
  echo "check.sh: WESTRON_STOP_DAEMON_LIMIT=\"$WESTRON_STOP_DAEMON_LIMIT\": expected whole seconds" >&2
  exit 2
fi

# tools/apple/input-source.swift is formatted with the rest; `package` type-checks it.
swift_sources=(Package.swift platforms/apple tools/Package.swift tools/Sources tools/Tests tools/apple/input-source.swift)
min_ios="$(sed -n 's/.*\.iOS(\.v\([0-9]*\)).*/\1/p' Package.swift).0"
min_watchos="$(sed -n 's/.*\.watchOS(\.v\([0-9]*\)).*/\1/p' Package.swift).0"

# Then the raw-values lint through the root package's command plugin, the entry point a product's CI uses
# (decisions/0019), which nothing else runs: it prints "no violations" or fails. Then a type-check of
# tools/apple/input-source.swift, which only a macOS behaviour run compiles otherwise (input_source).
package() {
  swift build
  swift test
  swift package westron-lint
  echo "== type-check tools/apple/input-source.swift"
  xcrun --sdk macosx swiftc -typecheck tools/apple/input-source.swift
}

# The same unit tests as `package`, through xcodebuild on the iOS simulator: there they take the iOS branches of the
# code (the loading indicator, the label kind's layout), which `swift test` on macOS never reaches. It prints the
# failures and each test target's totals ("Test run with <n> tests in <m> suites"); the full log is in .build/logs/.
package_ios() {
  local udid log=.build/logs/package-ios.log status=0
  # shellcheck source=tools/apple/simulator.sh
  source tools/apple/simulator.sh
  udid="$(westron_simulator_udid "${WESTRON_SIM_DEVICE:-iPhone 17}")" || return 1
  mkdir -p .build/logs
  echo "== package-ios: id=$udid"
  westron_lock_simulator "$udid" || return 1
  # Without -collect-test-diagnostics never, a failed run waits minutes for a sysdiagnose of the simulator.
  xcodebuild -scheme Westron-Package -destination "id=$udid" -derivedDataPath .build/xcode/package \
    -collect-test-diagnostics never test > "$log" 2>&1 || status=$?
  stop_test_daemon "$udid"
  # Done with the simulator: `all` goes on to platforms and catalog, which need none.
  westron_unlock "simulator-$udid"
  # The failures, each issue with the first line under it (its message), and the totals of each test target.
  awk '/\[MT\]/ { next }
    /✘ .*recorded an issue/ { print; if ((getline line) > 0 && line ~ /^↳ /) print line; next }
    /✘ |: error: |Test run with|\*\* TEST/ { print }' "$log"
  if [ "$status" -ne 0 ]; then
    echo "check.sh: package tests on the iOS simulator failed, log: $log" >&2
    return 1
  fi
}

platforms() {
  swift build --triple "arm64-apple-ios$min_ios" --sdk "$(xcrun --sdk iphoneos --show-sdk-path)"
  swift build --triple "arm64_32-apple-watchos$min_watchos" --sdk "$(xcrun --sdk watchos --show-sdk-path)"
}

catalog() {
  local destination log=.build/logs/catalog-build.log
  mkdir -p .build/logs
  for destination in "generic/platform=iOS Simulator" "platform=macOS,arch=$(uname -m)"; do
    echo "== catalog: $destination"
    if ! xcodebuild -project platforms/apple/Catalog/Catalog.xcodeproj -scheme Catalog -destination "$destination" \
      -derivedDataPath .build/xcode/catalog build-for-testing > "$log" 2>&1; then
      grep -E "error:|warning:|FAILED" "$log" | grep -v "\[MT\]" | tail -40 >&2
      echo "check.sh: catalog build failed ($destination), log: $log" >&2
      return 1
    fi
  done
}

# The CatalogAccessibilityAuditTests UI test: performAccessibilityAudit on every catalog entry in several
# configurations, one test method each. With no test named, all of them run. iOS runs on $WESTRON_SIM_DEVICE
# (default iPhone 17); macOS needs Automation Mode (platforms/apple/README.md) and the screen to itself.
a11y_tests=(testDefaultSettings testAccessibilityDynamicType testIncreasedContrast testDarkAppearance
  testDarkIncreasedContrast)

# Stops the test daemon of the simulator <udid> after an audit (nothing for macOS, whose udid is empty). After an
# accessibility audit run, the simulator's testmanagerd has been seen to keep running at 400–1400 % CPU for hours,
# with no xcodebuild left (2026-11-17, iPhone 17 Pro, iOS 26.3). It is launchd's on-demand service in the simulator,
# so it is killed through launchctl and starts again when the next test connects; the simulator stays booted. A
# daemon that another xcodebuild on the same simulator still uses is left alone.
#
# The kill is cleanup, so it has a time limit, WESTRON_STOP_DAEMON_LIMIT seconds (default 60): after a run that failed
# for infrastructure, `simctl spawn` has been seen to hang for 476–650 s on CI before it returned (#153), while after
# a run that passed it returns in 2–30 s. At the limit it is killed, one line says so, and the script goes on as if
# the kill had failed (bounded). The limit is counted by the clock: counted in turns of a one-second poll, it let the
# cut come 112 s after the start on CI (run 46328355674, 2026-11-30). An INT or TERM during the kill kills the call
# it spawned, with its children (bounded_stop), and exits 130 or 143, so that no `simctl spawn` outlives the script;
# the traps the script had before are set again after it.
stop_test_daemon() {
  local udid="${1:-}" limit="${WESTRON_STOP_DAEMON_LIMIT:-60}" status=0 traps
  [ -n "$udid" ] || return 0
  if pgrep -f "xcodebuild.*-destination id=$udid" > /dev/null; then
    echo "check.sh: another xcodebuild uses the simulator $udid; its testmanagerd is left running" >&2
    return 0
  fi
  echo "== stopping the test daemon of the simulator $udid"
  traps="$(trap -p INT TERM)"
  trap 'bounded_stop; exit 130' INT
  trap 'bounded_stop; exit 143' TERM
  bounded "$limit" xcrun simctl spawn "$udid" launchctl kill SIGKILL system/com.apple.testmanagerd || status=$?
  trap - INT TERM
  eval "$traps"
  if [ "$status" -eq 124 ]; then
    echo "check.sh: stopping the test daemon of the simulator $udid took over $limit s; cut, the run goes on" >&2
  fi
}

# Runs <command…> in the background, its output discarded, with a time limit of <seconds> by the clock, and returns
# its status, or 124 when it was still running at the limit and was killed, with its children. It is polled every
# second rather than timed by a background sleep that would outlive it and hold the script's output open; the script's
# own wait is only that second's sleep, so a signal it traps (a deadline's USR1) is handled within a second, and
# `bounded_pid` names the command for the trap to kill. The command's output is redirected here, not on the call: a
# redirection on the call would hold for that sleep too, and so for a trap run in it, whose lines would be lost.
bounded() {
  local limit="$1" started=$SECONDS status=0
  shift
  "$@" > /dev/null 2>&1 &
  bounded_pid=$!
  while kill -0 "$bounded_pid" 2> /dev/null; do
    if [ $((SECONDS - started)) -ge "$limit" ]; then
      bounded_stop
      return 124
    fi
    sleep 1
  done
  wait "$bounded_pid" || status=$?
  bounded_pid=""
  return "$status"
}

# Kills the command `bounded` runs, if one runs, with its children, and waits for it: at its limit, and from a trap.
bounded_stop() {
  [ -n "${bounded_pid:-}" ] || return 0
  pkill -KILL -P "$bounded_pid" 2> /dev/null || true
  kill -KILL "$bounded_pid" 2> /dev/null || true
  wait "$bounded_pid" 2> /dev/null || true
  bounded_pid=""
}

# Restarts the simulator <udid>, shut down and booted again, within WESTRON_SIM_RESTART_LIMIT seconds (default 300) in
# all; returns 1, saying why, when it is not booted again by then. The audit runs it after a test run that failed,
# before the next run on the simulator (a11y): on CI a run that failed for infrastructure left the simulator wedged,
# and every later test of the same xcodebuild run failed in its first entry, "Failed to get background assertion for
# target app with pid <pid>: Timed out while acquiring background assertion." (run 46328355674, 2026-11-30, #153).
# A shutdown ends every process of the simulator, the stuck ones among them; the apps stay installed.
restart_simulator() {
  local udid="$1" limit="${WESTRON_SIM_RESTART_LIMIT:-300}" started=$SECONDS status=0
  echo "== restarting the simulator $udid"
  # A simulator already shut down (one that died with the run) makes shutdown fail; the boot below says what counts.
  bounded "$limit" xcrun simctl shutdown "$udid" || status=$?
  if [ "$status" -ne 124 ]; then
    status=0
    bounded $((limit - (SECONDS - started))) xcrun simctl bootstatus "$udid" -b || status=$?
  fi
  if [ "$status" -ne 0 ]; then
    echo "check.sh: the simulator $udid did not restart within $limit s (WESTRON_SIM_RESTART_LIMIT)" >&2
    return 1
  fi
  echo "== the simulator $udid restarted in $((SECONDS - started)) s"
}

# Sets `destination` and `udid` for the catalog's UI tests on <platform>: on iOS the simulator $WESTRON_SIM_DEVICE
# (default iPhone 17), booted if need be; on macOS the Mac, with an empty udid.
ui_test_destination() {
  udid=""
  case "$1" in
    ios)
      # shellcheck source=tools/apple/simulator.sh
      source tools/apple/simulator.sh
      udid="$(westron_simulator_udid "${WESTRON_SIM_DEVICE:-iPhone 17}")" || return 1
      destination="id=$udid"
      ;;
    macos) destination="platform=macOS,arch=$(uname -m)" ;;
  esac
}

# Builds the catalog and its UI tests for <destination> into <build log>, a step of its own, so that a build failure
# fails the run as one, and every test run uses what this build produced. <what> and <platform> name the run in the
# message.
ui_test_build() {
  local destination="$1" build_log="$2" what="$3" platform="$4"
  if ! xcodebuild -project platforms/apple/Catalog/Catalog.xcodeproj -scheme Catalog -destination "$destination" \
    -derivedDataPath .build/xcode/catalog build-for-testing > "$build_log" 2>&1; then
    grep -E "error:|FAILED" "$build_log" | grep -v "\[MT\]" | tail -40 >&2 || true
    echo "check.sh: $what: the catalog or its UI tests failed to build ($platform), log: $build_log" >&2
    return 1
  fi
}

# Takes the lock of the UI tests' destination (tools/apple/lock.sh), the simulator <udid> or, with an empty one, the
# Mac's screen, after the build, which needs neither, and before behavior's watchdog starts, which a wait would trip.
# Sets ui_test_waited to the seconds it waited: a11y moves the start of its retry budget by them. behavior's
# WESTRON_BEHAVIOR_DEADLINE still counts the wait; only CI sets it, and nothing waits there.
ui_test_lock() {
  local before=$SECONDS
  if [ -n "$1" ]; then westron_lock_simulator "$1"; else westron_lock_screen; fi || return 1
  ui_test_waited=$((SECONDS - before))
}

# An interrupted UI test run: stops its xcodebuild, on macOS the behaviour run's test runner and catalog, which
# belong to launchd and outlive xcodebuild (behavior_stop_macos_apps), and the simulator's test daemon, then exits with
# <status>. The `|| true`: under `set -e`, the wait for the killed xcodebuild (status 143) would end the script before
# the daemon is stopped.
ui_test_interrupted() {
  local udid="$1" status="$2"
  kill "$ui_test_xcodebuild" 2> /dev/null || true
  wait "$ui_test_xcodebuild" 2> /dev/null || true
  behavior_stop_macos_apps
  stop_test_daemon "$udid"
  exit "$status"
}

# Runs xcodebuild <action> on the catalog's UI tests into <log> and <results> on <destination>, with the -only-testing
# arguments after them, and returns xcodebuild's status. Without -collect-test-diagnostics never, a failed run waits
# minutes for a sysdiagnose of the simulator. xcodebuild runs in the background and the script waits for it, so that
# an interruption reaches the traps at once; however the run ends, the simulator's test daemon is stopped
# (stop_test_daemon), and an interruption exits with the shell's status for its signal, 130 for INT and 143 for TERM.
# The INT and TERM traps the script had before the run are set again after it (behavior_select_input_source's).
ui_test_run() {
  local action="$1" log="$2" results="$3" destination="$4" udid="$5" status=0 traps
  shift 5
  traps="$(trap -p INT TERM)"
  rm -rf "$results"
  xcodebuild -project platforms/apple/Catalog/Catalog.xcodeproj -scheme Catalog -destination "$destination" \
    -derivedDataPath .build/xcode/catalog -resultBundlePath "$results" -collect-test-diagnostics never \
    "$@" "$action" > "$log" 2>&1 &
  ui_test_xcodebuild=$!
  trap 'ui_test_interrupted "$udid" 130' INT
  trap 'ui_test_interrupted "$udid" 143' TERM
  wait "$ui_test_xcodebuild" || status=$?
  ui_test_xcodebuild=""
  trap - INT TERM
  eval "$traps"
  stop_test_daemon "$udid"
  return "$status"
}

# xcodebuild's lines for a test runner that did not start (a11y_plan), printed with a run's output.
a11y_runner_failures="Failed to install or launch the test runner|Early unexpected exit"

# WESTRON_A11Y_STALL_LIMIT=<seconds> (default 300): an audit run whose log gains no line for this long, xcodebuild's
# own `[MT]` messages aside, is stopped by behavior_watchdog, as a behaviour test run is, and a11y_plan takes it for an
# infrastructure failure. Locally (2026-11-30, iPhone 17, iOS 26.3) the fifth of five runs hung for 16 minutes in
# CoreSimulator's launch of the test runner (`-[SimDevice launchApplicationWithID:…]`), before "Testing started",
# where no timeout of XCTest's applies. The longest silences measured in a run that ends on its own are below it: a
# test runner that crashed 3.5 minutes after "Running tests" (a11y_plan), and tests that failed in their first entry
# after 155–177 s on CI (run 46328355674).
a11y_stall_limit="${WESTRON_A11Y_STALL_LIMIT:-300}"

# Runs the audit (ui_test_run, same arguments) under the stall watchdog; prints what the run reported and returns
# xcodebuild's status. A run the watchdog stopped has a line saying so at the end of its log (a11y_plan reads it).
a11y_run() {
  local log="$2" status=0 watchdog stalled
  a11y_log="$log" a11y_stall_flag="$log.stalled"
  rm -f "$a11y_stall_flag"
  behavior_watchdog "$log" "$a11y_stall_limit" "$a11y_stall_flag" stopped &
  watchdog=$!
  ui_test_run "$@" || status=$?
  kill "$watchdog" 2> /dev/null || true
  wait "$watchdog" 2> /dev/null || true
  stalled="$(cat "$a11y_stall_flag" 2> /dev/null || true)"
  rm -f "$a11y_stall_flag"
  if [ -n "$stalled" ]; then
    local why="stopped the run: its log showed no progress for $stalled s (WESTRON_A11Y_STALL_LIMIT=$a11y_stall_limit)"
    echo "check.sh: a11y: $why; log: $log" >&2
    printf '\ncheck.sh: a11y: %s\n' "$why" >> "$log"
  fi
  # The issues the audit found, suppressed and deferred, each failure with its kind, then the test cases and the
  # totals, and why a test runner did not start (a11y_plan). The test's lines of which entry starts and finishes are
  # for a11y_plan alone.
  grep -E "^a11y: |: error: |Test Case .*(passed|failed)|Executed [0-9]+ test|$a11y_runner_failures" "$log" \
    | grep -v "\[MT\]" \
    | grep -vE "^a11y: test[A-Za-z]+: (entries|started|finished) " || true
  return "$status"
}

# What a failed run of the audit test <test> leaves to do, from <log>. Prints one line:
#   pass            the test passed;
#   retry <ids>     the entries to audit once more: the ones the run did not finish, or that failed for infrastructure
#                   alone. Only after a run whose test started (it printed its `entries` line) and whose every failure
#                   the test classified: XCTest's own `error: -[… <test>]` lines are counted against the test's
#                   `failure …` lines, so a lost line cannot turn a finding into an unfinished entry;
#   retry *         all of the test's entries: the test runner failed to start, so nothing was audited. Told by
#                   xcodebuild's message, with no failure of the test and no `entries` line: "Failed to install or
#                   launch the test runner" (seen once on CI, "Mach error -308 - (ipc/mig) server died"), or "Early
#                   unexpected exit, operation never finished bootstrapping" (CI run 44444325775,
#                   testAccessibilityDynamicType 2/4: "The test runner crashed while preparing to run tests:
#                   CatalogUITests-Runner at -[XCTWaiter(StallHandling) handleStalledWait:]", 3.5 minutes after
#                   "Running tests...", with no test case started), or by the line a11y_run adds when it stopped a
#                   run that made no progress (a stall after the test started leaves its unfinished entries, above);
#   fail <reason>   anything else: a finding, a failure outside an entry, an unclassified failure, a test that did
#                   not start (a build failure among them), a failure nothing explains.
# An entry with a finding is never retried, and nor is any entry of a test with one.
a11y_plan() {
  local log="$1" test="$2"
  awk -v test="$test" -v q="'" '
    function after(prefix) { return substr($0, length(prefix) + 1) }
    BEGIN { p = "a11y: " test ": "; c = "-[CatalogUITests.CatalogAccessibilityAuditTests " test "]" }
    index($0, "Test Case " q c q " passed") { passed = 1 }
    index($0, ": error: " c " : ") { errors++ }
    index($0, "Failed to install or launch the test runner") { runner = 1 }
    index($0, "Early unexpected exit, operation never finished bootstrapping") { runner = 1 }
    index($0, "check.sh: a11y: stopped the run: ") == 1 { runner = 1 }
    index($0, p "entries ") == 1 { count = split(after(p "entries "), entries, ",") }
    index($0, p "finished ") == 1 { finished[after(p "finished ")] = 1 }
    index($0, p "failure in ") == 1 {
      classified++
      rest = after(p "failure in ")
      entry = substr(rest, 1, index(rest, " (") - 1)
      if (index(rest, " (infrastructure): ") == length(entry) + 1) infrastructure[entry] = 1
      else finding[entry] = 1
    }
    index($0, p "failure outside an entry ") == 1 { classified++; outside = 1 }
    END {
      if (passed) { print "pass"; exit }
      if (outside) { print "fail a failure outside an entry"; exit }
      if (count == 0) {
        if (runner && classified == 0 && errors == 0) print "retry *"
        else print "fail the test did not start"
        exit
      }
      if (errors > classified) {
        printf "fail XCTest reported %d failures, the test classified %d\n", errors, classified
        exit
      }
      for (i = 1; i <= count; i++) if (entries[i] in finding) { print "fail a finding in " entries[i]; exit }
      list = ""
      for (i = 1; i <= count; i++)
        if (!(entries[i] in finished) || (entries[i] in infrastructure)) list = list (list == "" ? "" : ",") entries[i]
      print (list == "" ? "fail no failure of the test explains it" : "retry " list)
    }' "$log"
}

# The retry's time budget, in minutes from the start of `check.sh a11y`, its build included (#74). The default, 40, is
# for a CI leg of 45 minutes, as the nightly's were until 2026-11-29 (below), and a leg killed by the timeout uploads no
# logs; before the step come about 10 s of setup and checkout, after it 15–65 s of output and upload, so 40 minutes
# leave about 3–4 of margin. On CI (runs 44315755921 and 44339047592, 2026-11-18, 17 legs) the step spends 6.5–17.1
# minutes, median 10.0 and mean 10.4, before the first entry (finding the simulator, the build, starting the test
# runner; the end of the first test run less the test's own time), and a stall fails its entry 2–3 minutes in. The worst
# usual case, a stall in the first entry of the slowest leg after the mean 10.4 minutes, fits: with the legs of phase 3
# (28 entries), a contrast test's single leg, 10.4 + 3 + 90 s + 28 × 38 s = 32.6 minutes (a11y_retry_estimate below).
# When the step needed more than about 17.8 minutes before the first entry it does not, and the leg fails rather than
# run into the timeout. (Before phase 3: legs of 35 minutes, a budget of 30, `testDefaultSettings` 1/2 with 9 entries,
# 28.4.) These were the legs of the nightly full audit (.github/workflows/accessibility-audit.yml) until 2026-11-29; as
# the catalog grew to 43 entries they outgrew 45 minutes, and its legs now time out at 70 and set a budget of 60 (#153;
# the workflow has the measured times). A pull request's audit of the entries it changes, all five tests in one leg of
# at most 3 entries (5 until 2026-11-30, #153), times out at 55 minutes, sets a budget of 50 and a deadline of 51
# (WESTRON_A11Y_DEADLINE; .github/workflows/ci.yml has its arithmetic). The budget does not count a restart of the
# simulator before the retry (restart_simulator): it is decided first, and the deadline bounds what follows.
a11y_retry_budget=$((${WESTRON_A11Y_RETRY_BUDGET:-40} * 60))

# How long, in seconds, a retry of <count> entries of <test> would take, judged from the first run in <log>: 90 s to
# start xcodebuild and the test runner on the booted simulator (a retry on CI took 38 s, 2026-11-18), then for each
# entry the mean time of the entries of <test> the first run finished cleanly, at least 30 s. An entry's time runs
# from the first of XCTest's activity times (`t = <s>s`, from the start of the test method) after its `started` line
# to the first after its `finished` line. An entry with a failure, or whose audit the test retried on the spot (-56),
# is left out: a stall's minutes say nothing about how long a page takes. When no entry finished cleanly, or the log
# has no activity times, the time per entry is the slowest leg's mean on CI for the test (the test's time in its
# `Test Case … passed` line over the leg's entries; of the same 17 legs, the 15 that passed on their first run:
# 4 of testDefaultSettings, 5 of testAccessibilityDynamicType, 6 of the other three) with a margin of about 12–15 %:
# testDefaultSettings 60–81 s → 90, testAccessibilityDynamicType 50–114 s → 130, the other three 25–33 s → 38.
a11y_retry_estimate() {
  local log="$1" test="$2" count="$3" fallback
  case "$test" in
    testDefaultSettings) fallback=90 ;;
    testAccessibilityDynamicType) fallback=130 ;;
    *) fallback=38 ;;
  esac
  awk -v test="$test" -v count="$count" -v fallback="$fallback" '
    function after(prefix) { return substr($0, length(prefix) + 1) }
    BEGIN { p = "a11y: " test ": " }
    match($0, /^ +t = +[0-9.]+s /) {
      t = substr($0, RSTART, RLENGTH)
      sub(/^ +t = +/, "", t)
      t += 0
      if (opening != "") { start[opening] = t; opening = "" }
      if (closing != "") { if (closing in start) took[closing] = t - start[closing]; closing = "" }
    }
    index($0, p "started ") == 1 { current = opening = after(p "started ") }
    index($0, p "finished ") == 1 { closing = after(p "finished "); current = "" }
    index($0, p "failure in ") == 1 { rest = after(p "failure in "); slow[substr(rest, 1, index(rest, " (") - 1)] = 1 }
    index($0, "a11y: retrying the audit of ") == 1 && current != "" { slow[current] = 1 }
    END {
      for (entry in took) if (!(entry in slow)) { finished++; seconds += took[entry] }
      per = finished > 0 ? seconds / finished : fallback
      if (per < 30) per = 30
      printf "%d\n", 90 + count * per
    }' "$log"
}

# WESTRON_A11Y_DEADLINE=<minutes> from the script's start (unset: none), as WESTRON_BEHAVIOR_DEADLINE for behavior: at
# it, deadline_timer stops the run's xcodebuild and signals the script (USR1), which says so in its output and in the
# current log, stops the test daemon and exits 1. CI sets it a few minutes before the job's timeout: a job the timeout
# cancels skips its upload steps, and its legs lost their logs every time (#153). The killed xcodebuild is given
# a11y_xcodebuild_stop_limit seconds to end, then killed with SIGKILL, so that the time after the deadline has a bound:
# that limit, then stop_test_daemon's (WESTRON_STOP_DAEMON_LIMIT). How long a stopped xcodebuild takes to end on the
# runner is not measured; at the end of a cancelled job (run 46328355674) the runner's "Terminate orphan process" line
# for xcodebuild came 58 s before its next one.
a11y_xcodebuild_stop_limit=30
a11y_at_deadline() {
  local why="stopped at the deadline: $((SECONDS / 60)) min $((SECONDS % 60)) s since the start" stopping=$SECONDS
  why+=" (WESTRON_A11Y_DEADLINE=$WESTRON_A11Y_DEADLINE)"
  # xcodebuild first: it writes the log at its own offset, over a line appended before it ends.
  if [ -n "${ui_test_xcodebuild:-}" ]; then
    kill "$ui_test_xcodebuild" 2> /dev/null || true
    while kill -0 "$ui_test_xcodebuild" 2> /dev/null; do
      if [ $((SECONDS - stopping)) -ge "$a11y_xcodebuild_stop_limit" ]; then
        echo "check.sh: a11y: xcodebuild did not end within $a11y_xcodebuild_stop_limit s of SIGTERM; killed" >&2
        kill -KILL "$ui_test_xcodebuild" 2> /dev/null || true
        break
      fi
      sleep 1
    done
    wait "$ui_test_xcodebuild" 2> /dev/null || true
  fi
  pkill -P $$ -x xcodebuild 2> /dev/null || true
  rm -f "${a11y_stall_flag:-}"
  # A restart of the simulator or a stop of its daemon under way (bounded).
  bounded_stop
  echo "check.sh: a11y: $why, so that the logs upload before the job's timeout; log: $a11y_log" >&2
  printf '\ncheck.sh: a11y: %s\n' "$why" >> "$a11y_log"
  stop_test_daemon "$a11y_udid"
  exit 1
}

# The audit. Each test runs in an xcodebuild run of its own, `a11y-<platform>-<test>[-shard<i>of<n>]` its log's and
# result bundle's name (#153): on CI, after one test of a single run of all five failed for infrastructure, every later
# test failed in its first entry, as the simulator was wedged (restart_simulator). After a run that failed, for whatever
# reason, the simulator restarts before the next run on it, the next test's or a retry (iOS only). A run costs about
# 40 s more than a test in a shared run, derived, not measured as a whole: 38 s to start xcodebuild and the test
# runner (a retry on CI, 2026-11-18) and 4–10 s to stop the test daemon after a run that passed (CI, run 46328355674).
a11y() {
  local platform=ios destination udid="" test name shard="" selection="" a11y_started=$SECONDS
  case "${1:-}" in ios | macos) platform="$1"; shift ;; esac
  for test in "$@"; do
    if [[ " ${a11y_tests[*]} " != *" $test "* ]]; then
      echo "check.sh: a11y: no test \"$test\"; the tests: ${a11y_tests[*]}" >&2
      return 2
    fi
    selection+="-$test"
  done
  [ $# -gt 0 ] || set -- "${a11y_tests[@]}"
  local tests=("$@")
  # WESTRON_ENTRY=<id>[,<id>…] audits those entries only: to iterate on an entry's issues, or to split a run.
  if [ -n "${WESTRON_ENTRY:-}" ]; then export TEST_RUNNER_WESTRON_ENTRY="$WESTRON_ENTRY"; fi
  # WESTRON_ENTRY_SHARD=<i>/<n> then audits every n-th of them from the i-th: parallel jobs split a slow test with it.
  if [ -n "${WESTRON_ENTRY_SHARD:-}" ]; then
    export TEST_RUNNER_WESTRON_ENTRY_SHARD="$WESTRON_ENTRY_SHARD"
    shard="-shard${WESTRON_ENTRY_SHARD//\//of}"
  fi
  # The selection is in the build log's name, so that runs of different tests side by side keep their own.
  name="a11y-$platform$selection$shard"
  # A test hook: WESTRON_A11Y_FAIL_ONCE=<id> fails that entry for infrastructure in the first run that fails, and only
  # there, to show the restart and the retry below at work.
  if [ -n "${WESTRON_A11Y_FAIL_ONCE:-}" ]; then export TEST_RUNNER_WESTRON_A11Y_FAIL_ONCE="$WESTRON_A11Y_FAIL_ONCE"; fi
  mkdir -p .build/logs .build/xcode/results
  # An earlier run's retry would pass for this one's (CI uploads the logs when there is a retry's).
  for test in "${tests[@]}"; do rm -rf ".build/logs/a11y-$platform-$test$shard-retry-$test.log"; done
  a11y_log=".build/logs/$name-build.log" a11y_udid="" a11y_stall_flag=""
  if ! [[ "$a11y_stall_limit" =~ ^[1-9][0-9]*$ ]]; then
    echo "check.sh: a11y: WESTRON_A11Y_STALL_LIMIT=\"$a11y_stall_limit\": expected whole seconds" >&2
    return 2
  fi
  if [ -n "${WESTRON_A11Y_DEADLINE:-}" ]; then
    if ! [[ "$WESTRON_A11Y_DEADLINE" =~ ^[1-9][0-9]*$ ]]; then
      echo "check.sh: a11y: WESTRON_A11Y_DEADLINE=\"$WESTRON_A11Y_DEADLINE\": expected whole minutes" >&2
      return 2
    fi
    trap a11y_at_deadline USR1
    deadline_timer $((WESTRON_A11Y_DEADLINE * 60)) &
  fi
  ui_test_destination "$platform" || return 1
  a11y_udid="$udid"
  echo "== a11y: $destination${selection:+ (${selection#-})}"
  # The test runs, the first and a retry alike, use only what this build produced.
  ui_test_build "$destination" "$a11y_log" "a11y" "$platform" || return 1
  ui_test_lock "$udid" || return 1
  # The retry's budget counts from the start without the wait: on CI nothing waits.
  a11y_started=$((a11y_started + ui_test_waited))

  local i status plan failed=0 restart=0 retries=() log results
  for ((i = 0; i < ${#tests[@]}; i++)); do
    test="${tests[i]}"
    if [ "$restart" -eq 1 ]; then
      if ! restart_simulator "$udid"; then
        echo "check.sh: a11y: not run, as the simulator did not restart: ${tests[*]:i}" >&2
        echo "check.sh: accessibility audit failed ($platform), logs: .build/logs/a11y-$platform-*$shard.log" >&2
        return 1
      fi
      restart=0
    fi
    log=".build/logs/a11y-$platform-$test$shard.log" results=".build/xcode/results/a11y-$platform-$test$shard.xcresult"
    echo "== a11y: $test"
    status=0
    a11y_run test-without-building "$log" "$results" "$destination" "$udid" \
      "-only-testing:CatalogUITests/CatalogAccessibilityAuditTests/$test" || status=$?
    [ "$status" -ne 0 ] || continue
    unset TEST_RUNNER_WESTRON_A11Y_FAIL_ONCE
    [ "$platform" != ios ] || restart=1
    # On the CI runner the simulator now and then stalls, and XCTest fails what the test asks of it then (#74): an
    # entry the stall hit is audited once more, in a run of its own, and so are the entries a stopped test method did
    # not reach. An entry with a finding is never audited again, and nor is any entry of a test with one, so a finding
    # fails the run however rarely it shows.
    plan="$(a11y_plan "$log" "$test")"
    case "$plan" in
      pass)
        # The test passed, yet xcodebuild failed: the runner died or the result bundle was not written after it.
        echo "check.sh: a11y: xcodebuild exited with status $status although $test passed ($platform), log: $log," \
          "result: $results" >&2
        failed=1
        ;;
      fail*)
        echo "check.sh: a11y: $test failed, not retried: ${plan#fail }; log: $log" >&2
        failed=1
        ;;
      *) retries+=("$test") ;;
    esac
  done

  # The retries, after every test's first run, so that a retry takes no time from a test not yet audited.
  local entries what retry_log retry_results elapsed estimate retried=0
  local first_entry="${TEST_RUNNER_WESTRON_ENTRY:-}" first_shard="${TEST_RUNNER_WESTRON_ENTRY_SHARD:-}"
  for test in ${retries[@]+"${retries[@]}"}; do
    log=".build/logs/a11y-$platform-$test$shard.log"
    plan="$(a11y_plan "$log" "$test")"
    entries="${plan#retry }"
    what="$test for ${entries/#\*/all its entries}"
    # Only if the retry fits the time budget: a leg the timeout kills loses its logs.
    elapsed=$((SECONDS - a11y_started))
    if [ "$entries" = "*" ]; then
      # Nothing was audited, so nothing tells how long the test takes: a whole test is retried only in the first half
      # of the budget (20 minutes by default, 30 on the nightly). On CI the runner failed at install 7 minutes into the
      # leg, and crashed while bootstrapping 12 (run 44444325775); a whole leg of phase 3 takes 15–18 minutes of tests.
      estimate=$((a11y_retry_budget / 2))
    else
      estimate="$(a11y_retry_estimate "$log" "$test" "$(tr ',' '\n' <<< "$entries" | wc -l | tr -d ' ')")"
    fi
    if [ $((elapsed + estimate)) -gt "$a11y_retry_budget" ]; then
      echo "check.sh: a11y: $what failed for infrastructure, not retried: $((elapsed / 60)) min have gone and the" \
        "retry would take about $((estimate / 60)) min more, past the budget of $((a11y_retry_budget / 60)) min" \
        "(WESTRON_A11Y_RETRY_BUDGET)" >&2
      failed=1
      continue
    fi
    if [ "$restart" -eq 1 ]; then
      if ! restart_simulator "$udid"; then
        echo "check.sh: a11y: $what not retried, as the simulator did not restart" >&2
        failed=1
        break
      fi
      restart=0
    fi
    echo "a11y: retrying $what: the first run failed for infrastructure; its failures are above (log: $log)"
    if [ -n "${GITHUB_ACTIONS:-}" ]; then
      echo "::warning title=Accessibility audit retried::$what: the first run failed for infrastructure. Its" \
        "failures are in this step's output; its log is uploaded as the a11y-retried-… artifact."
    fi
    retry_log=".build/logs/a11y-$platform-$test$shard-retry-$test.log"
    retry_results=".build/xcode/results/a11y-$platform-$test$shard-retry-$test.xcresult"
    if [ "$entries" != "*" ]; then
      # The entries to retry are already the shard's, so the shard is not taken again.
      export TEST_RUNNER_WESTRON_ENTRY="$entries"
      unset TEST_RUNNER_WESTRON_ENTRY_SHARD
    else
      # All of the first run's selection, as it was.
      unset TEST_RUNNER_WESTRON_ENTRY TEST_RUNNER_WESTRON_ENTRY_SHARD
      if [ -n "$first_entry" ]; then export TEST_RUNNER_WESTRON_ENTRY="$first_entry"; fi
      if [ -n "$first_shard" ]; then export TEST_RUNNER_WESTRON_ENTRY_SHARD="$first_shard"; fi
    fi
    retried=1
    if ! a11y_run test-without-building "$retry_log" "$retry_results" "$destination" "$udid" \
      "-only-testing:CatalogUITests/CatalogAccessibilityAuditTests/$test"; then
      echo "check.sh: a11y: $test failed again on its retry, log: $retry_log, result: $retry_results" >&2
      failed=1
      [ "$platform" != ios ] || restart=1
    fi
  done
  if [ "$failed" -ne 0 ]; then
    echo "check.sh: accessibility audit failed ($platform), logs: .build/logs/a11y-$platform-<test>$shard.log and" \
      "…-retry-<test>.log, results: .build/xcode/results/" >&2
    return 1
  fi
  if [ "$retried" -ne 0 ]; then
    echo "a11y: passed after a retry; the first runs' logs: .build/logs/a11y-$platform-<test>$shard.log"
  fi
}

# The catalog's behaviour UI tests (platforms/apple/README.md, "Behaviour UI tests"): presses, hit areas, the
# accessibility hierarchy, the keyboard, on the catalog's entries. Each class runs on iOS and macOS, with branches of
# its own for each; macOS needs Automation Mode and the screen to itself. A run that fails for infrastructure (it
# stopped making progress, its test runner did not start, XCTest failed to terminate the catalog) runs once more, in a
# second xcodebuild run, what has not passed (#97): a test that never finished runs again, but a test with a failure
# of its own (behavior_plan) is never retried, and the nightly CI run reports it
# (.github/workflows/accessibility-audit.yml).
#
# The classes are read from the sources, so that a class added to the UI test target runs with the others, on CI too,
# with no list to keep: every class in Catalog/CatalogUITests whose declaration line names XCTestCase first after its
# colon, at any indentation and after any attributes and modifiers (`@MainActor public final class X: XCTestCase`),
# but the audit's and the screenshots', which a11y and tools/apple/catalog-screenshot.sh run. behavior_test_counts
# prints one line a class, "<class> <tests>", sorted by name, the tests being the `func test…(` lines of the class and
# of its extensions in any of the files, the iOS-only and macOS-only ones alike. A class, struct, enum, actor or
# extension declared no deeper than the class ends it, so that the `func test…(` lines after it count to it only when
# it is an extension of a class taken; one declared deeper is taken for a nested type, and its lines count to the
# class (balance only: the shards are dealt by these numbers).
# What the reader cannot tell it does not guess: a class whose first inherited type ends in TestCase or Tests but is
# not XCTestCase (`final class X: SharedBaseTestCase`), and is not one of the two left out, makes behavior and
# behavior --list exit 2, naming its file and line. Its limits: it reads one line a declaration, so a class whose
# colon or inherited types are on a later line is taken for one that inherits nothing, and a test class derived from
# a base whose name ends in neither TestCase nor Tests is not seen; both are left out of the run without a word.
behavior_ui_tests=platforms/apple/Catalog/CatalogUITests
behavior_test_counts() {
  awk '
    FNR == 1 { current = ""; depth = -1 }
    /^[ \t]*(@[A-Za-z_][A-Za-z0-9_.]*(\([^)]*\))?[ \t]+)*([a-z]+[ \t]+)*(class|struct|enum|actor|extension)[ \t]+[A-Za-z_]/ {
      line = $0
      match(line, /^[ \t]*/)
      indent = RLENGTH
      sub(/^[ \t]*/, "", line)
      while (sub(/^@[A-Za-z_][A-Za-z0-9_.]*(\([^)]*\))?[ \t]+/, "", line)) continue
      while (sub(/^(private|fileprivate|internal|package|public|open|final|nonisolated)[ \t]+/, "", line)) continue
      kind = line
      sub(/[ \t].*/, "", kind)
      if (kind !~ /^(class|struct|enum|actor|extension)$/) next
      line = substr(line, length(kind) + 1)
      sub(/^[ \t]+/, "", line)
      match(line, /^[A-Za-z_][A-Za-z0-9_]*/)
      name = substr(line, 1, RLENGTH)
      # `class func`, `class var`: a member, not a type.
      if (name ~ /^(func|var|let|subscript|init|deinit|static|override|required|convenience|final|private|public|open)$/) next
      rest = substr(line, RLENGTH + 1)
      sub(/^<[^>]*>/, "", rest)
      first = ""
      if (rest ~ /^[ \t]*:/) {
        sub(/^[ \t]*:[ \t]*/, "", rest)
        if (match(rest, /^[A-Za-z_][A-Za-z0-9_.]*/)) first = substr(rest, 1, RLENGTH)
        sub(/.*\./, "", first)
      }
      if (kind == "class" && (name == "CatalogAccessibilityAuditTests" || name == "CatalogScreenshotTests")) {
        current = ""
      } else if (kind == "class" && first == "XCTestCase") {
        current = name
        depth = indent
        taken[name] = 1
      } else if (kind == "class" && first ~ /(TestCase|Tests)$/) {
        printf "check.sh: behavior: %s:%d: class %s inherits from %s, not from XCTestCase itself, so the class reader cannot tell whether it is a test class; name XCTestCase first after its colon, or leave it out by name in behavior_test_counts\n", FILENAME, FNR, name, first > "/dev/stderr"
        failed = 1
        current = ""
      } else if (kind == "extension") {
        current = name
        depth = indent
      } else if (current != "" && indent <= depth) {
        current = ""
      }
      next
    }
    current != "" && /^[ \t]*func test[A-Za-z0-9_]*\(/ { tests[current]++ }
    END {
      if (failed) exit 2
      for (class in taken) print class, tests[class] + 0
    }' "$behavior_ui_tests"/*.swift | LC_ALL=C sort
}
# A class the reader cannot tell fails `behavior` (below), not every other command of this script.
behavior_tests=()
while read -r test _; do behavior_tests+=("$test"); done < <(behavior_test_counts 2> /dev/null)

# WESTRON_BEHAVIOR_SHARD=<i>/<n>: the nightly CI run splits the iOS classes into legs with it (#230). The classes are
# dealt by their number of tests, the largest first, each to the shard with the fewest tests so far (the first of
# them on a tie), so that the shards take about the same time and every class falls in exactly one. Prints the
# classes of shard <i> of <n>, one a line, from "<class> <tests>" lines on its input.
behavior_shard() {
  LC_ALL=C sort -k2,2nr -k1,1 | awk -v i="$1" -v n="$2" '
    BEGIN { for (k = 1; k <= n; k++) load[k] = 0 }
    {
      best = 1
      for (k = 2; k <= n; k++) if (load[k] < load[best]) best = k
      load[best] += $2
      if (best == i) print $1
    }'
}

# WESTRON_BEHAVIOR_DEADLINE=<minutes> from the script's start (unset: none; CI sets it a few minutes before the job's
# timeout, since a job the timeout kills uploads no logs, and a macOS UI test run has gone silent on CI for an hour,
# run 44461921450): at it, the timer below stops the run's xcodebuild and signals the script (USR1), which says so in
# its output and the log, stops the test daemon and exits 1. It bounds a retry too. The timer ends with the script;
# bash 3.2 has no BASHPID, so it polls the script's pid rather than being waited for. The audit's
# WESTRON_A11Y_DEADLINE uses the same timer (a11y_at_deadline).
deadline_timer() {
  local deadline="$1"
  while kill -0 $$ 2> /dev/null; do
    if [ "$SECONDS" -ge "$deadline" ]; then
      kill -USR1 $$ 2> /dev/null || return 0
      pkill -P $$ -x xcodebuild 2> /dev/null || true
      return 0
    fi
    sleep 1
  done
}

# On macOS the test runner and the catalog belong to launchd, not to xcodebuild: after a run that was stopped, they
# are stopped by their path.
behavior_stop_macos_apps() {
  if [ "${behavior_platform:-}" = macos ]; then
    pkill -f "$root/.build/xcode/catalog/Build/Products/" 2> /dev/null || true
  fi
}

# The script's side of the deadline. A foreground build ends first (the timer stopped it), a test run's wait at once.
behavior_at_deadline() {
  local why="stopped at the deadline: $((SECONDS / 60)) min $((SECONDS % 60)) s since the start"
  why+=" (WESTRON_BEHAVIOR_DEADLINE=$WESTRON_BEHAVIOR_DEADLINE)"
  # xcodebuild first: it writes the log at its own offset, over a line appended before it ends.
  if [ -n "${ui_test_xcodebuild:-}" ]; then
    kill "$ui_test_xcodebuild" 2> /dev/null || true
    wait "$ui_test_xcodebuild" 2> /dev/null || true
  fi
  pkill -P $$ -x xcodebuild 2> /dev/null || true
  echo "check.sh: behavior: $why, so that the logs upload before the job's timeout; log: $behavior_log" >&2
  printf '\ncheck.sh: behavior: %s\n' "$why" >> "$behavior_log"
  behavior_stop_macos_apps
  stop_test_daemon "$behavior_udid"
  exit 1
}

# WESTRON_BEHAVIOR_STALL_LIMIT=<seconds> (default 300): a test run whose log gains no line for this long, xcodebuild's
# own `[MT]` messages aside, has stopped making progress and is stopped (#97). On CI (run 44863177076, iOS) XCTest
# failed to terminate the catalog ("Failed to terminate dev.westron.catalog", 69 s after it began to try), then
# xcodebuild wrote nothing for 28 minutes, until the deadline. A run that works never comes near the limit: XCTest
# writes a line for each step of a test (an activity, `t = …s`): the longest gap between two of them was 4.8 s in that
# run's tests that passed and 1.4 s locally (22 tests, 2026-11-21, where the log, read every second, never went 5 s
# without a line), and starting the test runner took about 20 s on CI. The longest silences XCTest makes on its own
# end in a timeout of its own: the 69 s of that termination, or a test runner that started no test case for 3.5
# minutes on CI before it crashed and xcodebuild reported it (a11y_plan). Five minutes is
# above all of them with room for a runner 2–3 times slower than a local Mac, and a stall then costs 5 minutes of the
# leg rather than all of it, with time left for the retry.
behavior_stall_limit="${WESTRON_BEHAVIOR_STALL_LIMIT:-300}"

# Watches <log> while a test run writes it: every 5 s it counts the log's lines other than xcodebuild's `[MT]` ones,
# and when the count has not changed for <limit> seconds, writes those seconds to <flag> and stops the run's
# xcodebuild, which ends ui_test_run's wait. Started in the background around one test run and killed after it; like
# the deadline timer it polls the script's pid, so that it ends with the script. With a fourth argument, `stopped`
# (a11y_run), it writes <flag> only when it did stop an xcodebuild: a limit reached while ui_test_run stops the test
# daemon, after xcodebuild ended on its own, is no stall of the run.
behavior_watchdog() {
  local log="$1" limit="$2" flag="$3" only_stopped="${4:-}" lines count=none since=$SECONDS
  while kill -0 $$ 2> /dev/null; do
    lines="$(grep -vc "\[MT\]" "$log" 2> /dev/null || true)"
    if [ "$lines" != "$count" ]; then
      count="$lines" since=$SECONDS
    elif [ $((SECONDS - since)) -ge "$limit" ]; then
      if [ -n "$only_stopped" ]; then
        if pkill -P $$ -x xcodebuild 2> /dev/null; then echo "$((SECONDS - since))" > "$flag"; fi
        return 0
      fi
      echo "$((SECONDS - since))" > "$flag"
      pkill -P $$ -x xcodebuild 2> /dev/null || true
      return 0
    fi
    sleep 5
  done
}

# Removes the watchdog's flag file of the current test run, if there is one. `behavior` runs it on the script's exit
# too, so that a run the deadline or an interruption (ui_test_interrupted) ends leaves no file behind.
behavior_remove_stall_flag() {
  if [ -n "${behavior_stall_flag:-}" ]; then
    rm -f "$behavior_stall_flag"
    behavior_stall_flag=""
  fi
}

# Runs the behaviour tests, ui_test_run's arguments, under the watchdog, and prints what the run reported: each
# failure with its message, each skip with its reason, the test cases, the totals of each class and of the run, and
# why a test runner did not start. Returns xcodebuild's status; `behavior_stalled` is the seconds of silence after
# which the watchdog stopped the run, or empty.
behavior_run() {
  local log="$2" watchdog status=0
  behavior_stall_flag="$(mktemp "${TMPDIR:-/tmp}/westron-behavior-stall.XXXXXX")"
  behavior_log="$log"
  behavior_watchdog "$log" "$behavior_stall_limit" "$behavior_stall_flag" &
  watchdog=$!
  ui_test_run "$@" || status=$?
  kill "$watchdog" 2> /dev/null || true
  wait "$watchdog" 2> /dev/null || true
  behavior_stalled="$(cat "$behavior_stall_flag")"
  behavior_remove_stall_flag
  grep -E ": error: |Test skipped|Test Case .*(passed|failed|skipped)|Executed [0-9]+ test|$a11y_runner_failures" \
    "$log" | grep -v "\[MT\]" || true
  if [ -n "$behavior_stalled" ]; then
    local why="stopped the run: its log showed no progress for $behavior_stalled s"
    why+=" (WESTRON_BEHAVIOR_STALL_LIMIT=$behavior_stall_limit)"
    echo "check.sh: behavior: $why; log: $log" >&2
    printf '\ncheck.sh: behavior: %s\n' "$why" >> "$log"
    behavior_stop_macos_apps
  fi
  return "$status"
}

# What a failed run in <log> leaves to do; <stalled> is non-empty when the watchdog stopped it. Prints one line:
#   retry [<test>,…]  run once more every test of the selection but these, the ones that passed or skipped
#                     themselves (Class/method). Only when no test failed on its own and something infrastructural
#                     explains the failure: the run stalled (the test it hit had not finished, and is retried, as an
#                     audit entry a stall hit is), the test runner failed to start (a11y_runner_failures), or a test's
#                     every failure is XCTest's "Failed to terminate" of the catalog, which preceded the stall on CI
#                     (run 44863177076) and which the audit classifies as infrastructure;
#   fail <reason>     anything else: a test that failed on its own, that is one with an error line of its own other
#                     than "Failed to terminate" (an assertion, a crash XCTest attributes to it) or a `Test Case …
#                     failed` line with no such error, or a failure nothing explains, such as a stall after every
#                     test had finished.
# Only those two kinds of line tell a test's failure. A test that never finished, because the run stalled or the test
# runner died under it and xcodebuild reported that with neither line for the test, is run again when the run is
# retried, as the audit does for an entry it did not finish.
behavior_plan() {
  local log="$1" stalled="$2"
  awk -v stalled="$stalled" -v runner_failures="$a11y_runner_failures" '
    # "Class/method" from "-[CatalogUITests.Class method]" in the line.
    function test_name(  rest) {
      rest = substr($0, index($0, "-[CatalogUITests.") + 17)
      rest = substr(rest, 1, index(rest, "]") - 1)
      sub(/ /, "/", rest)
      return rest
    }
    /\[MT\]/ { next }
    /^Test Case .* (passed|skipped) \(/ { done[test_name()] = 1; next }
    /^Test Case .* failed \(/ { failed[test_name()] = 1; next }
    /: error: -\[CatalogUITests\./ {
      if (index($0, "] : Failed to terminate ")) infrastructure[test_name()] = 1
      else own[test_name()] = 1
      next
    }
    $0 ~ runner_failures { runner = 1 }
    /^Test Suite .Selected tests. (passed|failed) at / { finished = 1 }
    END {
      for (t in failed) if (!(t in infrastructure)) own[t] = 1
      for (t in own) list = list (list == "" ? "" : ", ") t
      if (list != "") { print "fail a test failed on its own: " list; exit }
      for (t in infrastructure) retried = 1
      if (finished && !retried) {
        print (stalled != "" ? "fail every test had finished when the run stalled" \
          : "fail every test finished, and no failure of a test explains it")
        exit
      }
      if (stalled == "" && !runner && !retried) { print "fail no failure of a test explains it"; exit }
      for (t in done) skip = skip (skip == "" ? "" : ",") t
      print "retry " skip
    }' "$log"
}

# How long, in seconds, a retry of <count> tests would take, judged from the first run in <log>: 90 s to start
# xcodebuild and the test runner, as for the audit (a11y_retry_estimate), then for each test the mean time of the tests
# the first run finished with a margin of 25 %, or 30 s when none finished (on CI, run 44863177076, iOS, the six that
# finished took 8.7–24.7 s, mean 15.7).
behavior_retry_estimate() {
  local log="$1" count="$2"
  awk -v count="$count" '
    /^Test Case .* (passed|skipped) \(/ && match($0, /\(([0-9.]+) seconds\)/) {
      finished++
      seconds += substr($0, RSTART + 1, RLENGTH - 10)
    }
    END {
      per = finished > 0 ? seconds / finished * 1.25 : 30
      printf "%d\n", 90 + count * per
    }' "$log"
}

# The Mac's keyboard input source (#154): tools/apple/input-source.swift, compiled once into .build/tools, again when
# it changes, run with <arguments>. It is compiled under another name and moved into place, so that a compile cut
# short (an INT) leaves no partial binary that would pass for a built one. A compile that fails returns 70, which no
# run of the tool returns (it exits 0, 1, 2 or 3), so that a caller tells a broken tool from a source it cannot read.
input_source_build_failed=70
input_source() {
  local source=tools/apple/input-source.swift binary=.build/tools/input-source
  if [ ! -x "$binary" ] || [ "$source" -nt "$binary" ]; then
    mkdir -p .build/tools
    rm -f "$binary.partial"
    if ! xcrun --sdk macosx swiftc -O -o "$binary.partial" "$source" >&2; then
      rm -f "$binary.partial"
      return "$input_source_build_failed"
    fi
    mv -f "$binary.partial" "$binary"
  fi
  "$binary" "$@"
}

# Whether the system's current input source becomes <id> within about 3 s, asked of a new process each time.
input_source_becomes() {
  local tries=0
  while [ "$(input_source current 2> /dev/null || true)" != "$1" ]; do
    tries=$((tries + 1))
    [ "$tries" -lt 10 ] || return 1
    sleep 0.3
  done
}

# XCTest on macOS types a character with the key that makes it in the current keyboard layout: under one with no
# Latin letters (Russian), typeText of Latin text delivers only its spaces and ⌘E reaches no shortcut, while Return
# works (#154). So when the current source cannot type Latin text, behavior on macOS selects an enabled one that can
# (input-source.swift: the last ASCII-capable layout used, else the first enabled), under the screen's lock, and the
# person's own again when the script exits, normally, failed, at the deadline or on INT or TERM, before the lock is
# released, so that a run waiting for the screen does not take the switched source for the person's. A SIGKILL leaves
# it switched, and so does a selection that does not take, which it says. It selects among the enabled sources only,
# and changes no setting but the current source; with none enabled, or when the selection does not take, it says so
# and the tests that type skip themselves
# (CatalogUITests/KeyboardInputSource.swift). When input-source.swift does not compile it fails, returning 1, rather
# than letting those tests skip themselves under a layout that cannot type Latin text.
behavior_input_source=""
behavior_select_input_source() {
  local current target status=0 exit_trap
  current="$(input_source current)" || status=$?
  if [ "$status" -eq "$input_source_build_failed" ]; then
    echo "check.sh: behavior: tools/apple/input-source.swift does not compile (above), so the keyboard input source" \
      "cannot be read or selected" >&2
    return 1
  elif [ "$status" -ne 0 ]; then
    echo "check.sh: behavior: cannot read the keyboard input source; the tests that type Latin text skip themselves" \
      "if it cannot type it" >&2
    return 0
  fi
  target="$(input_source ascii 2> /dev/null)" || status=$?
  if [ "$status" -eq 3 ]; then
    echo "check.sh: behavior: the keyboard input source $current cannot type Latin text and no ASCII-capable one is" \
      "enabled, so the tests that type it skip themselves; to run them, add ABC or U.S. in System Settings >" \
      "Keyboard > Input Sources" >&2
    return 0
  elif [ "$status" -ne 0 ]; then
    echo "check.sh: behavior: cannot tell which input source types Latin text; the tests that type it skip" \
      "themselves if $current cannot" >&2
    return 0
  fi
  if [ "$target" = "$current" ]; then
    echo "== behavior: the keyboard input source $current types Latin text; left as it is"
    return 0
  fi
  # The way back first, then the switch: a signal between them restores what is already current.
  behavior_input_source="$current"
  exit_trap="$(trap -p EXIT)"
  if [ -n "$exit_trap" ]; then
    eval "set -- $exit_trap"
    trap 'behavior_restore_input_source
'"$3" EXIT
  else
    trap behavior_restore_input_source EXIT
  fi
  # Trapped, INT and TERM end the script through its EXIT trap; ui_test_run sets them again after its own.
  trap 'exit 130' INT
  trap 'exit 143' TERM
  input_source select "$target" || true
  if input_source_becomes "$target"; then
    echo "== behavior: keyboard input source: selected $target for the run in place of $current, which is selected" \
      "again when it ends"
  else
    echo "check.sh: behavior: selecting the keyboard input source $target in place of $current did not take; the" \
      "tests that type Latin text skip themselves" >&2
  fi
}

# Selects the person's input source again, the one behavior_select_input_source replaced, and says so; once. It runs
# in the EXIT trap, where a second INT or TERM would end the trap at once, before the restore and the lock's release
# after it (measured: a Ctrl-C during the restore left the lock to be taken over), so it ignores them, and USR1 too,
# which the deadline sends (deadline_timer) and whose trap would exit from inside this one the same way: it takes
# about a second, 3 at most.
behavior_restore_input_source() {
  local saved="$behavior_input_source" now
  [ -n "$saved" ] || return 0
  trap '' INT TERM USR1
  behavior_input_source=""
  input_source select "$saved" || true
  if input_source_becomes "$saved"; then
    echo "== behavior: keyboard input source: $saved selected again"
  else
    now="$(input_source current 2> /dev/null || true)"
    echo "check.sh: behavior: could not select the keyboard input source $saved again (the current one is" \
      "${now:-unknown}); select it in the input menu of the menu bar" >&2
  fi
}

behavior() {
  local platform=ios destination udid="" test status=0 list=""
  case "${1:-}" in ios | macos) platform="$1"; shift ;; esac
  if [ "${1:-}" = --list ]; then list=1; shift; fi
  # A class the reader cannot tell (behavior_test_counts) stops the run, so that it does not fall out of it unseen.
  behavior_test_counts > /dev/null || return 2
  local only=() selection="" shard=""
  for test in "$@"; do
    if [[ " ${behavior_tests[*]} " != *" $test "* ]]; then
      echo "check.sh: behavior: no test class \"$test\"; the classes: ${behavior_tests[*]}" >&2
      return 2
    fi
    selection+="-$test"
  done
  [ $# -gt 0 ] || set -- "${behavior_tests[@]}"
  # WESTRON_BEHAVIOR_SHARD=<i>/<n> keeps the i-th of n shards of those classes (behavior_shard).
  if [ -n "${WESTRON_BEHAVIOR_SHARD:-}" ]; then
    if ! [[ "$WESTRON_BEHAVIOR_SHARD" =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ ]] \
      || [ "${BASH_REMATCH[1]}" -gt "${BASH_REMATCH[2]}" ]; then
      echo "check.sh: behavior: WESTRON_BEHAVIOR_SHARD=\"$WESTRON_BEHAVIOR_SHARD\": expected <i>/<n>, 1 ≤ i ≤ n" >&2
      return 2
    fi
    local of="${BASH_REMATCH[2]}" index="${BASH_REMATCH[1]}" kept=()
    while read -r test; do kept+=("$test"); done < <(behavior_test_counts \
      | awk -v selected=" $* " 'index(selected, " " $1 " ")' | behavior_shard "$index" "$of")
    if [ ${#kept[@]} -eq 0 ]; then
      echo "check.sh: behavior: WESTRON_BEHAVIOR_SHARD=$WESTRON_BEHAVIOR_SHARD keeps no class of $*" >&2
      return 2
    fi
    set -- "${kept[@]}"
    shard="-shard${index}of$of"
  fi
  # --list prints the classes the run would take, one a line, and runs nothing.
  if [ -n "$list" ]; then
    printf '%s\n' "$@"
    return 0
  fi
  for test in "$@"; do only+=("-only-testing:CatalogUITests/$test"); done
  if ! [[ "$behavior_stall_limit" =~ ^[1-9][0-9]*$ ]]; then
    echo "check.sh: behavior: WESTRON_BEHAVIOR_STALL_LIMIT=\"$behavior_stall_limit\": expected whole seconds" >&2
    return 2
  fi
  local name="behavior-$platform$selection$shard"
  local log=".build/logs/$name.log" results=".build/xcode/results/$name.xcresult"
  mkdir -p .build/logs .build/xcode/results
  # An earlier run's retry would pass for this one's (CI uploads the logs when there is a retry's).
  rm -rf ".build/logs/$name-retry.log" ".build/xcode/results/$name-retry.xcresult"
  behavior_log="$log" behavior_platform="$platform" behavior_udid="" behavior_stall_flag=""
  trap behavior_remove_stall_flag EXIT
  if [ -n "${WESTRON_BEHAVIOR_DEADLINE:-}" ]; then
    if ! [[ "$WESTRON_BEHAVIOR_DEADLINE" =~ ^[1-9][0-9]*$ ]]; then
      echo "check.sh: behavior: WESTRON_BEHAVIOR_DEADLINE=\"$WESTRON_BEHAVIOR_DEADLINE\": expected whole minutes" >&2
      return 2
    fi
    : > "$log"
    trap behavior_at_deadline USR1
    deadline_timer $((WESTRON_BEHAVIOR_DEADLINE * 60)) &
  fi
  ui_test_destination "$platform" || return 1
  behavior_udid="$udid"
  echo "== behavior: $destination${selection:+ (${selection#-})}${shard:+, shard $WESTRON_BEHAVIOR_SHARD: $*}"
  # The test runs, the first and a retry alike, use only what this build produced.
  ui_test_build "$destination" ".build/logs/$name-build.log" "behavior" "$platform" || return 1
  ui_test_lock "$udid" || return 1
  if [ "$platform" = macos ]; then behavior_select_input_source || return 1; fi
  behavior_run test-without-building "$log" "$results" "$destination" "$udid" "${only[@]}" || status=$?
  [ "$status" -ne 0 ] || return 0

  # The run failed. What has not passed runs once more only when infrastructure explains the failure (behavior_plan).
  local plan skipped skip=() count=0 estimate why retry_log retry_results
  plan="$(behavior_plan "$log" "$behavior_stalled")"
  if [ "${plan%% *}" != retry ]; then
    echo "check.sh: behavior: not retried: ${plan#fail }" >&2
    echo "check.sh: behaviour UI tests failed ($platform), log: $log, result: $results" >&2
    return 1
  fi
  skipped="${plan#retry}"
  skipped="${skipped# }"
  for test in ${skipped//,/ }; do skip+=("-skip-testing:CatalogUITests/$test"); done
  # The tests left, counted in the classes' sources, for the estimate alone: the retry itself names what to skip.
  local counts
  counts="$(behavior_test_counts)"
  for test in "$@"; do count=$((count + $(awk -v class="$test" '$1 == class { print $2 }' <<< "$counts"))); done
  count=$((count - ${#skip[@]}))
  [ "$count" -gt 0 ] || count=1
  if [ -n "$behavior_stalled" ]; then
    why="stopped after $behavior_stalled s with no progress"
  elif grep -qE "$a11y_runner_failures" "$log"; then
    why="failed for infrastructure: the test runner did not start"
  else
    why="failed for infrastructure: XCTest failed to terminate the catalog"
  fi
  # Only if the retry can finish before the deadline, when one is set: past it the retry would only be stopped.
  if [ -n "${WESTRON_BEHAVIOR_DEADLINE:-}" ]; then
    estimate="$(behavior_retry_estimate "$log" "$count")"
    if [ $((SECONDS + estimate)) -gt $((WESTRON_BEHAVIOR_DEADLINE * 60)) ]; then
      echo "check.sh: behavior: the run $why, not retried: $((SECONDS / 60)) min $((SECONDS % 60)) s have gone" \
        "and a retry of $count tests would take about $((estimate / 60)) min $((estimate % 60)) s more, past the" \
        "deadline of $WESTRON_BEHAVIOR_DEADLINE min (WESTRON_BEHAVIOR_DEADLINE)" >&2
      echo "check.sh: behaviour UI tests failed ($platform), log: $log, result: $results" >&2
      return 1
    fi
  fi
  echo "behavior: retrying $count tests that have not passed: the first run $why; its output is above (log: $log)"
  if [ -n "${GITHUB_ACTIONS:-}" ]; then
    echo "::warning title=Behaviour UI tests retried::$platform: the first run $why, so the $count tests that had" \
      "not passed ran once more. The first run's output is in this step's; its log is uploaded as the" \
      "behavior-retried-$platform$shard artifact."
  fi
  retry_log=".build/logs/$name-retry.log" retry_results=".build/xcode/results/$name-retry.xcresult"
  # The simulator may have died with the run; it is found, and booted again if need be.
  if [ "$platform" = ios ]; then
    udid="$(westron_simulator_udid "${WESTRON_SIM_DEVICE:-iPhone 17}")" || return 1
    destination="id=$udid" behavior_udid="$udid"
    ui_test_lock "$udid" || return 1
  fi
  if ! behavior_run test-without-building "$retry_log" "$retry_results" "$destination" "$udid" "${only[@]}" \
    ${skip[@]+"${skip[@]}"}; then
    echo "check.sh: behavior: failed again on its retry, log: $retry_log, result: $retry_results" >&2
    echo "check.sh: behaviour UI tests failed ($platform), the first run's log: $log, result: $results" >&2
    return 1
  fi
  echo "behavior: passed after a retry; the first run's log: $log"
}

format() {
  swift format lint --strict --recursive --parallel "${swift_sources[@]}"
}

fix_format() {
  swift format format --in-place --recursive --parallel "${swift_sources[@]}"
}

case "${1:-}" in
  package) package ;;
  package-ios) package_ios ;;
  platforms) platforms ;;
  catalog) catalog ;;
  a11y) shift; a11y "$@" ;;
  behavior) shift; behavior "$@" ;;
  format) format ;;
  fix-format) fix_format ;;
  all) format; package; package_ios; platforms; catalog ;;
  *) sed -n '2,/^set -euo pipefail/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
