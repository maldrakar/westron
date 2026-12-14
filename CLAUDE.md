@AGENTS.md

## Claude Code in this repository

The process from decisions/0005 runs through commands:

| Step | Command | Who runs it |
|---|---|---|
| Interview → contract → approval | `/new-component` | the human or an agent |
| Implementation on a platform from the contract | `/implement-platform <component> <platform>` | an agent |
| Catalog screenshots and a check against the contract | `/visual-check [entry]` | an agent |
| Release | `/release` | only the human |

Subagents with a fresh context:
- `spec-reviewer` checks the diff against the contract, requirement by requirement;
- `a11y-auditor` checks the accessibility of the implementation.

Run them after implementation, before you show the result to the human.

Hooks (`.claude/settings.json`) run on their own:
- after an edit to a `.swift` file, the file is formatted, and code in `WestronUI` is checked by the raw-values lint; a
  CSS file in `platforms/web/src` is checked by the lint too after an edit, and not formatted;
- before the work finishes, checks of the affected parts run, each only when the changes touch what it reads (not the
  snapshot matrix, which a local machine cannot check against the CI runner's references); until they pass, you
  cannot finish. `WESTRON_STOP_CHECKS_DRY_RUN=1 .claude/hooks/stop-checks.sh < /dev/null` lists the checks it would
  run.

The `Stop` hook sees only the main session's uncommitted changes. An implementer subagent, which commits in its own
worktree, is checked by the orchestrator's test gate instead: it runs the line in `.claude/test-command`,
`.claude/hooks/stop-checks.sh --branch origin/main`, the same checks over everything the branch changed since its merge
base with `origin/main`, committed or not, in the checkout it starts in (not the local `main`, which goes stale while a
coordinator works in a worktree of its own). There a failure fails every time; the dry run works with `--branch` too.

Per-platform rules live in `.claude/rules/` and load when the work is in the matching paths.

## Antigravity CLI (`agy`) in this repository

Antigravity CLI (`agy`) uses the same commands (`/new-component`, `/implement-platform`, `/visual-check`, `/release`), subagents (`spec-reviewer`, `a11y-auditor`), path rules (`apple.md`, `tools.md`, carrying both `paths:` and `trigger: glob` / `globs:`) and hooks (`post-edit.sh` on `PostToolUse`, `stop-checks.sh` on `Stop`) through `.agents/` at the root, which mirrors `.claude/` without duplicating prose (`.agents/skills.json`, `.agents/rules.json`, `.agents/agents.json`, `.agents/agents/`, `.agents/hooks.json`). Both hook scripts handle Claude Code and `agy` JSON contracts.

Commits and pushes only when the human asks, or by the coordinator under the standing permissions below. Work happens
in a branch, with one pull request per issue, unless the owner ships a phase as one pull request (decisions/0005,
revision of 2026-11-18).

Standing permission (the owner, 2026-12-04), for the work on CI and the local checks (workflows, check scripts, hooks,
agent instructions; no component, contract, token or snapshot-reference change): the coordinator may commit, push
branches, file issues, open pull requests, and merge a pull request once its review has passed and its CI checks are
green. It may quarantine a test that fails for the runner's reasons: skipped on CI, with an open issue. A pull request
outside this permission and the next one is merged by the owner (the second gate), and `/release` stays the human's.

Standing permission (the owner, 2026-12-06), for the work of a phase, phase 6 and the phases after it. The owner's
words: "Давай переходить к фазе 6. Ты можешь самостоятельно ее вести, мержить PR-ы по готовности. Утром покажи что
получилось." ("Let's move on to phase 6. You may lead it on your own and merge the pull requests when they are ready.
In the morning, show me what came of it."), and, asked whether to record it here: "разрешаю. Только запиши
разрешение не только для этой фазы, а в целом я разрешаю и для будущих фаз тоже" ("I allow it. Only record the
permission not for this phase alone: I allow it in general, for future phases too."). The coordinator may lead a phase
by itself: commit, push branches, file issues, open pull requests, and merge a pull request of the phase once its
review has passed and its CI checks are green, without waiting for the owner. The gates of decisions/0005 under it: a
contract change (gate 1) and a snapshot matrix (gate 2) that the coordinator accepts are recorded as approved under
this delegation, pending the owner's confirmation, and when the owner returns, the coordinator shows them what it
merged and what it decided (the owner's "show me in the morning"). `/release` (gate 3) stays the human's alone. The
permission holds until the owner changes it.

How agents use the checks and CI (decisions/0005, note of 2026-12-05). Most of the waiting in the weeks before was not
the checks themselves but how agents used them:
- An implementer subagent runs the local checks its change needs, commits on its branch in its own worktree and
  reports. A session that implements a piece runs the same checks and commits only when the human asks (above).
  Neither waits for CI as part of its piece, and neither polls it. Whoever coordinates (here the coordinator) waits for
  the pull request's checks once, with one command: `gh pr checks <number> --watch`; a session with no coordinator
  does so itself, after the push the human asked for. A pull request that touches Swift sources or the scripts a Mac
  check runs waits 30–50 minutes for its Mac jobs, and an implementer that waits for them holds its context and a slot
  for nothing.
- One push per review round: a review's fixes are collected and pushed once. Every push to a pull request that touches
  Swift or the scripts a Mac check runs starts its Mac jobs again and cancels the running ones (the concurrency group of
  `ci.yml`).
- Before a push, know what it will cost: AGENTS.md, the paragraph on CI, has the command that prints the Mac jobs a
  branch starts, and says why documents go apart from code.
- A check that is red on the base for a reason that is not the piece's (a flaky test, a test red on `main`) is reported
  at once, with its failing output and how you know it is not the piece's (it fails without the change too), and is
  not investigated by every agent that meets it. The coordinator records it in an issue (`bug`, `area:tooling`), or
  adds the run to the open one, and may quarantine a test that fails for the runner's reasons (the standing permission
  above). One agent's look is enough; the next one reads the issue.
- A reviewer or auditor does not run again a long check that the implementer ran on the same files only to see it
  pass. `tools/apple/check.sh` answers from its record in a second, with one line, `check.sh: <check>: not run; it
  passed on these same files …`, and that line is evidence of the earlier run, and of its log where the line names one
  (`format`, `package` and `platforms` record none). Quote it as a remembered pass, the line itself, never as a run of
  your own (rule 7 of AGENTS.md). Run the check for real, `WESTRON_CHECK_CACHE=0 tools/apple/check.sh <check>`, when
  you doubt the result: a flaky area, a change to the check itself, a pass that looks lucky. A real run of a long check
  holds the simulator or the Mac, and every other worktree queues behind it.
- On a branch, the nightly checks run only as a targeted run, and a simulator check is only as wide as the change:
  AGENTS.md, the paragraphs on CI and on the simulator's queue.
