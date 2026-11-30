import XCTest

/// What assistive technology gets of IconTile (spec/components/icon-tile), on the catalog's `icon-tile` entry: a
/// decorative tile is no element at all, its hidden measuring line and glyphs included, and a labeled one is a single
/// image with its label. A unit test cannot reach the accessibility hierarchy; the snapshot here is what VoiceOver walks.
final class IconTileAccessibilityTests: XCTestCase {
    /// Must match `IconTilePageID` and `CatalogAccessibilityID.entry` in WestronCatalog.
    private enum ID {
        static let entry = "westron.catalog.entry"
        static let labeled = "westron.catalog.icon-tile.labeled"
        static let outside = "outside the scroll view: IconTile(.folder), hidden"
    }

    @MainActor
    func testDecorativeTilesAreHiddenAndALabeledOneIsAnImage() {
        let app = XCUIApplication()
        app.launchArguments = ["-WestronEntry", "icon-tile"]
        app.launch()
        defer { app.terminate() }
        let entry = app.descendants(matching: .any)[ID.entry]
        XCTAssertTrue(entry.waitForExistence(timeout: 30), "the entry did not render")

        // The page draws some fifty tiles, every one decorative but one, the empty screen's among them: only that one
        // is an element, and none of a tile's parts is (on iOS the labeled tile's symbol stays an image of its own,
        // named after the symbol, even hidden; IconTile.swift replaces the tile's parts with
        // `.accessibilityRepresentation`).
        let images = entry.descendants(matching: .image)
        XCTAssertEqual(
            images.count, 1,
            "images: \(images.allElementsBoundByIndex.map { "\($0.label) id=\($0.identifier) \($0.frame)" })")
        let labeled = entry.descendants(matching: .image)[ID.labeled]
        XCTAssertTrue(labeled.exists, "IconTile(.folder, label: \"Garden\") is not an image")
        XCTAssertEqual(labeled.label, "Garden")
        // The measuring line is the letter X: no tile adds it as text.
        XCTAssertFalse(entry.staticTexts["X"].exists, "a tile's hidden line is an element")
        // The empty screen reads its own words, not the tile's.
        XCTAssertTrue(entry.staticTexts["No tasks"].exists, "the empty screen's title is not text")
        // Under the scroll view, directly in the window, where SwiftUI hands the elements to the system one by one: no
        // image beside the words there, where before #182 the decorative tile was an image with no label on iOS 26.3
        // (#174). The count above holds it too; this names the place.
        let outside = entry.staticTexts.matching(
            NSPredicate(format: "label == %@ OR value == %@", ID.outside, ID.outside)
        ).firstMatch
        XCTAssertTrue(outside.exists, "the words under the scroll view are not text")
        let line = outside.frame
        XCTAssertEqual(
            app.images.allElementsBoundByIndex.filter { (line.minY...line.maxY).contains($0.frame.midY) }
                .map { "\($0.identifier) \($0.label) \($0.frame)" }, [],
            "a decorative tile under the scroll view is an image")
    }
}
