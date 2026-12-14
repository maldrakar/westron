#!/usr/bin/env bash
# westron's PostToolUse hook in a product (decisions/0019, point 2.6), for Claude Code (Edit|Write|MultiEdit, in
# hooks/hooks.json) and for Antigravity CLI, agy (its edit tools, in hooks.json at the plugin's root): after an edit of
# a Swift or CSS file (the languages the lint has rules for) that the nearest westron-lint.json above it, within the
# project, lists, it runs the raw-values lint of the westron revision the product pins, `swift package westron-lint
# <file>`, in that file's directory. Raw values it finds go back to the agent through stderr with exit 2 (in agy,
# below, through the tool's result). Anything else, it does nothing: a product without a westron-lint.json, a file
# outside the project, a file the list does not cover, a file that is neither Swift nor CSS.
#
# When the lint cannot give an answer it says so in a note (hookSpecificOutput.additionalContext) and exits 0, since
# blocking the edit would help nobody: with no `swift` on PATH; when no file can be made for the run's output
# (mktemp fails), which it also says in one line on stderr; when another SwiftPM process (the product's own build
# or test) holds the package's .build for more than 3 s, it stops waiting; when the run takes longer than 100 s (the
# hook's timeout in hooks.json is 120 s); when the package is misconfigured, a westron-lint.json where
# `swift package westron-lint` does not exist (no direct dependency on westron) or that the lint rejects, it says so
# once per session and directory, and nothing more while the error stays the same.
#
# The input is the hook's JSON on stdin; tool_input.file_path, cwd and session_id are read. JSON is read with jq,
# plutil (macOS) or python3, whichever is there; with none of them a string value is taken by a pattern, and whether
# the list covers the file is left to the lint, which skips what its list does not cover. POSIX tools only beyond
# bash: no flock, no timeout(1).
#
# In agy (its input has a toolCall), the hook runs in the plugin's directory, and a PostToolUse hook's exit status and
# stderr reach only agy's log, never the model. So there it always exits 0 and prints JSON on stdout: `{}` when it has
# nothing to say, and otherwise {"overwriteResult": …}, the tool's result (or "Edited <file>.") followed by what the
# raw-values lint found or the note. It reads toolCall.args.Path (else TargetFile, file_path, tool_input.file_path),
# cwd, the agent's directory, against which a relative path is taken, workspacePaths, whose root that holds the file
# bounds the search for westron-lint.json (else cwd does), conversationId for the session, and result and error: a
# failed edit, a non-empty error, is not checked.
set -uo pipefail

verb=westron-lint
config=westron-lint.json
# Tenths of a second: how long to wait for another SwiftPM process's lock, and for the whole run.
lock_limit=30
run_limit=1000

input="$(cat)"

if command -v jq > /dev/null 2>&1; then
  readers=jq
elif command -v plutil > /dev/null 2>&1; then
  readers=plutil
elif command -v python3 > /dev/null 2>&1; then
  readers=python3
else
  readers=none
fi

# A JSON string's escapes undone, one line of input at a time: \n and \t as such, \r dropped, \X as X (\uXXXX stays
# uXXXX).
unescape() {
  awk '{
    out = ""; s = $0
    while ((i = index(s, "\\")) > 0) {
      c = substr(s, i + 1, 1)
      out = out substr(s, 1, i - 1) (c == "n" ? "\n" : (c == "t" ? "\t" : (c == "r" ? "" : c)))
      s = substr(s, i + 2)
    }
    print out s
  }'
}

# With no JSON reader: the value of the last key of the dotted path, wherever it stands, by a pattern: a list of
# strings, one per line, or else a string. Good enough for the hooks' flat input, whose strings hold no raw quotes.
json_pattern() {
  local name="${1##*.}" document list
  document="$(tr '\n' ' ')"
  list="$(sed -nE 's/.*"'"$name"'"[[:space:]]*:[[:space:]]*\[([^]]*)\].*/\1/p' <<< "$document")"
  if [ -n "$list" ]; then
    grep -oE '"([^"\\]|\\.)*"' <<< "$list" | sed -E 's/^"//; s/"$//' | unescape
  else
    sed -nE 's/.*"'"$name"'"[[:space:]]*:[[:space:]]*"(([^"\\]|\\.)*)".*/\1/p' <<< "$document" | head -n 1 | unescape
  fi
}

