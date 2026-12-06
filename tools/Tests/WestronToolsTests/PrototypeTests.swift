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

/// A small valid page; tests put markup and CSS into it.
private func page(_ body: String, style: String = "") -> String {
    """
    <!doctype html>
    <html lang="en">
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

    @Test("the example's brief names Button's option in SwiftUI's spelling, the gap and the questions")
    func brief() throws {
        let brief = try #require(check(example).brief)
        #expect(brief.contains("`variant`: `primary` → `.buttonStyle(.primary)`"))
        #expect(brief.contains("Drawn in: light, dark."))
        #expect(brief.contains("gap “icon-tile: not on the web yet”: IconTile"))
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
    func missingGapMarker() {
        let unmarked = example.replacingOccurrences(of: #" data-westron-gap="icon-tile: not on the web yet""#, with: "")
        #expect(
            problems(unmarked).contains { $0.contains("neither it nor an element around it carries data-westron-gap") })
        let silent = example.replacingOccurrences(of: "IconTile · Not a westron component yet", with: "IconTile")
        #expect(problems(silent).contains { $0.contains("does not say, visibly, “Not a westron component yet”") })
    }

    @Test("a component not on the web, an unknown class, option or part is a problem")
    func components() {
        #expect(problems(page(button)).isEmpty)
        #expect(
            problems(page(#"<div class="westron-icon-tile" data-glyph="tray"></div>"#)).contains {
                $0.contains("IconTile is not on the web yet")
            })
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
    }

    @Test("a constraint the contract makes an error is a problem")
    func constraints() {
        let floating = button.replacingOccurrences(
            of: #"data-variant="primary""#, with: #"data-variant="tertiary" data-floating"#)
        #expect(
            problems(page(floating)).contains { $0.contains("floating true requires variant primary or secondary") })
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

    @Test("the page links westron's stylesheet and no other, and draws no SVG of its own")
    func stylesheet() {
        let other = page(button).replacingOccurrences(of: "westron/westron.css", with: "bootstrap.css")
        #expect(problems(other).contains { $0.contains("the stylesheet bootstrap.css is not westron's") })
        #expect(problems(other).contains { $0.contains("no <link rel=\"stylesheet\"> to westron.css") })
        #expect(problems(page("<svg><path d=\"M0 0\"/></svg>")).contains { $0.contains("an <svg> draws a picture") })
    }

    @Test("theme copies of a screen draw the same")
    func themeCopies() {
        let copies = example.replacingOccurrences(of: "No lists yet</h2>", with: "No lists</h2>", count: 1)
        #expect(problems(copies).contains { $0.contains("in another theme draws something else") })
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

    @Test("the plugin's skill ships a copy of the web library")
    func skillLibrary() throws {
        let generator = PrototypeSkillLibrary(
            webLibrary: WebLibrary(
                resolverFile: path(TokenCheck.defaultResolver), registryFile: path(IconRegistry.defaultFile),
                glyphDirectory: path(WebIcons.defaultGlyphDirectory), webDirectory: path(WebLibrary.defaultWebDirectory)
            ),
            directory: "skill")
        let files = try generator.run().map(\.path)
        for file in ["skill/westron.css", "skill/westron.js", "skill/fonts/Onest-SemiBold.woff2", "skill/README.md"] {
            #expect(files.contains(file))
        }
        #expect(files.contains { $0.hasPrefix("skill/licenses/") })
        #expect(PrototypeSkillLibrary().ownedDirectories == ["plugins/westron/skills/prototype/westron"])
    }
}

extension String {
    fileprivate func replacingOccurrences(of target: String, with replacement: String, count: Int) -> String {
        guard let range = range(of: target) else { return self }
        return replacingCharacters(in: range, with: replacement)
    }
}
