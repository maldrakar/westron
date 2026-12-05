#!/usr/bin/env bash
# Tests tools/apple/check-cache.sh, the record of passes tools/apple/check.sh keeps, with no Xcode: on macOS and on
# Linux, where tools/check.sh runs it (step check-cache). A stub check is run through check_cache_run, as check.sh runs
# its checks, under `set -e`, in a scratch repository made with git init in a temporary folder; a few seconds.
#
#   tools/apple/check-cache-test.sh
#
# Cases: a pass is remembered and the next run is a hit, with its line; a failure and an interrupted run are not
# remembered; these change the key: an edited tracked file, a new untracked file, a deleted file, another argument,
# another WESTRON_ENTRY, a WESTRON_ variable no list names, the local gate's skip of a test target
# (WESTRON_PACKAGE_SKIP), whose lines name what it left out (check_cache_variant), another toolchain; these do not: a commit of the same
# content, another worktree with the same content, a touched file with the same content, a change of an ignored file,
# WESTRON_LOCK_TIMEOUT; a file rewritten at its size in the second git added it, a "racy" index entry, changes the key;
# a hit names the passing run's log only while it is unchanged; files that change during the run leave no record, nor
# does a pass the check says not to remember (check_cache_not_remembered); an index entry git add would not look at
# (assume-unchanged) turns the cache off; on CI (GITHUB_ACTIONS or CI) every check runs and nothing is recorded;
# WESTRON_CHECK_CACHE=0 runs it and records it again; several checks finishing at once, two of them with one key, lose
# no record; old records are dropped; forget drops them all. Without git it is skipped.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
if ! command -v git > /dev/null 2>&1; then
  echo "check-cache-test: skipped: no git"
  exit 0
fi
work="$(mktemp -d "${TMPDIR:-/tmp}/westron-check-cache-test.XXXXXX")"
# As the stub's $PWD will spell it: no doubled slash from a TMPDIR ending in one.
work="$(cd "$work" && pwd)"
background=()
failures=0
# Cases a slow machine cannot set up (the racy-git one): not failures, but named in the last line.
left_out=0
cleanup() {
  local pid
  for pid in ${background[@]+"${background[@]}"}; do kill -9 "$pid" 2> /dev/null || true; done
  rm -rf "$work"
}
trap cleanup EXIT

fail() {
  echo "check-cache-test: FAIL: $*" >&2
  failures=$((failures + 1))
}
ok() { echo "check-cache-test: ok: $*"; }

# The scratch repository's git sees no configuration of the person's or the system's (a commit signing setting would
# stop the commits), and the cache's own switches and CI's are off unless a case sets them.
export HOME="$work/home" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid GIT_COMMITTER_NAME=test
export GIT_COMMITTER_EMAIL=test@example.invalid
mkdir -p "$HOME"
unset GITHUB_ACTIONS CI WESTRON_CHECK_CACHE WESTRON_ENTRY WESTRON_ENTRY_SHARD WESTRON_PACKAGE_SKIP STUB_TOOLCHAIN
export STUB_RUNS="$work/runs" CHECK_CACHE_HELPER="$root/tools/apple/check-cache.sh"
: > "$STUB_RUNS"

# The stub of check.sh: the helper, a toolchain from STUB_TOOLCHAIN, and a check that records each run and writes a
# log. STUB_FAIL=1 fails it, STUB_KILL=1 kills the script with SIGTERM mid-run, STUB_EDIT=<file> appends to the file
# during the run, STUB_WAIT=<file> waits for the file before it finishes, STUB_UNSURE=<reason> passes but sets
# check_cache_not_remembered to the reason, as behavior macos does when a test skipped itself for a setting of the Mac.
cat > "$work/run.sh" << 'EOF'
set -euo pipefail
source "$CHECK_CACHE_HELPER"
check_cache_toolchain() { echo "stub toolchain ${STUB_TOOLCHAIN:-one}"; }
stub() {
  echo "ran $*" >> "$STUB_RUNS"
  mkdir -p .build/logs
  echo "log of the run with \"$*\"" > .build/logs/stub.log
  if [ -n "${STUB_WAIT:-}" ]; then until [ -e "$STUB_WAIT" ]; do sleep 0.1; done; fi
  if [ -n "${STUB_EDIT:-}" ]; then echo edited >> "$STUB_EDIT"; fi
  if [ -n "${STUB_KILL:-}" ]; then kill -TERM $$; sleep 5; fi
  if [ -n "${STUB_FAIL:-}" ]; then false; fi
  if [ -n "${STUB_UNSURE:-}" ]; then check_cache_not_remembered="$STUB_UNSURE"; fi
  echo "stub passed"
}
cd "$1"
shift
# As check.sh's package_cached names the local gate's skip.
if [ -n "${WESTRON_PACKAGE_SKIP:-}" ]; then
  check_cache_variant="without the tests of $WESTRON_PACKAGE_SKIP"
  check_cache_variant_env="WESTRON_PACKAGE_SKIP=$WESTRON_PACKAGE_SKIP"
