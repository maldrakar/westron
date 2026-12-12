import XCTest

#if os(iOS)
    import UIKit
#endif

/// The pattern `spec/patterns/choice-list-sheet.md` on the catalog's `choice-list-sheet` entry (decisions/0018, stage
/// 2): what assistive technology meets in the sheet, measured, and a press on each kind of row.
final class ChoiceListSheetTests: XCTestCase {
    private var app: XCUIApplication!

    /// The sample's words, `ChoiceListSheetSample` in WestronCatalog.
    private enum Sample {
        static let title = "Move “Core” to…"
        static let hint = "Choose where the list goes. It cannot go inside itself."
        static let choices = ["Top level", "Inbox", "Project", "Core", "Website", "Clients", "Home", "Reading"]
        static let current = "Project"
        static let unavailable = "Core"
        static let section = "WORK"
        static let heading = "PERSONAL"
        /// An unnamed section that can be chosen, drawn with the product's words for it (the pattern's rule 6).
        static let unnamed = "UNTITLED"
        /// The SF Symbol of `Westron.Icon.check`, which iOS gives the check's image as its identifier.
        static let checkSymbol = "checkmark"
    }

    @MainActor
    override func setUp() async throws {
        continueAfterFailure = true
    }

    @MainActor
    override func tearDown() async throws {
        app?.terminate()
    }

