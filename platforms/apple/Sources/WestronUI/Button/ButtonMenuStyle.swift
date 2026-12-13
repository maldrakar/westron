// Hand-written. Applies Button's contract look to a SwiftUI.Menu trigger outside system bars (#313): on iOS,
// SwiftUI.Menu ignores custom PrimitiveButtonStyle (ButtonVariantStyle), so the generated
// `buttonStyle(_:size:iconOnly:floating:)` also sets this MenuStyle where SwiftUI.Menu exists (iOS and macOS; watchOS
// has no Menu).

#if !os(watchOS)
    import SwiftUI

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

        @Environment(\.isLoading) private var isLoading

        var body: some View {
            // Apply ButtonLook (a ButtonStyle) directly to Menu(configuration) with `.menuStyle(.button)` so the
            // interactive Menu control itself—its hit area, press state, hover, and macOS focus ring—spans the full
            // drawn capsule or circle rather than shrinking to the inner glyph or label. One unconditional tree keeps
            // view identity and @State intact when `.loading(_:)` toggles.
            Menu(configuration)
                .menuStyle(.button)
                .buttonStyle(
                    ButtonLook(variant: variant, explicitSize: explicitSize, iconOnly: iconOnly, floating: floating)
                )
                .menuIndicator(.hidden)
                .allowsHitTesting(!isLoading)
                .accessibilityValue(
                    isLoading
                        ? Text(
                            "Loading", bundle: .module,
                            comment:
                                "A button's state while its action runs: its accessibility value, read after its label."
                        )
                        : Text(verbatim: ""))
        }
    }
#endif
