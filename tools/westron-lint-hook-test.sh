#!/usr/bin/env bash
# Tests plugins/westron/hooks/westron-lint.sh, westron's PostToolUse hook in a product, and plugins/westron/install-agy.sh,
# its installer for Antigravity CLI (agy) at the project level (#229, #316): plain bash in scratch directories, with a
# fake `swift` that answers `swift package westron-lint <file>` as the lint and its plugin do, so it runs in seconds on
# macOS and on Linux, where tools/check.sh runs it (step tools).
#
#   tools/westron-lint-hook-test.sh
#
# The hook is run with the JSON reader it picks here (jq, plutil or python3) alone on PATH, and with none, where it
# reads its input by pattern (WESTRON_HOOK_TEST_READERS="jq plutil python3 none": each of those that is installed). Cases, for Claude Code's input (tool_input.file_path, cwd,
# session_id): a listed Swift or CSS file with a raw value exits 2 with the findings on stderr; a clean listed file, an
# unlisted one and a product without westron-lint.json exit 0 with nothing; a package where `swift package
# westron-lint` does not exist gives its note (hookSpecificOutput.additionalContext) once per session and directory.
# For agy's (toolCall.args.Path or TargetFile, cwd, workspacePaths, conversationId, result, error): it always exits 0
# with JSON on stdout, {"overwriteResult": …} with the tool's result and the findings, or the note once per
# conversation and directory, and {} otherwise, a failed edit included; a relative path from a subdirectory finds the
# westron-lint.json at the workspace root, and without workspacePaths stops at cwd.
#
# The installer: a copy into a scratch project's .agents/plugins/westron and its entry in .agents/plugins.json; a copy
# again, which removes what the previous one had and the plugin no longer has; an existing plugins.json merged, its
# other entries and keys kept, with jq and with python3 where each is installed; --checkout; the refusal to copy the
# plugin onto itself; and, where agy is installed, `agy plugin validate` of plugins/westron and of the copy.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
hook="$root/plugins/westron/hooks/westron-lint.sh"
installer="$root/plugins/westron/install-agy.sh"
work="$(mktemp -d "${TMPDIR:-/tmp}/westron-lint-hook-test.XXXXXX")"
work="$(cd -P "$work" && pwd -P)"
trap 'rm -rf "$work"' EXIT
unset CLAUDE_PROJECT_DIR
failures=0

fail() {
  echo "westron-lint-hook-test: FAIL: $*" >&2
  failures=$((failures + 1))
}
ok() { echo "westron-lint-hook-test: ok: $*"; }
check() {
  local what="$1"
  shift
  if "$@"; then ok "$what"; else fail "$what"; fi
}
contains() { [[ "$1" == *"$2"* ]]; }

# A directory of links to the named tools, for a PATH with those alone.
toolbox() {
  local dir="$1" tool
  shift
  mkdir -p "$dir"
  for tool in "$@"; do ln -sf "$(command -v "$tool")" "$dir/$tool"; done
}

# The fake swift: `swift package westron-lint <file>` in the package's directory. A package with a file .no-westron
# lacks the command, as SwiftPM says it; a file under an Unlisted/ directory is one the list does not cover, which the
# lint skips; a file with RAW in it has a raw value, reported as the lint and its plugin write it (ProductAgentsTests
# holds the hook to their real wording). Each call is logged.
mkdir -p "$work/fake"
cat > "$work/fake/swift" << 'EOF'
#!/bin/sh
echo "$*" >> "$FAKE_SWIFT_LOG"
[ "$1 $2" = "package westron-lint" ] || exit 64
if [ -f .no-westron ]; then
  echo "error: Unknown subcommand or plugin name 'westron-lint'"
  echo "Usage: swift package <options> <subcommand>"
  exit 1
