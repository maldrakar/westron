import XCTest

#if os(iOS)
    import UIKit
#endif

/// Button's behavior that a unit test cannot reach, on the catalog's `button-behavior` entry: a loading button refuses
/// presses and stays enabled; an icon-only button reads as its title; the hit area of a small button; hover at the
/// drawn shape on macOS.
///
/// The entry counts accepted presses in a text, `ButtonCatalogID.count` in WestronCatalog, and says which buttons the
/// style draws under the pointer in another, `ButtonCatalogID.hover`.
final class ButtonBehaviorTests: XCTestCase {
    /// Must match `ButtonCatalogID` in WestronCatalog.
    private enum ID {
        static let rest = "button.live.rest"
        static let loading = "button.live.loading"
        static let loadingWithoutIcon = "button.live.loading-without-icon"
        static let loadingToggle = "button.live.loading-toggle"
        static let accessibilityPress = "button.live.accessibility-press"
        static let export = "button.live.export"
        static let small = "button.live.small"
        static let iconOnly = "button.live.icon-only"
        static let firstNeighbor = "button.live.neighbor-first"
        static let secondNeighbor = "button.live.neighbor-second"
        static let neighbors = "button.live.neighbors"
        static let count = "button.live.count"
        static let large = "button.live.large"
        static let hover = "button.live.hover"
        static let menuTrigger = "button.live.menu"
        static let menuLoading = "button.live.menu-loading"
        static let menuDisabled = "button.live.menu-disabled"
        static let menuSummary = "button.live.menu-summary"
        static let menuOverRow = "button.live.menu-over-row"
        static let menuOverRowSummary = "button.live.menu-over-row-summary"
    }

    private var app: XCUIApplication!

