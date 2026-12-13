#!/usr/bin/env bash
# Tests tools/apple/audit-scope.sh, which picks the catalog entries a pull request's accessibility audit covers
# (.github/workflows/ci.yml, `audit-scope`), against the repository as it stands and against copies of its sources
# with one use added: plain bash, perl, sed and awk, so tools/check.sh runs it on macOS and on Linux (step
# audit-scope). About 4 s with its cases in parallel (20 s in a row, on 2026-12-05, on a 14-core Mac).
#
#   tools/apple/audit-scope-test.sh
#   WESTRON_AUDIT_SCOPE_JOBS=<n> tools/apple/audit-scope-test.sh   n cases at a time (default: the CPUs, at most 8)
#
# Cases:
#   - a changed path of each kind gives exactly the entries it should (a WestronUI component's file, its generated
#     contract and matrix, its catalog page, its contract, a self-contained Foundations page, a pattern's document
#     and its catalog source) or none (a pattern with no example in the catalog yet, the registry, the generated
#     registry of matrices, a shared file of WestronUI, a token file, the package manifest, a module's documentation
#     catalog, alone or beside a component's file, and saying why);
#   - use: a component's change also gives exactly the entries that draw it (Disclosure's: list-row, list-row-pinned; Checkbox's:
#     list-row, list-row-in-list, disclosure; IconTile's: the pattern entries choice-list-sheet, empty-state and
#     loading), and a pattern's change the other pattern entries that use its catalog code (EmptyState's and Errors':
#     loading, which draws `EmptyState` and `StatusLine`), not
#     the entries that reach it only through a base component (Rule's: color-in-use and the three pattern entries, not
#     list-row, whose insertion mark is ListRow's), and not the entries that call a system style or another
#     component's of the same name (Checkbox's does not give chip, `.toggleStyle(.chip)`; in a copy with Button's cut
#     lifted, Button's change does not give disclosure, whose page calls `.buttonStyle(.plain)`);
#   - the declared base components (Button, Icon, ListRow), each giving its own entries only and saying so, and every
#     component's and pattern directory's count beyond its own entries, pinned (`--uses`): a change
#     of either fails here and asks for a look at the cut and the limit;
#   - the registry: every entry it holds is read from it, and every entry the catalog declares is in what the script
#     reads, so that a change of its shape fails here, not silently in CI; a registry read as empty fails the script;
#   - the legs (`--legs`), each its own list of entries: none to 3 light entries give the single-leg form, 4 give two,
#     10 give four; a heavy entry (heavy_entries) is alone in its leg (list-row,list-row-in-list,disclosure: three
#     legs; Button's ten entries: five; PR #300's 22: eleven), and for each contract's scope, #300's and every entry of
#     the catalog the legs hold every entry once, in the line's order, no leg above 3, each heavy entry alone, in
#     heavy + ⌈light / 3⌉ legs; each heavy entry is an entry of the catalog;
#   - in copies of the sources, each with one use added, with no change to the script: a use through a type, a
#     top-level `let`, an extension's property (`\.forcedChipStates`), a function (`.onChipHover { … }`), an
#     initializer added to a system type (`Toggle(isOn:accessibilityLabel:)`) is followed; with Button's cut lifted,
#     its implementation's and its page's users are followed (`FlowLayout`); a use inside a base component (Icon) is
#     not followed on through it; a new use that takes a component past the limit fails the script with the decision
#     to make (`.surface(.raised)` or `.surface(flag ? .raised : .sunken)` on the chip entry), while one more entry
#     drawing a base component (a ListRow or a primary Button on it) does not; a base
#     component declared within the limit fails it as stale; an entry where the scan does not look fails it.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root"
script=tools/apple/audit-scope.sh
ui=platforms/apple/Sources/WestronUI
contract=platforms/apple/Sources/WestronContract
catalog=platforms/apple/Sources/WestronCatalog
failures=0

fail() {
  echo "audit-scope-test: FAIL: $*" >&2
  failures=$((failures + 1))
}
ok() { echo "audit-scope-test: ok: $*"; }

