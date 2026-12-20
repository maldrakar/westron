# 0007. Inserted-row entry transition (`animatesInsertion`)

Date: 2026-12-20. Status: approved under the owner's confirmation on pilot `todo-app#293` and standing delegation
(`CLAUDE.md`), `#337`.

## Context

In the pilot (`todo-app#293`, verified by the owner on iPhone 13 Pro Max on iOS 26), creating a new list or area inline
in a tree previously mounted the new row at full height on Frame 0 before the software keyboard slid up. Adding an
opt-in `animatesInsertion` transition to `ListRow` lets a newly inserted row (`ListRow` or a product's inline field row
standing in for a `ListRow` during creation, refs `#325`, `#331`) unfold smoothly from height `0` to its natural height
with `0 -> 1` opacity on `motion.enter` (`motion.fade` at full natural height under Reduce Motion), with zero resting
pixel change and zero steady-state scroll overhead once settled.

## Decision

1. **Default behavior stays unchanged.** By default (`animatesInsertion` off), `ListRow` keeps its existing resting
   layout and appearance with zero change to existing rows or snapshot matrices, and zero steady-state scroll overhead.
2. **Opt-in context setting `animatesInsertion`.** `ListRow` adds the boolean context setting `animatesInsertion`:
   - On Apple, `.listRowAnimatesInsertion(_: Bool = true)` on `View` wraps the modified row view directly (rather than
     cascading via environment to descendant rows) so a product applies it directly to any newly inserted row — whether
     a `ListRow` or an inline field row standing in for a `ListRow` during creation.
   - On Web, `data-list-row-animates-insertion` on the row or an ancestor (`data-list-row-animates-insertion="false"`
     turns it off) applies the entry fade to matching `.westron-list-row` elements.
3. **Unfold and fade mechanics.**
   - **Apple (iOS 17+, macOS 14+, watchOS 10+):** When mounted with `animatesInsertion == true` (or toggled
     `false -> true`), reveal `progress` starts at `0` and animates to `1` on `motion.enter` (`motion.fade` under
     Reduce Motion). While active (`animatesInsertion && !isSettled`):
     - A `Layout` measures the child at unconstrained height (`ProposedViewSize(width: proposal.width, height: nil)`),
       caches the measurement per width within the pass, places the child at `bounds.origin` (`.topLeading`) at its full
       natural height (`ProposedViewSize(width: bounds.width, height: natural.height)`) so view identity and internal
       geometry stay unbroken from Frame 0, and reports revealed height `max(0, naturalHeight) * max(0, progress)`
       (full `max(0, naturalHeight)` immediately under Reduce Motion).
     - A vertical-only clip shape (`clipsVertically: !reduceMotion`) clips `y` to `[rect.minY, rect.minY + max(0,
       rect.height)]` while bleeding horizontally by `space.800` so outer focus rings (`stroke.focus` +
       `space.focus-offset`) and leading tiles are never clipped horizontally.
     - Opacity is `min(max(progress, 0), 1)`, clamping spring overshoot above `1` and undershoot below `0`.
     - Once settled via animation completion (`.removed`) or a structured fallback task
       (`Westron.Transition.enter.duration + Westron.Transition.reveal.duration`, or `Westron.Transition.fade.duration`
       under Reduce Motion, for headless hosts without display-link completion), or whenever `animatesInsertion` is
       `false`, the layout passes `sizeThatFits` and `placeSubviews` straight through, the clip expands on all four
       sides by `space.800`, and opacity is `1`.
     - Toggling `animatesInsertion` to `false` snaps `progress = 1` and `isSettled = true` with animations disabled so
       clearing the flag after settle never reverse-animates.
   - **Web:** CSS keyframes (`westron-list-row-insert`) fade `opacity` from `0` to `1` on `motion.enter`
     (`motion.fade` under `prefers-reduced-motion: reduce`), with `data-list-row-animates-insertion="false"` resetting
     `animation: none`. On Web the row takes its natural block size at once while fading opacity in `motion.enter`,
     where Apple runs the clipped spring height curtain (`0 -> naturalHeight`).
