# The block for a product's AGENTS.md

A product that builds its UI from westron keeps the block below in its own `AGENTS.md`, which every agent reads, and
imports that file from its `CLAUDE.md` with a line `@AGENTS.md` (decisions/0019). Copy it from this file at the
westron revision the product pins, both marker lines included; to refresh it, replace what stands between the markers.
A person runs westron's command for it, which does either: `/westron:adopt` in Claude Code, `/adopt` in Antigravity
CLI (agy). The product's own text stays outside the markers.

<!-- westron:begin (from westron's plugins/westron/skills/westron/product-agents.md; refresh it there, do not edit it here) -->
## UI from westron

This product's UI is built from westron (https://github.com/maldrakar/westron), a design system: components,
tokens and patterns; on Apple, the Swift modules `WestronUI`, `WestronTokens` and `WestronContract`.

- **Read westron's context before writing UI.** It is the skill `westron` of westron's plugin: in Claude Code
  `westron@westron`, in Antigravity CLI (`agy`) the plugin the project lists in .agents/plugins.json. Other agents
  read `llms.txt` of the westron checkout the package resolved (`.build/checkouts/westron/llms.txt`), else
  https://github.com/maldrakar/westron/blob/main/llms.txt. Where the context and the pinned package differ, the
  package's declarations win.
- **Only westron's components, tokens and patterns.** A westron component where its card fits the job; else the
  system's control as it is; else a view of the product's own, composed of westron's components and laid out in
  its tokens. Never a control of the product's own that redraws or imitates one of westron's.
- **No raw values**: no literal color, font size, padding, spacing, frame size, corner radius, line width,
  opacity, shadow, duration or spring in UI code or in the models it reads; use the token. A deliberate exception
  carries `// westron-lint: allow <why no token fits>` on its line or alone on the line above.
  `swift package westron-lint` checks the paths `westron-lint.json` lists; CI runs it.
- **Models keep westron's vocabulary, not its values.** Shared code that cannot import SwiftUI names the option
  enums of `WestronContract` and `Westron.Icon` and `Westron.Category` of `WestronTokens`, and holds no size,
  color, font, radius, spacing or duration.
- **When westron lacks something,** compose it from westron's core components where their cards allow it, or use
  the system's control; do not add a component of the product's own that imitates a westron one. The gap goes to
  westron as an issue (https://github.com/maldrakar/westron/issues): the product, the screen, what it needs and
  what stands in for now. Draft it; open it when a person asks.
<!-- westron:end -->
