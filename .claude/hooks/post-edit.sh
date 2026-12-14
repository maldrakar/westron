#!/usr/bin/env bash
# PostToolUse: formats the edited Swift file and checks it with the raw-values lint if it is component code; checks an
# edited CSS file of the web's hand-written sources (platforms/web/src) with the lint too, which it does not format.
# Needs the Xcode from .xcode-version: both the formatter and the lint (tools/westron) run on its Swift.
#
# Two callers, told apart by the input JSON on stdin:
#   - Claude Code (.claude/settings.json, Edit|Write|MultiEdit): the file is `tool_input.file_path`. Exit code 2
#     returns the violations to the agent through stderr.
#   - Antigravity CLI, agy (.agents/hooks.json, its file tools): the input has `toolCall`, the file is
#     `toolCall.args.Path` (or `TargetFile`, `file_path`). agy reads stdout as one JSON object and ignores the exit
#     code, so the script always exits 0 and prints `{}` when it has nothing to say, or
#     `{"overwriteResult": "<the tool's result>\n\n<the message>"}` (`Edited <file>.` when the input has no result),
#     which returns the violations to the agent in place of the tool's result. A tool call that failed (`error`) is
#     not looked at. Anything else the script prints goes to stderr.
# The input JSON is read with jq, else python3, else plutil (Claude Code's mode only), so that the script and its tests
# (tools/apple/ci-scope-test.sh) run on Linux too.
set -uo pipefail

root="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
input="$(cat)"

# field <dotted key>: the value at that key of the input (an array index is a number), a string as it is, anything
# else as JSON (`true`); nothing when the key is missing or null.
field() {
  if command -v jq > /dev/null 2>&1; then
    jq -r --arg key "$1" 'try (getpath($key | split(".") | map(tonumber? // .))
      | if . == null then empty elif type == "string" then . else tojson end) catch empty' <<< "$input" 2> /dev/null
  elif command -v python3 > /dev/null 2>&1; then
    python3 -I -c '
import json, sys
try:
    value = json.load(sys.stdin)
    for key in sys.argv[1].split("."):
        value = value[int(key)] if isinstance(value, list) and key.isdigit() else value[key]
except Exception:
    sys.exit(0)
if value is not None:
    sys.stdout.write(value if isinstance(value, str) else json.dumps(value))
' "$1" <<< "$input" 2> /dev/null
  else
    plutil -extract "$1" raw -o - - <<< "$input" 2> /dev/null
  fi
}
# json_string <text>: the text as a JSON string literal; control characters but newline, return and tab dropped.
json_string() {
  local text="$1"
  text="${text//\\/\\\\}"
  text="${text//\"/\\\"}"
  text="${text//$'\n'/\\n}"
  text="${text//$'\r'/\\r}"
  text="${text//$'\t'/\\t}"
  printf '"%s"' "$(LC_ALL=C tr -d '\001-\010\013\014\016-\037' <<< "$text")"
}

agy=false
[ -n "$(field toolCall)" ] && agy=true
if [ "$agy" = true ]; then
  exec 3>&1 1>&2
  file="$(field toolCall.args.Path)"
  [ -n "$file" ] || file="$(field toolCall.args.TargetFile)"
  [ -n "$file" ] || file="$(field toolCall.args.file_path)"
else
  file="$(field tool_input.file_path)"
fi

# done_ok: nothing to say. report <message>: returns the message to the agent (stderr and exit 2 for Claude Code, the
# tool's result overwritten for agy).
done_ok() {
  [ "$agy" = false ] || printf '{}\n' >&3
  exit 0
}
report() {
  if [ "$agy" = false ]; then
    printf '%s\n' "$1" >&2
    exit 2
  fi
  local result
  result="$(field result)"
  [ -n "$result" ] || result="Edited $file."
  printf '{"overwriteResult": %s}\n' "$(json_string "$result"$'\n\n'"$1")" >&3
  exit 0
}

[ "$agy" = false ] || [ -z "$(field error)" ] || done_ok
[ -n "$file" ] || done_ok
case "$file" in /*) ;; *) file="$root/$file" ;; esac
case "$file" in "$root"/*.swift | "$root"/platforms/web/src/*.css) ;; *) done_ok ;; esac
[ -f "$file" ] || done_ok
cd "$root" || done_ok

# shellcheck source=tools/apple/xcode-env.sh
if ! source tools/apple/xcode-env.sh 2> /dev/null; then
  note="post-edit: Xcode $(cat .xcode-version) not found, so $file is neither linted nor formatted;"
  note+=" tools/check.sh and tools/apple/check.sh format will catch this later"
  if [ "$agy" = true ]; then report "$note"; fi
  echo "$note" >&2
  exit 0
fi

case "$file" in
  "$root"/platforms/apple/Sources/WestronUI/* | "$root"/platforms/web/src/*)
    if ! output="$(tools/westron lint raw-values "$file" 2>&1)"; then
      report "$output"
    fi
    ;;
esac
case "$file" in *.css) done_ok ;; esac

if ! output="$(swift format format --in-place "$file" 2>&1)"; then
  report "swift format could not format $file:"$'\n'"$output"
fi
done_ok
