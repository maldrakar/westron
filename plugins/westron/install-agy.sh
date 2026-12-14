#!/usr/bin/env bash
# Installs westron's plugin for Antigravity CLI (agy) in one product's repository, at the project level: agy reads the
# project's .agents/plugins.json, whose entries each name a directory inside the repository and load the plugins one
# level below it (never a path outside the repository, an absolute one or a link out of it). Nothing outside the
# project is touched; the user's own agy configuration stays as it is.
#
#   plugins/westron/install-agy.sh [--project <dir> | <dir>]
#       copies this plugin (plugin.json, hooks.json, hooks/, skills/ and this script) into
#       <dir>/.agents/plugins/westron, replacing a previous copy, and lists it in <dir>/.agents/plugins.json as
#       {"path": ".agents/plugins", "include_only": ["westron"]}. Run it again from a newer westron to refresh the copy.
#   plugins/westron/install-agy.sh --checkout [--project <dir> | <dir>]
#       copies nothing: lists the westron checkout SwiftPM resolves for a package that depends on westron,
#       {"path": ".build/checkouts/westron/plugins", "include_only": ["westron"]}, so the plugin is always the one of
#       the westron revision the product pins.
#
# <dir> is the product's repository root, the current directory by default. The entries already in plugins.json, its
# "inherits" and everything else in it stay; westron's own entry is listed once, and the other mode's is taken out.
# Merging an existing plugins.json needs jq or python3. agy reads the change in its next session.
set -euo pipefail

name=westron
copy_path=.agents/plugins
checkout_path=.build/checkouts/westron/plugins

usage() {
  sed -n '2,/^set -euo/p' "${BASH_SOURCE[0]}" | sed '$d' | sed 's/^# \{0,1\}//'
}
fail() {
  echo "install-agy.sh: $*" >&2
  exit 1
}

mode=copy
project=""
while [ $# -gt 0 ]; do
  case "$1" in
    -h | --help)
      usage
      exit 0
      ;;
    --checkout) mode=checkout ;;
    --project)
      [ $# -ge 2 ] || fail "--project needs a directory"
      project="$2"
      shift
      ;;
    -*) fail "unknown option $1 (see --help)" ;;
    *)
      [ -z "$project" ] || fail "one project directory only (see --help)"
      project="$1"
      ;;
  esac
  shift
done
project="${project:-.}"
[ -d "$project" ] || fail "no directory $project"
project="$(cd -P "$project" && pwd -P)"
source="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

if [ "$mode" = copy ]; then
  ours="$copy_path"
  other="$checkout_path"
else
  ours="$checkout_path"
  other="$copy_path"
fi

# The project's plugins.json with westron's entry for this mode: each entry whose path is one of westron's two loses
# "westron" from its include_only (and goes when that leaves it empty, or when it is the checkout's, which holds
# westron alone, with no include_only); then, unless an entry for this mode's path without include_only already loads
# every plugin there, westron joins the include_only of the first entry for that path, or a new entry is added.
merge_jq='
def norm: sub("^(\\./)+"; "") | sub("/+$"; "");
def ours($p): (.path | type) == "string" and (.path | norm) == $p;
if type != "object" then error("not a JSON object") else . end
| .entries = (
    (.entries // [])
    | if type != "array" then error("entries is not a list") else . end
    | map(
        if ours($ours) or ours($other) then
          if has("include_only") then
            (.include_only |= map(select(. != $name))) | select(.include_only | length > 0)
          elif ours($checkout) then empty
          else . end
        else . end)
    | if any(.[]; ours($ours) and (has("include_only") | not)) then .
      else
        reduce .[] as $e ({done: false, out: []};
          if (.done | not) and ($e | ours($ours)) and ($e | has("include_only")) then
            {done: true, out: (.out + [$e | .include_only += [$name]])}
          else .out += [$e] end)
        | if .done then .out else .out + [{path: $ours, include_only: [$name]}] end
      end)'
merge_python='
import json, sys
path, name, ours, other, checkout = sys.argv[1:]
def norm(p):
    while p.startswith("./"):
        p = p[2:]
    return p.rstrip("/")
def at(e, p):
    return isinstance(e.get("path"), str) and norm(e["path"]) == p
with open(path) as f:
    document = json.load(f)
if not isinstance(document, dict):
    sys.exit("not a JSON object")
entries = document.get("entries", [])
if not isinstance(entries, list):
    sys.exit("entries is not a list")
kept = []
for e in entries:
    if isinstance(e, dict) and (at(e, ours) or at(e, other)):
        if "include_only" in e:
            e["include_only"] = [n for n in e["include_only"] if n != name]
            if not e["include_only"]:
                continue
        elif at(e, checkout):
            continue
    kept.append(e)
if not any(isinstance(e, dict) and at(e, ours) and "include_only" not in e for e in kept):
    for e in kept:
        if isinstance(e, dict) and at(e, ours) and "include_only" in e:
            e["include_only"].append(name)
            break
    else:
        kept.append({"path": ours, "include_only": [name]})
document["entries"] = kept
print(json.dumps(document, indent=2, ensure_ascii=False))
'

single_json() {
  printf '{\n  "entries": [\n    {\n      "path": "%s",\n      "include_only": ["%s"]\n    }\n  ]\n}\n' \
    "$1" "$name"
}

is_westron_only() {
  local stripped p
  stripped="$(tr -d ' \t\r\n' < "$1")"
  for p in "$ours" "$other"; do
    case "$stripped" in
      "{\"entries\":[{\"path\":\"$p\",\"include_only\":[\"$name\"]}]}" | \
      "{\"entries\":[{\"include_only\":[\"$name\"],\"path\":\"$p\"}]}")
        return 0
        ;;
    esac
  done
  return 1
}

