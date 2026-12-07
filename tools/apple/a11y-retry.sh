# shellcheck shell=bash
# Loaded with `source` by tools/apple/check.sh: the parts of the accessibility audit's retry (a11y) that a test runs
# with no simulator and no Xcode (tools/apple/a11y-retry-test.sh, step a11y-retry of tools/check.sh): the xcodebuild
# lines that tell a test runner that did not start, what a failed run leaves to do, how long its retry would take, the
# restart of the simulator before it, and `bounded`, the time limit the restart and stop_test_daemon run their
# commands under. Loading it only defines them. Plain bash 3.2 and awk; the restart calls xcrun and pkill.

# xcodebuild's lines for a test runner that did not start (a11y_plan), printed with a run's output. behavior_plan
# reads them too.
a11y_runner_failures="Failed to install or launch the test runner|Early unexpected exit"
a11y_runner_failures+="|The test runner failed to initialize for UI testing"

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

# Restarts the simulator <udid>, shut down and booted again, within WESTRON_SIM_RESTART_LIMIT seconds (default 340) in
# all; returns 1, saying why, when it is not booted again by then. The audit runs it after a test run that failed,
# before the next run on the simulator (a11y): on CI a run that failed for infrastructure left the simulator wedged,
# and every later test of the same xcodebuild run failed in its first entry, "Failed to get background assertion for
# target app with pid <pid>: Timed out while acquiring background assertion." (run 46328355674, 2026-11-30, #153).
# A shutdown ends every process of the simulator, the stuck ones among them; the apps stay installed.
#
# On CI, from 2026-11-30 to 12-04, 19 of 26 restarts took 59–231 s and 7 reached the limit of 300 s that held then
# (run 46442648911), and the retry after each of those 7 never ran; nothing told whether the shutdown or the boot had
# hung. So each phase prints its time, and on a CI runner (GITHUB_ACTIONS set) a phase has a limit of its own, and the
# first that runs out of it is recovered once, by the stronger means, rather than ending the restart: every simulator
# is shut down (`simctl shutdown all`, at most restart_all_limit seconds, 10), CoreSimulatorService is ended
# (simulator_service_stop), which launchd starts afresh at the next simctl call, and the simulator boots again with the
# time left. Only a phase that ran out of time is recovered: a shutdown that fails rather than hangs (a simulator
# already shut down, one that died with the run) goes on to the boot, which says what counts, and a boot that fails
# rather than hangs fails the restart, saying so. The phases on CI:
#   - the shutdown has restart_shutdown_limit seconds (120), and after a hung one the boot has 340 - 120 - 10 = 210 s;
#   - the boot (`simctl bootstatus -b`: it boots the simulator and waits until it has booted) has the time left less
#     restart_recovery_reserve seconds (40), 300 s less the shutdown's time, as much as before the recovery came;
#     a boot that hangs leaves 10 s for the shutdown of every simulator and about 30 s to boot afresh, a last chance
#     that may well be too short on the runner.
# The limit is held to 340 s by a nightly leg's time (a11y_retry_budget in check.sh has the sum). The stronger means
# reaches every simulator of the Mac's user, other runs' and other projects' and a person's own Simulator, so it runs
# only on a CI runner, which runs one job at a time; on a Mac a phase that hangs fails the restart, as before, with a
# line saying that the recovery is CI's alone, and the shutdown and the boot share the whole limit, as before.
restart_shutdown_limit=120 restart_all_limit=10 restart_recovery_reserve=40
restart_simulator() {
  local udid="$1" limit="${WESTRON_SIM_RESTART_LIMIT:-340}" started=$SECONDS status=0 phase_limit left why_not=""
  if [ -z "${GITHUB_ACTIONS:-}" ]; then
    why_not="the recovery runs only on a CI runner (GITHUB_ACTIONS): it would shut down every simulator on this Mac"
    why_not+=" and end CoreSimulatorService under other runs"
  fi
  echo "== restarting the simulator $udid"
  phase_limit="$limit"
  if [ -z "$why_not" ]; then phase_limit="$(restart_least "$restart_shutdown_limit" "$limit")"; fi
  restart_phase shutdown "$phase_limit" xcrun simctl shutdown "$udid" || status=$?
  # A shutdown that failed without hanging: the boot says what counts.
  [ "$status" -eq 124 ] || status=0
  while :; do
    if [ "$status" -eq 124 ]; then
      restart_recover "$udid" "$why_not" "$((limit - (SECONDS - started)))" || break
      why_not="recovered once already"
    fi
    left=$((limit - (SECONDS - started))) status=0
    phase_limit="$left"
    if [ -z "$why_not" ]; then
      if [ "$left" -gt "$restart_recovery_reserve" ]; then
        phase_limit=$((left - restart_recovery_reserve))
      else
        why_not="no time left for a recovery after the boot"
      fi
    fi
    restart_phase boot "$phase_limit" xcrun simctl bootstatus "$udid" -b || status=$?
    [ "$status" -eq 124 ] || break
  done
  if [ "$status" -eq 124 ]; then
    echo "check.sh: the simulator $udid did not restart within $limit s (WESTRON_SIM_RESTART_LIMIT)" >&2
    return 1
  elif [ "$status" -ne 0 ]; then
    echo "check.sh: the simulator $udid did not restart: its boot failed with status $status" >&2
    return 1
  fi
  echo "== the simulator $udid restarted in $((SECONDS - started)) s"
}

