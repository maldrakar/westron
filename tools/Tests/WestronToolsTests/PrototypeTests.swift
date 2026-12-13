import Foundation
import Testing

@testable import WestronTools

private func path(_ relative: String) -> String { repositoryRoot.appendingPathComponent(relative).path }

/// The repository's contracts, web library, icons, tokens and patterns, which prototypes are checked against.
private let references = try! PrototypeCheck.references(
    contractsDirectory: path(ContractCheck.defaultDirectory), schemaFile: path(ContractSchema.defaultFile),
    resolverFile: path(TokenCheck.defaultResolver), iconsFile: path(IconRegistry.defaultFile),
    glyphDirectory: path(WebIcons.defaultGlyphDirectory), patternsDirectory: path(PatternCheck.defaultDirectory),
    webDirectory: path(WebLibrary.defaultWebDirectory))

private let exampleSource = PrototypeCheck.examplesDirectory + "/lists-empty.html"
private let example = try! String(contentsOfFile: path(exampleSource), encoding: .utf8)

private func check(_ text: String) -> PrototypeCheck.Report {
    PrototypeCheck.check(text, source: exampleSource, references: references)
}

/// The messages of a prototype's problems.
private func problems(_ text: String) -> [String] { check(text).problems.map(\.message) }

/// The references as if ListRow were not on the web yet: every contract is on the web since #42, and a gap that names
/// a contract the web does not draw is still the format's for the next one.
private let offWeb: PrototypeCheck.References = {
    var copy = references
    copy.web.remove("list-row")
    return copy
}()

private func checkOffWeb(_ text: String) -> PrototypeCheck.Report {
    PrototypeCheck.check(text, source: exampleSource, references: offWeb)
}

private func problemsOffWeb(_ text: String) -> [String] { checkOffWeb(text).problems.map(\.message) }

/// A small valid page; tests put markup and CSS into it.
private func page(_ body: String, style: String = "") -> String {
    """
    <!doctype html>
    <html lang="en" data-theme="light">
    <head>
      <title>A page</title>
      <link rel="stylesheet" href="westron/westron.css">
      <style>\(style)</style>
    </head>
    <body>
      <main data-westron-screen="Home">
    \(body)
      </main>
    </body>
    </html>
    """
}

private let button = """
    <button type="button" class="westron-button" data-variant="primary"><span class="westron-button__label">Save</span></button>
    """

/// A stand-in for a contract's component the web library does not draw yet.
private let rowGap = """
    <div data-westron-gap="list-row: not on the web yet">ListRow · Not a westron component yet</div>
    """