fi
case "$3" in */Unlisted/*)
  echo "westron-lint: files checked: 0, exceptions: 0, violations: 0"
  exit 0
  ;;
esac
if grep -q RAW "$3"; then
  echo "Building for debugging..."
  echo "[1/3] Compiling WestronLint Lint.swift"
  echo "$3:1:9: raw value (.padding(12)): use a token of space"
  echo "westron-lint: files checked: 1, exceptions: 0, violations: 1"
  echo "error: westron-lint: exit 1, raw values found"
  exit 1
fi
echo "westron-lint: files checked: 1, exceptions: 0, violations: 0"
EOF
chmod +x "$work/fake/swift"
export FAKE_SWIFT_LOG="$work/swift.log"

# The tools the hook needs beyond its JSON reader.
hook_tools=(bash sed awk grep tr cat head tail dirname basename readlink mktemp wc sleep rm find cksum id mkdir)

# The products: one with a westron-lint.json that lists Sources/App and Styles, one without, one whose package lacks
# the command.
product="$work/product"
mkdir -p "$product/Sources/App" "$product/Sources/Unlisted" "$product/Styles"
printf '{"rawValues": {"paths": ["Sources/App", "Styles"]}}\n' > "$product/westron-lint.json"
printf 'let row = Text("x").padding(12) // RAW\n' > "$product/Sources/App/Row.swift"
printf 'let row = Text("x")\n' > "$product/Sources/App/Clean.swift"
printf '.row { padding: 12px; } /* RAW */\n' > "$product/Styles/app.css"
printf 'let other = Text("x").padding(12) // RAW\n' > "$product/Sources/Unlisted/Other.swift"
plain="$work/plain"
mkdir -p "$plain/Sources"
printf 'let row = Text("x").padding(12) // RAW\n' > "$plain/Sources/View.swift"
broken="$work/broken"
mkdir -p "$broken/Sources"
printf '{"rawValues": {"paths": ["Sources"]}}\n' > "$broken/westron-lint.json"
: > "$broken/.no-westron"
printf 'let row = Text("x")\n' > "$broken/Sources/View.swift"

# Runs the hook with PATH=$1 and $2 on stdin, in the plugin's directory as agy runs it; sets out, err, status, calls.
run_hook() {
  : > "$FAKE_SWIFT_LOG"
  set +e
  out="$(cd "$root/plugins/westron" && PATH="$1" TMPDIR="$tmp" "$hook" <<< "$2" 2> "$work/stderr")"
  status=$?
  set -e
  err="$(cat "$work/stderr")"
  calls="$(wc -l < "$FAKE_SWIFT_LOG" | tr -d ' ')"
}

# Whether $1 is one JSON object, where a parser is installed (else only its first character is checked).
valid_json() {
  if command -v jq > /dev/null 2>&1; then
    jq -e 'type == "object"' <<< "$1" > /dev/null 2>&1
  elif command -v python3 > /dev/null 2>&1; then
    python3 -I -c 'import json, sys; assert isinstance(json.loads(sys.argv[1]), dict)' "$1" 2> /dev/null
  else
    [[ "$1" == "{"* ]]
  fi
}

claude_input() { # <session> <cwd> <file>
  printf '{"session_id": "%s", "cwd": "%s", "hook_event_name": "PostToolUse", "tool_name": "Edit", "tool_input": {"file_path": "%s", "old_string": "a", "new_string": "b"}}' \
    "$1" "$2" "$3"
}
agy_input() { # <conversation> <cwd> <workspacePaths, as JSON> <args, as JSON> <result> <error>
  printf '{"hookEventName": "PostToolUse", "cwd": "%s", "conversationId": "%s", "workspacePaths": %s, "toolCall": {"id": "toolu_01", "name": "edit_file", "args": %s}, "result": "%s", "error": "%s"}' \
    "$2" "$1" "$3" "$4" "$5" "$6"
}

# The first reader the hook would pick here, and none. WESTRON_HOOK_TEST_READERS="jq plutil python3 none" runs
# others too, those of them that are installed.
readers=()
for reader in ${WESTRON_HOOK_TEST_READERS:-jq plutil python3}; do
  [ "$reader" = none ] || command -v "$reader" > /dev/null 2>&1 || continue
  readers+=("$reader")
  [ -n "${WESTRON_HOOK_TEST_READERS:-}" ] || break
