import XCTest

/// ListRow's behaviour that a unit test cannot reach, on the catalog's `list-row` and `list-row-in-list` entries: what
/// assistive technology meets (the pressable row a button named by its words, selected or not, unavailable when
/// disabled; the static row one text element, selected; a chosen row announced as selected; the check at the start and
/// the chevron's cell their own elements), a press anywhere on the row that runs its action, a press on the check or on
/// the chevron's cell that neither runs nor presses the row, a row inside a system `List` with its swipe actions, and
/// keyboard focus and Space on macOS (decisions/0001, Q2, "Revision of Q1 at implementation" and "Measured").
///
/// Each entry says what its rows did in a text, `ListRowCatalogID.summary` and `ListRowCatalogID.listSummary` in
/// WestronCatalog.
final class ListRowBehaviorTests: XCTestCase {
    /// Must match `ListRowCatalogID` in WestronCatalog.
    private enum ID {
        static let check = "list-row.live.check"
        static let branch = "list-row.live.branch"
        static let summary = "list-row.live.summary"
        static let listCheck = "list-row.list.check"
        static let listSummary = "list-row.list.summary"
        static let choiceSummary = "list-row.choice.summary"
        static let choiceCheck = "list-row.choice.check"
    }

    private var app: XCUIApplication!

    @MainActor
    private func launch(_ entry: String = "list-row", summary: String = ID.summary, arguments: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-WestronEntry", entry] + arguments
        app.launch()
        XCTAssertTrue(app.staticTexts[summary].waitForExistence(timeout: 30), "the entry did not render")
    }

    @MainActor
    override func setUp() async throws {
        continueAfterFailure = false
    }

    @MainActor
    override func tearDown() async throws {
        app?.terminate()
    }

    /// A text's string: iOS puts it in the label, macOS in the value.
    @MainActor
    private func text(_ id: String) -> String {
        let text = app.staticTexts[id]
        return text.label.isEmpty ? (text.value as? String ?? "") : text.label
    }

    /// The live summary without its count of presses: "selected: inbox; actions: 0; done: no; cell: 0".
    @MainActor
    private func state() -> String {
        let summary = text(ID.summary)
        return summary.range(of: "; presses: ").map { String(summary[..<$0.lowerBound]) } ?? summary
    }

    /// How many presses the live rows' system Buttons began.
    @MainActor
    private func presses() -> Int {
        let summary = text(ID.summary)
        return summary.range(of: "; presses: ").flatMap { Int(summary[$0.upperBound...]) } ?? -1
    }

    /// The check of a task's row: a switch on iOS, a checkbox on macOS (`CheckboxBehaviorTests`).
    @MainActor
    private func check(_ id: String) -> XCUIElement {
        #if os(macOS)
            let element = app.checkBoxes[id]
        #else
            let element = app.switches[id]
        #endif
        XCTAssertTrue(element.waitForExistence(timeout: 5), "no check \(id)")
        return element
    }

