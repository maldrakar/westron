#!/usr/bin/env bash
# Checks of the tools/ package and the checks it runs over the repository. CI runs the same script on Linux,
# and the agent's Stop hook runs it on macOS with the Xcode from .xcode-version.
#
#   tools/check.sh            every step below, in this order: build and test tools/, then the test of westron's plugin
#                             hook and its installer for agy (tools: tools/westron-lint-hook-test.sh, plain bash with
#                             swift stubbed), the raw-values lint
#                             (raw-values), generate --check (generate), tokens check (tokens) and contrast
#                             (contrast), icons check (icons), spec check (spec), patterns check (patterns, after
#                             spec check, since it reads the contracts, the tokens and the icon registry), the API
#                             parity lint (api-parity, after spec check, since it reads the contracts), westron's site
#                             (site: tools/westron site builds it into .build/site/, without swift/, and checks that
#                             every page is there and every link and anchor resolves; CI keeps it as the artifact
#                             site-web), the test of the
#                             lock the Apple scripts queue on (locks: tools/apple/lock-test.sh, plain bash, so CI keeps
#                             it alive on Linux),
#                             the test of the pull request audit's scope and of a targeted nightly run's legs
#                             (audit-scope: tools/apple/audit-scope-test.sh and targeted-legs-test.sh, plain bash over the
#                             catalog's sources), the test of CI's scope of the Mac jobs (ci-scope:
#                             tools/apple/ci-scope-test.sh, plain bash over the Stop hook's rules and ci.yml), the test
#                             of the accessibility audit's retry machinery (a11y-retry: tools/apple/a11y-retry-test.sh,
#                             plain bash with xcrun stubbed), the test of the record of passes tools/apple/check.sh
#                             keeps (check-cache: tools/apple/check-cache-test.sh, plain bash and git in a scratch
#                             repository), the test of the snapshot matrix's comparison
#                             (pages: tools/apple/snapshot-pages-test.sh, macOS only, as it reads PNGs with ImageIO;
#                             skipped on Linux, and CI's job `snapshots` runs it in its macOS leg), the pin of the
#                             web's Playwright (web-image: every Playwright container image the workflows name is
#                             mcr.microsoft.com/playwright:v<version>-noble of the version platforms/web/package.json
#                             and package-lock.json pin, since the web references are recorded and checked in it)
#   tools/check.sh STEP …     those steps only, still in that order: the Stop hook runs the ones the changes touch
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

all_steps="tools raw-values generate tokens contrast icons spec patterns api-parity site locks audit-scope ci-scope"
all_steps+=" a11y-retry check-cache pages web-image"
for step in "$@"; do
  if [[ " $all_steps " != *" $step "* ]]; then
    echo "tools/check.sh: no step \"$step\"; the steps: $all_steps" >&2
    exit 2
  fi
done
selected=" ${*:-$all_steps} "
selected() { [[ "$selected" == *" $1 "* ]]; }

if [ "$(uname -s)" = Darwin ]; then
  # shellcheck source=tools/apple/xcode-env.sh
  source tools/apple/xcode-env.sh
fi

# The steps below call tools/westron, which would otherwise `swift run` the package on every call, about 3 s each to
# find nothing to build: once this script has built the package, they run that binary (WESTRON_TOOLS_BINARY, read by
# tools/westron). It is never taken from outside, and nothing here edits the tools' sources after the build, so no
# step can run a stale one.
unset WESTRON_TOOLS_BINARY
use_built_westron() {
  WESTRON_TOOLS_BINARY="$(swift build --package-path tools --show-bin-path)/westron"
  export WESTRON_TOOLS_BINARY
}

if selected tools; then
  echo "== tools: build and test"
  swift build --package-path tools
  use_built_westron
  swift test --package-path tools
  echo "== tools: westron's plugin hook and its agy installer (tools/westron-lint-hook-test.sh)"
  tools/westron-lint-hook-test.sh
fi
for step in raw-values generate tokens contrast icons spec patterns api-parity site; do
  if [ -z "${WESTRON_TOOLS_BINARY:-}" ] && selected "$step"; then
    echo "== tools/westron: build"
    swift build --package-path tools --product westron
    use_built_westron
  fi
