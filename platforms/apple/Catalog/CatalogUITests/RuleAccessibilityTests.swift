import XCTest

/// What assistive technology gets of Rule (spec/components/rule), on the catalog's `rule` entry: a rule's line,
/// labelled or not, separator or insertion, is no element, and a label is its words, a heading on iOS. A unit test cannot reach the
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

    /// The UIKit traits a snapshot holds, read by key as XCTest's snapshot class has them; nil when it holds none.
    private static func traits(_ element: XCUIElementSnapshot) -> UInt64? {
        guard let object = element as? NSObject, object.responds(to: NSSelectorFromString("traits")) else {
            return nil
        }
        return (object.value(forKey: "traits") as? NSNumber)?.uint64Value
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
    /// twelve in all (inside the combining group, under its element). macOS: the line is hidden alone there
    /// (`DecorativeGlyph`), and none stands in any placement (the CI runner, macOS 27.0.1, run 46377596595,
    /// 2026-11-30). Every such element is printed.
    ///
    /// The entry is waited for on snapshots of the hierarchy, the source of every check below, not with
    /// `waitForExistence` on a query: on that runner a query's `firstMatch` for the lazy stack's label, a text with no
    /// value inside the lazy stack's element, did not exist for 30 s (run 46349297499), while a snapshot taken right
    /// after held it; in one launch, the query's `count` was 1 and its `firstMatch` did not exist (run 46385622583).
    /// iOS 26.3: 1, and it exists. Both are printed.
    @MainActor
    func testTheLineIsNoElement() throws {
        let app = XCUIApplication()
        // At the end of the scroll content, so that the lazy stack's rules are laid out.
        app.launchArguments = ["-WestronEntry", "rule", "-WestronScrollAnchor", "1"]
        app.launch()
        defer { app.terminate() }
        let placed = { (all: [XCUIElementSnapshot]) in
            ID.placements.allSatisfy { label in
                all.contains { $0.elementType == .staticText && Self.words($0) == label }
            }
        }
        let deadline = Date().addingTimeInterval(30)
        var all = Self.descendants(of: try app.snapshot())
        while !placed(all) && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            all = Self.descendants(of: try app.snapshot())
        }
        XCTAssertTrue(placed(all), "the entry did not render its three placements")
        let lazy = app.staticTexts.matching(
            NSPredicate(format: "label == %@ OR value == %@", ID.placements[0], ID.placements[0]))
        print("MEASURE rule: the lazy stack's label: query count \(lazy.count), first match \(lazy.firstMatch.exists)")

        // Each placement's label is there, so the check below looks where the rules are.
        for label in ID.placements {
            XCTAssertTrue(
                all.contains { $0.elementType == .staticText && Self.words($0) == label }, "no rule labelled \(label)")
        }
        #if os(iOS)
            // A labelled rule is a heading (the contract's accessibility, role heading): its label's text carries the
            // header trait in each placement. iOS alone: the Mac's hierarchy holds no traits.
            for label in ID.placements {
                for text in all where text.elementType == .staticText && Self.words(text) == label {
                    let traits = Self.traits(text)
                    print("MEASURE rule: \(label)'s traits: \(traits.map { "\($0)" } ?? "none")")
                    guard let traits else {
                        XCTFail("the hierarchy's snapshot holds no traits for \(label): the measure is blind")
                        continue
                    }
                    XCTAssertNotEqual(
                        traits & UIAccessibilityTraits.header.rawValue, 0, "the rule labelled \(label) is no heading")
                }
            }
        #endif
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
}