# The value at a dotted key path of a JSON document on stdin, as text; for a list, one element per line. Empty when the
# key is missing.
json_get() {
  local key="$1" document
  document="$(cat)"
  if [ "$readers" = jq ]; then
    jq -r --arg key "$key" 'getpath($key | split(".")) // empty | if type == "array" then .[] else . end' \
      <<< "$document" 2> /dev/null
  elif [ "$readers" = plutil ]; then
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
  elif [ "$readers" = python3 ]; then
    python3 -I -c '
import json, sys
value = json.load(sys.stdin)
for part in sys.argv[1].split("."):
    value = value.get(part) if isinstance(value, dict) else None
for item in (value if isinstance(value, list) else [] if value is None else [value]):
    print(item)
' "$key" <<< "$document" 2> /dev/null
  else
    json_pattern "$key" <<< "$document"
  fi
}

# Which agent runs the hook: agy's input has a toolCall, Claude Code's a tool_input.
mode=claude
if grep -q '"toolCall"[[:space:]]*:' <<< "$input" \
  || { [ "$readers" != none ] && [ -n "$(json_get toolCall.name <<< "$input")" ]; }; then
  mode=agy
fi

# $1 made a JSON string's contents: backslashes and quotes escaped, a line break written \n, every other control
# character a space, so a file name or SwiftPM's output cannot break the JSON.
escape() {
  printf '%s' "$1" | LC_ALL=C sed 's/\\/\\\\/g; s/"/\\"/g' | LC_ALL=C tr '\000-\011\013-\037\177' ' ' \
    | awk 'NR > 1 { printf "\\n" } { printf "%s", $0 }'
}

# Nothing to say: in agy the hook still answers, with an empty object.
quiet() {
  [ "$mode" = agy ] && printf '{}\n'
  exit 0
}

# agy: the tool's result replaced by itself (or "Edited <file>." when it is empty) and $1 after it, so that the model
# sees both that the edit happened and what the hook says.
report() {
  local result text
  result="$(json_get result <<< "$input")"
  text="${result:-Edited $given.}"$'\n\n'"$1"
  printf '{"overwriteResult": "%s"}\n' "$(escape "$text")"
}

# Prints the hook's JSON with $1 as the note for the agent; in agy, as the tool's result after it.
note() {
  if [ "$mode" = agy ]; then
    report "$1"
  else
    printf '{"hookSpecificOutput": {"hookEventName": "PostToolUse", "additionalContext": "%s"}}\n' "$(escape "$1")"
  fi
}

