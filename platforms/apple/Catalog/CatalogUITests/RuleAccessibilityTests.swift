import XCTest

/// What assistive technology gets of Rule (spec/components/rule), on the catalog's `rule` entry: a rule's line,
/// labelled or not, separator or insertion, is no element, and a label is its words. A unit test cannot reach the
/// accessibility hierarchy; the snapshot here is what VoiceOver walks.
final class RuleAccessibilityTests: XCTestCase {
    /// Must match `RulePageID` in WestronCatalog.
    private enum ID {
        static let placements = ["LAZY", "OUTSIDE", "LIST"]
        static let combined = "COMBINED"
        static let combinedWords = ["Reports", "Garden"]
    }

    private static func descendants(of element: XCUIElementSnapshot) -> [XCUIElementSnapshot] {
        element.children.flatMap { [$0] + descendants(of: $0) }
    }

    /// One line of what a snapshot of the hierarchy holds for an element.
    private static func line(_ element: XCUIElementSnapshot) -> String {
        "type \(element.elementType.rawValue), label \"\(element.label)\", id \"\(element.identifier)\", "
            + "value \"\(element.value.map { "\($0)" } ?? "")\", frame \(element.frame)"
    }

    /// A text's words: iOS puts them in the label, macOS in the value.
    private static func words(_ element: XCUIElementSnapshot) -> String {
        element.label.isEmpty ? "\(element.value ?? "")" : element.label
    }

    /// No element of type other with no name, no value and nothing under it, as thin as a line (`stroke.thick` or
    /// less across), anywhere on the entry: in the scroll view's plain stack, in its lazy stack, inside a group that
    /// combines its children, directly in the window under the scroll view, and in a `List`'s cells. Measured on iOS
    /// 26.3 before #205, with the line hidden alone: such an element as large as the line, 370 × 1 pt for a separator,
    /// 370 × 2 pt for an insertion rule, the rest of the row beside a label, in each placement but the plain stack,
    /// twelve in all (inside the combining group, under its element). macOS: the line is hidden alone
    /// there (`DecorativeGlyph`), and the same is expected, unproven until a runner runs it. Every such element is
    /// printed.
    @MainActor
    func testTheLineIsNoElement() throws {
        let app = XCUIApplication()
        // At the end of the scroll content, so that the lazy stack's rules are laid out.
        app.launchArguments = ["-WestronEntry", "rule", "-WestronScrollAnchor", "1"]
        app.launch()
        defer { app.terminate() }
        let start = Date()
        let placed = { (all: [XCUIElementSnapshot]) in
            ID.placements.allSatisfy { label in
                all.contains { $0.elementType == .staticText && Self.words($0) == label }
            }
        }
        var all = Self.descendants(of: try app.snapshot())
        probe(app, all, Date().timeIntervalSince(start), "first")
        while !placed(all) && Date().timeIntervalSince(start) < 30 {
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            all = Self.descendants(of: try app.snapshot())
        }
        probe(app, all, Date().timeIntervalSince(start), "last")
        XCTAssertTrue(placed(all), "the entry did not render its lazy stack")

        // Each placement's label is there, so the check below looks where the rules are.
        for label in ID.placements {
            XCTAssertTrue(
                all.contains { $0.elementType == .staticText && Self.words($0) == label }, "no rule labelled \(label)")
        }
        // The combining group is one element named by all its words.
        let combined = all.filter { Self.words($0).hasPrefix(ID.combined) }
        print("MEASURE rule: combined: \(combined.map(Self.line))")
        XCTAssertTrue(
            combined.contains { element in ID.combinedWords.allSatisfy { Self.words(element).contains($0) } },
            "the combining group is not one element of its words")

        let lines = all.filter {
            $0.elementType == .other && $0.label.isEmpty && $0.identifier.isEmpty && "\($0.value ?? "")".isEmpty
                && $0.children.isEmpty && !$0.frame.isEmpty && min($0.frame.width, $0.frame.height) <= 2
        }
        for element in lines { print("MEASURE rule: a line's element: " + Self.line(element)) }
        XCTAssertEqual(lines.map(Self.line), [], "a rule's line is an element")
    }

    /// Throwaway diagnostics for #205 on macOS: what the snapshot and the queries hold for each placement's word.
    @MainActor
    private func probe(_ app: XCUIApplication, _ all: [XCUIElementSnapshot], _ elapsed: TimeInterval, _ when: String) {
        print("PROBE rule: \(when) at \(String(format: "%.1f", elapsed)) s, \(all.count) elements")
        for element in all where [.scrollView, .scrollBar, .outline, .table].contains(element.elementType) {
            print("PROBE rule: container: " + Self.line(element) + ", \(element.children.count) children")
        }
        for word in ID.placements + ["WORK", "in a card", "Someday"] {
            for element in all where Self.words(element) == word || "\(element.value ?? "")" == word {
                print("PROBE rule: \(word): snapshot: " + Self.line(element))
            }
            let label = app.staticTexts.matching(NSPredicate(format: "label == %@", word)).count
            let value = app.staticTexts.matching(NSPredicate(format: "value == %@", word)).count
            let either = app.staticTexts.matching(NSPredicate(format: "label == %@ OR value == %@", word, word)).count
            let any = app.descendants(matching: .any).matching(
                NSPredicate(format: "label == %@ OR value == %@", word, word)
            ).allElementsBoundByIndex.map { "type \($0.elementType.rawValue) \($0.frame)" }
            let subscripted = app.staticTexts[word].exists
            print(
                "PROBE rule: \(word): query: staticTexts label \(label), value \(value), either \(either), "
                    + "subscript \(subscripted); any type: \(any)")
        }
    }
}
