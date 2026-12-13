# 0004. Sideways-scrolling deep trees and pinned trailing content (`pinsTrailing`)

Date: 2026-12-13. Status: approved under the owner's standing delegation (CLAUDE.md), #313. Revises
`decisions/0001-list-row-contract.md` Q3 for deep trees in the pilot (`todo-app`'s Lists screen).

## Context

`decisions/0001` Q3 settled on end-truncation alone: a row never scrolled sideways, and a title at depth took whatever
width the indent and slots left. In live implementation of the pilot's iPhone Lists screen, deeply nested branches
quickly run out of horizontal room for titles while counts and Disclosure chevrons still need to stay visible and
tappable at the screen's trailing edge.

## Decision

1. **Default behavior stays unchanged.** By default (`pinsTrailing` off), `ListRow` keeps its existing layout and
   end-truncation with zero change to existing rows or snapshot matrices.
2. **Opt-in context setting `pinsTrailing`.** `ListRow` adds the boolean context setting `pinsTrailing`
   (`.listRowPinsTrailing(_: Bool = true)` on Apple, `data-list-row-pins-trailing` on Web), set on a tree placed
   inside a horizontal scroll container alongside `.disclosureAlignsLeaves()`.
3. **Natural width and full-tree highlights.** When `pinsTrailing` is on (and below the accessibility text sizes on
   Apple, where the trailing slot still stacks under the title so text wraps normally), titles take their natural width
   so deep branches widen the horizontal scroll container, while every row in the tree expands to the widest row's width
   so highlights, selection bars, drop rings, insertion marks and tap targets span the full tree width.
4. **Pinned trailing cluster with ground-independent fade.** Each row's trailing slot and Disclosure chevron (or empty
   leaf cell) stay pinned at the visible inline-end edge of the scroll viewport, clamped to the row's bounds and clear
   of the leading slot, in both left-to-right and right-to-left layouts. On Apple, scrolling words and guides fade to
   transparent over `container.paddingHorizontal` via an alpha mask rather than an opaque fill, so rows work on any
   ground (`canvas`, `sunken`, `hover`, `selected`, `pressed`, transparent rest). On Web, `position: sticky` pins the
   trailing slot and chevron at the inline end.
