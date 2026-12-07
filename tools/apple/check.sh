#!/usr/bin/env bash
# Checks for the Swift part of westron. CI runs the checks of `all` that a change touches (tools/apple/ci-scope.sh), and
# a11y and behavior in jobs of their own; the agent's Stop hook runs format, package, platforms, catalog and docs, each
# only when the changes touch what it checks.
#
#   tools/apple/check.sh package     swift build --build-tests + swift test (macOS), locally in three processes side by
#                                    side, on CI and with WESTRON_PACKAGE_SHARDS=1 in one (package_tests), swift
#                                    package westron-lint, and a type-check of tools/apple/input-source.swift;
#                                    WESTRON_PACKAGE_SKIP=WestronUITests, which only the local gate sets, leaves out that
#                                    test target off CI (package_skip)
#   tools/apple/check.sh package-ios the package's unit tests on the iOS simulator (iPhone 17 or $WESTRON_SIM_DEVICE)
#   tools/apple/check.sh platforms   compile the package for iOS and watchOS
#   tools/apple/check.sh catalog     build the catalog and UI tests for the iOS simulator and macOS
#   tools/apple/check.sh docs        the DocC documentation of WestronUI, WestronContract and WestronTokens, with
#                                    --warnings-as-errors, each module's coverage printed, merged and transformed for
#                                    static hosting into .build/docs/swift/ (WESTRON_DOCS_BASE_PATH, default
#                                    westron/swift; decisions/0021, point 2.5)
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
#   tools/apple/check.sh all         everything except fix-format, a11y and behavior (package-ios and docs included)
#   tools/apple/check.sh forget      forget every remembered pass (below)
#
# package-ios, a11y and behavior queue for the iOS simulator, and on macOS for the Mac's screen, while another run
# anywhere on this Mac uses it: they say whom they wait for and wait, at most WESTRON_LOCK_TIMEOUT seconds (default
# 5400; tools/apple/lock.sh).
#
# A pass is remembered (tools/apple/check-cache.sh): a check that passed in any worktree of this repository on this
# Mac, over the same files, with the same arguments, toolchain and WESTRON_* settings, is not run again; one line says
# when and where it passed. Not on CI. WESTRON_CHECK_CACHE=0 runs it anyway; `all` uses its parts' records.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"
# shellcheck source=tools/apple/xcode-env.sh
source tools/apple/xcode-env.sh
# shellcheck source=tools/apple/lock.sh
source tools/apple/lock.sh
# The audit's retry machinery, apart so that tools/apple/a11y-retry-test.sh can load it: a11y_plan,
# a11y_retry_estimate, restart_simulator, bounded and what they use.
# shellcheck source=tools/apple/a11y-retry.sh
source tools/apple/a11y-retry.sh
# The record of passes: check_cache_run, check_cache_forget.
# shellcheck source=tools/apple/check-cache.sh
source tools/apple/check-cache.sh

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

