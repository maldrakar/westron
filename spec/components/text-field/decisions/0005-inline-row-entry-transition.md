# 0005. Inline row-to-field entry transition (`animatesFromRow`)

Date: 2026-12-19. Status: approved under the owner's confirmation on pilot `todo-app#287` and standing delegation
(`CLAUDE.md`), `#331`.

## Context

In the pilot (`todo-app`'s Lists and List screens), renaming or editing a row inline replaces the `ListRow` with a
single-line `TextField(.framed, size: .m)` in place of its title. Without an entry transition, the framed capsule,
focus ring, and horizontal padding pop in abruptly and jump the text rightward on the first frame.

## Decision

1. **Default behavior stays unchanged.** By default (`animatesFromRow` off), `TextField` keeps its existing resting
   layout and appearance with zero change to existing fields or snapshot matrices.
2. **Opt-in context setting `animatesFromRow`.** `TextField` adds the boolean context setting `animatesFromRow`
   (`.textFieldAnimatesFromRow(_: Bool = true)` on Apple, `data-text-field-animates-from-row` on Web), cascading
   through the subtree so a product turns it on only for an inline field replacing a `ListRow`.
3. **Entry pose and motion on single-line `framed` fields.** When `animatesFromRow` is on, a single-line `framed` field
   mounting in place of an existing `ListRow`'s title animates from the row's resting title pose into its open-field
   pose:
   - Its capsule fill (and high-contrast outline) and focus ring bloom from opacity `0` to `1` on `motion.fade`.
   - When the field has no `leadingIcon`, its inline-start text padding glides from `0` to
     `container.paddingHorizontal` on `motion.toggle`.
4. **Reduce Motion and exclusions.** Under Reduce Motion (`accessibilityReduceMotion` on Apple,
   `prefers-reduced-motion: reduce` on Web), horizontal travel is dropped so the text starts at
   `container.paddingHorizontal` while the capsule and focus ring still fade on `motion.fade`. `inline` fields,
   multiline `framed` fields (`lines: multiple`), fields with a `leadingIcon` (which keep their icon room stationary
   and only fade their capsule and ring), and `watchOS` (which draws the plain system watch field) do not slide text
   horizontally.
