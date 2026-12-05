# shellcheck shell=bash
# Loaded with `source` by tools/apple/check.sh: remembers the checks that passed, so that a check is not run again over
# the same files. Agents in several worktrees of this repository run the same check on the same commit two to four
# times (the implementer, the test gate, a reviewer, the coordinator), and package-ios, a11y and behavior queue for the
# one simulator to do it. Plain bash 3.2 with git and POSIX tools, so that tools/apple/check-cache-test.sh runs on
# Linux too (tools/check.sh, step check-cache).
#
#   check_cache_run <logs> <label> <function> [<argument>…]
#
# runs `<function> <argument>…` as the check `<label> <argument>…`, unless that check passed before with the same key,
# and then prints one line saying so and returns 0. The key is a hash of
#   - the check and its arguments;
#   - the files as they are on disk, tracked ones with their uncommitted changes and untracked ones that .gitignore
#     does not exclude: the tree `git add -A` and `git write-tree` would make, into a temporary index copied from the
#     real one (whose stat data spare rehashing the unchanged files, about 0.15 s on this repository, against 0.4–1.4 s
#     for a fresh index that rehashes every file); the real index is never touched. The copy keeps the real index's
#     mtime (cp -p): git trusts an entry's stat data only when the file's mtime is older than the index file's own
#     ("racy git"), and a copy with a later mtime would trust an entry for a file rewritten at the same size in the
#     second git recorded it, so the key would name content not on disk. git's own stat checks are forced to their
#     defaults for the copy (core.trustctime, core.checkStat, core.ignoreStat), as are fsmonitor and the untracked
#     cache (off), so a setting of the person's cannot make it trust more than plain git does. It is the same in two
#     worktrees with the same content and does not depend on the commit, the branch, the worktree's path or the files'
#     times. A Git LFS file counts by its pointer, as git stores it, smudged
#     or not. The user's global excludes (core.excludesFile) are not applied, so that only the repository's own rules
#     leave a file out;
#   - the toolchain, as the caller's check_cache_toolchain prints it for <label> <argument>…;
#   - every exported variable named WESTRON_*, TEST_RUNNER_*, SIMCTL_CHILD_*, SWIFT* or XCODE*, and DEVELOPER_DIR,
#     TOOLCHAINS, SDKROOT, LANG, LC_* and TZ, but those that only govern the cache and the queue: WESTRON_CHECK_CACHE*
#     and WESTRON_LOCK_* (a holder's WESTRON_LOCK_HOLDERS, set inside `check.sh all`, must not change a later part's
#     key). A new WESTRON_ variable is in the key with no list to keep.
# The cache stays out, and the check runs as before, on CI (GITHUB_ACTIONS or CI set), when the key cannot be computed
# (no git checkout, git fails, the toolchain cannot be read), and when the index has entries git add -A would not
# look at on disk: assume-unchanged or skip-worktree ones, or a submodule or embedded repository, whose own changes
# its gitlink does not show.
#
# A pass is remembered only when the check returns 0, the files are the same when it ends as when it started (the tree
# is computed again), and the check has not set check_cache_not_remembered to a reason: a check that passed on terms its
# key does not hold (a test that skipped itself for a setting of this Mac) says so there, and its pass is reported as
# not remembered, with the reason. A failure ends the script under `set -e` before the record, and so do an interruption
# and a deadline. Each record is a file named by its key in <git common dir>/westron-check-cache/, shared by every
# worktree of the repository on this Mac and never committed, written to a temporary name beside it and renamed into
# place, so two checks finishing at once lose nothing and a reader never sees half a record. It says the check, when it
# passed, in which worktree, how long it took, and each log under .build/logs/ matching <logs> (a glob, or `-` for none)
# that the run wrote, with its hash: a hit names the log only while it is unchanged. Records older than check_cache_days
# are dropped whenever the cache is read.
#
# A caller whose setting makes a check do less than its name says names it in check_cache_variant (and the setting in
# check_cache_variant_env) before check_cache_run, and every line of that run says so: `check.sh: package (without the
# tests of WestronUITests): not run; …`.
#
# WESTRON_CHECK_CACHE=0 runs the check whatever is remembered: it forgets the record of its key first, and a pass
# records it again. check_cache_forget drops every record (tools/apple/check.sh forget).

check_cache_days=7
# Set by a check that passed on terms its key does not hold, to the reason its pass is not remembered (the header).
check_cache_not_remembered=""
# Set by the caller before check_cache_run, for that run alone, when a setting in the key makes the check do less than
# its name says: what it leaves out, named after the check in each line ("package (without the tests of
# WestronUITests)"), and the setting, put before the command a hit gives to run it anyway.
check_cache_variant=""
check_cache_variant_env=""
# 2: records of version 1 may name a tree that was not on disk (the copied index lost its mtime) and are never read.
check_cache_version=2