done
[ -n "${WESTRON_HOOK_TEST_READERS:-}" ] || readers+=(none)

for reader in "${readers[@]}"; do
  bin="$work/bin-$reader"
  if [ "$reader" = none ]; then toolbox "$bin" "${hook_tools[@]}"; else toolbox "$bin" "${hook_tools[@]}" "$reader"; fi
  path="$work/fake:$bin"
  tmp="$work/tmp-$reader"
  mkdir -p "$tmp"
  echo "== the hook, JSON read by $reader"

  # Claude Code.
  run_hook "$path" "$(claude_input s1 "$product" "$product/Sources/App/Row.swift")"
  check "$reader: Claude Code, a raw value in a listed Swift file: exit 2, the findings on stderr" \
    eval '[ "$status" = 2 ] && [ -z "$out" ] && contains "$err" "found problems in Sources/App/Row.swift" && contains "$err" ": raw value ("'
  check "$reader: Claude Code: SwiftPM's progress left out" eval '! contains "$err" "[1/3]" && ! contains "$err" "Building for"'
  run_hook "$path" "$(claude_input s1 "$product" "Styles/app.css")"
  check "$reader: Claude Code, a raw value in a listed CSS file, a relative path: exit 2, the findings on stderr" \
    eval '[ "$status" = 2 ] && [ -z "$out" ] && contains "$err" "found problems in Styles/app.css"'
  run_hook "$path" "$(claude_input s1 "$product" "$product/Sources/App/Clean.swift")"
  check "$reader: Claude Code, a clean listed file: exit 0, nothing" eval '[ "$status" = 0 ] && [ -z "$out$err" ] && [ "$calls" = 1 ]'
  run_hook "$path" "$(claude_input s1 "$product" "$product/Sources/Unlisted/Other.swift")"
  check "$reader: Claude Code, an unlisted file: exit 0, nothing" eval '[ "$status" = 0 ] && [ -z "$out$err" ]'
  if [ "$reader" != none ]; then
    check "$reader: Claude Code, an unlisted file: the lint does not run" eval '[ "$calls" = 0 ]'
  fi
  run_hook "$path" "$(claude_input s1 "$plain" "$plain/Sources/View.swift")"
  check "$reader: Claude Code, no westron-lint.json: exit 0, nothing, no lint" \
    eval '[ "$status" = 0 ] && [ -z "$out$err" ] && [ "$calls" = 0 ]'
  run_hook "$path" "$(claude_input s1 "$product" "$product/westron-lint.json")"
  check "$reader: Claude Code, neither Swift nor CSS: exit 0, nothing" eval '[ "$status" = 0 ] && [ -z "$out$err" ] && [ "$calls" = 0 ]'
  run_hook "$path" "$(claude_input s1 "$broken" "$broken/Sources/View.swift")"
  check "$reader: Claude Code, no westron-lint command: exit 0, the note" \
    eval '[ "$status" = 0 ] && valid_json "$out" && contains "$out" "\"additionalContext\": \"westron: the raw-values lint could not run" && contains "$out" "does not exist there"'
  run_hook "$path" "$(claude_input s1 "$broken" "$broken/Sources/View.swift")"
  check "$reader: Claude Code, no westron-lint command again, same session: silent" eval '[ "$status" = 0 ] && [ -z "$out$err" ]'
  run_hook "$path" "$(claude_input s2 "$broken" "$broken/Sources/View.swift")"
  check "$reader: Claude Code, no westron-lint command, another session: the note again" \
    eval '[ "$status" = 0 ] && contains "$out" "additionalContext"'

  # agy.
  workspace="[\"$product\"]"
  run_hook "$path" "$(agy_input c1 "$product" "$workspace" '{"Path": "Sources/App/Row.swift"}' "Edited Sources/App/Row.swift" "")"
  check "$reader: agy, a raw value in a listed Swift file: exit 0, overwriteResult with the result and the findings" \
    eval '[ "$status" = 0 ] && valid_json "$out" && contains "$out" "{\"overwriteResult\": \"Edited Sources/App/Row.swift\\n\\nwestron: the raw-values lint found problems in Sources/App/Row.swift" && contains "$out" ": raw value ("'
  run_hook "$path" "$(agy_input c1 "$product" "$workspace" "{\"TargetFile\": \"$product/Styles/app.css\"}" "" "")"
  check "$reader: agy, a raw value in a listed CSS file (TargetFile), no result: \"Edited <file>.\" and the findings" \
    eval '[ "$status" = 0 ] && valid_json "$out" && contains "$out" "{\"overwriteResult\": \"Edited $product/Styles/app.css.\\n\\nwestron: the raw-values lint found problems in Styles/app.css"'
  run_hook "$path" "$(agy_input c1 "$product/Sources/App" "$workspace" '{"Path": "Row.swift"}' "Edited Row.swift" "")"
  check "$reader: agy, from a subdirectory: the workspace's westron-lint.json" \
    eval '[ "$status" = 0 ] && contains "$out" "found problems in Sources/App/Row.swift"'
  run_hook "$path" "$(agy_input c1 "$product/Sources/App" "[]" '{"Path": "Row.swift"}' "Edited Row.swift" "")"
  check "$reader: agy, from a subdirectory with no workspace: stops at cwd, {}" \
    eval '[ "$status" = 0 ] && [ "$out" = "{}" ] && [ "$calls" = 0 ]'
  run_hook "$path" "$(agy_input c1 "$product" "$workspace" '{"Path": "Sources/App/Row.swift"}' "" "file not found")"
  check "$reader: agy, a failed edit: {}, no lint" eval '[ "$status" = 0 ] && [ "$out" = "{}" ] && [ "$calls" = 0 ]'
  run_hook "$path" "$(agy_input c1 "$product" "$workspace" '{"Path": "Sources/App/Clean.swift"}' "Edited" "")"
  check "$reader: agy, a clean listed file: {}" eval '[ "$status" = 0 ] && [ "$out" = "{}" ] && [ "$calls" = 1 ]'
  run_hook "$path" "$(agy_input c1 "$product" "$workspace" '{"Path": "Sources/Unlisted/Other.swift"}' "Edited" "")"
  check "$reader: agy, an unlisted file: {}" eval '[ "$status" = 0 ] && [ "$out" = "{}" ]'
  run_hook "$path" "$(agy_input c1 "$plain" "[\"$plain\"]" '{"Path": "Sources/View.swift"}' "Edited" "")"
  check "$reader: agy, no westron-lint.json: {}" eval '[ "$status" = 0 ] && [ "$out" = "{}" ] && [ "$calls" = 0 ]'
  run_hook "$path" "$(agy_input c1 "$product" "$workspace" '{"Path": "README.md"}' "Edited" "")"
  check "$reader: agy, neither Swift nor CSS: {}" eval '[ "$status" = 0 ] && [ "$out" = "{}" ]'
  run_hook "$path" "$(agy_input c1 "$broken" "[\"$broken\"]" '{"Path": "Sources/View.swift"}' "Edited Sources/View.swift" "")"
  check "$reader: agy, no westron-lint command: overwriteResult with the result and the note" \
    eval '[ "$status" = 0 ] && valid_json "$out" && contains "$out" "{\"overwriteResult\": \"Edited Sources/View.swift\\n\\nwestron: the raw-values lint could not run" && contains "$out" "does not exist there"'
  run_hook "$path" "$(agy_input c1 "$broken" "[\"$broken\"]" '{"Path": "Sources/View.swift"}' "Edited Sources/View.swift" "")"
  check "$reader: agy, no westron-lint command again, same conversation: {}" eval '[ "$status" = 0 ] && [ "$out" = "{}" ]'
