import Foundation
import Testing

@testable import WestronTools

@Suite("Web token generator")
struct WebTokensTests {
    @Test("is registered after the Apple generators and writes platforms/web/generated/tokens.css")
    func registered() throws {
        #expect(Generate.generators.contains { $0.name == "tokens-web" })
        let file = try WebTokens.file(for: resolution(AppleFixture.files()))
        #expect(file.path == "platforms/web/generated/tokens.css")
        #expect(file.contents == Self.stylesheet)
    }

    @Test("is deterministic: two runs give the same bytes")
    func deterministic() throws {
        #expect(try WebFixture.css() == WebFixture.css())
        let real = try Resolution(resolverFile: repositoryRoot.appendingPathComponent(TokenCheck.defaultResolver).path)
        #expect(try WebTokens.file(for: real) == WebTokens.file(for: real))
    }

    @Test("names a property --westron- and the token's path joined with dashes; a typography or motion token per part")
    func naming() throws {
        #expect(try WebTokenModel.propertyName("color.text.secondary") == "--westron-color-text-secondary")
        #expect(try WebTokenModel.propertyName("space.100") == "--westron-space-100")
        #expect(throws: WebTokenModel.Problem.self) { try WebTokenModel.propertyName(TokenPath(["space", "a b"])) }
        let css = try WebFixture.css()
        for part in ["font-family", "font-size", "font-weight", "line-height", "letter-spacing"] {
            #expect(css.contains("--westron-typography-label-\(part): "))
        }
        for part in ["duration", "delay", "timing-function"] {
            #expect(css.contains("--westron-motion-row-leave-\(part): "))
        }
        #expect(!css.contains("ink") && !css.contains("paper") && !css.contains("easing"), "primitives stay out")
    }