# The package's macOS unit tests, run by `package` after `swift build --build-tests`, in one `swift test` process or
# in three side by side (decisions/0008, note of 2026-12-05). Every suite of WestronUITests is @MainActor, so in one
# process they run one after another: 129 s on this Mac (2026-12-05, an M-series Mac with 14 cores), of which 99 s
# were TextFieldGlyphTests and 64 s of those its sweep of every icon, aGlyphStaysInItsRoom. In three they took 60 s.
# The sweep then laid each case out in one window instead of 26 (#264): about 17 s.
#
# The shards are a partition by first match: package_shard_patterns holds n-1 regexes; shard i < n runs the tests
# that match the i-th (`--filter`) and none of those before it (`--skip`), and shard n the tests that match none of
# them. So every test falls in exactly one shard whatever the regexes say, a new test or suite included (in the last
# shard when no regex names it), and a regex that names nothing leaves its shard empty, nothing lost. As a check of
# the whole, `swift test list` runs beside them, and the ids of the tests the shards ran, Swift Testing's from their
# xUnit reports (`--xunit-output`, a skipped test included) and XCTest's from their logs (package_ran_ids), must be the
# ids it lists, each once; otherwise the check fails, with the difference. The regexes
# match a test's id, `<Target>.<Suite>/<function>(<labels>)`; a regex that matches a suite's id takes all its tests.
# The shards are about even: the sweep with the snapshot tests, the rest of TextFieldGlyphTests, then the rest.
package_shard_patterns=(
  '^WestronUITests\.TextFieldGlyphTests/aGlyphStaysInItsRoom\(|^WestronSnapshotTests\.'
  '^WestronUITests\.TextFieldGlyphTests/'
)
#
# Shards or one process: one on CI (GITHUB_ACTIONS or CI set), whose runner is a virtual M1 with 3 cores and 7 GB
# (decisions/0008), where three test processes and their renderers would share three cores with tests that wait on
# the clock; one on a Mac with fewer than 8 logical CPUs; three otherwise. WESTRON_PACKAGE_SHARDS=1 or 3 sets it.
# The shards run with `swift test --skip-build`: SwiftPM's lock on .build makes a second `swift test` in the same
# checkout wait for the first ("Another instance of SwiftPM … is already running"), --skip-build included, and SwiftPM
# has no supported way around it but a .build of each, which would build three times. So the shards and the listing
# pass SwiftPM's hidden --ignore-lock: with --skip-build they build nothing and only read the products the build before
# them wrote. Such a process still takes the lock when it is free and holds it until it ends, it only does not wait
# for it (measured: a shard without the flag, started with them, waited 25 s for one that had it). So another SwiftPM
# command in this checkout waits for the first of them to start, until that one ends, and then no longer, while it
# would have waited for one `swift test` to its end. A SwiftPM that drops the flag fails the check on an unknown
# option. Two `package` runs in one checkout would then overlap, the second's build under the first's tests and both
# writing the same logs, so `package` takes a lock of its own on the checkout for its build and tests (package_lock):
# a second run says whom it waits for and waits, as for the simulator, but on this checkout alone.
# Running side by side is safe for these tests: each process has its own windows, fonts and defaults, the clicks and
# keys of the hit area, shortcut and fold tests go to their own window (`sendEvent`, `performKeyEquivalent`), not
# through the screen, and no test of a process can become key on the screen (TextFieldLineTests says so); every suite
# passed alone in a process of its own (2026-12-05).
package_test_shards() {
  local shards cpus
  case "${WESTRON_PACKAGE_SHARDS:-}" in
    1 | 3) shards="$WESTRON_PACKAGE_SHARDS" ;;
    "")
      cpus="$(sysctl -n hw.ncpu 2> /dev/null || echo 1)"
      if [ -n "${GITHUB_ACTIONS:-}${CI:-}" ] || [ "$cpus" -lt 8 ]; then shards=1; else shards=3; fi
      ;;
    *)
      echo "check.sh: package: WESTRON_PACKAGE_SHARDS=\"$WESTRON_PACKAGE_SHARDS\": expected 1 or 3" >&2
      return 2
      ;;
  esac
  echo "$shards"
}

# The local gate's skip (decisions/0008, note of 2026-12-05): WESTRON_PACKAGE_SKIP=WestronUITests leaves out that test
# target, 190 of the 247 tests and 114 s of the 129 in one process (2026-12-05). The Stop hook and the test gate
# (.claude/hooks/stop-checks.sh) set it when a change touches package inputs but nothing that target reads: what its
# target graph in Package.swift builds (WestronUI, WestronTokens, WestronContract, its own folder), the contracts and
# the icon registry its tests read at run time, Package.swift, this script and the toolchain. Without it, the default,
# every test runs, and CI (GITHUB_ACTIONS or CI set) runs every test whatever it says. The rest runs in one process,
# about 15 s, and the ids it reports must be the ids `swift test list` lists but the skipped target's. Prints the regex
# of what it leaves out, or nothing; fails on another value.
package_skip() {
  case "${WESTRON_PACKAGE_SKIP:-}" in
    "") ;;
    WestronUITests)
      if [ -n "${GITHUB_ACTIONS:-}${CI:-}" ]; then
        echo "check.sh: package: WESTRON_PACKAGE_SKIP=WestronUITests ignored: CI runs every test" >&2
      else
        echo '^WestronUITests\.'
      fi
      ;;
    *)
      echo "check.sh: package: WESTRON_PACKAGE_SKIP=\"$WESTRON_PACKAGE_SKIP\": expected WestronUITests or nothing" >&2
      return 2
      ;;
  esac
}

# The processes under each <pid>, one a line, found by walking down from it (pgrep -P), not by name: other worktrees run
# the same `swift test` and test runners.
package_descendants() {
  local pid child
  for pid in "$@"; do
    for child in $(pgrep -P "$pid" 2> /dev/null); do
      echo "$child"
      package_descendants "$child"
    done
  done
}

# Ends the shards and the listing on an interruption, each a tree: the subshell, its `swift test`, the `swift-test`
# under that and the test runner (`swiftpm-testing-helper`) under it, which, left alone, would go on running tests and
# showing windows with init as its parent. The tree is stopped first (SIGSTOP), a level at a time until a walk finds no
# process it has not stopped, so that none starts a child between the walk and the kill (swift-test starts a runner
# for each test product, and Swift Testing's after XCTest's); then every process of it gets SIGTERM and SIGCONT, and
# what still runs 5 s later SIGKILL.
package_stop_tree() {
  local tree="" found pid alive="" end
  found="$(printf '%s\n' "$@" | LC_ALL=C sort -u)"
  while [ "$found" != "$tree" ]; do
    tree="$found"
    # shellcheck disable=SC2086 # one pid a word
    kill -STOP $tree 2> /dev/null || true
    found="$({
      printf '%s\n' "$@"
      package_descendants "$@"
    } | LC_ALL=C sort -u)"
  done
  # shellcheck disable=SC2086
  kill -TERM $tree 2> /dev/null || true
  # shellcheck disable=SC2086
  kill -CONT $tree 2> /dev/null || true
  end=$((SECONDS + 5))
  while :; do
    alive=""
    for pid in $tree; do
      case "$(ps -o stat= -p "$pid" 2> /dev/null)" in "" | Z*) ;; *) alive+=" $pid" ;; esac
    done
    if [ -z "$alive" ] || [ "$SECONDS" -ge "$end" ]; then break; fi
    sleep 0.2
  done
  # shellcheck disable=SC2086
  [ -z "$alive" ] || kill -KILL $alive 2> /dev/null || true
}

