# 0003. Asymmetric `motion.unfold` and `motion.fold`

Date: 2026-12-20. Status: approved under the owner's validation on physical iPhone (`todo-app#294`) and standing
delegation (`CLAUDE.md`), `#339`.

## Context

`decisions/0002-bouncy-curtain-and-guide-continuity.md` bound both unfolding and folding of `Disclosure` to bouncy
`motion.fold` (`350 ms`, `easing.standard`, spring `duration: 0.35, bounce: 0.3`). Validation on a physical iPhone in
the pilot (`todo-app#294`) showed an asymmetry between the two directions:

1. **Unfolding open:** benefits from the `350 ms` `bounce: 0.3` tactile spring curtain — the eye follows the revealed
   rows landing with a short visible rebound.
2. **Folding shut:** feels sluggish or bouncy on a spring (even `bounce: 0`'s ~420 ms exponential tail); a `200 ms`
   non-spring `easing.ease` curve settles crisply and gets out of the way, matching `design-language/05`'s directional
   asymmetry for `motion.enter` (`350 ms` spring) vs `motion.leave` (`200 ms` non-spring).

## Decision

1. **Split motion tokens (`decisions/0013`, revision of 2026-12-20):**
   - `motion.unfold`: `350 ms`, `easing.standard`, spring `duration: 0.35, bounce: 0.3` — a branch or section unfolding.
   - `motion.fold`: `200 ms`, `easing.ease` `[0.25, 0.1, 0.25, 1]`, no spring and no bounce — a branch or section
     folding shut.
2. **Directional contract bindings (`disclosure.spec.yaml`):**
   - Both `chevron.turnMotion` and `content.revealMotion` bind to `motion.unfold` when `state: expanded` and default to
     `motion.fold` when collapsed.
3. **Apple (`WestronUI`):**
   - `DisclosureMotion.toggle(expanding:)` returns `.unfold` when expanding, `.fold` when collapsing, and `nil` under
     `accessibilityReduceMotion`.
   - Interactive toggles (chevron button press, accessibility activation, and macOS Left/Right arrow commands) pass
     `toggle(expanding: targetExpanded)` to the binding mutation; `DisclosureCurtainContainer` drives the curtain in
     `.unfold` when expanding and `.fold` when collapsing (`.fade` under Reduce Motion), while continuing to honor an
     explicit programmatic `transaction.animation` (`decisions/0001`, P9).
   - Outgoing content remains mounted until the fold animation settles (`completionCriteria: .removed`, with a fallback
     cleanup timer bounded by `Westron.Transition.unfold.duration + Westron.Transition.reveal.duration` to cover
     `.unfold`, `.fold`, and mid-flight reversals safely).
4. **Web (`disclosure.css`):**
   - Collapsed rules (`.westron-disclosure__chevron::after` and `.westron-disclosure > .westron-disclosure__content[hidden]`)
     transition in `--westron-motion-fold-*` when folding shut; expanded rules
     (`.westron-disclosure__chevron[aria-expanded="true"]::after` and `.westron-disclosure > .westron-disclosure__content`)
     transition in `--westron-motion-unfold-*` when unfolding open.
   - Under `prefers-reduced-motion: reduce`, both collapsed and expanded chevron selectors disable rotation transitions
     (`transition: none`) and both content selectors fade in `--westron-motion-fade-*`.
