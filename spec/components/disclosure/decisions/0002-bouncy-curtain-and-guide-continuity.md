# 0002. Bouncy `motion.fold` and guide-safe clipped curtain

Date: 2026-12-19. Status: approved under the owner's confirmation on pilot `todo-app#289` and standing delegation
(`CLAUDE.md`), `#333`.

## Context

In the pilot (`todo-app`'s `ListsScreen`), folding and unfolding nested `DisclosureGroup` branches of `ListRow`s with
`motion.move` and a plain opacity transition surfaced three visual issues:

1. **Motion feel:** `motion.move` (`bounce: 0.15`) felt subdued for expanding and collapsing tree branches; the pilot
   validated a livelier tactile rebound (`motion.fold`: `350 ms`, `bounce: 0.3`).
2. **Guide continuity and hierarchy order:** fading a branch's content dimmed continuous ancestor `color.border.guide`
   lines across the unfolding band, and a naive full-height upward/downward slide let nested child rows peek out of
   hierarchical order or expose orphan child guide lines above their parent.
3. **Overshoot gaps:** when a spring overshoots past `1.0`, adding extra height below the rows or separating them
   opened visible breaks in vertical `ListRowGuides`.

## Decision

1. **Token binding moves to `motion.fold`.** Both `chevron.turnMotion` and `content.revealMotion` bind to `motion.fold`
   (`350 ms`, `easing.standard`, spring `duration: 0.35, bounce: 0.3`).
2. **Guide-safe clipped curtain on Apple.** Under normal motion (`!accessibilityReduceMotion`), `Disclosure` unfolds and
   folds its content inside a clipped curtain container (`DisclosureCurtainContainer` / `DisclosureCurtainView`):
   - **Resting parity:** when `isExpanded` starts `false`, nothing is mounted; when `isExpanded` starts `true`, the
     curtain starts settled (`progress = 1`, `isAnimating = false`) with zero animation overhead, leaving resting
     snapshots, accessibility trees, and hit testing unchanged. Clipping applies only while `isAnimating && !reduceMotion`
     (and resting expanded content is lifted above the header), so top/bottom `ListRow` `.insertionMark` lines and
     macOS `.focusEffect` rings stay unclipped at rest.
   - **Programmatic transactions (`decisions/0001`, P9):** an interactive chevron press runs `motion.fold` (`motion.fade`
     under Reduce Motion); a programmatic binding change honors the product's own transaction animation (or jumps
     immediately with no curtain animation when `transaction.animation == nil` or `disablesAnimations == true`).
   - **Outgoing mount until settled:** collapsing keeps outgoing content mounted until the spring settles
     (`completionCriteria: .removed`, with a fallback cleanup timer for non-display-link hosts), disables hit testing
     and hides collapsing content from assistive technology immediately, and unmounts it once settled. Mid-flight
     reversals retarget the running spring smoothly, preserving velocity.
   - **Hierarchical pull travel:** while `progress <= 1`, the curtain height scales as `fullHeight * max(0, progress)`
     and subviews shift vertically by `-(1 - clamped) * min(fullHeight, firstHeight / 2)`, so sub-branches always reveal
     strictly top-down and never expose orphan child guide lines above their parent.
   - **Solid opacity for guide continuity:** under normal motion, opacity stays `1` while `progress > 0` (`0` at
     `progress <= 0`) so continuous ancestor `border.guide` lines never dim across the curtain band.
   - **Gap-free overshoot across child `ListRow`s:** when `progress > 1`, `DisclosureCurtainLayout` holds natural row
     offsets (`fullHeight`, `naturalOffsetsY`) and passes extra vertical padding into child `ListRow`s through the
     package-internal `listRowCurtainExtraVerticalPadding` environment value
     (`((progress - 1) * min(max(rowCount, 3), 4) * rowUnit) / (rowCount * 2)`), so contiguous child rows absorb the
     spring rebound symmetrically while `ListRowGuides` remain continuous with zero gaps.
3. **Reduce Motion.** Under `accessibilityReduceMotion`, the chevron snaps to its target angle with no turn animation,
   curtain height jumps immediately (`isExpanded ? fullHeight : 0`) with zero vertical slide, zero clipping, and zero
   overshoot padding, and content fades in or out in place in `motion.fade`.
4. **Web scope (`decisions/0020`, point 1.2).** Per `decisions/0020` point 1.2 (`westron.js` holds no DOM animation
   state beyond `aria-expanded` and `hidden`), Web `Disclosure` does not add a JavaScript height/curtain runtime.
   Instead, `disclosure.css` turns the chevron in `--westron-motion-fold` and fades content opacity via CSS
   `@starting-style` and `transition: display … allow-discrete` in `--westron-motion-fold-duration`
   (`--westron-motion-fade` under `prefers-reduced-motion: reduce`, with the chevron snapping immediately) while
   changing height at once, as recorded in `disclosure.spec.yaml` `platforms.web.description` ("Differences from
   Apple").