done

# The installer.
echo "== install-agy.sh"
canon() { # a JSON file in one line, keys in their order
  if command -v jq > /dev/null 2>&1; then
    jq -c . "$1"
  else
    python3 -I -c 'import json, sys; print(json.dumps(json.load(open(sys.argv[1])), separators=(",", ":")))' "$1"
  fi
}
parser=yes
command -v jq > /dev/null 2>&1 || command -v python3 > /dev/null 2>&1 || parser=no
install_tools=(bash sed mkdir cp find rm mv mktemp chmod dirname tr)
toolbox "$work/install-bin" "${install_tools[@]}"

first="$work/first"
mkdir -p "$first"
set +e
PATH="$work/install-bin" "$installer" --project "$first" > "$work/stdout" 2> "$work/stderr"
status=$?
set -e
copy="$first/.agents/plugins/westron"
check "install: a fresh project, no JSON tool needed: exit 0" eval '[ "$status" = 0 ]'
check "install: the copy has plugin.json, hooks.json, hooks/, skills/ and install-agy.sh" \
  eval '[ -f "$copy/plugin.json" ] && [ -f "$copy/hooks.json" ] && [ -x "$copy/hooks/westron-lint.sh" ] && [ -f "$copy/skills/westron/SKILL.md" ] && [ -x "$copy/install-agy.sh" ]'