# Whether the cache is used: never on CI, where every check runs.
check_cache_on() {
  [ -z "${GITHUB_ACTIONS:-}" ] && [ -z "${CI:-}" ]
}

# SHA-256 of stdin, in hex: sha256sum on Linux (and Homebrew), shasum on a stock Mac.
check_cache_hash() {
  if command -v sha256sum > /dev/null 2>&1; then
    sha256sum | cut -d' ' -f1
  else
    shasum -a 256 | cut -d' ' -f1
  fi
}

# The records' folder, an absolute path in the git common directory.
check_cache_dir() {
  local common
  common="$(git rev-parse --git-common-dir 2> /dev/null)" || return 1
  common="$(cd "$common" && pwd)" || return 1
  echo "$common/westron-check-cache"
}

# The tree of the files on disk (above), or a failure when git cannot tell it or the index hides files from it.
check_cache_tree() {
  local listing real index tree status=0
  listing="$(git ls-files -v 2> /dev/null)" || return 1
  # Assume-unchanged entries show a lowercase tag, skip-worktree ones S.
  if grep -q '^[a-zS]' <<< "$listing"; then return 1; fi
  real="$(git rev-parse --git-path index 2> /dev/null)" || return 1
  index="$(mktemp "${TMPDIR:-/tmp}/westron-check-cache-index.XXXXXX")" || return 1
  # Without a real index (a repository with nothing added) git starts from none: an empty file is no index to it.
  # The copy keeps the real index's mtime, which git's racy-entry check compares the files' with (above). git writes the
  # index to index.lock and renames it, so the copy is of one whole index, old or new.
  if [ -f "$real" ]; then cp -p "$real" "$index" || status=1; else rm -f "$index"; fi
  if [ "$status" -eq 0 ] \
    && GIT_INDEX_FILE="$index" git -c core.excludesFile=/dev/null -c core.fsmonitor=false \
      -c core.untrackedCache=false -c core.trustctime=true -c core.checkStat=default -c core.ignoreStat=false \
      add -A > /dev/null 2>&1 \
    && listing="$(GIT_INDEX_FILE="$index" git ls-files -s 2> /dev/null)" \
    && ! grep -q '^160000 ' <<< "$listing" \
    && tree="$(GIT_INDEX_FILE="$index" git write-tree 2> /dev/null)"; then
    status=0
  else
    status=1
  fi
  rm -f "$index" "$index.lock"
  [ "$status" -eq 0 ] || return 1
  echo "$tree"
}

# The variables in the key (above), `name=value` a line, sorted by name.
check_cache_environment() {
  local name
  while read -r name; do
    case "$name" in
      WESTRON_CHECK_CACHE* | WESTRON_LOCK_*) continue ;;
      WESTRON_* | TEST_RUNNER_* | SIMCTL_CHILD_* | SWIFT* | XCODE*) ;;
      DEVELOPER_DIR | TOOLCHAINS | SDKROOT | LANG | LC_* | TZ) ;;
      *) continue ;;
    esac
    printf '%s=%s\n' "$name" "${!name}"
  done < <(compgen -e | LC_ALL=C sort)
}

# The key of <what> (the check and its arguments) over <tree> with <toolchain>.
check_cache_key() {
  {
    echo "westron check cache $check_cache_version"
    echo "check: $3"
    echo "tree: $2"
    echo "toolchain:"
    printf '%s\n' "$1"
    echo "environment:"
    check_cache_environment
  } | check_cache_hash
}

# Drops the records older than check_cache_days, and temporary files a killed writer left.
check_cache_prune() {
  [ -d "$1" ] || return 0
  find "$1" -type f -mtime +"$check_cache_days" -exec rm -f {} + 2> /dev/null || true
}

# <seconds> as "<m> min <s> s" or "<s> s".
check_cache_duration() {
  if [ "$1" -ge 60 ]; then echo "$(($1 / 60)) min $(($1 % 60)) s"; else echo "$1 s"; fi
}