    @MainActor
    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-WestronEntry", "button-behavior"]
        app.launch()
        XCTAssertTrue(app.staticTexts[ID.count].waitForExistence(timeout: 30), "the entry did not render")
    }

    @MainActor
    override func tearDown() async throws {
        app.terminate()
    }

    /// A text's string: iOS puts it in the label, macOS in the value.
    @MainActor
    private func text(_ id: String) -> String {
        let text = app.staticTexts[id]
        return text.label.isEmpty ? (text.value as? String ?? "") : text.label
    }

    @MainActor
    private var accepted: Int {
        Int(text(ID.count).split(separator: " ").last ?? "") ?? -1
    }

    /// Reads `read` until `done` holds of what it returns, every 0.1 s for at most `timeout` seconds, and returns the
    /// last read. For a state an action changes: the change reaches the accessibility hierarchy after XCUITest's tap
    /// or click returns, later on a slow runner, and a single read at once may see the state before it (the nightly
    /// run 46234038578 read Publish still loading after the toggle's tap, #153). A wait for what is asserted, not a
    /// pause: it ends as soon as the state holds, and a state that never comes still fails the assertion after it.
    @MainActor
    private func eventually<T>(_ read: () -> T, timeout: TimeInterval = 5, until done: (T) -> Bool) -> T {
        let deadline = Date().addingTimeInterval(timeout)
        var value = read()
        while !done(value), Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
            value = read()
        }
        return value
    }

    /// The count of accepted presses once it reads `expected`, or what it reads after 5 s (`eventually`).
    @MainActor
    private func accepted(reaching expected: Int) -> Int {
        eventually({ accepted }, until: { $0 == expected })
    }

    @MainActor
    private func button(_ id: String) -> XCUIElement {
        let button = app.buttons[id]
        XCTAssertTrue(button.waitForExistence(timeout: 5), "no button \(id)")
        return button
    }

    @MainActor
    private func press(_ element: XCUIElement) {
        #if os(macOS)
            element.click()
        #else
            element.tap()
        #endif
    }

    @MainActor
    private func press(_ coordinate: XCUICoordinate) {
        #if os(macOS)
            coordinate.click()
        #else
            coordinate.tap()
        #endif
    }

    /// Takes Publish, "Publish now" and Export out of loading, and waits until each of them reads so, within 10 s
    /// (`eventually`).
    @MainActor
    private func stopLoading() {
        let toggle = app.descendants(matching: .any)[ID.loadingToggle].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        #if os(macOS)
            toggle.click()
        #else
            if toggle.switches.firstMatch.exists { toggle.switches.firstMatch.tap() } else { toggle.tap() }
        #endif
        for id in [ID.loading, ID.loadingWithoutIcon, ID.export] {
            let value = eventually({ button(id).value as? String ?? "" }, timeout: 10, until: \.isEmpty)
            XCTAssertEqual(value, "", "\(id) is still loading")
        }
    }

    @MainActor
    func testRestingButtonAcceptsAPress() {
        XCTAssertEqual(accepted, 0)
        press(button(ID.rest))
        XCTAssertEqual(accepted(reaching: 1), 1)
    }

    /// A `SwiftUI.Menu` outside a system bar styled with `.buttonStyle(.secondary, size: .l, iconOnly: true, floating:
    /// true)` draws Button's size l circle, opens the native system menu on a single tap/click, runs its menu item,
    /// and refuses opening while loading or disabled (#313).
    @MainActor
    func testStyledMenuTriggerOpensMenuAndRespectsLoadingAndDisabled() {
        XCTAssertEqual(text(ID.menuSummary), "Menu actions: 0")
        let trigger = app.descendants(matching: .any)[ID.menuTrigger].firstMatch
        XCTAssertTrue(trigger.waitForExistence(timeout: 5), "no styled menu trigger")
        reveal(trigger)
        #if os(macOS)
            let expectedSide: CGFloat = 40
        #else
            let expectedSide: CGFloat = 50
        #endif
        XCTAssertEqual(trigger.frame.width, expectedSide, accuracy: 1.0)
        XCTAssertEqual(trigger.frame.height, expectedSide, accuracy: 1.0)
        XCTAssertEqual(trigger.label, "More")

        // Single press opens the system menu and activating an item runs its action.
        press(trigger)
        let rename: XCUIElement
        #if os(macOS)
            rename = app.menuItems["Rename"].firstMatch
        #else
            rename = app.buttons["Rename"].firstMatch
        #endif
        XCTAssertTrue(rename.waitForExistence(timeout: 5), "the styled Menu did not open its native menu on press")
        press(rename)
        XCTAssertEqual(
            eventually({ self.text(ID.menuSummary) }, until: { $0 == "Menu actions: 1" }), "Menu actions: 1",
            "activating a menu item inside the styled Menu did not run its action")

        // Loading menu: stays enabled, announces "Loading", and refuses to open.
        let loadingMenu = button(ID.menuLoading)
        reveal(loadingMenu)
        XCTAssertTrue(loadingMenu.isEnabled, "loading menu should stay enabled")
        XCTAssertEqual(loadingMenu.value as? String, "Loading", "loading menu should announce Loading")
        press(loadingMenu)
        XCTAssertFalse(
            app.descendants(matching: .any)["Should not open"].waitForExistence(timeout: 1),
            "loading menu opened on press")

        // Disabled menu: unavailable and refuses to open.
        let disabledMenu = app.descendants(matching: .any)[ID.menuDisabled].firstMatch
        XCTAssertTrue(disabledMenu.waitForExistence(timeout: 5), "no disabled menu trigger")
        reveal(disabledMenu)
        XCTAssertFalse(disabledMenu.isEnabled, "disabled menu should be disabled")
        press(disabledMenu)
        XCTAssertFalse(
            app.descendants(matching: .any)["Should not open"].waitForExistence(timeout: 1),
            "disabled menu opened on press")

        // Floating icon-only Menu over a pressable ListRow: pressing 2 pt inside every drawn edge opens the menu and
        // never passes the tap through to the row beneath it (#313).
        let overRow = app.descendants(matching: .any)[ID.menuOverRow].firstMatch
        XCTAssertTrue(overRow.waitForExistence(timeout: 5), "no menu over row")
        reveal(overRow)
        let frame = overRow.frame
        XCTAssertEqual(frame.width, expectedSide, accuracy: 1.0)
        XCTAssertEqual(frame.height, expectedSide, accuracy: 1.0)
        let edgePoints: [(String, CGFloat, CGFloat)] = [
            ("top", frame.width / 2, 2),
            ("bottom", frame.width / 2, frame.height - 2),
            ("left", 2, frame.height / 2),
            ("right", frame.width - 2, frame.height / 2),
        ]
        var expectedActions = 1
        for (edge, x, y) in edgePoints {
            press(overRow.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)))
            let editItem: XCUIElement
            #if os(macOS)
                editItem = app.menuItems["Edit item"].firstMatch
            #else
                editItem = app.buttons["Edit item"].firstMatch
            #endif
            XCTAssertTrue(
                editItem.waitForExistence(timeout: 5),
                "pressing 2 pt inside the \(edge) edge of the floating Menu over a ListRow did not open the menu (frame \(frame))"
            )
            press(editItem)
            expectedActions += 1
            XCTAssertEqual(
                eventually({ self.text(ID.menuSummary) }, until: { $0 == "Menu actions: \(expectedActions)" }),
                "Menu actions: \(expectedActions)",
                "menu item did not run after pressing \(edge) edge")
        }
        XCTAssertEqual(
            text(ID.menuOverRowSummary), "Row behind menu: 0",
            "taps inside the floating Menu trigger passed through to the ListRow beneath it")
    }

    /// Size m is drawn 36 pt tall on iOS (#85), below size.target.minimum, 44: a tap 4 pt below what is drawn, at the
    /// target's edge, must reach it, through the system's touch tolerance as at size s. The button below it in the
    /// page is loading and refuses presses, so a press counted is this button's. macOS draws m at 32 pt, above its
    /// target, and takes clicks in what it draws (testSmallButtonHitArea).
    @MainActor
    func testMediumButtonHitAreaOnTouch() throws {
        #if os(macOS)
            throw XCTSkip("macOS draws size m above its target")
        #else
            let rest = button(ID.rest)
            XCTAssertEqual(rest.frame.height, 36, accuracy: 0.5)
            press(rest.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 0, dy: 4)))
            XCTAssertEqual(
                accepted(reaching: 1), 1,
                "a tap 4 pt below the drawn size m button, at the target's edge, did not reach it")
        #endif
    }

    /// Publish has an icon, which the indicator replaces; "Publish now" has a label and no icon, which stays whole after
    /// the indicator while the button widens (P13).
    @MainActor
    func testLoadingButtonRefusesTouchAndPointerAndStaysEnabled() {
        // Not announced or treated as unavailable: enabled, with its whole label and "Loading" as its value.
        for (id, label) in [(ID.loading, "Publish"), (ID.loadingWithoutIcon, "Publish now")] {
            let loading = button(id)
            XCTAssertTrue(loading.isEnabled, "\(label) is not enabled")
            XCTAssertEqual(loading.label, label)
            XCTAssertEqual(loading.value as? String, "Loading", "\(label) is not announced as loading")
            press(loading)
            press(loading)
            XCTAssertEqual(accepted, 0, "\(label), loading, accepted a touch or a click")
        }
        XCTAssertEqual(button(ID.rest).value as? String ?? "", "")
        // The control: the same input reaches a button at rest.
        press(button(ID.rest))
        XCTAssertEqual(accepted(reaching: 1), 1)
    }

    /// A label without an icon gets the indicator before it while loading, and the button widens by the indicator and
    /// the gap (P13); a label with an icon keeps its width, the indicator in the icon's place. The widths at rest are
    /// read once the frames show what is asserted, within 5 s (`eventually`), not in one read right after the toggle.
    @MainActor
    func testLoadingWithoutAnIconWidensTheButton() {
        let withoutIcon = button(ID.loadingWithoutIcon).frame.width
        let withIcon = button(ID.loading).frame.width
        stopLoading()
        // The indicator alone is wider than this, at any text size.
        let restWithoutIcon = eventually(
            { button(ID.loadingWithoutIcon).frame.width }, until: { withoutIcon - $0 > 10 })
        XCTAssertGreaterThan(withoutIcon - restWithoutIcon, 10, "Publish now did not widen while loading")
        let restWithIcon = eventually({ button(ID.loading).frame.width }, until: { abs($0 - withIcon) <= 0.5 })
        XCTAssertEqual(restWithIcon, withIcon, accuracy: 0.5, "Publish changed its width")
    }

    /// VoiceOver, Switch Control and Voice Control press a button through the accessibility API: AXPress on macOS,
    /// `accessibilityActivate()` on iOS. The runner is not trusted for that API, so the catalog makes the press itself,
    /// on the own accessibility elements of Publish (with an icon) and "Publish now" (without one), when its test
    /// control is pressed. `.loading(_:)` refuses it.
    @MainActor
    func testLoadingButtonRefusesTheAccessibilityPress() {
        let trigger = button(ID.accessibilityPress)
        press(trigger)
        XCTAssertEqual(
            eventually({ trigger.value as? String }, until: { $0 == "pressed, pressed" }), "pressed, pressed",
            "the catalog did not find both buttons' accessibility elements")
        press(trigger)
        XCTAssertEqual(accepted, 0, "an accessibility press triggered a loading button")
        // The control: out of loading, the same press reaches both.
        stopLoading()
        press(trigger)
        XCTAssertEqual(
            accepted(reaching: 2), 2, "an accessibility press did not reach the buttons at rest: \(trigger.value ?? "")"
        )
    }

    /// Return triggers the window's default action, which the live "Publish" button is
    /// (`.keyboardShortcut(.defaultAction)`, set outside `.loading(_:)`): it does at rest, and does not while loading,
    /// since `.loading(_:)` takes the shortcut away. ⌘E triggers Export, whose shortcut the catalog drops while it
    /// loads itself, the way a product may.
    ///
    /// macOS only. In the iOS 26.3 simulator `typeKey` reaches no shortcut, not even a system `.borderedProminent`
    /// button's default action, so the iOS (iPad hardware keyboard) behavior is not measured.
    @MainActor
    func testKeyboardShortcutsWhileLoading() throws {
        #if os(macOS)
            try skipUnlessTheKeyboardTypesLatin()
            app.windows.firstMatch.click()
            app.typeKey(.return, modifierFlags: [])
            XCTAssertEqual(accepted, 0, "Return triggered a loading default button")
            // A product that drops the shortcut while loading: ⌘E does nothing.
            app.typeKey("e", modifierFlags: .command)
            XCTAssertEqual(accepted, 0, "⌘E triggered Export while its shortcut is dropped")
            // The control: out of loading, both keys trigger their buttons.
            stopLoading()
            app.typeKey(.return, modifierFlags: [])
            XCTAssertEqual(accepted(reaching: 1), 1, "Return did not trigger the default button at rest")
            app.typeKey("e", modifierFlags: .command)
            XCTAssertEqual(accepted(reaching: 2), 2, "⌘E did not trigger Export at rest")
        #else
            throw XCTSkip("the iOS simulator's typeKey reaches no keyboard shortcut")
        #endif
    }

    /// An icon-only button reads as its title, a button and nothing else: the checkmark symbol's own trait does not
    /// leak ("Selected").
    @MainActor
    func testIconOnlyButtonReadsAsItsTitle() {
        let iconOnly = button(ID.iconOnly)
        XCTAssertEqual(iconOnly.label, "Save")
        XCTAssertEqual(iconOnly.elementType, .button)
        XCTAssertFalse(iconOnly.isSelected, "the icon-only button reads as selected")
        XCTAssertEqual(iconOnly.value as? String ?? "", "")
        press(iconOnly)
        XCTAssertEqual(accepted(reaching: 1), 1)
    }

    /// A size s button is drawn smaller than the recommended target, size.target.minimum: 28 pt tall on iOS (target
    /// 44, 8 pt past each edge; 32 pt before #85), 24 on macOS (target 28). The hit area the contract gives it differs
    /// by platform.
    ///
    /// iOS: a tap 8 pt below what is drawn, at the target's edge, must reach it. The hit area is the system's touch
    /// tolerance, which westron does not grow (ButtonVariantStyle.swift), and the test fails if the platform ever covers
    /// less than the target. With no other control near, the tolerance reached 16 to 19 pt past a button of size s or m
    /// on both iOS 26.3 and 27.0 (#102). A control closer than about 16 pt shares the gap with the button, which gets
    /// only part of it: in the measured cases 10 pt of a 20 pt gap, 7 of 16, and 8 (iOS 26.3) or 7.67 (27.0) of the
    /// 12 pt gap to the page's Toggle row, then below "Add". This tap sat on the boundary between the button's share and
    /// the row's, one pixel nearer the button on 27.0, and failed there. The page now keeps every other control clear of
    /// the tap ("Add" is the last button, the Toggle row above the buttons), so the test measures the system's
    /// tolerance, not the arbitration with a neighbor, and the first assertion guards that: no other control within
    /// 16 pt of the tap.
    ///
    /// macOS: the hit area is the drawn button, 24 pt, not the target (the contract's `platforms.apple.macos`, the
    /// owner's decision of 2026-11-18, #75). A click 1.5 pt inside its bottom edge, off the label of this secondary
    /// button, reaches it; a click 1.5 pt below it, inside what the target would cover, and one 3 pt below, past the
    /// target, miss. Every variant, size and icon-only is clicked the same way in ButtonHitAreaTests.
    @MainActor
    func testSmallButtonHitArea() throws {
        let small = button(ID.small)
        func pressBelow(_ below: CGFloat) {
            press(
                small.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 0, dy: below)))
        }
        #if os(macOS)
            // The element's frame is the drawn button's, which the clicks are measured from.
            XCTAssertEqual(small.frame.height, 24, accuracy: 0.5)
            pressBelow(-1.5)
            XCTAssertEqual(
                accepted(reaching: 1), 1, "a click 1.5 pt inside the drawn button's bottom edge did not reach it")
            // Past the double-click interval, so the next click is not taken as the second of a pair.
            Thread.sleep(forTimeInterval: NSEvent.doubleClickInterval)
            pressBelow(1.5)
            XCTAssertEqual(accepted, 1, "a click 1.5 pt below the drawn button reached it")
            Thread.sleep(forTimeInterval: NSEvent.doubleClickInterval)
            pressBelow(3)
            XCTAssertEqual(accepted, 1, "a click 3 pt below the drawn button reached it")
        #else
            XCTAssertEqual(small.frame.height, 28, accuracy: 0.5)
            // The precondition: no other control within 16 pt of the tap, or the tap measures the neighbor's share.
            let tap = CGPoint(x: small.frame.midX, y: small.frame.maxY + 8)
            let controls: Set<XCUIElement.ElementType> = [
                .button, .switch, .toggle, .textField, .secureTextField, .slider, .stepper, .link, .segmentedControl,
            ]
            func near(_ element: XCUIElementSnapshot) -> [String] {
                let frame = element.frame
                let dx = max(frame.minX - tap.x, 0, tap.x - frame.maxX)
                let dy = max(frame.minY - tap.y, 0, tap.y - frame.maxY)
                let isNear =
                    controls.contains(element.elementType) && element.identifier != ID.small
                    && (dx * dx + dy * dy).squareRoot() < 16
                return (isNear ? ["\(element.identifier) \(element.frame)"] : []) + element.children.flatMap(near)
            }
            let crowding = try near(app.snapshot())
            XCTAssertEqual(crowding, [], "a control within 16 pt of the tap 8 pt below \"Add\" shares its tolerance")
            pressBelow(8)
            XCTAssertEqual(
                accepted(reaching: 1), 1, "a tap 8 pt below the drawn button, at the target's edge, did not reach it")
        #endif
    }

    // MARK: - Hover at the drawn shape (#130)

    /// Where the pointer went over one button, and what the hover readout said there.
    private struct HoverOutcome {
        let place: String
        let expected: Bool
        let readout: String
    }

    /// Moves the pointer to `place` and waits on the readout `id`: when `expected`, until it reads "hover: `name`",
    /// within 5 s; otherwise for 1 s, in which it must never read so. Returns what it reads after the wait.
    @MainActor
    private func hover(_ place: XCUICoordinate, readout id: String, name: String, expected: Bool) -> String {
        place.hover()
        let hovered = "hover: \(name)"
        let predicate = NSPredicate(format: "label == %@ OR value == %@", hovered, hovered)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: app.staticTexts[id])
        expectation.isInverted = !expected
        _ = XCTWaiter().wait(for: [expectation], timeout: expected ? 5 : 1)
        return text(id)
    }

    /// Moves the pointer onto `away` and waits until the readout `id` says "hover: none", within 5 s; returns what it
    /// reads then. A hover test starts here, not from wherever the test before it left the pointer: one that ends with
    /// a click at the centre of a button, on an entry the next test relaunches with the same layout, leaves the pointer
    /// on that button (the nightly run 45397745713: "hover: add" after `testFloatingButtonsAreButtonsWithTheirNames`).
    @MainActor
    private func pointerAway(on away: XCUIElement, readout id: String) -> String {
        hover(
            away.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)), readout: id, name: "none", expected: true
        )
    }

    /// Hovers one button, `element`, named `name` in the readout `id`, with the pointer: away from it (on `away`); in
    /// its frame's top-left and bottom-right corners, 2 pt in from the side and 1 pt in from the top or bottom, outside
    /// the drawn shape's round end; 1.5 pt inside the round end, on the diagonal toward the top-left corner; back in a
    /// corner; in its middle; in the other corner; away. Every shape Button draws is a capsule of radius half its
    /// height, a circle when icon-only, so each corner point lies outside it at every size. Prints each outcome,
    /// `MEASURE hover: …`, and returns them.
    @MainActor
    private func measureHover(_ element: XCUIElement, name: String, readout id: String, away: XCUIElement)
        -> [HoverOutcome]
    {
        let frame = element.frame
        let radius = frame.height / 2
        let origin = element.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate { origin.withOffset(CGVector(dx: x, dy: y)) }
        let inRoundEnd = radius - (radius - 1.5) / 2.squareRoot()
        let awayPoint = away.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let places: [(String, XCUICoordinate, Bool)] = [
            ("away", awayPoint, false),
            ("in the top-left corner", point(2, 1), false),
            ("in the bottom-right corner", point(frame.width - 2, frame.height - 1), false),
            ("inside the round end", point(inRoundEnd, inRoundEnd), true),
            ("back in the top-left corner", point(2, 1), false),
            ("in the middle", point(frame.width / 2, frame.height / 2), true),
            ("back in the bottom-right corner", point(frame.width - 2, frame.height - 1), false),
            ("away again", awayPoint, false),
        ]
        return places.map { place, coordinate, expected in
            let now = hover(coordinate, readout: id, name: name, expected: expected)
            print("MEASURE hover: \(name), frame \(frame), pointer \(place): \(now)")
            return HoverOutcome(place: place, expected: expected, readout: now)
        }
    }

    /// Fails for each outcome that differs from what is expected: "hover: `name`" inside the drawn shape, "hover:
    /// none" outside it.
    private func assertHover(_ outcomes: [(name: String, outcomes: [HoverOutcome])]) {
        for (name, list) in outcomes {
            for outcome in list {
                XCTAssertEqual(
                    outcome.readout, outcome.expected ? "hover: \(name)" : "hover: none",
                    "\(name), the pointer \(outcome.place)")
            }
        }
    }

    /// macOS: hover starts and ends at the drawn shape, not at the corners of its frame (#130). The pointer in the
    /// frame's corner, outside the capsule's round end, leaves the button at rest; 1.5 pt inside the round end, and in
    /// the middle, it is hovered. Sizes s, m and l with a label, and icon-only, a circle, at s and m. Each outcome is
    /// measured before any is asserted, and printed (`measureHover`). A guard of behaviour that held before #130 too:
    /// with `onHover` in place of `ShapeHover`, these buttons, whose interaction shape on macOS is the capsule, read no
    /// hover in their frames' corners, and this test passed (the review of #146). The test that fails without the fix
    /// is `testFloatingHoverAtTheDrawnShape`.
    @MainActor
    func testHoverAtTheDrawnShape() throws {
        #if os(macOS)
            let away = app.staticTexts[ID.count]
            XCTAssertEqual(
                pointerAway(on: away, readout: ID.hover), "hover: none", "a button is hovered with the pointer away")
            var outcomes: [(name: String, outcomes: [HoverOutcome])] = []
            for (id, name) in [
                (ID.small, "small"), (ID.rest, "rest"), (ID.large, "large"), (ID.firstNeighbor, "neighbor-first"),
                (ID.iconOnly, "icon-only"),
            ] {
                let element = button(id)
                XCTAssertTrue(element.isHittable, "\(name) is not on screen")
                outcomes.append((name, measureHover(element, name: name, readout: ID.hover, away: away)))
            }
            for id in [ID.firstNeighbor, ID.iconOnly] {
                XCTAssertEqual(button(id).frame.width, button(id).frame.height, accuracy: 0.5, "\(id) is not a circle")
            }
            assertHover(outcomes)
        #else
            throw XCTSkip("a pointer's hover is measured on macOS")
        #endif
    }

    // MARK: - Floating (#121, decisions/0015), on the `button-floating` entry

    /// Must match `ButtonFloatingID` in WestronCatalog.
    private enum FloatingID {
        static let back = "button.floating.live.back"
        static let more = "button.floating.live.more"
        static let add = "button.floating.live.add"
        static let disabled = "button.floating.live.disabled"
        static let count = "button.floating.live.count"
        static func overList(_ size: String) -> String { "button.floating.over-list.\(size)" }
        static let overListRow = "button.floating.over-list.row"
        static let overListCount = "button.floating.over-list.count"
        static let atRestTertiary = "button.floating.at-rest.tertiary"
        static let atRestTertiaryIconOnly = "button.floating.at-rest.tertiary-icon-only"
        static let atRestSecondaryIconOnly = "button.floating.at-rest.secondary-icon-only"
        static let atRestTertiaryLarge = "button.floating.at-rest.tertiary-l"
        static let atRestTertiaryIconOnlyLarge = "button.floating.at-rest.tertiary-icon-only-l"
        static let inCardTertiary = "button.floating.in-card.tertiary"
        static let inCardTertiaryIconOnly = "button.floating.in-card.tertiary-icon-only"
        static let atRestCount = "button.floating.at-rest.count"
        static let hover = "button.floating.live.hover"
    }

    /// Relaunches the catalog on the `button-floating` entry.
    @MainActor
    private func launchFloating() {
        app.terminate()
        app.launchArguments = ["-WestronEntry", "button-floating"]
        app.launch()
        XCTAssertTrue(app.staticTexts[FloatingID.count].waitForExistence(timeout: 30), "the entry did not render")
    }

    @MainActor
    private var acceptedFloating: Int {
        Int(text(FloatingID.count).split(separator: " ").last ?? "") ?? -1
    }

    /// The count of accepted presses on `button-floating` once it reads `expected`, or what it reads after 5 s.
    @MainActor
    private func acceptedFloating(reaching expected: Int) -> Int {
        eventually({ acceptedFloating }, until: { $0 == expected })
    }

    /// A floating button is a button with its name, on glass (secondary) and on its fill (primary): icon-only, it
    /// reads as its title and nothing else, and a press reaches it.
    @MainActor
    func testFloatingButtonsAreButtonsWithTheirNames() {
        launchFloating()
        for (id, name, count) in [
            (FloatingID.back, "Back", 1), (FloatingID.more, "More", 2), (FloatingID.add, "Add", 3),
        ] {
            let floating = button(id)
            XCTAssertEqual(floating.label, name)
            XCTAssertEqual(floating.elementType, .button)
            XCTAssertTrue(floating.isEnabled, "\(name) is not enabled")
            XCTAssertEqual(floating.value as? String ?? "", "")
            press(floating)
            XCTAssertEqual(
                acceptedFloating(reaching: count), count, "a press on the floating \(name) did not reach it")
        }
    }

    /// macOS: a floating button's hover starts and ends at its drawn capsule too, as `testHoverAtTheDrawnShape`
    /// measures: Back, icon-only at size m, and the buttons over a list at s, m and l, on the system's glass from OS 26,
    /// and Add, a floating primary on its fill. The glass is interactive and answers the pointer itself
    /// (decisions/0015): Back's own pixels are compared, the pointer away, in the frame's corner and in the middle, and
    /// what changed is printed, `MEASURE glass: …`, not asserted, since the response is the system's.
    @MainActor
    func testFloatingHoverAtTheDrawnShape() throws {
        #if os(macOS)
            launchFloating()
            let away = app.staticTexts[FloatingID.count]
            XCTAssertEqual(
                pointerAway(on: away, readout: FloatingID.hover), "hover: none",
                "a button is hovered with the pointer away")
            var outcomes: [(name: String, outcomes: [HoverOutcome])] = []
            for (id, name) in [
                (FloatingID.back, "back"), (FloatingID.add, "add"), (FloatingID.overList("s"), "over-list-s"),
                (FloatingID.overList("m"), "over-list-m"), (FloatingID.overList("l"), "over-list-l"),
            ] {
                let element = button(id)
                XCTAssertTrue(element.isHittable, "\(name) is not on screen")
                outcomes.append((name, measureHover(element, name: name, readout: FloatingID.hover, away: away)))
            }
            // The glass's own answer to the pointer, on Back.
            let back = button(FloatingID.back)
            let awayPoint = away.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            func shot(_ place: XCUICoordinate, _ name: String) -> NSImage {
                place.hover()
                // The glass's response, and westron's fade if any, settle.
                Thread.sleep(forTimeInterval: 1)
                let image = back.screenshot().image
                let attachment = XCTAttachment(image: image)
                attachment.name = "Back, the pointer \(name)"
                attachment.lifetime = .keepAlways
                add(attachment)
                return image
            }
            let rest = shot(awayPoint, "away")
            let corner = shot(
                back.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: 2, dy: 1)),
                "in the corner")
            let middle = shot(back.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)), "in the middle")
            let restAgain = shot(awayPoint, "away again")
            for (name, image) in [("away again", restAgain), ("in the corner", corner), ("in the middle", middle)] {
                print("MEASURE glass: Back, the pointer \(name), against away: \(PixelDifference(rest, image))")
            }
            assertHover(outcomes)
        #else
            throw XCTSkip("a pointer's hover is measured on macOS")
        #endif
    }

    /// A disabled floating button on glass is announced as unavailable and takes no press.
    @MainActor
    func testDisabledFloatingButtonRefusesPresses() {
        launchFloating()
        let disabled = button(FloatingID.disabled)
        XCTAssertEqual(disabled.label, "Share")
        XCTAssertFalse(disabled.isEnabled, "the disabled floating button is enabled")
        press(disabled)
        XCTAssertEqual(acceptedFloating, 0, "a disabled floating button accepted a press")
    }

    /// A floating button keeps Button's hit area. On iOS, Back, size m icon-only on glass, is drawn 36 pt, below
    /// size.target.minimum: a tap 4 pt below what is drawn, at the target's edge, reaches it through the system's touch
    /// tolerance, as for any Button (testMediumButtonHitAreaOnTouch). On macOS the hit area is the drawn button: a
    /// click 1.5 pt inside its bottom edge reaches it, one 1.5 pt below misses (ButtonHitAreaTests clicks every size,
    /// variant and the look before OS 26).
    @MainActor
    func testFloatingButtonHitArea() {
        launchFloating()
        let back = button(FloatingID.back)
        func pressBelow(_ below: CGFloat) {
            press(
                back.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 0, dy: below)))
        }
        #if os(macOS)
            XCTAssertEqual(back.frame.height, 32, accuracy: 0.5)
            pressBelow(-1.5)
            XCTAssertEqual(
                acceptedFloating(reaching: 1), 1, "a click 1.5 pt inside the floating button's bottom edge missed it")
            Thread.sleep(forTimeInterval: NSEvent.doubleClickInterval)
            pressBelow(1.5)
            XCTAssertEqual(acceptedFloating, 1, "a click 1.5 pt below the floating button reached it")
        #else
            XCTAssertEqual(back.frame.height, 36, accuracy: 0.5)
            XCTAssertEqual(back.frame.width, 36, accuracy: 0.5)
            pressBelow(4)
            XCTAssertEqual(
                acceptedFloating(reaching: 1), 1,
                "a tap 4 pt below the floating button, at the target's edge, missed it")
        #endif
    }

    /// A floating secondary of each size on glass over a list a product presses: where a press at and a few points
    /// outside the drawn button goes, to the button or to the row beneath it (decisions/0015, the contract's
    /// `platforms.apple.ios`). Each outcome is printed, `MEASURE over a list: …`. Measured on iOS 26.3: a press 2 pt
    /// inside and half a point inside the drawn edge reaches the button at every size; 1 pt and 4 pt past it, below or
    /// beside, the row takes it at every size: over a pressable row the system's touch tolerance gives the button
    /// nothing past what it draws, so only size l, 50 pt, reaches size.target.minimum. The test holds the presses
    /// inside to the button and only prints the others, which are the system's to change.
    @MainActor
    func testFloatingButtonOverAPressableList() {
        launchFloating()
        let count = app.staticTexts[FloatingID.overListCount]
        XCTAssertTrue(count.waitForExistence(timeout: 10), "no list under floating buttons")
        func counts() -> (rows: Int, floating: Int) {
            let numbers = text(FloatingID.overListCount).split(whereSeparator: { !$0.isNumber })
            return (Int(numbers.first ?? "") ?? -1, Int(numbers.last ?? "") ?? -1)
        }
        var outcomes: [String: String] = [:]
        for size in ["s", "m", "l"] {
            let floating = button(FloatingID.overList(size))
            for (side, offset) in [
                ("inside", CGVector(dx: 0, dy: -2)), ("at the edge", CGVector(dx: 0, dy: -0.5)),
                ("just below", CGVector(dx: 0, dy: 1)), ("below", CGVector(dx: 0, dy: 4)),
                ("beside", CGVector(dx: 4, dy: 0)),
            ] {
                #if os(macOS)
                    Thread.sleep(forTimeInterval: NSEvent.doubleClickInterval)
                #endif
                let before = counts()
                let edge = side == "beside" ? CGVector(dx: 1, dy: 0.5) : CGVector(dx: 0.5, dy: 1)
                press(floating.coordinate(withNormalizedOffset: edge).withOffset(offset))
                // Until the press shows in either count, within 2 s: read at once, a press that had not arrived yet
                // would count as "nothing".
                let after = eventually(counts, timeout: 2, until: { $0 != before })
                let outcome =
                    after.floating > before.floating ? "button" : after.rows > before.rows ? "row" : "nothing"
                outcomes["\(size) \(side)"] = outcome
                print("MEASURE over a list: size \(size), \(side) \(offset): \(outcome), frame \(floating.frame)")
            }
        }
        for size in ["s", "m", "l"] {
            XCTAssertEqual(outcomes["\(size) inside"], "button", "a press inside the floating \(size) missed it")
            XCTAssertEqual(
                outcomes["\(size) at the edge"], "button", "a press at the floating \(size)'s drawn edge missed it")
        }
    }

    /// Buttons that do not float, over a pressable list and in a tappable card on `button-floating`: over the list, at
    /// size s a tertiary with a label and a tertiary icon-only, painted only at their glyphs, and a filled secondary
    /// icon-only, and at size l a tertiary with a label and one icon-only; in a card with `.contentShape(Rectangle())`
    /// and `.onTapGesture`, a tertiary of size m with a label and one of size s icon-only, as the review of #215
    /// probed. A press inside each one's drawn capsule reaches the button, not the row or the card under it: at its
    /// center, 1 pt below its top, 1 pt and half a point above its bottom, 2 pt in from either end and 1.5 pt inside its
    /// round end on the diagonal. The button's interaction shape, its frame, holds it (`ButtonSurface` in WestronUI,
    /// #152): without it, on iOS 17.5 a tertiary took a press only on its label, an icon-only one none at all, and the
    /// row took the rest; on iOS 26.3, on main before #152, presses were lost only at size l and in the card, which a
    /// test of size s alone would not catch. CI's simulator is iOS 27.0, so the test holds its value before iOS 26 only
    /// when someone runs it on an iOS 17 or 18 simulator. Each outcome is printed, `MEASURE at rest over a list: …`. On
    /// macOS the hit area is the drawn capsule, which ButtonHitAreaTests holds with clicks, so this test does not run
    /// there.
    @MainActor
    func testPressesInsideButtonsOverAPressableList() throws {
        #if os(macOS)
            throw XCTSkip("macOS: the hit area is the drawn capsule, held by ButtonHitAreaTests")
        #else
            launchFloating()
            XCTAssertTrue(
                app.staticTexts[FloatingID.atRestCount].waitForExistence(timeout: 10),
                "no buttons over the second list")
            func read() -> (rows: Int, cards: Int, buttons: Int, last: String) {
                let parts = text(FloatingID.atRestCount).components(separatedBy: ", ")
                guard parts.count == 4 else { return (-1, -1, -1, "") }
                func number(_ part: String) -> Int { Int(part.split(separator: " ").last ?? "") ?? -1 }
                return (
                    number(parts[0]), number(parts[1]), number(parts[2]), String(parts[3].dropFirst("last: ".count))
                )
            }
            var misses: [String] = []
            for id in [
                FloatingID.atRestTertiary, FloatingID.atRestTertiaryIconOnly, FloatingID.atRestSecondaryIconOnly,
                FloatingID.atRestTertiaryLarge, FloatingID.atRestTertiaryIconOnlyLarge, FloatingID.inCardTertiary,
                FloatingID.inCardTertiaryIconOnly,
            ] {
                let element = button(id)
                reveal(element)
                let frame = element.frame
                let radius = frame.height / 2
                let roundEnd = radius - (radius - 1.5) / 2.squareRoot()
                let points: [(String, CGFloat, CGFloat)] = [
                    ("center", frame.width / 2, frame.height / 2), ("1 pt below the top", frame.width / 2, 1),
                    ("1 pt above the bottom", frame.width / 2, frame.height - 1),
                    ("half a point above the bottom", frame.width / 2, frame.height - 0.5),
                    ("2 pt in from the left end", 2, frame.height / 2),
                    ("2 pt in from the right end", frame.width - 2, frame.height / 2),
                    ("1.5 pt inside the round end", roundEnd, roundEnd),
                ]
                for (name, x, y) in points {
                    let before = read()
                    press(element.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)))
                    // Until the press shows in any count, within 2 s, as `testFloatingButtonOverAPressableList`.
                    let after = eventually(read, timeout: 2, until: { $0 != before })
                    let outcome =
                        after.buttons > before.buttons
                        ? (after.last == id ? "button" : "another button, \(after.last)")
                        : after.rows > before.rows ? "row" : after.cards > before.cards ? "card" : "nothing"
                    print("MEASURE at rest over a list: \(id), \(name) (\(x), \(y)): \(outcome), frame \(frame)")
                    if outcome != "button" { misses.append("\(id), \(name): \(outcome)") }
                }
            }
            XCTAssertEqual(misses, [], "a press inside a drawn button over the list or in the card missed it")
        #endif
    }

    /// Scrolls the page until the whole of `element` stands inside the window, away from the status bar and the home
    /// indicator, as ListRowBehaviorTests does: a press at a coordinate does not scroll, and the card stands below the
    /// list. A slow drag of a fifth of the window, not a swipe, so that the page does not fly past the element.
    @MainActor
    private func reveal(_ element: XCUIElement) {
        let window = app.windows.firstMatch.frame.insetBy(dx: 0, dy: 60)
        for _ in 0..<12 where !(element.isHittable && window.contains(element.frame)) {
            let up = element.frame.minY >= window.minY
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: up ? 0.6 : 0.4))
            from.press(
                forDuration: 0.1,
                thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: up ? 0.4 : 0.6)))
        }
        XCTAssertTrue(window.contains(element.frame), "\(element) never came wholly on screen")
    }

    // MARK: - The icon is no element (#131)

    /// What the accessibility hierarchy holds for one westron button: its own element and every element under it.
    private struct ButtonTree {
        let entry: String
        let button: XCUIElementSnapshot
        let descendants: [XCUIElementSnapshot]

        /// One line for an element: its type, label, value, identifier, selected, enabled and frame.
        static func line(_ element: XCUIElementSnapshot) -> String {
            "type \(element.elementType.rawValue), label \"\(element.label)\", "
                + "value \"\(element.value.map { "\($0)" } ?? "")\", id \"\(element.identifier)\", "
                + "selected \(element.isSelected), enabled \(element.isEnabled), frame \(element.frame)"
        }

        /// The button's line and, indented, each element under it, `MEASURE icon tree: …`.
        var printed: String {
            ([("MEASURE icon tree: \(entry): button: " + Self.line(button))]
                + descendants.map { "MEASURE icon tree: \(entry):   under it: " + Self.line($0) })
                .joined(separator: "\n")
        }
    }

    /// Every element under `element` in the snapshot, depth first.
    private static func descendants(of element: XCUIElementSnapshot) -> [XCUIElementSnapshot] {
        element.children.flatMap { [$0] + descendants(of: $0) }
    }

    /// The buttons named one of `names` on the catalog's `entry`, read from one snapshot of the hierarchy.
    @MainActor
    private func buttonTrees(on entry: String, named names: Set<String>) throws -> [ButtonTree] {
        app.terminate()
        app.launchArguments = ["-WestronEntry", entry]
        app.launch()
        let first = app.buttons.matching(NSPredicate(format: "label IN %@", names)).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 30), "the entry \(entry) did not render")
        let root = try app.snapshot()
        return ([root] + Self.descendants(of: root))
            .filter { $0.elementType == .button && names.contains($0.label) }
            .map { ButtonTree(entry: entry, button: $0, descendants: Self.descendants(of: $0)) }
    }

    /// A Button whose label is a `Label` keeps its icon from assistive technology (the contract's accessibility: an
    /// icon beside a visible label is decorative and hidden, an icon-only button's name is its title): no element under
    /// the button is an image or selected, and nothing is under it but, at most, a text with its words. The button
    /// itself is a button named with its words, not selected, its value empty or "Loading".
    ///
    /// Before #131 XCUITest listed, on iOS 26.3, the icon under such a button as an image named after its SF Symbol,
    /// localized ("Добавить" for plus in a Russian simulator), despite `.accessibilityHidden(true)`; the check with the
    /// trait selected; a progress indicator as activity indicators; the words as a text; and under an icon-only button
    /// an element named with its title (`ButtonName`). With `DecorativeGlyph` nothing is under any of them, as under a
    /// button whose label is only text. Of the button's own element this test asserts what is above, its type, words,
    /// selected and value; its identifier, enabled and frame are printed, not asserted. On macOS the value is read
    /// once: with the glyphs as on iOS a loading button's was "Loading, Loading" (`DecorativeGlyph`). Covered: a label
    /// and an icon at sizes s, m and l in each variant, and icon-only (`button`, the check); the same in the
    /// destructive role (`button-destructive`); each state, disabled and loading among them (`button-states`), and in
    /// the destructive role (`button-states-destructive`, `button-states-destructive-disabled`); the live buttons
    /// (`button-behavior`); floating primaries on their fill and secondaries on glass, with a label and icon-only, one
    /// disabled (`button-floating`, `button-floating-sizes`), in each state on glass (`button-floating-states`), and in
    /// each state before OS 26 and loading (`button-floating-before-26`). Each button's tree is printed,
    /// `MEASURE icon tree: …`, before any assertion.
    @MainActor
    func testIconIsNoElement() throws {
        let samples: [(entry: String, names: Set<String>, least: Int)] = [
            ("button", ["Save"], 27),
            ("button-destructive", ["Delete"], 27),
            ("button-states", ["Save"], 36),
            // The enabled rows, 9, and the disabled rows, 3, in each variant.
            ("button-states-destructive", ["Delete"], 27),
            ("button-states-destructive-disabled", ["Delete"], 9),
            ("button-behavior", ["Publish", "Export", "Save", "Add", "First", "Second"], 7),
            ("button-floating", ["Back", "More", "Share", "Add"], 9),
            ("button-floating-sizes", ["Back", "Edit", "Open", "Add", "New", "Delete"], 24),
            // Five states, three buttons each; before OS 26 the secondary with a label says its state, and loading adds
            // three buttons on glass and three before OS 26.
            ("button-floating-states", ["Back", "Edit", "Add"], 15),
            (
                "button-floating-before-26",
                ["Back", "Rest", "Hover", "Focus", "Pressed", "Disabled", "Add", "Edit", "Loading", "New"], 21
            ),
        ]
        var trees: [ButtonTree] = []
        for (entry, names, least) in samples {
            let found = try buttonTrees(on: entry, named: names)
            print("MEASURE icon tree: \(entry): \(found.count) buttons")
            found.forEach { print($0.printed) }
            XCTAssertGreaterThanOrEqual(found.count, least, "\(entry) holds fewer buttons than its samples")
            trees += found
        }
        for tree in trees {
            let name = "\(tree.entry): \(tree.button.label) at \(tree.button.frame)"
            XCTAssertFalse(tree.button.isSelected, "\(name) is announced as selected")
            XCTAssertTrue(
                ["", "Loading"].contains(tree.button.value.map { "\($0)" } ?? ""), "\(name) has a value of its own")
            XCTAssertEqual(
                tree.descendants.filter { $0.elementType == .image }.map(ButtonTree.line), [],
                "\(name): its icon is an element of its own")
            XCTAssertEqual(
                tree.descendants.filter(\.isSelected).map(ButtonTree.line), [],
                "\(name): an element under it is announced as selected")
            XCTAssertEqual(
                tree.descendants.filter { $0.elementType != .staticText || $0.label != tree.button.label }
                    .map(ButtonTree.line), [], "\(name): an element under it is other than a text with its words")
        }
    }

    /// Two secondary icon-only buttons of size s 8 pt apart: a press inside a button's drawn frame reaches it, and a
    /// tap in the gap never reaches the farther one (the system's touch tolerance decides; westron adds no hit area
    /// that would hand the gap to the later sibling). On an iPhone from iOS 26 a tap in the gap reaches the closer one.
    /// Before iOS 26, with the button's frame as its interaction shape, a tap up to 2.5 pt from either reaches it and
    /// one 3 to 5.5 pt from the first reaches neither (measured by hand on iOS 17.5 and 18.4, #152; CI's simulator is
    /// iOS 27.0): the test holds 2 pt and 6 pt, each to the closer one, and prints the middle, 3, 4 and 5 pt, which is
    /// the system's to change. On macOS a click in the gap reaches neither. Skipped on
    /// an iPad, where on iPadOS 17.5 two of SwiftUI's own plain buttons left the middle of the gap to neither too, and
    /// no iPad runs it.
    ///
    /// On macOS the clicks are further apart than the double-click interval: a click on the second button within it of
    /// one on the first was lost now and then (3 of 8 such pairs in one run, none of 5 pairs spaced past the interval),
    /// which made this test flaky.
    @MainActor
    func testCloseNeighbors() throws {
        #if os(iOS)
            if UIDevice.current.userInterfaceIdiom == .pad {
                throw XCTSkip("an iPad: the system leaves the middle of the gap to neither, plain buttons too (#152)")
            }
        #endif
        let first = button(ID.firstNeighbor)
        let second = button(ID.secondNeighbor)
        let gap = second.frame.minX - first.frame.maxX
        XCTAssertEqual(gap, 8, accuracy: 0.5)

        // Presses `offset` from `element`'s `edge`; returns the readout once it reads `expected`, or after 5 s.
        func tap(_ element: XCUIElement, edge: CGFloat, offset: CGFloat, expecting expected: String) -> String {
            #if os(macOS)
                Thread.sleep(forTimeInterval: NSEvent.doubleClickInterval)
            #endif
            press(
                element.coordinate(withNormalizedOffset: CGVector(dx: edge, dy: 0.5)).withOffset(
                    CGVector(dx: offset, dy: 0)))
            return eventually({ text(ID.neighbors) }, until: { $0 == expected })
        }
        // Inside each drawn frame, 1 pt from the edge that faces the other.
        XCTAssertEqual(tap(first, edge: 1, offset: -1, expecting: "first 1, second 0"), "first 1, second 0")
        XCTAssertEqual(tap(second, edge: 0, offset: 1, expecting: "first 1, second 1"), "first 1, second 1")
        #if os(macOS)
            XCTAssertEqual(
                tap(first, edge: 1, offset: 3, expecting: "first 1, second 1"), "first 1, second 1",
                "a click in the gap reached a button")
        #else
            if #available(iOS 26, *) {
                // In the gap: 3 pt from the first (5 from the second), then 5 pt from the first (3 from the second).
                XCTAssertEqual(
                    tap(first, edge: 1, offset: 3, expecting: "first 2, second 1"), "first 2, second 1",
                    "a tap closer to the first missed it")
                XCTAssertEqual(
                    tap(first, edge: 1, offset: 5, expecting: "first 2, second 2"), "first 2, second 2",
                    "a tap closer to the second missed it")
            } else {
                // 2 pt from the first, then 2 pt from the second: each reaches the closer one.
                XCTAssertEqual(
                    tap(first, edge: 1, offset: 2, expecting: "first 2, second 1"), "first 2, second 1",
                    "a tap 2 pt from the first missed it")
                XCTAssertEqual(
                    tap(first, edge: 1, offset: 6, expecting: "first 2, second 2"), "first 2, second 2",
                    "a tap 2 pt from the second missed it")
                // The middle of the gap is the system's to change: measured by hand on iOS 17.5 and 18.4 it reached
                // neither (#152). Each outcome is printed, `MEASURE close neighbors: …`, not asserted, as
                // `testFloatingButtonOverAPressableList` prints the presses past a floating button.
                func counts(_ readout: String) -> (first: Int, second: Int) {
                    let numbers = readout.split(whereSeparator: { !$0.isNumber })
                    return (Int(numbers.first ?? "") ?? -1, Int(numbers.last ?? "") ?? -1)
                }
                var now = counts(text(ID.neighbors))
                for offset: CGFloat in [3, 4, 5] {
                    let before = now
                    press(
                        first.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)).withOffset(
                            CGVector(dx: offset, dy: 0)))
                    // Until the press shows in either count, within 2 s, as `testFloatingButtonOverAPressableList`.
                    now = eventually({ counts(text(ID.neighbors)) }, timeout: 2, until: { $0 != before })
                    let outcome =
                        now.first > before.first ? "first" : now.second > before.second ? "second" : "neither"
                    print(
                        "MEASURE close neighbors: a tap \(offset) pt from the first reached \(outcome), "
                            + "first \(now.first), second \(now.second)")
                    // Never the farther one: westron grows no hit area that would hand the gap to it.
                    if offset != 4 {
                        XCTAssertNotEqual(
                            outcome, offset < 4 ? "second" : "first",
                            "a tap \(offset) pt from the first reached the farther one")
                    }
                }
                // A press that arrived late shows in the count this tap expects.
                let expected = "first \(now.first + 1), second \(now.second)"
                XCTAssertEqual(
                    tap(first, edge: 1, offset: 2, expecting: expected), expected,
                    "a tap in the middle of the gap reached a button late, or one 2 pt from the first missed it")
            }
        #endif
    }
}