work="$(mktemp -d "${TMPDIR:-/tmp}/westron-audit-scope-test.XXXXXX")"
trap 'rm -rf "$work"' EXIT

# The cases run in parallel, at most `jobs_max` at a time: each is a run of the script or two, a fraction of a second
# spent scanning the sources (about 0.3 s, and a copy of them for the cases below that change one), so in a row they
# took about 20 s. `run_case <command> [ARG …]` starts one in the background, with its output in files of its own and
# a copy directory of its own (`copy`); `reap` waits for the oldest one, prints its output, then counts its failures:
# its FAIL lines, or one naming the case when it exits otherwise non-zero. The output keeps the cases' order.
jobs_max="${WESTRON_AUDIT_SCOPE_JOBS:-$(getconf _NPROCESSORS_ONLN 2> /dev/null || echo 4)}"
[ "$jobs_max" -le 8 ] || jobs_max=8
started=0
reaped=0
run_case() {
  local n="$started"
  (
    failures=0
    copy="$work/copy.$n"
    copy_script="$copy/tools/apple/audit-scope.sh"
    "$@"
    [ "$failures" -eq 0 ]
  ) > "$work/case.$n.out" 2> "$work/case.$n.err" &
  pids[n]=$!
  names[n]="$*"
  started=$((started + 1))
  if [ $((started - reaped)) -ge "$jobs_max" ]; then reap; fi
}
reap() {
  local n="$reaped" status=0 count
  wait "${pids[n]}" || status=$?
  cat "$work/case.$n.out"
  cat "$work/case.$n.err" >&2
  count="$(grep -c '^audit-scope-test: FAIL' "$work/case.$n.err" || true)"
  failures=$((failures + count))
  if [ "$status" -ne 0 ] && [ "$count" -eq 0 ]; then
    fail "the case \"${names[n]}\" exited with status $status"
  fi
  reaped=$((reaped + 1))
}

# Feeds <path> to <script> (default: the repository's) and compares the line it prints with <expected>; <label>, if
# given, names the case instead of the path.
expect() {
  local path="$1" expected="$2" run="${3:-$script}" label="${4:-$1}" got
  if ! got="$(printf '%s\n' "$path" | "$run" 2> /dev/null)"; then
    fail "$label: the script failed"
  elif [ "$got" = "$expected" ]; then
    ok "$label → ${expected:-nothing}"
  else
    fail "$label → \"$got\", expected \"$expected\""
  fi
}

# A component's paths.
run_case expect "$ui/Generated/Disclosure+Contract.swift" list-row,list-row-pinned,disclosure
# Its enums in WestronContract (decisions/0017): the same entries as the component's other generated file.
run_case expect "$contract/Generated/Disclosure+Contract.swift" list-row,list-row-pinned,disclosure
run_case expect "$contract/Generated/Rule+Contract.swift" rule,choice-list-sheet,empty-state,form,color-in-use
run_case expect "$catalog/Generated/Chip+Matrix.swift" chip
run_case expect "$catalog/Components/DisclosurePages.swift" disclosure
run_case expect spec/components/text-field/text-field.spec.yaml \
  text-field,text-field-glyphs,text-field-behavior,text-field-focus-framed,text-field-focus-inline,form
# Use, exactly.
run_case expect "$ui/Disclosure/DisclosureVariantStyle.swift" list-row,list-row-pinned,disclosure
# Not through a base component: list-row draws Rule only inside ListRow (its insertion mark).
run_case expect "$ui/Rule/Rule.swift" rule,choice-list-sheet,empty-state,form,color-in-use
# Not a use: Chip's `.toggleStyle(.chip)` (the system's `.buttonStyle(.plain)`: in a copy, below).
run_case expect "$ui/Checkbox/CheckboxVariantStyle.swift" checkbox,checkbox-in-list,list-row,list-row-in-list,disclosure
run_case expect "$ui/Chip/ChipStyles.swift" chip
# A base component: its own entries only, and it says so.
button_entries="button,button-destructive,button-states,button-states-destructive,button-states-destructive-disabled,\
button-behavior,button-floating,button-floating-sizes,button-floating-states,button-floating-before-26"
run_case expect "$ui/Button/ButtonVariantStyle.swift" "$button_entries"
run_case expect "$catalog/Components/ButtonPages.swift" "$button_entries"
run_case expect "$ui/Icon/Icon.swift" icon
run_case expect "$ui/ListRow/ListRow.swift" list-row,list-row-in-list,list-row-pinned
says_base() {
  local base="$1"
  if printf '%s\n' "$ui/$base/$base.swift" | "$script" 2>&1 > /dev/null |
    grep -q "$base is a base component.*nightly run"; then
    ok "$base's change says it is a base component"
  else
    fail "$base's change does not say it is a base component"
  fi
}
for base in Button Icon ListRow; do
  run_case says_base "$base"