done
if selected raw-values; then
  echo "== raw-values lint"
  tools/westron lint raw-values
fi
if selected generate; then
  echo "== generate --check"
  tools/westron generate --check
fi
if selected tokens; then
  echo "== tokens check"
  tools/westron tokens check
fi
if selected contrast; then
  echo "== tokens contrast (WCAG 2, every theme)"
  tools/westron tokens contrast
fi
if selected icons; then
  echo "== icons check"
  tools/westron icons check
fi
if selected spec; then
  echo "== spec check"
  tools/westron spec check
fi
if selected patterns; then
  echo "== patterns check"
  tools/westron patterns check
fi
if selected api-parity; then
  echo "== api-parity lint"
  tools/westron lint api-parity
fi
if selected site; then
  echo "== site: westron's site, built into .build/site/ and its links checked"
  tools/westron site --out .build/site
fi
if selected locks; then
  echo "== locks: the Apple scripts' lock (tools/apple/lock-test.sh)"
  tools/apple/lock-test.sh
fi
if selected audit-scope; then
  echo "== audit-scope: the pull request audit's entries and a targeted nightly run's legs" \
    "(tools/apple/audit-scope-test.sh, targeted-legs-test.sh)"
  tools/apple/audit-scope-test.sh
  tools/apple/targeted-legs-test.sh
fi
if selected ci-scope; then
  echo "== ci-scope: the Mac work CI runs for a change (tools/apple/ci-scope-test.sh)"
  tools/apple/ci-scope-test.sh
fi
if selected a11y-retry; then
  echo "== a11y-retry: the accessibility audit's retry and restart (tools/apple/a11y-retry-test.sh)"
  tools/apple/a11y-retry-test.sh
fi
if selected check-cache; then
  echo "== check-cache: the record of passes tools/apple/check.sh keeps (tools/apple/check-cache-test.sh)"
  tools/apple/check-cache-test.sh
fi
if selected pages; then
  if [ "$(uname -s)" = Darwin ]; then
    echo "== pages: the snapshot matrix's comparison (tools/apple/snapshot-pages-test.sh)"
    tools/apple/snapshot-pages-test.sh
  else
    echo "== pages: skipped, macOS only (ImageIO); CI's job snapshots runs it in its macOS leg"
  fi
fi
if selected web-image; then
  echo "== web-image: the workflows' Playwright image and the web's pinned Playwright (platforms/web/package.json)"
  web=platforms/web
  pinned="$(sed -nE 's#^ *"@playwright/test": *"([^"]+)",?$#\1#p' "$web/package.json")"
  if [ -z "$pinned" ]; then
    echo "web-image: $web/package.json pins no version of @playwright/test" >&2
    exit 1
  fi
  image="mcr.microsoft.com/playwright:v$pinned-noble"
  web_image_failed=0
  # The versions package-lock.json locks: the test runner and the two packages it brings, playwright and its core.
  locked="$(awk -F '"' '
    $2 ~ /^node_modules\/(@playwright\/test|playwright|playwright-core)$/ { package = $2; next }
    package != "" && $2 == "version" { print package " " $4; package = "" }' "$web/package-lock.json")"
  if [ "$(grep -c . <<< "$locked")" != 3 ] || grep -qv " $pinned\$" <<< "$locked"; then
    echo "web-image: $web/package-lock.json locks \"$(tr '\n' ';' <<< "$locked")\" where package.json pins $pinned" >&2
    web_image_failed=1
  fi
  for workflow in .github/workflows/ci.yml .github/workflows/snapshot-references.yml; do
    named="$(grep -oE "mcr\.microsoft\.com/playwright:[^ \"']*" "$workflow" | sort -u || true)"
    if [ -z "$named" ]; then
      echo "web-image: $workflow names no Playwright image; its web job runs in $image" >&2
      web_image_failed=1
    elif [ "$named" != "$image" ]; then
      echo "web-image: $workflow names \"$(tr '\n' ' ' <<< "$named")\" where package.json pins $pinned: $image" >&2
      web_image_failed=1
    fi
  done
  [ "$web_image_failed" = 0 ] || exit 1
  echo "web-image: ok: $image in both workflows; @playwright/test $pinned in package.json and package-lock.json"
fi
