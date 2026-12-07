# Button

A push button that runs an action: westron's style on the platform's own button, with a label and a leading icon.

## Markup

A native element with the class `westron-button`; westron's stylesheet draws it, and nothing of the page's own may
redraw or imitate it. The options are data attributes on it, an absent one meaning its default, but `data-variant`,
which has none: every instance writes it.

```html
<button type="button" class="westron-button" data-variant="primary"><span class="westron-button__icon"><span class="westron-icon" data-glyph="check" aria-hidden="true"></span></span><span class="westron-button__label">Save</span></button>
```

## Options

- `variant`, `data-variant`: `"primary"`, `"secondary"`, `"tertiary"`. Required: every instance names one. No default:
  every use names its variant. primary is filled with the accent, the one main action on a screen; secondary is filled
  with a quiet gray, the muted fill; tertiary has no background and an accent label.
- `size`, `data-size`: `"s"`, `"m"`, `"l"`. Absent: `"m"`. The height is size.control.s, m or l: 24, 32 and 40 with a
  pointer (macOS), 28, 36 and 50 on iOS and iPadOS, and 44, the only size, on watchOS. It is a minimum, so the button
  grows with its text. The hit area is at least size.target.minimum, the platform's recommended target (chapter 08),
  also where the drawn height is smaller, except where the contract's platforms block says otherwise (on macOS the drawn
  button; on iOS its frame and the system's touch tolerance around it, which a control nearby shares, and over a list's
  pressable rows only what it draws).
- `role`, `data-role`: `"default"`, `"destructive"`. Absent: `"default"`. destructive recolors any variant in the danger
  colors; it is not a variant of its own.
- `iconOnly`, `data-icon-only`: present, empty or `"true"`, is true; absent is false, the default. The same button
  showing only its icon: a circle whose diameter equals its height; padding and gap do not apply. The label is still
  there as the accessible label.
- `floating`, `data-floating`: present, empty or `"true"`, is true; absent is false, the default. The button stands over
  content, outside the layout and any bar, rather than among it: secondary on the system's glass from OS 26 and on a
  raised surface before it, primary on its own fill with a shadow. Not for a button in a system bar, toolbar or tab bar,
  whose glass is the bar's.

## Slots

- `label`: a child `<span class="westron-button__label">`, as in the markup above.
- `icon`: a child `<span class="westron-button__icon">`, as in the markup above.

## States

- `hover`: `:hover`, under a pointer that hovers. `data-westron-state="hover"` draws it in a still frame, a mockup's or
  a prototype's.
- `focus`: `:focus-visible`, from the keyboard; a click draws no ring. `data-westron-state="focus"` draws it in a still
  frame, a mockup's or a prototype's.
- `pressed`: `:active`, while a press is held. `data-westron-state="pressed"` draws it in a still frame, a mockup's or a
  prototype's.
- `disabled`: the native `disabled` attribute.
- `loading`: `aria-busy="true"`; `bundle.js` refuses its presses.

## Rules

- **Never**: `data-floating` with `data-variant` other than `"primary"` or `"secondary"`. tertiary has no fill, so it
  has no ground to float on.
- **Never**: `data-variant="secondary"` and `data-floating` with `data-role` other than `"default"`. The danger words
  read too faintly on the system's glass: they measured 2.96:1 in the light theme and 2.79 to 4.18:1 in the dark one
  over a busy ground (decisions/0015), before the underlay; not measured on it. A floating destructive primary, on its
  opaque fill, stays.

## Accessibility

- Role: `button`. Every instance needs an accessible name. Announced: `disabled` as disabled, `loading` as busy.
- The label is the accessible name, also when iconOnly hides it, and names the action ("More", not "Ellipsis"). An icon
  beside a visible label is decorative and hidden. In loading, assistive technology announces the label and busy; in
  disabled, the button is announced as unavailable.

## On the web