done
# A Foundations page that shares nothing.
run_case expect "$catalog/Foundations/MotionPage.swift" motion
# A pattern (decisions/0018): its document and each file of its catalog directory give its entry; a pattern with no
# directory in the catalog gives nothing; a component its entry draws gives it too.
run_case expect spec/patterns/choice-list-sheet.md choice-list-sheet
run_case expect "$catalog/Patterns/ChoiceListSheet/ChoiceSheet.swift" choice-list-sheet
run_case expect "$catalog/Patterns/ChoiceListSheet/ChoiceListSheetPage.swift" choice-list-sheet
run_case expect spec/patterns/empty-state.md empty-state,loading
# A pattern whose catalog code another pattern's entry uses gives that entry too: `loading` draws `EmptyState` and
# `StatusLine`; its own directory is used by no other entry.
run_case expect "$catalog/Patterns/EmptyState/EmptyState.swift" empty-state,loading
run_case expect "$catalog/Patterns/EmptyState/EmptyStatePage.swift" empty-state,loading
run_case expect spec/patterns/errors.md errors,loading
run_case expect "$catalog/Patterns/Errors/Errors.swift" errors,loading
run_case expect "$catalog/Patterns/Loading/Loading.swift" loading
run_case expect spec/patterns/loading.md loading
run_case expect spec/patterns/no-such-pattern.md ""
run_case expect "$ui/IconTile/IconTile.swift" icon-tile,list-row,choice-list-sheet,empty-state,loading
# Shared paths and paths outside any component.
run_case expect "$catalog/Catalog.swift" ""
run_case expect "$catalog/Generated/ComponentMatrix+All.swift" ""
run_case expect "$ui/TokenAdapters.swift" ""
run_case expect tokens/semantic/motion.tokens.json ""
run_case expect Package.swift ""
# A module's documentation catalog (decisions/0021) draws nothing: alone it gives no entry, beside a component's file
# only that component's.
run_case expect "$ui/WestronUI.docc/Components/Chip-Component.md" ""
run_case expect "$ui/WestronUI.docc/WestronUI.md" ""
run_case expect "$contract/WestronContract.docc/WestronContract.md" ""
run_case expect platforms/apple/Sources/WestronTokens/WestronTokens.docc/WestronTokens.md ""
run_case expect "$ui/WestronUI.docc/Components/Chip-Component.md
$ui/Chip/ChipStyles.swift" chip "" "a WestronUI.docc article and ChipStyles.swift"
says_docc() {
  if printf '%s\n' "$ui/WestronUI.docc/GettingStarted.md" | "$script" 2>&1 > /dev/null |
    grep -q "nothing on a pull request: a module's documentation catalog"; then
    ok "a documentation catalog's path says why it gives nothing"
  else
    fail "a documentation catalog's path does not say why it gives nothing"
  fi
}
run_case says_docc

