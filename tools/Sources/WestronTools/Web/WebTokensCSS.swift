import Foundation

/// The CSS of the web tokens: each value's CSS form and the stylesheet `tokens.css`.
enum WebTokensCSS {
    /// The browser's default font size: a typography size in px becomes `px / 16` rem, so that text follows the font
    /// size a person sets in the browser, as Dynamic Type does on Apple.
    static let remBase = 16.0
    /// westron's cascade layers, in order: the tokens, the base styles of elements, the components (#41).
    static let layers = ["westron.tokens", "westron.base", "westron.components"]
    /// The parts of a typography token, in the order written: the CSS property each sets, and so its suffix.
    static let typographyParts = ["font-family", "font-size", "font-weight", "line-height", "letter-spacing"]
    /// The condition of the block for a browser without `light-dark()` (Safari before 17.5, which iOS 17 includes).
    static let withoutLightDark = "@supports not (color: light-dark(#000, #fff))"
    static let coarsePointer = "@media (pointer: coarse)"
    /// The values of `data-pointer`, which, on any element, sets a fine pointer's sizes or a finger's for it and what it
    /// holds, whatever pointer the device has, as `data-theme` sets a theme: a phone's screen drawn on a Mac takes a
    /// finger's sizes. The nearest `data-pointer` wins, since each declares every size that differs by input.
    static let pointers = ["fine", "coarse"]
    static let moreContrast = "@media (prefers-contrast: more)"
    /// The parts of a transition token, as the `transition-*` properties name them.
    static let transitionParts = ["duration", "delay", "timing-function"]

    /// The value of a color or a shadow token in one theme, before the themes are paired.
    enum ThemeValue: Equatable {
        case color(String)
        /// The layers that draw: a transparent layer is left out, so a theme without a shadow has none.
        case shadow([ShadowLayer])
    }

    struct ShadowLayer: Equatable {
        /// `0px 1px 2px 0px`, with `inset ` in front for an inner shadow.
        let geometry: String
        let color: String
    }

    // MARK: - Values

    static func themeValue(_ token: ResolvedToken, theme: String) throws -> ThemeValue {
        switch token.value {
        case .color(let color): return .color(try self.color(color, path: token.path, theme: theme))
        case .shadow(let layers):
            return .shadow(
                try layers.compactMap { layer -> ShadowLayer? in
                    guard layer.color.alpha > 0 else { return nil }
                    let lengths = [layer.offsetX, layer.offsetY, layer.blur, layer.spread].map(length)
                    return ShadowLayer(
                        geometry: (layer.inset ? "inset " : "") + lengths.joined(separator: " "),
                        color: try color(layer.color, path: token.path, theme: theme))
                })
        default: preconditionFailure("a color or a shadow token")
        }
    }

    /// The value of a color or a shadow over light and dark: `light-dark(<light>, <dark>)` for each color that
    /// differs, so that `color-scheme` picks it where the property is used. A shadow is paired layer by layer, a layer
    /// one theme lacks being `transparent` there; its geometry must be the same in both. A shadow with no layer in
    /// either theme is `0 0 transparent`, not `none`: it draws nothing as `none` does, and stays valid in a list, where
    /// a component puts the token after layers of its own (Surface's line, Button's outline), as `none` would not.
    static func lightDark(_ light: ThemeValue, _ dark: ThemeValue, path: TokenPath) throws -> String {
        func pair(_ light: String, _ dark: String) -> String {
            light == dark ? light : "light-dark(\(light), \(dark))"
        }
        switch (light, dark) {
        case (.color(let light), .color(let dark)): return pair(light, dark)
        case (.shadow(let light), .shadow(let dark)):
            guard !light.isEmpty || !dark.isEmpty else { return "0 0 transparent" }
            return try (0..<max(light.count, dark.count)).map { index in
                let first = index < light.count ? light[index] : nil
                let second = index < dark.count ? dark[index] : nil
                if let first, let second, first.geometry != second.geometry {
                    throw WebTokenModel.Problem(
                        path: path,
                        "shadow layer \(index + 1) is \(first.geometry) in light and \(second.geometry) in dark; "
                            + "light-dark() switches only a layer's color")
                }
                let geometry = (first ?? second)!.geometry
                return geometry + " " + pair(first?.color ?? "transparent", second?.color ?? "transparent")
            }.joined(separator: ", ")
        default: preconditionFailure("two values of one type")
        }
    }

