#!/usr/bin/env bash
# The base a push to main is compared with in CI (.github/workflows/ci.yml, the job `mac-scope`): the head commit of
# the last push run of ci.yml on main that succeeded, fetched if the checkout lacks it. Prints its SHA, or nothing when
# there is none to trust (no such run, the lookup failed, the commit cannot be fetched), each with its reason on stderr;
# then mac-scope runs everything. Exits non-zero only for a wrong call.
#
#   tools/apple/ci-scope-base.sh
#
# Why not the commit before the push (`github.event.before`): a run that was cancelled (a newer push to main cancels
# the run in progress, `concurrency` in ci.yml; a newer queued run would replace a pending one even without
# cancel-in-progress) or failed leaves what it changed unchecked, and a push after it that changes only documents would
# then skip the snapshot check, its render change never checked on main, no LFS cache of new references saved there, a
# failed check turned green. Compared with the last run that succeeded, a push takes in every change since main was last
# known good. A successful run that skipped `snapshots` is a sound base too: it changed nothing the render reads since
# the run before it that succeeded. A run that failed only for the tools job counts as not good, and the check runs
# once more: a cost, not a miss.
#
# The lookup is `gh run list` with GH_TOKEN (the job's `actions: read`). WESTRON_CI_SCOPE_LAST_GOOD, when set, stands
# for its answer, so that tools/apple/ci-scope-test.sh covers the choice without GitHub: a SHA, empty for "no such
# run", or `error` for a failed lookup.
set -euo pipefail

[ $# -eq 0 ] || {
  echo "usage: ci-scope-base.sh" >&2
  exit 64
}

last_good() {
  if [ -n "${WESTRON_CI_SCOPE_LAST_GOOD+set}" ]; then
    [ "$WESTRON_CI_SCOPE_LAST_GOOD" != error ] || return 1
    printf '%s\n' "$WESTRON_CI_SCOPE_LAST_GOOD"
    return 0
  fi
  gh run list --repo "${GITHUB_REPOSITORY:?}" --workflow ci.yml --branch main --event push --status success \
    --limit 1 --json headSha --jq '.[0].headSha // empty'
}

if ! sha="$(last_good)"; then
  echo "ci-scope-base: the lookup of the last successful push run on main failed" >&2
  exit 0
fi
if ! [[ "$sha" =~ ^[0-9a-f]{40}$ ]]; then
  echo "ci-scope-base: no successful push run of ci.yml on main${sha:+ (the lookup answered \"$sha\")}" >&2
  exit 0
fi
if ! git cat-file -e "$sha^{commit}" 2> /dev/null &&
  ! git fetch --quiet --no-tags --depth=1 origin "$sha" 2> /dev/null; then
  echo "ci-scope-base: the last successful push run's commit $sha cannot be fetched" >&2
  exit 0
fi
echo "$sha"