# The smaller of two numbers.
restart_least() { if [ "$1" -lt "$2" ]; then echo "$1"; else echo "$2"; fi; }

# Runs <command…> as the restart's phase <name>, bounded by <limit> seconds, prints how long it took or that it hung,
# and returns its status, 124 for a hang. With no time left it runs nothing and counts as one.
restart_phase() {
  local name="$1" limit="$2" started=$SECONDS status=0
  shift 2
  if [ "$limit" -le 0 ]; then
    echo "check.sh: restart: no time left for the $name (WESTRON_SIM_RESTART_LIMIT)" >&2
    return 124
  fi
  bounded "$limit" "$@" || status=$?
  if [ "$status" -eq 124 ]; then
    echo "check.sh: restart: the $name did not end within $limit s" >&2
  elif [ "$status" -ne 0 ]; then
    echo "== restart: the $name failed with status $status in $((SECONDS - started)) s"
  else
    echo "== restart: the $name took $((SECONDS - started)) s"
  fi
  return "$status"
}

# The stronger means of restart_simulator for the simulator <udid>, with <left> seconds of its limit: every simulator
# shut down, then CoreSimulatorService ended; the boot after it says whether it worked. Returns 1, running nothing,
# when <why not> is set (not a CI runner, or recovered once already) or no time is left, and ends no service when the
# shutdown of every simulator left no time to boot.
restart_recover() {
  local udid="$1" why_not="$2" left="$3" started=$SECONDS
  if [ -n "$why_not" ]; then
    echo "check.sh: restart: not recovered: $why_not" >&2
    return 1
  fi
  if [ "$left" -le 0 ]; then
    echo "check.sh: restart: not recovered: no time left (WESTRON_SIM_RESTART_LIMIT)" >&2
    return 1
  fi
  echo "check.sh: restart: recovering the simulator $udid: every simulator shut down, CoreSimulatorService ended" >&2
  restart_phase "shutdown of every simulator" "$(restart_least "$restart_all_limit" "$left")" \
    xcrun simctl shutdown all || true
  if [ $((left - (SECONDS - started))) -le 0 ]; then
    echo "check.sh: restart: no time left to boot; CoreSimulatorService is not ended (WESTRON_SIM_RESTART_LIMIT)" >&2
    return 1
  fi
  simulator_service_stop
}

# Ends CoreSimulatorService, the Mac's side of every simulator; launchd starts it again for the next simctl call.
simulator_service_stop() {
  if pkill -KILL -x com.apple.CoreSimulator.CoreSimulatorService 2> /dev/null; then
    echo "== restart: CoreSimulatorService ended"
  else
    echo "== restart: CoreSimulatorService was not running"
  fi
}

