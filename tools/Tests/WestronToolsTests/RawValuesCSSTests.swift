import Foundation
import Testing
import WestronLint

private func scanCSS(_ lines: [String]) throws -> RawValues.Scan {
    let css = try #require(RawValues.ruleSet(forPath: "src/components/button.css"))
    return css.scan(lines.joined(separator: "\n"))
}

private func found(_ lines: [String]) throws -> [String] {
    try scanCSS(lines).violations.map { "\($0.line):\($0.kind):\($0.text)" }
}

/// Declarations inside a rule, so that each line is the line number it has in the scan, from 2.
private func declarations(_ lines: [String]) throws -> [String] {
    try found([".a {"] + lines + ["}"])
}

@Suite("Raw-values lint: CSS")
struct RawValuesCSSTests {
    @Test("finds raw colors: hex, color functions, named colors, a color-mix share")
    func colors() throws {
        #expect(
            try declarations([
                "  color: #fff;",
                "  background-color: #3653C9cc;",
                "  border-color: rgb(0 0 0 / 50%);",
                "  outline-color: oklch(0.6 0.2 260);",
                "  caret-color: hsl(220, 50%, 40%);",
                "  fill: white;",
                "  stroke: RebeccaPurple;",
                "  background: color-mix(in srgb, var(--westron-color-text-primary) 25%, transparent);",
                "  --_tint: light-dark(#fff, #000);",
            ]) == [
                "2:color:#fff",
                "3:color:#3653C9cc",
                "4:color:rgb(0 0 0 / 50%)",
                "5:color:oklch(0.6 0.2 260)",
                "6:color:hsl(220, 50%, 40%)",
                "7:color:white",
                "8:color:RebeccaPurple",
                "9:color:25%",
                "10:color:#fff",
                "10:color:#000",
            ])
    }

    @Test("finds raw lengths, percentages, durations, angles, easings, z-index, opacity and scale")
    func dimensionsAndNumbers() throws {
        #expect(
            try declarations([
                "  padding: 4px 1.5rem;",
                "  inline-size: 0.8em;",
                "  margin: -1px;",
                "  inset-inline-start: 25%;",
                "  max-inline-size: 60ch;",
                "  transition: all 0.2s ease;",
                "  transition-timing-function: cubic-bezier(0.2, 0, 0, 1);",
                "  animation: spin 800ms steps(8) infinite;",
                "  animation-timing-function: ease-in-out;",
                "  rotate: 45deg;",
                "  z-index: 10;",
                "  opacity: 0.4;",
                "  transform: scale(0.98) translateX(2px);",
                "  scale: 1.05;",
            ]) == [
                "2:size or spacing:4px",
                "2:size or spacing:1.5rem",
                "3:size or spacing:0.8em",
                "4:size or spacing:-1px",
                "5:size or spacing:25%",
                "6:size or spacing:60ch",
                "7:animation:0.2s",
                "7:animation:ease",
                "8:animation:cubic-bezier(0.2, 0, 0, 1)",
                "9:animation:800ms",
                "9:animation:steps(8)",
                "10:animation:ease-in-out",
                "11:angle:45deg",
                "12:z-index:10",
                "13:opacity or scale:0.4",
                "14:opacity or scale:0.98",
                "14:size or spacing:2px",
                "15:opacity or scale:1.05",
            ])
    }

    @Test("finds raw type: families, weights, line heights, font sizes")
    func type() throws {
        #expect(
            try declarations([
                #"  font-family: "Onest", system-ui, sans-serif;"#,
                "  font-weight: 600;",
                "  line-height: 1.4;",
                "  font-size: 17px;",
                "  letter-spacing: -0.01em;",
                #"  font: 600 1rem/1.5 "Geist Mono", monospace;"#,
                "  font-family: var(--westron-typography-body-font-family);",
                "  font: inherit;",
            ]) == [
                #"2:font:"Onest""#,
                "2:font:system-ui",
                "2:font:sans-serif",
                "3:font:600",
                "4:font:1.4",
                "5:font:17px",
                "6:font:-0.01em",
                "7:font:600",
                "7:font:1rem",
                "7:font:1.5",
                #"7:font:"Geist Mono""#,
                "7:font:monospace",
            ])
    }

    @Test("a custom property declared in a component is checked; one with a token or a flag is not raw")
    func customProperties() throws {
        #expect(
            try declarations([
                "  --_local: 4px;",
                "  --_easing: ease-out;",
                "  --_fill: transparent;",
                "  --_gap: var(--westron-space-50);",
                "  --westron-high-contrast: 1;",
                "  --_shadow: 0 0 transparent;",
            ]) == ["2:size or spacing:4px", "3:animation:ease-out"])
    }

    @Test("skips tokens, zero, keywords, identities and what draws no value")
    func allowed() throws {
        #expect(
            try declarations([
                "  padding: 0;",
                "  margin: 0px auto;",
                "  transition-duration: 0s;",
                "  background: none;",
                "  color: inherit;",
                "  border-color: currentColor;",
                "  -webkit-tap-highlight-color: transparent;",
                "  outline: var(--westron-stroke-thick) solid var(--westron-color-border-focus);",
                "  padding-inline: calc(var(--_button-padding) - var(--westron-stroke-thin));",
                "  margin-block: calc(-1 * var(--westron-stroke-thin));",
                "  inline-size: 100%;",
                "  border-radius: 50%;",
                "  transform: translate(-50%, -50%) scale(1) scaleX(-1);",
                "  clip-path: inset(50%);",
                "  opacity: 1;",
                "  rotate: 1turn;",
                "  grid-template-columns: 1fr auto;",
                "  aspect-ratio: 1;",
                "  flex: 1 1 0;",
                "  order: 2;",
                "  grid-column: 1 / -1;",
                "  background: ButtonText;",
                "  color: GrayText;",
                "  transition-property: background-color, transform;",
                "  display: inline-grid;",
                "  white-space: nowrap;",
                "  padding-top: env(safe-area-inset-top);",
                "  z-index: 0;",
            ]).isEmpty)
    }

    @Test("a var() fallback is checked: a raw one is raw")
    func fallbacks() throws {
        #expect(
            try declarations([
                "  padding: var(--westron-space-100, 8px);",
                "  color: var(--westron-color-text-primary, #222);",
                "  gap: var(--westron-space-50, var(--westron-space-25));",
            ]) == ["2:size or spacing:8px", "3:color:#222"])
    }

    @Test("comments, strings and url() are not values; a font family's name is")
    func commentsStringsAndURLs() throws {
        #expect(
            try found([
                "/* color: #fff; padding: 4px */",
                "/*",
                "  .a { margin: 12px; }",
                "*/",
                ".a::before {",
                ##"  content: "#fff 4px";"##,
                "  mask-image: url(data:image/svg+xml;utf8,<svg width='24px' fill='%23fff'/>);",
                #"  background-image: url("icons/check-24px.svg");"#,
                "  padding: 0; /* 4px of a comment */",
                "}",
            ]).isEmpty)
    }

    @Test("selectors and the preludes of @supports, @layer and @keyframes are not values; @font-face declares a font")
    func selectorsAndPreludes() throws {
        #expect(
            try found([
                "@layer westron.tokens, westron.base;",
                #"@import url("tokens.css") layer(westron.tokens);"#,
                "@font-face {",
                #"  font-family: "Onest";"#,
                "  font-weight: 600;",
                #"  src: url("fonts/Onest-SemiBold.woff2") format("woff2");"#,
                "  unicode-range: U+0000-00FF, U+0400-04FF;",
                "}",
                "@layer westron.components {",
                "  .a:nth-child(2n + 1), #main > .b[data-size=\"s\"] {",
                "    color: var(--westron-color-text-primary);",
                "  }",
                "  @supports (backdrop-filter: blur(1px)) {",
                "    .c { backdrop-filter: var(--_blur); }",
                "  }",
                "  @media (hover: hover) and (prefers-reduced-motion: no-preference) {",
                "    .d:hover { opacity: var(--westron-opacity-disabled); }",
                "  }",
                "  @keyframes spin {",
                "    0% { rotate: 0deg; }",
                "    50% { rotate: 1turn; }",
                "  }",
                "}",
            ]).isEmpty)
    }

    @Test("a breakpoint in @media or @container is raw: no token can stand there, so it carries the marker")
    func breakpoints() throws {
        #expect(
            try found([
                "@media (min-width: 600px) {",
                "  .a { padding: var(--westron-space-200); }",
                "}",
                "@container card (inline-size > 30rem) {",
                "  .b { gap: 0; }",
                "}",
                "/* westron-lint: allow the page's wide layout, which no token names yet */",
                "@media (width >= 48rem) and (min-resolution: 2dppx) {",
                "}",
            ]) == ["1:size or spacing:600px", "4:size or spacing:30rem"])
    }

    @Test("a multi-line declaration reports each raw value on its own line")
    func multiLine() throws {
        #expect(
            try declarations([
                "  box-shadow:",
                "    inset 0 0 0 1px var(--_button-outline),",
                "    0 2px 8px rgba(0, 0, 0, 0.2);",
                "  transition-timing-function:",
                "    var(--westron-motion-fade-timing-function), var(--westron-motion-press-timing-function);",
            ]) == [
                "3:size or spacing:1px",
                "4:size or spacing:2px",
                "4:size or spacing:8px",
                "4:color:rgba(0, 0, 0, 0.2)",
            ])
    }

    @Test("a marker excuses its line, or the line below when it stands alone; each with a reason is counted")
    func markers() throws {
        let scan = try scanCSS([
            ".a {",
            "  border-radius: 9999px; /* westron-lint: allow the contract's capsule */",
            "  /* westron-lint: allow the visually hidden pattern */",
            "  inline-size: 1px;",
            "  block-size: 1px;",
            "  margin: -1px; /* a comment, no marker */",
            "  inset: 2px; /* westron-lint: allow an optical nudge */ padding: 3px;",
            "  gap: 4px; /* westron-lint: allow the line below is not excused by a marker after code */",
            "  row-gap: 5px;",
            "  mask:",
            "    radial-gradient(transparent 45%, #000 46%), /* westron-lint: allow the spokes */",
            "    linear-gradient(#000 10%, transparent);",
            "}",
        ])
        #expect(scan.exceptions == 5)
        #expect(
            scan.violations.map { "\($0.line):\($0.kind):\($0.text)" } == [
                "5:size or spacing:1px",
                "6:size or spacing:-1px",
                "9:size or spacing:5px",
                "12:color:#000",
                "12:size or spacing:10%",
            ])
    }

    @Test("a marker with no reason is a violation of its own and excuses nothing; one in a string is no marker")
    func markerWithoutReason() throws {
        let scan = try scanCSS([
            ".a {",
            "  padding: 4px; /* westron-lint: allow */",
            "  /* westron-lint: allow   */",
            "  margin: 2px;",
            #"  content: "westron-lint: allow a string";"#,
            "  gap: 1px;",
            "  /*",
            "   * westron-lint: allow",
            "   */",
            "}",
        ])
        #expect(scan.exceptions == 0)
        #expect(
            scan.violations.map { "\($0.line):\($0.kind):\($0.text)" } == [
                "2:size or spacing:4px",
                "2:\(RawValues.missingReason):westron-lint: allow",
                "3:\(RawValues.missingReason):westron-lint: allow",
                "4:size or spacing:2px",
                "6:size or spacing:1px",
                "8:\(RawValues.missingReason):westron-lint: allow",
            ])
        let marker = scan.violations[1]
        #expect(marker.column == 20)
        #expect(
            marker.message == "exception without a reason `/* westron-lint: allow */`: write after it why no token fits"
        )
        #expect(scan.violations[0].column == 12)
        #expect(
            scan.violations[0].message
                == "raw value (size or spacing) `4px`: use a token; "
                + "for a deliberate exception: /* westron-lint: allow <reason> */")
    }

    @Test("westron's own CSS passes, every marker in it excusing a raw value")
    func westronSources() throws {
        let root = repositoryRoot
        let css = try #require(RawValues.ruleSet(forPath: "x.css"))
        for path in ["platforms/web/src/base.css", "platforms/web/src/components/button.css"] {
            let source = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
            #expect(css.scan(source).violations.isEmpty, "\(path)")
            // Without its markers, each line that had one reports a raw value.
            let unmarked = source.replacing(#/ ?/\* westron-lint: allow [^*]*\*/ ?/#, with: "")
            let markedLines = Set(
                source.split(separator: "\n", omittingEmptySubsequences: false).enumerated()
                    .filter { $0.element.contains("westron-lint: allow") }.map { $0.offset + 1 })
            #expect(Set(css.scan(unmarked).violations.map(\.line)) == markedLines, "\(path)")
        }
    }
}
