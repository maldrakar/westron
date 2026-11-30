import WestronCatalog
import XCTest

/// What assistive technology gets of Icon (spec/components/icon), on the catalog's `icon` entry: a decorative icon is
/// no element at all, a labeled one is an image with its label. `Label(_:icon:)` stays the system's, with its
/// title (the contract's `platforms.apple`). A unit test cannot reach the accessibility hierarchy; the snapshot here is
/// what VoiceOver walks.
final class IconAccessibilityTests: XCTestCase {
    /// Must match `IconPageID` and `CatalogAccessibilityID.entry` in WestronCatalog.
    private enum ID {
        static let entry = "westron.catalog.entry"
        static let labeled = "westron.catalog.icon.labeled"
        static let label = "westron.catalog.icon.label"
        static let menu = "westron.catalog.icon.menu"
        static let modifierLabel = "Sunny"
        static let modifierLabelOutside = "Bright"
        static let outside = "outside the scroll view: Icon(.tray), hidden"
        static let traitAlone = "westron.catalog.icon.trait.alone."
        static let traitLeading = "westron.catalog.icon.trait.leading."
        static let traitChosenLeading = "westron.catalog.icon.trait.chosen-leading"
        static let traitSelectedLeading = "westron.catalog.icon.trait.selected-leading"
        static let traitMarkedByProduct = "westron.catalog.icon.trait.marked-by-product"
        static func traitLabel(_ name: String) -> String { "\(name), labeled" }
    }

    @MainActor
    func testDecorativeIconsAreHiddenAndALabeledOneIsAnImage() {
        let app = XCUIApplication()
        app.launchArguments = ["-WestronEntry", "icon"]
        app.launch()
        defer { app.terminate() }
        let entry = app.descendants(matching: .any)[ID.entry]
        XCTAssertTrue(entry.waitForExistence(timeout: 30), "the entry did not render")

        // The page draws some forty icons with Icon, every one decorative but one, and the labeled samples of the
        // selected trait: only those are elements. The system Label's image is the other image on the page. The samples
        // are told by their label: a resolved element of the check family reports its symbol's name as its identifier
        // on iOS 26.3 ("checkmark"), where the hierarchy's snapshot reports the sample's.
        let images = entry.descendants(matching: .image).matching(NSPredicate(format: "identifier != %@", ID.label))
            .allElementsBoundByIndex.filter { !$0.label.hasSuffix(ID.traitLabel("")) }
        XCTAssertEqual(images.count, 1, "images: \(images.map { "\($0.identifier) \($0.label)" })")
        let labeled = entry.descendants(matching: .image)[ID.labeled]
        XCTAssertTrue(labeled.exists, "Icon(.sun, label: \"Today\") is not an image")
        XCTAssertEqual(labeled.label, "Today")

        // Under the scroll view, directly in the window, where SwiftUI hands the elements to the system one by one: no
        // image beside the words there, where before #182 `.accessibilityHidden(true)` alone left the decorative icon
        // an image named after its symbol on iOS 26.3 (#188).
        let outside = entry.staticTexts.matching(
            NSPredicate(format: "label == %@ OR value == %@", ID.outside, ID.outside)
        ).firstMatch
        XCTAssertTrue(outside.exists, "the words under the scroll view are not text")
        let line = outside.frame
        XCTAssertEqual(
            app.images.allElementsBoundByIndex.filter { (line.minY...line.maxY).contains($0.frame.midY) }
                .map { "\($0.identifier) \($0.label) \($0.frame)" }, [],
            "a decorative icon under the scroll view is an image")
        // `.accessibilityLabel(_:)` on a decorative icon, in the scroll view and under it: on iOS one element of type
        // other with that label, and no image (measured on iOS 26.3; before #182 it was no element in the scroll view
        // and an image under it).
        for name in [ID.modifierLabel, ID.modifierLabelOutside] {
            let named = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", name))
                .allElementsBoundByIndex
            print("icon: .accessibilityLabel(\"\(name)\"): \(named.map { "\($0.elementType.rawValue) \($0.frame)" })")
            #if os(iOS)
                XCTAssertEqual(
                    named.map(\.elementType), [.other], "Icon(.sun).accessibilityLabel(\"\(name)\") is not one other")
            #endif
            XCTAssertFalse(named.contains { $0.elementType == .image }, "Icon(.sun).accessibilityLabel(\"\(name)\")")
        }

        // Label("Rename", icon: .pen) is the system's: its title is there, and whether its symbol's image is an element
        // of its own is the system's choice (the contract's platforms.apple), so it is not held here.
        let label = entry.descendants(matching: .any).matching(identifier: ID.label)
        let texts = label.allElementsBoundByIndex.filter { $0.elementType == .staticText }
        XCTAssertEqual(
            texts.map { $0.label.isEmpty ? $0.value as? String ?? "" : $0.label }, ["Rename"],
            "\(label.allElementsBoundByIndex.map { "\($0.elementType.rawValue) \($0.label)" })")
    }