    @MainActor
    private func launch() {
        app = XCUIApplication()
        app.launchArguments = ["-WestronEntry", "choice-list-sheet"]
        app.launch()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 30), "the entry did not render")
    }

    /// The elements labelled `label`, of any type, on iOS; on macOS a text's words are its value.
    @MainActor
    private func named(_ label: String) -> [XCUIElement] {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR value == %@", label, label))
            .allElementsBoundByIndex
    }

    /// The one row whose words are `title`, or `nil` when `LazyVStack` has not instantiated it yet (below the scroll
    /// view's fold on macOS). Fails if more than one button carries `title`.
    @MainActor
    private func optionalChoice(_ title: String) -> XCUIElement? {
        let rows = app.buttons.matching(NSPredicate(format: "label == %@", title))
        XCTAssertLessThanOrEqual(rows.count, 1, "more than one row \(title)")
        return rows.count == 1 ? rows.firstMatch : nil
    }

    /// The one row whose words are `title`, current or not: the check adds no word (the pattern's rule 2).
    @MainActor
    private func choice(_ title: String) -> XCUIElement {
        let rows = app.buttons.matching(NSPredicate(format: "label == %@", title))
        XCTAssertEqual(rows.count, 1, "not one row \(title)")
        return rows.firstMatch
    }

    /// Whether the row is announced as selected: it is the current one, `.chosen(_:)` (the pattern's rule 2). The
    /// decorative check is no element under it, current or not (Icon's contract; #182).
    @MainActor
    private func isCurrent(_ title: String) -> Bool {
        let row = choice(title)
        let current = row.isSelected
        #if os(iOS)
            XCTAssertEqual(
                row.descendants(matching: .image).count, 0, "\(title): an image under the row's button, the check's")
        #endif
        return current
    }

    /// The accessibility traits of the element, as the hierarchy's snapshot holds them (iOS); nil where it holds none.
    @MainActor
    private func traits(_ element: XCUIElement) -> UInt64? {
        guard let snapshot = (try? element.snapshot()) as? NSObject,
            snapshot.responds(to: NSSelectorFromString("traits"))
        else { return nil }
        return (snapshot.value(forKey: "traits") as? NSNumber)?.uint64Value
    }

    #if os(iOS)
        /// The UIKit traits named in `traits`, for the log.
        private static let traitNames: [(UIAccessibilityTraits, String)] = [
            (.button, "button"), (.header, "header"), (.selected, "selected"), (.notEnabled, "notEnabled"),
            (.staticText, "staticText"), (.image, "image"),
        ]

        /// Whether the element's traits hold `trait`.
        @MainActor
        private func has(_ element: XCUIElement, _ trait: UIAccessibilityTraits) -> Bool {
            guard let traits = traits(element) else {
                XCTFail("the hierarchy's snapshot holds no traits for \(element): the measure is blind")
                return false
            }
            return traits & trait.rawValue != 0
        }
    #endif

    /// One line of what the hierarchy holds for an element, printed for the report.
    @MainActor
    private func line(_ name: String, _ element: XCUIElement) -> String {
        var text =
            "choice-list-sheet: \(name): type \(element.elementType.rawValue), label \"\(element.label)\", "
            + "value \(String(describing: element.value)), selected \(element.isSelected), "
            + "enabled \(element.isEnabled), frame \(element.frame)"
        #if os(iOS)
            if let traits = traits(element) {
                let names = Self.traitNames.filter { traits & $0.0.rawValue != 0 }.map(\.1)
                text += ", traits \(names.joined(separator: " "))"
            }
        #endif
        return text
    }

    /// Each kind of row as assistive technology meets it: a choice, the current choice, an unavailable one, a nested
    /// one, a section that can be chosen, a section that is only a heading; the hint and the sheet's bar. The
    /// hierarchy is printed and attached.
    @MainActor
    func testWhatAssistiveTechnologyMeets() {
        launch()
        // The windows' part of the hierarchy: on macOS the application's also holds the menu bar, with the Mac's
        // recent items.
        let windows = app.windows.allElementsBoundByIndex.map(\.debugDescription).joined(separator: "\n")
        let hierarchy = XCTAttachment(string: windows)
        hierarchy.name = "choice-list-sheet-hierarchy"
        hierarchy.lifetime = .keepAlways
        add(hierarchy)
        for text in windows.split(separator: "\n") {
            print("choice-list-sheet: hierarchy: \(text)")
        }
        let labels = [Sample.title, "Cancel", Sample.hint, Sample.section, Sample.heading, "Current"]
        for label in labels + Sample.choices {
            for (index, element) in named(label).enumerated() {
                print(line("\(label) #\(index)", element))
            }
        }
        for (index, image) in app.images.allElementsBoundByIndex.enumerated() {
            print(line("image #\(index)", image))
        }

        // Check what sits at the top of the sheet before any scroll: the hint, Cancel, the decorative check (no
        // "Current" label), and the first section.
        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "label == %@ OR value == %@", Sample.hint, Sample.hint))
                .firstMatch.exists, "the hint is not text")
        XCTAssertTrue(app.buttons["Cancel"].exists)
        XCTAssertEqual(named("Current").count, 0, "the check carries a label")
        // The section that can be chosen: one button named by its label.
        let section = choice(Sample.section)
        XCTAssertFalse(section.isSelected)

        // Each choice is one button named by its words; the tile adds none, and neither does the current one's check,
        // which is decorative. The current row is `.chosen(_:)`, not `.selected` (the pattern's rule 2): ListRow
        // announces it as selected, on iOS and macOS, and no other row (#176, ListRow's decisions/0002).
        // On macOS, LazyVStack does not instantiate rows below the scroll view's fold ("Home", "Reading") until the
        // sheet scrolls to its end.
        #if os(macOS)
            var scrolled = false
        #endif
        for title in Sample.choices {
            #if os(macOS)
                if !scrolled, optionalChoice(title) == nil {
                    scrollSheetToEnd()
                    scrolled = true
                }
            #endif
            let row = choice(title)
            let current = title == Sample.current
            XCTAssertEqual(row.label, title, "\(title): the label")
            XCTAssertEqual(row.isSelected, current, "\(title): selected is \(row.isSelected)")
            XCTAssertEqual(row.isEnabled, title != Sample.unavailable, "\(title): enabled is \(row.isEnabled)")
        }
        // The section that is only a heading: its words, no button. On macOS it may start below the initial fold.
        #if os(macOS)
            if !scrolled, named(Sample.heading).first(where: { $0.elementType == .staticText }) == nil {
                scrollSheetToEnd()
                scrolled = true
            }
        #endif
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == %@", Sample.heading)).count, 0)
        let heading = named(Sample.heading).first { $0.elementType == .staticText } ?? app.staticTexts[Sample.heading]
        XCTAssertTrue(heading.exists, "the heading's words are not text")

        // The traits VoiceOver speaks after the words, on iOS (measured 2026-11-25, iOS 26.3 simulator). On macOS the
        // hierarchy holds no traits: a heading is not told from other text there, and only the types above are held.
        // The level of a nested row is ListRow's custom content ("Level", "2"), which the hierarchy does not hold on
        // either platform; ListRow's unit tests hold it (`ListRowLevelContent`).
        #if os(iOS)
            for title in Sample.choices {
                let row = choice(title)
                XCTAssertTrue(has(row, .button), "\(title) is no button")
                XCTAssertFalse(has(row, .header), "\(title) is a heading")
                // ListRow's, from `.chosen(_:)`.
                XCTAssertEqual(has(row, .selected), title == Sample.current, "\(title): the selected trait")
                XCTAssertEqual(has(row, .notEnabled), title == Sample.unavailable, "\(title): the dimmed trait")
            }
            // The check, decorative, is no element: no image of the SF Symbol `checkmark` anywhere, where before #182 the
            // hierarchy listed one under the current row's button, with no label and the selected trait (iOS 26.3).
            let marks = app.images.matching(identifier: Sample.checkSymbol)
            for (index, mark) in marks.allElementsBoundByIndex.enumerated() {
                print(line("check #\(index)", mark))
            }
            XCTAssertEqual(marks.count, 0, "the decorative check is an image element")
            XCTAssertTrue(isCurrent(Sample.current), "the current row is not announced as selected")
            // A section that is a choice: the Rule's heading trait joins the row's one element, a button and a heading
            // at once (G3, #171).
            XCTAssertTrue(has(section, .button), "the section that can be chosen is no button")
            XCTAssertTrue(has(section, .header), "the section that can be chosen is no heading")
            // A section that is only a heading: a heading, no button.
            XCTAssertTrue(has(heading, .header), "the heading is no heading")
            XCTAssertFalse(has(heading, .button))
            // The sheet's title is the bar's heading, the system's.
            let title = app.navigationBars.staticTexts[Sample.title]
            XCTAssertTrue(title.exists, "the title is not in the bar")
            XCTAssertTrue(has(title, .header), "the bar's title is no heading")
            // The decorative tiles are no elements either: no image stands beside a row, across its height, where
            // before #174 was fixed each row with a tile had an image with no label beside its button on iOS 26.3 (the
            // lazy stack lists the tile's element next to the row's, not under it). The sheet holds no image at all.
            let images = app.images.allElementsBoundByIndex.map(\.frame)
            for title in Sample.choices {
                let row = choice(title).frame
                XCTAssertFalse(
                    images.contains { (row.minY...row.maxY).contains($0.midY) }, "\(title): an image beside the row")
            }
            XCTAssertEqual(app.images.count, 0, "an image element stands in the sheet")
        #endif
    }

    /// A section that can be chosen, a pressable `ListRow { Rule("WORK") }`, and one that is only a heading, a static
    /// `ListRow { Rule("PERSONAL") }`, each as one element, with what the hierarchy holds of it (G3, #171; the pattern's
    /// "Accessibility"). WORK is one button labelled by its words as written, with nothing under it, not selected, as
    /// high as a row at least; on iOS its traits are button, static text and header, the Rule's heading trait joined to
    /// the row's one element. PERSONAL is one element of text with the label as written, no button, nothing under it;
    /// on iOS its traits are static text and header. Measured on the iPhone 17 simulator, iOS 26.3 (2026-11-30): WORK
    /// 338 × 44 pt. The hierarchy holds labels and traits, not speech: what VoiceOver says for these traits, in which
    /// order, and how it speaks the capitals, is not measured here. macOS, on the CI runner (macOS 27.0.1, 2026-11-30):
    /// one button WORK and one text PERSONAL, each alone, 444 × 28 pt; the Mac's hierarchy holds no traits, so the
    /// heading is not told there. The elements are printed.
    @MainActor
    func testASectionIsOneElement() {
        launch()
        let section = choice(Sample.section)
        let sections = named(Sample.section)
        for (index, element) in sections.enumerated() {
            print(line("section #\(index)", element))
        }
        XCTAssertEqual(sections.count, 1, "the section that can be chosen is not one element")
        XCTAssertEqual(section.elementType, .button)
        XCTAssertEqual(section.label, Sample.section)
        XCTAssertFalse(section.isSelected)
        XCTAssertTrue(section.isEnabled)
        XCTAssertEqual(section.descendants(matching: .any).count, 0, "an element under the section's button")
        #if os(macOS)
            let least: CGFloat = 28
        #else
            let least: CGFloat = 44
        #endif
        XCTAssertGreaterThanOrEqual(section.frame.height, least - 0.5, "the section's element is lower than a row")
        #if os(macOS)
            if named(Sample.heading).isEmpty { scrollSheetToEnd() }
        #endif
        let headings = named(Sample.heading)
        for (index, element) in headings.enumerated() {
            print(line("heading #\(index)", element))
        }
        XCTAssertEqual(headings.count, 1, "the section that is only a heading is not one element")
        let heading = headings.first ?? app.staticTexts[Sample.heading]
        XCTAssertEqual(heading.elementType, .staticText, "the heading's words are not text")
        XCTAssertEqual(heading.descendants(matching: .any).count, 0, "an element under the heading")
        #if os(iOS)
            XCTAssertEqual(heading.label, Sample.heading)
            for trait in [UIAccessibilityTraits.button, .header, .staticText] {
                XCTAssertTrue(has(section, trait), "the section that can be chosen lacks the trait \(trait.rawValue)")
            }
            XCTAssertFalse(has(section, .selected))
            XCTAssertFalse(has(section, .notEnabled))
            XCTAssertTrue(has(heading, .header), "the heading is no heading")
            XCTAssertTrue(has(heading, .staticText), "the heading is not static text")
            XCTAssertFalse(has(heading, .button), "the heading is a button")
        #endif
    }

    /// An unnamed section that can be chosen draws the product's words for it, `Rule("UNTITLED")` (the pattern's
    /// rule 6; ListRow's decisions/0003, #171), and is then what a named section is: one button labelled by its words,
    /// nothing under it, as high as a row at least; on iOS with the traits button, static text and header, not
    /// selected until a press takes it, then selected. Measured on the iPhone 17 simulator, iOS 26.3 (2026-11-30).
    /// macOS, on the CI runner (macOS 27.0.1, 2026-11-30): one button with the words, 444 × 28 pt, selected once taken;
    /// the Mac's hierarchy holds no traits. The element is printed.
    @MainActor
    func testAnUnnamedSectionDrawsItsWords() {
        launch()
        let section = choice(Sample.unnamed)
        print(line("unnamed section", section))
        XCTAssertEqual(named(Sample.unnamed).count, 1, "the unnamed section is not one element")
        XCTAssertEqual(section.label, Sample.unnamed)
        XCTAssertFalse(section.isSelected)
        XCTAssertTrue(section.isEnabled)
        XCTAssertEqual(section.descendants(matching: .any).count, 0, "an element under the unnamed section's button")
        #if os(macOS)
            let least: CGFloat = 28
        #else
            let least: CGFloat = 44
        #endif
        XCTAssertGreaterThanOrEqual(section.frame.height, least - 0.5, "the unnamed section is lower than a row")
        #if os(iOS)
            for trait in [UIAccessibilityTraits.button, .header, .staticText] {
                XCTAssertTrue(has(section, trait), "the unnamed section lacks the trait \(trait.rawValue)")
            }
            XCTAssertFalse(has(section, .selected))
        #endif
        press(section)
        XCTAssertTrue(isCurrent(Sample.unnamed), "the press did not take the unnamed section")
        XCTAssertFalse(isCurrent(Sample.current), "two rows are current")
        let taken = choice(Sample.unnamed)
        print(line("unnamed section, taken", taken))
        XCTAssertEqual(taken.label, Sample.unnamed, "chosen changed the unnamed section's name")
        #if os(iOS)
            XCTAssertTrue(has(taken, .selected), "the taken unnamed section lacks the selected trait")
            XCTAssertTrue(has(taken, .header), "the taken unnamed section is no heading")
        #endif
    }

    private static func descendants(of element: XCUIElementSnapshot) -> [XCUIElementSnapshot] {
        element.children.flatMap { [$0] + descendants(of: $0) }
    }

    /// The sections' rules are no elements: no element of type other with no name, no value and nothing under it, as
    /// thin as a line (`stroke.thick` or less across), in the sheet. Measured on iOS 26.3 before #205, with the rule's
    /// line hidden alone: such an element under the WORK section's button, 289.7 × 1 pt, and after the PERSONAL text,
    /// 259 × 1 pt, each the line beside its label, in the sheet's lazy stack. macOS: the line is hidden alone there
    /// (`DecorativeGlyph`), and the CI runner found no such element (macOS 27.0.1, runs 46349297499 and 46385622583,
    /// 2026-11-30). Every such element is printed.
    @MainActor
    func testTheSectionsRulesAreNoElements() throws {
        launch()
        XCTAssertTrue(choice(Sample.section).exists, "no section that can be chosen")
        let lines = Self.descendants(of: try app.snapshot()).filter {
            $0.elementType == .other && $0.label.isEmpty && $0.identifier.isEmpty && "\($0.value ?? "")".isEmpty
                && $0.children.isEmpty && !$0.frame.isEmpty && min($0.frame.width, $0.frame.height) <= 2
        }
        for element in lines {
            print("choice-list-sheet: a line's element: type other, frame \(element.frame)")
        }
        XCTAssertEqual(lines.map { "\($0.frame)" }, [], "a section's rule is an element")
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

    /// One press takes a choice: here the check, and the selected state with it, move to it, where a product closes the
    /// sheet.
    /// The unavailable row takes no press; a section that can be chosen takes one; Cancel puts the first choice back.
    @MainActor
    func testOnePressTakesAChoice() {
        launch()
        press(choice("Inbox"))
        XCTAssertTrue(isCurrent("Inbox"), "the press did not take Inbox")
        XCTAssertFalse(isCurrent(Sample.current), "two rows are current")
        press(choice(Sample.unavailable).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        XCTAssertFalse(isCurrent(Sample.unavailable), "the unavailable row took a press")
        XCTAssertTrue(isCurrent("Inbox"), "the unavailable row's press moved the current mark")
        press(choice(Sample.section))
        XCTAssertTrue(isCurrent(Sample.section), "the press did not take the section")
        XCTAssertFalse(isCurrent("Inbox"))
        press(app.buttons["Cancel"])
        #if os(macOS)
            // The entry presents a real sheet on macOS: Cancel closes it, and the page's button opens it again.
            XCTAssertTrue(app.buttons["Cancel"].waitForNonExistence(timeout: 5), "Cancel did not close the sheet")
            press(app.buttons["Open the sheet"])
            XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 5), "the sheet did not open again")
        #endif
        XCTAssertTrue(isCurrent(Sample.current), "Cancel did not put the first choice back")
        XCTAssertFalse(isCurrent(Sample.section))
    }

    /// Rule 10: choice rows abut (`spacing: 0`), while a section or heading row after an earlier row takes
    /// `space.between-groups` (24 pt) above it, outside the `ListRow`'s frame so the gap does not widen the section
    /// button's hit area.
    @MainActor
    func testSectionSpacing() {
        launch()
        let topLevel = choice("Top level")
        let inbox = choice("Inbox")
        let work = choice(Sample.section)
        let clients = choice("Clients")
        let untitled = choice(Sample.unnamed)

        print(line("spacing Top level", topLevel))
        print(line("spacing Inbox", inbox))
        print(line("spacing WORK", work))
        print(line("spacing Clients", clients))
        print(line("spacing UNTITLED", untitled))

        // Abutting choice rows take spacing: 0.
        XCTAssertLessThanOrEqual(
            abs(inbox.frame.minY - topLevel.frame.maxY), 1,
            "choice rows do not abut: Top level \(topLevel.frame), Inbox \(inbox.frame)")

        // Section rows after an earlier row take space.between-groups (24 pt) above them, outside ListRow.
        let betweenGroups: CGFloat = 24
        XCTAssertLessThanOrEqual(
            abs((work.frame.minY - inbox.frame.maxY) - betweenGroups), 1.5,
            "WORK does not stand \(betweenGroups) pt below Inbox: Inbox \(inbox.frame), WORK \(work.frame)")
        XCTAssertLessThanOrEqual(
            abs((untitled.frame.minY - clients.frame.maxY) - betweenGroups), 1.5,
            "UNTITLED does not stand \(betweenGroups) pt below Clients: Clients \(clients.frame), "
                + "UNTITLED \(untitled.frame)")

        // The 24 pt gap sits outside ListRow, so a section button's own height matches a single-line choice row
        // (about 44 pt on iOS, 28 pt on macOS) rather than growing by 24 pt.
        XCTAssertLessThanOrEqual(
            abs(work.frame.height - inbox.frame.height), 1.5,
            "WORK's button height was inflated by top padding: WORK \(work.frame), Inbox \(inbox.frame)")
        XCTAssertLessThanOrEqual(
            abs(untitled.frame.height - inbox.frame.height), 1.5,
            "UNTITLED's button height was inflated by top padding: UNTITLED \(untitled.frame), Inbox \(inbox.frame)")

        // The heading-only section ("PERSONAL") also stands space.between-groups below the preceding row ("UNTITLED").
        #if os(macOS)
            if named(Sample.heading).first(where: { $0.elementType == .staticText }) == nil {
                scrollSheetToEnd()
            }
        #endif
        let untitledRow = choice(Sample.unnamed)
        let personal = named(Sample.heading).first { $0.elementType == .staticText } ?? app.staticTexts[Sample.heading]
        XCTAssertTrue(personal.exists, "the heading's words are not text")
        print(line("spacing PERSONAL", personal))
        XCTAssertLessThanOrEqual(
            abs((personal.frame.minY - untitledRow.frame.maxY) - betweenGroups), 1.5,
            "PERSONAL does not stand \(betweenGroups) pt below UNTITLED: UNTITLED \(untitledRow.frame), "
                + "PERSONAL \(personal.frame)")
    }

    #if os(macOS)
        /// How far the system keeps a sheet from its window's top and bottom edges, each, when what the sheet holds is
        /// taller than the window allows: measured 36 pt on the CI runner (macOS 27.0.1, 2026-11-30: the catalog's
        /// window 720 × 540 pt, the sheet 549 × 468 pt, 36 pt below the window's top and 36 pt above its bottom). On
        /// macOS 27.2.1 (2026-11-29) only the sum was measured: a sheet of 40 rows stopped at 724 pt in a window 796 pt
        /// tall, 72 pt shorter; 36 pt at each end there is inferred, not measured. The test holds the sum alone.
        private static let sheetInset: CGFloat = 36

        /// On the Mac the sheet takes the system's size, with no frame of the product's (the pattern's rule 7): from
        /// macOS 15 the width of a form and the height of what the sheet holds, up to its window's height less
        /// `sheetInset` above and below; what does not fit then scrolls. So: the sheet stands inside the window and its
        /// scroll view inside the sheet; Cancel is inside the sheet, not over the scroll view, and in reach; each part
        /// of the sample, each row, the section, the unnamed section, the heading and the hint, is wholly in view in
        /// the scroll view, or, when the sample is taller than the window allows, wholly in view once the scroll view
        /// is scrolled, and then the sheet is as tall as the window allows. The parts are held to the scroll view's
        /// frame, not the sheet's, which also holds the bottom bar: a row under the bar is inside the sheet and still
        /// reported hittable. Measured on the runner (above, before rule 10 added 3 × 24 = 72 pt above the sample's
        /// three section and heading rows): the scroll view 355 pt tall, from 182 to 537 pt, and the sample's content
        /// 397 pt with its margins (469 pt with rule 10), so the last rows ("Home" and "Reading") start below the
        /// scroll view's fold in LazyVStack and come into view by a scroll; before the unnamed section was added, the
        /// content was 369 pt and only the last row's bottom margin was below the scroll view's edge. The test fails
        /// for the defects the pattern names: with the content's ideal size alone (`.fitted`) the last row fell below
        /// the sheet's edge (macOS 27.2.1, 2026-11-29), which fails here whether or not a scroll reaches it, outside
        /// the scroll view if none does and in a sheet shorter than its window allows if one does; `.form`, 400 pt tall
        /// whatever the sheet holds, would scroll a sample a taller sheet shows, in a window that allows 468 pt. The
        /// frames are printed for the pattern's "Apple" section.
        @MainActor
        func testTheSheetHoldsWhatItShows() {
            launch()
            let sheet = app.sheets.firstMatch
            XCTAssertTrue(sheet.exists, "the entry presents no sheet")
            let scrollView = sheet.scrollViews.firstMatch
            XCTAssertTrue(scrollView.exists, "the sheet holds no scroll view")
            let window = app.windows.firstMatch.frame
            let shown = scrollView.frame
            print(
                "choice-list-sheet: the sheet's frame \(sheet.frame), its scroll view's \(shown), the window's "
                    + "\(window)")
            XCTAssertTrue(window.contains(sheet.frame), "the sheet \(sheet.frame) stands outside the window \(window)")
            XCTAssertTrue(sheet.frame.contains(shown), "the scroll view \(shown) stands outside the sheet")
            let cancel = app.buttons["Cancel"]
            XCTAssertTrue(sheet.frame.contains(cancel.frame), "Cancel \(cancel.frame) stands outside the sheet")
            XCTAssertFalse(shown.intersects(cancel.frame), "Cancel stands over the scroll view")
            XCTAssertTrue(cancel.isHittable, "Cancel is not in reach")

            // With LazyVStack, rows that start wholly below the scroll view's bottom edge are not instantiated until
            // the sheet scrolls. Look up each part without failing if it is below the fold; missing or clipped parts go
            // into `hidden` and are verified after scrolling to the end.
            let partLookups: [(String, () -> XCUIElement?)] =
                [
                    (
                        Sample.hint,
                        {
                            let match = self.app.staticTexts.matching(
                                NSPredicate(format: "label == %@ OR value == %@", Sample.hint, Sample.hint)
                            ).firstMatch
                            return match.exists ? match : nil
                        }
                    )
                ]
                + (Sample.choices + [Sample.section, Sample.unnamed]).map { name in
                    (name, { self.optionalChoice(name) })
                }
                + [
                    (
                        Sample.heading,
                        {
                            let match =
                                self.named(Sample.heading).first { $0.elementType == .staticText }
                                ?? self.app.staticTexts[Sample.heading]
                            return match.exists ? match : nil
                        }
                    )
                ]
            XCTAssertNotNil(partLookups[0].1(), "the hint does not exist before scroll")
            XCTAssertNotNil(optionalChoice("Top level"), "Top level does not exist before scroll")
            var hidden: [String] = []
            for (name, lookup) in partLookups {
                if let part = lookup() {
                    print("choice-list-sheet: \(name) at \(part.frame)")
                    if !shown.contains(part.frame) { hidden.append(name) }
                } else {
                    print("choice-list-sheet: \(name) not instantiated before scroll (below LazyVStack fold)")
                    hidden.append(name)
                }
            }
            guard !hidden.isEmpty else { return }

            // The sample is taller than the scroll view: the sheet is then as tall as its window allows.
            print("choice-list-sheet: not wholly in view before a scroll: \(hidden.joined(separator: ", "))")
            XCTAssertLessThanOrEqual(
                window.height - sheet.frame.height, 2 * Self.sheetInset + 1,
                "the sheet \(sheet.frame) scrolls its rows while its window \(window) allows a taller one")
            // Scrolled to its end, the scroll view shows what was not in view: a row below the sheet's edge, outside
            // the scroll view, never comes into it. Which sign of the delta scrolls down is not assumed: the scroll
            // goes the other way if the first moves nothing. Use an initially visible row ("Clients") as the scroll
            // anchor because "Reading" may start below LazyVStack's fold and not exist until scrolled into view.
            let anchor = choice("Clients")
            let lastQuery = app.buttons.matching(NSPredicate(format: "label == %@", "Reading")).firstMatch
            scrollToEnd(scrollView, anchor: anchor, target: lastQuery)
            let last = choice("Reading")
            print("choice-list-sheet: after a scroll, Reading at \(last.frame), the scroll view \(scrollView.frame)")
            for (name, lookup) in partLookups where hidden.contains(name) {
                guard let part = lookup() else {
                    XCTFail("\(name) does not exist after scrolling to the end")
                    continue
                }
                XCTAssertTrue(
                    shown.contains(part.frame),
                    "\(name) \(part.frame) is not wholly in view in the scroll view \(shown), scrolled to its end")
            }
            XCTAssertEqual(scrollView.frame, shown, "the scroll moved the scroll view")
        }

        /// Scrolls the presented sheet's scroll view to its end so that rows below `LazyVStack`'s initial fold are
        /// instantiated. Uses an initially visible row ("Clients") as the scroll anchor and waits for the last row
        /// ("Reading") to appear and settle.
        @MainActor
        private func scrollSheetToEnd() {
            let sheet = app.sheets.firstMatch
            XCTAssertTrue(sheet.exists, "the entry presents no sheet")
            let scrollView = sheet.scrollViews.firstMatch
            XCTAssertTrue(scrollView.exists, "the sheet holds no scroll view")
            let anchor = choice("Clients")
            let lastQuery = app.buttons.matching(NSPredicate(format: "label == %@", "Reading")).firstMatch
            scrollToEnd(scrollView, anchor: anchor, target: lastQuery)
        }

        /// Scrolls `scrollView` toward its end, trying `-1000` and, if `anchor` did not move up, `+1000` (which sign
        /// scrolls down is not assumed). Waits until `target` exists and settles.
        @MainActor
        private func scrollToEnd(_ scrollView: XCUIElement, anchor: XCUIElement, target: XCUIElement) {
            let before = anchor.frame.minY
            scrollView.scroll(byDeltaX: 0, deltaY: -1000)
            if !Self.contentScrolledDown(anchor: anchor, from: before, target: target) {
                scrollView.scroll(byDeltaX: 0, deltaY: 1000)
                _ = Self.contentScrolledDown(anchor: anchor, from: before, target: target)
            }
        }

        /// Whether `anchor` moved up from `minY` (or scrolled off top while `target` appeared) within 3 s of a scroll;
        /// when it did, waits until `target` exists and stops moving, its top the same in two reads 0.2 s apart, at
        /// most 3 s more, so that what follows reads where it settled.
        @MainActor
        private static func contentScrolledDown(anchor: XCUIElement, from minY: CGFloat, target: XCUIElement) -> Bool {
            let start = Date()
            while true {
                let moved = anchor.exists ? anchor.frame.minY < minY : target.exists
                if moved { break }
                guard Date().timeIntervalSince(start) < 3 else { return false }
                RunLoop.current.run(until: Date().addingTimeInterval(0.1))
            }
            let settleStart = Date()
            while !target.exists, Date().timeIntervalSince(settleStart) < 3 {
                RunLoop.current.run(until: Date().addingTimeInterval(0.1))
            }
            guard target.exists else { return true }
            var top = target.frame.minY
            let moved = Date()
            while Date().timeIntervalSince(moved) < 3 {
                RunLoop.current.run(until: Date().addingTimeInterval(0.2))
                let next = target.frame.minY
                if next == top { break }
                top = next
            }
            return true
        }
    #endif
}