fi
check_cache_run 'stub*.log' stub stub "$@"
EOF

runs() { grep -c '' "$STUB_RUNS" || true; }

# attempt <dir> [<argument>…]: runs the stub there; sets status, out (its output) and did (ran or hit).
attempt() {
  local before
  before="$(runs)"
  status=0
  out="$("$BASH" "$work/run.sh" "$@" 2>&1)" || status=$?
  if [ "$(runs)" -gt "$before" ]; then did=ran; else did=hit; fi
}

# expect <label> ran|hit <dir> [<argument>…]: the stub passes, and runs or is a hit.
expect() {
  local label="$1" want="$2"
  shift 2
  attempt "$@"
  if [ "$did" = "$want" ] && [ "$status" -eq 0 ]; then
    ok "$label → $want"
  else
    fail "$label → $did (status $status), expected $want"
    sed 's/^/    /' <<< "$out" >&2
  fi
}

a="$work/a"
records="$a/.git/westron-check-cache"
mkdir -p "$a"
cd "$a"
git -c init.defaultBranch=main init -q
printf 'one\n' > a.txt
printf 'two\n' > b.txt
printf '.build/\nignored.txt\n' > .gitignore
git add -A
git commit -qm first

echo "== a pass is remembered"
expect "the first run" ran "$a"
grep -q "^check.sh: stub passed; remembered for these files" <<< "$out" || fail "no line saying the pass was remembered"
expect "the same check again" hit "$a"
sed 's/^/    /' <<< "$out"
if [ "$(grep -c '' <<< "$out")" -eq 1 ] \
  && grep -q "^check.sh: stub: not run; it passed on these same files, arguments and toolchain on .* in $a, in [0-9]* s; its log: $a/.build/logs/stub.log\. To run it anyway: WESTRON_CHECK_CACHE=0 tools/apple/check.sh stub$" <<< "$out"; then
  ok "the hit is one line: when, where, how long, the log, and how to run it anyway"
else
  fail "the hit's line is not the one expected"
fi

echo "== not remembered: a failure, an interruption"
STUB_FAIL=1 attempt "$a" fails
if [ "$status" -ne 0 ] && [ "$did" = ran ]; then ok "a failure fails (status $status)"; else fail "a failure → $did, status $status"; fi
STUB_FAIL=1 attempt "$a" fails
if [ "$status" -ne 0 ] && [ "$did" = ran ]; then ok "a failure is not remembered: it runs again"; else fail "a failure was remembered"; fi
STUB_KILL=1 attempt "$a" killed
if [ "$status" -ne 0 ] && [ "$did" = ran ]; then ok "an interrupted run ends with status $status"; else fail "the interruption → $did, status $status"; fi
expect "the interrupted check again" ran "$a" killed

echo "== what changes the key"
printf 'one, edited\n' > a.txt
expect "an edited tracked file" ran "$a"
git checkout -q a.txt
expect "the edit undone" hit "$a"
printf 'new\n' > new.txt
expect "a new untracked file" ran "$a"
rm new.txt
expect "the new file removed" hit "$a"
rm b.txt
expect "a deleted file" ran "$a"
git checkout -q b.txt
expect "the file back" hit "$a"
expect "another argument" ran "$a" extra
WESTRON_ENTRY=chip expect "another WESTRON_ENTRY" ran "$a"
WESTRON_ENTRY=chip expect "that WESTRON_ENTRY again" hit "$a"
WESTRON_SOMETHING_NEW=1 expect "a WESTRON_ variable no list names" ran "$a"
# The local gate's skip of a test target: its pass never answers for a full run, nor a full pass for it.
WESTRON_PACKAGE_SKIP=WestronUITests expect "a run without WestronUITests, after a full pass" ran "$a"
# Its lines name what it left out, when the pass is recorded and when it answers, and the setting to run it anyway.
if grep -q "^check.sh: stub (without the tests of WestronUITests) passed; remembered for these files" <<< "$out"; then
  ok "the record's line names what the run left out"