# The ids of the tests a shard ran, one a line, with "/" written "." (swift test list writes either for a nested suite):
# Swift Testing's from its xUnit report <xml>, `<testcase classname="<Target>.<Suite>" name="<function>(<labels>)"`,
# and XCTest's, for which SwiftPM writes a report only with --parallel, from the log <log>, `Test Case
# '-[<Target>.<Class> <method>]' passed` (or failed, or skipped), listed as `<Target>.<Class>/<method>`.
package_ran_ids() {
  {
    LC_ALL=C sed -nE 's/.*<testcase classname="([^"]*)" name="([^"]*)".*/\1.\2/p' "$1" 2> /dev/null || true
    LC_ALL=C sed -nE "s/^Test Case '-\[([^ ]+) ([^]]+)\]' (passed|failed|skipped) .*/\1.\2/p" "$2" 2> /dev/null || true
  } | LC_ALL=C sed 's/&lt;/</g; s/&gt;/>/g; s/&quot;/"/g; s/&apos;/'"'"'/g; s/&amp;/\&/g' | tr '/' '.'
}

# <status> of a shard's `swift test` in words: its exit code, and the signal that ended it above 128.
package_exit() {
  local status="$1" signal
  if [ "$status" -gt 128 ] && signal="$(kill -l $((status - 128)) 2> /dev/null)"; then
    echo "exit $status, signal $signal"
  else
    echo "exit $status"
  fi
}

