// Hand-written. Button's token bindings from its contract, spec/components/button/button.spec.yaml, as pure functions
// of its options and states, so that ButtonVariantStyle draws exactly what they return and the tests compare them with
// the contract's `tokens` block, case by case (Tests/WestronUITests/ButtonStyleTests.swift).

import SwiftUI

/// The tokens a Button draws with, for one variant, role, set of states and `floating`: the contract's `cases` bindings,
/// each one resolved as the contract resolves it, by the first case that matches; and in the high-contrast themes the
/// outline the contract's description adds to a secondary button. A floating secondary's bindings are what it draws
/// where there is no glass, before OS 26; on glass its ground is the glass under an underlay (`onGlass()`,
/// decisions/0015).
struct ButtonTokens: Equatable, Sendable {
    /// `container.background`; nil: no fill.
    var background: Westron.Color?
    /// The opacity of `background`; nil: opaque. Only the underlay on glass has one, `opacity.underlay` (`onGlass()`).
    var backgroundOpacity: Westron.Number?
    /// The high-contrast outline's color; nil: no border. The contract's bindings give no border.
    var borderColor: Westron.Color?
    /// The high-contrast outline's width; nil: no border.
    var borderWidth: Westron.Dimension?
    /// `container.opacity`; nil: drawn whole.
    var opacity: Westron.Number?
    /// `container.shadow`; nil: none.
    var shadow: Westron.Shadow?
    /// `label.color`.
    var label: Westron.Color
    /// `icon.color`.
    var icon: Westron.Color
    /// `progress.color`.
    var progress: Westron.Color

    /// The tokens of a button in `states`, which hold at once. A state the current OS never enters is ignored
    /// (`ButtonState.isEntered`). `destructive` is SwiftUI's `ButtonRole.destructive`; any other role draws as default.
    /// `highContrast`: one of the high-contrast themes, `colorSchemeContrast == .increased`. `floating`: the contract's
    /// option, which tertiary and a destructive secondary do not take (`floats(_:destructive:floating:)`).
    init(
        variant: ButtonVariant, destructive: Bool, states: Set<ButtonState>, highContrast: Bool, floating: Bool = false
    ) {
        let states = states.filter(\.isEntered)
        let variant = variant.offered
        let floating = Self.floats(variant, destructive: destructive, floating: floating)
        // The cases of container.background, in the contract's order: disabled and loading first, so that they
        // exclude hover and pressed and the resting fill holds.
        let excludesTint = !states.isDisjoint(with: [.disabled, .loading])
        switch variant {
        case .primary:
            if excludesTint {
                background = destructive ? .status.danger.fill : .background.accent
            } else if destructive {
                background =
                    states.contains(.pressed)
                    ? .status.danger.fillPressed
                    : states.contains(.hover) ? .status.danger.fillHover : .status.danger.fill
            } else {
                background =
                    states.contains(.pressed)
                    ? .background.accentPressed
                    : states.contains(.hover) ? .background.accentHover : .background.accent
            }
        case .secondary where floating:
            // A floating one stands on the surface where there is no glass, tinted as a row is, under the danger
            // words and text.primary alike (decisions/0015).
            if excludesTint {
                background = .background.surface
            } else {
                background =
                    states.contains(.pressed)
                    ? .background.pressed : states.contains(.hover) ? .background.hover : .background.surface
            }
        case .secondary:
            if excludesTint {
                background = .background.muted
            } else if destructive {
                // Under the danger words the fill darkens only as far as they still read (the owner's decision of
                // 2026-11-20).
                background =
                    states.contains(.pressed)
                    ? .background.mutedPressedColored
                    : states.contains(.hover) ? .background.mutedHoverColored : .background.muted
            } else {
                background =
                    states.contains(.pressed)
                    ? .background.mutedPressed
                    : states.contains(.hover) ? .background.mutedHover : .background.muted
            }
        case .tertiary:
            if excludesTint {
                background = nil
            } else {
                background =
                    states.contains(.pressed) ? .background.pressed : states.contains(.hover) ? .background.hover : nil
            }
        }

        // The muted fill stands about 1.1:1 off the canvas in every theme, the high-contrast ones included, so there a
        // secondary button also draws its edge, in every state (the contract's description).
        if highContrast, variant == .secondary {
            borderColor = destructive ? .status.danger.border : .border.strong
            borderWidth = .stroke.thin
        } else {
            borderColor = nil
            borderWidth = nil
        }

        opacity = states.contains(.disabled) ? .opacity.disabled : nil
        // Over content: a floating primary always, a floating secondary where there is no glass (`onGlass()`).
        shadow = floating ? .overlay : nil

        // label.color, icon.color and progress.color bind the same cases (P5).
        let ink: Westron.Color =
            switch variant {
            case .primary: destructive ? .status.danger.onFill : .text.onAccent
            case .secondary: destructive ? .status.danger.text : .text.primary
            case .tertiary: destructive ? .status.danger.text : .text.accent
            }
        label = ink
        icon = ink
        progress = ink
    }