# The declared base components and every count beyond a component's own entries. Surface stands at the limit, 5, on
# purpose (the script's header, "Use"): when it changes, look at the cut before you update this.
want_margins="Button impl: 0 (base component
Button page: 0 (base component
Checkbox impl: 3
Checkbox page: 0
Chip impl: 0
Chip page: 0
Disclosure impl: 2
Disclosure page: 0
Icon impl: 0 (base component
Icon page: 0 (base component
IconTile impl: 4
IconTile page: 0
ListRow impl: 0 (base component
ListRow page: 0 (base component
Rule impl: 4
Rule page: 0
Surface impl: 5
Surface page: 0
Text impl: 0
Text page: 0
TextField impl: 1
TextField page: 0
ChoiceListSheet pattern: 0
EmptyState pattern: 1
Errors pattern: 1
Form pattern: 0
Loading pattern: 0"
pinned_margins() {
  local margins
  margins="$("$script" --uses 2> /dev/null | grep -v '^ ' |
    sed -E 's/^([A-Za-z]+ [a-z]+: [0-9]+( \(base component)?).*/\1/')"
  if [ "$margins" = "$want_margins" ]; then
    ok "the base components (Button, Icon, ListRow) and every count beyond a component's or a pattern's own entries," \
      "as pinned"
  else
    fail "the counts beyond a component's own entries changed; look at the cut and the limit, then update this:"
    diff <(echo "$want_margins") <(echo "$margins") >&2 || true
  fi
}
run_case pinned_margins

# Every entry: the registry the script reads is the set of entries the catalog declares, each once.
every_entry() {
  local registered declared duplicates
  registered="$("$script" --registry)" || fail "the script reads no registry"
  declared="$(find "$catalog" -name '*.swift' -print0 | sort -z | xargs -0 perl -0777 -ne \
    'while (/static\s+let\s+(\w+)\s*=\s*CatalogEntry\(\s*id:/g) { print "$1\n" }' | sort)"
  if [ "$(sort <<< "$registered")" = "$declared" ]; then
    ok "the registry reads as every entry the catalog declares ($(wc -l <<< "$declared" | tr -d ' '))"
  else
    fail "the registry the script reads and the entries the catalog declares differ:"
    diff <(sort <<< "$registered") <(echo "$declared") >&2 || true
  fi
  duplicates="$(sort <<< "$registered" | uniq -d)"
  [ -z "$duplicates" ] || fail "entries read twice from the registry: $duplicates"
}
run_case every_entry
# Every component page at once: their entries and those that use their code, in the registry's order (no page's
# code is used by another entry but Button's, a base component's: the color pages and `controls` are not given).
run_case expect "$(find "$catalog/Components" -name '*Pages.swift' | sort)" \
  "$button_entries,text,icon,icon-tile,surface,rule,checkbox,checkbox-in-list,chip,list-row,list-row-in-list,\
list-row-pinned,disclosure,text-field,text-field-glyphs,text-field-behavior,text-field-focus-framed,\
text-field-focus-inline" "" \
  "every component page at once"

# A registry in a shape the script cannot read fails it, rather than auditing nothing.
unknown_registry() {
  local output
  mkdir -p "$copy/tools/apple" "$copy/$catalog/Components"
  cp "$script" "$copy/tools/apple/"
  cp "$catalog/Components/ChipPages.swift" "$copy/$catalog/Components/"
  cat > "$copy/$catalog/Catalog.swift" << 'EOF'
public enum Catalog {
    public static let entries: [CatalogEntry] = Registry.make()

    public static func entry(id: String) -> CatalogEntry? { nil }
}
EOF
  if output="$(echo "$catalog/Components/ChipPages.swift" | "$copy_script" 2>&1)"; then
    fail "a registry read as empty did not fail the script: \"$output\""
  elif grep -q "no entry read from the registry" <<< "$output"; then
    ok "a registry in an unknown shape fails the script"
  else
    fail "a registry in an unknown shape failed the script with: $output"
  fi
}
run_case unknown_registry

# The legs (`--legs`, ci.yml's matrix): at most 3 entries a leg; up to 3, one leg with no shard; a heavy entry alone.
expect_legs() {
  local entries="$1" expected="$2" got
  if ! got="$(printf '%s\n' "$entries" | "$script" --legs 2> /dev/null)"; then
    fail "--legs of \"$entries\": the script failed"
  elif [ "$got" = "$expected" ]; then
    ok "--legs of ${entries:-no entries} → $expected"
  else
    fail "--legs of \"$entries\" → $got, expected $expected"
  fi
}
# One leg: the single-leg form, its entries the whole line.
one_leg() { echo "[{\"entries\":\"$1\",\"name\":\"\",\"slug\":\"\"}]"; }
# The legs whose entries are the arguments, one leg an argument, as --legs prints them.
legs_of() {
  local n=$# i=0 entries legs=""
  for entries in "$@"; do
    i=$((i + 1))
    legs+="${legs:+,}{\"entries\":\"$entries\",\"name\":\" ($i/$n: ${entries//,/, })\",\"slug\":\"-leg${i}of$n\"}"
  done
  echo "[$legs]"
}
# Light entries keep the legs of 3.
run_case expect_legs "" "$(one_leg "")"
run_case expect_legs icon "$(one_leg icon)"
run_case expect_legs icon,icon-tile,surface "$(one_leg icon,icon-tile,surface)"
run_case expect_legs icon,icon-tile,surface,rule "$(legs_of icon,icon-tile,surface rule)"
run_case expect_legs icon,icon-tile,surface,rule,chip,choice-list-sheet,empty-state,errors,loading,icons \
  "$(legs_of icon,icon-tile,surface rule,chip,choice-list-sheet empty-state,errors,loading icons)"
# A heavy entry alone in its leg (heavy_entries): alone it is one leg; PR #295's three, three legs; the light ones
# packed 3 a leg around them, each leg in the line's order and the legs in the order of their first entries.
run_case expect_legs list-row "$(one_leg list-row)"
run_case expect_legs list-row,list-row-in-list,disclosure "$(legs_of list-row list-row-in-list disclosure)"
run_case expect_legs icon,list-row,disclosure "$(legs_of icon list-row disclosure)"
run_case expect_legs icon,list-row,disclosure,empty-state "$(legs_of icon,empty-state list-row disclosure)"
run_case expect_legs checkbox,checkbox-in-list,list-row,list-row-in-list,disclosure \
  "$(legs_of checkbox,checkbox-in-list list-row list-row-in-list disclosure)"
run_case expect_legs \
  icon,icon-tile,list-row,list-row-in-list,disclosure,choice-list-sheet,empty-state,errors,loading,icons \
  "$(legs_of icon,icon-tile,choice-list-sheet list-row list-row-in-list disclosure empty-state,errors,loading icons)"
# Button's ten entries, two heavy: 2 + ⌈8 / 3⌉ = 5 legs, not the 8 shards of #296.
run_case expect_legs "$button_entries" "$(legs_of button,button-destructive,button-states-destructive button-states \
  button-states-destructive-disabled,button-behavior,button-floating-sizes button-floating \
  button-floating-states,button-floating-before-26)"
# PR #300's scope (run 47797670067, #153): 22 entries, 5 heavy, 11 legs, not the 20 shards it ran in.
pr300="$button_entries,checkbox,checkbox-in-list,chip,list-row,list-row-in-list,disclosure,text-field,\
text-field-glyphs,text-field-behavior,text-field-focus-framed,text-field-focus-inline,form"
run_case expect_legs "$pr300" "$(legs_of button,button-destructive,button-states-destructive button-states \
  button-states-destructive-disabled,button-behavior,button-floating-sizes button-floating \
  button-floating-states,button-floating-before-26,checkbox checkbox-in-list,chip,text-field list-row \
  list-row-in-list disclosure text-field-glyphs,text-field-behavior,text-field-focus-framed \
  text-field-focus-inline,form)"

# What the legs hold, each its own list (WESTRON_ENTRY): every entry of the line once, each leg in the line's order
# and the legs in the order of their first entries, no leg above 3, each heavy entry alone, and heavy + ⌈light / 3⌉
# legs; for the scopes a contract gives, for #300's and for every entry the catalog declares. And each heavy entry
# the script names is an entry of the catalog, so that a renamed one fails here.
catalog_ids() {
  find "$catalog" -name '*.swift' -print0 | xargs -0 perl -0777 -ne \
    'while (/static\s+let\s+\w+\s*=\s*CatalogEntry\(\s*id:\s*"([^"]+)"/g) { print "$1\n" }'
}
heavy_names() {
  sed -n '/^heavy_entries="$/,/^"$/p' "$script" | sed -nE 's/^([a-z0-9-]+( [a-z0-9-]+)*):.*/\1/p' | tr ' ' '\n'
}
expect_legs_select() {
  local line="$1" label="$2" legs n i k size ids leg members problems="" heavy heavies=0 lights=0 want last=-1 pos
  local -a order=()
  if [ -z "$line" ]; then
    ok "--legs of $label: nothing to audit"
    return
  fi
  heavy="$(heavy_names)"
  IFS=, read -ra ids <<< "$line"
  if ! legs="$(printf '%s\n' "$line" | "$script" --legs 2> /dev/null)"; then
    fail "--legs of $label: the script failed"
    return
  fi
  for ((k = 0; k < ${#ids[@]}; k++)); do
    if grep -qxF -- "${ids[k]}" <<< "$heavy"; then heavies=$((heavies + 1)); else lights=$((lights + 1)); fi
  done
  want=$((heavies + (lights + 2) / 3))
  n=0
  while IFS= read -r leg; do
    n=$((n + 1))
    IFS=, read -ra members <<< "$leg"
    size=${#members[@]}
    [ "$size" -ge 1 ] || problems+=" leg $n holds nothing;"
    if [ "$size" -gt 3 ]; then problems+=" leg $n holds $size;"; fi
    pos=-1
    for ((i = 0; i < size; i++)); do
      if [ "$size" -gt 1 ] && grep -qxF -- "${members[i]}" <<< "$heavy"; then
        problems+=" ${members[i]} shares leg $n;"
      fi
      # Its place in the line: after the leg's previous entry, and the leg's first after the previous leg's first.
      for ((k = 0; k < ${#ids[@]}; k++)); do
        if [ "${ids[k]}" = "${members[i]}" ]; then break; fi
      done
      if [ "$k" -ge ${#ids[@]} ]; then
        problems+=" ${members[i]} in leg $n is not in the line;"
      elif [ "$k" -le "$pos" ]; then
        problems+=" ${members[i]} out of the line's order in leg $n;"
      fi
      if [ "$i" -eq 0 ]; then
        if [ "$k" -le "$last" ]; then problems+=" leg $n starts before leg $((n - 1));"; fi
        last=$k
      fi
      pos=$k
      order+=("${members[i]}")
    done
  done < <(grep -oE '"entries":"[^"]*"' <<< "$legs" | cut -d'"' -f4)
  if [ "$(printf '%s\n' "${order[@]}" | sort)" != "$(printf '%s\n' "${ids[@]}" | sort)" ]; then
    problems+=" the legs do not hold every entry of the line exactly once;"
  fi
  if [ "$n" -ne "$want" ]; then problems+=" $n legs, not $heavies heavy + ⌈$lights / 3⌉ = $want;"; fi
  if [ -z "$problems" ]; then
    ok "--legs of $label: ${#ids[@]} entries in $n leg$([ "$n" = 1 ] || echo s), each once and in order," \
      "each heavy entry alone, none above 3"
  else
    fail "--legs of $label:$problems"
  fi
}
for spec in spec/components/*/*.spec.yaml; do
  run_case expect_legs_select "$(printf '%s\n' "$spec" | "$script" 2> /dev/null)" \
    "$(basename "$spec" .spec.yaml)'s scope"
done
run_case expect_legs_select "$pr300" "PR #300's scope"
run_case expect_legs_select "$(catalog_ids | paste -sd, -)" "every entry of the catalog"
heavy_in_catalog() {
  local name ids
  ids="$(catalog_ids)"
  for name in $(heavy_names); do
    if grep -qxF -- "$name" <<< "$ids"; then ok "the heavy entry $name is an entry of the catalog"; else
      fail "the heavy entry $name (heavy_entries in $script) is no entry of the catalog"
    fi
  done
}
run_case heavy_in_catalog

# Copies of the sources, each with one use added; the script follows it with no change of its own. Each case makes
# its own copy, in its own directory (`copy`, set by run_case).
fresh_copy() {
  rm -rf "$copy"
  mkdir -p "$copy/tools/apple" "$copy/platforms/apple/Sources"
  cp "$script" "$copy/tools/apple/"
  cp -R "$ui" "$contract" "$catalog" "$copy/platforms/apple/Sources/"
}
# Adds the code <line> to the body of the entry <name> in the page <file> of the copy.
add_to_entry() {
  local file="$copy/$1" name="$2" line="$3"
  LINE="$line" perl -0pi -e 's/(static let \Q'"$name"'\E = CatalogEntry\([^{]*\{\n)/$1        $ENV{LINE}\n/' "$file"
  grep -qF "        $line" "$file" || fail "the entry $name in $1 could not be given \"$line\": its shape changed"
}
# Expects the copy's script to fail on <path> with output that matches <pattern>.
expect_failure() {
  local path="$1" pattern="$2" what="$3" output
  if output="$(echo "$path" | "$copy_script" 2>&1)"; then
    fail "$what did not fail the script: \"$output\""
  elif grep -qE "$pattern" <<< "$output"; then
    ok "$what fails the script: $(grep -E "$pattern" <<< "$output" | head -1 | cut -c1-140)…"
  else
    fail "$what failed the script with: $output"
  fi
}

rule_page="$catalog/Components/RulePages.swift"
chip_page="$catalog/Components/ChipPages.swift"
copy_type() {
  fresh_copy
  add_to_entry "$chip_page" chip 'Rule()'
  expect "$ui/Rule/Rule.swift" rule,chip,choice-list-sheet,empty-state,form,color-in-use "$copy_script" \
    "a type (the chip entry draws a Rule): Rule.swift"
}
run_case copy_type
copy_top_level_let() {
  fresh_copy
  echo 'let auditScopeProbe = ChipVariant.chip' >> "$copy/$catalog/Foundations/AdaptiveGrid.swift"
  add_to_entry "$rule_page" rule 'EmptyView().id(auditScopeProbe)'
  expect "$ui/Chip/ChipStyles.swift" rule,chip "$copy_script" \
    "a top-level let (the rule entry, auditScopeProbe = ChipVariant.chip): ChipStyles.swift"
}
run_case copy_top_level_let
copy_extension_property() {
  fresh_copy
  add_to_entry "$rule_page" rule 'EmptyView().environment(\.forcedChipStates, [])'
  expect "$ui/Chip/ChipStyles.swift" rule,chip "$copy_script" \
    "an extension's property (the rule entry, \\.forcedChipStates): ChipStyles.swift"
}
run_case copy_extension_property
copy_function() {
  fresh_copy
  add_to_entry "$rule_page" rule 'EmptyView().onChipHover { _ in }'
  expect "$ui/Chip/ChipStyles.swift" rule,chip "$copy_script" \
    "a function (the rule entry, .onChipHover { … }): ChipStyles.swift"
}
run_case copy_function
copy_initializer() {
  fresh_copy
  add_to_entry "$rule_page" rule 'Toggle(isOn: .constant(true), accessibilityLabel: "Probe")'
  expect "$ui/Checkbox/CheckboxVariantStyle.swift" rule,checkbox,checkbox-in-list,list-row,list-row-in-list,disclosure \
    "$copy_script" "an initializer on Toggle (the rule entry, Toggle(isOn:accessibilityLabel:)):"\
" CheckboxVariantStyle.swift"
}
run_case copy_initializer
# Button's cut lifted (and the limit raised to its count): its implementation's users are followed, but not the
# system's `.buttonStyle(.plain)` (Disclosure's page), and so are its page's (`FlowLayout`). ListRow's cut is lifted
# with it, since at that limit, Button's 9, ListRow's 8 fit and its declaration would be stale; it adds no entry here.
copy_button_cut_lifted() {
  fresh_copy
  perl -0pi -e 's/^Button: .*\n(?:  .*\n)*//m; s/^ListRow: .*\n(?:  .*\n)*//m; s/^fan_out_limit=5$/fan_out_limit=9/m' \
    "$copy_script"
  expect "$ui/Button/ButtonVariantStyle.swift" "$button_entries,text-field-behavior,text-field-focus-framed,\
text-field-focus-inline,empty-state,form,errors,loading,color-in-use,controls" "$copy_script" \
    "Button's cut lifted, not \`.buttonStyle(.plain)\`: ButtonVariantStyle.swift"
  expect "$catalog/Components/ButtonPages.swift" \
    "$button_entries,checkbox,chip,color-categories,color-in-use,controls" "$copy_script" "Button's cut lifted, a page's code other pages use (FlowLayout): ButtonPages.swift"
}
run_case copy_button_cut_lifted
# Icon, a base component, drawing a Chip: Chip's change selects Icon's users neither through it nor past the limit.
copy_use_inside_base() {
  fresh_copy
  printf '\nextension Icon {\n    var auditScopeProbe: ChipVariant { .chip }\n}\n' >> "$copy/$ui/Icon/Icon.swift"
  expect "$ui/Chip/ChipStyles.swift" chip "$copy_script" \
    "a use inside Icon, a base component (Icon draws ChipVariant): ChipStyles.swift"
}
run_case copy_use_inside_base
# The tripwire: a new use that takes a component past the limit fails the script, which says what to decide.
decision="would select 6 entries beyond its own, more than the limit of 5.*Decide.*declare Surface a base"
copy_past_the_limit() {
  fresh_copy
  add_to_entry "$chip_page" chip 'EmptyView().surface(.raised)'
  expect_failure "$ui/Surface/Surface.swift" "a change to Surface $decision" \
    "a sixth entry drawing Surface (the chip entry, .surface(.raised))"
  expect_failure "$catalog/Foundations/MotionPage.swift" "a change to Surface $decision" \
    "that use, on a pull request that changes no component"
}
run_case copy_past_the_limit
copy_past_the_limit_no_case() {
  fresh_copy
  add_to_entry "$chip_page" chip 'EmptyView().surface(flag ? .raised : .sunken)'
  expect_failure "$ui/Surface/Surface.swift" "a change to Surface $decision" \
    "a sixth entry drawing Surface with no case written out (.surface(flag ? .raised : .sunken))"
}
run_case copy_past_the_limit_no_case
# One more entry drawing a base component is past no limit: its change still gives its own entries only.
copy_list_row_entry() {
  fresh_copy
  add_to_entry "$chip_page" chip 'ListRow { Text("Probe") }'
  expect "$ui/ListRow/ListRow.swift" list-row,list-row-in-list,list-row-pinned "$copy_script" \
    "a ninth entry drawing ListRow, a base component (the chip entry, a ListRow): ListRow.swift"
}
run_case copy_list_row_entry
copy_button_entry() {
  fresh_copy
  add_to_entry "$chip_page" chip 'Button("Probe") {}.buttonStyle(.primary)'
  expect "$ui/Button/ButtonVariantStyle.swift" "$button_entries" "$copy_script" \
    "a tenth entry drawing Button, a base component (the chip entry, .buttonStyle(.primary)):"\
" ButtonVariantStyle.swift"
}
run_case copy_button_entry
# A base component declared within the limit fails the script: its declaration is stale.
copy_stale_base() {
  fresh_copy
  perl -0pi -e 's/^(base_components=")\n/$1\nChip: a probe of the test\n/m' "$copy_script"
  expect_failure "$ui/Chip/ChipStyles.swift" "Chip is declared a base component.*stale" \
    "Chip declared base, within the limit"
}
run_case copy_stale_base
# An entry where the scan does not look for one fails the script, rather than being left out of every scope.
copy_odd_entry() {
  fresh_copy
  cat >> "$copy/$chip_page" << 'EOF'

struct OddEntries {
    static let odd = CatalogEntry(id: "odd", title: "Odd", section: .components) { ChipPage() }
}
EOF
  expect_failure "$ui/Rule/Rule.swift" "is not a static let in an extension of CatalogEntry" \
    "an entry outside an extension of CatalogEntry"
}
run_case copy_odd_entry

while [ "$reaped" -lt "$started" ]; do reap; done
if [ "$failures" -gt 0 ]; then
  echo "audit-scope-test: $failures failed" >&2
  exit 1
fi
echo "audit-scope-test: all passed"