within() { [ "$1" = "$2" ] || case "$1" in "$2"/*) true ;; *) false ;; esac; }

if [ "$mode" = agy ]; then
  # A failed edit changed nothing to check.
  [ -z "$(json_get error <<< "$input")" ] || quiet
  file=""
  for key in toolCall.args.Path toolCall.args.TargetFile toolCall.args.file_path tool_input.file_path; do
    file="$(json_get "$key" <<< "$input")"
    [ -n "$file" ] && break
  done
else
  file="$(json_get tool_input.file_path <<< "$input")"
fi
given="$file"
[ -n "$file" ] || quiet
case "$file" in *.swift | *.css) ;; *) quiet ;; esac

if [ "$mode" = agy ]; then
  # agy runs the hook in the plugin's directory: a relative path is the agent's, taken against cwd, and the project is
  # the workspace root that holds the file, else cwd, so that an edit from a subdirectory still finds a
  # westron-lint.json higher up in the workspace.
  roots=""
  while IFS= read -r root; do
    [ -n "$root" ] && [ -d "$root" ] || continue
    roots="$roots$(cd -P "$root" && pwd -P)"$'\n'
  done <<< "$(json_get workspacePaths <<< "$input")"
  base="$(json_get cwd <<< "$input")"
  [ -n "$base" ] && [ -d "$base" ] || base="$(head -n 1 <<< "$roots")"
else
  base="${CLAUDE_PROJECT_DIR:-$(json_get cwd <<< "$input")}"
fi
[ -n "$base" ] && [ -d "$base" ] || quiet
base="$(cd -P "$base" && pwd -P)" || quiet
case "$file" in /*) ;; *) file="$base/$file" ;; esac
# A linked file is taken by where it really is, as the lint takes it (decisions/0019, point 2.2).
hops=0
while [ -L "$file" ] && [ "$hops" -lt 40 ]; do
  target="$(readlink "$file")" || quiet
  case "$target" in /*) file="$target" ;; *) file="$(dirname "$file")/$target" ;; esac
  hops=$((hops + 1))
done
[ -f "$file" ] && [ ! -L "$file" ] || quiet
file="$(cd -P "$(dirname "$file")" && pwd -P)/$(basename "$file")" || quiet
project="$base"
if [ "$mode" = agy ]; then
  while IFS= read -r root; do
    [ -n "$root" ] && within "$file" "$root" && { project="$root"; break; }
  done <<< "$roots"
fi
case "$file" in "$project"/*) ;; *) quiet ;; esac

# The nearest westron-lint.json above the file, within the project.
directory="$(dirname "$file")"
while [ ! -f "$directory/$config" ]; do
  [ "$directory" = "$project" ] && quiet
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
if [ "$readers" != none ]; then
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
    [ "$covered" = yes ] || quiet
  fi
fi

relative="${file#"$directory"/}"
if ! command -v swift > /dev/null 2>&1; then
  note "westron: no swift on PATH, so the raw-values lint did not check $relative; run \`swift package $verb\` in $directory before you finish."
  exit 0
fi

cd "$directory" || quiet
# The run's output goes to a file of its own. When none can be made the lint does not run, and the hook says why: on
# stderr, and in a note for the agent, with exit 0 as for every other run that gives no answer.
if ! log="$(mktemp "${TMPDIR:-/tmp}/westron-lint.XXXXXX" 2>&1)" || [ ! -f "$log" ]; then
  why="$(printf '%s' "$log" | tr '\n' ' ')"
  why="mktemp could not make a file in ${TMPDIR:-/tmp} for its output${why:+ ($why)}"
  echo "westron: the raw-values lint did not run on $relative: $why." >&2
  note "westron: the raw-values lint did not check $relative: $why. Run \`swift package $verb\` in $directory before you finish."
  exit 0
fi
trap 'rm -f "$log"' EXIT

# The run, in a process group of its own (set -m), so that stopping it stops whatever `swift` started. The group is
# then out of the reach of a signal to the hook's own group, so when the hook is stopped (Claude Code's timeout, the
# person's interrupt) it stops the group first, rather than leave `swift-package westron-lint` running.
run=""
stop() {
  [ -n "$run" ] && { kill -TERM -- "-$run" 2> /dev/null || kill -TERM "$run" 2> /dev/null; }
  exit "$1"
}
trap 'stop 129' HUP
trap 'stop 130' INT
trap 'stop 143' TERM
set -m
swift package "$verb" "$file" < /dev/null > "$log" 2>&1 &
run=$!
set +m

# SwiftPM waits as long as another of its processes holds the package's .build, after a line "Another instance of
# SwiftPM (PID …) is already running using '…/.build', waiting…", and prints more once it goes on. The run is stopped
# when that line has stood alone for lock_limit, or the run has taken run_limit.
stopped=""
lock_size=""
lock_ticks=0
ticks=0
while kill -0 "$run" 2> /dev/null; do
  size="$(wc -c < "$log" | tr -d ' ')"
  if [ -z "$lock_size" ] && grep -q 'Another instance of SwiftPM' "$log"; then
    lock_size="$size"
  elif [ -n "$lock_size" ] && [ "$lock_size" != done ]; then
    if [ "$size" = "$lock_size" ]; then
      lock_ticks=$((lock_ticks + 1))
      [ "$lock_ticks" -ge "$lock_limit" ] && stopped=lock
    else
      lock_size=done
    fi
  fi
  ticks=$((ticks + 1))
  [ "$ticks" -ge "$run_limit" ] && stopped=slow
  if [ -n "$stopped" ]; then
    kill -TERM -- "-$run" 2> /dev/null || kill -TERM "$run" 2> /dev/null
    break
  fi
  sleep 0.1
done
wait "$run" 2> /dev/null
status=$?

case "$stopped" in
  lock)
    note "westron: the raw-values lint did not check $relative: another SwiftPM process (the product's own build or test) holds $directory/.build, and the hook does not wait for it. Run \`swift package $verb\` in $directory once that is done, before you finish."
    exit 0
    ;;
  slow)
    note "westron: the raw-values lint did not finish on $relative within $((run_limit / 10)) s, so it was stopped; the first run in a package resolves it and builds the lint. Run \`swift package $verb\` in $directory before you finish."
    exit 0
    ;;
esac

# SwiftPM's progress, "[3/12] Compiling …" or "[3 / 12] …", and the line that it waited go; its warnings and errors,
# and the lint's findings, stay.
output="$(sed 's/^Another instance of SwiftPM .*finished execution\.\.\.//' "$log" \
  | grep -vE '^[[:space:]]*\[[[:space:]]*[0-9]+[[:space:]]*/[[:space:]]*[0-9]+[[:space:]]*\]' \
  | grep -vE '^(Building for |Build complete!|Build of product .* complete!|Planning build|Compiling plugin|Fetching |Fetched |Creating working copy|Working copy of |Computing version|Computed |Updating |Updated )' \
  | grep -v '^[[:space:]]*$')"