    /// A system menu built from labels: `Label("Rename", icon: .pen)` as westron ships it, and
    /// `Label { Text("Delete") } icon: { Icon(.trash) }`, the alternative decisions/0001 tested for the owner. Both
    /// icons are drawn (the screenshot attached), but only the first item is a button: an item whose icon is hidden is
    /// left without one on iOS 26.3, so VoiceOver cannot reach it. The test holds both, so that a system that changes
    /// either is noticed.
    @MainActor
    func testMenuItemsBuiltFromLabels() throws {
        #if os(iOS)
            let app = XCUIApplication()
            app.launchArguments = ["-WestronEntry", "icon"]
            app.launch()
            defer { app.terminate() }
            let menu = app.descendants(matching: .any)[ID.menu]
            XCTAssertTrue(menu.waitForExistence(timeout: 30), "no menu on the entry")
            menu.tap()
            let rename = app.buttons["Rename"]
            XCTAssertTrue(rename.waitForExistence(timeout: 5), "the menu item Rename is not a button")
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = "icon-menu"
            shot.lifetime = .keepAlways
            add(shot)
            // Rename's button holds the system's image of its symbol, with the symbol's own name.
            XCTAssertEqual(rename.descendants(matching: .image).count, 1)
            // Delete is drawn, but its item has no button and no text: assistive technology cannot reach it.
            XCTAssertFalse(app.buttons["Delete"].exists, "the item with a hidden icon became a button")
            XCTAssertFalse(app.staticTexts["Delete"].exists, "the item with a hidden icon became reachable")
        #else
            throw XCTSkip("the menu is checked on iOS, where SwiftUI builds a UIMenu")
        #endif
    }

