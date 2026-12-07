# Button prototypes on web and GTK (#26): throwaway

**These are prototypes, not libraries.** They exist to check whether the Button contract
([`../button.spec.yaml`](../button.spec.yaml)) carries over to a native `<button>` and to a stock `GtkButton` without
SwiftUI assumptions (decisions/0002, "Risk"). The findings are in
[`../decisions/0002-portability-to-web-and-gtk.md`](../decisions/0002-portability-to-web-and-gtk.md). The web library
started in phase 6 (#40), not from these files, and the GTK library starts in phase 7, not from them either. Delete this
folder when it does.

**Out of date since 2026-11-17:** the owner changed P13 (decisions/0001), so a loading label without an icon now
widens the button by the indicator and the gap instead of sharing the resting width. The prototypes still keep the
resting width there: `web/button.css` (the `data-label` copy and the overlaid row, from line 177), `web/index.html`
(`data-label`, and the section "Loading keeps the width", line 54, whose check at lines 174–180 expects every loading
button as wide as its resting twin: a label-only button is now wider by design), `gtk/button.py` (the measured-off
overlay, lines 73–83).

| File | What it is |
|---|---|
| `web/index.html` | A static page, no framework and no build step: every variant × role × size, icon + label and icon-only, a state matrix, a width check for loading (out of date for label-only buttons, above), live buttons, hit areas |
| `web/button.css` | westron's CSS on a native `<button>` |
| `web/tokens.css` | Generated: the tokens the contract binds, as CSS custom properties in four themes |
| `web/resolve-tokens.swift` | Writes `web/tokens.css` and `gtk/tokens.css` from `tokens/` and the contract's `tokens:` block |
| `web/snapshot.swift` | Renders the page in WebKit to a PNG, or probes the real pseudo-classes and clicks |
| `gtk/button.py` | A GTK 4 + libadwaita window in Python (PyGObject): stock `GtkButton`s with style classes |
| `gtk/button.css` | westron's CSS for those buttons, for GTK 4.20 CSS |
| `gtk/tokens.css` | Generated: the same tokens for GTK CSS |
| `evidence/` | Web screenshots downscaled to 2000 px wide (light, dark-hc, hit areas at 44 px) and the probe's output, which the findings cite |

## Run

From the repository root:

```sh
source tools/apple/xcode-env.sh
swift spec/components/button/prototypes/web/resolve-tokens.swift > spec/components/button/prototypes/web/tokens.css
swift spec/components/button/prototypes/web/resolve-tokens.swift --gtk > spec/components/button/prototypes/gtk/tokens.css

open spec/components/button/prototypes/web/index.html          # any browser; ?theme=dark-hc forces a theme
swift spec/components/button/prototypes/web/snapshot.swift shot .build/button-prototype/web-light.png
swift spec/components/button/prototypes/web/snapshot.swift shot .build/button-prototype/web-dark.png --dark
swift spec/components/button/prototypes/web/snapshot.swift shot .build/button-prototype/web-dark-hc.png theme=dark-hc
swift spec/components/button/prototypes/web/snapshot.swift probe
```

The GTK prototype has **not been run**: GTK 4, libadwaita and PyGObject were not available where it was written. It
needs GTK 4.20 or later and libadwaita 1.6 or later; then:

```sh
python3 spec/components/button/prototypes/gtk/button.py
python3 spec/components/button/prototypes/gtk/button.py --dark --screenshot .build/button-prototype/gtk-dark.png
```
