# Platform conventions

Date: 2026-11-16. Status: draft for the owner's approval (#19). The owner decided five of its open questions in the
Button work (#22): the size and `controlSize`, the name of a state modifier, an unsupported value, the variant's
default and the shape of a bool option. They are rules now, and the remaining questions are renumbered. Phase 3
added, under the owner's delegation of 2026-11-18 and pending the owner's confirmation with the phase's pull request:
the options whose values are tokens or icons, `extension-on-system-control` ("Extensions of a system view"),
`platforms.apple.form` and system options on own components ("Own components"), the accessibility role `none`, and
"Context a style reads" with `.category(_:)`. On 2026-11-19 (#86) `accessibility.hiddenLabel` and its initializer
("A label that is not drawn"), the form the owner's choice, the name pending the owner's confirmation. On
2026-11-22 (#116), approved by the coordinating agent under the owner's delegation: a view's drawn text label, a
constraint on a slot, and the role `heading` ("Own components", the table). On 2026-11-22 (#119), approved by the
coordinating agent under the owner's delegation: an own view with slots, forms and states, an integer option, and marks
(ListRow; "Own components"). On 2026-11-24 (#167), agreed by the owner after the pilot's check of the agent context: a
contract declares the context it reads (`reads`), and the parity lint expects `.category(_:)` from it ("Context a style
reads").

A component contract (`spec/components/<id>/<id>.spec.yaml`) is neutral: options, states, slots, constraints, token
bindings, accessibility and a `platforms` block. This document is the one rule for how each of those concepts becomes
platform API. The Swift API generator (#20), the API parity lint (#21), the `spec-reviewer` subagent and every
component follow it, so no component decides the mapping again.

It applies [decisions/0001](../decisions/0001-shared-contract-not-shared-ui.md),
[0003](../decisions/0003-styles-on-system-controls.md), [0005](../decisions/0005-workflow.md),
[0008](../decisions/0008-apple-toolchain-and-catalog.md) and [0010](../decisions/0010-token-structure-and-modes.md),
and chapters [06](../design-language/06-layout.md), [08](../design-language/08-accessibility.md) and
[09](../design-language/09-platform-adaptation.md) of the design language. Where they override the research report,
they win: the report's draft table proposed a one-letter prefix and wrapper types on every platform, which
decisions/0003 rejected.

## How to read the table

- **SwiftUI is authoritative.** It is the pilot platform (decisions/0002), and its column is what #20, #21 and
  every Apple component implement now.
- **GTK and Compose are provisional; the web is implemented.** The provisional columns record the expected mapping so
  that the contract does not quietly take on SwiftUI assumptions. They are confirmed in phase 7 (GTK) and phase 8
  (Compose); the web's and GTK's were checked first by the Button prototype (#26). Until then, a provisional cell is a
  direction, not a rule. The web's column says what the web library does: its shape is decided (#40, decisions/0020:
  styles on native elements, no custom elements), and all eleven components are implemented on the web, Button (#41),
  Text, Icon, Surface, Rule, IconTile, Checkbox, Chip, TextField, ListRow and Disclosure (#42). Two of its cells leave
  something open: "Constraints between options", where what code does with a forbidden combination is Q3, open on
  every platform, and "Modes", whose density is planned, not shipped, as it has no values yet.
- **Two cases on every platform** (decisions/0003, chapter 09): when the platform has a system control, westron
  gives it a style and extensions; when it has none, westron builds its own component, named as in the contract with
  no prefix. A cell covers both cases where they differ. A system view that takes no style, such as SwiftUI's
  `Text`, gets extensions only: the contract's strategy is then `extension-on-system-control` (the rows "Extension of
  a system view" and "Option whose values are tokens", and the section on it below).
- **"Q*n*"** points to an open question at the end. The cell then shows the options, not a decision.
- The examples use Button. Its real values are in its contract,
  [`spec/components/button/button.spec.yaml`](components/button/button.spec.yaml).

## The table

| Contract concept | SwiftUI (authoritative) | Web (implemented for the eleven components) | GTK: Rust + GTK4/libadwaita (provisional) | Compose (provisional) |
|---|---|---|---|---|
| **Component id and naming** | System control: no westron type. The contract binds to the system control (`Button`), and westron adds an overload of its style modifier. Own component: the shape its `platforms.apple.form` names, no prefix: a modifier on `View` named after the id in lowerCamelCase (`surface` → `.surface(.raised)`), or a `View` named after the id in UpperCamelCase (`rule` → `Rule()`, `empty-state` → `EmptyState`) (below, "Own components"). Generated types are `<Component><Option>`: `ButtonVariant`, `ButtonSize`. A name that would collide with a SwiftUI type is recorded in the `platforms` block (decisions/0003, point 3) | The class `westron-<id>` (decisions/0020, point 2.2). System control: the native element with it, `<button class="westron-button">`. Own component: no custom element; the class on a plain element of the product's that the `platforms` block names, `<span class="westron-icon">` | System control: the stock widget (`gtk::Button`) with westron's style classes and an extension trait. Own component: a GObject subclass, `Badge` in westron's crate; its GType name carries the library's namespace, as every GTK library's does, and the `platforms` block records it | System control: the Material3 composable inside `WestronTheme`. Own component: a `@Composable` function named after the id in UpperCamelCase. Where Material3 has a composable of the same name (`Badge`), the strategy differs from Apple's and the `platforms` block records it |
| **Forms** (`forms`, `bases`) | One overload per form, of its base's style modifier, each applying its own hand-written `<Component><Control>Style`: `.toggleStyle(.chip)`, `.buttonStyle(.chip)`, `.labelStyle(.chip)`; the product picks the form by the control it writes (below, "Forms") | One native element per form with westron's CSS, which the product picks by the markup it writes: Chip's `<label>` around `<input type="checkbox">`, `<button>`, `<span>`; an own component's forms are its markup, ListRow's pressable row the one whose action is a child `<button class="westron-list-row__action">` (or `<a href>`), its static row the one without | One stock widget per form with westron's style class, provisional (phase 7) | Decided in phase 8 |
| **Enum option: the variant** | A generated `public enum ButtonVariant: String, CaseIterable, Sendable`; cases are the contract's values in lowerCamelCase. It is the first, unlabeled argument of the style overload and has no default, so it is always written: `.buttonStyle(.primary, size: .m)`, `.buttonStyle(.secondary)`; the contract gives the variant no default. A value must not match a system style's static name (`plain`, `bordered`, …); the validator checks it (#18). Another enum option is a labeled argument named after it. Own component: the same generated enum; the first, unlabeled argument of its modifier (`.surface(.raised)`); a view with a variant is not derived yet (Q2) | A data attribute named after the option in kebab case, its value the contract's: `data-variant="primary"`, `data-role="destructive"`, `data-scale="large"` | A Rust `enum ButtonVariant { Primary, … }` that adds a CSS class: the stock class where one exists (`.suggested-action`, `.destructive-action`), westron's own otherwise. The value-to-class map is in the `platforms` block | A generated `enum class ButtonVariant { Primary, … }` passed as a parameter; the variant picks westron's colors and shape for the Material3 composable, through `ButtonDefaults`-style factories or the Compose Style API, decided in phase 8 |
| **Option whose values are tokens** (`type: tokens`, `group: typography`) | The accessor of the token group, which the token generator already writes (decisions/0010): `Westron.TextRole` for `typography`, its values the group's tokens, `.heading.large`. No `<Component><Option>` enum is generated, since the values are the tokens', and its names follow them. The parity lint expects the accessor as the argument's type, and the snapshot matrix enumerates the group's tokens in token order (below, "Extensions of a system view") | A data attribute named after the option, its value the token's path after the group: `data-role="heading.large"`; the component's CSS has a rule per value, reading the token's custom properties (Text) | A style class per value, named from the token path | The theme's value for the token, through `WestronTheme` |
| **Option whose values are icons** (`type: icons`) | `Westron.Icon`, the enum the icon generator already writes from `spec/icons/icons.yaml` (decisions/0011), whose cases are the registry's names (`AppleIcons.iconType`). No `<Component><Option>` enum is generated. On an own view it is the glyph the view draws, its first, unlabeled argument: `Icon(.tray)` (below, "Own components"). The snapshot matrix runs the registry's names down the rows of a contract without states. On a style, an option with `optional: true`, a glyph a use may leave out, is a labeled argument of the overload that defaults to none, `<name>: Westron.Icon? = nil`, among the labeled arguments in the contract's order of options, as every option is: `.textFieldStyle(.framed, leadingIcon: .magnifier)` (TextField, #115). It is no axis of the snapshot matrix, which draws it absent; hand-written supplements draw the glyphs. `optional` is allowed only there (`spec check`): an own view's glyph is named in every use. A style's icons option every use names, an extension's or an own modifier's is not derived yet: generation and the parity lint report it as not supported | A data attribute named after the option, its value the registry's name: `data-glyph="tray"`. The glyph is a mask of westron's web SVG over `currentColor`, generated into `icons.css`; an unknown name draws the default. The catalog's matrix runs the names down the rows, as Apple's (Icon). A style's optional icons option on a control that takes no children is a data attribute on a `<label>` around it, drawn as its `::before` or `::after`: `data-leading-icon="magnifier"` (TextField) | The symbolic icon's name, mapped from the registry in phase 7 | A drawable by name, mapped in phase 8 |
| **Size option** | A generated `public enum ButtonSize` with the contract's values `s`, `m`, `l`, never `small/regular/large`. A labeled `size:` argument of the style overload. When the call leaves it out, the size comes from `@Environment(\.controlSize)`: `mini` and `small` → `s`, `regular` → `m`, `large` and `extraLarge` → `l`; an explicit `size:` wins. What `size:` does to `controlSize` inside the label is Q5 | `data-size="s"`, absent the contract's default; the heights are the tokens', by `pointer` (`fine` macOS's, `coarse` iOS's) | A Rust `enum ButtonSize { S, M, L }` that adds westron's own size class: libadwaita has no size classes | `enum class ButtonSize { S, M, L }` as a parameter |
| **Bool option** | A labeled `Bool` argument of the style overload, named as in the contract, with the contract's default: `.buttonStyle(.primary, size: .m, iconOnly: true)`; so too on an own component's modifier or initializer, `.surface(.sunken, outlined: true)`. Not an environment modifier, which would make the option look like a state, and not a system modifier the style cannot read (`.labelStyle(.iconOnly)`, see "Slots"). A bool that is a state follows the state rows | A boolean data attribute, `data-icon-only`: `true` when present and empty or `"true"`, `"false"` written out; absent is the contract's default (decisions/0020, point 2.2) | A boolean GObject property, or a style class | A `Boolean` parameter with the contract's default |
| **States the system control has** (pressed, hover, focus, disabled, checked) | The system owns them, and the style reads them: pressed is `configuration.isPressed`, disabled is `@Environment(\.isEnabled)` set by `.disabled(_:)`, focus is `@Environment(\.isFocused)`, hover is `onHover`. A control whose value is on or off is in `checked` when it is on: `ToggleStyleConfiguration.isOn`; its configuration has no `isPressed`, so a toggle style follows a press itself, as it follows hover (`SystemStyles`). Touch iOS and watchOS never enter hover, and `onHover` does not exist on watchOS. The system draws the focus ring (chapter 08), except where a component's contract says westron draws it: today the text field's, on iOS and macOS (spec/components/text-field, the owner's decision of 2026-11-18). A text field style reads focus with a `@FocusState` it binds to the field: `@Environment(\.isFocused)` there describes the field's ancestors, not the field. Where states hold at once, the first matching case of a binding wins, as the contract orders them | CSS pseudo-classes: `:active`, `:hover`, `:focus-visible`, `:disabled`, `:checked` on a native `<input type="checkbox">` (Checkbox, Chip); `:hover` under `@media (hover: hover)`; a native element still matches `:hover` while disabled, and `:hover` and `:active` while `aria-busy`, so westron's CSS excludes what the contract excludes | CSS pseudo-classes `:active`, `:hover`, `:focus-visible`, `:disabled`; disabled is `set_sensitive(false)` | `interactionSource` (`collectIsPressedAsState`, `collectIsHoveredAsState`, `collectIsFocusedAsState`); disabled is the `enabled = false` parameter, Compose's positive name |
| **States the system control lacks** (loading) | A modifier sets an environment value, and the style reads it (decisions/0003): `.loading(isSaving)`. One shared modifier per state, named as the state, for every component that has it: `.loading(_:)`, not `.buttonLoading(_:)` | An attribute that is also the accessible state: `aria-busy="true"`, styled by westron's CSS; ListRow's selected is `aria-current`, its chosen `role="radio"` with `aria-checked="true"` on the action, and a state with no accessible counterpart a data attribute, `data-drop-target`; Disclosure's expanded is the button's `aria-expanded` | A westron style class plus the accessible state `gtk::AccessibleState::Busy` | A `Boolean` parameter (`loading = true`), as Compose passes per-component state; a cascading value would go through `CompositionLocal` |
| **Context a style reads** (a list's color; `reads`) | A value a contract takes from the context, not from an option or a state, declared in its `reads`: one shared modifier, named after the token type it takes, sets an environment value that every westron style which takes it reads, and it cascades like `.tint(_:)`: `.category(_: Westron.Category?)`, nil each contract's default (`unset`): the accent for Checkbox (#31) and Chip (#117), the neutral tile for IconTile (#118). The parity lint expects it from the contracts that read it (below, "Context a style reads") | `data-<name>="<value>"` on the component or any ancestor, the closest one winning: `data-category="teal"`, which westron.base turns into private custom properties every component that reads it takes, an unknown value or none being the contract's default (IconTile, Checkbox, Chip); a bool context is a boolean data attribute on the container it is set on, `data-disclosure-aligns-leaves` (Disclosure's `alignsLeaves`, which ListRow reads) | A style class on an ancestor (phase 7) | A `CompositionLocal` (phase 8) |
| **Slots** | System control: the control's own `@ViewBuilder` label. The contract's `label` and `icon` are the title and the icon of a `Label` inside it: `Button { save() } label: { Label("Save", icon: .check) }`. A decorative glyph beside a control whose label is no `Label`, as a text field's, is not a slot but an optional option whose values are icons, an argument of the style (row above; TextField's `leadingIcon`). Own component: a `@ViewBuilder` closure per slot, named after the slot, plus convenience initializers that take text and a `Westron.Icon`, as SwiftUI's `Label` does | The element's children, each in a class `westron-<id>__<slot>`: `westron-button__icon`, `westron-button__label`. A slot that is an accessible name is an attribute instead: Icon's `label` is `role="img"` with `aria-label`. A native control that cannot hold the slots, an `<input>`, goes inside a `<label>` that carries the class and holds them, the control the part `westron-<id>__input` (Checkbox, a selectable Chip, a TextField with a glyph) | Child widgets: `adw::ButtonContent` for an icon and a label; an own component exposes a child property per slot | `@Composable` lambda parameters: `content`, `icon: (@Composable () -> Unit)? = null` |
| **Extension of a system view** (`extension-on-system-control`) | The base takes no style (SwiftUI has no `textStyle`), so westron adds a modifier in `extension View`, named after what it sets, and the same on the base where the base's own modifiers return it: `.textRole(.heading.large)` on any view, and `Text.textRole(_:) -> Text`. No westron type and no style. The base is one of `SystemStyles.withoutStyle`; a base with a style modifier takes a style instead, and `spec check` reports the other strategy (below) | The native element the product chooses, with westron's class, which keeps the element's semantics: `<h2 class="westron-text" data-role="heading.medium">` (Text) | The stock widget with a style class (`GtkLabel`): in GTK terms a style on the system control, so the strategy there is `style-on-system-control` | A `TextStyle` from `WestronTheme` passed to the Material3 composable (`Text(style = …)`) |
| **Constraints between options** | The contract states them (`when` / `require` / `severity`) and the validator checks the contract (#18). The catalog and the snapshot matrix (#24) leave out combinations a constraint forbids. What code does with a forbidden combination is Q3. A constraint on a slot (`when: { slots: [label] }`, severity `error`, one value for each option it requires), allowed only on an own view whose one slot is a drawn label, is kept by the API: the initializers that take the slot leave those options out (Rule: `Rule("Work")` takes no axis and no purpose, below, "Own components"); the matrix draws no slot, so it leaves nothing out for it | As SwiftUI: checked in the contract; runtime behavior with Q3 | As SwiftUI | As SwiftUI |
| **Token bindings** | Written by hand in the style's or the component's body (decisions/0001), through WestronUI's accessors: `.background(.background.accent, in: …)`, `.radius.control`, `.textRole(.body.strong)`, `.animation(.press, value: …)`. A part's `shape: capsule` is SwiftUI's `Capsule()`, never a large radius (design-language/04). No raw values: the raw-values lint and the `spec-reviewer` subagent check them (decisions/0005) | CSS custom properties generated from the token paths (#39), read with `var(…)` in westron's CSS; `shape: capsule` is a `border-radius` of half the height or more | libadwaita's variables (`--accent-bg-color`, …) and westron's `style.css` variables, both generated; Rust constants for values outside CSS | `WestronTheme` values through `CompositionLocal`, and a Material `ColorScheme` mapped from the tokens (chapter 09) |
| **Accessibility: role** | System control: it keeps its own role and traits (chapter 08). Own component: `.accessibilityElement(children:)` and `.accessibilityAddTraits` (`.isButton`, `.isHeader`, `.isSelected`, `.isToggle`). Role `none`: nothing on a container, whose children stay as they are (Surface). Role `heading`: `.accessibilityAddTraits(.isHeader)` on the drawn label; the line, with a label or without, is hidden through westron's `DecorativeGlyph`, on iOS and watchOS `.accessibilityHidden(true)` then `.accessibilityRepresentation { EmptyView() }`, on macOS `.accessibilityHidden(true)` alone, so that an instance with no label, which has nothing to announce, is hidden whole (Rule, #205). Role `disclosure`: what the system's own `DisclosureGroup` is on each OS, a disclosure triangle valued 1 or 0 on macOS and a button with no value on iOS, named by the label, as the representation of the style's own control (Disclosure) | The native element's implicit role (Button, Text). Role `image`: `role="img"` with `aria-label` when labeled, `aria-hidden="true"` when decorative (Icon). Role `none`: no role of westron's; the class goes on the product's element, which keeps its own (Surface), and `aria-hidden="true"` on a component with no content. Role `heading`: the product's own heading element, `<h2>` to `<h6>`, its level the product's (Rule's label). Role `disclosure`: a native `<button>` with `aria-expanded` and `aria-controls`, named by its label through `aria-labelledby` (Disclosure). An own component of role `button`: a native `<button>` inside it, ListRow's action, the row's element adding no role | The stock widget's role; an own widget sets `gtk::AccessibleRole` on its class (`heading` for the role `heading`); how role `none` maps is decided in phase 7, and role `disclosure` (`GtkExpander` or `GtkTreeExpander`) with it | The Material composable's semantics; an own component sets `Modifier.semantics { role = … }`, and `semantics { heading() }` for the role `heading`; role `none` adds no semantics of its own, and how a component with no content is hidden is decided in phase 8, and so is role `disclosure` |
| **Accessibility: intents** | `.accessibilityLabel`, `.accessibilityValue`, `.accessibilityAction(named:)`, `.accessibilityAdjustableAction`, `.accessibilityAction(.escape)` for dismiss | ARIA states and properties, and events | `update_property` and `update_state` (`gtk::AccessibleProperty`, `gtk::AccessibleState`); `GtkAccessible` documents no custom accessible actions, so how a named action reaches Orca is decided in phase 7 | `semantics { stateDescription, customActions, onClick(label = …) }` |
| **Accessibility: a label that is not drawn** (`hiddenLabel`) | An initializer of the base control that takes no label view and requires the name: `Toggle(isOn: $done, accessibilityLabel: title)`, with a `StringProtocol` twin; its label is an `EmptyView` carrying the name, so nothing is drawn or laid out on any OS. Not `.labelsHidden()` alone, which a custom style sees only from iOS 18, macOS 15 and watchOS 11 (below, "A label that is not drawn") | `aria-label` on the native element, with no `<label>` (Checkbox's bare `<input type="checkbox">`) | The accessible property `gtk::AccessibleProperty::Label` on the stock widget, with no child label (phase 7) | `Modifier.semantics { contentDescription = … }` on the composable, with no label content (phase 8) |
| **Accessibility: keyboard intents** | System control: the system handles activation and focus. Own component: `.focusable()`, `.onKeyPress` (iOS 17, macOS 14; not on watchOS), `.keyboardShortcut` (not on watchOS); on macOS also `.onMoveCommand` and `.onExitCommand`. On watchOS the Digital Crown: `.digitalCrownRotation` | Native behavior: the native element keeps its Tab stop and its keys, with no script (decisions/0020, point 1.1); `westron.js` adds no key and keeps no focus, so arrow keys, a tree's or a radio group's of rows, are the product's | Native behavior; an own widget adds a `gtk::ShortcutController` or `gtk::EventControllerKey`, and mnemonics | `Modifier.focusable()` and `Modifier.onKeyEvent` |
| **The `platforms` block and recorded differences** | The Apple entry names the strategy (a style on a system control, or an own component), the base control, and what each of iOS, macOS and watchOS supports, with a reason for each deviation; the fields come with #18. Code that one OS needs goes behind `#if os(…)`. The parity lint (#21) compares the public API with the contract and this block. A value an OS does not support keeps its enum case on every OS, and the style falls back to the value the block's `fallback` names: a watch draws `.buttonStyle(.primary, size: .l)` at `m` | The web entry: the strategy, the native element (`base`, `bases` per form; none for an own component), and a description of the markup, its classes and attributes, and what differs from Apple | The GTK entry: base widget, variant-to-class map, own size classes | The Android entry: the Material3 composable used, deviations |
| **Defaults** | An option's contract default is the argument's default value. An option with no default in the contract is a required argument: the variant has none, so it is always written. The size is the exception: left out, it comes from `controlSize`, and its contract default is the size `regular` maps to, `m` | An absent attribute means the contract's default; an option without one is a required attribute, and without it the element draws only `westron.base` (Button's `data-variant`) or nothing of the option (Text's `data-role`, Icon's and IconTile's `data-glyph`, Surface's `data-variant`) | The property's default | The parameter's default value, in a `<Component>Defaults` object where Compose expects one |
| **Modes: theme, contrast, density** | Not options: a contract has no density option (chapter 00, principle 4). Theme and contrast switch in the colorsets by themselves (decisions/0010). Density is an environment value set by a `density` modifier; its API arrives with #33 | Not options. Light and dark by `light-dark()` under `color-scheme`, high contrast by `prefers-contrast: more`, and any of the four themes by `data-theme` on any element; control sizes by `pointer`. Density is planned as `[data-density="compact"]` on any element, not shipped | libadwaita's `StyleManager` for the dark style and high contrast; density as a style class on an ancestor | `WestronTheme` and `CompositionLocal` |

## SwiftUI rules and their reasons

### A style on the system control, not a wrapper

```swift
Button("Save") { save() }
    .buttonStyle(.primary, size: .m)
```

A system control keeps focus, keyboard support, VoiceOver traits, Liquid Glass adaptation and the next OS release
(chapter 09). A wrapper type would rebuild them, and its name would collide with `SwiftUI.Button` in every file that
imports SwiftUI. So westron has no wrapper types and no prefix (decisions/0003). The product writes the system
control, and westron adds one modifier.

What the system presents takes no westron component and no style: a menu and a context menu, an alert or a
confirmation dialog, a sheet, swipe actions, the empty state's `ContentUnavailableView`. The product writes them, and
westron styles what is inside them with its existing styles (decisions/0014, chapter 09).

So too search: `.searchable(text:)` is the system's search field, placed and drawn by the system in a navigation bar,
a toolbar or a sidebar, and a product that searches there writes it unstyled. A search field the product places
itself, in its own bar or in content, is westron's TextField with glyphs, `.textFieldStyle(.framed, leadingIcon:
.magnifier)`, to which the product adds the search field's trait, `.accessibilityAddTraits(.isSearchField)`, and its
name (spec/components/text-field, decisions/0003).

### Generated enums, a generated signature, a hand-written style

`tools/westron generate` (the `components-apple` generator, #20) generates, from every contract that is approved or
later and whose Apple strategy is `style-on-system-control`, the enums and the signature of the overload; the body of
the style is written by hand (decisions/0001). The enums go into
`WestronContract/Generated/<Component>+Contract.swift`, the contracts' vocabulary, a module that imports nothing, not
even Foundation, so that a product's shared code, which cannot import SwiftUI, names them; `WestronUI` re-exports it,
so a view's `import WestronUI` sees them, and the rest goes into `WestronUI/Generated/<Component>+Contract.swift`
(decisions/0017). For Button, without its doc comments:

```swift
// WestronContract/Generated/Button+Contract.swift
public enum ButtonVariant: String, CaseIterable, Sendable {
    case primary
    case secondary
    case tertiary
}

public enum ButtonSize: String, CaseIterable, Sendable {
    case s
    case m
    case l
}

// WestronUI/Generated/Button+Contract.swift
extension View {
    public func buttonStyle(
        _ variant: ButtonVariant, size: ButtonSize? = nil, iconOnly: Bool = false, floating: Bool = false
    ) -> some View {
        buttonStyle(ButtonVariantStyle(variant: variant, size: size, iconOnly: iconOnly, floating: floating))
    }
}

extension ButtonSize {
    init(_ controlSize: ControlSize)  // mini, small → s; regular → the default, m; large, extraLarge → l
    var offered: ButtonSize  // the size this OS draws: on watchOS every size draws m
}

extension ButtonVariant {
    var offered: ButtonVariant  // every OS offers every variant: the value itself
}

enum ButtonState: String, CaseIterable, Sendable {
    case hover, focus, pressed, disabled, loading  // one per line in the file
    var isEntered: Bool  // whether this OS ever enters it: watchOS never enters hover
}
```

- **What the generator writes, and what it leaves.** The public API is the enums and the overload. The overload is
  `<control>Style`, after the base control (`SwiftUI.Button` → `buttonStyle`), and applies the hand-written
  `<Component>VariantStyle`, initialized with every generated option, labeled, in the contract's order. The rest is
  internal tables the hand-written style reads instead of copying the contract: the `controlSize` mapping, `offered`
  for every enum option (its restrictions and fallbacks on each Apple OS, as `#if os(…)`), and `<Component>State`
  with `isEntered`. The hand-written style switches over these enums exhaustively, so a value renamed, added or
  removed in the contract fails the build there until the style follows it (#20). A draft contract generates nothing,
  so a contract in review never breaks the build; an own component gets its enums alone ("Own components"). The enums
  are WestronContract's and their extensions WestronUI's: what needs SwiftUI (`init(_: ControlSize)`, `offered`, the
  states) stays out of the vocabulary. The generator first runs `spec check` on every contract and generates nothing
  while one fails it (#62).
- **An option that is the system's own API gets no type.** The Apple entry names it in `systemOptions`, with the
  system type that carries it: Button's `role` is `systemOptions: { role: SwiftUI.ButtonRole }`, so no `ButtonRole`
  is generated, which would shadow SwiftUI's, the overload takes no `role:`, and the style reads
  `configuration.role`. TextField's `lines` is `systemOptions: { lines: SwiftUI.Axis }`, the system field's
  `axis:`; a `TextFieldStyle` has no public accessor for it, so the style reads the configuration's stored axis by
  reflection (spec/components/text-field, decisions/0002). A generated `<Component><Option>` or `<Component>State` that is the name of a public SwiftUI
  type, of any control, fails generation and points at `systemOptions`: the generator checks it against
  `tools/Sources/WestronTools/Contracts/SwiftUITypes.swift`, the public top-level types of the SwiftUI and SwiftUICore
  interfaces of the Xcode in `.xcode-version`, which a test on macOS keeps current (`tools/README.md`). Types of the
  other modules SwiftUI re-exports (CoreGraphics, CoreTransferable, DeveloperToolsSupport) are not in it.
- **The names come from the contract.** The enum is `<Component><Option>` in UpperCamelCase. A case is the
  contract's value in lowerCamelCase. Renaming a value in the contract breaks the build (#20). Two contracts that
  give one type name, counting `<Component>State` and the hand-written `<Component>VariantStyle`, fail generation.
  `spec check` rejects the words Swift cannot use as a case, `init`, `self` and `none`, and as an argument label,
  `inout`, `var` and `let`; other keywords are declared in backticks.
- **One base control, several components.** Each adds an overload of the same modifier, told apart by the variant.
  Generation fails when two variants share a value, since `.buttonStyle(.primary)` would be ambiguous, and when two
  of the overloads can be called without a variant (a variant with a default, or none): `.buttonStyle()` is then
  ambiguous, or, when one has no variant, Swift silently takes that one, `.buttonStyle(size: .m)` included. A
  required variant next to one with a default is fine. `SystemStyles.swift` names each base's modifier, and a base it
  lacks fails `spec check`: `SwiftUI.Slider` and `SwiftUI.Stepper` have no style modifier, and `SwiftUI.SecureField`
  takes `textFieldStyle`, not one named after it.
- **`String` raw values** are the contract's values as written, so the catalog, the snapshot matrix (#24) and the
  parity lint (#21) can match a case to the contract.
- **An optional glyph is an argument that defaults to none.** An option whose values are icons, with `optional:
  true`, is `<name>: Westron.Icon? = nil`, among the labeled arguments in the contract's order of options (the
  variant first, then the others as the contract lists them), passed to `<Component>VariantStyle` with them; the
  overload's doc says it defaults to none. TextField's:
  `textFieldStyle(_ variant:, size:, leadingIcon: Westron.Icon? = nil, trailingIcon: Westron.Icon? = nil)`. The parity
  lint expects exactly that parameter, and reports a style's option the conventions give no argument (tokens, or icons
  every use names) as one it cannot derive, as generation does. It is no axis of the snapshot matrix: the generated
  matrix draws every combination without the glyph, as most uses are, and the component's hand-written supplements,
  marked "not a contract option", draw the glyphs on the generated axes (TextField's `glyph-leading`,
  `glyph-trailing`, `glyphs-both`), so that a decoration does not multiply the references.
- **The variant is unlabeled, every other option is labeled.** `.buttonStyle(.primary, size: .m)` reads as SwiftUI's
  own `.buttonStyle(.bordered)` does, and the other options say what they are. A bool option is a labeled `Bool`
  with the contract's default: `iconOnly: true`. The variant is the enum option named `variant`, the size the one
  named `size`; an option without a default is a required argument, and one with a default takes it, except the size.
- **The variant is always written.** There is no `.buttonStyle(size: .s)`: a call names its variant, so the code
  says which action is the primary one, and a reader never has to know a default. The contract gives a variant no
  default, and the schema allows an enum option without one.
- **No value may share a name with a system style of the same control.** With westron's overload in scope,
  `.buttonStyle(.plain)` would still compile, and silently resolve to westron's non-generic overload, which shadows
  the system style: the system's `.plain` would be reachable only as `PlainButtonStyle()`, and existing product code
  would change meaning without a diagnostic (decisions/0003, note of 2026-11-18). The validator rejects such a value
  (#18).

### Forms: one look on several system controls

A contract with `forms` (spec/components/README.md, "Forms") is one look that a product reaches through several
system controls, each a form, picked by the control the product writes, not by an argument: Chip (#117) is
`Toggle(isOn: $on) { … }.toggleStyle(.chip)` when it is on or off, `Button { … } label: { … }.buttonStyle(.chip)`
when it opens something, and `Label("Work", icon: .hash).labelStyle(.chip)` when it is only shown. decisions/0003
gives each control its own style, so the look is recorded once and styled on each base, and nothing makes a product
choose a form by a parameter the system control already says.

- **One overload per base.** The generator writes, for each form, the overload of its base's style modifier, with the
  contract's options as `base` would have them (`toggleStyle(_ variant: ChipVariant)`, `buttonStyle(_:)`,
  `labelStyle(_:)`), each applying a hand-written style named `<Component><Control>Style`: `ChipToggleStyle`,
  `ChipButtonStyle`, `ChipLabelStyle`, in place of the one `<Component>VariantStyle`. Two forms on bases of one
  modifier would give two overloads of one signature, so generation fails for them. Beside other components the
  overloads follow "One base control, several components", modifier by modifier: Chip's `chip` shares no value with
  Button's or Checkbox's variant.
- **The states.** `<Component>State` holds every declared state, and a `package` enum `<Component>Form` lists the
  forms with the states each enters (`ChipForm.pressable.states`), for the styles and the catalog; it is not public
  API. A state a form's base does not carry gets the shared modifier, as for one base; a state every base that enters
  it carries gets none (Chip's states are all its bases' own, so it has no modifier).
- **The look is shared code.** The three styles draw one view from one table of tokens; a form that enters no state,
  such as Chip's static form, draws the look at rest. A label style reaches every `Label` below its modifier, as the
  system's label styles do.
- **The parity lint** expects each form's overload at its base's modifier, and reports one missing as "the style
  overload for its form".
- **The snapshot matrix** puts the form first among its axes, each form on a sheet of its own (`form-selectable`), its
  rows rest and the states that form enters; the generated `<Component>MatrixValues` gives the cell the form as
  `<Component>Form`. No option may be named `form`.
- **Other platforms.** The web names its bases per form too, as built (Chip's `<label>` around `<input
  type="checkbox">`, `<button>`, `<span>`), and GTK (`GtkToggleButton`, `GtkButton`, `GtkLabel`), provisional until
  phase 7.

### Sizes and `controlSize`

The contract's sizes are `s`, `m`, `l` on every platform. SwiftUI's own sizes are `mini`, `small`, `regular`,
`large` and `extraLarge`, set by `controlSize(_:)` and cascaded through the environment. westron chooses parity
over idiom for the names (decisions/0003) and keeps the cascade: an explicit `size:` wins, and a call without one
takes its size from `@Environment(\.controlSize)` (`.claude/rules/apple.md`):

| `controlSize` | `mini` | `small` | `regular` | `large` | `extraLarge` |
|---|---|---|---|---|---|
| westron's size | `s` | `s` | `m` | `l` | `l` |

- **Nothing set reads as `regular`.** SwiftUI cannot tell "not set" from "set to `regular`", so a contract's default
  size is the one `regular` maps to: `m`. The generator maps `regular` to the default, so a size option needs one,
  and maps any other `ControlSize` whose westron size the contract does not declare to the default too.
- **A size a platform drops falls back.** On a watch, where Button offers only `m`, the size from `controlSize` falls
  back as an explicit one does (below).

All five `ControlSize` cases exist on the minimum OS versions, but `ControlSize` is `Comparable` only from OS 26, so
the mapping is a `switch`, not a comparison.

### A value a platform does not support

The generated enum is one for every Apple OS, so it keeps every case the contract declares. Where an OS drops a
value, the `platforms` block names its fallback, and the style draws that value instead: on watchOS, which offers
only `m`, `.buttonStyle(.primary, size: .l)` compiles and draws `m`. The call never fails to compile on one OS only,
and the validator requires a fallback for every value Apple drops (#18). Fallbacks chain: Apple's applies first, then
the OS's to what the OS drops of what Apple keeps, and the validator checks that every value reaches one each OS
offers (#62).

### States: what the system has, the style reads; what it lacks, a modifier sets

```swift
// Hand-written. Illustrative tokens: the Button contract (#22) binds the real ones.
struct ButtonVariantStyle: ButtonStyle {
    let variant: ButtonVariant
    let size: ButtonSize?  // nil: from controlSize
    let iconOnly: Bool

    func makeBody(configuration: Configuration) -> some View {
        ButtonBody(configuration: configuration, variant: variant, explicitSize: size, iconOnly: iconOnly)
    }
}

private struct ButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let variant: ButtonVariant
    let explicitSize: ButtonSize?
    let iconOnly: Bool  // the style hides the title and draws a circle; VoiceOver still reads the title

    @Environment(\.controlSize) private var controlSize  // the size when the call names none
    @Environment(\.isEnabled) private var isEnabled  // disabled: set by .disabled(_:)
    @Environment(\.isFocused) private var isFocused  // focus: the system draws the ring
    @Environment(\.isLoading) private var isLoading  // loading: set by westron's modifier
    @State private var isHovered = false  // hover: never entered on touch iOS and watchOS

    /// An explicit size wins; otherwise mini and small → s, regular → m, large and extraLarge → l.
    private var size: ButtonSize { explicitSize ?? ButtonSize(controlSize) }

    /// A disabled or loading button never enters hover or pressed: its fill stays as at rest.
    private var isTinted: Bool { isEnabled && !isLoading && (isHovered || configuration.isPressed) }

    var body: some View {
        // With iconOnly, westron's label style hides the title, which stays the accessible label, and the frame is
        // a circle of the height.
        configuration.label
            .textRole(.body.strong)
            .foregroundStyle(.text.onAccent)
            .padding(.horizontal, .space200)
            .background(
                isTinted ? .background.accentHover : .background.accent,
                in: Capsule()
            )
            .overlay { if isLoading { ProgressView() } }
            .animation(.press, value: configuration.isPressed)
            #if !os(watchOS)
                .onHover { isHovered = $0 }
            #endif
    }
}
```

- **States the system control has stay the system's.** `isPressed`, `isEnabled` and `isFocused` are the system's
  own; westron's style only draws them. A product disables a westron button the way it disables any button:
  `.disabled(true)`.
- **Hover is a state, not a variant.** Touch iOS and watchOS simply never enter it, so one state model holds on
  every platform (research report). `onHover` does not exist on watchOS, so it sits behind `#if !os(watchOS)`.
- **States can hold at once, and the contract resolves them.** A component can be loading and hovered, or disabled
  and focused. A case's `state` matches when the component is in any of the states it names, and the first matching
  case wins, so a contract puts the states that exclude others first: a disabled or loading Button never draws hover
  or pressed.
- **A state the system control lacks goes through the environment** (decisions/0003). A modifier sets the value,
  the style reads it, and it cascades like `.disabled(_:)`:

  ```swift
  extension EnvironmentValues {
      @Entry var isLoading = false
  }

  extension View {
      public func loading(_ isLoading: Bool) -> some View {
          environment(\.isLoading, isLoading)
      }
  }

  Button("Save") { save() }
      .buttonStyle(.primary, size: .m)
      .loading(isSaving)
  ```

  The contract says what the state does, for example that a loading button does not act and is announced as busy.
- **One modifier per state, shared by every component.** `.loading(_:)` is named as the contract's state, as
  `.disabled(_:)` is, and it cascades over every component in the subtree that has the state. There is no
  `.buttonLoading(_:)`: the state's name is the same in the contract and in code.

### Context a style reads

```swift
ForEach(list.tasks) { task in
    Toggle(task.title, isOn: task.isDoneBinding)
        .toggleStyle(.check)
        .textRole(.body.regular)
}
.category(Westron.Category(rawValue: list.color))
```

Some of what a component draws comes from where it stands, not from the call: a checked Checkbox fills its disc with
its list's color, and a row does not pass that color to each control in it. The contract declares each value it reads
in its top-level `reads` block, by the value's name, with what it draws in the value (`description`) and what it
draws where nothing around it sets one (`unset`), the default its bindings give: the accent for Checkbox and Chip, the
neutral tile for IconTile. The platform carries the value down the tree.

```yaml
reads:
  category:
    description: In a list's color, the tile is filled with color.category.<name>.fill and its glyph … on-fill.
    unset: the tile is neutral, color.background.muted with its glyph in color.text.secondary, and never the accent.
```

- **Westron's shared context, and who sets it.** A name in `reads` is a value of westron's shared context, which no
  contract owns, and its setter is the one shared modifier named after it: so far only `category`, a list's color
  (the schema lists the names; `AppleComponents.contextValues` their Apple parameter). A setting another component's
  contract declares in its `context` (below, "Context a component sets") is not named in `reads`; that contract's
  description names the components that read it, as Disclosure's `alignsLeaves` names ListRow.
- **One modifier per kind of value, shared.** `.category(_:)` takes a `Westron.Category?`, nil being the contract's
  default, and sets an environment value that every westron style which takes a list's color reads; the closest one
  wins, as with `.tint(_:)`. A product sets it on the component itself or once on any view around it, a row, a list or
  a screen. It is named after the token type it takes, as `.textRole(_:)` is, never after a component: there is no
  `.checkboxColor(_:)`. It is hand-written beside the environment value (`Category.swift`).
- **The parity lint** expects the shared modifier of each value that a contract with Apple API reads, once for all its
  readers, as it expects one shared state modifier for every component that has the state: `public func
  category(_: Westron.Category?) -> some View` on `View`. Without a reader, the modifier is a public modifier no
  contract gives, and the lint reports it (Checkbox's decisions/0001, P15 and its revision of 2026-11-24).
- **The agent context** shows the modifier in the card of each reader, in its call, with what the component draws
  without it.
- **On the web** the value is a data attribute named after it, `data-category="teal"`, on the component or on any
  element around it; the closest one wins, as the environment's does. `westron.base` maps each value to private custom
  properties (`--_westron-category-fill`, `--_westron-category-on-fill`), which inherit, and every attribute, an
  unknown value among them, resets them first, so an unknown name is the contract's default, not an ancestor's color.
  A reader's CSS takes them with its default as the fallback: `var(--_westron-category-fill,
  var(--westron-color-background-muted))` (IconTile). A data-theme set inside the element that carries the value
  still switches light and dark, since the token's `light-dark()` resolves where the color is used, but not contrast:
  the high-contrast values are the ones the tokens have on that element. A product's own `data-category` on an element,
  any value, resets the list's color inside it.

### Context a component sets

```swift
LazyVStack(spacing: 0) {
    ForEach(tree) { Branch(node: $0) }
}
.disclosureGroupStyle(.chevron)
.disclosureAlignsLeaves()
```

The reverse case: a setting a component's style puts on a part of the tree, for other components there to read. The
contract's top-level `context` block declares it, each a name, `type: bool` (the only type so far) and a description;
Disclosure's `alignsLeaves` lines the leaves of a tree up with its branches (Disclosure's decisions/0001, "Leaf
alignment").

- **The modifier.** `public func <component><Name>(_ <name>: Bool = true) -> some View` on `View`,
  `.disclosureAlignsLeaves()`, hand-written beside the style: what it sets is the platform's, an environment value a
  reading component draws from, package-internal. Named after the component, as it is its setting, unlike
  `.category(_:)`, which several components share.
- **The parity lint** expects the modifier for every context setting of a contract that gives Apple API, with exactly
  that signature, and reports it missing or different, as for a state's modifier.

### A component an Apple OS lacks

When SwiftUI has no base control on an OS, the contract says so in that OS's entry, `watchos: { status: unavailable,
description }`, with nothing else in it; `SystemStyles.Base.unavailableOn` lists such OSes per base, and `spec check`
requires the entry for each (Disclosure: `SwiftUI.DisclosureGroup`, no watchOS). At least one Apple OS stays, and
only a `style-on-system-control` derives it so far. The generator puts the component's whole generated API under
`#if !os(watchOS)`, its matrix under the same condition and the matrix registry appends it under it; the snapshot
matrix has no platform entry for it; the hand-written style, catalog page and tests are wrapped by hand, and the
catalog has no entry on that OS. The parity lint accepts a public declaration under `#if` only when the condition is
exactly the contract's (`!os(watchOS)`); any other `#if` around public API stays a problem.
`tools/apple/check.sh platforms` builds for watchOS, so a missed wrap fails there.

### Slots through the system control's label

A system control already has a `@ViewBuilder` label, and westron uses it rather than adding parameters. The
contract's `label` and `icon` slots are the title and the icon of a `Label`:

```swift
Button { save() } label: {
    Label("Save", icon: .check)
}
.buttonStyle(.primary, size: .m)
```

The style lays the slots out, through a `LabelStyle` of its own where it must place the icon and the title
differently from the system. Icon-only is the style's own argument, `.buttonStyle(.primary, iconOnly: true)`: the
style hides the title, keeps it as the accessible label and draws the circle.

A product's own `.labelStyle(.iconOnly)` cannot do this. The label style is an environment value, so the label style
westron's `ButtonStyle` applies to `configuration.label` inside `makeBody` overrides the product's outer one, and a
`ButtonStyle` has no public way to read the outer label style, so it could not know to draw the circle either. A
probe on macOS confirmed both (#22).

A control whose label is not a `Label`, such as a text field, whose label is its name and its prompt, takes a
decorative glyph through the style instead, an optional option whose values are icons (above, "An optional glyph is an
argument that defaults to none"): `.textFieldStyle(.framed, leadingIcon: .magnifier, trailingIcon: .hash)`. The
style draws it, beside the system control, hidden from assistive technology.

### A label that is not drawn

```swift
HStack {
    Toggle(isOn: $task.isDone, accessibilityLabel: task.title).toggleStyle(.check)
    Text(task.title).accessibilityHidden(true)
}
```

A control beside its own title, such as a task's check in a row, draws no label, yet its title is its accessible
name. The contract says so with `accessibility.hiddenLabel: true`, which needs `label: required` and the slot `label`
(Checkbox, #86).

- **An initializer that requires the name**, in an extension of the base control constrained on the label it builds:
  the control's own parameters before its label (`SystemStyles.Base.hiddenLabelParameters`; `isOn: Binding<Bool>` for
  `Toggle`), then `accessibilityLabel:`, a `LocalizedStringKey`, and an `@_disfavoredOverload` twin that takes any
  `StringProtocol`, as `Icon(_:label:)` takes its label:

  ```swift
  extension Toggle where Label == ModifiedContent<EmptyView, AccessibilityAttachmentModifier> {
      public init(isOn: Binding<Bool>, accessibilityLabel: LocalizedStringKey)
      @_disfavoredOverload
      public init<S: StringProtocol>(isOn: Binding<Bool>, accessibilityLabel: S)
  }
  ```

  The label is `EmptyView().accessibilityLabel(_:)`: a style lays out nothing for it, so no gap is left, and the
  system control of a style's accessibility representation takes its name from it, the same on every OS (measured on
  iOS 17.5 and 26.3, Checkbox's decisions/0002). westron adds no type for it.
- **Not `.labelsHidden()` alone.** A custom style learns of it only through `labelsVisibility`, from iOS 18, macOS 15
  and watchOS 11, so on westron's minimum OS the label would be drawn. It keeps working where the OS tells the style,
  and is the system's, not westron's. No westron modifier repeats it: a modifier is one more thing to remember, while
  the initializer takes the name as a required argument (an empty string still compiles, as `Toggle("", isOn:)`
  does).
- **The parity lint** derives the initializers from the contract (`AppleComponents.HiddenLabel`), as it derives an own
  component's view: missing, changed, without the `where` clause or not public, each is reported at the contract's
  `hiddenLabel` or the declaration. They are hand-written, since the body is the whole implementation. Another base
  takes the field once `SystemStyles` names its parameters; until then `spec check` reports it as not derived.

### Extensions of a system view, when it takes no style

```swift
Text("Inbox").textRole(.heading.medium)
Text("\(title) \(Text(count).textRole(.footnote.medium))")  // a part of a text keeps its own role
```

Some system views have no style protocol and no style modifier: `SwiftUI.Text` has none, so a role cannot be a
`TextStyle`. westron then adds extensions to the system view and nothing else (decisions/0003, point 1), and the
contract says so with `strategy: extension-on-system-control` and the view as its `base`.

- **The modifier is named after what it sets,** not after the component: `.textRole(_:)`, as SwiftUI's own
  `.font(_:)` is. It goes on `View`, so it cascades over the subtree as `.font(_:)` does, and, where the base's own
  modifiers return the base, on the base too: `Text.textRole(_:)` returns a `Text`, so a part of a text keeps its
  role inside Text interpolation, and in `Text + Text`, which OS 26 deprecates for interpolation.
- **Its argument is the token accessor** when the option's values are tokens (the table): `.textRole(.heading.large)`,
  with `Westron.TextRole`, so the names are the tokens' on every platform and no enum repeats them.
- **The base is checked.** `SystemStyles.withoutStyle` lists the bases with no style modifier, and on macOS a test
  checks that SwiftUI declares no `<control>Style` for them. `spec check` rejects an extension on a base that takes a
  style (`SwiftUI.Button`: westron gives it one) and a style on a base of `withoutStyle`.
- **The name and the type come from the token accessor.** The option's group names the accessor the token
  generator writes for its tokens (`AppleComponents.tokenAccessors`: `typography` → `Westron.TextRole`), and the
  modifier is that accessor's type name in lowerCamelCase: `Westron.TextRole` → `textRole`. So the contract names
  neither, and neither can drift: a group with another accessor would give another modifier. The one shape the
  conventions give an extension is one option, whose values are tokens, as the modifier's only, unlabeled argument,
  with the contract's default as its default, and no states; generation fails on any other until a contract needs it.
- **Hand-written, held to the contract** (the former question 6, settled with the Text contract, #27). The generator
  writes no file for an extension: the modifier's body is the whole implementation (the font, the tracking from the
  drawn size, the Bold Text weight), and the names a generated signature would carry are already generated, the
  values by the token generator and the modifier and its type by the rule above. A generated `textRole` could only
  forward to a hand-written one, two declarations for one. Instead the API parity lint expects, from the contract,
  `public func textRole(_: Westron.TextRole) -> some View` in `extension View` and, on a base of
  `SystemStyles.returningBase`, `public func textRole(_: Westron.TextRole) -> Text` in `extension Text`, and reports
  either missing, changed or doubled. `Font.init(_: Westron.TextRole)` stays a reviewed adapter: it turns a token
  into a SwiftUI value, as `Color.init(_: Westron.Color)` does, and adds no modifier.
- **The snapshot matrix** draws an extension as it draws a style: its axis is the group's tokens in token order (the
  seventeen roles), its cell the hand-written `TextMatrixCell` with the real `.textRole(_:)`.

### Own components, when no system control exists

When the platform has no control for the job (Surface, Rule, Badge, EmptyState), westron builds its own component,
named as in the contract, with no prefix (decisions/0003, point 2). Phase 3 has two exceptions to "a system control
beats our own", recorded in their component decisions and noted in decisions/0003 (2026-11-19): `Rule` beside
`SwiftUI.Divider`, and `Icon` beside `SwiftUI.Image` (below, "An icon's view"); Surface has no system counterpart on
every Apple OS. Its API takes one of two shapes, which the
contract names in `platforms.apple.form`, a field the schema requires of an `own-component` on Apple and forbids on a
style or an extension, so that the generator and the API parity lint read the shape from the contract, not from its
prose (settled for these two shapes with Surface and Rule, #29; question 2 keeps the rest):

```swift
// form: modifier — the component draws around the content it is given and lays nothing out.
extension View {
    public func surface(_ variant: SurfaceVariant, outlined: Bool = false) -> some View
}

// form: view — the component is a view of its own.
public struct Rule: View {
    public init(axis: RuleAxis = .horizontal, purpose: RulePurpose = .separator)
    public var body: some View
}
```

- **`modifier`**: a modifier on `View` named after the id in lowerCamelCase (`surface`), with the options as a
  style overload has them: the variant first and unlabeled, every other option labeled in the contract's order, a
  contract default as the argument's default, a bool option `<name>: Bool = <default>`; it returns `some View`. The
  view it modifies is the content, so the contract has one slot at most. A product keeps its own stack and padding:
  `Text("Card").padding(.space.card).surface(.raised)`.
- **`view`**: a `public struct` named after the id in UpperCamelCase that conforms to `View` and nothing else, with
  one public initializer whose parameters are the options, each labeled in the contract's order with the contract's
  default, and `public var body: some View`: `Rule()`, `Rule(axis: .vertical)`. A type named as a SwiftUI type fails
  generation (`Divider` is why Rule is not named so).
- **A view's drawn text label** (Rule, #116). A view without an option whose values are icons may have the one slot
  `label` as drawn text. It then has three initializers, as `Text` and `Label` take their titles: the one with every
  option and no label, left out when `accessibility.label` is `required`; one with a localized label, first and
  unlabeled; and one with a label that is not localized. The label's initializers take the options that a labelled
  instance still chooses: a constraint on the slot, `{ when: { slots: [label] }, require: { … }, severity: error }`,
  fixes each option it requires to one value, and those options are left out of them. The constraint is as narrow as
  this derivation: it names slots the contract declares and no option in its `when`, it forbids, and it gives each
  option it requires, an enum option, one value; and it is allowed only on such a view, whose one slot is `label`, so
  `spec check` rejects it on a style, a modifier, an icon's view or a view with another slot, where nothing would
  enforce it (`ContractRules.checkConstraints`).

  ```swift
  public struct Rule: View {
      public init(axis: RuleAxis = .horizontal, purpose: RulePurpose = .separator)   // hidden from assistive technology
      public init(_ label: LocalizedStringKey)                                        // Rule("WORK"): a heading
      @_disfavoredOverload
      public init<S: StringProtocol>(_ label: S)                                      // Rule(area.name.uppercased())
      public var body: some View
  }
  ```
- **An icon's view** (Icon, #28). An option whose values are the icon registry's names is the glyph the view draws:
  the first, unlabeled parameter, `Westron.Icon`, with no default. Such a view may have the one slot `label`, which is
  spoken, not drawn: it then has three initializers, the decorative one, left out when `accessibility.label` is
  `required`, one with a localized label, and one with a label that is not localized, as `Label(_:icon:)` takes its
  title:

  ```swift
  public struct Icon: View {
      public init(_ icon: Westron.Icon)                                    // hidden from assistive technology
      public init(_ icon: Westron.Icon, label: LocalizedStringKey)         // Icon(.sun, label: "Today")
      @_disfavoredOverload
      public init<S: StringProtocol>(_ icon: Westron.Icon, label: S)       // Icon(.folder, label: list.title)
      public var body: some View
  }
  ```

  It is a view, not an initializer of `SwiftUI.Image`: an `Image` of an SF Symbol always carries the system's spoken
  name of the symbol, and SwiftUI has nothing that hides or replaces it on a value that stays an `Image`
  (spec/components/icon, decisions/0001). `Image(_: Westron.Icon)` stays a reviewed adapter for where only an `Image`
  fits.
- **System options of an own component** (`platforms.apple.systemOptions`) are the system's own environment
  modifiers, which the product writes on the component and the system views inside it read: Icon's `scale` is
  `SwiftUI.Image.Scale`, set with `.imageScale(.small)`. They are no parameter and get no enum, as on a style.
- **Generated enums, a hand-written entry point** (the choice Text made for an extension, "Extensions of a system
  view"). `tools/westron generate` writes the enums of the enum options, `<Component><Option>` by the style's naming
  rules (`SurfaceVariant`, `RuleAxis`), into `WestronContract/Generated/<Component>+Contract.swift` (decisions/0017),
  and no signature; its states and forms, which a hand-written view reads, into
  `WestronUI/Generated/<Component>+Contract.swift`. The modifier or the view is hand-written in
  `WestronUI/<Component>/`, since its body is the whole implementation: a generated modifier could only forward to a
  hand-written `ViewModifier`, and a generated view would split one type between a generated declaration and a
  hand-written body. The API parity lint
  (`AppleComponents.Own`, `APIParity.expectOwn`, `checkViews`) holds the hand-written signature to the contract: the
  modifier, or the view's type, conformance, initializer and body, missing, changed or doubled, and any other public
  member of the view's type or function named after the component is reported as API no contract gives. An option
  added to the contract fails the lint, and the matrix cell's build, until the code follows it.
- **A view with slots** (ListRow, #119). A view with two slots or more, and no option whose values are icons, takes
  each slot as a generic `@ViewBuilder` closure named after it, in the contract's order, after the options: the first
  slot, the content every instance has, is required; every other defaults to `{ EmptyView() }`, so that an instance
  names only the slots it fills (SE-0347), and the view's body treats an `EmptyView` slot as absent. The generics are
  the initializer's, `<Title: View, Subtitle: View, Leading: View, Trailing: View>`, not the type's, so the type stays
  `ListRow`. One slot other than `label`, or slots beside an icons option, are not derived.
- **Forms of an own view** (ListRow). A view with two slots or more may have `forms`, each an initializer of the
  view, in the contract's order: a form whose intents (its own `accessibility`, else the contract's) include
  `activate` takes `action: @escaping () -> Void` after the options and before the slots; a form without one takes
  none. An own component's form names no `bases`: no system control stands under it. The generator writes the
  package-internal `<Component>Form`, its cases, `takesAction` and the states each enters, for the catalog and the
  tests. A modifier with forms is not derived, and `spec check` rejects an own component with forms whose Apple form is
  not `view`.

  ```swift
  public struct ListRow: View {
      public init<Title: View, Subtitle: View, Leading: View, Trailing: View>(       // pressable
          level: Int = 0, guides: Bool = true, action: @escaping () -> Void,
          @ViewBuilder title: () -> Title, @ViewBuilder subtitle: () -> Subtitle = { EmptyView() },
          @ViewBuilder leading: () -> Leading = { EmptyView() }, @ViewBuilder trailing: () -> Trailing = { EmptyView() })
      public init<Title: View, Subtitle: View, Leading: View, Trailing: View>(       // static: no action
          level: Int = 0, guides: Bool = true, @ViewBuilder title: () -> Title, …)
      public var body: some View
  }
  ```
- **States of an own view** (ListRow). The view carries hover, focus, pressed and disabled itself, from the system
  Button inside it, `onHover` and `.disabled(_:)` (`AppleComponents.Own.systemStates`); every other state is a shared
  environment modifier on `View`, named after the state, `public func selected(_ isSelected: Bool) -> some View`,
  `public func chosen(_ isChosen: Bool) -> some View` and `public func dropTarget(_ isDropTarget: Bool) -> some View`,
  in `WestronUI/States.swift`, which any component with that state reads, as `.loading(_:)` is for a style. The
  generator writes the internal `<Component>State`, with `isEntered` per OS from the `platforms` block: a restriction of
  an Apple OS on an own component may name its `states` (ListRow's watchOS enters no hover, focus or dropTarget); one
  that restricts its options or names a fallback is not derived. A modifier with states is not derived.
- **An integer option** (ListRow's `level`). `type: integer` with a `default` and an optional `minimum`: on an own
  component a parameter `<name>: Int = <default>`, which the component clamps to its minimum; no enum, and no axis of
  the snapshot matrix, since its values are a quantity (a hand-written supplement draws the ones that matter). A
  case, a constraint, a restriction or a system option cannot name it, and a style cannot have one (`spec check`,
  generation).
- **Marks** (ListRow's `insertion`). A mark is a look the product draws on the component at a place it names, which no
  option, state or slot carries, such as where a drop would land: the contract's top-level `marks`, each with
  `parameters` of the option types. On Apple it is a modifier on `View`, `<mark>Mark`, whose first parameter is the
  first parameter's enum, optional and unlabeled, nil drawing none, and whose other parameters are labeled with their
  defaults: `.insertionMark(_ edge: ListRowInsertionEdge?, level: Int = 0)`. The enum is generated,
  `<Component><Mark><Parameter>`; the modifier is hand-written and the lint holds it, as the component's own. A mark
  whose first parameter is not an enum is not derived.
- **Not derived yet**, so generation and the lint fail on it, naming the part: states or forms on a modifier, an
  option named `size`, an option whose values are tokens, icons on a modifier or a second icons option, a restriction
  of Apple or an Apple OS that restricts options or names a fallback (an own component has no generated `offered`
  tables a body could read), more than one slot for a modifier, a variant for a view, one slot other than `label`, and
  slots beside an icons option. The first contract that needs one settles it here.
- **The snapshot matrix** is generated as for a style: the options are the axes (Surface: variant × outlined, Rule: axis
  × purpose), its cell the hand-written `<Component>MatrixCell` with the real component. A contract with no states and
  an option whose values are icons runs the registry's names down the rows, six to a sheet, and its first other option
  across (Icon: glyph × scale, six sheets); a supplement over such a matrix may keep a few rows, on one sheet. A slot is
  not an axis: a drawn label is a hand-written supplement (Rule's `labelled`). An own view's forms are an axis, as a
  style's are, and its cell calls the form's initializer; its states are the rows; an integer option is no axis
  (ListRow: form × guides).
- **States.** An interactive part of an own component is a system control inside it, such as a Banner's dismiss
  `Button` or a ListRow's action, so its pressed, hover, focus and disabled states are the system's. A state the
  system lacks goes through the environment, as above.
- **Accessibility.** An own component declares its role, label, value, states and actions from the contract's
  `accessibility` block (chapter 08), through the modifiers in the table. Role `none` adds nothing to a modifier's
  content (Surface). Role `heading` marks a view's drawn label as a heading, and a view drawn without one, which has
  no content, is hidden (Rule).

### Token bindings stay in code, through the accessors

The contract binds tokens to parts, variants and states. The body of a style or component applies them with
WestronUI's accessors, never raw values (AGENTS.md, rule 2). decisions/0001 lists enums and style signatures as the
generated layer and style bodies as written natively, so the bindings are not generated; `spec-reviewer` checks them
against the contract.

### Minimum OS

The minimum is iOS 17, macOS 14 and watchOS 10 (decisions/0008). Every API in this document exists there, except
where the table names a platform it lacks: `onHover`, `onKeyPress` and `keyboardShortcut` are not on watchOS, and
`onMoveCommand` and `onExitCommand` are macOS only. Code that uses one of them goes behind `#if !os(watchOS)` or
`#if os(macOS)`, or the watchOS build fails. Newer API, such as Liquid Glass, goes inside
`if #available(iOS 26, macOS 26, watchOS 26, *)` with a fallback.

## Open questions

The owner decided the former questions 1, 2, 6 and 7 in the Button interview (#22), and the shape of a bool
option in its review; the rules above hold them. The rest are renumbered: question 1 keeps what the bool question
left open, and the last one what the size question left open.

1. **The default of a bool option.** A bool option is a labeled `Bool` argument with the contract's default (the
   table). Should the contract require every bool option to default to `false`? An HTML boolean attribute can only
   express that default.
2. **Options of an own component.** Settled for a modifier and for a view without slots or a variant, with Surface
   and Rule (#29, "Own components"): the options are the modifier's arguments or the initializer's parameters. Settled
   under the owner's delegation of 2026-11-18, and waiting for the owner's confirmation. Settled for a view with the
   one slot `label`, an icon's spoken label (Icon, #28) or drawn text (Rule, #116), and for a view with several
   slots (ListRow, #119), as (a) below. Still open for a view with a variant: (a) initializer parameters,
   `Badge("3", variant: .info)`: the report's parity-first shape; (b) a style modifier on the component, `Badge("3").badgeStyle(.info)`, cascading through the
   environment: the same call shape as a system control, and a later system control could replace the own component
   without changing call sites.
3. **A forbidden combination in code.** (a) Nothing beyond the validator, the catalog and the snapshot matrix.
   (b) `assertionFailure` in debug builds and a fallback the contract names. (c) Overloads that make the combination
   fail to compile, at the cost of an overload per allowed combination.
4. **The visibility of the hand-written style.** Internal, so that the public API is exactly what #20 generates and
   #21 checks; or public, so that a product can compose it.
5. **`controlSize` beyond the mapping.** Does an explicit `size:` also set `controlSize` for the system controls
   inside the label, such as the loading `ProgressView`? Does the `compact` density also set `controlSize(.small)`
   on its subtree (chapter 06, question 2)?

The former question 6, the generated layer of an extension and of an option whose values are tokens, was settled in
the Text work (#27) as its option (b), with the modifier's name and type derived from the token accessor ("Extensions
of a system view"); the owner reviews it with that pull request. Option (a), generating the signature, was set
aside: it would forward to a hand-written body, and the generated `Text` twin would be a second declaration of the
hand-written one.
