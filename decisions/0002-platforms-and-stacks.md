# 0002. Platforms and stacks

Date: 2026-11-14. Status: accepted for Apple and Linux; provisional for web and Android.

## Decision

| Platform | Stack | Status |
|---|---|---|
| Apple (iOS, iPadOS, macOS, watchOS) | SwiftUI, one SwiftPM package | Pilot platform |
| Linux | GTK4 + libadwaita in Rust; the main audience is GNOME | Accepted |
| Web | CSS custom properties; Web Components in Lit or styles on top of native elements | To be settled in the web phase |
| Android | Compose on top of Material3 through `CompositionLocal` | Later |

## Pilot

Components appear in SwiftUI first. Web and Linux get them from the same contracts once the pipeline has been worked out on Apple.

Risk: the contract may quietly take on SwiftUI assumptions. To catch this early, the Button contract is checked with a short prototype on web and GTK before components are released in bulk.

## Consequences

- On Apple, Liquid Glass and the HIG apply: the brand lives in the content layer, and the accent color is used sparingly.
- On GNOME the room for the brand is narrow: the accent color, a small `style.css`, icons, heading typography. High contrast cannot be turned off.
- watchOS gets a deliberately reduced subset of components.

## Note of 2026-12-06

The web row is settled by decisions/0020 (#40), accepted by the coordinating agent under the owner's standing
permission of 2026-12-06 (CLAUDE.md), pending the owner's confirmation. The status line and the table above are
unchanged; they are now read as follows. The status line: accepted for Apple, Linux and web; provisional for Android.
The web row: CSS custom properties `--westron-…` in cascade layers, and westron's styles on native HTML elements in
the light DOM, with one small optional script for the behaviour HTML lacks; Web Components in Lit, and custom
elements of any kind, are rejected. Its status: accepted, implemented in phase 6.
