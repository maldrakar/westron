import XCTest

#if os(iOS)
    import UIKit
#endif

/// TextField's behavior that a unit test cannot reach, on the catalog's `text-field-behavior` entry, in the real app,
/// whose window holds the keyboard focus (a package test's window is never key, so SwiftUI moves no focus there): a
/// framed field at size s takes a touch or a click on its padding and within the platform's recommended target around
/// what it draws, 44 pt on iOS and 28 pt on macOS (chapter 08; the contract's `size`); on macOS none farther out, while
/// on iOS the system's touch tolerance reaches farther by itself (TextFieldVariantStyle); a multiline field and a
/// SecureField edit through the style.
///
/// The entry names the focused field in a text, `TextFieldCatalogID.focused` in WestronCatalog.
final class TextFieldBehaviorTests: XCTestCase {
    /// Must match `TextFieldCatalogID` in WestronCatalog.
    private enum ID {
        static let small = "text-field.live.small"
        static let notes = "text-field.live.notes"
        static let secure = "text-field.live.secure"
        static let search = "text-field.live.search"
        static let tag = "text-field.live.tag"
        static let focused = "text-field.live.focused"
        static let clearFocus = "text-field.live.clear-focus"
    }

    /// The small field's drawn height, `size.control.s`, its padding at the default text size, `space.200` since the
    /// capsule of 2026-11-20 (the contract's decisions/0002), and the platform's recommended target (chapter 08).
    #if os(macOS)
        private let drawnHeight: CGFloat = 24
        private let target: CGFloat = 28
    #else
        private let drawnHeight: CGFloat = 28
        private let target: CGFloat = 44
    #endif
    private let padding: CGFloat = 16

    private var app: XCUIApplication!