#if os(macOS)
    /// How many pixels of two screenshots of one element differ by more than two levels in any channel, of how many,
    /// and by how much at most.
    private struct PixelDifference: CustomStringConvertible {
        let changed: Int
        let total: Int
        let largest: Int

        init(_ a: NSImage, _ b: NSImage) {
            let first = Self.pixels(a)
            let second = Self.pixels(b)
            guard first.width == second.width, first.height == second.height, !first.bytes.isEmpty else {
                changed = -1
                total = 0
                largest = 0
                return
            }
            var changed = 0
            var largest = 0
            for index in stride(from: 0, to: first.bytes.count, by: 4) {
                var most = 0
                for channel in 0..<4 {
                    most = max(most, abs(Int(first.bytes[index + channel]) - Int(second.bytes[index + channel])))
                }
                if most > 2 { changed += 1 }
                largest = max(largest, most)
            }
            self.changed = changed
            self.total = first.width * first.height
            self.largest = largest
        }

        var description: String {
            changed < 0 ? "not comparable" : "\(changed) of \(total) px differ, by up to \(largest) levels"
        }

        private static func pixels(_ image: NSImage) -> (width: Int, height: Int, bytes: [UInt8]) {
            guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return (0, 0, []) }
            let width = cgImage.width
            let height = cgImage.height
            var bytes = [UInt8](repeating: 0, count: width * height * 4)
            bytes.withUnsafeMutableBytes { buffer in
                let context = CGContext(
                    data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                context?.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            }
            return (width, height, bytes)
        }
    }
#endif