else
  fail "the record's line of a run without WestronUITests does not say so"
  sed 's/^/    /' <<< "$out" >&2
fi
WESTRON_PACKAGE_SKIP=WestronUITests expect "that run again" hit "$a"
if grep -q "^check.sh: stub (without the tests of WestronUITests): not run; it passed on these same files.*To run it anyway: WESTRON_CHECK_CACHE=0 WESTRON_PACKAGE_SKIP=WestronUITests tools/apple/check.sh stub$" <<< "$out"; then
  ok "the hit's line names what the run left out, and the setting to run it anyway"
else
  fail "the hit's line of a run without WestronUITests does not say so"
  sed 's/^/    /' <<< "$out" >&2
fi
expect "the full check after it" hit "$a"
if grep -q "^check.sh: stub: not run" <<< "$out"; then ok "the full check's hit names no variant"; else fail "the full check's hit names a variant"; fi
TEST_RUNNER_WESTRON_SCROLL_ANCHOR=0.5 expect "a TEST_RUNNER_ variable" ran "$a"
STUB_TOOLCHAIN=two expect "another toolchain" ran "$a"
expect "none of them" hit "$a"

echo "== what does not change the key"
printf 'one, committed\n' > a.txt
expect "an uncommitted edit" ran "$a"
git commit -qam "the same content"
expect "the edit committed: the same content" hit "$a"
touch -t 203001010000 a.txt b.txt
expect "touched files with the same content" hit "$a"
printf 'ignored\n' > ignored.txt
mkdir -p .build/other
printf 'x\n' > .build/other/file
expect "a change of ignored files" hit "$a"
WESTRON_LOCK_TIMEOUT=5 WESTRON_LOCK_HOLDERS=123 expect "the lock's variables" hit "$a"
git worktree add --detach "$work/b" HEAD > /dev/null 2>&1
expect "another worktree with the same content" hit "$work/b"
if grep -q " in $a, in " <<< "$out"; then ok "the hit in the other worktree names where it passed, $a"; else fail "the other worktree's hit does not name $a"; fi
printf 'other\n' > "$work/b/a.txt"
expect "the other worktree with other content" ran "$work/b"

echo "== a file rewritten at its size in the second git added it (racy git)"
# git trusts an index entry's stat data only when the file is older than the index file; an entry for a file written
# in the second the index was is "racy" and hashed again. A copy of the index with a later mtime would trust it, and
# the key would name content no longer on disk. The setup is tried again until the three writes fall in one second;
# on a machine too slow for that, the case says so and is left out.
mtime() { stat -c %Y "$1" 2> /dev/null || stat -f %m "$1"; }
r="$work/racy"
mkdir -p "$r"
cd "$r"
git -c init.defaultBranch=main init -q
printf '.build/\n' > .gitignore
printf 'pass\n' > f.txt
git add -A
git commit -qm first
expect "the file reading pass" ran "$r"
racy=""
for try in 1 2 3 4 5 6 7 8 9 10; do
  printf 'pass\n' > f.txt
  written="$(mtime f.txt)"
  git add f.txt
  printf 'fail\n' > f.txt
  if [ "$written" = "$(mtime f.txt)" ] && [ "$written" = "$(mtime .git/index)" ]; then
    racy=yes
    break
  fi
done
if [ -n "$racy" ]; then
  sleep 1.1
  expect "the file rewritten to read fail at the same size, a second later" ran "$r"
  fresh="$(GIT_INDEX_FILE="$work/fresh-index" git add -A && GIT_INDEX_FILE="$work/fresh-index" git write-tree)"
  rm -f "$work/fresh-index"
  helper="$("$BASH" -c 'set -euo pipefail; source "$CHECK_CACHE_HELPER"; check_cache_tree')"
  if [ "$helper" = "$fresh" ]; then
    ok "the key's tree is the files' on disk ($fresh)"
  else
    fail "the key's tree is $helper, the files' on disk $fresh"
  fi
else
  echo "check-cache-test: left out: the setup's writes did not fall in one second in ten tries"
  left_out=$((left_out + 1))
fi
cd "$a"