    /// A color as Apple's asset catalog stores it, so that both platforms draw the same color: inside sRGB within half
    /// an 8-bit step, the 8-bit sRGB value, `#RRGGBB`, or `rgb(R G B / alpha)` when translucent; otherwise Display P3,
    /// `color(display-p3 r g b)`, with the decimals Apple writes (`AppleTokenModel.colorValue`).
    static func color(_ color: TokenValue.Color, path: TokenPath, theme: String) throws -> String {
        let value: AppleTokenModel.ColorValue
        do {
            value = try AppleTokenModel.colorValue(color, path: path, theme: theme)
        } catch let problem as SwiftName.Problem {
            throw WebTokenModel.Problem(path: path, problem.message.replacingOccurrences(of: " for Apple", with: ""))
        }
        switch value {
        case .sRGB(let red, let green, let blue, let alpha):
            if alpha == 1 { return "#" + [red, green, blue].map(AppleTokensSwift.hexByte).joined() }
            return "rgb(\(red) \(green) \(blue) / \(number(alpha)))"
        case .displayP3(let red, let green, let blue, let alpha):
            let channels = [red, green, blue].map(AppleTokensSwift.channel).joined(separator: " ")
            return "color(display-p3 \(channels)\(alpha == 1 ? "" : " / " + number(alpha)))"
        }
    }

    /// The declarations of a token that does not switch with the theme: one, or one per part of a typography or a
    /// transition token, `<name>-<part>`.
    static func declarations(_ token: ResolvedToken, name: String) throws -> [WebTokenModel.Declaration] {
        func declaration(_ value: String) -> [WebTokenModel.Declaration] { [.init(name: name, value: value)] }
        switch token.value {
        case .dimension(let dimension): return declaration(length(dimension))
        case .number(let value): return declaration(number(value))
        case .duration(let duration): return declaration(milliseconds(duration.milliseconds))
        case .cubicBezier(let curve): return declaration(cubicBezier(curve))
        case .fontFamily(let families): return declaration(fontStack(families))
        case .fontWeight(let weight): return declaration(number(weight.value))
        case .typography(let typography):
            let size = pixels(typography.fontSize)
            guard size > 0 else { throw WebTokenModel.Problem(path: token.path, "a text role needs a font size") }
            let values = [
                fontStack(typography.fontFamily), number(size / remBase) + "rem", number(typography.fontWeight.value),
                number(typography.lineHeight), number(pixels(typography.letterSpacing) / size) + "em",
            ]
            return zip(typographyParts, values).map { .init(name: name + "-" + $0, value: $1) }
        case .transition(let transition):
            var duration = milliseconds(transition.duration.milliseconds)
            var timing = cubicBezier(transition.timingFunction)
            if let spring = token.westron.spring {
                let curve = SpringCurve(spring)
                if let problem = curve.problem {
                    throw WebTokenModel.Problem(path: token.path, "dev.westron.spring: " + problem)
                }
                duration = "\(curve.settlingMilliseconds)ms"
                timing = curve.linearFunction
            }
            let values = [duration, milliseconds(transition.delay.milliseconds), timing]
            return zip(transitionParts, values).map { .init(name: name + "-" + $0, value: $1) }
        case .color, .shadow: preconditionFailure("colors and shadows switch with the theme")
        }
    }

    /// A length as written: `8px`, `1.5rem`; `0px` keeps its unit, so that it works inside `calc()`.
    static func length(_ dimension: TokenValue.Dimension) -> String {
        number(dimension.value) + dimension.unit.rawValue
    }

    static func pixels(_ dimension: TokenValue.Dimension) -> Double {
        dimension.unit == .rem ? dimension.value * remBase : dimension.value
    }

    static func milliseconds(_ value: Double) -> String { number(value) + "ms" }

    static func cubicBezier(_ curve: TokenValue.CubicBezier) -> String {
        "cubic-bezier(" + [curve.x1, curve.y1, curve.x2, curve.y2].map(number).joined(separator: ", ") + ")"
    }

    /// CSS's generic families and the system ones; any other family is quoted.
    static let genericFamilies: Set<String> = [
        "serif", "sans-serif", "monospace", "cursive", "fantasy", "math", "emoji", "fangsong", "system-ui", "ui-serif",
        "ui-sans-serif", "ui-monospace", "ui-rounded",
    ]
    /// The generic family every browser has, for a system family not every browser has (`ui-monospace` is Safari's
    /// only): it ends a stack that has none.
    static let fallbackFamilies = [
        "system-ui": "sans-serif", "ui-sans-serif": "sans-serif", "ui-rounded": "sans-serif", "ui-serif": "serif",
        "ui-monospace": "monospace",
    ]

    /// `"Onest", system-ui, sans-serif`: the families in order, a generic family every browser has at the end.
    static func fontStack(_ families: [String]) -> String {
        var names = families
        let everywhere: Set<String> = ["serif", "sans-serif", "monospace", "cursive", "fantasy"]
        if !names.contains(where: everywhere.contains) {
            names.append(fallbackFamilies[names.last ?? ""] ?? "sans-serif")
        }
        return names.map { name in
            if genericFamilies.contains(name) { return name }
            return "\"" + name.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
                + "\""
        }.joined(separator: ", ")
    }