[ "$status" -eq 0 ] && quiet

# Raw values were found when either of two signals says so: the plugin's line for the lint's exit 1, "error:
# westron-lint: exit 1, …" (WestronLintPlugin.swift), or the lint's own report, a finding "path:line:column: raw value
# (…" or "…: exception without a reason …", or its last line "westron-lint: files checked: N, exceptions: E,
# violations: V" with V over 0 (WestronLint: Lint.swift, RawValues+Swift.swift). The plugin's wording comes from the
# revision the product pins and the hook from the newest plugin, so a rewording on one side still leaves the other.
# ProductAgentsTests holds these four strings to what the plugin and the lint write. Any other failure means the check
# did not run.
plugin_found='westron-lint: exit 1,'
raw_value=': raw value ('
no_reason=': exception without a reason '
violations=', violations: [1-9]'
if grep -qF -e "$plugin_found" -e "$raw_value" -e "$no_reason" <<< "$output" \
  || grep -qE "^$verb: .*$violations" <<< "$output"; then
  found="westron: the raw-values lint found problems in $relative ($config in $directory):"$'\n'"$output"
  if [ "$mode" = agy ]; then
    report "$found"
    exit 0
  fi
  echo "$found" >&2
  exit 2
fi

# The check could not run. The note is given once per session, directory and error: until the error changes, an edit
# of a listed file says nothing more, rather than the same note on every edit.
# The state is a directory only the user can write, used only when it is the user's own and not a symbolic link (in a
# shared /tmp another user could make that path first); otherwise there is no state, and the note is given every time.
# Files older than a few days go whenever one is written.
session="$(json_get session_id <<< "$input")"
[ -n "$session" ] || session="$(json_get conversationId <<< "$input")"
once=""
if [ -n "$session" ]; then
  state="${TMPDIR:-/tmp}"
  state="${state%/}/westron-lint-hook-$(id -u)"
  [ -e "$state" ] || [ -L "$state" ] || mkdir -m 700 "$state" 2> /dev/null
  if [ -d "$state" ] && [ ! -L "$state" ] && [ -O "$state" ]; then
    key="$(printf '%s\n%s\n%s\n' "$session" "$directory" "$output" | cksum | tr ' ' -)"
    [ -e "$state/$key" ] && quiet
    find "$state" -type f -mtime +3 -exec rm -f {} + 2> /dev/null
    : > "$state/$key" 2> /dev/null && once=" This note is given once per session."
  fi
fi
if grep -q "Unknown subcommand or plugin name" <<< "$output"; then
  why="\`swift package $verb\` does not exist there, since that package does not depend on westron directly (SwiftPM: $(grep -m 1 'Unknown subcommand' <<< "$output")). A $config belongs at the root of the package that depends on westron (decisions/0019, point 2.2): add the dependency or move the file. Until then nothing is checked there."
else
  why="$(tail -n 20 <<< "$output")"
fi
note "westron: the raw-values lint could not run ($config in $directory, exit $status), so it checked nothing.$once $why"
exit 0