check "install: the copy leaves out .claude-plugin" eval '[ ! -e "$copy/.claude-plugin" ]'
check "install: plugins.json lists .agents/plugins for westron" \
  eval 'tr -d " \n" < "$first/.agents/plugins.json" | grep -qF "{\"entries\":[{\"path\":\".agents/plugins\",\"include_only\":[\"westron\"]}]}"'
if [ "$parser" = yes ]; then
  check "install: plugins.json is JSON" eval '[ "$(canon "$first/.agents/plugins.json")" = "{\"entries\":[{\"path\":\".agents/plugins\",\"include_only\":[\"westron\"]}]}" ]'
fi
touch "$copy/stale.txt" "$copy/skills/.DS_Store"
PATH="$work/install-bin" "$installer" "$first" > /dev/null
check "install again: what the plugin does not have is gone" eval '[ ! -e "$copy/stale.txt" ] && [ ! -e "$copy/skills/.DS_Store" ] && [ -f "$copy/plugin.json" ]'
check "install again: no temporary directory left" eval '[ -z "$(find "$first/.agents/plugins" -mindepth 1 -maxdepth 1 -name ".*")" ]'
set +e
"$copy/install-agy.sh" --project "$first" > /dev/null 2> "$work/stderr"
status=$?
set -e
check "install: the copy onto itself is refused" eval '[ "$status" = 1 ] && grep -q "is this plugin itself" "$work/stderr" && [ -f "$copy/plugin.json" ]'
set +e
PATH="$work/install-bin" "$installer" --checkout "$first" > /dev/null 2> "$work/stderr"
status=$?
set -e
check "install --checkout: over westron-only plugins.json, no JSON tool needed" \
  eval '[ "$status" = 0 ] && tr -d " \t\r\n" < "$first/.agents/plugins.json" | grep -qF "{\"entries\":[{\"path\":\".build/checkouts/westron/plugins\",\"include_only\":[\"westron\"]}]}"'
unmerged="$work/unmerged"
mkdir -p "$unmerged/.agents"
printf '{"entries":[{"path":".agents/other"}]}\n' > "$unmerged/.agents/plugins.json"
set +e
PATH="$work/install-bin" "$installer" --project "$unmerged" > /dev/null 2> "$work/stderr"
status=$?
set -e
check "install: plugins.json with another entry needs jq or python3, left untouched" \
  eval '[ "$status" = 1 ] && [ "$(cat "$unmerged/.agents/plugins.json")" = "{\"entries\":[{\"path\":\".agents/other\"}]}" ] && grep -q "merging it needs jq or python3" "$work/stderr"'

