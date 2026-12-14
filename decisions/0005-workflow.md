# 0005. Workflow

Date: 2026-11-14. Status: accepted. Revised 2026-11-18: a phase may ship as one pull request when the owner says so.

## Decision

Work runs spec-first: the human makes the design decisions, Claude Code writes the specifications and the implementation.

Each component passes three approval gates, all held by the human:

1. **Contract.** The agent asks about purpose, variants, states and accessibility, then writes the contract and a short decision. The human approves the contract.
2. **Screenshot matrix.** The agent implements the component and adds it to the catalog and the snapshot tests. The human reviews the state matrix and the snapshot diff.
3. **Release.** Only the human runs it.

If a gap turns up during implementation, the contract is fixed first, then the code.

## GitHub

- One public monorepo.
- Phases are milestones, tasks are issues.
- Each component gets an issue and a pull request with the contract, the implementation and the screenshot matrix.
  A phase may ship as one pull request instead, when the owner says so (revision of 2026-11-18, below).
- Decisions are stored as files in `decisions/`, not in issues.
- One version for the whole repository: SwiftPM takes versions from the repository tags.

## Revision of 2026-11-18

The first version gave each component its own pull request. A CI run on a pull request takes about an hour and a
half (runs 44301767788, 44315755921 and 44339047592 took from 1 h 24 min to 1 h 50 min), and every push runs it
again. On 2026-11-18 the owner decided that phase 3 ships as one pull request:

- A phase **may** ship as one pull request when the owner says so. The default stays one pull request per issue.
- Such a phase has one branch, named after it (`phase-3/primitives-and-forms`). Each component still has its own
  issue, its own contract approval (gate 1) and its own review of the snapshot matrix (gate 2). Each component is
  merged into the phase branch locally once its gates pass.
- The phase branch goes to `main` in a single pull request that closes all the phase's issues.
- One intermediate push, of a draft pull request after the first component, is allowed, so that failures that show
  only on the CI runner turn up early.

## Note of 2026-12-05: how agents use the checks

Since 2026-12-04 a pull request runs only the Mac jobs its changes need (decisions/0008, note of 2026-12-04): one of
documents alone is green in about 3 minutes, one that touches Swift sources or the scripts a Mac check runs waits
30–50 minutes. A look at the weeks before found that most of the waiting was not the checks themselves but how agents
used them: implementers that waited for CI, a push for each fix, the same check run again by each agent, a red test
investigated by every agent that met it, the whole audit started where a part of it would do. The revision above still
holds, but every push that touches Swift or the scripts a Mac check runs starts the Mac jobs again and cancels the
running ones, so agents now work by these rules, each written down once where its reader looks:

- an implementer subagent runs the local checks its change needs, commits in its own worktree and reports; a session
  that implements a piece commits only when the human asks; neither waits for CI as part of its piece or polls it, and
  whoever coordinates waits for the pull request's checks once (`CLAUDE.md`);
- one push per review round (`CLAUDE.md`);
- before a push, the agent knows which Mac jobs it starts, and documents that can go apart from code do (`AGENTS.md`,
  the paragraph on CI);
- a check red on the base for a reason not the piece's is reported at once and recorded in an issue, not investigated
  by every agent (`CLAUDE.md`);
- a reviewer quotes the implementer's remembered pass of `tools/apple/check.sh` as one, and runs the check again only
  when it doubts the result (`CLAUDE.md`, the agents in `.claude/agents/`);
- on a branch the nightly checks run only targeted, and a simulator check only as wide as the change (`AGENTS.md`).

Written by the coordinating agent under the owner's standing permission of 2026-12-04 (agent instructions), confirmed
by the owner on 2026-12-05.

## Rules

- A new component appears only for a real product need.
- A parity gap between platforms with no record in the contract is a bug.
- Component code has no raw values, only tokens.
- Instead of saying "tests passed", the agent shows the command output or a screenshot.

## Note of 2026-12-14: Antigravity CLI (.agents/)

`.agents/` at the repository root mirrors `.claude/` for Antigravity CLI (`agy`) without duplicating prose: `.agents/skills.json` points to `.claude/skills` (`/new-component`, `/implement-platform`, `/visual-check`, `/release`), `.agents/rules.json` points to `.claude/rules` (`apple.md`, `tools.md`, carrying both `paths:` and `trigger: glob` / `globs:`), `.agents/agents.json` points to `.agents/agents/` (`spec-reviewer`, `a11y-auditor`, pointing to `.claude/agents/`), and `.agents/hooks.json` runs `.claude/hooks/post-edit.sh` (`PostToolUse`) and `.claude/hooks/stop-checks.sh` (`Stop`). Both hook scripts handle Claude Code and `agy` JSON contracts.
