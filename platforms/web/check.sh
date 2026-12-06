#!/usr/bin/env bash
# The web library's checks (platforms/web/README.md, "Checks"), headless, with the packages package-lock.json locks.
#
#   platforms/web/check.sh test [<playwright args>…]   each component's computed styles, behaviour and accessibility,
#                                                     and the Design System artifact's previews and the glyphs, in
#                                                     Chromium, WebKit and Firefox (--project=webkit: one browser)
#   platforms/web/check.sh render [--out <dir>]       the snapshot matrix in Chromium and WebKit, into <dir>
#                                                     (default .build/snapshot-matrix); prints the index page's path
#   platforms/web/check.sh compare <before> <after>   two renders, picture by picture; exit 1 when one differs
#   platforms/web/check.sh check                      the matrix against Snapshots/; only where the references were
#                                                     recorded, the CI runner: elsewhere exit 4, "the environment
#                                                     differs", so render and compare instead
#   platforms/web/check.sh record                     write what changed beyond the tolerance into Snapshots/, and
#                                                     remove what the matrix no longer makes (the CI runner only)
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
    # Every spec but the matrix's and compare's, which render and compare do: a component's spec is run once it exists.
    specs=()
    for spec in tests/*.spec.mjs; do
      case "$spec" in
        tests/matrix.spec.mjs | tests/compare.spec.mjs) ;;
        *) specs+=("$spec") ;;
      esac
    done
    exec "${playwright[@]}" "${specs[@]}" "$@"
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
    # Only a picture with no reference, or one that differs from its reference beyond the tolerance of
    # playwright.config.mjs, is written (Playwright's `changed`): a reference within the tolerance of its new picture
    # stays as it was, as Apple's record keeps it, so that a recording commits only what looks different.
    WESTRON_MATRIX_MODE=record "${playwright[@]}" tests/matrix.spec.mjs --project=chromium --project=webkit \
      --update-snapshots=changed
    # A reference whose picture the matrix no longer makes (Playwright writes, but never deletes) is removed: the
    # pictures' names as tests/matrix.spec.mjs makes them, filed as Playwright files them (each run of characters
    # other than letters, digits and "-" becomes one "-"). Every one of them must have its reference now, or these
    # names no longer follow the spec's, and nothing is removed.
    node --input-type=module - <<'EOF'
import { existsSync, readdirSync, rmSync } from "node:fs";
import { matrix, pages } from "./tests/support.mjs";
const files = new Set();
for (const sheet of pages) {
  const names = matrix.themes.map((theme) => `${sheet.component}.${sheet.sheet}.${theme}`);
  for (const size of matrix.textSizes) names.push(`${sheet.component}.${sheet.sheet}.light.${size.name}`);
  for (const name of names) files.add(`${name.replace(/[^-0-9A-Za-z]+/g, "-")}.png`);
}
for (const browser of ["chromium", "webkit"]) {
  const missing = [...files].filter((file) => !existsSync(`Snapshots/${browser}/${file}`));
  if (missing.length > 0) {
    console.error(`check.sh: record: no reference ${browser}/${missing[0]} (and ${missing.length - 1} more) after `
      + "recording: the names here no longer follow tests/matrix.spec.mjs; nothing was removed");
    process.exit(1);
  }
}
for (const browser of ["chromium", "webkit"]) {
  for (const file of readdirSync(`Snapshots/${browser}`).sort()) {
    if (files.has(file)) continue;
    rmSync(`Snapshots/${browser}/${file}`, { recursive: true, force: true });
    console.log(`check.sh: record: removed ${browser}/${file}, which the matrix no longer makes`);
  }
}
EOF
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