for merger in jq python3; do
  command -v "$merger" > /dev/null 2>&1 || { echo "westron-lint-hook-test: no $merger, so plugins.json is not merged by it here"; continue; }
  bin="$work/install-$merger"
  toolbox "$bin" "${install_tools[@]}" "$merger"
  merged="$work/merged-$merger"
  mkdir -p "$merged/.agents"
  cat > "$merged/.agents/plugins.json" << 'EOF'
{
  "inherits": true,
  "entries": [
    {"path": ".agents/other"},
    {"path": "./.agents/plugins/", "include_only": ["foo"]},
    {"path": ".build/checkouts/westron/plugins", "include_only": ["westron"]}
  ]
}
EOF
  PATH="$bin" "$installer" --project "$merged" > /dev/null
  expected='{"inherits":true,"entries":[{"path":".agents/other"},{"path":"./.agents/plugins/","include_only":["foo","westron"]}]}'
  check "install ($merger): plugins.json merged, the other entries and inherits kept, the checkout's entry out" \
    eval '[ "$(canon "$merged/.agents/plugins.json")" = "$expected" ]'
  PATH="$bin" "$installer" --project "$merged" > /dev/null
  check "install ($merger) again: the same plugins.json" eval '[ "$(canon "$merged/.agents/plugins.json")" = "$expected" ]'
  set +e
  PATH="$bin" "$installer" --checkout --project "$merged" > /dev/null 2> "$work/stderr"
  status=$?
  set -e
  check "install --checkout ($merger): the checkout listed, westron out of the copy's entry" \
    eval '[ "$status" = 0 ] && [ "$(canon "$merged/.agents/plugins.json")" = "{\"inherits\":true,\"entries\":[{\"path\":\".agents/other\"},{\"path\":\"./.agents/plugins/\",\"include_only\":[\"foo\"]},{\"path\":\".build/checkouts/westron/plugins\",\"include_only\":[\"westron\"]}]}" ]'
  check "install --checkout ($merger): says to resolve the package, and that the old copy is no longer listed" \
    eval 'grep -q "run swift package resolve" "$work/stderr" && grep -q "no longer listed" "$work/stderr"'
  printf '[1, 2]\n' > "$merged/.agents/plugins.json"
  set +e
  PATH="$bin" "$installer" --checkout --project "$merged" > /dev/null 2> "$work/stderr"
  status=$?
  set -e
  check "install ($merger): a plugins.json that is not an object is left as it is" \
    eval '[ "$status" = 1 ] && [ "$(cat "$merged/.agents/plugins.json")" = "[1, 2]" ]'
done

checkout="$work/checkout"
mkdir -p "$checkout/.build/checkouts/westron/plugins/westron"
: > "$checkout/.build/checkouts/westron/plugins/westron/plugin.json"
PATH="$work/install-bin" "$installer" --checkout "$checkout" > /dev/null 2> "$work/stderr"
check "install --checkout: a fresh plugins.json lists the checkout, and nothing on stderr once it is resolved" \
  eval 'tr -d " \n" < "$checkout/.agents/plugins.json" | grep -qF "{\"entries\":[{\"path\":\".build/checkouts/westron/plugins\",\"include_only\":[\"westron\"]}]}" && [ ! -s "$work/stderr" ] && [ ! -e "$checkout/.agents/plugins/westron" ]'
check "install --help: says how" eval '"$installer" --help | grep -q -- "--checkout"'

if command -v agy > /dev/null 2>&1; then
  for plugin in "$root/plugins/westron" "$copy"; do
    if agy plugin validate "$plugin" > "$work/validate" 2>&1; then
      ok "agy plugin validate ${plugin#"$work/"}"
    else
      fail "agy plugin validate ${plugin#"$work/"}:"
      sed 's/^/    /' "$work/validate" >&2
    fi
  done
else
  echo "westron-lint-hook-test: no agy, so the plugin is not validated by it here"
fi

if [ "$failures" -gt 0 ]; then
  echo "westron-lint-hook-test: $failures failed" >&2
  exit 1
fi
echo "westron-lint-hook-test: all passed"
