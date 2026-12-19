# 0005. Inline field-to-row exit transition (`animatesFromField`)

Date: 2026-12-19. Status: approved under the owner's confirmation on pilot `todo-app#287` and standing delegation
(`CLAUDE.md`), `#331`.

## Context

In the pilot (`todo-app`'s Lists and List screens), committing or cancelling an inline edit replaces a single-line
`TextField(.framed, size: .m)` back with a `ListRow`. Without an exit transition, the framed capsule and focus ring
vanish abruptly while the title jumps back to its resting column and trailing content pops in.

## Decision

1. **Default behavior stays unchanged.** By default (`animatesFromField` off), `ListRow` keeps its existing resting
   layout and appearance with zero change to existing rows or snapshot matrices.
2. **Opt-in context setting `animatesFromField`.** `ListRow` adds the boolean context setting `animatesFromField`
   (`.listRowAnimatesFromField(_: Bool = true)` on Apple, `data-list-row-animates-from-field` on Web), cascading
   through the subtree so a product turns it on only for a `ListRow` mounting in place of an inline single-line framed
   `TextField`.
3. **Live row settling from the field pose.** When `animatesFromField` is on, the `ListRow` mounts immediately with its
   live pressability and resting accessibility representation while settling from the field's pose to the row's resting
   pose:
   - The leading slot and ancestor `guides` stay stationary at full opacity.
   - The words column starts offset at inline-start by `space.250` (scaled relative to the title's text style on Apple;
     `0` under Reduce Motion or on `watchOS`) and glides to `0` on `motion.leave`.
   - Around the words column — from the words column's inline-start edge (after indent, `container.paddingHorizontal`,
     and `leading` + `container.gap` if present) to the row's inline-end `container.paddingHorizontal` edge, vertically
     centered in the row at height `max(size.control.m, wordsHeight)` so it matches tall accessibility text sizes
     (`Accessibility1–5`) as well as standard height — a non-interactive, accessibility-hidden departing framed capsule
     (`color.background.muted`, plus `color.border.strong` at `stroke.thin` in high contrast, and focus ring
     `color.border.focus` at `stroke.focus` outside its edge) dissolves from opacity `1` to `0` on `motion.leave`
     (`motion.fade` under Reduce Motion) and unmounts when complete. Suppressed on `watchOS`.
   - Any trailing slot and Disclosure chevron cell fade from opacity `0` to `1` on `motion.fade`.
