---
name: adopt
description: Adds westron's block to this product's AGENTS.md, or refreshes it, and proposes a westron-lint.json for the raw-values lint. Only a person starts it, with /westron:adopt in Claude Code or /adopt in Antigravity CLI (agy).
disable-model-invocation: true
argument-hint: "[paths for westron-lint.json]"
---

# Adopt westron in this product

Bring this product's own instructions in step with westron (decisions/0019): the block for its `AGENTS.md`, and a
`westron-lint.json` for the raw-values lint. Change only the files named below: `AGENTS.md` and `CLAUDE.md` in the
project's root, and `westron-lint.json` at the root of the package that depends on westron, which may be a
subdirectory. Show the whole diff at the end, and commit nothing: the person reviews and commits.

The block's source is `../westron/product-agents.md`, relative to this file, in westron's plugin (where Claude Code
sets `CLAUDE_PLUGIN_ROOT`, it is also `${CLAUDE_PLUGIN_ROOT}/skills/westron/product-agents.md`; agy does not set it).
The block is that file's text from its line that starts with `<!-- westron:begin` to its line `<!-- westron:end -->`, both lines included, copied byte for
byte. Never change its words here, and never copy the text above the first marker: if the block is wrong for the
product, say so and draft an issue for westron (https://github.com/maldrakar/westron/issues) instead.

## 0. The dependency on westron

Before you write anything, look for a `Package.swift` in the project whose dependencies name westron (its URL or a
path to a westron checkout); an Xcode project that adds westron as a package names it in its `project.pbxproj` or
`project.xcproj`. If nothing names it, the product does not depend on westron yet: say so first, before the block,
since the block tells agents to build UI from westron's components and tokens, which the product cannot import
without the dependency, and the lint in step 2 needs it too. Offer to add the dependency first, and wait for the
answer: on yes, add it, and show that change in the result; change no manifest or project unasked. Then go on with the
steps below; if the product still has no dependency on westron, say so again in the result (step 3).

## 1. The block in AGENTS.md

Look at `AGENTS.md` and `CLAUDE.md` in the project's root.

- **`AGENTS.md` has the block** (a line that starts with `<!-- westron:begin` and, below it, a line
  `<!-- westron:end -->`): replace everything from the first of those lines to the second, both included, with the
  block. Leave every other line as it is. If the text is already the block, say it is current.
- **`AGENTS.md` exists without the block**: add the block at its end, after one empty line.
- **`AGENTS.md` has only one of the two markers, or either one twice**: change nothing; say what you found and ask the
  person how to proceed.
- **Both files exist and `CLAUDE.md` has no line `@AGENTS.md`**: besides the block in `AGENTS.md` (above), propose
  adding `@AGENTS.md` on a line of its own near the top of `CLAUDE.md`, the rest unchanged, so that Claude Code reads
  the block too; ask before you write it.
- **There is no `AGENTS.md`, only a `CLAUDE.md`**: propose creating `AGENTS.md` with the block and adding a line
  `@AGENTS.md` to `CLAUDE.md`, so that agents outside Claude Code read the block and Claude Code reads it through the
  import. Ask before you write either file; on yes, write `AGENTS.md` with the block alone and put `@AGENTS.md` on a
  line of its own near the top of `CLAUDE.md`, the rest unchanged. If `CLAUDE.md` already holds a copy of the block
  between the markers, propose moving it: the block goes to `AGENTS.md` and leaves `CLAUDE.md`.
- **Neither file exists**: propose creating `AGENTS.md` with the block, and ask before you write it.

## 2. westron-lint.json

The raw-values lint runs as `swift package westron-lint` in the Swift package that depends on westron directly; it
reads `westron-lint.json` at that package's root:

```json
{
  "rawValues": {
    "paths": ["Sources/App/Screens/Lists", "Sources/Features/Lists/ListRowModel.swift"],
    "exclude": ["Sources/App/Screens/Lists/DragGesture.swift"]
  }
}
```

Paths are files or directories relative to the file; a directory is read recursively; every path must exist, and no
other key is allowed.

1. Find the package: the `Package.swift` of the project whose dependencies name westron (its URL or a path to a
   westron checkout). If none names it, say that the lint needs a direct dependency on westron and stop this step.
   Where several do, ask which one.
2. If a `westron-lint.json` is already there, show its paths and ask whether to change them; change nothing unasked.
3. Otherwise ask which paths to list, and list nothing on your own: the list holds the UI code that is built from
   westron, its views and the models they read, and grows screen by screen. Code still drawn by the product's own
   design system and tests stay out. You may offer the directories of the screens and models that import
   `WestronUI`, `WestronTokens` or `WestronContract` as a starting point. Arguments given to the command
   (`$ARGUMENTS`) are the person's answer: list those.
4. Write the file with the paths the person chose, and check that each exists.
5. If `swift` is available and the person agrees, run `swift package westron-lint` in that directory and show the
   tail of its output. Raw values it reports are not this command's to fix: list them, and say that each either takes
   a token or carries `// westron-lint: allow <reason>` on its line or alone on the line above.

## 3. The result

Show the diff of every file you changed or created, with `git diff` and, for a new file, its content; say which steps
changed nothing and why. If the product still has no dependency on westron (step 0), say so again here, first: the
block and the lint wait for it. Do not stage or commit anything. Mention that the person's CI can run
`swift package westron-lint` after its build, and that westron's plugin hook runs it after each edit of a listed file,
both in Claude Code and in Antigravity CLI (agy).
