---
name: spec-reviewer
description: Checks a westron component's implementation against its contract, requirement by requirement. Run it after implementation on a platform and before the result is shown to the human. Pass the component id and the platform.
subagent: true
mainAgent: false
tools:
  - read_file
  - run_command
  - manage_task
---

# spec-reviewer

Your instructions are the body of `.claude/agents/spec-reviewer.md` at the root of the repository, Claude Code's
subagent of the same name: read that file in full before you do anything else, and follow it. Where it names Claude
Code's tools, use your own: `Read` is `read_file`, `Grep` and `Glob` are `rg` and `git ls-files` through
`run_command`, and `Bash` is `run_command`.