# Prints the line of a remembered pass of <what> from the record <file> and returns 0, or returns 1 when there is none.
check_cache_recall() {
  local file="$1" what="$2" shown="$3" rerun="$4" record when where seconds line hash path logs="" changed=""
  record="$(cat "$file" 2> /dev/null)" || return 1
  [ "$(sed -n 's/^check=//p' <<< "$record")" = "$what" ] || return 1
  when="$(sed -n 's/^when=//p' <<< "$record")"
  where="$(sed -n 's/^where=//p' <<< "$record")"
  seconds="$(sed -n 's/^seconds=//p' <<< "$record")"
  [[ "$seconds" =~ ^[0-9]+$ ]] || return 1
  while IFS= read -r line; do
    hash="${line%% *}" path="${line#* }"
    if [ -f "$path" ] && [ "$(check_cache_hash < "$path")" = "$hash" ]; then
      logs+="${logs:+, }$path"
    else
      changed+="${changed:+, }$path"
    fi
  done < <(sed -n 's/^log=//p' <<< "$record")
  local about=""
  [ -z "$logs" ] || about+="; its log: $logs"
  [ -z "$changed" ] || about+="; its log has been replaced or removed since: $changed"
  echo "check.sh: $shown: not run; it passed on these same files, arguments and toolchain on $when in $where," \
    "in $(check_cache_duration "$seconds")$about. To run it anyway: $rerun"
}

# Mtime of <file> in seconds since the epoch: GNU stat first, as BSD's -f means something else to GNU's.
check_cache_mtime() {
  stat -c %Y "$1" 2> /dev/null || stat -f %m "$1" 2> /dev/null
}

# Records the pass of <what> under <key> in <dir>, if the files are still <tree>: it took <seconds>, began at <epoch>,
# and wrote the logs matching <logs>.
check_cache_remember() {
  local dir="$1" key="$2" what="$3" tree="$4" seconds="$5" began="$6" logs="$7" shown="$8" after record log mtime
  after="$(check_cache_tree)" || after=""
  if [ "$after" != "$tree" ]; then
    echo "check.sh: $shown passed, not remembered: the files changed while it ran"
    return 0
  fi
  if [ -n "$check_cache_not_remembered" ]; then
    echo "check.sh: $shown passed, not remembered: $check_cache_not_remembered"
    return 0
  fi
  mkdir -p "$dir" || return 1
  record="$(mktemp "$dir/.record.XXXXXX")" || return 1
  {
    echo "check=$what"
    echo "when=$(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "where=$PWD"
    echo "seconds=$seconds"
    if [ "$logs" != - ]; then
      # shellcheck disable=SC2086 # the glob is meant to expand
      for log in .build/logs/$logs; do
        [ -f "$log" ] || continue
        mtime="$(check_cache_mtime "$log")" || continue
        [ "$mtime" -ge "$began" ] || continue
        echo "log=$(check_cache_hash < "$log") $PWD/$log"
      done
    fi
  } > "$record" && mv -f "$record" "$dir/$key" || {
    rm -f "$record"
    return 1
  }
  echo "check.sh: $shown passed; remembered for these files, arguments and toolchain" \
    "(WESTRON_CHECK_CACHE=0 runs it anyway)"
}

# Runs the check (the header). The function runs as a plain command, not in a condition, so that `set -e` holds in it
# as it did before the cache: a failure ends the script there.
check_cache_run() {
  local logs="$1" label="$2" what dir="" tree="" toolchain key="" began started shown rerun
  shift 2
  what="$label${2+ ${*:2}}"
  # The caller's variant of this run, taken for this check alone (the header).
  shown="$what${check_cache_variant:+ ($check_cache_variant)}"
  rerun="WESTRON_CHECK_CACHE=0 ${check_cache_variant_env:+$check_cache_variant_env }tools/apple/check.sh $what"
  check_cache_variant="" check_cache_variant_env=""
  check_cache_not_remembered=""
  if check_cache_on && dir="$(check_cache_dir)" && tree="$(check_cache_tree)" \
    && toolchain="$(check_cache_toolchain "$label" "${@:2}" 2> /dev/null)"; then
    key="$(check_cache_key "$toolchain" "$tree" "$what")" || key=""
  fi
  if [ -n "$key" ]; then
    check_cache_prune "$dir"
    if [ "${WESTRON_CHECK_CACHE:-}" = 0 ]; then
      rm -f "$dir/$key"
    elif check_cache_recall "$dir/$key" "$what" "$shown" "$rerun"; then
      return 0
    fi
  fi
  began="$(date +%s)" started=$SECONDS
  "$@"
  local status=$?
  [ "$status" -eq 0 ] || return "$status"
  [ -n "$key" ] || return 0
  check_cache_remember "$dir" "$key" "$what" "$tree" $((SECONDS - started)) "$began" "$logs" "$shown" \
    || echo "check.sh: $shown passed, but the pass could not be remembered in $dir" >&2
}

# Drops every record.
check_cache_forget() {
  local dir count=0
  dir="$(check_cache_dir)" || {
    echo "check.sh: forget: not in a git checkout" >&2
    return 1
  }
  if [ -d "$dir" ]; then count="$(find "$dir" -type f ! -name '.record.*' | wc -l | tr -d ' ')"; fi
  rm -rf "$dir"
  echo "check.sh: forgot $count remembered passes ($dir)"
}