    /// A number with at most 4 decimals, no trailing zeros: `0.4`, `1.0625`, `-0.01`.
    static func number(_ value: Double) -> String {
        DecimalFormat.fixed(value, decimals: 4, trimmingZeros: true)
    }

    // MARK: - The stylesheet

    static func stylesheet(_ model: WebTokenModel) -> String {
        let origin =
            "Generated from \(model.resolver) by `tools/westron generate`. Do not edit: change the tokens and generate "
            + "again (decisions/0010)."
        let purpose =
            "westron's semantic tokens as custom properties, --westron-<token path joined with dashes>, in the cascade "
            + "layer westron.tokens. Light and dark switch with color-scheme through light-dark(), high contrast with "
            + "prefers-contrast, and data-theme on any element sets one of the four themes for it and what it holds. "
            + "Sizes that differ by input are a fine pointer's, and a finger's under pointer: coarse; data-pointer "
            + "(fine or coarse) on any element sets one for it and what it holds, whatever the device's pointer. A "
            + "browser without light-dark() draws light, or the theme data-theme sets (platforms/web/README.md)."
        var out = ["/*"]
        out += AppleTokensSwift.wrap(origin, width: 116).map { " * " + $0 }
        out += [" *"] + AppleTokensSwift.wrap(purpose, width: 116).map { " * " + $0 } + [" */", ""]
        out.append("@layer \(layers.joined(separator: ", "));")
        out += ["", "@layer \(layers[0]) {"]
        out += block([":root"], [("color-scheme", "light dark")] + pairs(model.root), indent: 1)
        if !model.coarse.isEmpty {
            out += ["", "  \(coarsePointer) {"]
            out += block([":root"], pairs(model.coarse), indent: 2)
            out.append("  }")
            // After the media block, which they win over on <html> by order at one specificity; on an element inside,
            // each declares its values on itself, so the nearest data-pointer wins whatever is around it.
            out += [""] + block([pointer(pointers[0])], pairs(model.fine), indent: 1)
            out += [""] + block([pointer(pointers[1])], pairs(model.coarse), indent: 1)
        }
        if !model.highContrast.isEmpty {
            out += ["", "  \(moreContrast) {"]
            out += block([":root"], pairs(model.highContrast), indent: 2)
            out.append("  }")
            out += [""] + block([theme("light"), theme("dark")], pairs(model.standard), indent: 1)
            out += [""] + block([theme("light-hc"), theme("dark-hc")], pairs(model.highContrast), indent: 1)
        }
        out += [""] + block([theme("light"), theme("light-hc")], [("color-scheme", "light")], indent: 1)
        out += [""] + block([theme("dark"), theme("dark-hc")], [("color-scheme", "dark")], indent: 1)
        out += fallback(model)
        out.append("}")
        return out.joined(separator: "\n") + "\n"
    }

    /// For a browser without `light-dark()`, which would find every color that holds it invalid: each such color with
    /// one theme's value. The page is light, or light high contrast under `prefers-contrast: more`, and `data-theme`
    /// sets any of the four themes, each declaring every such color, so that themes nest as they do with `light-dark()`.
    static func fallback(_ model: WebTokenModel) -> [String] {
        guard !model.fallback[0].isEmpty else { return [] }
        let themes = WebTokenModel.themes
        var out = ["", "  \(withoutLightDark) {"]
        out += block([":root"], [("color-scheme", "light")] + pairs(model.fallback[0]), indent: 2)
        let changed = Set(model.highContrast.map(\.name))
        let highContrast = model.fallback[2].filter { changed.contains($0.name) }
        if !highContrast.isEmpty {
            out += ["", "    \(moreContrast) {"]
            out += block([":root"], pairs(highContrast), indent: 3)
            out.append("    }")
        }
        for (index, name) in themes.enumerated() {
            let scheme = name.hasPrefix("dark") ? "dark" : "light"
            out += [""] + block([theme(name)], [("color-scheme", scheme)] + pairs(model.fallback[index]), indent: 2)
        }
        out.append("  }")
        return out
    }

    static func theme(_ name: String) -> String { "[data-theme=\"\(name)\"]" }

    static func pointer(_ name: String) -> String { "[data-pointer=\"\(name)\"]" }

    static func pairs(_ declarations: [WebTokenModel.Declaration]) -> [(String, String)] {
        declarations.map { ($0.name, $0.value) }
    }

    /// A rule: its selectors one a line, then a declaration a line.
    static func block(_ selectors: [String], _ declarations: [(String, String)], indent: Int) -> [String] {
        let pad = String(repeating: "  ", count: indent)
        var lines = selectors.enumerated().map { index, selector in
            pad + selector + (index == selectors.count - 1 ? " {" : ",")
        }
        lines += declarations.map { "\(pad)  \($0.0): \($0.1);" }
        lines.append(pad + "}")
        return lines
    }
}