    @MainActor
    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-WestronEntry", "text-field-behavior", "-WestronAppearance", "light"]
        app.launch()
        XCTAssertTrue(app.staticTexts[ID.focused].waitForExistence(timeout: 30), "the entry did not render")
    }

    @MainActor
    override func tearDown() async throws {
        app.terminate()
    }

    /// A text's string: iOS puts it in the label, macOS in the value.
    @MainActor
    private var focusedName: String {
        let text = app.staticTexts[ID.focused]
        return text.label.isEmpty ? (text.value as? String ?? "") : text.label
    }

    @MainActor
    private func field(_ id: String) -> XCUIElement {
        let field = app.descendants(matching: .any)[id].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), "no field \(id)")
        return field
    }

    /// The styled fields keep the system field's role and its prompt, and take the label the product gives them. With
    /// a prompt, the system field exposes no accessibility label from its title on iOS 26.3 and macOS 26.7, with
    /// westron's style or without it (measured against an unstyled field in #30), so the product names the field with
    /// `.accessibilityLabel(_:)`, as every catalog field does (the contract's `platforms.apple`; decisions/0001, I2).
    /// Here that label reaches the styled field.
    @MainActor
    func testFieldsKeepTheirRoleAndLabel() {
        let small = app.textFields[ID.small]
        XCTAssertTrue(small.waitForExistence(timeout: 5), "the framed field is not a text field")
        XCTAssertEqual(small.placeholderValue, "Untitled")
        let secure = app.secureTextFields[ID.secure]
        XCTAssertTrue(secure.waitForExistence(timeout: 5), "the SecureField is not a secure text field")
        XCTAssertEqual(secure.placeholderValue, "Required")
        let notes = field(ID.notes)
        // A multiline field is a text view on macOS and a text field on iOS.
        XCTAssertTrue([.textField, .textView].contains(notes.elementType), "notes: \(notes.elementType.rawValue)")

        XCTAssertEqual(small.label, "List name")
        XCTAssertEqual(secure.label, "Password")
        XCTAssertEqual(notes.label, "Notes")
    }

    /// Taps or clicks a point in the app's coordinates, after taking the focus from every field.
    @MainActor
    private func press(at point: CGPoint) -> String {
        let clear = app.buttons[ID.clearFocus]
        #if os(macOS)
            clear.click()
        #else
            clear.tap()
        #endif
        XCTAssertEqual(focusedName, "Focused: none")
        // Element frames are in screen coordinates; the app's own frame is unbounded on macOS, so the offset is taken
        // from the window's origin.
        let window = app.windows.firstMatch
        let coordinate = window.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: point.x - window.frame.minX, dy: point.y - window.frame.minY))
        #if os(macOS)
            coordinate.click()
        #else
            coordinate.tap()
        #endif
        _ = app.staticTexts[ID.focused].waitForExistence(timeout: 1)
        return focusedName
    }

    /// The small field's drawn frame, its padding included, and the system field's frame inside it, from the element's
    /// frame, which is a different one on each platform, as the glyph test below reads it too (measured in #132 against
    /// the window's screenshot, on iOS 26.3 and macOS 26.7.1):
    /// - iOS: the drawn field, padding included: (16, 169.7, 370 × 28), exactly the fill; the system field is it less
    ///   the padding at each side, where the prompt starts.
    /// - macOS: the system field's, 18 pt high and 1 pt wider at each side than its laid out frame: (531, 362, 666 ×
    ///   18) in a fill of (516, 359, 696 × 24). The drawn field is it grown by the padding less that point and centered
    ///   in the drawn height.
    /// The element's height says which of the two it is, so a change in either fails here, not in a tap that lands
    /// outside the field and passes on the system's touch tolerance (#132).
    @MainActor
    private var smallField: (drawn: CGRect, system: CGRect) {
        let frame = field(ID.small).frame
        #if os(iOS)
            XCTAssertEqual(frame.height, drawnHeight, accuracy: 0.5, "not the drawn field: \(frame)")
            return (frame, frame.insetBy(dx: padding, dy: 0))
        #else
            XCTAssertLessThan(frame.height, drawnHeight, "not the system field: \(frame)")
            let outset = padding - 1
            let drawn = CGRect(
                x: frame.minX - outset, y: frame.midY - drawnHeight / 2, width: frame.width + 2 * outset,
                height: drawnHeight)
            return (drawn, frame)
        #endif
    }

    /// A touch or a click in the padding, inside the drawn field and outside the system field, at the middle of the
    /// padding at each side, focuses the field, as one on the system field does (#30, #132).
    @MainActor
    func testATouchOrClickOnThePaddingFocusesTheField() {
        let (drawn, system) = smallField
        let start = CGPoint(x: (drawn.minX + system.minX) / 2, y: drawn.midY)
        let end = CGPoint(x: (system.maxX + drawn.maxX) / 2, y: drawn.midY)
        for (point, side) in [(start, "start"), (end, "end")] {
            XCTAssertTrue(drawn.contains(point), "the \(side)'s point \(point) is outside the drawn field \(drawn)")
            XCTAssertFalse(system.contains(point), "the \(side)'s point \(point) is in the system field \(system)")
            XCTAssertEqual(press(at: point), "Focused: small", "the padding at the \(side), at \(point) in \(drawn)")
        }
        XCTAssertEqual(press(at: CGPoint(x: drawn.midX, y: drawn.midY)), "Focused: small", "the system field")
    }

    /// A field's glyphs (the contract's decisions/0003, #115) stand at its padding, `space.250` at size m, and
    /// `container.gap`, `space.100`, from its text: a touch or a click on one focuses the field, as one on the padding
    /// does (the style's hit area takes the whole field). The glyphs are about 17 to 20 pt wide at body.regular; the
    /// points are 6 pt into each: the magnifier at the search field's start, the number sign at the tag field's end.
    @MainActor
    func testATouchOrClickOnAGlyphFocusesTheField() {
        let search = field(ID.search).frame
        let tag = field(ID.tag).frame
        let into: CGFloat = 6
        #if os(iOS)
            // On iOS the element's frame is the drawn field, padding included (measured: the small field's is the
            // page's width less its margins), so a glyph starts at the padding.
            let padding: CGFloat = 20
            let start = search.minX + padding + into
            let end = tag.maxX - padding - into
        #else
            // On macOS it is the system field's, beside the glyph, so a glyph ends at the gap before it.
            let gap: CGFloat = 8
            let start = search.minX - gap - into
            let end = tag.maxX + gap + into
        #endif
        XCTAssertEqual(
            press(at: CGPoint(x: start, y: search.midY)), "Focused: search", "the magnifier at the start, in \(search)")
        XCTAssertEqual(
            press(at: CGPoint(x: end, y: tag.midY)), "Focused: tag", "the number sign at the end, in \(tag)")
    }

    /// The search field is one: the product gives it the trait, and its label. Its glyphs are decoration, hidden from
    /// assistive technology: the page exposes no image.
    @MainActor
    func testTheSearchFieldIsOneAndItsGlyphsAreHidden() {
        let search = field(ID.search)
        XCTAssertEqual(search.label, "Search")
        #if os(iOS)
            XCTAssertTrue(app.searchFields[ID.search].exists, "not a search field: \(search.elementType.rawValue)")
        #else
            // The trait makes the field a search field on macOS too (measured with Xcode 27.1 on macOS 26.7.1).
            XCTAssertEqual(search.elementType, .searchField, "macOS: \(search.elementType.rawValue)")
        #endif
        XCTAssertEqual(app.images.count, 0, "images on the page: \(app.images.allElementsBoundByIndex.map(\.label))")
    }

    /// Every element under `element`, down to the fields, whose own parts are not walked: a multi-line field's text
    /// view lists elements of its own, such as its scroll indicator.
    private static func descendants(of element: XCUIElementSnapshot) -> [XCUIElementSnapshot] {
        element.children.flatMap { child in
            [child] + (fieldTypes.contains(child.elementType) ? [] : descendants(of: child))
        }
    }

    private static let fieldTypes: [XCUIElement.ElementType] = [.textField, .searchField, .secureTextField, .textView]

    /// One line of what a snapshot of the hierarchy holds for an element.
    private static func line(_ element: XCUIElementSnapshot) -> String {
        "type \(element.elementType.rawValue), label \"\(element.label)\", id \"\(element.identifier)\", "
            + "value \"\(element.value.map { "\($0)" } ?? "")\", frame \(element.frame)"
    }

    /// A field with a glyph lays out a line of its text role that it never draws (TextFieldVariantStyle), and that line
    /// is no element: on the catalog's `text-field-glyphs` entry, no element of type other with no value and nothing
    /// under it, unnamed or named as a field is, stands within a field's frame or has no size, in the scroll view's
    /// plain stack or in its lazy stack at the end. Measured on iOS 26.3 before #205, with the line hidden alone, in
    /// the lazy stack, directly in the window and in a `List`'s cell, not in the plain stack: beside a field with no
    /// label of the product's, such an element with no name, 11.3 × 20.3 pt at the field's leading padding; beside a
    /// field the product names with `.accessibilityLabel(_:)`, as the catalog's are, one with the field's name and no
    /// size. The page holds no field under its scroll view (TextFieldGlyphsPage), so the lazy stack's stands for them.
    /// macOS: the line is hidden alone there (`DecorativeGlyph`), and no such element stands: the CI runner, macOS
    /// 27.0.1, runs 46349297499 and 46385622583 (2026-11-30), where the test passed; there a framed field's frame is
    /// its text area alone (TextFieldAccessibilityFrameTests), so an unnamed element at its padding would stand
    /// outside it, and is not measured. Every field and every such element is printed.
    @MainActor
    func testTheMeasuringLineIsNoElement() throws {
        app.terminate()
        app = XCUIApplication()
        // At the end of the scroll content, so that the lazy stack's field is laid out.
        app.launchArguments = [
            "-WestronEntry", "text-field-glyphs", "-WestronAppearance", "light", "-WestronScrollAnchor", "1",
        ]
        app.launch()
        XCTAssertTrue(
            app.staticTexts.matching(
                NSPredicate(format: "label == %@ OR value == %@", "in a lazy stack, size m", "in a lazy stack, size m")
            ).firstMatch.waitForExistence(timeout: 30), "the entry did not render its lazy stack")
        let all = Self.descendants(of: try app.snapshot())
        let fields = all.filter { Self.fieldTypes.contains($0.elementType) }
        for field in fields { print("MEASURE text field: field: " + Self.line(field)) }
        // The search field, the six of the variants and the lazy stack's.
        XCTAssertGreaterThanOrEqual(fields.count, 8, "the entry holds fewer fields than its samples")
        let names = Set(fields.map(\.label))
        let lines = all.filter { element in
            element.elementType == .other && "\(element.value ?? "")".isEmpty && element.children.isEmpty
                && (element.label.isEmpty || names.contains(element.label))
                && (element.frame.isEmpty || fields.contains { $0.frame.contains(element.frame) })
        }
        for element in lines { print("MEASURE text field: a line's element: " + Self.line(element)) }
        XCTAssertEqual(lines.map(Self.line), [], "a field's hidden line is an element")
    }

    @MainActor
    func testTheSmallFieldTakesTheTargetAroundWhatItDraws() {
        let drawn = smallField.drawn
        // How far the target reaches past the drawn edge: 8 pt on iOS, 2 pt on macOS.
        let reach = (target - drawnHeight) / 2
        let x = drawn.midX
        #if os(macOS)
            // Inside the 28 pt target, 1 pt short of its edge; a click lands only where a view is, so no farther.
            XCTAssertEqual(
                press(at: CGPoint(x: x, y: drawn.minY - reach + 1)), "Focused: small", "within the target above")
            XCTAssertEqual(
                press(at: CGPoint(x: x, y: drawn.maxY + reach - 1)), "Focused: small", "within the target below")
            XCTAssertEqual(
                press(at: CGPoint(x: x, y: drawn.minY - reach - 3)), "Focused: none", "past the target above")
        #else
            // At the edge of the 44 pt target, 8 pt past the drawn edge, above and below; the touch tolerance gives
            // up well before 24 pt. A one-off probe of #30 found it reaching 16 pt and not 18 pt.
            XCTAssertEqual(press(at: CGPoint(x: x, y: drawn.minY - reach)), "Focused: small", "the target's top edge")
            XCTAssertEqual(
                press(at: CGPoint(x: x, y: drawn.maxY + reach)), "Focused: small", "the target's bottom edge")
            XCTAssertEqual(press(at: CGPoint(x: x, y: drawn.minY - 24)), "Focused: none", "24 pt above the field")
        #endif
    }

    /// Size m is drawn 36 pt tall on iOS (#85), below the 44 pt target: a tap 4 pt past its drawn edge, above and
    /// below, at the target's edge, focuses the field, as at size s. The secure field is the page's framed field at m.
    /// macOS draws m at 32 pt, above its target of 28.
    @MainActor
    func testTheMediumFieldTakesTheTargetAroundWhatItDraws() throws {
        #if os(macOS)
            throw XCTSkip("macOS draws size m above its target")
        #else
            let drawnHeight: CGFloat = 36
            let frame = field(ID.secure).frame
            let reach = (target - drawnHeight) / 2
            XCTAssertEqual(reach, 4, accuracy: 0.01)
            let top = frame.midY - drawnHeight / 2
            let bottom = frame.midY + drawnHeight / 2
            XCTAssertEqual(
                press(at: CGPoint(x: frame.midX, y: top - reach)), "Focused: secure", "the target's top edge")
            XCTAssertEqual(
                press(at: CGPoint(x: frame.midX, y: bottom + reach)), "Focused: secure", "the target's bottom edge")
        #endif
    }

    /// The system field's own touches and clicks through the style. iOS: a double tap selects a word, with the
    /// selection's handles and the edit menu; a long press on a focused field shows the edit menu; a long press on an
    /// empty field shows it with Paste, how a person pastes into an empty field. macOS: a right click shows the field's
    /// context menu. A bisect in #30 found the styled fields behaving as an unstyled field with the same modifiers in
    /// every case, with each piece of the style removed in turn, and on macOS the same context menus for styled and
    /// unstyled fields; a long press on an unfocused field with text shows no menu on either, the system's behavior.
    /// A long press right after the tap that focuses a field, or after a selection was dismissed, also showed none;
    /// the test waits a second between them and presses before it selects. Menus are found by their items' type, not
    /// their labels, which follow the simulator's language.
    @MainActor
    func testTheFieldKeepsItsOwnTouches() {
        #if os(iOS)
            UIPasteboard.general.string = "pasted"
            // Taking the focus away dismisses a menu and a selection. A tap on the page's title first closes a menu
            // that covers the Clear focus button: with the iOS control heights of #85 the secure field's AutoFill
            // menu opens over it, and the tap opened its submenu instead.
            func clearFocus() {
                app.staticTexts["TextField · live"].tap()
                app.buttons[ID.clearFocus].tap()
                _ = app.menuItems.firstMatch.waitForNonExistence(timeout: 5)
            }
            // An empty field, unfocused: Paste.
            clearFocus()
            field(ID.small).press(forDuration: 1.2)
            XCTAssertTrue(
                app.menuItems.firstMatch.waitForExistence(timeout: 5), "a long press on an empty field showed no menu")
            for id in [ID.small, ID.secure, ID.notes] {
                let field = field(id)
                clearFocus()
                field.tap()
                sleep(1)
                field.press(forDuration: 1.2)
                XCTAssertTrue(
                    app.menuItems.firstMatch.waitForExistence(timeout: 5), "\(id): a long press showed no edit menu")
            }
            clearFocus()
            field(ID.notes).doubleTap()
            let selection = app.otherElements["_UITextSelectionRangeAdjustmentContainerView"]
            XCTAssertTrue(selection.waitForExistence(timeout: 5), "a double tap selected no word")
            XCTAssertTrue(app.menuItems.firstMatch.waitForExistence(timeout: 5), "a double tap showed no edit menu")
        #else
            // The menu bar's items are menu items too, so a context menu shows as more of them. Only a multiline
            // field's context menu reaches the accessibility tree: on a single-line field, styled or unstyled alike, a
            // right click adds no items there (measured against unstyled fields in #30), so it is not asserted.
            let menuBarItems = app.menuItems.count
            field(ID.notes).rightClick()
            let opened = NSPredicate { _, _ in self.app.menuItems.count > menuBarItems }
            XCTAssertEqual(
                XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: opened, object: nil)], timeout: 5),
                .completed, "a right click showed no context menu")
            app.typeKey(.escape, modifierFlags: [])
        #endif
    }

    @MainActor
    func testMultilineAndSecureFieldsEdit() throws {
        try skipUnlessTheKeyboardTypesLatin()
        let notes = field(ID.notes)
        #if os(macOS)
            notes.click()
        #else
            notes.tap()
        #endif
        XCTAssertEqual(focusedName, "Focused: notes")
        notes.typeText(" eggs ")
        XCTAssertTrue((notes.value as? String ?? "").contains(" eggs "), "notes: \(notes.value ?? "nil")")

        let secure = field(ID.secure)
        #if os(macOS)
            secure.click()
        #else
            secure.tap()
        #endif
        XCTAssertEqual(focusedName, "Focused: secure")
        secure.typeText("abc")
        XCTAssertEqual((secure.value as? String ?? "").count, 3, "secure: \(secure.value ?? "nil")")
    }
}