    /// Whether the button floats: the contract's `floating`, which tertiary, with no ground to float on, and a
    /// destructive secondary, whose danger words read too faintly on glass, do not take. The contract forbids both with
    /// constraints of severity error and names the fallback: a product that writes one anyway gets the same button
    /// not floating, unchanged and with no warning, while spec/conventions.md's open question 3 is open
    /// (ButtonStyleTests).
    static func floats(_ variant: ButtonVariant, destructive: Bool, floating: Bool) -> Bool {
        switch variant.offered {
        case .primary: floating
        case .secondary: floating && !destructive
        case .tertiary: false
        }
    }

    /// Whether the button stands on the system's glass: a floating secondary, where the OS has glass
    /// (`glassAvailable`, OS 26 and later unless the catalog forces the look before it).
    static func standsOnGlass(
        _ variant: ButtonVariant, destructive: Bool, floating: Bool, glassAvailable: Bool
    ) -> Bool {
        glassAvailable && floats(variant, destructive: destructive, floating: floating)
            && variant.offered == .secondary
    }

    /// The glass under a button that stands on it, nil for any other: interactive, answering a touch or the pointer,
    /// only while the button takes presses, so not while disabled or loading (the contract's description).
    static func glass(states: Set<ButtonState>, onGlass: Bool) -> ButtonGlass? {
        guard onGlass else { return nil }
        return ButtonGlass(isInteractive: states.filter(\.isEntered).isDisjoint(with: [.disabled, .loading]))
    }

    /// The tokens on glass: the glass is the ground, and over it, under the content, the underlay,
    /// `color.background.surface` at `opacity.underlay`, as at rest in every state, since hover and pressed are the
    /// glass's own; no outline and no shadow of westron's; the label, the icon, the progress indicator and the disabled
    /// opacity stay (decisions/0015, the owner's decision of 2026-12-01, #185). Under Reduce Transparency the underlay
    /// is opaque, as every translucent surface westron draws itself (design-language/08).
    func onGlass(reduceTransparency: Bool = false) -> ButtonTokens {
        var tokens = self
        tokens.background = .background.surface
        tokens.backgroundOpacity = reduceTransparency ? nil : .opacity.underlay
        tokens.borderColor = nil
        tokens.borderWidth = nil
        tokens.shadow = nil
        return tokens
    }

    /// Whether a press scales the button down (`container.pressMotion`, chapter 05): pressed, and neither disabled nor
    /// loading, which exclude pressed; never on glass, whose own response is the press (`onGlass`, decisions/0015), and
    /// never under Reduce Motion.
    static func scalesDown(states: Set<ButtonState>, onGlass: Bool = false, reduceMotion: Bool = false) -> Bool {
        let states = states.filter(\.isEntered)
        return states.contains(.pressed) && states.isDisjoint(with: [.disabled, .loading]) && !onGlass
            && !reduceMotion
    }

    /// The scale of a pressed button, 98 % (`motion.press`). Chapter 05 ("Shapes belong to components") puts a motion's
    /// shape in the component's contract, not in the motion tokens, and fixes this one for every control, so it is a
    /// number here, under the lint's exemption, not a token. `CheckboxTokens.pressScale` repeats it: change both.
    static let pressScale: CGFloat = 0.98  // westron-lint: allow a motion's shape, fixed by chapter 05, is not a token
}

/// The bindings of Button that vary by size: the contract's per-size maps.
struct ButtonMetrics: Equatable, Sendable {
    /// `container.height`: a minimum, the button grows with its text (P11).
    var height: Westron.Dimension
    /// `container.paddingHorizontal`; icon-only has none.
    var paddingHorizontal: Westron.Dimension
    /// `container.gap`, between the icon (or the progress indicator) and the label.
    var gap: Westron.Dimension
    /// `label.font`.
    var labelFont: Westron.TextRole
    /// `icon.font`.
    var iconFont: Westron.TextRole

    /// The metrics of the size the current OS draws for `size` (`ButtonSize.offered`).
    init(_ size: ButtonSize) {
        switch size.offered {
        case .s:
            height = .size.control.s
            paddingHorizontal = .space200
            gap = .space50
            labelFont = .footnote.strong
        case .m:
            height = .size.control.m
            paddingHorizontal = .space250
            gap = .space50
            labelFont = .subheadline.strong
        case .l:
            height = .size.control.l
            paddingHorizontal = .space300
            gap = .space75
            labelFont = .body.strong
        }
        // icon.font equals label.font by size (P4).
        iconFont = labelFont
    }

    /// The icon's symbol scale, beside a label and in icon-only alike: small, in `icon.font` (the contract's
    /// description; decisions/0003-the-look-of-2026-11-20).
    static let iconScale: Image.Scale = .small
}

extension ButtonSize {
    /// The size a call draws: an explicit `size:` wins over the environment's `controlSize`
    /// (spec/conventions.md), and then the size the current OS offers in its place (on watchOS, m).
    static func resolved(explicit: ButtonSize?, controlSize: ControlSize) -> ButtonSize {
        (explicit ?? ButtonSize(controlSize)).offered
    }
}
