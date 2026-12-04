#!/usr/bin/env bash
# Tests tools/apple/ci-scope.sh, which decides the Mac work a change needs in CI (.github/workflows/ci.yml, the job
# `mac-scope`): plain bash, grep and awk, so tools/check.sh runs it on macOS and on Linux (step ci-scope). A second or
# two.
#
#   tools/apple/ci-scope-test.sh
#
# Cases:
#   - a table of changed path sets and the names the script sets true for them: documents only (no Mac job), one
#     component's WestronUI file (package, package-ios, platforms, snapshots, and the tools' tests, which read
#     WestronUI's sources, but not the catalog), its catalog page, its contract, tools/ only, the references only
#     (snapshots and nothing else), the snapshot matrix's scripts, the simulator's, check.sh, the toolchain, Git LFS's
#     settings, the other workflows, and fail open: ci.yml, this scope or the hook's rules, an unknown top-level path or
#     an unknown file in a known directory, each alone or among documents, run everything;
#   - ci.yml uses only the names the script prints, and the job `mac-scope` passes each of them on from its step;
#   - the script fails, rather than selecting nothing, when the hook prints none of the rules it reads.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"
script=tools/apple/ci-scope.sh
workflow=.github/workflows/ci.yml
failures=0

fail() {
  echo "ci-scope-test: FAIL: $*" >&2
  failures=$((failures + 1))
}
ok() { echo "ci-scope-test: ok: $*"; }

all="apple format package package_ios tools_macos platforms catalog snapshots"

# expect <label> <expected true names, space-separated, or "nothing"> <path>…: feeds the paths to the script and
# compares the names it sets true, in its order.
expect() {
  local label="$1" expected="$2" output got
  shift 2
  if ! output="$(printf '%s\n' "$@" | "$script" 2> /dev/null)"; then
    fail "$label: the script failed"
    return
  fi
  got="$(awk -F= '$2 == "true" { printf "%s%s", sep, $1; sep = " " }' <<< "$output")"
  [ "$expected" = nothing ] && expected=""
  if [ "$got" = "$expected" ]; then
    ok "$label → ${expected:-nothing}"
  else
    fail "$label → \"$got\", expected \"$expected\""
  fi
}

ui=platforms/apple/Sources/WestronUI
catalog=platforms/apple/Sources/WestronCatalog

# Documents only: no Mac job.
expect "documents only" nothing \
  AGENTS.md CHANGELOG.md decisions/0008-apple-toolchain-and-catalog.md reports/final-report.md \
  .claude/rules/tools.md .claude/agents/spec-reviewer.md .claude/settings.json .claude/test-command \
  spec/components/chip/decisions.md platforms/apple/README.md platforms/apple/Snapshots/README.md tools/README.md
expect "the other workflows" nothing \
  .github/workflows/accessibility-audit.yml .github/workflows/snapshot-references.yml
expect "Linux-only scripts and their tests" nothing \
  tools/apple/audit-scope.sh tools/apple/audit-scope-test.sh tools/apple/lock-test.sh tools/apple/ci-scope-test.sh \
  tools/apple/catalog-screenshot.sh
expect "the generated agent context" nothing \
  plugins/westron/skills/westron/context/tokens.md llms.txt
expect "nothing changed" nothing ""

# One component.
expect "a component's WestronUI file" "apple format package package_ios tools_macos platforms snapshots" \
  "$ui/Chip/ChipStyles.swift"
expect "a component's catalog page" "apple format package package_ios platforms catalog snapshots" \
  "$catalog/Components/ChipPages.swift"
expect "a component's contract" "apple package package_ios tools_macos" spec/components/chip/chip.spec.yaml
expect "a component: contract, code, generated, page, documents" \
  "apple format package package_ios tools_macos platforms catalog snapshots" \
  spec/components/chip/chip.spec.yaml spec/components/chip/decisions.md "$ui/Chip/ChipStyles.swift" \
  "$ui/Generated/Chip+Contract.swift" "$catalog/Generated/Chip+Matrix.swift" "$catalog/Components/ChipPages.swift" \
  decisions/0014-core-components-and-composition.md
expect "a token file" "apple tools_macos" tokens/color.json
expect "the design language" "apple tools_macos" design-language/03-color.md
expect "a pattern" "apple package package_ios tools_macos" spec/patterns/empty-state.md
expect "a unit test of WestronUI" "apple format package package_ios" \
  platforms/apple/Tests/WestronUITests/ChipTests.swift
expect "a snapshot test" "apple format package package_ios catalog snapshots" \
  platforms/apple/Tests/WestronSnapshotTests/SnapshotMatrixRenderTests.swift