    @Test("two tokens whose names join to one property fail")
    func collision() {
        let semantic = AppleFixture.semantic.replacingOccurrences(
            of: #""space": { "$type": "dimension", "100": { "$value": { "value": 8, "unit": "px" } } },"#,
            with: #"""
                "space": {
                  "$type": "dimension",
                  "100": { "$value": { "value": 8, "unit": "px" } },
                  "page": { "narrow": { "$value": { "value": 20, "unit": "px" } } },
                  "page-narrow": { "$value": { "value": 20, "unit": "px" } }
                },
                """#)
        #expect(semantic != AppleFixture.semantic)
        #expect(
            WebFixture.problems(["semantic.tokens.json": semantic]) == [
                "two tokens have the custom property --westron-space-page-narrow; rename one"
            ])
    }

    @Test("everything is in the layer westron.tokens, after one statement that orders westron's layers")
    func layers() throws {
        let sheet = Stylesheet(try WebFixture.css())
        #expect(sheet.statements == ["@layer westron.tokens, westron.base, westron.components;"])
        #expect(!sheet.rules.isEmpty)
        #expect(sheet.rules.allSatisfy { $0.context.first == "@layer westron.tokens" })
    }

    @Test("light and dark: color-scheme on :root, a color that differs as light-dark(), one that does not as it is")
    func lightDark() throws {
        let sheet = Stylesheet(try WebFixture.css())
        let root = try #require(sheet.rules.first)
        #expect(root.selectors == [":root"])
        #expect(root.declarations.first?.name == "color-scheme" && root.declarations.first?.value == "light dark")
        let light = sheet.values(theme: nil, dark: false, moreContrast: false)
        let dark = sheet.values(theme: nil, dark: true, moreContrast: false)
        #expect(light["--westron-color-text-primary"] == "#1F1D1A")
        #expect(dark["--westron-color-text-primary"] == "#FFFFFF")
        #expect(light["--westron-color-category-blue-on-fill"] == "#FFFFFF")
        #expect(dark["--westron-color-category-blue-on-fill"] == "#FFFFFF")
    }

    @Test("high contrast: prefers-contrast re-declares what changes; data-theme sets a theme over both media features")
    func highContrast() throws {
        let sheet = Stylesheet(try WebFixture.css())
        let name = "--westron-color-text-primary"
        #expect(sheet.values(theme: nil, dark: false, moreContrast: true)[name] == "#000000")
        #expect(sheet.values(theme: nil, dark: true, moreContrast: true)[name] == "#FFFFFF")
        // The attribute wins over what the system prefers, in both directions.
        for (dark, more) in [(false, false), (true, false), (false, true), (true, true)] {
            #expect(sheet.values(theme: "light", dark: dark, moreContrast: more)[name] == "#1F1D1A")
            #expect(sheet.values(theme: "dark", dark: dark, moreContrast: more)[name] == "#FFFFFF")
            #expect(sheet.values(theme: "light-hc", dark: dark, moreContrast: more)[name] == "#000000")
            #expect(sheet.values(theme: "dark-hc", dark: dark, moreContrast: more)[name] == "#FFFFFF")
            #expect(sheet.values(theme: "light", dark: dark, moreContrast: more)["color-scheme"] == "light")
            #expect(sheet.values(theme: "dark-hc", dark: dark, moreContrast: more)["color-scheme"] == "dark")
        }
        // A theme re-declares every property high contrast changes, so an element inside another theme does not
        // inherit the outer one's values; nothing else is re-declared.
        let standard = try #require(
            sheet.rules.first { $0.selectors == ["[data-theme=\"light\"]", "[data-theme=\"dark\"]"] })
        let high = try #require(
            sheet.rules.first { $0.selectors == ["[data-theme=\"light-hc\"]", "[data-theme=\"dark-hc\"]"] })
        #expect(standard.declarations.map(\.name) == [name])
        #expect(high.declarations.map(\.name) == [name])
    }

    @Test("themes nest: an element takes the nearest data-theme, whatever its ancestors' themes and the system's")
    func nesting() throws {
        let sheet = Stylesheet(try WebFixture.css())
        let name = "--westron-color-text-primary"
        let expected = ["light": "#1F1D1A", "dark": "#FFFFFF", "light-hc": "#000000", "dark-hc": "#FFFFFF"]
        let surface = "--westron-color-category-blue-background"
        let surfaces = ["light": "rgb(0 0 255 / 0.15)", "dark": "rgb(0 0 204 / 0.24)"]
        for lightDark in [true, false] {
            for (dark, more) in [(false, false), (true, false), (false, true), (true, true)] {
                for outer in [nil] + WebTokenModel.themes {
                    for inner in WebTokenModel.themes {
                        for nested in [[outer, inner], [outer, inner, nil], [outer, nil, inner]] {
                            let values = sheet.values(
                                nested: nested, dark: dark, moreContrast: more, lightDark: lightDark)
                            let way = "\(nested) dark \(dark) more \(more) light-dark() \(lightDark)"
                            #expect(values[name] == expected[inner], "\(way)")
                            #expect(values[surface] == surfaces[inner.hasPrefix("dark") ? "dark" : "light"], "\(way)")
                        }
                    }
                }
            }
        }
    }

    @Test("without light-dark(): light, light high contrast under prefers-contrast, and data-theme's theme; no invalid")
    func withoutLightDark() throws {
        let sheet = Stylesheet(try WebFixture.css())
        let block = sheet.rules.filter { $0.context.contains(WebTokensCSS.withoutLightDark) }
        #expect(
            block.map(\.selectors) == [[":root"], [":root"]] + WebTokenModel.themes.map { [WebTokensCSS.theme($0)] })
        #expect(block.allSatisfy { rule in rule.declarations.allSatisfy { !$0.value.contains("light-dark(") } })
        for (dark, more) in [(false, false), (true, false), (false, true), (true, true)] {
            for theme in [nil] + WebTokenModel.themes {
                var without = sheet.values(theme: theme, dark: dark, moreContrast: more, lightDark: false)
                // A page without data-theme is light whatever the system prefers, its color-scheme too; data-theme
                // gives its theme.
                var with = sheet.values(theme: theme, dark: theme == nil ? false : dark, moreContrast: more)
                if theme == nil {
                    #expect(without.removeValue(forKey: "color-scheme") == "light")
                    #expect(with.removeValue(forKey: "color-scheme") == "light dark")
                }
                #expect(without == with, "\(theme ?? "none") dark \(dark) more \(more)")
                #expect(!without.values.contains("invalid"))
            }
        }
        #expect(sheet.values(theme: nil, dark: true, moreContrast: false, lightDark: false)["color-scheme"] == "light")
        // A color the same in every theme is plain already, and is not declared again.
        #expect(!block.contains { $0.declarations.contains { $0.name == "--westron-color-category-blue-on-fill" } })
    }

    @Test("a color is written as Apple stores it: 8-bit sRGB, rgb() when translucent, Display P3 outside sRGB")
    func colors() throws {
        let sheet = Stylesheet(try WebFixture.css())
        let light = sheet.values(theme: "light", dark: false, moreContrast: false)
        let dark = sheet.values(theme: "dark", dark: false, moreContrast: false)
        #expect(light["--westron-color-background-vivid"] == "color(display-p3 0 0.8 0.3)")
        #expect(dark["--westron-color-background-vivid"] == "color(display-p3 0.1 0.9 0.4)")
        #expect(light["--westron-color-category-blue-background"] == "rgb(0 0 255 / 0.15)")
        #expect(dark["--westron-color-category-blue-background"] == "rgb(0 0 204 / 0.24)")
    }

    @Test(
        "a shadow's layers pair by theme with light-dark() on each color; a theme without the layer draws transparent")
    func shadows() throws {
        let layer = WebTokensCSS.ShadowLayer(geometry: "0px 1px 2px 0px", color: "rgb(0 0 0 / 0.06)")
        let dark = WebTokensCSS.ShadowLayer(geometry: "0px 1px 2px 0px", color: "rgb(0 0 0 / 0.3)")
        #expect(
            try WebTokensCSS.lightDark(.shadow([layer]), .shadow([]), path: "shadow.raised")
                == "0px 1px 2px 0px light-dark(rgb(0 0 0 / 0.06), transparent)")
        #expect(
            try WebTokensCSS.lightDark(.shadow([layer]), .shadow([dark]), path: "shadow.raised")
                == "0px 1px 2px 0px light-dark(rgb(0 0 0 / 0.06), rgb(0 0 0 / 0.3))")
        #expect(
            try WebTokensCSS.lightDark(.shadow([layer]), .shadow([layer]), path: "shadow.raised")
                == "0px 1px 2px 0px rgb(0 0 0 / 0.06)")
        #expect(try WebTokensCSS.lightDark(.shadow([]), .shadow([]), path: "shadow.raised") == "0 0 transparent")
        let moved = WebTokensCSS.ShadowLayer(geometry: "0px 4px 8px 0px", color: "rgb(0 0 0 / 0.3)")
        let error = #expect(throws: WebTokenModel.Problem.self) {
            try WebTokensCSS.lightDark(.shadow([layer]), .shadow([moved]), path: "shadow.raised")
        }
        #expect(error?.description.contains("light-dark() switches only a layer's color") == true)
    }

    @Test(
        "typography in rem from a 16 px base, letter spacing in em of the size, font stacks ending in a generic family")
    func typography() {
        #expect(WebTokensCSS.fontStack(["Geist Mono", "ui-monospace"]) == #""Geist Mono", ui-monospace, monospace"#)
        #expect(WebTokensCSS.fontStack(["system-ui"]) == "system-ui, sans-serif")
        #expect(WebTokensCSS.fontStack(["Onest", "serif"]) == #""Onest", serif"#)
        let token = ResolvedToken.typography(size: 34, letterSpacing: -0.34)
        let values = try? WebTokensCSS.declarations(token, name: "--westron-typography-x").map(\.value)
        #expect(values == [#""Onest", system-ui, sans-serif"#, "2.125rem", "700", "1.206", "-0.01em"])
    }

    @Test("a value that differs by density, or by theme where it cannot, fails generation")
    func modes() {
        let compact = #"{ "space": { "$type": "dimension", "100": { "$value": { "value": 4, "unit": "px" } } } }"#
        let densityProblems = WebFixture.problems(["compact.tokens.json": compact])
        #expect(densityProblems.count == 1)
        #expect(densityProblems.first?.hasPrefix("space.100: differs between theme=light, density=regular") == true)
        #expect(
            densityProblems.first?.contains("values that differ by density are not generated for the web yet") == true)

        let lightOnly = AppleFixture.light.replacingOccurrences(
            of: #""color": {"#, with: #""opacity": { "$type": "number", "x": { "$value": 0.5 } }, "color": {"#)
        let darkOnly = AppleFixture.dark.replacingOccurrences(
            of: #""color": {"#, with: #""opacity": { "$type": "number", "x": { "$value": 0.6 } }, "color": {"#)
        #expect(
            WebFixture.problems(["light.tokens.json": lightOnly, "dark.tokens.json": darkOnly]) == [
                "opacity.x: differs between theme light and theme dark; on the web only colors and shadows switch with "
                    + "the theme"
            ])
    }

    /// The fixture's resolver with a file per platform context, and a `web` context when `web` is set.
    static func platformFiles(ios: String, macos: String, web: String? = nil, semantic: String = AppleFixture.semantic)
        -> [String: String]
    {
        let webContext = web == nil ? "" : #", "web": [{ "$ref": "web.tokens.json" }]"#
        let resolver = AppleFixture.resolver.replacingOccurrences(
            of: #""ios": [], "macos": [{ "$ref": "macos.tokens.json" }], "watchos": []"#,
            with: #""ios": [{ "$ref": "ios.tokens.json" }], "macos": [{ "$ref": "macos.tokens.json" }], "#
                + #""watchos": [{ "$ref": "ios.tokens.json" }]"# + webContext)
        var files = AppleFixture.files([
            "r.resolver.json": resolver, "ios.tokens.json": ios, "macos.tokens.json": macos,
            "semantic.tokens.json": semantic,
        ])
        if let web { files["web.tokens.json"] = web }
        return files
    }

    static func size(_ value: Int) -> String {
        #"{ "size": { "$type": "dimension", "control": { "$value": { "value": \#(value), "unit": "px" } } } }"#
    }

    @Test("a spring the web cannot draw, a bounce of 1 or -1, fails generation, naming the token")
    func unsupportedSprings() {
        for bounce in [1.0, -1.0] {
            let semantic = AppleFixture.semantic.replacingOccurrences(
                of: #""duration": 0.45, "bounce": 0 }"#,
                with: #""duration": 0.45, "bounce": \#(WebTokensCSS.number(bounce)) }"#)
            #expect(semantic != AppleFixture.semantic)
            let problems = WebFixture.problems(["semantic.tokens.json": semantic])
            let problem = SpringCurve(duration: 0.45, bounce: bounce).problem
            #expect(problem != nil)
            #expect(problems == ["motion.pop: dev.westron.spring: " + (problem ?? "")])
        }
    }

    @Test("platforms: without a web context, macOS's values for a fine pointer and iOS's under pointer: coarse")
    func platforms() throws {
        // A token no platform file sets but that takes a platform's value switches with the pointer too.
        let alias = AppleFixture.semantic.replacingOccurrences(
            of: #""stroke": {"#,
            with: #""inset": { "$type": "dimension", "control": { "$value": "{size.control}" } }, "stroke": {"#)
        let pointer = Stylesheet(
            try WebTokens.file(
                for: resolution(Self.platformFiles(ios: Self.size(36), macos: Self.size(32), semantic: alias))
            ).contents)
        let coarse = try #require(pointer.rules.first { $0.context.contains(WebTokensCSS.coarsePointer) })
        #expect(coarse.selectors == [":root"])
        #expect(coarse.declarations.map(\.name) == ["--westron-inset-control", "--westron-size-control"])
        for (more, lightDark) in [(false, true), (true, true), (false, false)] {
            let fine = pointer.values(theme: nil, dark: false, moreContrast: more, lightDark: lightDark)
            let finger = pointer.values(
                theme: "dark", dark: false, moreContrast: more, coarse: true, lightDark: lightDark)
            #expect(fine["--westron-size-control"] == "32px" && fine["--westron-inset-control"] == "32px")
            #expect(finger["--westron-size-control"] == "36px" && finger["--westron-inset-control"] == "36px")
        }

        // With a web context, the web's values alone.
        let web = try WebTokens.file(
            for: resolution(Self.platformFiles(ios: Self.size(36), macos: Self.size(32), web: Self.size(40))))
        #expect(web.contents.contains("    --westron-size-control: 40px;\n"))
        #expect(!web.contents.contains(WebTokensCSS.coarsePointer))

        // A color cannot switch with the pointer, and both pointers have the same tokens.
        let color =
            #"{ "color": { "$type": "color", "x": { "$value": { "colorSpace": "srgb", "components": [C, 0, 0] } } } }"#
        #expect(
            WebFixture.problems(
                Self.platformFiles(
                    ios: color.replacingOccurrences(of: "C", with: "1"),
                    macos: color.replacingOccurrences(of: "C", with: "0"))) == [
                    "color.x: differs between platform macos and platform ios; on the web only a value that keeps to "
                        + "every theme switches with the pointer"
                ])
        #expect(
            WebFixture.problems(Self.platformFiles(ios: "{}", macos: Self.size(32))) == [
                "size.control: not in platform ios; a fine pointer and a coarse one have the same tokens"
            ])
        let noPointers = AppleFixture.resolver.replacingOccurrences(of: #""ios": [], "#, with: "")
        #expect(noPointers != AppleFixture.resolver)
        #expect(
            WebFixture.problems(["r.resolver.json": noPointers]) == [
                "the `platform` modifier needs a context web, or macos for a fine pointer and ios for a coarse one"
            ])
    }

    @Test(
        "data-pointer sets a fine pointer's sizes or a finger's on any element, whatever the device's; the nearest wins"
    )
    func pointerAttribute() throws {
        let alias = AppleFixture.semantic.replacingOccurrences(
            of: #""stroke": {"#,
            with: #""inset": { "$type": "dimension", "control": { "$value": "{size.control}" } }, "stroke": {"#)
        let sheet = Stylesheet(
            try WebTokens.file(
                for: resolution(Self.platformFiles(ios: Self.size(36), macos: Self.size(32), semantic: alias))
            ).contents)
        // Two rules after the media block, each declaring every size that differs by input, nothing else.
        let selectors = sheet.rules.map(\.selectors)
        let media = try #require(sheet.rules.firstIndex { $0.context.contains(WebTokensCSS.coarsePointer) })
        let fineIndex = try #require(selectors.firstIndex(of: ["[data-pointer=\"fine\"]"]))
        let coarseIndex = try #require(selectors.firstIndex(of: ["[data-pointer=\"coarse\"]"]))
        #expect(media < fineIndex && fineIndex < coarseIndex)
        for index in [fineIndex, coarseIndex] {
            #expect(sheet.rules[index].context == ["@layer westron.tokens"])
            #expect(
                sheet.rules[index].declarations.map(\.name) == ["--westron-inset-control", "--westron-size-control"])
        }
        let size = ["fine": "32px", "coarse": "36px"]
        for coarse in [false, true] {
            for outer in [nil] + WebTokensCSS.pointers {
                for inner in [nil] + WebTokensCSS.pointers {
                    for pointers in [[outer, inner], [outer, nil, inner], [outer, inner, nil]] {
                        let values = sheet.values(
                            nested: pointers.map { _ in nil }, pointers: pointers, dark: false, moreContrast: false,
                            coarse: coarse)
                        let expected = size[inner ?? outer ?? (coarse ? "coarse" : "fine")]
                        let way = "\(pointers) coarse \(coarse)"
                        #expect(values["--westron-size-control"] == expected, "\(way)")
                        #expect(values["--westron-inset-control"] == expected, "\(way)")
                    }
                }
            }
        }
        // With a web context nothing differs by input, and no data-pointer rule is written.
        let web = try WebTokens.file(
            for: resolution(Self.platformFiles(ios: Self.size(36), macos: Self.size(32), web: Self.size(40))))
        #expect(!web.contents.contains("data-pointer=\""))
    }

    @Test("tokens/: every semantic token once in :root, its value in each of the eight ways a page can be themed")
    func repository() throws {
        let real = try Resolution(resolverFile: repositoryRoot.appendingPathComponent(TokenCheck.defaultResolver).path)
        let sheet = Stylesheet(try WebTokens.file(for: real).contents)
        let themes = ["light", "dark", "light-hc", "dark-hc"]
        let byTheme = try themes.map { theme in
            try real.resolve(["theme": theme, "platform": "macos"]).tokens.filter {
                !$0.source.contains("/primitive/")
            }
        }
        let light = byTheme[0]
        #expect(light.count > 100)

        // :root declares every semantic token, each part of a composite one, exactly once, and nothing else.
        var expected: [String] = ["color-scheme"]
        for token in light {
            let name = "--westron-" + token.path.names.joined(separator: "-")
            switch token.type {
            case .typography: expected += WebTokensCSS.typographyParts.map { name + "-" + $0 }
            case .transition: expected += WebTokensCSS.transitionParts.map { name + "-" + $0 }
            default: expected.append(name)
            }
        }
        let root = try #require(sheet.rules.first { $0.selectors == [":root"] && $0.context.count == 1 })
        #expect(root.declarations.map(\.name).sorted() == expected.sorted())
        #expect(Set(expected).count == expected.count)

        // A color or shadow that high contrast changes is declared once more in each of the three other blocks;
        // the rest in none of them.
        let changed = light.filter { token in
            byTheme[2].first { $0.path == token.path }?.value != token.value
                || byTheme[3].first { $0.path == token.path }?.value
                    != byTheme[1].first { $0.path == token.path }?.value
        }.map { "--westron-" + $0.path.names.joined(separator: "-") }
        #expect(!changed.isEmpty)
        let others = sheet.rules.filter {
            $0.declarations.first?.name != "color-scheme" && $0.context.count + $0.selectors.count > 2
                && !$0.context.contains(WebTokensCSS.coarsePointer)
                && !$0.context.contains(WebTokensCSS.withoutLightDark)
        }
        #expect(others.count == 3)
        for rule in others {
            #expect(rule.declarations.map(\.name) == changed, "\(rule.selectors)")
        }

        // What an element sees in each theme is the theme's resolved value: a color as its 8-bit hex, a shadow as its
        // layers that draw.
        let ways: [(theme: String?, dark: Bool, more: Bool, index: Int)] = [
            ("light", true, true, 0), ("dark", false, true, 1), ("light-hc", true, false, 2),
            ("dark-hc", false, false, 3),
            (nil, false, false, 0), (nil, true, false, 1), (nil, false, true, 2), (nil, true, true, 3),
        ]
        for way in ways {
            let values = sheet.values(theme: way.theme, dark: way.dark, moreContrast: way.more)
            for token in byTheme[way.index] {
                let name = "--westron-" + token.path.names.joined(separator: "-")
                switch token.value {
                case .color(let color):
                    #expect(values[name] == Self.css(color), "\(name) in \(way)")
                case .shadow(let layers):
                    let drawn = layers.filter { $0.color.alpha > 0 }.map { layer in
                        [layer.offsetX, layer.offsetY, layer.blur, layer.spread].map { Self.number($0.value) + "px" }
                            .joined(separator: " ") + " " + Self.css(layer.color)
                    }
                    let written = Stylesheet.topLevelItems(try #require(values[name])).filter {
                        !$0.hasSuffix(" transparent")
                    }
                    #expect(written == drawn, "\(name) in \(way)")
                default: continue
                }
            }
        }
        // Without light-dark(), a page is light, or light high contrast; data-theme gives every theme.
        for way in ways {
            let values = sheet.values(theme: way.theme, dark: way.dark, moreContrast: way.more, lightDark: false)
            let index = way.theme == nil ? (way.more ? 2 : 0) : way.index
            for token in byTheme[index] {
                let name = "--westron-" + token.path.names.joined(separator: "-")
                guard case .color(let color) = token.value else { continue }
                #expect(values[name] == Self.css(color), "\(name) in \(way) without light-dark()")
            }
            #expect(!values.values.contains("invalid"), "\(way) without light-dark()")
        }

        // A coarse pointer takes iOS's value of what differs from macOS's: the control sizes and the smallest target.
        let ios = try real.resolve(["theme": "light", "platform": "ios"]).tokens.filter {
            !$0.source.contains("/primitive/")
        }
        let differing = ios.filter { token in light.first { $0.path == token.path }?.value != token.value }
        #expect(!differing.isEmpty)
        #expect(differing.allSatisfy { $0.path.names.first == "size" })
        let coarse = try #require(sheet.rules.first { $0.context.contains(WebTokensCSS.coarsePointer) })
        #expect(
            coarse.declarations.map(\.name) == differing.map { "--westron-" + $0.path.names.joined(separator: "-") })
        let finger = sheet.values(theme: nil, dark: false, moreContrast: false, coarse: true)
        for token in differing {
            guard case .dimension(let dimension) = token.value else { continue }
            #expect(
                finger["--westron-" + token.path.names.joined(separator: "-")] == Self.number(dimension.value) + "px")
        }
        // data-pointer gives either input's sizes whatever the device's: a finger's on a Mac, a mouse's on a phone.
        let fineRule = try #require(sheet.rules.first { $0.selectors == ["[data-pointer=\"fine\"]"] })
        #expect(fineRule.declarations.map(\.name) == coarse.declarations.map(\.name))
        let mouse = sheet.values(theme: nil, dark: false, moreContrast: false)
        let pointedCoarse = sheet.values(nested: [nil], pointers: ["coarse"], dark: false, moreContrast: false)
        let pointedFine = sheet.values(
            nested: [nil], pointers: ["fine"], dark: false, moreContrast: false, coarse: true)
        for declaration in coarse.declarations {
            #expect(pointedCoarse[declaration.name] == finger[declaration.name], "\(declaration.name)")
            #expect(pointedFine[declaration.name] == mouse[declaration.name], "\(declaration.name)")
        }

        let shadow = sheet.values(theme: "dark", dark: false, moreContrast: false)["--westron-shadow-overlay"]
        #expect(shadow == "0px 4px 12px 0px rgb(0 0 0 / 0.24), 0px 12px 32px 0px rgb(0 0 0 / 0.36)")
    }

    /// A color from its hex fallback, independent of the generator's conversion: `#RRGGBB`, or `rgb()` with alpha.
    static func css(_ color: TokenValue.Color) -> String {
        let hex = color.hex!.uppercased()
        guard color.alpha < 1 else { return hex }
        let bytes = try! RGB(hex: hex).bytes
        return "rgb(\(bytes.red) \(bytes.green) \(bytes.blue) / \(number(color.alpha)))"
    }

    static func number(_ value: Double) -> String { DecimalFormat.fixed(value, decimals: 4, trimmingZeros: true) }

    /// The fixture's stylesheet.
    static let stylesheet = """
        /*
         * Generated from r.resolver.json by `tools/westron generate`. Do not edit: change the tokens and generate again
         * (decisions/0010).
         *
         * westron's semantic tokens as custom properties, --westron-<token path joined with dashes>, in the cascade layer
         * westron.tokens. Light and dark switch with color-scheme through light-dark(), high contrast with prefers-contrast,
         * and data-theme on any element sets one of the four themes for it and what it holds. Sizes that differ by input are a
         * fine pointer's, and a finger's under pointer: coarse; data-pointer (fine or coarse) on any element sets one for it
         * and what it holds, whatever the device's pointer. A browser without light-dark() draws light, or the theme
         * data-theme sets (platforms/web/README.md).
         */

        @layer westron.tokens, westron.base, westron.components;

        @layer westron.tokens {
          :root {
            color-scheme: light dark;
            --westron-color-text-primary: light-dark(#1F1D1A, #FFFFFF);
            --westron-color-background-vivid: light-dark(color(display-p3 0 0.8 0.3), color(display-p3 0.1 0.9 0.4));
            --westron-color-category-blue-background: light-dark(rgb(0 0 255 / 0.15), rgb(0 0 204 / 0.24));
            --westron-color-category-blue-on-fill: #FFFFFF;
            --westron-color-category-light-green-background: light-dark(rgb(0 153 0 / 0.15), rgb(0 204 0 / 0.24));
            --westron-color-category-light-green-on-fill: #1F1D1A;
            --westron-motion-pop-duration: 662ms;
            --westron-motion-pop-delay: 0ms;
            --westron-motion-pop-timing-function: \(SpringCurve(duration: 0.45, bounce: 0).linearFunction);
            --westron-motion-row-leave-duration: 320ms;
            --westron-motion-row-leave-delay: 700ms;
            --westron-motion-row-leave-timing-function: cubic-bezier(0.42, 0, 1, 1);
            --westron-shadow-raised: 0px 5px 24px 0px rgb(0 0 0 / 0.12);
            --westron-space-100: 8px;
            --westron-stroke-thin: 1px;
            --westron-typography-heading-large-font-family: "Onest", system-ui, sans-serif;
            --westron-typography-heading-large-font-size: 2.125rem;
            --westron-typography-heading-large-font-weight: 700;
            --westron-typography-heading-large-line-height: 1.206;
            --westron-typography-heading-large-letter-spacing: 0em;
            --westron-typography-label-font-family: system-ui, sans-serif;
            --westron-typography-label-font-size: 1.0625rem;
            --westron-typography-label-font-weight: 400;
            --westron-typography-label-line-height: 1.294;
            --westron-typography-label-letter-spacing: 0em;
          }

          @media (prefers-contrast: more) {
            :root {
              --westron-color-text-primary: light-dark(#000000, #FFFFFF);
            }
          }

          [data-theme="light"],
          [data-theme="dark"] {
            --westron-color-text-primary: light-dark(#1F1D1A, #FFFFFF);
          }

          [data-theme="light-hc"],
          [data-theme="dark-hc"] {
            --westron-color-text-primary: light-dark(#000000, #FFFFFF);
          }

          [data-theme="light"],
          [data-theme="light-hc"] {
            color-scheme: light;
          }

          [data-theme="dark"],
          [data-theme="dark-hc"] {
            color-scheme: dark;
          }

          @supports not (color: light-dark(#000, #fff)) {
            :root {
              color-scheme: light;
              --westron-color-text-primary: #1F1D1A;
              --westron-color-background-vivid: color(display-p3 0 0.8 0.3);
              --westron-color-category-blue-background: rgb(0 0 255 / 0.15);
              --westron-color-category-light-green-background: rgb(0 153 0 / 0.15);
            }

            @media (prefers-contrast: more) {
              :root {
                --westron-color-text-primary: #000000;
              }
            }

            [data-theme="light"] {
              color-scheme: light;
              --westron-color-text-primary: #1F1D1A;
              --westron-color-background-vivid: color(display-p3 0 0.8 0.3);
              --westron-color-category-blue-background: rgb(0 0 255 / 0.15);
              --westron-color-category-light-green-background: rgb(0 153 0 / 0.15);
            }

            [data-theme="dark"] {
              color-scheme: dark;
              --westron-color-text-primary: #FFFFFF;
              --westron-color-background-vivid: color(display-p3 0.1 0.9 0.4);
              --westron-color-category-blue-background: rgb(0 0 204 / 0.24);
              --westron-color-category-light-green-background: rgb(0 204 0 / 0.24);
            }

            [data-theme="light-hc"] {
              color-scheme: light;
              --westron-color-text-primary: #000000;
              --westron-color-background-vivid: color(display-p3 0 0.8 0.3);
              --westron-color-category-blue-background: rgb(0 0 255 / 0.15);
              --westron-color-category-light-green-background: rgb(0 153 0 / 0.15);
            }

            [data-theme="dark-hc"] {
              color-scheme: dark;
              --westron-color-text-primary: #FFFFFF;
              --westron-color-background-vivid: color(display-p3 0.1 0.9 0.4);
              --westron-color-category-blue-background: rgb(0 0 204 / 0.24);
              --westron-color-category-light-green-background: rgb(0 204 0 / 0.24);
            }
          }
        }

        """
}

@Suite("Spring curve")
struct SpringCurveTests {
    /// The springs of tokens/semantic/motion.tokens.json and two more, a stiff and a loose one.
    static let springs: [(Double, Double)] = [
        (0.15, 0), (0.25, 0.1), (0.35, 0.2), (0.35, 0.15), (0.5, 0.1), (0.2, 0.5), (0.4, -0.3),
    ]

    @Test("starts at rest at 0 and ends at 1; without bounce it never passes the target, with bounce it does")
    func shape() {
        for (duration, bounce) in Self.springs {
            let curve = SpringCurve(duration: duration, bounce: bounce)
            let samples = curve.samples
            #expect(samples.first == 0 && samples.last == 1)
            #expect(samples.count >= SpringCurve.minimumSegments + 1)
            let overshoots = samples.contains { $0 > 1 }
            #expect(overshoots == (bounce > 0), "\(duration), \(bounce)")
            if bounce <= 0 { #expect(zip(samples, samples.dropFirst()).allSatisfy { $0 <= $1 }) }
        }
        // A bounce of 0.2 overshoots by e^(−πζ/√(1−ζ²)) with ζ = 0.8: about 1.5 %.
        let peak = (0...1000).map { SpringCurve(duration: 0.35, bounce: 0.2).position(at: Double($0) / 1000) }.max()!
        #expect(abs(peak - 1 - exp(-Double.pi * 0.8 / 0.6)) < 0.0005)
    }

    @Test("lasts until it settles within 0.1 % of the target, longer than its perceptual duration")
    func settling() {
        for (duration, bounce) in Self.springs {
            let curve = SpringCurve(duration: duration, bounce: bounce)
            let total = curve.settlingMilliseconds
            #expect(Double(total) > duration * 1000)
            #expect(abs(1 - curve.position(at: Double(total - 1) / 1000)) > SpringCurve.epsilon)
            for millisecond in total...(total + 2000) {
                #expect(abs(1 - curve.position(at: Double(millisecond) / 1000)) <= SpringCurve.epsilon)
            }
        }
        // Critically damped, 1 − e^(−x)(1 + x) reaches 0.999 at x ≈ 9.2335, x = 2πt / 0.15.
        #expect(SpringCurve(duration: 0.15, bounce: 0).settlingMilliseconds == 221)
    }

    @Test("a bounce of 1 or -1, or a spring that does not settle within 600 s, is a problem; the others are not")
    func ends() {
        for (duration, bounce) in Self.springs {
            #expect(SpringCurve(duration: duration, bounce: bounce).problem == nil, "\(duration), \(bounce)")
        }
        #expect(
            SpringCurve(duration: 0.3, bounce: 1).problem
                == "a spring of duration 0.3 s and bounce 1 is undamped and never settles; the web draws a spring as a "
                + "linear() easing over the time it takes to settle, so its bounce must be below 1")
        #expect(
            SpringCurve(duration: 0.3, bounce: -1).problem
                == "a spring of duration 0.3 s and bounce -1 has an infinite damping ratio and never moves; the web "
                + "draws a spring as a linear() easing over the time it takes to settle, so its bounce must be above -1"
        )
        // Just inside the ends the maths holds, but the spring takes hours to settle: with ζ = 10⁻⁴ the envelope
        // decays over ln(1000) / ζω ≈ 11,000 s, and with ζ = 10⁴ the spring creeps at about ω / 2ζ, ≈ 22,000 s.
        for bounce in [0.9999, -0.9999] {
            let curve = SpringCurve(duration: 1, bounce: bounce)
            #expect(curve.settling == nil)
            #expect(
                curve.problem
                    == "a spring of duration 1 s and bounce \(bounce) does not settle within 0.1 % of its target in "
                    + "600 s; the web draws a spring as a linear() easing over the time it takes to settle")
            #expect((0...1000).allSatisfy { curve.position(at: Double($0)).isFinite })
        }
    }

    @Test("an overdamped spring is the closed form, and stays finite however large its damping ratio")
    func overdamped() {
        // ζ = 1 / 0.7: the textbook form, 1 − e^(−ζωt)(cosh(at) + ζω/a·sinh(at)) with a = ω√(ζ² − 1).
        let curve = SpringCurve(duration: 0.4, bounce: -0.3)
        let zeta = 1 / 0.7
        let omega = 2 * Double.pi / 0.4
        let rate = omega * (zeta * zeta - 1).squareRoot()
        for millisecond in stride(from: 0, through: 2000, by: 7) {
            let time = Double(millisecond) / 1000
            let expected =
                1 - exp(-zeta * omega * time) * (cosh(rate * time) + zeta * omega / rate * sinh(rate * time))
            #expect(abs(curve.position(at: time) - expected) < 1e-12)
        }
        // ζ = 100: the textbook form gives NaN once cosh overflows; this one creeps up to the target.
        let stiff = SpringCurve(duration: 0.1, bounce: -0.99)
        let positions = (0...20_000).map { stiff.position(at: Double($0) / 1000) }
        #expect(positions.allSatisfy { $0.isFinite && $0 >= 0 && $0 < 1 })
        #expect(zip(positions, positions.dropFirst()).allSatisfy { $0 <= $1 })
        #expect(stiff.problem == nil)
    }

    @Test("the linear() easing stays within 1 % of the spring at every millisecond; the token springs take 41 points")
    func accuracy() {
        for (duration, bounce) in Self.springs {
            let curve = SpringCurve(duration: duration, bounce: bounce)
            let points = curve.linearFunction.dropFirst("linear(".count).dropLast().split(separator: ", ").map {
                Double($0)!
            }
            let total = Double(curve.settlingMilliseconds)
            var worst = 0.0
            for millisecond in 0...Int(total) {
                let progress = Double(millisecond) / total * Double(points.count - 1)
                let index = min(Int(progress), points.count - 2)
                let fraction = progress - Double(index)
                let eased = points[index] + (points[index + 1] - points[index]) * fraction
                worst = max(worst, abs(eased - curve.position(at: Double(millisecond) / 1000)))
            }
            #expect(worst < 0.0101, "\(duration), \(bounce): \(worst)")
            if duration != 0.2 && duration != 0.4 { #expect(points.count == SpringCurve.minimumSegments + 1) }
        }
    }
}

extension ResolvedToken {
    /// A heading in Onest at a size, for the typography tests.
    static func typography(size: Double, letterSpacing: Double) -> ResolvedToken {
        let value = TokenValue.Typography(
            fontFamily: ["Onest", "system-ui"], fontSize: .init(size, .px), fontWeight: .init(700),
            letterSpacing: .init(letterSpacing, .px), lineHeight: 1.206)
        return ResolvedToken(
            path: "typography.x", type: .typography, value: .typography(value), source: "t.tokens.json")
    }
}