# What a failed run of the audit test <test> leaves to do, from <log>. Prints one line:
#   pass            the test passed;
#   retry <ids>     the entries to audit once more: the ones the run did not finish, or that failed for infrastructure
#                   alone. Only after a run whose test started (it printed its `entries` line) and whose every failure
#                   the test classified: XCTest's own `error: -[… <test>]` lines are counted against the test's
#                   `failure …` lines, so a lost line cannot turn a finding into an unfinished entry;
#   retry *         all of the test's entries: the test runner failed to start, so nothing was audited. Told by
#                   xcodebuild's message, with no failure of the test and no `entries` line: "Failed to install or
#                   launch the test runner" (seen once on CI, "Mach error -308 - (ipc/mig) server died"), "Early
#                   unexpected exit, operation never finished bootstrapping" (CI run 44444325775,
#                   testAccessibilityDynamicType 2/4: "The test runner crashed while preparing to run tests:
#                   CatalogUITests-Runner at -[XCTWaiter(StallHandling) handleStalledWait:]", 3.5 minutes after
#                   "Running tests...", with no test case started), or "The test runner failed to initialize for UI
#                   testing. (Underlying Error: Timed out waiting for AX loaded notification)" (CI runs 46509379134
#                   and 46730947369, 3–4 minutes after the test began), or by the line a11y_run adds when it
#                   stopped a run that made no progress (a stall after the test started leaves its unfinished entries,
#                   above);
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
    index($0, "The test runner failed to initialize for UI testing") { runner = 1 }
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

# How many entries a run audits with WESTRON_ENTRY=<entries> and WESTRON_ENTRY_SHARD=<shard> (either may be empty):
# the ids in <entries>, and of them every n-th from the i-th for a shard i/n (CatalogShard: the entries are taken in
# registry order, which changes which ones, not how many). Prints nothing when it cannot tell: with no <entries> the
# run audits the whole catalog, or a shard of it, whose size only the catalog knows; a malformed <shard>, which fails
# the test anyway.
a11y_entry_count() {
  local entries="$1" shard="$2" count i n
  [ -n "$entries" ] || return 0
  count="$(awk -F, '{ for (k = 1; k <= NF; k++) if ($k != "") c++ } END { print c + 0 }' <<< "$entries")"
  if [ -n "$shard" ]; then
    [[ "$shard" =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ ]] || return 0
    i="${BASH_REMATCH[1]}" n="${BASH_REMATCH[2]}"
    [ "$i" -le "$n" ] || return 0
    if [ "$count" -ge "$i" ]; then count=$(((count - i) / n + 1)); else count=0; fi
  fi
  echo "$count"
}

# How long, in seconds, a retry of the whole of <test> would take when its test runner did not start (a11y_plan's
# `retry *`), from <log>, the first run's <entries> and <shard> (WESTRON_ENTRY, WESTRON_ENTRY_SHARD) and the retry
# <budget> in seconds. Nothing was audited, so nothing in the log times an entry: with the leg's entry count known
# (a11y_entry_count), a11y_retry_estimate for that many, 90 s and then the time per entry it takes when no entry
# finished (90, 130 or 38 s by the test); a pull request's leg of 3 entries, given by its own list with no shard
# since 2026-12-07 (tools/apple/audit-scope.sh --legs), so its count is the list's length, comes to 3.4–8 minutes.
# Unknown, as on a nightly leg, which shards the whole catalog: half the budget, so that a whole test is retried only
# in the budget's first half. Until 2026-12-05 every whole test was estimated so, and a pull request's leg of 3
# entries, whose runner crashed while bootstrapping 37 minutes in, was refused a retry of "about 25 min" (run
# 47061167790).
a11y_whole_retry_estimate() {
  local log="$1" test="$2" entries="$3" shard="$4" budget="$5" count
  count="$(a11y_entry_count "$entries" "$shard")"
  if [ -z "$count" ]; then
    echo $((budget / 2))
    return 0
  fi
  a11y_retry_estimate "$log" "$test" "$count"
}