list_plugin() {
  local file="$project/.agents/plugins.json" merged
  mkdir -p "$project/.agents"
  if [ ! -e "$file" ] || { [ -f "$file" ] && is_westron_only "$file"; }; then
    single_json "$ours" > "$file"
    return
  fi
  if command -v jq > /dev/null 2>&1; then
    merged="$(jq --arg name "$name" --arg ours "$ours" --arg other "$other" --arg checkout "$checkout_path" \
      "$merge_jq" "$file" 2>&1)" || fail "cannot merge $file: $merged"
  elif command -v python3 > /dev/null 2>&1; then
    merged="$(python3 -I -c "$merge_python" "$file" "$name" "$ours" "$other" "$checkout_path" 2>&1)" \
      || fail "cannot merge $file: $merged"
  else
    fail "$file exists, and merging it needs jq or python3; add {\"path\": \"$ours\", \"include_only\": [\"$name\"]} to its \"entries\" by hand"
  fi
  printf '%s\n' "$merged" > "$file"
}

if [ "$mode" = copy ]; then
  plugins="$project/$copy_path"
  target="$plugins/$name"
  mkdir -p "$plugins"
  if [ -d "$target" ] && [ "$(cd -P "$target" && pwd -P)" = "$source" ]; then
    fail "$target is this plugin itself; run the script of a westron checkout outside the project"
  fi
  for item in plugin.json hooks.json hooks skills install-agy.sh; do
    [ -e "$source/$item" ] || fail "$source/$item is missing: is this westron's plugins/westron?"
  done
  # A fresh copy beside the old one, swapped in at the end, so a failed copy leaves the previous one whole.
  fresh="$(mktemp -d "$plugins/.$name-install.XXXXXX")"
  trap 'rm -rf "$fresh"' EXIT
  cp -R "$source/plugin.json" "$source/hooks.json" "$source/hooks" "$source/skills" "$source/install-agy.sh" "$fresh/"
  find "$fresh" -name .DS_Store -exec rm -f {} +
  chmod 755 "$fresh"
  rm -rf "$target"
  mv "$fresh" "$target"
  trap - EXIT
  list_plugin
  echo "install-agy.sh: copied westron's plugin to $copy_path/$name and listed it in .agents/plugins.json of $project"
else
  list_plugin
  echo "install-agy.sh: listed $checkout_path (westron) in .agents/plugins.json of $project"
  if [ ! -f "$project/$checkout_path/$name/plugin.json" ]; then
    echo "install-agy.sh: $checkout_path/$name/plugin.json is not there yet; run swift package resolve" >&2
  fi
  if [ -d "$project/$copy_path/$name" ]; then
    echo "install-agy.sh: $copy_path/$name, an earlier copy, is no longer listed by westron's entry; remove it" >&2
  fi
fi