A native `<button class="westron-button">` with westron's CSS (decisions/0020): the options are data-variant, data-size
and data-role, absent meaning the default, and data-icon-only and data-floating, true when present and empty or "true";
without one of data-variant's three values only westron.base draws, its reset and its focus ring. The slots are
children, `<span class="westron-button__icon">` holding an Icon,
`<span class="westron-icon" data-glyph="…" aria-hidden="true">`, and `<span class="westron-button__label">`. A native
`<button>` still matches :hover while disabled, and :hover and :active while aria-busy, so the CSS excludes them in
those states and keeps the resting fill. Loading is aria-busy="true", and westron.js refuses its presses: a
capture-phase click listener on window cancels a click on a button[aria-busy="true"] and stops it, which holds for the
pointer, Space, Return and a form's implicit submission; without the script the button draws loading but takes presses.
Whether a screen reader announces aria-busy on a button is not verified; the accessible name stays the label. The
progress indicator is westron's own, an eight-spoke CSS spinner in progress.color, turning once a second in eight steps,
and still under prefers-reduced-motion. The focus ring is westron's, as no browser draws one westron can match: the
shared ring of westron.base, an outline of stroke.focus in color.border.focus, space.focus-offset off the capsule, on
:focus-visible, so a click draws none (decisions/0020, point 6.2, taken in #156). icon-only keeps the label in the
accessibility tree and hides it visually. The label's lines and the icon sit in a grid centered in the height, the icon
on the label's first baseline, so a wrapped label grows the button by its lines alone. The capsule is a border-radius of
half the height or more, so its ends stay round as the button grows. The high-contrast outline is an inset box-shadow of
stroke.thin, under prefers-contrast: more or a -hc data-theme, so it takes no room. The heights come from
size.control.*, which follow the pointer: a fine pointer's are macOS's and a coarse one's iOS's (decisions/0020, point
2.8); the hit area is the button, and under a coarse pointer the browser's own touch adjustment does the rest. The label
draws label.font's size at every pointer (15 px at m), so under a mouse, at macOS's heights, the button is wider and its
text larger than macOS's, which draws the system's text style (11 pt), and equals iOS's. Padding and gap stay as the
tokens give them when the root font size changes; the label and the icon scale with it. The glyph is an Icon, westron's
web set in a 24-unit box at a fixed stroke (Icon's platforms.web): the slot sets the glyph's box, not its drawing, on
the label's first baseline, so a glyph drawn high in its box floats above it (the check about 3.5 px at m), and its
weight does not follow icon.font; both are recorded differences, not open work (decisions/0020, note of 2026-12-06 on
Text and Icon). The press scale, 98 %, is dropped under prefers-reduced-motion, as on Apple. On release from pressed the
fill returns in motion.fade, not motion.press: a CSS transition takes the state it goes to, which cannot tell a release
from a hover. Under forced colors every button keeps a transparent border of stroke.thin, which the system draws, inside
the same box at every size: the inline padding gives up its width, and the slots overlap it by as much (an icon-only
button's slot at its sides too), so a button its content makes larger does not grow by it; the glyph and the spinner
take ButtonText, and GrayText when disabled. floating draws the bindings, the surface and the shadow, opaque on every
browser, with no backdrop-filter: the web has no system glass, and a translucent fill would need
prefers-reduced-transparency, which is not Baseline (decisions/0020, point 2.7), so a floating secondary is the look
Apple draws before OS 26.

## Behaviour

It is the platform's capsule at every variant and size, its ends round at any height, so it stays a capsule when the
text grows (design-language/04); icon-only is a circle. Every fill is flat and opaque, in westron's colors, with no
glass or material, but for one exception, a floating secondary from OS 26 (below). primary is filled with the accent,
secondary with color.background.muted and no outline, tertiary has no fill. Under the pointer and pressed, secondary's
fill moves towards its words, a step each, darker in the light themes and lighter in the dark ones; with the destructive
role it moves only as far as the danger words still read, which is much less (the owner's decision of 2026-11-20). In
the high-contrast themes a secondary button also draws an outline, color.border.strong (color.status.danger.border with
the destructive role) at stroke.thin, over its fill, in every state: the muted fill alone sets it off from the canvas by
about 1.1:1, and a control a person must find meets the non-text target there (design-language/02, 08). The bindings
below cannot say this, since a case has no contrast key, so this description is the contract for it, as Surface's is for
its line. The icon beside the label is the symbol's small scale in the label's text role, its baseline on the label's
first text baseline, not centered on it. Hover and pressed tint the container in motion.fade and motion.press, and a
press also scales it down to 98 %, which Reduce Motion drops (chapter 05). Disabled draws the whole button at
opacity.disabled, with no colors of its own. A disabled or loading button never enters hover or pressed: its fill stays
as at rest and it does not scale, on every platform; container.background's leading cases bind that. Loading puts a
progress indicator in the icon's place, and in icon-only in place of the icon, so the width does not change; when there
is no icon, the indicator goes before the label and the button widens by the indicator and the gap, so the label is
neither truncated nor hidden (the owner's decision of 2026-11-17, decisions/0001, P13). The label stays, presses are not
accepted, and the button does not dim. The button is not meant for a width smaller than its label's longest word: the
label wraps only between words, and the product provides the room, by stacking buttons, giving the button the full
width, a shorter label, or icon-only. In a narrower container the label breaks inside a word; that is unsupported, not a
behavior of this contract (decisions/0001). A floating button stands over content, outside any bar, such as a way back
and a "…" over a list or a round "+" in a screen's corner (decisions/0015). A floating secondary is the one exception to
the flat fills: from iOS 26, macOS 26 and watchOS 26 it stands on the system's glass, regular, in the button's capsule,
and over the glass, inside the capsule and under the label and the icon, westron lays an underlay:
color.background.surface at opacity.underlay, so the glass still shows through (the owner's decision of 2026-12-01).
Under Reduce Transparency the underlay is opaque, as every translucent surface westron draws itself
(design-language/08), decided by the coordinating agent under the owner's delegation of 2026-11-28, confirmed by the
owner on 2026-12-01, and measured on the iOS 27.1 simulator's screen (decisions/0015). It draws no outline, in the
high-contrast themes either (the owner's decision of 2026-12-01, decisions/0015), no shadow, hover or pressed tint and
no press scale of westron's, since the glass answers the pointer and the press itself, over the underlay, which stays as
at rest in every state. The glass is laid after the button's content, padding, frame and background, the underlay among
them, and the disabled opacity outside it, so a disabled button dims its glass and its underlay with it. The glass
answers a touch or the pointer (it is interactive) only while the button takes presses: not while disabled or loading.
Before those versions it stands on color.background.surface and casts shadow.overlay, tinted and scaled under the
pointer and pressed as the bindings say, and draws secondary's outline in the high-contrast themes. A floating primary,
destructive or not, keeps its opaque fill, its tints and its scale on every version and casts shadow.overlay. The glass
adapts its luminosity to what passes beneath it and follows Reduce Transparency, Increase Contrast and the person's
choice of the glass's look by itself, while the label's and the icon's colors, westron's, follow the theme, or the
glass's color scheme where the glass switches its content's. On OS 27 the regular glass over content of the tone
opposite to the theme turns a mid-gray, where text.primary alone read 1.6:1 in the dark theme; the underlay is what
keeps the label legible there (the owner's decision of 2026-12-01, decisions/0015). What westron holds for text.primary
on glass is what was measured, by pixels, over a band of the tone opposite to the theme and over a busy ground of
stripes, at rest: at least 4.5:1, and 7:1 in the high-contrast themes, against the glass's median under the label, on
macOS 27.2.1 and on iOS 26.3 and 27.1, rendered in-process at size m, and on screen over the band at sizes s, m and l
(over the stripes at fewer sizes, decisions/0015's table), in all four themes on iOS and in the light and dark ones on
macOS (decisions/0015, the note of 2026-12-01). Beyond those grounds, sizes and versions, over any content, it promises
no ratio: what lies beneath is the product's content, which tokens do not name. Over content whose tone it does not
control, a product can still use a floating primary, whose fill is opaque. The danger words read too faintly on glass
(measured 2.8 to 4.2:1 over a busy ground in the standard themes, before the underlay, decisions/0015), so a floating
secondary does not take the destructive role. Two combinations are forbidden, each by a constraint below: a floating
tertiary, which has no ground to float on, and a floating destructive secondary. A platform that is given one anyway
draws the button that does not float, the same variant and role in the layout's look, with no warning at run time
(spec/conventions.md, open question 3). A button in a system bar, toolbar or tab bar never floats: the bar draws its own
glass (design-language/09).

## On the platforms

What a platform agent writes for each attribute, generated from the contract; the westron skill's card for `button` has
the rest.

| Contract | HTML | SwiftUI |
|---|---|---|
| `variant`: `primary` | `data-variant="primary"` | `.buttonStyle(.primary)` |
| `variant`: `secondary` | `data-variant="secondary"` | `.buttonStyle(.secondary)` |
| `variant`: `tertiary` | `data-variant="tertiary"` | `.buttonStyle(.tertiary)` |
| `size`: `s` | `data-size="s"` | `.buttonStyle(…, size: .s)` |
| `size`: `l` | `data-size="l"` | `.buttonStyle(…, size: .l)` |
| `role`: `destructive` | `data-role="destructive"` | `Button(role: .destructive, …)`, the system's `SwiftUI.ButtonRole` |
| `iconOnly`: `true` | `data-icon-only` | `.buttonStyle(…, iconOnly: true)` |
| `floating`: `true` | `data-floating` | `.buttonStyle(…, floating: true)` |
| state `hover` | `:hover` | the system's, under a pointer: a Mac, an iPad with a pointer; touch never enters it |
| state `focus` | `:focus-visible` | the system's keyboard focus |
| state `pressed` | `:active` | the system's, while a press is held |
| state `disabled` | `disabled` | `.disabled(_:)`, the system's |
| state `loading` | `aria-busy="true"` | `.loading(_:)`, westron's modifier, on the component: the product passes its own state |

<!-- Generated from spec/components/button/button.spec.yaml, platforms/web/src/components/button.css and tools/Sources/WestronTools/Web/WebMatrixCells.swift by `tools/westron generate`. Do not edit: change the sources and generate again (platforms/web/design-system/README.md). -->