echo "== a pass the check says not to remember"
reason="a test skipped itself for a setting of this Mac"
STUB_UNSURE="$reason" expect "a pass with a reason" ran "$a" unsure
if grep -q "^check.sh: stub unsure passed, not remembered: $reason\$" <<< "$out"; then
  ok "it says it was not remembered, and why"
else
  fail "no line saying the pass was not remembered, with its reason"
  sed 's/^/    /' <<< "$out" >&2
fi
expect "the same check again" ran "$a" unsure
expect "its pass with no reason, remembered" hit "$a" unsure

echo "== the log a hit names"
expect "a pass" ran "$a" logged
expect "its hit" hit "$a" logged
grep -q "its log: $a/.build/logs/stub.log" <<< "$out" || fail "the hit does not name its log"
expect "another run in the worktree, which writes the log again" ran "$a" other
expect "the first pass again" hit "$a" logged
if grep -q "its log has been replaced or removed since: $a/.build/logs/stub.log" <<< "$out" \
  && ! grep -q "its log: " <<< "$out"; then
  ok "the hit says its log was replaced"
else
  fail "the hit names a log another run replaced"
fi

echo "== files that change during the run"
STUB_EDIT="$a/b.txt" expect "a run that edits a file" ran "$a" editing
grep -q "not remembered: the files changed while it ran" <<< "$out" || fail "no line saying it was not remembered"
git checkout -q b.txt
expect "the same check on the files it started on" ran "$a" editing

echo "== an index entry git add would not look at"
git update-index --assume-unchanged a.txt
printf 'hidden\n' > a.txt
expect "an assume-unchanged file edited" ran "$a"
expect "again: the cache is off" ran "$a"
grep -q "remembered" <<< "$out" && fail "a pass was remembered with an assume-unchanged entry"
git update-index --no-assume-unchanged a.txt
git checkout -q a.txt

echo "== CI and the opt-out"
count="$(find "$records" -type f | wc -l | tr -d ' ')"
GITHUB_ACTIONS=true expect "GITHUB_ACTIONS=true" ran "$a"
CI=true expect "CI=true" ran "$a" on-ci
CI=true expect "CI=true again" ran "$a" on-ci
if [ "$(find "$records" -type f | wc -l | tr -d ' ')" = "$count" ] && ! grep -q remembered <<< "$out"; then
  ok "nothing recorded on CI"
else
  fail "CI recorded something"
fi
WESTRON_CHECK_CACHE=0 expect "WESTRON_CHECK_CACHE=0" ran "$a"
expect "after it, the pass it recorded" hit "$a"

echo "== checks finishing at once"
go="$work/go"
for name in c1 c2 c3 c4 c5 c6 c6; do
  STUB_WAIT="$go" "$BASH" "$work/run.sh" "$a" "$name" > "$work/parallel-$name.$RANDOM" 2>&1 &
  background+=("$!")
done
started=$SECONDS
until [ "$(grep -c '^ran c' "$STUB_RUNS" || true)" -ge 7 ] || [ $((SECONDS - started)) -ge 30 ]; do sleep 0.1; done
touch "$go"
for pid in "${background[@]}"; do wait "$pid" || fail "a parallel run failed"; done
background=()
for name in c1 c2 c3 c4 c5 c6; do expect "a parallel run's record: $name" hit "$a" "$name"; done
if [ -z "$(find "$records" -name '.record.*')" ]; then ok "no temporary record left"; else fail "temporary records left"; fi

echo "== old records are dropped"
printf 'check=stub\nwhen=long ago\nwhere=%s\nseconds=1\n' "$a" > "$records/0000old"
for record in "$records"/*; do
  if [ "$(sed -n 's/^check=//p' "$record")" = stub ]; then touch -t 200001010000 "$record"; fi
done
expect "the check whose record is old" ran "$a"
if [ ! -e "$records/0000old" ]; then ok "an old record was dropped"; else fail "an old record stayed"; fi
expect "the check again" hit "$a"

echo "== forget"
"$BASH" -c 'set -euo pipefail; source "$CHECK_CACHE_HELPER"; cd "$1"; check_cache_forget' forget "$a"
if [ ! -e "$records" ]; then ok "forget dropped every record"; else fail "records left after forget"; fi
expect "after forget" ran "$a"

if [ "$failures" -ne 0 ]; then
  echo "check-cache-test: $failures failed" >&2
  exit 1
fi
if [ "$left_out" -ne 0 ]; then
  echo "check-cache-test: all passed, $left_out left out"
else
  echo "check-cache-test: all passed"
fi
