// Hand-written. Applies Button's contract look to a SwiftUI.Menu trigger outside system bars (#313): on iOS,
// SwiftUI.Menu ignores custom PrimitiveButtonStyle (ButtonVariantStyle), so the generated
// `buttonStyle(_:size:iconOnly:floating:)` also sets this MenuStyle where SwiftUI.Menu exists (iOS and macOS; watchOS
// has no Menu).

#if !os(watchOS)
    import SwiftUI

    #if os(iOS)
        import UIKit
    #endif

    /// Styles a `SwiftUI.Menu`'s trigger with westron's Button look, hiding the system's menu indicator and refusing
    /// opening while loading. Applied alongside `ButtonVariantStyle` by the generated
    /// `buttonStyle(_:size:iconOnly:floating:)`.
    struct ButtonMenuVariantStyle: MenuStyle {
        let variant: ButtonVariant
        /// nil: the size comes from `controlSize`.
        let size: ButtonSize?
        let iconOnly: Bool
        let floating: Bool

        init(_ style: ButtonVariantStyle) {
            variant = style.variant
            size = style.size
            iconOnly = style.iconOnly
            floating = style.floating
        }

        func makeBody(configuration: Configuration) -> some View {
            ButtonMenuBody(
                configuration: configuration, variant: variant, explicitSize: size, iconOnly: iconOnly,
                floating: floating)
        }
    }

    private struct ButtonMenuBody: View {
        let configuration: MenuStyleConfiguration
        let variant: ButtonVariant
        let explicitSize: ButtonSize?
        let iconOnly: Bool
        let floating: Bool

        @Environment(\.controlSize) private var controlSize
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @Environment(\.isLoading) private var isLoading
        @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
        @Environment(\.colorSchemeContrast) private var contrast
        @Environment(\.forcedButtonStates) private var forcedStates
        @Environment(\.drawsButtonsWithoutGlass) private var drawsWithoutGlass
        @Environment(\.buttonHoverObserver) private var hoverObserver
        @State private var isHovered = false

        private func isIn(_ state: ButtonState) -> Bool {
            guard state.isEntered else { return false }
            if forcedStates.contains(state) { return true }
            switch state {
            case .hover: return isHovered
            case .focus: return isFocused
            case .pressed: return false
            case .disabled: return !isEnabled
            case .loading: return isLoading
            }
        }

        var body: some View {
            let states = Set(ButtonState.allCases.filter(isIn))
            let onGlass = ButtonTokens.standsOnGlass(
                variant, destructive: false, floating: floating,
                glassAvailable: ButtonGlass.isAvailable && !drawsWithoutGlass)
            let tokens = ButtonTokens(
                variant: variant, destructive: false, states: states, highContrast: contrast == .increased,
                floating: floating)
            let metrics = ButtonMetrics(ButtonSize.resolved(explicit: explicitSize, controlSize: controlSize))

            // Draw the trigger through ButtonSurface wrapping Menu(configuration) styled as a plain borderless button
            // with hidden indicator: on iOS, Menu ignores custom PrimitiveButtonStyle and ButtonStyle, whereas
            // Menu(configuration) inside ButtonSurface takes the label style, colors, frame, glass, shadow and
            // disabled dimming from Button's contract while keeping native system menu presentation and native menu
            // items (resetting cascading styles on Menu(configuration)).
            let trigger = Menu(configuration)
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .allowsHitTesting(!isLoading)

            let surface = ButtonSurface(
                label: trigger,
                tokens: onGlass ? tokens.onGlass(reduceTransparency: reduceTransparency) : tokens,
                metrics: metrics, iconOnly: iconOnly, isLoading: states.contains(.loading),
                isHovered: states.contains(.hover), isPressed: states.contains(.pressed),
                glass: ButtonTokens.glass(states: states, onGlass: onGlass)
            )
            .modifier(
                ShapeHover(
                    shape: Capsule(),
                    onHover: tracksHover
                        ? { hovering in isHovered = hovering && ButtonState.hover.isEntered } : nil)
            )
            .onChange(of: isEnabled) { _, enabled in
                if !enabled { isHovered = false }
            }
            .onChange(of: isHovered) { _, hovered in
                hoverObserver?(hovered)
            }

            if isLoading {
                surface
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityValue(
                        Text(
                            "Loading", bundle: .module,
                            comment:
                                "A button's state while its action runs: its accessibility value, read after its label."
                        ))
            } else {
                surface
            }
        }

        private var tracksHover: Bool {
            #if os(iOS)
                UIDevice.current.userInterfaceIdiom != .phone || ProcessInfo.processInfo.isiOSAppOnMac
            #else
                true
            #endif
        }
    }
#endif
