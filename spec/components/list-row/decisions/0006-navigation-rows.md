# 0006. Navigation rows (`navigation`)

Date: 2026-12-19. Status: approved under the owner's confirmation on pilot `todo-app#289` and standing delegation
(`CLAUDE.md`), `#333`.

## Context

In the pilot (`todo-app`'s `ListsScreen`), touch navigation trees list primary destinations (lists, folders, smart views)
that serve as the screen's main landmarks. At default `ListRow` typography (`typography.body.regular`) and compact touch
vertical padding (`container.paddingVertical`, `space.75`), navigation titles read slightly light beside leading icons
and counts, and replacing a resting row with an inline single-line framed `TextField` (`size: .m`, padded vertically by
`space.75`) caused a subtle vertical shift on touch devices.

Task rows, subtask rows, and choice-list picker rows, by contrast, benefit from keeping `typography.body.regular` and
compact `space.75` padding so dense lists stay scannable.

## Decision

1. **Default behavior stays unchanged.** By default (`navigation` off), `ListRow` keeps `typography.body.regular` at
   rest (`typography.body.strong` when `selected`) and `container.paddingVertical` (`space.75`) on every platform, with
   zero change to existing rows or snapshot matrices.
2. **Opt-in context setting `navigation`.** `ListRow` adds the boolean context setting `navigation`
   (`.listRowNavigation(_: Bool = true)` on Apple, `data-list-row-navigation` on Web), cascading through the subtree
   with `false` opting back out:
   - **Title weight at rest:** resolves to `typography.body.medium` (System Medium at the `body` text style), keeping
     `typography.body.strong` when `selected`, unless the product sets another role on its title.
   - **Touch vertical padding:** on iOS and under coarse pointers on the web (`@media (pointer: coarse)` or
     `data-pointer="coarse"`), adds `space.100` to `container.paddingVertical` (`space.75 + space.100`, giving ~48 pt
     single-line height at default text size, matching an inline `size: .m` framed `TextField` row padded vertically by
     `space.75` so inline rename has zero vertical shift). On macOS, watchOS, and fine pointers on the web, vertical
     padding stays `space.75`.
3. **Internal curtain padding hook.** On Apple, `ListRow` also reads a package-internal environment value
   (`listRowCurtainExtraVerticalPadding`, default `0`) so `Disclosure`'s bouncy spring curtain
   (`spec/components/disclosure/decisions/0002-bouncy-curtain-and-guide-continuity.md`) can distribute `progress > 1`
   overshoot evenly across contiguous child `ListRow`s without opening gaps in `ListRowGuides`. No public API is added
   for this hook.