    /// Every glyph of the registry, labeled: alone it is an image, at a pressable ListRow's start an image of its own,
    /// at its end and at a static row's end one of the row's words, and none of them, nor the row, is announced as
    /// selected (#183, spec/components/icon, decisions/0002). Before #183, on iOS 26.3, the system gave the labeled check
    /// family's SF Symbols the selected trait, and a row took it from its words. The page draws every glyph under
    /// `-WestronIconEveryGlyph`, held to the registry's names (`CatalogIconRegistry`); each glyph's measurement is
    /// printed, "MEASURE selected trait".
    @MainActor
    func testLabeledIconIsNeverSelected() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-WestronEntry", "icon", "-WestronIconEveryGlyph"]
        app.launch()
        defer { app.terminate() }
        let entry = app.descendants(matching: .any)[ID.entry]
        XCTAssertTrue(entry.waitForExistence(timeout: 30), "the entry did not render")
        let all = Self.descendants(of: try app.snapshot())
        let alone = all.filter { $0.identifier.hasPrefix(ID.traitAlone) }
        let names = alone.map { String($0.identifier.dropFirst(ID.traitAlone.count)) }
        XCTAssertEqual(names, CatalogIconRegistry.names, "the labeled icons alone are not the registry's, one each")
        var selected: [String] = []
        for (name, image) in zip(names, alone) {
            let label = ID.traitLabel(name)
            let leading = all.first { $0.identifier == ID.traitLeading + name }
            let leadingRow = all.first { $0.elementType == .button && $0.label == "\(name), leading" }
            let trailingRow = all.first { $0.elementType == .button && $0.label == "\(name), trailing, \(label)" }
            let staticRow = all.first {
                $0.elementType == .staticText && Self.text($0) == "\(name), static, \(label)"
            }
            print(
                "MEASURE selected trait: \(name): alone \(image.isSelected), at a row's start \(Self.trait(leading)), "
                    + "that row \(Self.trait(leadingRow)), the row with it at its end \(Self.trait(trailingRow)), "
                    + "the static row with it at its end \(Self.trait(staticRow))")
            XCTAssertEqual(image.elementType, .image, "\(name) alone is not an image")
            XCTAssertEqual(image.label, label)
            XCTAssertEqual(leading?.elementType, .image, "\(name) at a row's start is not an image of its own")
            XCTAssertNotNil(leadingRow, "no row \(name), leading")
            XCTAssertNotNil(trailingRow, "no row named \(name), trailing, \(label): the icon is not one of its words")
            XCTAssertNotNil(staticRow, "no static row named \(name), static, \(label)")
            let places = [
                ("alone", image.isSelected), ("at a row's start", leading?.isSelected ?? false),
                ("the row with it at its start", leadingRow?.isSelected ?? false),
                ("the row with it at its end", trailingRow?.isSelected ?? false),
                ("the static row with it at its end", staticRow?.isSelected ?? false),
            ]
            selected += places.filter(\.1).map { "\(name) \($0.0)" }
        }
        XCTAssertEqual(selected, [], "a labeled Icon, or a row at rest holding one, is announced as selected")
    }

    /// A row with a labeled check is announced as selected while it is chosen or selected, and only then: the state
    /// says it, not the glyph (#183). A check at a chosen or selected row's start stays an image of its own, not
    /// selected; a decorative check at the end of a row at rest leaves it unselected; and a labeled check the product
    /// marks selected itself is selected, as Icon removes only the trait the system gives it.
    @MainActor
    func testRowWithALabeledCheckIsSelectedByItsStateAlone() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-WestronEntry", "icon"]
        app.launch()
        defer { app.terminate() }
        let entry = app.descendants(matching: .any)[ID.entry]
        XCTAssertTrue(entry.waitForExistence(timeout: 30), "the entry did not render")
        let all = Self.descendants(of: try app.snapshot())
        let words = ID.traitLabel("check")
        // A text's string is its label on iOS and its value on macOS.
        let rows: [(name: String, type: XCUIElement.ElementType, words: String, selected: Bool)] = [
            ("at rest, a decorative check at its end", .button, "check, decorative, trailing", false),
            ("chosen, the check at its end", .button, "check, chosen, trailing, \(words)", true),
            ("chosen, the check at its start", .button, "check, chosen, leading", true),
            ("selected, the check at its end", .button, "check, selected, trailing, \(words)", true),
            ("selected, the check at its start", .button, "check, selected, leading", true),
            ("static chosen, the check at its end", .staticText, "check, static, chosen, trailing, \(words)", true),
            ("static selected, the check at its end", .staticText, "check, static, selected, trailing, \(words)", true),
        ]
        for row in rows {
            let element = all.first { $0.elementType == row.type && Self.text($0) == row.words }
            print("MEASURE selected trait: row \(row.name): \(Self.trait(element))")
            XCTAssertNotNil(element, "no row \(row.name), \(row.words)")
            XCTAssertEqual(element?.isSelected, row.selected, "the row \(row.name)")
        }
        for (id, name) in [(ID.traitChosenLeading, "chosen"), (ID.traitSelectedLeading, "selected")] {
            let check = all.first { $0.identifier == id }
            print("MEASURE selected trait: the check at a \(name) row's start: \(Self.trait(check))")
            XCTAssertEqual(check?.elementType, .image, "the check at the \(name) row's start is not an image")
            XCTAssertEqual(check?.isSelected, false, "the check at the \(name) row's start is announced as selected")
        }
        let marked = all.first { $0.identifier == ID.traitMarkedByProduct }
        print("MEASURE selected trait: the check the product marks selected: \(Self.trait(marked))")
        XCTAssertEqual(marked?.isSelected, true, "the product's own selected trait on a labeled check is lost")
    }

    /// A snapshot's string: its label on iOS, its value on macOS.
    private static func text(_ element: XCUIElementSnapshot) -> String {
        element.label.isEmpty ? element.value as? String ?? "" : element.label
    }

    /// Whether an element is announced as selected, or that there is none.
    private static func trait(_ element: XCUIElementSnapshot?) -> String {
        element.map { "\($0.isSelected)" } ?? "missing"
    }

    /// Every element under `element` in the snapshot, depth first.
    private static func descendants(of element: XCUIElementSnapshot) -> [XCUIElementSnapshot] {
        element.children.flatMap { [$0] + descendants(of: $0) }
    }
}
