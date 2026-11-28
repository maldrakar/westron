#!/usr/bin/env bash
# westron's PostToolUse hook (Edit|Write|MultiEdit) in a product (decisions/0019, point 2.6): after an edit of a Swift
# file that the nearest westron-lint.json above it, within the project, lists, it runs the raw-values lint of the
# westron revision the product pins, `swift package westron-lint <file>`, in that file's directory, and on a non-zero
# exit returns the output to the agent through stderr with exit 2. Anything else, it does nothing: a product without a
# westron-lint.json, a file outside the project, a file the list does not cover, a file that is not Swift.
#
# The input is the hook's JSON on stdin; only tool_input.file_path is read. JSON is read with jq, plutil (macOS) or
# python3, whichever is there; with none of them the file's path is taken by a pattern, and whether the list covers
# the file is left to the lint, which skips what its list does not cover. With no `swift` on PATH it tells the agent
# the lint did not run and exits 0.
set -uo pipefail

verb=westron-lint
config=westron-lint.json

input="$(cat)"

# The value at a dotted key path of a JSON document on stdin, as text; for a list, one element per line. Empty when the
# key is missing; exit 3 when no reader is installed.
json_get() {
  local key="$1" document
  document="$(cat)"
  if command -v jq > /dev/null 2>&1; then
    jq -r --arg key "$key" 'getpath($key | split(".")) // empty | if type == "array" then .[] else . end' \
      <<< "$document" 2> /dev/null
  elif command -v plutil > /dev/null 2>&1; then
    local kind
    kind="$(plutil -type "$key" -o - - <<< "$document" 2> /dev/null)" || return 0
    if [ "$kind" = array ]; then
      local i=0
      while value="$(plutil -extract "$key.$i" raw -o - - <<< "$document" 2> /dev/null)"; do
        printf '%s\n' "$value"
        i=$((i + 1))
      done
    else
      plutil -extract "$key" raw -o - - <<< "$document" 2> /dev/null
    fi
  elif command -v python3 > /dev/null 2>&1; then
    python3 -I -c '
import json, sys
value = json.load(sys.stdin)
for part in sys.argv[1].split("."):
    value = value.get(part) if isinstance(value, dict) else None
for item in (value if isinstance(value, list) else [] if value is None else [value]):
    print(item)
' "$key" <<< "$document" 2> /dev/null
  else
    return 3
  fi
}

file="$(json_get tool_input.file_path <<< "$input")"
if [ $? -eq 3 ]; then
  file="$(sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' <<< "$input" | head -n 1)"
  readers=none
fi
[ -n "$file" ] || exit 0
case "$file" in *.swift) ;; *) exit 0 ;; esac

project="${CLAUDE_PROJECT_DIR:-$(json_get cwd <<< "$input")}"
[ -n "$project" ] && [ -d "$project" ] || exit 0
project="$(cd -P "$project" && pwd -P)" || exit 0
case "$file" in /*) ;; *) file="$project/$file" ;; esac
[ -f "$file" ] || exit 0
file="$(cd -P "$(dirname "$file")" && pwd -P)/$(basename "$file")" || exit 0
case "$file" in "$project"/*) ;; *) exit 0 ;; esac

# The nearest westron-lint.json above the file, within the project.
directory="$(dirname "$file")"
while [ ! -f "$directory/$config" ]; do
  [ "$directory" = "$project" ] && exit 0
  directory="$(dirname "$directory")"
done

# A path of the list, made absolute and with symbolic links resolved; empty when it does not exist.
resolve() {
  local path="$1"
  case "$path" in /*) ;; *) path="$directory/$path" ;; esac
  path="${path%/}"
  if [ -d "$path" ]; then
    (cd -P "$path" && pwd -P)
  elif [ -e "$path" ]; then
    printf '%s/%s\n' "$(cd -P "$(dirname "$path")" && pwd -P)" "$(basename "$path")"
  fi
}
within() { [ "$1" = "$2" ] || case "$1" in "$2"/*) true ;; *) false ;; esac; }

if [ "${readers:-}" != none ]; then
  listed="$(json_get rawValues.paths < "$directory/$config")"
  excluded="$(json_get rawValues.exclude < "$directory/$config")"
  # An unreadable or empty list is the lint's to report, so the lint runs; otherwise only for a file the list covers.
  if [ -n "$listed" ]; then
    covered=no
    while IFS= read -r path; do
      root="$(resolve "$path")"
      [ -n "$root" ] && within "$file" "$root" && covered=yes
    done <<< "$listed"
    while IFS= read -r path; do
      [ -n "$path" ] || continue
      root="$(resolve "$path")"
      [ -n "$root" ] && within "$file" "$root" && covered=no
    done <<< "$excluded"
    [ "$covered" = yes ] || exit 0
  fi
fi

if ! command -v swift > /dev/null 2>&1; then
  note="westron: no swift on PATH, so the raw-values lint did not check ${file#"$directory"/}; run"
  note="$note \`swift package $verb\` in $directory before you finish."
  printf '{"hookSpecificOutput": {"hookEventName": "PostToolUse", "additionalContext": "%s"}}\n' \
    "$(sed 's/\\/\\\\/g; s/"/\\"/g' <<< "$note")"
  exit 0
fi

cd "$directory" || exit 0
if ! output="$(swift package "$verb" "$file" 2>&1)"; then
  {
    echo "westron: the raw-values lint found problems in ${file#"$directory"/} ($config in $directory):"
    # SwiftPM's progress lines go; its warnings and errors, and the lint's findings, stay.
    grep -vE '^(\[[0-9]+/[0-9]+\] |Building for |Build complete!|Planning build)' <<< "$output"
  } >&2
  exit 2
fi
exit 0