@Suite("Prototypes: the handoff format (#273)")
struct PrototypeTests {
    @Test("every worked example passes, and its committed brief is what describe prints")
    func examples() throws {
        let files = try PrototypeCheck.files(in: path(PrototypeCheck.examplesDirectory))
        #expect(!files.isEmpty)
        for file in files {
            let source = PrototypeCheck.examplesDirectory + "/" + URL(fileURLWithPath: file).lastPathComponent
            let report = PrototypeCheck.check(
                try String(contentsOfFile: file, encoding: .utf8), source: source, references: references)
            #expect(report.problems.isEmpty, "\(report.problems)")
            let briefFile = String(file.dropLast(PrototypeCheck.fileSuffix.count)) + PrototypeCheck.briefSuffix
            let committed = try String(contentsOfFile: briefFile, encoding: .utf8)
            #expect(
                report.brief == committed,
                "run tools/westron prototype describe \(source) > \(briefFile.dropFirst(repositoryRoot.path.count + 1))"
            )
        }
    }

    @Test("the example's brief names Button's option in SwiftUI's spelling, the tile and the questions")
    func brief() throws {
        let brief = try #require(check(example).brief)
        #expect(brief.contains("in SwiftUI: `.buttonStyle(.primary, size: .m)`"))
        #expect(brief.contains("`variant`: `primary` → `.buttonStyle(.primary)`"))
        #expect(brief.contains("Drawn in: light, dark."))
        // The empty state's tile is IconTile, in the text role around it; the example has no gap.
        #expect(brief.contains("IconTile (`westron-icon-tile`, card `components/icon-tile.md`)"))
        #expect(brief.contains("text role `heading.large` → `.textRole(.heading.large)`"))
        #expect(!brief.contains("gap “"))
        // The device the page draws each screen in is not the screen's: no radius on its root.
        #expect(!brief.contains("radius.sheet"))
        #expect(brief.contains("system `toolbar`, the platform's own container: the prototype draws a stand-in"))
        #expect(brief.contains("system `search`, the platform's own container: the prototype draws a stand-in"))
        #expect(brief.contains("system `menu`, the platform's own container: the prototype draws a stand-in"))
        #expect(brief.contains("Icon (`westron-icon`, card `components/icon.md`), `Icon(.ellipsis)`"))
        #expect(brief.contains("Icon (`westron-icon`, card `components/icon.md`), `Icon(.magnifier)`"))
        #expect(brief.contains("Icon (`westron-icon`, card `components/icon.md`), `Icon(.plus)`"))
        #expect(brief.contains("text role `heading.medium` → `.textRole(.heading.medium)`"))
        #expect(brief.contains("pattern `empty-state`, `patterns/empty-state.md`"))
        #expect(brief.contains("opens “New list”"))
        #expect(brief.contains("`min-height: 36rem`, a raw value"))
        #expect(check(example).warnings.count == 1)
    }

    @Test("an option's value the contract does not allow is a problem")
    func unknownOptionValue() {
        let broken = example.replacingOccurrences(of: #"data-variant="primary""#, with: #"data-variant="loud""#)
        #expect(
            problems(broken).contains {
                $0.contains(#"data-variant="loud" on westron-button is not a value of its option variant"#)
            })
        #expect(check(broken).brief == nil)
    }

    @Test("a raw color is a problem; with the marker it is a question")
    func rawColour() {
        let broken = example.replacingOccurrences(
            of: "background: var(--westron-color-background-canvas);", with: "background: #f4f4f8;")
        #expect(problems(broken).contains { $0.contains("a raw value in `background: #f4f4f8`: `#f4f4f8`") })
        let marked = example.replacingOccurrences(
            of: "background: var(--westron-color-background-canvas);",
            with: "background: #f4f4f8; /* westron-lint: allow a probe */")
        #expect(problems(marked).isEmpty)
        #expect(check(marked).brief?.contains("`background: #f4f4f8`, a raw value: a probe") == true)
        let unreasoned = example.replacingOccurrences(
            of: "background: var(--westron-color-background-canvas);",
            with: "background: #f4f4f8; /* westron-lint: allow */")
        #expect(problems(unreasoned).contains { $0.contains("marker with no reason") })
    }

    @Test("a stand-in that says what it is without data-westron-gap is a problem, and a gap that does not say it")
    func missingGapMarker() throws {
        #expect(problemsOffWeb(page(rowGap)).isEmpty)
        // A gap that names a contract names its card, never a call: it is built with the component from its card.
        let brief = try #require(checkOffWeb(page(rowGap)).brief)
        #expect(brief.contains("gap “list-row: not on the web yet”: ListRow, card `components/list-row.md`"))
        #expect(brief.contains("ListRow is westron's, missing only on the web: build it with ListRow from its card"))
        #expect(!brief.contains("ListRow("))
        let unmarked = rowGap.replacingOccurrences(of: #" data-westron-gap="list-row: not on the web yet""#, with: "")
        #expect(
            problemsOffWeb(page(unmarked)).contains {
                $0.contains("neither it nor an element around it carries data-westron-gap")
            })
        let silent = rowGap.replacingOccurrences(of: "ListRow · Not a westron component yet", with: "ListRow")
        #expect(
            problemsOffWeb(page(silent)).contains {
                $0.contains("does not say, visibly, “Not a westron component yet”")
            })
        // A gap that names a component the web library draws is refused: the component is written instead.
        let drawn = rowGap.replacingOccurrences(of: "list-row:", with: "icon-tile:")
        #expect(
            problemsOffWeb(page(drawn)).contains {
                $0.contains("names IconTile, which the web library draws: write westron-icon-tile")
            })
        #expect(
            problems(page(rowGap)).contains {
                $0.contains("names ListRow, which the web library draws: write westron-list-row")
            })
    }

    @Test("data-category is a list color, and the brief gives a tile's in Apple's spelling")
    func listColor() throws {
        let tile = #"<span class="westron-icon-tile" data-glyph="folder" aria-hidden="true"></span>"#
        #expect(references.categories.map(\.name) == WebMatrixCell.categories)
        #expect(
            problems(page(#"<ul data-category="mauve"><li>\#(tile)</li></ul>"#)).contains {
                $0.contains(#"data-category="mauve" is not a list color; they are blue, sky, teal"#)
            })
        let around = check(page(#"<ul data-category="teal"><li>\#(tile) Work</li></ul>"#))
        #expect(around.problems.isEmpty, "\(around.problems)")
        #expect(
            try #require(around.brief).contains(
                "the list's color `teal`, data-category on an element around it → `.category(.teal)` on that element"))
        let own = check(
            page(
                #"<ul data-category="teal"><li>"#
                    + tile.replacingOccurrences(of: "<span ", with: #"<span data-category="amber" "#) + "</li></ul>"))
        #expect(own.problems.isEmpty, "\(own.problems)")
        #expect(
            try #require(own.brief).contains("the list's color `amber`, data-category on it → `.category(.amber)`"))
    }

    @Test("a component not on the web, an unknown class, option or part is a problem")
    func components() {
        #expect(problems(page(button)).isEmpty)
        #expect(
            problemsOffWeb(page(#"<div class="westron-list-row">Work</div>"#)).contains {
                $0.contains("ListRow is not on the web yet")
            })
        let tile = #"<span class="westron-icon-tile" data-glyph="tray" aria-hidden="true"></span>"#
        #expect(problems(page(tile)).isEmpty)
        #expect(
            problems(page(#"<div class="westron-card">x</div>"#)).contains {
                $0.contains("no contract has the id card")
            })
        #expect(
            problems(page(button.replacingOccurrences(of: "data-variant", with: "data-tone"))).contains {
                $0.contains("data-tone is not an option of button")
            })
        #expect(
            problems(page(button.replacingOccurrences(of: #" data-variant="primary""#, with: ""))).contains {
                $0.contains("has no data-variant: it is required")
            })
        #expect(
            problems(page(button.replacingOccurrences(of: "westron-button__label", with: "westron-button__badge")))
                .contains { $0.contains("badge is neither a slot of button") })
        #expect(
            problems(page(#"<span class="westron-icon" data-glyph="unicorn" aria-hidden="true"></span>"#)).contains {
                $0.contains(#"data-glyph="unicorn" is not a name of the icon registry"#)
            })
        #expect(
            problems(page(button.replacingOccurrences(of: ">Save<", with: "><"))).contains {
                $0.contains("its contract requires a label")
            })
        #expect(problems(page(#"<h2 class="westron-text" data-role="heading.medium">Lists</h2>"#)).isEmpty)
        #expect(
            problems(page(#"<p class="westron-text" data-role="heading.huge">Lists</p>"#)).contains {
                $0.contains(#"data-role="heading.huge" on westron-text is not a token of typography"#)
            })
        #expect(
            problems(page(#"<p class="westron-text">Lists</p>"#)).contains {
                $0.contains("westron-text has no data-role: it is required, a token of typography")
            })
    }

    @Test("the brief spells Text's role as its call and Icon's scale as the system's modifier")
    func ownSpellings() throws {
        let report = check(
            page(
                #"<h2 class="westron-text" data-role="heading.medium">Lists</h2>"#
                    + #"<span class="westron-icon" data-glyph="sun" data-scale="small" role="img" aria-label="Today"></span>"#
            ))
        #expect(report.problems.isEmpty)
        let brief = try #require(report.brief)
        #expect(brief.contains("`.textRole(.heading.medium)`"))
        #expect(brief.contains("`.imageScale(.small)`"))
        #expect(!brief.contains("Icon(scale:"))
    }

    @Test("a constraint the contract makes an error is a problem")
    func constraints() {
        let floating = button.replacingOccurrences(
            of: #"data-variant="primary""#, with: #"data-variant="tertiary" data-floating"#)
        #expect(
            problems(page(floating)).contains { $0.contains("floating true requires variant primary or secondary") })
        // A labelled rule is a horizontal separator: its constraint refuses either attribute on it.
        let labelled = #"<h2 class="westron-rule"><span class="westron-rule__label">Work</span></h2>"#
        #expect(problems(page(labelled)).isEmpty)
        for attribute in [#"data-axis="vertical""#, #"data-purpose="insertion""#] {
            let refused = labelled.replacingOccurrences(of: "class=", with: "\(attribute) class=")
            #expect(
                problems(page(refused)).contains { $0.contains("requires axis horizontal and purpose separator") },
                "\(attribute)")
        }
    }

    @Test("data-floating on westron-button inside a system toolbar, navigation-bar or tab-bar is a problem")
    func floatingButtonInsideSystemBar() {
        let floating = button.replacingOccurrences(
            of: #"data-variant="primary""#, with: #"data-variant="secondary" data-floating"#)
        let floatingTrue = button.replacingOccurrences(
            of: #"data-variant="primary""#, with: #"data-variant="secondary" data-floating="true""#)
        let floatingFalse = button.replacingOccurrences(
            of: #"data-variant="primary""#, with: #"data-variant="secondary" data-floating="false""#)
        for bar in ["toolbar", "navigation-bar", "tab-bar"] {
            for candidate in [floating, floatingTrue] {
                #expect(
                    problems(page(#"<footer data-westron-system="\#(bar)">\#(candidate)</footer>"#)).contains {
                        $0.contains(#"data-floating on westron-button inside data-westron-system="\#(bar)""#)
                            && $0.contains("decisions/0015")
                    },
                    "\(bar) \(candidate)")
                // Even nested inside another system container (such as a menu) inside the bar.
                #expect(
                    problems(
                        page(
                            #"<footer data-westron-system="\#(bar)"><div data-westron-system="menu">\#(candidate)</div></footer>"#
                        )
                    ).contains {
                        $0.contains(#"data-floating on westron-button inside data-westron-system="\#(bar)""#)
                    },
                    "\(bar) nested \(candidate)")
            }
            // Explicit data-floating="false" inside a bar is allowed.
            #expect(problems(page(#"<footer data-westron-system="\#(bar)">\#(floatingFalse)</footer>"#)).isEmpty)
        }
        // Outside a system bar (including inside a menu over content or a sheet screen), data-floating is allowed.
        #expect(problems(page(floating)).isEmpty)
        #expect(problems(page(#"<div data-westron-system="menu">\#(floating)</div>"#)).isEmpty)
        let inSheet = page(floating).replacingOccurrences(
            of: #"<main data-westron-screen="Home">"#,
            with: #"<main data-westron-screen="Home" data-westron-system="sheet">"#)
        #expect(problems(inSheet).isEmpty)
    }

    @Test("the annotations take the format's values")
    func annotations() {
        #expect(
            problems(page(#"<nav data-westron-system="drawer">x</nav>"#)).contains {
                $0.contains(#"data-westron-system="drawer" is not a system part"#)
            })
        #expect(
            problems(page(#"<div data-westron-pattern="hero">x</div>"#)).contains {
                $0.contains(#"data-westron-pattern="hero" is not a pattern of spec/patterns/"#)
            })
        #expect(
            problems(page(#"<div data-westron-colour="x">x</div>"#)).contains {
                $0.contains("data-westron-colour is not an annotation of the handoff format")
            })
        #expect(
            problems(page(#"<div data-westron-screen="Inner">x</div>"#)).contains { $0.contains("screens do not nest") }
        )
        #expect(
            problems(page(#"<div data-theme="sepia">x</div>"#)).contains {
                $0.contains(#"data-theme="sepia" is not a theme"#)
            })
        #expect(problems(page(#"<p data-westron-notes>x</p>"#)).contains { $0.contains("notes are an <aside") })
    }

    @Test("the page's own CSS takes tokens, and restyles no westron component")
    func css() {
        #expect(problems(page("<p class=\"a\">x</p>", style: ".a { padding: var(--westron-space-200); }")).isEmpty)
        #expect(
            problems(page("<p class=\"a\">x</p>", style: ".a { padding: var(--westron-space-201); }")).contains {
                $0.contains("--westron-space-201 is not a token westron declares")
            })
        #expect(
            problems(page("<p class=\"a\">x</p>", style: ".a { padding: 12px; color: rebeccapurple; }")).count == 2)
        #expect(
            problems(page(button, style: ".westron-button { background: var(--westron-color-background-muted); }"))
                .contains { $0.contains("sets background on westron-button") })
        #expect(problems(page(button, style: ".westron-button { margin: var(--westron-space-200); }")).isEmpty)
        #expect(
            problems(
                page(
                    "<p class=\"a\">x</p>", style: ".a { font-size: var(--westron-typography-body-regular-font-size); }"
                )
            )
            .contains { $0.contains("a text role's five parts go together") })
        #expect(
            problems(page("<p class=\"a\">x</p>", style: ":root { --westron-space-200: 3px; }")).contains {
                $0.contains("--westron-space-200 is declared again")
            })
        #expect(
            problems(page("<p style=\"color: #fff\">x</p>")).contains { $0.contains("a raw value in `color: #fff`") })
        #expect(
            problems(page("<p class=\"a\">x</p>", style: "@font-face { font-family: X; }")).contains {
                $0.contains("@font-face")
            })
    }

    @Test("the page links westron's stylesheet by a relative path and no other, sets its theme, draws no SVG")
    func stylesheet() {
        let other = page(button).replacingOccurrences(of: "westron/westron.css", with: "bootstrap.css")
        #expect(problems(other).contains { $0.contains("the stylesheet bootstrap.css is not westron's") })
        #expect(problems(other).contains { $0.contains("no <link rel=\"stylesheet\"> to westron.css") })
        for href in ["https://cdn.example.com/westron.css", "//cdn.example.com/westron.css", "/westron.css"] {
            let remote = page(button).replacingOccurrences(of: "westron/westron.css", with: href)
            #expect(problems(remote).contains { $0.contains("the stylesheet \(href) is not a relative path") })
        }
        #expect(problems(page("<svg><path d=\"M0 0\"/></svg>")).contains { $0.contains("an <svg> draws a picture") })
        let themeless = page(button).replacingOccurrences(of: #" data-theme="light""#, with: "")
        #expect(problems(themeless).contains { $0.contains("<html> has no data-theme") })
    }

    @Test("no rule of the page's own redraws a westron component, by whatever selector reaches it")
    func restyling() {
        let cta = button.replacingOccurrences(of: #"class="westron-button""#, with: #"class="westron-button cta""#)
        let byClass = problems(
            page(
                cta,
                style: ".cta { background: var(--westron-color-background-muted); padding: var(--westron-space-400); }")
        )
        #expect(byClass.contains { $0.contains("sets background on westron-button") })
        #expect(byClass.contains { $0.contains("sets padding on westron-button") })
        #expect(
            problems(page(button, style: "main button { border-radius: 0; }")).contains {
                $0.contains("sets border-radius on westron-button")
            })
        #expect(
            problems(page(button, style: "[data-variant] { color: var(--westron-color-text-primary); }")).contains {
                $0.contains("sets color on westron-button")
            })
        let label = button.replacingOccurrences(of: "westron-button__label", with: "westron-button__label lbl")
        #expect(
            problems(page(label, style: ".lbl { color: var(--westron-color-text-primary); }")).contains {
                $0.contains("sets color on westron-button__label")
            })
        #expect(
            problems(
                page(
                    cta,
                    style:
                        "@media (prefers-contrast: more) { .cta:hover { color: var(--westron-color-text-primary); } }")
            ).contains { $0.contains("sets color on westron-button") })
        #expect(
            problems(
                page(
                    cta.replacingOccurrences(of: "cta", with: #"cta" style="color: var(--westron-color-text-primary)"#))
            )
            .contains { $0.contains("sets color on westron-button") })
        // Placement, and a custom property of the page's own, are not a redraw.
        #expect(
            problems(page(cta, style: ".cta { margin: var(--westron-space-200); --x: var(--westron-space-200); }"))
                .isEmpty)
        #expect(problems(page(cta, style: ".other { color: var(--westron-color-text-primary); }")).isEmpty)
    }

    @Test("a custom property westron.css reads is the page's to set nowhere; the page's own and a box-sizing reset are")
    func libraryProperties() throws {
        #expect(references.libraryProperties.contains("--_button-fill"))
        #expect(!references.libraryProperties.contains { $0.hasPrefix("--westron-") })
        let cta = button.replacingOccurrences(of: #"class="westron-button""#, with: #"class="westron-button cta""#)
        for (body, style, property) in [
            (
                cta,
                ".cta { --_button-fill: var(--westron-color-background-muted); "
                    + "--_button-foreground: var(--westron-color-text-secondary); }", "--_button-fill"
            ),
            (button, "main button { --_button-padding: var(--westron-space-400); }", "--_button-padding"),
            (button, "main { --_button-fill: var(--westron-color-background-muted); }", "--_button-fill"),
            (#"<p class="a">x</p>"#, ".a { --_button-fill: var(--westron-color-background-muted); }", "--_button-fill"),
        ] {
            #expect(
                problems(page(body, style: style)).contains {
                    $0.contains("\(property) is a custom property westron.css reads")
                },
                "\(style)")
        }
        let inline = page(#"<div style="--_button-height: var(--westron-space-400)">"# + button + "</div>")
        #expect(problems(inline).contains { $0.contains("--_button-height is a custom property westron.css reads") })
        // A property of the page's own, and the reset every page writes, are fine.
        let allowed = page(
            #"<div class="a">"# + button + "</div>",
            style:
                "* { box-sizing: border-box; } .a { --gap: var(--westron-space-200); display: grid; gap: var(--gap); }"
        )
        #expect(problems(allowed).isEmpty)
        #expect(
            problems(page(button, style: "* { box-sizing: content-box; }")).contains {
                $0.contains("sets box-sizing on westron-button")
            })
    }

    @Test("Checkbox, Chip and TextField in each of their forms are components, their native controls their parts")
    func formControls() throws {
        let forms = """
            <label class="westron-checkbox" data-variant="check"><input type="checkbox" class="westron-checkbox__input" checked><span class="westron-checkbox__label">Buy milk</span></label>
            <input type="checkbox" class="westron-checkbox" data-variant="check" aria-label="Call the plumber" data-category="teal">
            <label class="westron-chip" data-variant="chip"><input type="checkbox" class="westron-chip__input"><span class="westron-chip__icon"><span class="westron-icon" data-glyph="hash" aria-hidden="true"></span></span><span class="westron-chip__label">Work</span></label>
            <button type="button" class="westron-chip" data-variant="chip"><span class="westron-chip__label">Add a tag</span></button>
            <span class="westron-chip" data-variant="chip"><span class="westron-chip__label">Home</span></span>
            <input class="westron-text-field" data-variant="framed" aria-label="List name" placeholder="Untitled">
            <label class="westron-text-field" data-variant="inline" data-size="s" data-leading-icon="magnifier"><input type="search" class="westron-text-field__input" aria-label="Search"></label>
            <textarea class="westron-text-field" data-variant="framed" aria-label="Notes"></textarea>
            """
        let report = check(page(forms))
        #expect(report.problems.isEmpty, "\(report.problems)")
        let brief = try #require(report.brief)
        for name in ["Checkbox", "Chip", "TextField"] { #expect(brief.contains(name), "\(name)") }
        #expect(
            problems(
                page(
                    #"<label class="westron-text-field" data-variant="framed" data-leading-icon="planet"><input class="westron-text-field__input" aria-label="x"></label>"#
                )
            )
            .contains { $0.contains("planet") })
        // A <label> around a control names it only with its words; its own aria-label names nothing.
        for unnamed in [
            #"<label class="westron-text-field" data-variant="framed" data-leading-icon="magnifier"><input type="search" class="westron-text-field__input"></label>"#,
            #"<label class="westron-text-field" data-variant="framed" data-leading-icon="magnifier" aria-label="Search"><input type="search" class="westron-text-field__input"></label>"#,
            #"<label class="westron-text-field" data-variant="framed" data-leading-icon="magnifier"><textarea class="westron-text-field__input">Milk</textarea></label>"#,
            #"<label class="westron-checkbox" data-variant="check" aria-label="Buy milk"><input type="checkbox" class="westron-checkbox__input"></label>"#,
        ] {
            #expect(
                problems(page(unnamed)).contains { $0.contains("no aria-label on it") }, "\(unnamed)")
        }
        let named = page(
            #"<label class="westron-text-field" data-variant="framed" data-leading-icon="magnifier"><input type="search" class="westron-text-field__input" aria-labelledby="title"></label>"#
        )
        #expect(problems(named).isEmpty, "\(problems(named))")
    }

    @Test("a screen's root names the pattern it follows in the brief")
    func rootPattern() throws {
        let text = page(button).replacingOccurrences(
            of: #"<main data-westron-screen="Home">"#,
            with: #"<main data-westron-screen="Home" data-westron-pattern="form">"#)
        #expect(problems(text).isEmpty)
        #expect(try #require(check(text).brief).contains("Its root: the pattern `form`, `patterns/form.md`"))
    }

    @Test("a native control or picture is a westron component or part of a stand-in, and describe lists it")
    func natives() throws {
        for probe in [
            #"<input type="text"><input type="checkbox">"#, "<label>Name <input></label>",
            #"<img src="logo.svg" alt="Logo">"#, #"<button type="button" class="chip">Work</button>"#,
            #"<a href="/lists">Lists</a>"#, "<progress></progress>",
        ] {
            #expect(
                problems(page(probe)).contains { $0.contains("is not a westron component: write one westron draws") },
                "\(probe)")
        }
        let standIn = page(
            #"<div data-westron-gap="list-row: not on the web yet"><input type="text" placeholder="Name"> Not a westron component yet</div><hr>"#
        )
        #expect(problemsOffWeb(standIn).isEmpty)
        let brief = try #require(checkOffWeb(standIn).brief)
        #expect(brief.contains("native `<input type=\"text\">`, not a westron component, named “Name”"))
        #expect(brief.contains("not read: `<hr>`"))
    }

    @Test("a gap that names no contract is a question and an issue draft; one that names a contract is built with it")
    func gapKinds() throws {
        let missing = page(
            #"<div data-westron-gap="calendar: not in westron">Calendar · Not a westron component yet \#(button)</div>"#
        )
        #expect(problems(missing).isEmpty)
        let brief = try #require(check(missing).brief)
        #expect(
            brief.contains(
                "gap “calendar: not in westron”: no contract names it, a component westron does not have: ask the "
                    + "person, and draft an issue"))
        #expect(brief.contains("on “Home”: no contract names it: ask the person, and draft an issue"))
        // Its contents are westron's components as they are, with their calls.
        #expect(brief.contains("on the stand-in: Button (`westron-button`"))
        let row = page(
            #"<div data-westron-gap="list-row: not on the web yet">ListRow · Not a westron component yet \#(button)</div>"#
        )
        let rowBrief = try #require(checkOffWeb(row).brief)
        #expect(
            rowBrief.contains("the contract `list-row`, card `components/list-row.md`: build it with that component")
        )
        // A contract's stand-in names what it shows as content, with no call.
        #expect(rowBrief.contains("the stand-in shows, as content: Button “Save”"))
        #expect(!rowBrief.contains(".buttonStyle("))
    }

    @Test(
        "ListRow and Disclosure pass with their web attributes; the brief reads their states off the action and the chevron"
    )
    func listRowAndDisclosure() throws {
        let tree = page(
            #"""
            <ul role="list" data-disclosure-aligns-leaves>
              <li class="westron-disclosure" data-variant="chevron">
                <div class="westron-list-row" data-list-row-insertion="bottom" data-list-row-insertion-level="1">
                  <span class="westron-list-row__leading"><span class="westron-icon" data-glyph="folder" aria-hidden="true"></span></span>
                  <button type="button" class="westron-list-row__action" aria-current="true"><span id="work" class="westron-list-row__title">Work</span></button>
                  <button type="button" class="westron-disclosure__chevron" aria-expanded="true" aria-controls="work-items" aria-labelledby="work" data-westron-toggle></button>
                </div>
                <ul id="work-items" class="westron-disclosure__content" role="list">
                  <li class="westron-list-row" data-level="12" style="--westron-list-row-level: 12" data-drop-target data-westron-state="hover"><button type="button" class="westron-list-row__action"><span class="westron-list-row__title">Errands</span></button></li>
                </ul>
              </li>
            </ul>
            """#)
        let report = check(tree)
        #expect(report.problems.isEmpty, "\(report.problems)")
        let brief = try #require(report.brief)
        #expect(brief.contains("ListRow (`westron-list-row`"))
        #expect(brief.contains("Disclosure (`westron-disclosure`"))
        #expect(brief.contains("state `selected`"))
        #expect(brief.contains("state `expanded`"))
        #expect(brief.contains("state `dropTarget`"))
        #expect(brief.contains("state `hover`, forced in the still frame"))
        // A token's name is still not the page's to declare.
        #expect(
            problems(page(#"<p style="--westron-space-200: 3px">x</p>"#)).contains { $0.contains("is declared again") })
    }

    @Test(
        "forced states on a pressable row or a chevron; the action a button or a link; idrefs resolve; no aria-selected"
    )
    func listRowAndDisclosureMarkup() {
        func refused(_ body: String, _ message: String) {
            #expect(problems(page(body)).contains { $0.contains(message) }, "\(body)")
        }
        let title = #"<span class="westron-list-row__title">Inbox</span>"#
        refused(
            #"<div class="westron-list-row" data-westron-state="hover">\#(title)</div>"#,
            "data-westron-state on a static westron-list-row")
        refused(
            #"<div class="westron-list-row"><button type="button" class="westron-list-row__action" data-westron-state="hover">\#(title)</button></div>"#,
            "data-westron-state on westron-list-row__action")
        refused(
            #"<div class="westron-list-row"><div class="westron-list-row__action">\#(title)</div></div>"#,
            "westron-list-row__action on a <div>")
        refused(
            #"<div class="westron-list-row"><button type="button" class="westron-list-row__action" aria-selected="true">\#(title)</button></div>"#,
            "aria-selected on westron-list-row__action")
        let chevron =
            #"<button type="button" class="westron-disclosure__chevron" aria-expanded="false" aria-controls="gone" aria-labelledby="missing"></button>"#
        refused(
            #"<div class="westron-disclosure" data-variant="chevron" data-westron-state="hover"><span class="westron-disclosure__label" id="missing">Work</span>\#(chevron)<div id="gone" class="westron-disclosure__content" hidden></div></div>"#,
            "data-westron-state on westron-disclosure")
        let dangling = problems(
            page(
                #"<div class="westron-disclosure" data-variant="chevron"><span class="westron-disclosure__label">Work</span>\#(chevron)</div>"#
            ))
        #expect(
            dangling.contains { $0.contains("aria-controls=\"gone\" on westron-disclosure__chevron names no element") })
        #expect(
            dangling.contains {
                $0.contains("aria-labelledby=\"missing\" on westron-disclosure__chevron names no element")
            }
        )
        #expect(
            problems(
                page(
                    #"<ul role="list"><li class="westron-list-row" data-westron-state="hover pressed"><a class="westron-list-row__action" href="inbox.html">\#(title)</a></li></ul>"#
                )
            ).isEmpty)
    }

    @Test("data-westron-toggle goes on Disclosure's chevron alone, which names what it folds and is named by its label")
    func toggle() {
        #expect(
            problems(
                page(
                    #"<button type="button" data-westron-toggle aria-expanded="true" data-westron-product="Folder">Work</button>"#
                )
            ).contains { $0.contains("data-westron-toggle on a <button> that is not Disclosure's chevron") })
        let bare = problems(
            page(
                #"<div class="westron-disclosure" data-variant="chevron"><span class="westron-disclosure__label">Work</span><button type="button" class="westron-disclosure__chevron" data-westron-toggle></button></div>"#
            ))
        #expect(bare.contains { $0.contains("has no aria-expanded") })
        #expect(bare.contains { $0.contains("has no aria-controls") })
        #expect(bare.contains { $0.contains("has no aria-labelledby") })
    }

    @Test("a raw value in any spelling is a problem; a scaled token is a question")
    func rawValues() throws {
        for (style, raw) in [
            (".a { padding: 12PX; }", "`12PX`"), (".a { width: 50cqw; }", "`50cqw`"),
            (".a { height: 4dvmin; }", "`4dvmin`"),
            (".a { padding: 1e1px; }", "`1e1px`"), (".a { color: CanvasText; }", "`canvastext`"),
            (".a { --o: 0.4; opacity: var(--o); }", "`0.4`"), (".a { --w: 800; }", "`800`"),
            (".a { transition-timing-function: ease-in-out; }", "`ease-in-out`"),
            (".a { animation-timing-function: linear; }", "`linear`"),
            (".a { transition-timing-function: steps(4); }", "`steps(…)`"),
        ] {
            #expect(
                problems(page("<p class=\"a\">x</p>", style: style)).contains {
                    $0.contains("a raw value in") && $0.contains(raw)
                },
                "\(style)")
        }
        #expect(
            problems(page("<p class=\"a\">x</p>", style: ".a { background: url(paper.png); }")).contains {
                $0.contains("url(…) in `background: url(paper.png)` loads a file of its own")
            })
        #expect(
            problems(page("<p class=\"a\">x</p>", style: ".a { grid-template-columns: 1fr 2fr; width: 50%; }")).isEmpty)
        let scaled = page("<p class=\"a\">x</p>", style: ".a { padding: calc(var(--westron-space-200) * 2); }")
        #expect(problems(scaled).isEmpty)
        #expect(try #require(check(scaled).brief).contains("a token scaled by a number"))
    }

    @Test("a token reached through a custom property of the page's own is named in the brief")
    func customProperty() throws {
        let text = page(
            "<div class=\"a\"><p>x</p></div>",
            style: ".a { --gap: var(--westron-space-200); display: grid; gap: var(--gap); }")
        #expect(problems(text).isEmpty)
        #expect(try #require(check(text).brief).contains("`gap`: `space.200` → `.space200` (through `--gap`)"))
    }

    @Test("an unknown character reference and hidden gap words are problems")
    func hiddenAndReferences() {
        #expect(
            problems(page("<p>Loading&hellip;</p>")).contains {
                $0.contains("&hellip; is not a character reference of the subset")
            })
        for hidden in [
            "<span hidden>Not a westron component yet</span>",
            "<span aria-hidden=\"true\">Not a westron component yet</span>",
            "<span class=\"off\">Not a westron component yet</span>",
        ] {
            #expect(
                problemsOffWeb(
                    page(
                        #"<div data-westron-gap="list-row: not on the web yet">ListRow \#(hidden)</div>"#,
                        style: ".off { display: none; }")
                ).contains { $0.contains("does not say, visibly") }, "\(hidden)")
        }
    }

    @Test("theme copies of a screen draw the same")
    func themeCopies() {
        let copies = example.replacingOccurrences(of: "No lists yet</h2>", with: "No lists</h2>", count: 1)
        #expect(problems(copies).contains { $0.contains("in another theme draws something else") })
    }

    @Test("data-pointer is fine or coarse, around a screen or on its root, one for its theme copies, and in the brief")
    func pointer() throws {
        // The example draws its phone screens for a finger, data-pointer on the device around each copy.
        let brief = try #require(check(example).brief)
        #expect(
            brief.contains(
                "Drawn in: light, dark.\nPointer: coarse, `data-pointer=\"coarse\"`: a finger's control sizes and "
                    + "smallest target, iOS's and iPadOS's.\n"))
        // On <html>, on the screen's root, the closest one winning; none, no line.
        let onPage = page(button).replacingOccurrences(
            of: #"<html lang="en""#, with: #"<html lang="en" data-pointer="coarse""#)
        #expect(problems(onPage).isEmpty)
        #expect(try #require(check(onPage).brief).contains("Pointer: coarse,"))
        let onRoot = onPage.replacingOccurrences(
            of: #"<main data-westron-screen="Home">"#, with: #"<main data-westron-screen="Home" data-pointer="fine">"#)
        #expect(problems(onRoot).isEmpty)
        let fine = try #require(check(onRoot).brief)
        #expect(fine.contains("Pointer: fine, `data-pointer=\"fine\"`: a mouse's or a trackpad's control sizes"))
        #expect(!fine.contains("Pointer: coarse"))
        #expect(try #require(check(page(button)).brief).contains("Pointer:") == false)
        // Any other value, and one inside a screen, are problems.
        #expect(
            problems(onPage.replacingOccurrences(of: #"data-pointer="coarse""#, with: #"data-pointer="touch""#))
                .contains { $0.contains(#"data-pointer="touch" is not a pointer; it is "fine" or "coarse""#) })
        #expect(
            problems(page(#"<div data-pointer="coarse">"# + button + "</div>")).contains {
                $0.contains("data-pointer inside the screen on line")
            })
        #expect(
            problems(page(button.replacingOccurrences(of: "<button ", with: #"<button data-pointer="fine" "#)))
                .contains { $0.contains("data-pointer inside the screen on line") })
        // Theme copies of a screen are drawn for one pointer.
        let mixed = example.replacingOccurrences(
            of: #"<div class="device" data-pointer="coarse">"#, with: #"<div class="device">"#, count: 1)
        #expect(mixed != example)
        #expect(
            problems(mixed).contains {
                $0.contains("is drawn for another pointer than on line")
                    && $0.contains(#"none there, data-pointer="coarse" here"#)
            })
    }

    @Test("a system container's ground is the system's: the brief says so on a screen's root and on a stand-in")
    func systemGrounds() throws {
        let sheet = page(
            button, style: ".sheet { background: var(--westron-color-background-surface); }"
        ).replacingOccurrences(
            of: #"<main data-westron-screen="Home">"#,
            with: #"<main class="sheet" data-westron-screen="Home" data-westron-system="sheet">"#)
        #expect(problems(sheet).isEmpty, "\(problems(sheet))")
        let brief = try #require(check(sheet).brief)
        #expect(
            brief.contains(
                "Its root: presented as the system's `sheet`, whose ground and material are the system's own on the "
                    + "platforms: the root's `background` here is the prototype's stand-in for it on the web, never set "
                    + "on the native container; `background`: `color.background.surface`"))
        // With no ground of its own the root says only whose the ground is.
        let bare = sheet.replacingOccurrences(of: #"class="sheet" "#, with: "")
        let bareBrief = try #require(check(bare).brief)
        #expect(
            bareBrief.contains(
                "Its root: presented as the system's `sheet`, whose ground and material are the system's own on the "
                    + "platforms."))
        #expect(!bareBrief.contains("the root's `background`"))
        // A stand-in inside the screen: its values are the stand-in's, not the native container's.
        let sidebar = page(
            #"<nav class="side" data-westron-system="sidebar">"# + button + "</nav>",
            style: ".side { background: var(--westron-color-background-sunken); }")
        #expect(problems(sidebar).isEmpty, "\(problems(sidebar))")
        #expect(
            try #require(check(sidebar).brief).contains(
                "system `sidebar`, the platform's own container: the prototype draws a stand-in, whose values are the "
                    + "stand-in's, not the native container's, which keeps the system's own ground and material: "
                    + "`background`: `color.background.sunken`"))
        let plain = page(#"<nav data-westron-system="sidebar">"# + button + "</nav>")
        let plainBrief = try #require(check(plain).brief)
        #expect(plainBrief.contains("system `sidebar`, the platform's own container: the prototype draws a stand-in\n"))
    }

    @Test("the subset of HTML closes nothing implicitly")
    func subset() {
        let html = PrototypeHTML("<div><p>one<p>two</div>")
        #expect(html.problems.map(\.message).contains { $0.contains("<p> has no end tag before </div>") })
        let fine = PrototypeHTML("<p title='a &amp; b' hidden>x&#8217;s<br></p>")
        #expect(fine.problems.isEmpty)
        #expect(fine.elements.first?.attribute("title") == "a & b")
        #expect(fine.elements.first?.has("hidden") == true)
        #expect(fine.elements.first?.text == "x’s")
    }

    @Test("the plugin's skill ships the web library, the format, its example and the components on the web")
    func skillLibrary() throws {
        let generator = PrototypeSkillLibrary(
            webLibrary: WebLibrary(
                resolverFile: path(TokenCheck.defaultResolver), registryFile: path(IconRegistry.defaultFile),
                glyphDirectory: path(WebIcons.defaultGlyphDirectory), webDirectory: path(WebLibrary.defaultWebDirectory)
            ),
            designSystem: DesignSystemArtifact(
                resolverFile: path(TokenCheck.defaultResolver),
                contractsDirectory: path(ContractCheck.defaultDirectory),
                schemaFile: path(ContractSchema.defaultFile), iconsFile: path(IconRegistry.defaultFile),
                glyphDirectory: path(WebIcons.defaultGlyphDirectory),
                designLanguageDirectory: path(AgentContext.designLanguageDirectory),
                patternsDirectory: path(PatternCheck.defaultDirectory),
                webDirectory: path(WebLibrary.defaultWebDirectory)),
            prototypesDirectory: path(PrototypeSkillLibrary.defaultPrototypesDirectory), skillDirectory: "skill")
        let files = try generator.run()
        let paths = files.map(\.path)
        for file in [
            "skill/westron/westron.css", "skill/westron/westron.js", "skill/westron/fonts/Onest-SemiBold.woff2",
            "skill/westron/README.md", "skill/reference/handoff-format.md", "skill/reference/README.md",
            "skill/reference/components/Button.md", "skill/reference/examples/lists-empty.html",
            "skill/reference/examples/lists-empty.brief.md",
        ] {
            #expect(paths.contains(file), "\(file)")
        }
        #expect(paths.contains { $0.hasPrefix("skill/westron/licenses/") })
        // The list of the components on the web is what the stylesheet draws, not a hand-written sentence.
        let list = try #require(files.first { $0.path == "skill/reference/README.md" }).contents
        for id in references.web { #expect(list.contains("`westron-\(id)`")) }
        let onTheWeb = try #require(list.components(separatedBy: "## The components on the web").last)
        #expect(onTheWeb.components(separatedBy: "\n- ").count - 1 == references.web.count)
        let copy = try #require(files.first { $0.path == "skill/reference/examples/lists-empty.html" }).contents
        #expect(copy.contains(#"href="../../westron/westron.css""#))
        #expect(copy.components(separatedBy: "\n").count == example.components(separatedBy: "\n").count)
        #expect(
            PrototypeSkillLibrary().ownedDirectories == [
                "plugins/westron/skills/prototype/westron", "plugins/westron/skills/prototype/reference",
            ])
        // The skills point at the shipped copies, and name no list of the web's components by hand.
        let skill = try String(contentsOfFile: path("plugins/westron/skills/prototype/SKILL.md"), encoding: .utf8)
        #expect(skill.contains("reference/README.md") && skill.contains("reference/handoff-format.md"))
        #expect(!skill.contains("Button and Icon"))
    }
}

extension String {
    fileprivate func replacingOccurrences(of target: String, with replacement: String, count: Int) -> String {
        guard let range = range(of: target) else { return self }
        return replacingCharacters(in: range, with: replacement)
    }
}