    /// The row's button, the last whose label starts with `title`: the live rows stand at the end of the entry, after
    /// the samples of the states, the tree and the drag, which repeat their words.
    @MainActor
    private func row(_ title: String) -> XCUIElement {
        let matches = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title))
        XCTAssertTrue(matches.firstMatch.waitForExistence(timeout: 5), "no row button \(title)")
        return matches.element(boundBy: matches.count - 1)
    }

    /// The live branch, Projects, and the Disclosure chevron's cell at its end (#120): the row's identifier reaches the
    /// cell inside it. The cell is the narrower, a button on iOS and a disclosure triangle on macOS, where the row is
    /// one too, as the system gives a DisclosureGroup style's label that role (`DisclosureBehaviorTests`).
    @MainActor
    private func branch() -> (row: XCUIElement, cell: XCUIElement) {
        let query = app.descendants(matching: .any).matching(
            NSPredicate(
                format: "identifier == %@ AND (elementType == %d OR elementType == %d)", ID.branch,
                XCUIElement.ElementType.button.rawValue, XCUIElement.ElementType.disclosureTriangle.rawValue))
        XCTAssertTrue(query.firstMatch.waitForExistence(timeout: 5), "no branch")
        let elements = query.allElementsBoundByIndex.filter { !$0.frame.isEmpty }.sorted {
            $0.frame.width < $1.frame.width
        }
        XCTAssertEqual(elements.count, 2, "the branch is not one row and one cell")
        // On macOS the identifier lands on a group around the cell's disclosure triangle: the triangle inside it.
        let cell = elements[0]
        let inner = cell.descendants(matching: .disclosureTriangle).firstMatch
        return (elements[elements.count - 1], cell.label.isEmpty && inner.exists ? inner : cell)
    }

    /// The elements whose label is `label`, of any type.
    @MainActor
    private func named(_ label: String) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label))
    }

    /// One line of what the hierarchy holds for an element, printed for the report.
    @MainActor
    private func line(_ name: String, _ element: XCUIElement) -> String {
        "list-row: \(name): type \(element.elementType.rawValue), label \(element.label), "
            + "value \(String(describing: element.value)), selected \(element.isSelected), "
            + "enabled \(element.isEnabled), frame \(element.frame)"
    }

    @MainActor
    private func press(_ element: XCUIElement) {
        #if os(macOS)
            element.click()
        #else
            element.tap()
        #endif
    }

    /// Holds a press on the element long enough for a system Button under it to report its press.
    @MainActor
    private func hold(_ element: XCUIElement) {
        element.press(forDuration: 0.6)
    }

    @MainActor
    private func press(_ coordinate: XCUICoordinate) {
        #if os(macOS)
            coordinate.click()
        #else
            coordinate.tap()
        #endif
    }

    /// Scrolls the page until the element is on screen: the live rows stand at the end of the entry.
    @MainActor
    private func reveal(_ element: XCUIElement) {
        // Hittable is not enough: an element half under the window's bottom edge is hittable at its visible part, and a
        // press at its middle lands outside. It is revealed when its whole frame stands inside the window: on iOS below
        // the status bar and above the home indicator, on macOS below the title bar.
        #if os(macOS)
            let margin: CGFloat = 28
        #else
            let margin: CGFloat = 60
        #endif
        let window = app.windows.firstMatch.frame.insetBy(dx: 0, dy: margin)
        for _ in 0..<12 where !(element.isHittable && window.contains(element.frame)) {
            #if os(macOS)
                app.scrollViews.firstMatch.scroll(byDeltaX: 0, deltaY: -200)
            #else
                app.swipeUp()
            #endif
        }
        XCTAssertTrue(window.contains(element.frame), "\(element) never came wholly on screen")
    }

    /// The pressable row is a button named by its title, its second line and the words of its trailing slot, in that
    /// order; the selected row is announced as selected; a disabled row as unavailable. The check at the start is its own
    /// element before the row's, keeping its role, value and name, the chevron's cell its own element after it, and
    /// the row's leading icon is no element. The static row is one element of text, no button, announced as selected.
    /// The hierarchy measured is printed and attached.
    @MainActor
    func testAssistiveTechnologyMeetsTheRow() {
        launch()
        let hierarchy = XCTAttachment(string: app.debugDescription)
        hierarchy.name = "list-row-hierarchy"
        // The live rows' part of the hierarchy, in the log for the report.
        for text in app.debugDescription.split(separator: "\n")
        where ["Inbox", "Today", "plumber", "Archived", "Tomorrow", "Projects", "washers"].contains(
            where: text.contains)
        {
            print("list-row: hierarchy: \(text.trimmingCharacters(in: .whitespaces))")
        }
        hierarchy.lifetime = .keepAlways
        add(hierarchy)
        let inbox = row("Inbox, 12")
        print(line("inbox", inbox))
        XCTAssertEqual(inbox.label, "Inbox, 12")
        XCTAssertTrue(inbox.isSelected, "the selected row is not announced as selected")
        XCTAssertTrue(inbox.isEnabled)
        XCTAssertEqual(inbox.descendants(matching: .image).count, 0, "the row's icon is an element of its own")
        // Nor beside the button: every image across the row's height is counted, under the button or not. This row
        // stands in a plain stack in the scroll view, where `.accessibilityHidden(true)` alone already dropped the icon
        // (#182); the lazy stack's rows, where a tile stood beside its row's button (#174), are held by
        // `testDecorativeSlotContentIsNoElement`.
        XCTAssertEqual(
            app.images.allElementsBoundByIndex.filter { (inbox.frame.minY...inbox.frame.maxY).contains($0.frame.midY) }
                .map { "\($0.identifier) \($0.label) \($0.frame)" }, [], "the row's icon is an element beside the row")
        let today = row("Today")
        print(line("today", today))
        XCTAssertEqual(today.label, "Today")
        XCTAssertFalse(today.isSelected)
        let task = row("Call the plumber")
        print(line("task", task))
        XCTAssertEqual(task.label, "Call the plumber, Tomorrow")
        let done = check(ID.check)
        print(line("check", done))
        XCTAssertEqual(done.label, "Call the plumber")
        XCTAssertFalse(done.isSelected)
        XCTAssertLessThan(done.frame.minX, task.frame.minX, "the check does not stand before the row's words")
        let archived = row("Archived")
        print(line("archived", archived))
        XCTAssertFalse(archived.isEnabled, "the disabled row is not announced as unavailable")
        // Each row's words are read once, as the row's name: no text outside the button repeats them. XCUITest lists the
        // words under the button as texts too, which are the button's; under a westron Button, since #131, it lists
        // nothing (ButtonBehaviorTests' `testIconIsNoElement`).
        // The samples above the live rows repeat Inbox, so only the words that are the live rows' alone are counted.
        for name in ["Today", "Call the plumber, Tomorrow"] {
            XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == %@", name)).count, 1, "\(name) twice")
        }
        for (title, inside) in [("Today", row("Today")), ("Tomorrow", task)] {
            let all = named(title).count
            let under = inside.descendants(matching: .any).matching(NSPredicate(format: "label == %@", title)).count
            XCTAssertEqual(all - under, inside.label == title ? 1 : 0, "\(title) is read outside its row")
        }
        // Of the live rows, the selected one alone is announced as selected; the check is not.
        XCTAssertFalse(task.isSelected)
        XCTAssertFalse(archived.isSelected)
        // The branch's chevron cell, the real Disclosure's, is its own element after the row's, named by its title.
        let (projects, cell) = branch()
        print(line("projects", projects))
        print(line("cell", cell))
        XCTAssertEqual(projects.label, "Projects")
        XCTAssertEqual(cell.label, "Projects")
        XCTAssertGreaterThanOrEqual(cell.frame.minX, projects.frame.maxX - 0.5, "the cell is not after the row's words")
        // The static row: one element of its words, no button, announced as selected.
        // A text's string is its label on iOS and its value on macOS.
        let washers = app.staticTexts.matching(
            NSPredicate(format: "label == %@ OR value == %@", "Buy washers", "Buy washers"))
        XCTAssertEqual(washers.count, 1, "the static row's words are not one element")
        XCTAssertEqual(
            app.buttons.matching(NSPredicate(format: "label == %@", "Buy washers")).count, 0,
            "the static row is announced as a button")
        let still = washers.firstMatch
        print(line("static", still))
        XCTAssertTrue(still.isSelected, "the selected static row is not announced as selected")
    }

    /// A press on a row runs its action and chooses it; a press on the check at its start toggles the check and leaves
    /// the row's action alone.
    @MainActor
    func testRowActionAndTheCheckKeepsItsPress() {
        launch()
        XCTAssertEqual(state(), "selected: inbox; actions: 0; done: no; cell: 0")
        let today = row("Today")
        reveal(today)
        press(today)
        XCTAssertEqual(state(), "selected: today; actions: 1; done: no; cell: 0")
        XCTAssertTrue(row("Today").isSelected, "the selected row is not announced as selected")
        let done = check(ID.check)
        reveal(done)
        #if os(macOS)
            Thread.sleep(forTimeInterval: NSEvent.doubleClickInterval)
        #endif
        press(done)
        XCTAssertEqual(state(), "selected: today; actions: 1; done: yes; cell: 0", "the check's press ran the row")
        // The disabled row takes no press, though its action counts.
        let archived = row("Archived")
        reveal(archived)
        press(archived.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        XCTAssertEqual(state(), "selected: today; actions: 1; done: yes; cell: 0", "the disabled row ran its action")
    }

    /// A chosen row, the current value of a choice (decisions/0002): a button named by its words alone, announced as
    /// selected, though it draws nothing of the selected look, which a UI test cannot see (the unit tests and the
    /// snapshot matrix hold it); the decorative check at its end adds no word; the named Icon at its start stays its own
    /// element and is not selected; a press on another row moves chosen, and the selected state with it; a Checkbox at
    /// the start of a chosen row stays its own control and is not selected. The elements are printed.
    @MainActor
    func testChosenRowIsAnnouncedAsSelected() {
        launch()
        let kitchen = row("Kitchen")
        reveal(kitchen)
        let library = row("Library")
        reveal(library)
        let flag = named("Flagged").firstMatch
        XCTAssertTrue(flag.exists, "the named Icon at the chosen row's start is no element")
        print(line("chosen kitchen", kitchen))
        print(line("chosen library", library))
        print(line("chosen flag", flag))
        for (index, image) in app.images.allElementsBoundByIndex.enumerated()
        where kitchen.frame.insetBy(dx: -60, dy: 0).intersects(image.frame) {
            print(line("chosen image #\(index)", image))
        }
        XCTAssertEqual(text(ID.choiceSummary), "chosen: kitchen")
        XCTAssertEqual(kitchen.label, "Kitchen", "the check or chosen adds a word to the row's name")
        XCTAssertTrue(kitchen.isSelected, "the chosen row is not announced as selected")
        XCTAssertEqual(library.label, "Library")
        XCTAssertFalse(library.isSelected, "a row that is not chosen is announced as selected")
        XCTAssertFalse(flag.isSelected, "chosen reached the named Icon at the row's start")
        // The row's element is the words' column, after the named element at its start, as a selected row's is. (A row
        // whose start is a decorative Icon, Library, chosen or not, has an element that also covers the hidden Icon:
        // measured on iOS 26.3, the same at rest, so not chosen's.)
        XCTAssertGreaterThanOrEqual(kitchen.frame.minX, flag.frame.maxX - 0.5, "the row's element covers its start")
        press(library)
        XCTAssertEqual(text(ID.choiceSummary), "chosen: library", "the press did not choose Library")
        XCTAssertTrue(row("Library").isSelected, "the row chosen by a press is not announced as selected")
        XCTAssertEqual(row("Library").label, "Library")
        XCTAssertFalse(row("Kitchen").isSelected, "the row no longer chosen is still announced as selected")
        XCTAssertFalse(named("Flagged").firstMatch.isSelected)
        // A Checkbox at the start of a chosen row stays its own control, not selected: the leak of a selected trait
        // written on the row, which decisions/0002 measured and turned down, must not come back with chosen.
        let workshop = row("Workshop")
        reveal(workshop)
        press(workshop)
        XCTAssertEqual(text(ID.choiceSummary), "chosen: workshop", "the press did not choose Workshop")
        let chosenWorkshop = row("Workshop")
        let packed = check(ID.choiceCheck)
        print(line("chosen workshop", chosenWorkshop))
        print(line("chosen workshop check", packed))
        XCTAssertEqual(chosenWorkshop.label, "Workshop", "the check at the start joined the row's name")
        XCTAssertTrue(chosenWorkshop.isSelected, "the chosen row is not announced as selected")
        XCTAssertEqual(packed.label, "Pack the toolbox")
        XCTAssertFalse(packed.isSelected, "chosen reached the Checkbox at the row's start")
        XCTAssertLessThan(
            packed.frame.minX, chosenWorkshop.frame.minX, "the check does not stand before the row's words")
        XCTAssertFalse(row("Library").isSelected, "the row no longer chosen is still announced as selected")
    }

    /// One line of what a snapshot of the hierarchy holds for an element: its type, label, identifier, selected and
    /// frame.
    private static func line(_ element: XCUIElementSnapshot) -> String {
        "type \(element.elementType.rawValue), label \"\(element.label)\", id \"\(element.identifier)\", "
            + "selected \(element.isSelected), frame \(element.frame)"
    }

    /// Every element under `element` in the snapshot, depth first.
    private static func descendants(of element: XCUIElementSnapshot) -> [XCUIElementSnapshot] {
        element.children.flatMap { [$0] + descendants(of: $0) }
    }

    /// The titles of the `list-row` entry's last section, rows with a decorative IconTile in a `LazyVStack`.
    private static let lazyRows = ["Groceries", "Holidays"]
    /// The lazy stack's rows of the insertion mark, `ListRowSample.lazyMarkRows` in WestronCatalog.
    private static let lazyMarkRows = ["Kitchen", "Garage"]

    /// Decorative content of a slot is no element (the contract's accessibility: an IconTile or an Icon without a
    /// label is hidden), under the row's button or beside it, as `ButtonBehaviorTests.testIconIsNoElement` holds a
    /// Button's icon: the Icons at the start and the decorative check at a chosen row's end, the IconTiles at the start,
    /// in the `list-row` entry's scroll view, among them the rows of its last section, a `LazyVStack`, laid out by
    /// launching it scrolled to its end; and the Icons at the start of rows in a system List's cells,
    /// `list-row-in-list`. No image with no name stands anywhere in either entry, none across the lazy rows' height,
    /// and no element under a row's button is an image or is announced as selected. Measured on iOS 26.3 before #182:
    /// the check an image under the chosen row's button, selected; in a List's cell each Icon an image beside its row's
    /// button (#151); a decorative IconTile in a lazy stack an image beside the button (#174, the pattern
    /// `choice-list-sheet`). The named Icon, "Flagged", stays its image. Every image and every row's tree is printed.
    @MainActor
    func testDecorativeSlotContentIsNoElement() throws {
        let samples: [(entry: String, summary: String, least: Int, end: Bool)] = [
            ("list-row", ID.summary, 20, true), ("list-row", ID.summary, 20, false),
            ("list-row-in-list", ID.listSummary, 8, false),
        ]
        for (entry, summary, least, end) in samples {
            launch(entry, summary: summary, arguments: end ? ["-WestronScrollAnchor", "1"] : [])
            if end {
                for title in Self.lazyRows {
                    XCTAssertTrue(row(title).waitForExistence(timeout: 5), "no lazy row \(title)")
                    let frame = row(title).frame
                    XCTAssertEqual(
                        app.images.allElementsBoundByIndex.filter { (frame.minY...frame.maxY).contains($0.frame.midY) }
                            .map { "\($0.identifier) \($0.label) \($0.frame)" }, [],
                        "\(title): an image beside the lazy stack's row, its decorative tile")
                }
            }
            let all = Self.descendants(of: try app.snapshot())
            let images = all.filter { $0.elementType == .image }
            let rows = all.filter { $0.elementType == .button }
            print("MEASURE decorative slot: \(entry): \(rows.count) buttons, \(images.count) images")
            for image in images {
                print("MEASURE decorative slot: \(entry): image: " + Self.line(image))
            }
            XCTAssertGreaterThanOrEqual(rows.count, least, "\(entry) holds fewer rows than its samples")
            XCTAssertEqual(
                images.filter { $0.label.isEmpty }.map(Self.line), [],
                "\(entry): an image with no name, a decorative glyph")
            if entry == "list-row" {
                XCTAssertEqual(images.filter { $0.label == "Flagged" }.count, 1, "the named Icon is not one image")
            }
            for row in rows {
                let under = Self.descendants(of: row)
                print(
                    (["MEASURE decorative slot: \(entry): button: " + Self.line(row)]
                        + under.map { "MEASURE decorative slot: \(entry):   under it: " + Self.line($0) })
                        .joined(separator: "\n"))
                XCTAssertEqual(
                    under.filter { $0.elementType == .image }.map(Self.line), [],
                    "\(entry): \(row.label): an image under the row's button")
                XCTAssertEqual(
                    under.filter(\.isSelected).map(Self.line), [],
                    "\(entry): \(row.label): an element under the row's button is announced as selected")
            }
            app.terminate()
        }
    }

    /// The insertion mark is not announced (the contract's accessibility) and is no element: no element of type other
    /// with no name, no value and nothing under it, with no size or as thin as the mark's line (`stroke.thick` or less
    /// across), on the `list-row` entry, whose marked rows stand in a plain stack and in a lazy stack at its end, nor
    /// on `list-row-in-list`, whose marked rows are a `List`'s cells. Measured on iOS 26.3 before #205, with the mark's
    /// place and its Rule's line hidden alone: beside each marked row of the lazy stack and in each marked cell an
    /// element of no size at the middle of the row's edge the mark is not on, and the line, 2 pt tall, from the level's
    /// slot to the row's trailing padding. macOS: both are hidden alone there (`DecorativeGlyph`), and the same is
    /// expected, unproven until a runner runs it. Every such element is printed.
    @MainActor
    func testInsertionMarkIsNoElement() throws {
        let samples: [(entry: String, summary: String, marked: [String], end: Bool)] = [
            ("list-row", ID.summary, Self.lazyMarkRows, true),
            ("list-row-in-list", ID.listSummary, ["Garden", "Home", "Work", "Notes", "Trips"], false),
        ]
        for (entry, summary, marked, end) in samples {
            launch(entry, summary: summary, arguments: end ? ["-WestronScrollAnchor", "1"] : [])
            for title in marked {
                XCTAssertTrue(row(title).waitForExistence(timeout: 5), "\(entry): no marked row \(title)")
            }
            let all = Self.descendants(of: try app.snapshot())
            let marks = all.filter {
                $0.elementType == .other && $0.label.isEmpty && $0.identifier.isEmpty && "\($0.value ?? "")".isEmpty
                    && $0.children.isEmpty && ($0.frame.isEmpty || min($0.frame.width, $0.frame.height) <= 2)
            }
            for element in marks { print("MEASURE insertion mark: \(entry): " + Self.line(element)) }
            XCTAssertEqual(marks.map(Self.line), [], "\(entry): an insertion mark is an element")
            app.terminate()
        }
    }

    /// The rows of the state `chosen` in the page's sections "Pressable, in each state" and "Static, in each state":
    /// each announced as selected, the pressable one a button and the static one one text element with no button.
    /// Neither holds a check, so the selected state comes from `.chosen(_:)` alone, not from a glyph (decisions/0002,
    /// "What the measurements say", 1); and this is the one test of the static form's `chosen: selected`.
    @MainActor
    func testChosenStateRowsAreSelected() {
        launch()
        // Each row's element is named by all its words, the title and the count of its trailing slot; under it XCUITest
        // lists the title's text too, which is the element's (iOS 26.3: "static, chosen" inside "static, chosen, 12").
        let words = (pressable: "pressable, chosen, 12", static: "static, chosen, 12")
        let pressable = app.buttons.matching(NSPredicate(format: "label == %@", words.pressable))
        XCTAssertEqual(pressable.count, 1, "the pressable chosen row is not one button")
        print(line("pressable chosen", pressable.firstMatch))
        XCTAssertTrue(pressable.firstMatch.isSelected, "the pressable chosen row is not announced as selected")
        // A text's string is its label on iOS and its value on macOS.
        let still = app.staticTexts.matching(
            NSPredicate(format: "label == %@ OR value == %@", words.static, words.static))
        XCTAssertEqual(still.count, 1, "the static chosen row's words are not one element")
        XCTAssertEqual(
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "static, chosen")).count, 0,
            "the static chosen row is announced as a button")
        print(line("static chosen", still.firstMatch))
        XCTAssertTrue(still.firstMatch.isSelected, "the static chosen row is not announced as selected")
        // The rows at rest beside them, for contrast: the same sample, not selected.
        let rest = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "pressable, rest"))
        XCTAssertFalse(rest.firstMatch.isSelected, "the pressable row at rest is announced as selected")
    }

    /// The chevron's cell takes its own press: it folds the branch and never runs the row's action.
    @MainActor
    func testChevronCellKeepsItsPress() {
        launch()
        reveal(branch().cell)
        press(branch().cell)
        XCTAssertEqual(state(), "selected: inbox; actions: 0; done: no; cell: 1", "the cell's press ran the row")
        // The row beside it still runs its action.
        press(branch().row)
        XCTAssertEqual(state(), "selected: projects; actions: 1; done: no; cell: 1")
    }

    #if os(macOS)
        /// MEASURE (#163, throwaway): where the pointer is, in the screen's top-left coordinates XCUITest's frames use.
        @MainActor
        private func pointer() -> String {
            let location = NSEvent.mouseLocation
            let height = NSScreen.screens.first?.frame.height ?? 0
            return String(format: "(%.1f, %.1f)", location.x, height - location.y)
        }

        /// MEASURE (#163, throwaway): one gesture on an element, with the readout, the count of presses, the pointer
        /// and the time it took around it.
        @MainActor
        private func sample(_ name: String, _ element: XCUIElement, _ gesture: () -> Void) {
            Thread.sleep(forTimeInterval: NSEvent.doubleClickInterval + 0.2)
            let before = text(ID.summary)
            print(
                "MEASURE hold: \(name): before: frame \(element.frame), hittable \(element.isHittable), "
                    + "pointer \(pointer()), readout \"\(before)\"")
            let start = Date()
            gesture()
            let took = Date().timeIntervalSince(start)
            let pointerAfter = pointer()
            var after = text(ID.summary)
            for _ in 0..<10 where after == before {
                Thread.sleep(forTimeInterval: 0.1)
                after = text(ID.summary)
            }
            print(
                "MEASURE hold: \(name): took \(String(format: "%.2f", took)) s, pointer after \(pointerAfter), "
                    + "readout \"\(after)\", changed \(after != before)")
        }

        /// MEASURE (#163, throwaway): posts a mouse down and up at a point through Quartz, held for `duration`.
        @MainActor
        private func quartzHold(_ point: CGPoint, duration: TimeInterval, clickState: Int64) {
            let down = CGEvent(
                mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
            down?.setIntegerValueField(.mouseEventClickState, value: clickState)
            down?.post(tap: .cghidEventTap)
            Thread.sleep(forTimeInterval: duration)
            let up = CGEvent(
                mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left)
            up?.setIntegerValueField(.mouseEventClickState, value: clickState)
            up?.post(tap: .cghidEventTap)
            Thread.sleep(forTimeInterval: 0.3)
        }

        /// MEASURE (#163, throwaway): which held press reaches the check, the chevron's cell and the row on this Mac.
        @MainActor
        func testMeasureHeldPress() {
            print("MEASURE hold: system \(ProcessInfo.processInfo.operatingSystemVersionString)")
            print("MEASURE hold: post event access \(CGPreflightPostEventAccess())")
            print("MEASURE hold: double click interval \(NSEvent.doubleClickInterval)")
            launch()
            let done = check(ID.check)
            reveal(done)
            for index in 0..<4 {
                print("MEASURE hold: settle \(index): frame \(done.frame), hittable \(done.isHittable)")
                Thread.sleep(forTimeInterval: 0.25)
            }
            let middle = { (element: XCUIElement) in
                element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            }
            let center = { (element: XCUIElement) in CGPoint(x: element.frame.midX, y: element.frame.midY) }
            sample("check press 0.6", done) { done.press(forDuration: 0.6) }
            sample("check press 0.1", done) { done.press(forDuration: 0.1) }
            sample("check press 1.5", done) { done.press(forDuration: 1.5) }
            sample("check coordinate press 0.6", done) { middle(done).press(forDuration: 0.6) }
            sample("check hover then press 0.6", done) {
                done.hover()
                done.press(forDuration: 0.6)
            }
            sample("check click", done) { done.click() }
            sample("check click 0.6 drag to itself", done) { done.click(forDuration: 0.6, thenDragTo: done) }
            sample("check coordinate click 0.6 drag to itself", done) {
                middle(done).click(forDuration: 0.6, thenDragTo: middle(done))
            }
            sample("check coordinate click 0.1 drag hold 0.5", done) {
                middle(done).click(
                    forDuration: 0.1, thenDragTo: middle(done), withVelocity: .default, thenHoldForDuration: 0.5)
            }
            sample("check quartz 0.6 click state 1", done) { quartzHold(center(done), duration: 0.6, clickState: 1) }
            sample("check quartz 0.6 click state 0", done) { quartzHold(center(done), duration: 0.6, clickState: 0) }
            sample("check press 0.6 again", done) { done.press(forDuration: 0.6) }
            let today = row("Today")
            reveal(today)
            sample("row press 0.6", today) { today.press(forDuration: 0.6) }
            sample("row click", today) { today.click() }
            sample("row click 0.6 drag to itself", today) { today.click(forDuration: 0.6, thenDragTo: today) }
            sample("row coordinate click 0.6 drag to itself", today) {
                middle(today).click(forDuration: 0.6, thenDragTo: middle(today))
            }
            sample("row quartz 0.6 click state 1", today) { quartzHold(center(today), duration: 0.6, clickState: 1) }
            reveal(branch().cell)
            let cell = branch().cell
            sample("cell press 0.6", cell) { cell.press(forDuration: 0.6) }
            sample("cell click", cell) { cell.click() }
            sample("cell click 0.6 drag to itself", cell) { cell.click(forDuration: 0.6, thenDragTo: cell) }
            sample("cell coordinate click 0.6 drag to itself", cell) {
                middle(cell).click(forDuration: 0.6, thenDragTo: middle(cell))
            }
        }
    #endif

    /// A press held on the check at the start never presses the row: the row's system Button begins no press, so the
    /// row does not tint as pressed; a press held on the row does. The counts of begun presses are printed.
    @MainActor
    func testPressOnTheCheckDoesNotPressTheRow() {
        launch()
        let done = check(ID.check)
        reveal(done)
        let before = presses()
        #if os(macOS)
            print(
                "MEASURE hold: test: before: \(Date().timeIntervalSince1970), frame \(done.frame), "
                    + "hittable \(done.isHittable), pointer \(pointer()), readout \"\(text(ID.summary))\"")
        #endif
        hold(done)
        #if os(macOS)
            print(
                "MEASURE hold: test: after: \(Date().timeIntervalSince1970), pointer \(pointer()), "
                    + "readout \"\(text(ID.summary))\"")
        #endif
        print("list-row: presses after holding the check: \(presses() - before)")
        XCTAssertEqual(presses(), before, "a press on the check pressed the row")
        XCTAssertEqual(state(), "selected: inbox; actions: 0; done: yes; cell: 0")
        reveal(branch().cell)
        let cell = branch().cell
        hold(cell)
        print("list-row: presses after holding the cell: \(presses() - before)")
        XCTAssertEqual(presses(), before, "a press on the chevron's cell pressed the row")
        let today = row("Today")
        reveal(today)
        hold(today)
        print("list-row: presses after holding the row: \(presses() - before)")
        XCTAssertGreaterThan(presses(), before, "a press held on the row began no press: the measure is blind")
    }

    /// The row's whole frame is its hit area: a press at the row's far end, past its words and its trailing slot, where
    /// nothing is drawn, runs its action. The frames are printed.
    @MainActor
    func testHitAreaIsTheWholeRow() {
        launch()
        let today = row("Today")
        reveal(today)
        let window = app.windows.firstMatch.frame
        print(line("today", today))
        print("list-row: window frame \(window)")
        // At the row's height, 4 pt inside the window's trailing edge and the page's margin: the row's highlight, past
        // the words.
        let end = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero).withOffset(
            CGVector(dx: today.frame.maxX - 4 - window.minX, dy: today.frame.midY - window.minY))
        press(end)
        XCTAssertEqual(state(), "selected: today; actions: 1; done: no; cell: 0", "a press at the row's end missed it")
        // Below the words, inside the row's padding: the row's frame is at least the platform's target high.
        #if os(macOS)
            let target: CGFloat = 28
        #else
            let target: CGFloat = 44
        #endif
        let inbox = row("Inbox, 12")
        print(line("inbox", inbox))
        XCTAssertGreaterThanOrEqual(inbox.frame.height, target - 0.5, "the row's element is lower than the target")
        // Inbox stands right above Today: 3 pt above Today's top edge is the bottom of Inbox's row, in its padding.
        let low = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero).withOffset(
            CGVector(dx: today.frame.maxX - 4 - window.minX, dy: today.frame.minY - 3 - window.minY))
        press(low)
        XCTAssertEqual(state(), "selected: inbox; actions: 2; done: no; cell: 0", "a press low in the row missed it")
    }

    /// Rows in a system List: a row's action runs, the check at the start of the first keeps its own press, and on iOS
    /// the List's swipe action deletes a row (decisions/0001, Q2: promised inside a List on this measurement). On macOS
    /// the swipe is a trackpad's gesture, which XCUITest cannot make; it is not measured there.
    @MainActor
    func testRowsInAList() {
        launch("list-row-in-list", summary: ID.listSummary)
        XCTAssertEqual(text(ID.listSummary), "actions: 0; done: no; deleted: none")
        let first = row("Call the plumber")
        print(line("list row", first))
        XCTAssertEqual(first.label, "Call the plumber")
        press(first.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)))
        XCTAssertEqual(text(ID.listSummary), "actions: 1; done: no; deleted: none", "the row's action did not run")
        let done = check(ID.listCheck)
        print(line("list check", done))
        #if os(macOS)
            Thread.sleep(forTimeInterval: NSEvent.doubleClickInterval)
        #endif
        press(done)
        XCTAssertEqual(text(ID.listSummary), "actions: 1; done: yes; deleted: none", "the check's press ran the row")
        #if os(iOS)
            let rent = row("Pay the rent")
            rent.swipeLeft()
            let delete = app.buttons["Delete"]
            XCTAssertTrue(delete.waitForExistence(timeout: 5), "the List's swipe action did not appear")
            delete.tap()
            XCTAssertEqual(
                text(ID.listSummary), "actions: 1; done: yes; deleted: Pay the rent", "the swipe action did not run")
        #endif
    }

    /// Whether the element has the keyboard focus.
    @MainActor
    private func hasFocus(_ element: XCUIElement) -> Bool {
        element.value(forKey: "hasKeyboardFocus") as? Bool ?? false
    }

    /// macOS, with the system's keyboard navigation on: Tab reaches a row's action and the check nested in a row, and
    /// Space runs the row, as the system's buttons are; skipped with the setting off, as
    /// `ChipBehaviorTests.testKeyboardFocusAndSpace` is.
    @MainActor
    func testKeyboardFocusAndSpace() throws {
        #if os(macOS)
            guard UserDefaults.standard.integer(forKey: "AppleKeyboardUIMode") & 2 != 0 else {
                throw XCTSkip("the system's keyboard navigation is off on this Mac")
            }
            launch()
            app.windows.firstMatch.click()
            // The check nested in the task's row is reached as its own control.
            let done = check(ID.check)
            var reachedCheck = false
            for _ in 0..<80 {
                app.typeKey(.tab, modifierFlags: [])
                if hasFocus(done) {
                    reachedCheck = true
                    break
                }
            }
            XCTAssertTrue(reachedCheck, "Tab never moved the keyboard focus to the check nested in the row")
            let today = row("Today")
            var reached = false
            for _ in 0..<80 {
                app.typeKey(.tab, modifierFlags: [])
                if hasFocus(today) {
                    reached = true
                    break
                }
            }
            XCTAssertTrue(reached, "Tab never moved the keyboard focus to the row")
            let ring = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
            ring.name = "list-row-keyboard-focus"
            ring.lifetime = .keepAlways
            add(ring)
            app.typeKey(" ", modifierFlags: [])
            XCTAssertEqual(state(), "selected: today; actions: 1; done: no; cell: 0", "Space did not run the row")
        #else
            throw XCTSkip("keyboard focus is measured on macOS")
        #endif
    }
}