expect "the catalog app" "apple catalog snapshots" platforms/apple/Catalog/Catalog.xcodeproj/project.xcproj
# The raw-values lint's plugin and settings: the hook's rules give them to the tools' tests too (decisions/0019).
expect "the lint's plugin" "apple format package package_ios tools_macos" \
  platforms/apple/Plugins/WestronLintPlugin/WestronLintPlugin.swift

# tools/ only.
expect "the tools' Swift" "apple format tools_macos" tools/Sources/WestronTools/Generate.swift \
  tools/Tests/WestronToolsTests/GenerateTests.swift
expect "the tools' schemas and check.sh" "apple tools_macos" tools/Schemas/contract.schema.json tools/check.sh

# The references only: snapshots and nothing else on a Mac.
expect "the references only" snapshots \
  platforms/apple/Snapshots/ios/chip.default.light.png platforms/apple/Snapshots/ios/environment.json \
  platforms/apple/Snapshots/macos/chip.default.light.png platforms/apple/Snapshots/macos/environment.json
expect "the references and documents" snapshots platforms/apple/Snapshots/ios/chip.default.light.png AGENTS.md

# The scripts in tools/apple/.
expect "the snapshot matrix's script" snapshots tools/apple/snapshot-matrix.sh
expect "the comparison and its test" snapshots tools/apple/snapshot-pages.swift tools/apple/snapshot-pages-test.sh
expect "the simulator and the lock" "apple package_ios snapshots" tools/apple/simulator.sh tools/apple/lock.sh
expect "check.sh" "apple format package package_ios platforms catalog" tools/apple/check.sh
expect "the input source tool" "apple format package package_ios" tools/apple/input-source.swift
expect "the swift-format settings" "apple format" .swift-format
expect "the lint's settings" "apple package package_ios tools_macos" westron-lint.json

# What every check reads.
expect "the pinned Xcode" "$all" .xcode-version
expect "the Xcode script" "$all" tools/apple/xcode-env.sh
expect "the package manifest" "apple format package package_ios tools_macos platforms catalog snapshots" Package.swift
expect "Git LFS's settings" snapshots .lfsconfig .gitattributes

# Fail open.
expect "ci.yml" "$all" .github/workflows/ci.yml
expect "ci.yml among documents" "$all" AGENTS.md .github/workflows/ci.yml
expect "this scope" "$all" tools/apple/ci-scope.sh
expect "the hook's rules" "$all" .claude/hooks/stop-checks.sh
expect "an unknown top-level path" "$all" Makefile
expect "an unknown top-level directory among documents" "$all" AGENTS.md docs/guide.txt
expect "an unknown file in tools/apple/" "$all" tools/apple/new-tool.sh
expect "an unknown file under platforms/apple/" "$all" platforms/apple/Brewfile

# ci.yml uses only the names the script prints, and the job mac-scope passes each on from its step `scope`.
names="$(printf '%s\n' AGENTS.md | "$script" | cut -d= -f1)"
printed="$(tr '\n' ' ' <<< "$names")"
[ "$printed" = "$all " ] || fail "the script prints \"$printed\", expected \"$all \""
used="$(grep -oE 'needs\.mac-scope\.outputs\.[A-Za-z_]+' "$workflow" | sed 's/.*\.//' | sort -u)"
[ -n "$used" ] || fail "$workflow uses no needs.mac-scope.outputs"
for name in $used; do
  grep -qx "$name" <<< "$names" || fail "$workflow uses needs.mac-scope.outputs.$name, which the script does not print"
done
for name in $names; do
  if grep -qE "^      $name: \\$\\{\\{ steps\\.scope\\.outputs\\.$name \\}\\}$" "$workflow"; then
    ok "mac-scope passes $name on"
  else
    fail "the job mac-scope in $workflow does not pass on $name (\"$name: \${{ steps.scope.outputs.$name }}\")"
  fi
done

# Without the hook's rules the script fails: CI then runs every Mac job.
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
mkdir -p "$scratch/tools/apple" "$scratch/.claude/hooks"
cp "$script" "$scratch/tools/apple/"
printf '#!/usr/bin/env bash\nexit 0\n' > "$scratch/.claude/hooks/stop-checks.sh"
chmod +x "$scratch/.claude/hooks/stop-checks.sh"
if printf 'AGENTS.md\n' | "$scratch/tools/apple/ci-scope.sh" > /dev/null 2>&1; then
  fail "the script passed with no rules from the hook"
else
  ok "no rules from the hook → the script fails"
fi

if [ "$failures" -gt 0 ]; then
  echo "ci-scope-test: $failures failed" >&2
  exit 1
fi
echo "ci-scope-test: all passed"
