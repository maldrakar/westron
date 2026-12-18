# 09. Platform adaptation

Date: 2026-11-15. Status: draft for the owner's approval (#8, #9).

This chapter says what stays with the system and what westron controls on each platform. It applies principles 1 and 2
(chapter 00) and decisions/0002 and
decisions/0003. The goal is the same decisions on every platform, not
the same pixels.

## The rule

**A system control with a westron style beats a custom control.** In order of preference:

1. The system control as it is. westron only gives it tokens, such as the accent the platform tints it with.
2. The system control with a westron style: a SwiftUI `ButtonStyle`, a GTK style class, a Material3 component inside
   `WestronTheme`, a native web element with westron CSS.
3. A westron component, named as in the contract with no prefix, only when the platform has no control for the job.

If a design asks for a look the system control cannot take, the design changes first. If it still needs a custom
control, the contract records why.

## Why

- Platform owners draw the same line. The HIG asks apps to use the accent "judiciously", to move brand color "into the
  content layer", to "express your brand with familiar components" and to "rely on established conventions for
  navigation and modality" ([HIG Branding](https://developer.apple.com/design/human-interface-guidelines/branding)).
  GNOME asks apps to keep custom styling "to a minimum" and to use the stock style classes and color variables, which
  "automatically adjust for the light, dark and high-contrast styles"
  ([GNOME HIG](https://developer.gnome.org/hig/guidelines/ui-styling.html)). Android recommends Material and shows how
  to extend its theme ([Android](https://developer.android.com/develop/ui/compose/designsystems/custom)).
- A system control carries behavior westron cannot afford to rebuild on four platforms: focus, keyboard, screen
  readers, input methods and the next OS release.

## Liquid Glass

- Liquid Glass is the system's layer for controls and navigation that "floats above the content layer". The HIG says:
  "Don't use Liquid Glass in the content layer", and asks to use it "sparingly" on custom controls
  ([HIG Materials](https://developer.apple.com/design/human-interface-guidelines/materials)).
- System bars, toolbars, tab bars, sidebars, sheets and menus get glass by themselves. westron does not restyle them.
- A westron control that floats over content, such as the pilot's round back and "…" buttons, may use glass through the
  system API (`glassEffect`, the `.glass` button styles), because it is a control. A row, a card, a tile or an empty
  state never does. That control is Button's option `floating` (decisions/0015): a floating secondary stands on the
  system's glass, regular and interactive, and the one thing of westron's on it is an underlay under its label,
  `color.background.surface` at `opacity.underlay`, which keeps the label legible where the glass over content of the
  opposite tone turns mid-gray (OS 27; the owner's decision of 2026-12-01, #185); a floating primary keeps its opaque
  fill.
  A group of controls on one piece of glass is a bar's own group, or the system's `GlassEffectContainer` that a
  product writes around floating buttons; westron has no glass surface.

  On Apple from OS 26 (#329), when a bar or floating control group combines controls that morph, appear, or swap
  across modes — such as an adaptive `.bottomBar` item with `.sharedBackgroundVisibility(.hidden)` unifying circular
  buttons, menus, and a stretched search capsule at a token control size like `.size.control.l` — lay the controls out
  in a standard stack (`HStack(spacing: .space.withinGroup)`) inside `GlassEffectContainer(spacing: .space50)`. Keeping
  `spacing` smaller than the resting gap lets controls remain distinct floating Liquid Glass shapes at rest rather than
  coalescing into one blob; never write custom `Animatable` or `Layout` frame interpolation for Liquid Glass controls.
  Drive mode switches with SwiftUI's `.bouncy(duration: Westron.Transition.toggle.duration)` (`0.25 s`, pairing
  Liquid Glass's elastic overshoot with westron's `toggle` duration token), falling back to `.fade` under
  `accessibilityReduceMotion`. Apply content `.transition(...)` modifiers before `.glassEffect(_:in: Capsule())`, using
  three native slot transitions:

  1. **Shape or width morph across modes** (for example, a stretched search capsule morphing into a circular icon
     button, or an icon circle into a labeled capsule): share `.glassEffectID(_:in:)` across both states with
     `.glassEffectTransition(.matchedGeometry)` (`.materialize` under Reduce Motion) and `AnyTransition(.blurReplace)`
     (`.opacity` under Reduce Motion) on the content.
  2. **Appearing or leaving control with no counterpart:** give it its own `.glassEffectID(_:in:)` with
     `.glassEffectTransition(.materialize)` and `AnyTransition(.blurReplace)` (`.opacity` under Reduce Motion).
  3. **In-place control swap at the same position and size** (where `.matchedGeometry` sees zero frame delta): keep
     one persistent `.glassEffect(_:in: Capsule())` and `.glassEffectID(_:in:)` wrapper and swap the inner control with
     `AnyTransition(.scale.combined(with: .blurReplace))` (`.opacity` under Reduce Motion), so an accented or regular
     glass platter never dips in fill density while the swapped control pops in place on the `.bouncy` spring.
- Brand color belongs "in the content layer, where it scrolls beneath Liquid Glass controls and gets picked up
  dynamically" (HIG Branding).
- Glass needs iOS 26, macOS 26 and watchOS 26. It sits behind `if #available` with a fallback for the minimum versions
  (decisions/0008): an opaque raised surface,
  `color.background.surface` casting `shadow.overlay`, never a material (open question 3, answered).

## What stays with the system and what westron controls

| Platform | Stays with the system | westron controls |
|---|---|---|
| Apple, all | Liquid Glass and its layer; navigation stacks, split views, bars, toolbars, sheets, popovers, alerts, menus, context menus, pickers, text input, scrolling, focus; the system font for body text; Dynamic Type; the look of SF Symbols | Tokens as colorsets with four themes; styles on system controls; content-layer components (rows, tiles, headers, empty states, dense data views); headings in Onest and code in Geist Mono; icon names mapped to SF Symbols, and westron's domain icons as custom symbols; motion tokens as SwiftUI springs and curves; the accent in westron's styles |
| iOS, iPadOS | Edge swipe back, swipe actions, haptics, the keyboard; size classes and window size, since iPhone apps become resizable from iOS 27 | Content layout per width class, never per device |
| macOS | Window chrome, title bar and toolbar, the sidebar's material, the menu bar, ⌘ shortcuts, the focus ring (except the text field's, which westron draws by the owner's decision of 2026-11-18: spec/components/text-field), inactive window dimming; the person's accent color, which replaces the app's on system controls unless they chose Multicolor | Hover states inside content rows; the density of data views |
| watchOS | Navigation, the Digital Crown, modal sheets and their materials ("Avoid removing or replacing material backgrounds for modal sheets") | A reduced subset of components, recorded in each contract (#34); glanceable layouts ([HIG watchOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-watchos)) |
| Web | Native `<button>`, `<input>`, `<select>`, `<dialog>`, popover; routing and history; `system-ui`; the person's color scheme, contrast, reduced motion, forced colors and zoom | Tokens as CSS custom properties; the look of native elements; own components only where no element exists; Onest and Geist Mono as subset WOFF2; springs sampled into `linear()`; the shape of the library is decided in #40 |
| GNOME | Adwaita widgets and their look; `AdwNavigationView`, `AdwSidebar`, dialogs and bottom sheets; the header bar; the dark style and high contrast, which an app "cannot disable"; Adwaita Sans | The accent through `--accent-bg-color`, `--accent-fg-color` and `--accent-color` ([libadwaita](https://gnome.pages.gitlab.gnome.org/libadwaita/doc/1-latest/styles-and-appearance.html)), if westron sets the accent (question 1): then the dark `--accent-color` is set explicitly to `#5992FF`, because libadwaita's own derivation drifts the blue towards cyan; variants as stock style classes (`.suggested-action`, `.destructive-action`); a small `style.css` for westron's own content widgets, built on libadwaita's variables; icon names mapped to Adwaita icons, and westron's domain icons; Onest and Geist Mono in the Flatpak, with one CSS rule for headings |
| Android | Material3 components and their behavior; system and predictive back; text fields, pickers, sheets; ripple; minimum touch targets; Roboto | `WestronTheme` around `MaterialTheme` through `CompositionLocal`; a static `ColorScheme` mapped from westron's tokens, and Material's type and shape schemes derived from them; Onest and Geist Mono in `res/font`; icon names mapped to Material Symbols; own components only where Material has none |

## What westron's look changes on each platform

Every platform takes the same look: direction B, the cobalt palette, Onest headings
(decisions/0011, decisions/0012,
decisions/0013). It applies to what westron draws and styles.
What the platform draws itself keeps the platform's look.

- **Fonts.** Body text and controls stay in the system font: SF Pro, Adwaita Sans, Roboto, `system-ui`. westron
  ships two fonts with each platform's library: Onest for headings and Geist Mono for code. The web, GNOME and
  Android get them with their phases. On Apple they live in `WestronUI/Fonts` and are registered the first time a
  text role needs one. A role follows Dynamic Type through its text style, and falls back to the system font if
  registration fails.
- **Icons.** Standard actions and states use the platform's own icons: SF Symbols, Adwaita icons, Material Symbols.
  Domain icons are westron's own set, drawn on one grid. A westron icon name maps to a glyph on each platform in
  `spec/icons/icons.yaml`.
- **The accent.** westron's styles fill the primary action with cobalt. On macOS, the person's accent replaces the
  app's on system controls unless they chose Multicolor. On GNOME, an app that sets the accent variables overrides
  the accent the person chose. Whether westron does that on GNOME, and whether cobalt becomes the app's tint on
  Apple, so that alerts, menus and sheets show it, are open (question 1 below, chapter 02).
- **Shadows.** westron's two-layer shadows go only on surfaces westron draws: a card, an overlay, a dragged item.
  westron never shadows what the system draws: glass, a sheet, a popover, a menu.
- **Corners.** `radius.overlay` and `radius.sheet` apply to overlays and sheets that westron draws; the system's keep
  their own. Corners are continuous on Apple, as the system's are, and circular on the web, GNOME and Android.
- **Motion.** A motion with a spring is a duration and a bounce, and every platform turns it into its own spring:
  SwiftUI's `spring(duration:bounce:)`, a stiffness and a damping ratio on libadwaita and Compose, and `linear()`
  sampled at build time on the web. So all four overshoot by the same amount.
- **Rows on touch platforms** keep the platform's recommended hit target: 44 pt on iOS and 48 dp on Android.

## How differences are recorded

A difference between platforms with no record is a bug (decisions/0005). There are
three places for a record:

- **The contract's `platforms` block.** For each platform: whether the component exists there, the strategy (a style on
  a system control, a style class, an own component), the base control, the supported variants and sizes, and each
  deviation with its reason. For example, the watch may support only one button size. The exact fields arrive with the
  contract schema (#18).
- **The `platform` modifier in the tokens.** A value that differs by platform, such as a control height on macOS and
  iOS, lives in `tokens/platform/<platform>.tokens.json` and is resolved at build time by that platform's generator. A
  value that is the same everywhere is not repeated there
  (decisions/0010).
- **The conventions table (#19).** How a contract concept maps to each platform's API: variants and sizes through a
  style, states through the environment, slots through `@ViewBuilder`.

Names never differ silently. The values of variants, sizes and states are generated from the contract. A component's
type name may differ only where the platform forces it, and the contract says so (decisions/0003).

## Open questions

1. **The person's accent or the brand's.** On GNOME an app may override the accent the person chose; on macOS the
   person's choice wins on system controls. Should westron override it on GNOME? Chapter 02 asks the same.
2. **Dynamic color on Android.** decisions/0012 maps westron's tokens to a static `ColorScheme`. Material can take
   its colors from the wallpaper instead. Should a westron product ever allow that? Decided at the latest in phase 8.
3. **The fallback before OS 26.** Answered by the owner on 2026-11-23 (decisions/0015), otherwise than this chapter
   proposed (the system material): a floating button stands on an opaque raised surface from tokens,
   `color.background.surface` casting `shadow.overlay`, whose contrast is declared and checked in every theme and which
   Reduce Transparency has nothing to change on.
4. **Headings on GNOME.** libadwaita's title style classes (`.title-1`…`.title-4`, `.heading`) set a weight and a
   size in Adwaita Sans. westron's one CSS rule sets Onest on headings. Does it keep these classes' weights and
   sizes, or give them westron's heading roles too?

<!-- Generated from design-language/09-platform-adaptation.md by `tools/westron generate`; the design language is distributed under CC BY 4.0, https://creativecommons.org/licenses/by/4.0/ (westron's design-language/LICENSE). Links to the rest of westron's repository are left as their text. Do not edit: change the source and generate again (platforms/web/design-system/README.md). -->
