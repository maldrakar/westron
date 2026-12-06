#!/usr/bin/env bash
# The web library's checks (platforms/web/README.md, "Checks"), headless, with the packages package-lock.json locks.
#
#   platforms/web/check.sh test [<playwright args>…]   Button's computed styles, behaviour and accessibility, and
#                                                     the Design System artifact's previews, in Chromium, WebKit
#                                                     and Firefox (--project=webkit: one browser)
#   platforms/web/check.sh render [--out <dir>]       the snapshot matrix in Chromium and WebKit, into <dir>
#                                                     (default .build/snapshot-matrix); prints the index page's path
#   platforms/web/check.sh compare <before> <after>   two renders, picture by picture; exit 1 when one differs
#   platforms/web/check.sh check                      the matrix against Snapshots/; only where the references were
#                                                     recorded, the CI runner: elsewhere exit 4, "the environment
#                                                     differs", so render and compare instead
#   platforms/web/check.sh record                     write Snapshots/ again (the CI runner only)
#   platforms/web/check.sh environment                print the environment a render is made in
#
# Before the first run, once: `npm ci` here, then `npx playwright install chromium webkit firefox` (README).
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
cd "$here"

usage() {
  sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//' >&2
  exit 2
}

[[ $# -ge 1 ]] || usage
command="$1"
shift

if [[ ! -x node_modules/.bin/playwright ]]; then
  echo "check.sh: no node_modules: run \`npm ci\` in platforms/web first (README, \"Checks\")" >&2
  exit 2
fi
wanted="$(tr -d '[:space:]' < .nvmrc)"
current="$(node --version | sed 's/^v//; s/\..*//')"
if [[ "$current" != "$wanted" ]]; then
  echo "check.sh: warning: Node $(node --version), not the line .nvmrc pins ($wanted)" >&2
fi

playwright=(node_modules/.bin/playwright test)
# The tests' server is on 127.0.0.1: never through a proxy the environment names.
export NO_PROXY="${NO_PROXY:+$NO_PROXY,}127.0.0.1" no_proxy="${no_proxy:+$no_proxy,}127.0.0.1"

environment() {
  node --input-type=module -e '
    import { readFileSync } from "node:fs";
    import { arch, platform } from "node:os";
    const version = JSON.parse(readFileSync("node_modules/@playwright/test/package.json", "utf8")).version;
    console.log(JSON.stringify({
      image: process.env.WESTRON_PLAYWRIGHT_IMAGE ?? null,
      os: `${platform()}-${arch()}`,
      playwright: version,
    }, null, 2));
  '
}

case "$command" in
  test)
    exec "${playwright[@]}" tests/button.spec.mjs tests/a11y.spec.mjs tests/design-system.spec.mjs "$@"
    ;;
  render)
    out=".build/snapshot-matrix"
    if [[ "${1:-}" == "--out" ]]; then
      [[ $# -ge 2 ]] || usage
      out="$2"
      shift 2
    fi
    [[ $# -eq 0 ]] || usage
    mkdir -p "$out"
    out="$(cd "$out" && pwd)"
    rm -rf "$out/chromium" "$out/webkit"
    WESTRON_MATRIX_MODE=render WESTRON_MATRIX_OUT="$out" \
      "${playwright[@]}" tests/matrix.spec.mjs --project=chromium --project=webkit
    environment > "$out/environment.json"
    node --input-type=module - "$out" <<'EOF'
import { readdirSync, writeFileSync } from "node:fs";
const out = process.argv[2];
let html = '<!doctype html><html lang="en"><meta charset="utf-8"><title>westron web snapshot matrix</title>'
  + '<style>body{font:14px system-ui;margin:24px}img{max-width:100%;border:1px solid #ccc}</style><main>'
  + '<h1>westron web snapshot matrix</h1>';
for (const browser of ["chromium", "webkit"]) {
  html += `<h2>${browser}</h2>`;
  for (const name of readdirSync(`${out}/${browser}`).sort()) {
    html += `<figure><figcaption>${name}</figcaption><img src="${browser}/${name}" alt="${name}"></figure>`;
  }
}
writeFileSync(`${out}/index.html`, html + "</main></html>\n");
EOF
    echo "$out/index.html"
    ;;
  compare)
    [[ $# -eq 2 ]] || usage
    before="$(cd "$1" && pwd)"
    after="$(cd "$2" && pwd)"
    WESTRON_COMPARE_REFERENCE="$before" WESTRON_COMPARE_ACTUAL="$after" \
      "${playwright[@]}" tests/compare.spec.mjs --project=chromium --update-snapshots=none || {
        echo "check.sh: compare: the renders differ (the report above names each picture)" >&2
        exit 1
      }
    ;;
  check | record)
    if [[ "$command" == record && -z "${CI:-}" ]]; then
      echo "check.sh: record: the references are recorded on the CI runner only (decisions/0020, point 4.3)" >&2
      exit 4
    fi
    if [[ "$command" == check ]]; then
      recorded="Snapshots/environment.json"
      if [[ -z "${CI:-}" || ! -f "$recorded" ]] || [[ "$(environment)" != "$(cat "$recorded")" ]]; then
        echo "check.sh: check: the environment differs from the one the references were recorded in (the CI" >&2
        echo "runner's, decisions/0020, point 4.3): render before and after a change and compare the two instead." >&2
        echo "recorded: $(cat "$recorded" 2>/dev/null | tr -d '\n' || echo none)" >&2
        echo "here:     $(environment | tr -d '\n')" >&2
        exit 4
      fi
      exec env WESTRON_MATRIX_MODE=check "${playwright[@]}" tests/matrix.spec.mjs --project=chromium --project=webkit \
        --update-snapshots=none
    fi
    WESTRON_MATRIX_MODE=record "${playwright[@]}" tests/matrix.spec.mjs --project=chromium --project=webkit \
      --update-snapshots=all
    mkdir -p Snapshots
    environment > Snapshots/environment.json
    ;;
  environment)
    environment
    ;;
  *)
    usage
    ;;
esac