# Runs the macOS tests (above): prints each shard's output in turn, then one line a shard, and fails, naming the shard
# and its log, when any shard failed or the tests do not add up.
package_tests() {
  local shards count i traps skip skipped="" patterns=("${package_shard_patterns[@]}")
  shards="$(package_test_shards)" || return 2
  skip="$(package_skip)" || return 2
  if [ -n "$skip" ]; then
    patterns=()
    skipped="check.sh: package: skipped the tests of WestronUITests: the changes touch nothing that target reads"
    skipped+=" (WESTRON_PACKAGE_SKIP, set by the local gate, .claude/hooks/stop-checks.sh); CI runs them; to run them"
    skipped+=" here: tools/apple/check.sh package"
    echo "$skipped"
  elif [ "$shards" -eq 1 ]; then
    echo "== swift test (one process)"
    swift test --skip-build
    return
  fi
  count=$((${#patterns[@]} + 1))
  local dir=.build/logs pids=() logs=() xunit=() what=() started=$SECONDS args j
  local list_log="$dir/package-tests-list.log" listing=""
  mkdir -p "$dir"
  rm -f "$dir"/package-tests-*
  traps="$(trap -p INT TERM)"
  trap 'package_stop_tree ${pids[@]+"${pids[@]}"} $listing; exit 130' INT
  trap 'package_stop_tree ${pids[@]+"${pids[@]}"} $listing; exit 143' TERM
  # The listing, beside the shards. Each status is written by the subshell, under the script's `set -e` too.
  (
    status=0
    swift test list --skip-build --ignore-lock > "$list_log" 2> "$list_log.err" || status=$?
    echo "$status" > "$list_log.status"
  ) &
  listing=$!
  for ((i = 1; i <= count; i++)); do
    args=()
    if [ "$i" -lt "$count" ]; then
      args+=(--filter "${patterns[i - 1]}")
      what+=("${patterns[i - 1]}")
    elif [ -n "$skip" ]; then
      what+=("every test but WestronUITests'")
    else
      what+=("the rest")
    fi
    for ((j = 1; j < i; j++)); do args+=(--skip "${patterns[j - 1]}"); done
    [ -z "$skip" ] || args+=(--skip "$skip")
    logs+=("$dir/package-tests-${i}of$count.log")
    # Swift Testing writes its report beside the name given, with -swift-testing before the extension, one test
    # product's after another's; XCTest writes none without --parallel, so its tests are read from the log
    # (package_ran_ids).
    xunit+=("$dir/package-tests-${i}of$count-swift-testing.xml")
    (
      status=0
      swift test --skip-build --ignore-lock --xunit-output "$dir/package-tests-${i}of$count.xml" "${args[@]}" \
        > "${logs[i - 1]}" 2>&1 || status=$?
      echo "$status $SECONDS" > "${logs[i - 1]}.status"
    ) &
    pids+=($!)
  done
  if [ "$count" -gt 1 ]; then
    echo "== swift test: $count processes side by side (WESTRON_PACKAGE_SHARDS=1 runs one)"
  else
    echo "== swift test: one process, without WestronUITests"
  fi
  wait "${pids[@]}" "$listing" || true
  trap - INT TERM
  eval "$traps"

  # The logs and reports are read in the C locale, byte by byte (a test's output need not be UTF-8), and a read that
  # fails counts as nothing read, so that no read ends the script under `set -e` without a `check.sh:` line.
  local failed=() tests=0 shard_tests result ended line found
  for ((i = 1; i <= count; i++)); do
    echo "== swift test, shard $i of $count: ${what[i - 1]} (log: ${logs[i - 1]})"
    cat "${logs[i - 1]}" 2> /dev/null || echo "check.sh: package: shard $i of $count wrote no log" >&2
  done
  for ((i = 1; i <= count; i++)); do
    read -r result ended 2> /dev/null < "${logs[i - 1]}.status" || result=1 ended=$SECONDS
    [[ "$result" =~ ^[0-9]+$ ]] || result=1
    [[ "$ended" =~ ^[0-9]+$ ]] || ended=$SECONDS
    package_ran_ids "${xunit[i - 1]}" "${logs[i - 1]}" > "$dir/package-tests-${i}of$count-ran.txt" || true
    shard_tests="$(grep -c '' "$dir/package-tests-${i}of$count-ran.txt" 2> /dev/null)" || shard_tests=0
    tests=$((tests + shard_tests))
    line="shard $i of $count: ${what[i - 1]}: $shard_tests tests, $((ended - started)) s"
    if [ "$result" -ne 0 ]; then
      failed+=("$i")
      echo "check.sh: package: $line, FAILED ($(package_exit "$result")), log: ${logs[i - 1]}" >&2
    else
      echo "check.sh: package: $line, passed"
    fi
  done
  if [ ${#failed[@]} -gt 0 ]; then
    for i in "${failed[@]}"; do
      echo "check.sh: package: the failures of shard $i of $count (${logs[i - 1]}):" >&2
      found="$(LC_ALL=C grep -E '✘|error:' "${logs[i - 1]}" 2> /dev/null | LC_ALL=C grep -v 'Test run with' | head -30)" ||
        true
      if [ -n "$found" ]; then
        echo "$found" >&2
      else
        # No failed test to quote: a test that ended the process (exit(), a crash by a signal) or a runner that did not
        # start. Its exit and the log's end say what happened.
        read -r result ended 2> /dev/null < "${logs[i - 1]}.status" || result=1
        echo "  no failed test in the log; swift test ended with $(package_exit "$result")" >&2
        # An XCTest case that started and never ended took its process with it.
        local xctest_case="^Test Case '-\[([^]]+)\]'"
        LC_ALL=C comm -23 \
          <(LC_ALL=C sed -nE "s/$xctest_case started\.\$/\1/p" "${logs[i - 1]}" 2> /dev/null | LC_ALL=C sort) \
          <(LC_ALL=C sed -nE "s/$xctest_case (passed|failed|skipped) .*/\1/p" "${logs[i - 1]}" 2> /dev/null | LC_ALL=C sort) \
          2> /dev/null | sed 's/^/  started and never ended: /' >&2 || true
        echo "  the log's last lines:" >&2
        LC_ALL=C tail -15 "${logs[i - 1]}" 2> /dev/null | sed 's/^/  | /' >&2 || echo "  (no log)" >&2
      fi
    done
    echo "check.sh: package: the macOS tests failed in shard ${failed[*]} of $count, logs: .build/logs/package-tests-*" >&2
    return 1
  fi
  if [ "$(cat "$list_log.status" 2> /dev/null)" != 0 ]; then
    cat "$list_log.err" >&2
    echo "check.sh: package: swift test list failed, so the shards cannot be checked to add up, log: $list_log.err" >&2
    return 1
  fi
  # Every listed test once, and nothing else: the ids each shard ran (package_ran_ids) against the listing's, but for
  # those the skip leaves out (none by default), a "/" taken for a "." on both sides (a nested suite's id may write
  # either).
  local ran="$dir/package-tests-ran.txt" listed="$dir/package-tests-listed.txt" difference
  for ((i = 1; i <= count; i++)); do
    cat "$dir/package-tests-${i}of$count-ran.txt" 2> /dev/null || true
  done | LC_ALL=C sort > "$ran"
  LC_ALL=C grep . "$list_log" 2> /dev/null | LC_ALL=C grep -vE "${skip:-^\$}" | tr '/' '.' | LC_ALL=C sort > "$listed" ||
    true
  if ! difference="$(diff "$listed" "$ran")"; then
    echo "check.sh: package: the shards did not run every listed test exactly once (< listed and not run, > run" \
      "but not listed or run twice); see package_shard_patterns in tools/apple/check.sh:" >&2
    head -20 <<< "$difference" >&2
    return 1
  fi
  echo "check.sh: package: $tests tests in $count shards, each test swift test list lists${skip:+ but those of WestronUITests}" \
    "run exactly once" \
    "(Swift Testing's xUnit reports and XCTest's lines in the logs, .build/logs/package-tests-*of$count-ran.txt)," \
    "in $((SECONDS - started)) s"
  [ -z "$skipped" ] || echo "$skipped"
  rm -f "$dir"/package-tests-*.status
}

# The lock on this checkout's package build and tests (above): tools/apple/lock.sh's, under a key of its own named by
# the checkout's path, so that runs in other worktrees and the simulator's queue never wait for it. It goes when the
# tests end, or with the script.
package_lock_key() {
  echo "package-tests-$(printf '%s' "$root" | check_cache_hash | cut -c1-16)"
}
package_lock() {
  westron_lock "$(package_lock_key)" "the package's build and tests in $root" || return 1
}

# swift build --build-tests, then the macOS unit tests (package_tests), one run of them in a checkout at a time
# (package_lock). Then the raw-values lint through the root
# package's command plugin, the entry point a product's CI uses (decisions/0019), which nothing else runs: it prints
# "no violations" or fails. Then a type-check of tools/apple/input-source.swift, which only a macOS behaviour run
# compiles otherwise (input_source).
package() {
  package_lock
  swift build --build-tests
  package_tests
  westron_unlock "$(package_lock_key)"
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

# The DocC documentation of the three public modules (decisions/0021, point 2.5), with no package dependency: SwiftPM's
# symbol graphs and the toolchain's `docc`, macOS only (WestronUI imports SwiftUI). No simulator, no screen. Steps:
#   1. `swift package dump-symbol-graph --skip-synthesized-members` (not the members SwiftUI's protocols give every
#      type: 509 pages for WestronUI against 4,147), under this checkout's package lock (package_lock), so that it never
#      rebuilds under the tests of a `package` run, whose shards read the build's products with SwiftPM's lock ignored;
#   2. WestronUI's main graph carries the symbols of the modules it re-exports (`@_exported import`), WestronTokens' and
#      WestronContract's, with no doc comment: a copy of it takes each such symbol's comment from its own module's graph
#      by precise identifier (jq), so that WestronUI's archive documents what its import gives (266 symbols; members
#      with an abstract 23 % without the fill, 73 % with it, 2026-12-06);
#   3. `docc convert --warnings-as-errors` per module, with its catalog when there is one,
#      platforms/apple/Sources/<Module>/<Module>.docc/: a broken symbol link, a missing resource or a malformed doc
#      comment fails it; DocC's coverage summary is printed (point 2.4: printed, no floor); the archives in
#      .build/docs/<Module>.doccarchive;
#   4. `docc merge` of the three into .build/docs/westron.doccarchive, its landing page named "westron";
#   5. `docc process-archive transform-for-static-hosting` into .build/docs/swift/, for the base path
#      WESTRON_DOCS_BASE_PATH (default westron/swift, the project site's, point 4); the transform leaves the root
#      index.html on the base `/`, so it is replaced by a redirect to documentation/, the merged landing page.
# Logs: .build/logs/docs-symbol-graph.log, docs-<Module>.log, docs-merge.log and docs-static.log.
docs_modules=(WestronUI WestronContract WestronTokens)
# docs_step <log> <what> <command...>: runs a step of docs into its log and prints its lines; on a failure its last
# 40 lines and the step and the log's path on stderr, whatever the log holds (an empty one too), and returns 1.
docs_step() {
  local log="$1" what="$2"
  shift 2
  if ! "$@" > "$log" 2>&1; then
    { grep -v '^[[:space:]]*$' "$log" | tail -40 >&2; } || true
    echo "check.sh: docs: $what failed, log: $log" >&2
    return 1
  fi
  grep -v '^[[:space:]]*$' "$log" || true
}
docs() {
  local out=.build/docs logs=.build/logs graphs module catalog log base="${WESTRON_DOCS_BASE_PATH:-westron/swift}"
  local args file archives=()
  mkdir -p "$logs"
  rm -rf "$out"
  mkdir -p "$out/symbol-graphs"
  echo "== docs: symbol graphs (swift package dump-symbol-graph)"
  package_lock
  log="$logs/docs-symbol-graph.log"
  if ! swift package dump-symbol-graph --skip-synthesized-members > "$log" 2>&1; then
    grep -E "error:|warning:" "$log" | tail -40 >&2 || true
    echo "check.sh: docs: dump-symbol-graph failed, log: $log" >&2
    return 1
  fi
  westron_unlock "$(package_lock_key)"
  # SwiftPM names the folder it wrote, one file a module and one a module it extends (WestronUI@SwiftUICore), and
  # empties it first.
  graphs="$(sed -n 's/^Files written to //p' "$log" | tail -1)"
  if [ -z "$graphs" ] || [ ! -f "$graphs/WestronUI.symbols.json" ]; then
    echo "check.sh: docs: dump-symbol-graph named no folder with WestronUI's graph (\"$graphs\"), log: $log" >&2
    return 1
  fi
  for module in "${docs_modules[@]}"; do
    mkdir -p "$out/symbol-graphs/$module"
    cp "$graphs/$module.symbols.json" "$out/symbol-graphs/$module/"
    for file in "$graphs/$module"@*.symbols.json; do
      [ ! -f "$file" ] || cp "$file" "$out/symbol-graphs/$module/"
    done
  done
  /usr/bin/jq --slurpfile tokens "$graphs/WestronTokens.symbols.json" \
    --slurpfile contract "$graphs/WestronContract.symbols.json" '
    ([$tokens[0].symbols[], $contract[0].symbols[]] | map(select(.docComment != null)
      | {key: .identifier.precise, value: .docComment}) | from_entries) as $docs
    | .symbols |= map(if .docComment == null and $docs[.identifier.precise] != null
      then .docComment = $docs[.identifier.precise] else . end)' \
    "$graphs/WestronUI.symbols.json" > "$out/symbol-graphs/WestronUI/WestronUI.symbols.json"
  echo "docs: WestronUI: $(/usr/bin/jq '[.symbols[] | select(.docComment != null)] | length' \
    "$graphs/WestronUI.symbols.json") symbols with a doc comment in its graph, $(/usr/bin/jq \
    '[.symbols[] | select(.docComment != null)] | length' "$out/symbol-graphs/WestronUI/WestronUI.symbols.json")" \
    "with those of the modules it re-exports"
  for module in "${docs_modules[@]}"; do
    catalog="platforms/apple/Sources/$module/$module.docc"
    log="$logs/docs-$module.log"
    args=()
    if [ -d "$catalog" ]; then
      args+=("$catalog")
      echo "== docs: $module (docc convert, the catalog $catalog)"
    else
      echo "== docs: $module (docc convert, no catalog: the symbols alone)"
    fi
    args+=(--additional-symbol-graph-dir "$out/symbol-graphs/$module" --warnings-as-errors
      --experimental-documentation-coverage --coverage-summary-level brief
      --fallback-display-name "$module" --fallback-bundle-identifier "dev.westron.$module"
      --output-path "$out/$module.doccarchive")
    docs_step "$log" "docc convert of $module" xcrun docc convert "${args[@]}" || return 1
    archives+=("$out/$module.doccarchive")
  done
  echo "== docs: docc merge into $out/westron.doccarchive"
  docs_step "$logs/docs-merge.log" "docc merge" xcrun docc merge "${archives[@]}" \
    --synthesized-landing-page-name westron --output-path "$out/westron.doccarchive" || return 1
  echo "== docs: static hosting under /${base#/} into $out/swift"
  docs_step "$logs/docs-static.log" "the static-hosting transform" xcrun docc process-archive \
    transform-for-static-hosting "$out/westron.doccarchive" --output-path "$out/swift" --hosting-base-path "$base" ||
    return 1
  if [ ! -f "$out/swift/documentation/index.html" ]; then
    echo "check.sh: docs: the static output has no documentation/index.html to redirect to" >&2
    return 1
  fi
  cat > "$out/swift/index.html" << 'EOF'
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>westron: Swift documentation</title>
<meta http-equiv="refresh" content="0; url=documentation/">
<link rel="canonical" href="documentation/">
</head>
<body>
<p><a href="documentation/">westron's Swift documentation</a></p>
</body>
</html>
EOF
  echo "docs: $(find "$out/swift" -type f | wc -l | tr -d ' ') files, $(du -sh "$out/swift" | cut -f1 | tr -d ' ')" \
    "in $out/swift, for the base path /${base#/}"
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

# The retry's time budget, in minutes from the start of `check.sh a11y`, its build included (#74). The default, 40, is
# for a CI leg of 45 minutes, as the nightly's were until 2026-11-29 (below), and a leg killed by the timeout uploads no
# logs; before the step come about 10 s of setup and checkout, after it 15–65 s of output and upload, so 40 minutes
# leave about 3–4 of margin. On CI (runs 44315755921 and 44339047592, 2026-11-18, 17 legs) the step spends 6.5–17.1
# minutes, median 10.0 and mean 10.4, before the first entry (finding the simulator, the build, starting the test
# runner; the end of the first test run less the test's own time), and a stall fails its entry 2–3 minutes in. The worst
# usual case, a stall in the first entry of the slowest leg after the mean 10.4 minutes, fits: with the legs of phase 3
# (28 entries), a contrast test's single leg then, 10.4 + 3 + 90 s + 28 × 38 s = 32.6 minutes (a11y_retry_estimate in
# tools/apple/a11y-retry.sh). When the step needed more than about 17.8 minutes before the first entry it does not, and
# the leg fails rather than run into the timeout. (Before phase 3: legs of 35 minutes, a budget of 30,
# `testDefaultSettings` 1/2 with 9 entries, 28.4.) These were the legs of the nightly full audit
# (.github/workflows/accessibility-audit.yml) until 2026-11-29; as the catalog grew to 43 entries they outgrew 45
# minutes, and its legs now time out at 70, set a budget of 58 and a deadline of 65 (a budget of 60 and no deadline
# until 2026-12-05, when each contrast test went from one leg of all the entries to three of 14–15; #153, the workflow
# has the measured times and its own sum). A pull request's audit of the entries it changes, all five tests in one leg
# of at most 3 entries (5 until 2026-11-30, #153; since 2026-12-07 each leg its own list, WESTRON_ENTRY with no
# WESTRON_ENTRY_SHARD, a heavy entry alone), times out at 55 minutes, sets a budget of 50 and a deadline of 51
# (WESTRON_A11Y_DEADLINE; .github/workflows/ci.yml has its arithmetic).
# The budget does not count a restart of the simulator before the retry (restart_simulator, at most
# WESTRON_SIM_RESTART_LIMIT, 340 s; 300 until 2026-12-05), nor stopping the test daemon after it: it is decided first,
# and the deadline bounds what follows. On a nightly leg a retry decided at the budget's edge, its estimate right, would
# end 58 minutes after the script's start, but before it comes the restart, 340 s and a few seconds of its phases'
# one-second polls (5.75 minutes), and after it the test daemon's stop, 2–30 s after a run that passed (0.5), at most
# 60 s (WESTRON_STOP_DAEMON_LIMIT, 1): 58 + 5.75 + 0.5 = 64.25 minutes, at most 64.75, under the deadline of 65, which
# stops only a retry that overruns its estimate (the workflow's sum, 64.2, counts the restart as its 340 s alone). The
# deadline in turn leaves the output and the uploads the rest of the 70 (0.2 + 65 + 0.5 + 1 + 0.3 + 0.5 + 1.5 = 69.0,
# in the workflow). The restart's limit is held to 340 s for this: with 420 s the same retry would end at 65.6, past
# the deadline, which would fail a leg whose retry passed. Restarts that worked took 59–231 s on CI (2026-11-30 to
# 12-04).
a11y_retry_budget=$((${WESTRON_A11Y_RETRY_BUDGET:-40} * 60))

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
# result bundle's name (#153; the shard's suffix only with WESTRON_ENTRY_SHARD, as on a nightly full leg: a pull
# request's or a targeted run's leg names its entries instead, and the workflows tell its artifacts apart by the leg's
# slug, `-leg<i>of<n>`): on CI, after one test of a single run of all five failed for infrastructure, every later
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
      # Nothing was audited: the estimate comes from the leg's entry count, or is half the budget when the count is
      # not known (a11y_whole_retry_estimate). On CI the runner failed at install 7 minutes into the leg, and crashed
      # while bootstrapping 12 (run 44444325775) and 37 (run 47061167790).
      estimate="$(a11y_whole_retry_estimate "$log" "$test" "$first_entry" "$first_shard" "$a11y_retry_budget")"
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
# than letting those tests skip themselves under a layout that cannot type Latin text. Whenever it says so, the run's
# pass is not remembered (check-cache.sh): the key holds no input source, and the same files would be a hit after one
# that types Latin text is enabled.
behavior_input_source=""
behavior_no_latin="the tests that type Latin text may have skipped themselves (the keyboard input source, above)"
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
    check_cache_not_remembered="$behavior_no_latin"
    return 0
  fi
  target="$(input_source ascii 2> /dev/null)" || status=$?
  if [ "$status" -eq 3 ]; then
    echo "check.sh: behavior: the keyboard input source $current cannot type Latin text and no ASCII-capable one is" \
      "enabled, so the tests that type it skip themselves; to run them, add ABC or U.S. in System Settings >" \
      "Keyboard > Input Sources" >&2
    check_cache_not_remembered="$behavior_no_latin"
    return 0
  elif [ "$status" -ne 0 ]; then
    echo "check.sh: behavior: cannot tell which input source types Latin text; the tests that type it skip" \
      "themselves if $current cannot" >&2
    check_cache_not_remembered="$behavior_no_latin"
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
    check_cache_not_remembered="$behavior_no_latin"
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

# A pass on macOS where a test skipped itself for a setting of this Mac (the keyboard input source, the system's
# keyboard navigation, the test runner's trust for accessibility, a focus this Mac did not give) is not remembered
# (check-cache.sh): the key holds none of them, and the same files would be a hit after the setting changed. The
# reasons are the tests' own XCTSkip messages, as the logs <log>… print them.
behavior_note_machine_skips() {
  local reason
  [ "$behavior_platform" = macos ] || return 0
  # One grep, no pipe: a reader that stops early would fail the pipeline under pipefail. A missing log fails it too
  # (status 2) with the other's lines printed, so the lines decide.
  reason="$(grep -h -o -E 'Test skipped - .*(keyboard input source|on this Mac|not trusted for accessibility).*' \
    "$@" 2> /dev/null)" || true
  [ -n "$reason" ] || return 0
  reason="${reason%%$'\n'*}"
  check_cache_not_remembered="a test skipped itself for a setting of this Mac: ${reason#Test skipped - }"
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
  if [ "$status" -eq 0 ]; then
    behavior_note_machine_skips "$log"
    return 0
  fi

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
  behavior_note_machine_skips "$log" "$retry_log"
  echo "behavior: passed after a retry; the first run's log: $log"
}

format() {
  swift format lint --strict --recursive --parallel "${swift_sources[@]}"
}

fix_format() {
  swift format format --in-place --recursive --parallel "${swift_sources[@]}"
}

# The toolchain in a remembered pass's key (check-cache.sh) for the check <label> <argument>…: the Xcode (its path,
# version and build, so one replaced in place by another build differs), the `swift` on the PATH and its version (a
# swiftly toolchain selected there), the macOS build; for a run on the iOS simulator also the device, its UDIDs by
# runtime, and every iOS runtime with its build, so an updated runtime differs. The simulator's boot state is left
# out: it changes nothing a pass means.
check_cache_toolchain() {
  local label="$1" plist="$DEVELOPER_DIR/../version.plist" version build swift macos simulator=""
  shift
  version="$(plutil -extract CFBundleShortVersionString raw "$plist")" || return 1
  build="$(plutil -extract ProductBuildVersion raw "$plist")" || return 1
  swift="$(command -v swift)" || return 1
  macos="$(sw_vers -productVersion) $(sw_vers -buildVersion) $(uname -m)" || return 1
  echo "xcode: $DEVELOPER_DIR $version $build"
  echo "swift: $swift $(swift --version 2>&1 | tr '\n' ' ')"
  echo "macos: $macos"
  case "$label" in
    package-ios) simulator=1 ;;
    a11y | behavior) [ "${1:-}" = macos ] || simulator=1 ;;
  esac
  [ -n "$simulator" ] || return 0
  local device="${WESTRON_SIM_DEVICE:-iPhone 17}" devices runtimes
  devices="$(xcrun simctl list devices available -j)" || return 1
  runtimes="$(xcrun simctl list runtimes -j)" || return 1
  echo "simulator: $device"
  jq -c --arg device "$device" '[.devices | to_entries[]
    | {runtime: .key, udids: [.value[] | select(.name == $device) | .udid]} | select(.udids != [])]' <<< "$devices" \
    || return 1
  jq -c '[.runtimes[] | select(.identifier | test("SimRuntime\\.iOS-")) | {identifier, version, buildversion}]' \
    <<< "$runtimes" || return 1
}

# `package` through check_cache_run, its lines naming the local gate's skip when it applies (package_skip): "check.sh:
# package (without the tests of WestronUITests): not run; …", whose pass never answers for a full run (the variable is
# in the key).
package_cached() {
  if [ -n "$(package_skip 2> /dev/null)" ]; then
    check_cache_variant="without the tests of WestronUITests"
    check_cache_variant_env="WESTRON_PACKAGE_SKIP=$WESTRON_PACKAGE_SKIP"
  fi
  check_cache_run - package package
}

# Each check through check_cache_run, with the logs a pass's record names. a11y and behavior are cached like the
# others: only CI reads their result bundles and logs after a run, and CI never uses the cache; a hit names the passing
# run's logs while they are unchanged. behavior --list runs no test and prints what a caller reads: never cached.
case "${1:-}" in
  package) package_cached ;;
  package-ios) check_cache_run package-ios.log package-ios package_ios ;;
  platforms) check_cache_run - platforms platforms ;;
  catalog) check_cache_run catalog-build.log catalog catalog ;;
  docs) check_cache_run 'docs-*.log' docs docs ;;
  a11y) shift; check_cache_run 'a11y-*.log' a11y a11y "$@" ;;
  behavior)
    shift
    if [[ " $* " == *" --list "* ]]; then behavior "$@"; else check_cache_run 'behavior-*.log' behavior behavior "$@"; fi
    ;;
  format) check_cache_run - format format ;;
  fix-format) fix_format ;;
  forget) check_cache_forget ;;
  all)
    check_cache_run - format format
    package_cached
    check_cache_run package-ios.log package-ios package_ios
    check_cache_run - platforms platforms
    check_cache_run catalog-build.log catalog catalog
    check_cache_run 'docs-*.log' docs docs
    ;;
  *) sed -n '2,/^set -euo pipefail/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
