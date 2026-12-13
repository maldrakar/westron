import WestronCatalog
import XCTest

/// The accessibility audit of every catalog entry (issue #25). It runs from `tools/apple/check.sh a11y`.
///
/// Each test is one configuration: it opens every entry of `Catalog.entries` in isolation, with that configuration's
/// launch arguments, and runs `performAccessibilityAudit` with the configuration's audit types on every screenful of
/// the page, scrolling down to its end. Every issue the audit reports fails the test, except the ones in
/// `suppressions`, each with its reason. A new entry is audited without any change here.
///
/// The Dynamic Type and text clipped audits enlarge the text of the page they look at, and a dragged scroll view goes
/// back to its top when its content grows. Where the system's size reaches the page (`testDefaultSettings`), they run
/// in a pass of their own: one launch per window of the page, held in view by the catalog's scroll anchor
/// (`-WestronScrollAnchor`) from the top of the page to its bottom (see `audit(entryID:_:)`).
///
/// Failures of the machinery, not of a page, are told apart from the audit's findings (#74). On the CI runner the
/// simulator now and then stalls for a minute or more, and whatever the test asks of it then fails: terminating or
/// launching the catalog, a UI query, the audit itself ("Audit failed to complete in time", -56), or the entry does
/// not render. XCTest stops the test method at a failed terminate, launch, query or drag, so the rest of the entries go
/// unaudited. Withholding such a failure from XCTest (not passing it on in `record(_:)`) keeps the method going, but on
/// an app in an unknown state; so the test records every failure as it comes and only reports, one line per event (see
/// `record(_:)`): which entries it audits, when each starts and finishes, and each failure with its kind,
/// `infrastructure` (`isInfrastructure(_:)`) or `finding` (everything else, the audit's issues first). `tools/apple/check.sh a11y` reads those lines and runs the test once more for the entries the first run did
/// not finish or that failed for infrastructure alone, with "a11y: retrying …" in its output; an entry with a finding
/// is never audited again, so a finding that shows once still fails the run.
final class CatalogAccessibilityAuditTests: XCTestCase {
    override func setUp() {
        super.setUp()
        // One entry's issues must not hide the next entry's.
        continueAfterFailure = true
    }

    /// Reports every failure with the entry it belongs to and its kind, for `tools/apple/check.sh a11y`, which retries
    /// the entries that failed for infrastructure alone; then records it as usual: nothing is dropped here.
    override func record(_ issue: XCTIssue) {
        let description = issue.compactDescription.replacingOccurrences(of: "\n", with: " ")
        let kind = Self.isInfrastructure(description) ? "infrastructure" : "finding"
        let place = currentEntry.map { "in \($0)" } ?? "outside an entry"
        print("a11y: \(currentTest): failure \(place) (\(kind)): \(description)")
        super.record(issue)
    }

    /// Starts the messages of this test's own infrastructure failures: an entry that did not render, an audit that did
    /// not complete twice, the `WESTRON_A11Y_FAIL_ONCE` hook. XCTest puts "failed - " before an `XCTFail` message.
    static let infrastructurePrefix = "infrastructure: "

    /// Whether a failure is the machinery's, told by how its message starts, never by text further in, where a page's
    /// own labels can appear. Each message is XCTest's for a request to the simulator, which no audit issue and no
    /// assertion of this test produces (those are `describe(_:)`'s issue texts and this file's `XCTFail` messages):
    /// - this test's own (`infrastructurePrefix`): an entry that did not render, an audit that did not complete twice;
    /// - "Failed to terminate dev.westron.catalog:<pid>: …", a terminate: the CI runner (#74; again in run
    ///   44444325775, `testDarkIncreasedContrast`, which passed on its retry);
    /// - "Application 'dev.westron.catalog' does not have a process ID", a launch: the CI runner (#74);
    /// - "Failed to <request>: Timed out while …", a request that timed out: a UI query on the CI runner (#74); a UI
    ///   query, a drag and a screenshot when the local simulator's `testmanagerd` was stopped for minutes;
    /// - "Failed to get background assertion for target app with pid <pid>: Timed out while acquiring background
    ///   assertion.", a launch (`app.launch()` in `launch(_:_:)`) on a stalled simulator: the CI runner, run
    ///   44444325775, `testDefaultSettings` 2/3, in the shard's first entry;
    /// - "Failed to launch <XCUIApplicationImpl: 0x… dev.westron.catalog at …> via Xcode: Timed out while launching
    ///   application via Xcode.", a launch that timed out: the CI runner, run 44444325775, in the snapshot matrix's
    ///   first `app.launch()` (`SnapshotMatrixTests`, removed in #92), the same call as here; between the angle
    ///   brackets is XCTest's description of the app, its address and path. A launch that fails otherwise, an app
    ///   that crashes on an entry, stays a finding;
    /// - "Unable to update application state promptly for <… springboard …>", alone or after XCTest's "Failed to
    ///   <request>: ", a request XCTest could not finish because the simulator's SpringBoard did not answer in time:
    ///   the simulator's, named in the review of phase 5. No run of ci.yml or accessibility-audit.yml from 2026-11-21
    ///   to 2026-12-01 holds it (their job logs and artifacts searched); "springboard" is matched only inside the
    ///   sentence XCTest starts the message with, where no page's label stands;
    /// - "Critical process SpringBoard crashed in …", the simulator's SpringBoard dying under the test: the CI runner,
    ///   run 46469632310 (#215), in `button-states`, where it was taken for a finding and failed the leg unretried.
    /// Every other failure is a finding. A message joins only with evidence that it is the machinery's.
    static func isInfrastructure(_ description: String) -> Bool {
        description.hasPrefix(infrastructurePrefix) || description.hasPrefix("failed - " + infrastructurePrefix)
            || description.hasPrefix("Failed to terminate dev.westron.catalog:")
            || description.hasPrefix("Application 'dev.westron.catalog' does not have a process ID")
            || description.hasPrefix("Critical process SpringBoard crashed")
            || description.prefixMatch(of: #/Failed to [a-z ]+: Timed out while /#) != nil
            || description.prefixMatch(
                of: #/Failed to get background assertion for target app with pid [0-9]+: Timed out while acquiring /#)
                != nil
            || description.prefixMatch(
                of: #/Failed to launch <XCUIApplicationImpl: [^>]+> via Xcode: Timed out while launching application/#)
                != nil
            || description.prefixMatch(
                of: #/(Failed to [a-z ]+: )?Unable to update application state promptly for <[^>]*springboard/#
                    .ignoresCase())
                != nil
    }

    /// The test method and the entry being audited, for `record(_:)`.
    private var currentTest = "?"
    private var currentEntry: String?

    /// The default: the system's font size, the light theme, standard contrast. Every audit type runs. The theme is
    /// set, not left to the simulator, so the run does not depend on the machine.
    @MainActor
    func testDefaultSettings() {
        audit(Configuration(appearance: .light, types: Configuration.allTypes), test: "testDefaultSettings")
    }

    /// The largest accessibility font size. Every audit type runs except `dynamicType`: the catalog pins this size in
    /// the view tree (`-WestronDynamicType`), so a text cannot follow the system size the audit sets, and the audit
    /// would report every text. `testDefaultSettings` runs the `dynamicType` audit with the system's size.
    @MainActor
    func testAccessibilityDynamicType() {
        audit(
            Configuration(
                appearance: .light, dynamicType: "accessibility5", types: Configuration.typesWithoutDynamicType),
            test: "testAccessibilityDynamicType")
    }

    /// Increased contrast, the `-hc` themes: only colors change, so the contrast audit runs.
    @MainActor
    func testIncreasedContrast() {
        audit(
            Configuration(appearance: .light, increasedContrast: true, types: .contrast), test: "testIncreasedContrast")
    }

    /// The dark theme: only colors change, so the contrast audit runs.
    @MainActor
    func testDarkAppearance() {
        audit(Configuration(appearance: .dark, types: .contrast), test: "testDarkAppearance")
    }

    /// The dark theme with increased contrast.
    @MainActor
    func testDarkIncreasedContrast() {
        audit(
            Configuration(appearance: .dark, increasedContrast: true, types: .contrast),
            test: "testDarkIncreasedContrast")
    }

    // MARK: - Running the audit

    struct Configuration: Sendable {
        enum Appearance: String, Sendable {
            case light, dark
        }

        let appearance: Appearance
        var increasedContrast = false
        /// A `-WestronDynamicType` size; `nil` follows the system's.
        var dynamicType: String? = nil
        let types: XCUIAccessibilityAuditType

        var arguments: [String] {
            var arguments = ["-WestronAppearance", appearance.rawValue]
            if increasedContrast { arguments += ["-WestronContrast", "high"] }
            if let dynamicType { arguments += ["-WestronDynamicType", dynamicType] }
            return arguments
        }

        #if os(iOS)
            static let allTypes: XCUIAccessibilityAuditType = [
                .contrast, .elementDetection, .hitRegion, .sufficientElementDescription, .dynamicType, .textClipped,
                .trait,
            ]
            static let typesWithoutDynamicType = allTypes.subtracting(.dynamicType)
        #else
            static let allTypes: XCUIAccessibilityAuditType = [
                .contrast, .elementDetection, .hitRegion, .sufficientElementDescription, .action, .parentChild,
            ]
            /// macOS has no Dynamic Type audit.
            static let typesWithoutDynamicType = allTypes
        #endif
    }

    /// The audit types that change the system's text size to see how the page follows it.
    #if os(iOS)
        private static let sizeChangingTypes: XCUIAccessibilityAuditType = [.dynamicType, .textClipped]
    #else
        private static let sizeChangingTypes: XCUIAccessibilityAuditType = []
    #endif
    /// How far a drag moves the page: most of a screen, so that consecutive screenfuls overlap.
    private static let step = 0.65
    /// The most screenfuls a page is audited in; a page that does not end by then fails.
    private static let maxScreens = 30
    /// How long a page has to stay still to count as settled, and how long it may take.
    private static let stillInterval: TimeInterval = 0.25
    private static let settleTimeout: TimeInterval = 5
    /// The entries that did not stop moving within `settleTimeout`: later waits on them are short, so that a page
    /// with a running animation costs one timeout, not one per screenful.
    private var restlessEntries: Set<String> = []
    /// Where the iOS status bar ends, once looked up.
    private var statusBarBottom: CGFloat?

    @MainActor
    private func audit(_ configuration: Configuration, test: String) {
        currentTest = test
        // WESTRON_ENTRY=<id>[,<id>…] narrows the run to those entries: to fix an entry's issues, or to split a run.
        let environment = ProcessInfo.processInfo.environment
        var entries =
            environment["WESTRON_ENTRY"].map { $0.split(separator: ",").map(String.init) }
            ?? Catalog.entries.map(\.id)
        XCTAssertFalse(entries.isEmpty, "the catalog registry has no entries")
        // WESTRON_ENTRY_SHARD=<i>/<n> then takes every n-th of them from the i-th: parallel jobs split a run with it.
        if let text = environment["WESTRON_ENTRY_SHARD"] {
            do throws(CatalogShard.ParseError) {
                let shard = try CatalogShard(text)
                entries = shard.select(entries)
                print("a11y: shard \(shard): \(entries.joined(separator: ", "))")
            } catch {
                XCTFail("\(error)")
                return
            }
            XCTAssertFalse(entries.isEmpty, "WESTRON_ENTRY_SHARD=\(text) selects no entry")
        }
        // A test hook (#74): WESTRON_A11Y_FAIL_ONCE=<id> fails that entry for infrastructure before it is audited, as a
        // stalled simulator would. `tools/apple/check.sh a11y` passes it to the first run only, so its retry shows.
        let failOnce = environment["WESTRON_A11Y_FAIL_ONCE"]
        print("a11y: \(test): entries \(entries.joined(separator: ","))")
        for entryID in entries {
            currentEntry = entryID
            print("a11y: \(test): started \(entryID)")
            XCTContext.runActivity(named: "\(entryID) \(configuration.arguments.joined(separator: " "))") { _ in
                if entryID == failOnce {
                    XCTFail("\(Self.infrastructurePrefix)\(entryID): injected by WESTRON_A11Y_FAIL_ONCE")
                    return
                }
                audit(entryID: entryID, configuration)
            }
            print("a11y: \(test): finished \(entryID)")
            currentEntry = nil
        }
    }

    /// Audits an entry a screenful at a time, down to the end of the page: the audit sees only what is on screen.
    ///
    /// The Dynamic Type and text clipped audits enlarge the page's text, and a scroll view that the drags moved goes
    /// back to its top when its content grows: they would measure the top of the page on every screenful. And after
    /// them, the page's accessibility tree and its pixels disagree for a while, so that an audit of another type reads
    /// every text as failing contrast. So where the system's size reaches the page (`testDefaultSettings`), they run
    /// in a pass of their own, with no drags: a fresh launch per window of the page, each held in view by the
    /// catalog's scroll anchor (`-WestronScrollAnchor`), from the top of the page to its bottom. Where the catalog
    /// pins the size, the enlarging does not reach the page, and they run with the rest.
    @MainActor
    private func audit(entryID: String, _ configuration: Configuration) {
        let separate =
            configuration.dynamicType == nil ? configuration.types.intersection(Self.sizeChangingTypes) : []
        guard let screens = auditScreens(entryID, configuration, types: configuration.types.subtracting(separate))
        else { return }
        guard !separate.isEmpty else { return }
        // One window more than the screenfuls, from the top to the bottom, so that the windows overlap; a page of one
        // screenful gets its top and its bottom, which the enlarged text pushes below the screen.
        let windows = screens + 1
        for window in 0..<windows {
            let anchor = Double(window) / Double(windows - 1)
            guard
                let (app, entry) = launch(
                    entryID, configuration.arguments + ["-WestronScrollAnchor", String(format: "%.3f", anchor)])
            else { return }
            settle(entry, entryID, screen: window + 1)
            auditScreen(app, entryID, configuration, types: separate, screen: window + 1, nextDrag: nil)
            app.terminate()
        }
    }

    /// Launches the catalog on the entry; `nil` after a failure when it does not show.
    @MainActor
    private func launch(_ entryID: String, _ arguments: [String]) -> (XCUIApplication, XCUIElement)? {
        let app = XCUIApplication()
        app.launchArguments = ["-WestronEntry", entryID] + arguments
        app.launch()

        let entry = app.descendants(matching: .any)[CatalogAccessibilityID.entry]
        let problem = app.descendants(matching: .any)[CatalogAccessibilityID.problem]
        let appeared = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in entry.exists || problem.exists },
            object: nil
        )
        guard XCTWaiter.wait(for: [appeared], timeout: 30) == .completed else {
            XCTFail("\(Self.infrastructurePrefix)\(entryID): the catalog did not render the entry within 30 s")
            app.terminate()
            return nil
        }
        if problem.exists {
            XCTFail("\(entryID): \(problem.label)")
            app.terminate()
            return nil
        }
        return (app, entry)
    }

    /// Audits every screenful of the page with the types given, on one launch, and returns how many screenfuls the
    /// page has; `nil` when the entry did not show.
    @MainActor
    @discardableResult
    private func auditScreens(
        _ entryID: String, _ configuration: Configuration, types: XCUIAccessibilityAuditType
    ) -> Int? {
        guard let (app, entry) = launch(entryID, configuration.arguments) else { return nil }
        defer { app.terminate() }
        var position = scrollPosition(entry)
        for screen in 1...Self.maxScreens {
            settle(entry, entryID, screen: screen)
            let dragged = draggedPage(entry)
            if screen == 1 && dragged != entry {
                print("a11y: \(entryID) is dragged by its scroll view, which ends at \(dragged.frame.maxY)")
            }
            let deferred = auditScreen(
                app, entryID, configuration, types: types, screen: screen, nextDrag: dragged.frame.height * Self.step)
            // The end is where a drag no longer moves the page. It is told by where the page's first text is after
            // each drag (an audit may move the page a little), not by a picture: the scroll indicator shows after
            // every drag, at the end of the page too.
            #if os(macOS)
                // An entry that presents a sheet on macOS (`choice-list-sheet`): the page under it takes no scroll,
                // and the sheet, which fits at the Mac's one text size, is audited where it stands, in one screenful.
                if app.sheets.count > 0 {
                    for issue in deferred {
                        XCTFail("\(entryID), screen \(screen): \(issue) (cut by the bottom of the sheet)")
                    }
                    return screen
                }
            #endif
            scrollDown(dragged)
            settle(entry, entryID, screen: screen)
            let next = scrollPosition(entry)
            if next == position {
                // No screenful follows to show the deferred elements whole, so they count here.
                for issue in deferred {
                    XCTFail("\(entryID), screen \(screen): \(issue) (cut by the bottom of the last screenful)")
                }
                #if os(macOS)
                    if screen == 1 {
                        // Not verified that the scroll event reaches the page on macOS: a longer page that does not
                        // move is audited on its first screenful only.
                        print("a11y: \(entryID) did not move when scrolled; on macOS only its first screenful is sure")
                    }
                #endif
                return screen
            }
            position = next
        }
        XCTFail("\(entryID): the page did not end within \(Self.maxScreens) screenfuls")
        return Self.maxScreens
    }

    /// Audits what is on screen with the types given. `nextDrag` is how far the drag after this screenful moves the
    /// page, `nil` when none follows. Returns the contrast issues deferred to the next screenful (`performAudit`).
    @MainActor
    @discardableResult
    private func auditScreen(
        _ app: XCUIApplication, _ entryID: String, _ configuration: Configuration, types: XCUIAccessibilityAuditType,
        screen: Int, nextDrag: CGFloat?
    ) -> [String] {
        guard !types.isEmpty else { return [] }
        // An audit now and then gives up ("Audit failed to complete in time", -56): it is run once more, for a stalled
        // simulator. One that gives up twice is moved by a few points (`auditMoved`): the contrast audit gives up at
        // some scroll positions every time, and a point away from one it completes (#127).
        do {
            return try performAudit(app, entryID, configuration, types: types, screen: screen, nextDrag: nextDrag)
        } catch {
            print("a11y: retrying the audit of \(entryID), screen \(screen): it did not complete (\(error))")
            do {
                return try performAudit(app, entryID, configuration, types: types, screen: screen, nextDrag: nextDrag)
            } catch {
                #if os(iOS)
                    return auditMoved(
                        app, entryID, configuration, types: types, screen: screen, nextDrag: nextDrag, error: error)
                #else
                    XCTFail(
                        "\(Self.infrastructurePrefix)\(entryID), screen \(screen): the audit did not complete: \(error)"
                    )
                    return []
                #endif
            }
        }
    }

    #if os(iOS)
        /// How far from where the screenful was `auditMoved` aims to move the page: far enough to leave a position
        /// where the audit gives up (about a point wide, #127).
        private static let moveTarget: CGFloat = 10
        /// How much less than asked a slow drag moves the page (the touch slop): measured on 2026-11-24, 17.5 pt asked
        /// moved it 7.3 pt, 20 pt asked 9.7 and 10.0 pt. A drag asks for the move it wants plus this.
        private static let touchSlop: CGFloat = 10
        /// The least move that counts: a drag that moved the page less did not leave the position.
        private static let leastMove: CGFloat = 1
        /// The most the page may be moved for an audit, measured: the page's margin (`space.200`, 16 pt), so that at
        /// the top of a page no element starts in the strip a move on scrolls off; and less than `dragMargin`. The
        /// same slow drag, held before its release, has moved the page 146.3 pt once, for a reason not found (30 of
        /// 30 moved it 10.0 pt on 2026-11-24, also right after an audit gave up, with no motion after the release).
        /// So a move is not trusted: it is measured after every drag and corrected until it lies within this bound
        /// (`move(_:_:screen:from:direction:)`), and a page outside it is not audited.
        private static let maxMove: CGFloat = 16
        /// The most drags a move may take to land within `leastMove...maxMove`; beyond them, that side is not audited.
        private static let moveAttempts = 4

        /// Audits a screenful whose audit gave up twice where the page is, at position P, with the page moved by a few
        /// points: on 2026-11-24 the contrast audit of `list-row` at accessibility5 gave up at screen 14 on every try,
        /// and completed in 0.36 s with the page 7 pt further; a page of its rows alone gave up with one row's top at
        /// 15 pt on screen and completed at 14 and 16 pt, even with every row transparent, so the position decides,
        /// not the pixels (#127).
        ///
        /// A moved audit sees the screenful less a strip at one edge, so the test works out which of the elements that
        /// P showed whole it did not see whole, and the screenful passes only when every one of them is seen whole by
        /// another audit:
        /// - the page is first moved on by f points, which scrolls a strip of f points off the top. f is measured from
        ///   the elements' frames, and the page is audited there only when f is within `leastMove...maxMove` (`move`).
        ///   An element that P showed whole is seen whole moved on unless it starts in that strip;
        /// - an element in the strip was seen whole on the screenful before, when there is one (the drags of
        ///   `auditScreens`, from screen 2) and it showed the element whole: the drag between them is `nextDrag`, give
        ///   or take `dragMargin`, and since f is less than `dragMargin`, no element in the strip was deferred to this
        ///   screenful (`cutByBottom`). Screen 1, and every window of the Dynamic Type pass, has none;
        /// - for what is still not seen whole, the page is moved back to b points before P (b measured and held within
        ///   the same bounds), which scrolls a strip of b points off the bottom: an element is seen whole there unless
        ///   it ends in that strip.
        /// When both moved audits complete, an issue on an element both see is reported once (`ReportedIssues`).
        /// The elements are the page's, from one snapshot of the tree at P (`pageElements`), less those that stay put
        /// when the page moves (`moving`).
        /// Elements the edges of P cut are judged as on any screenful: the one before showed the ones at the top whole,
        /// and the ones at the bottom are deferred to the next. The issues deferred to the next screenful are the last
        /// audit's, which the next drag starts from. When the moved audits do not see every element whole (the top of
        /// a page whose first element starts within f points of it, the bottom of the last screenful, a move that does
        /// not land within the bounds, an audit that gives up again), the entry fails for infrastructure, naming the
        /// elements; `tools/apple/check.sh a11y` then audits it again in a run of its own, and the run goes on to the
        /// next entry.
        @MainActor
        private func auditMoved(
            _ app: XCUIApplication, _ entryID: String, _ configuration: Configuration,
            types: XCUIAccessibilityAuditType, screen: Int, nextDrag: CGFloat?, error: Error
        ) -> [String] {
            let place = "\(entryID), screen \(screen)"
            let entry = app.descendants(matching: .any)[CatalogAccessibilityID.entry]
            guard entry.exists else {
                XCTFail("\(Self.infrastructurePrefix)\(place): the audit did not complete: \(error)")
                return []
            }
            let visible = visibleArea(app)
            let atP = pageElements(entry)
            // The elements P showed whole, which some audit must see whole.
            var unseen = atP.filter { $0.frame.minY >= visible.minY && $0.frame.maxY <= visible.maxY }
            var deferred: [String]?
            var tried: [String] = []
            let reported = ReportedIssues()

            // Moved on: a strip of f points off the top.
            let onward = move(entry, entryID, screen: screen, from: atP, direction: 1)
            let forward = onward.offset
            unseen = Self.moving(unseen, after: onward.elements, shift: forward)
            let whole = unseen.count
            var seenBefore = 0
            let forwardLabel = String(format: "moved on by %.1f pt", forward)
            if onward.held {
                if let issues = try? performAudit(
                    app, entryID, configuration, types: types, screen: screen, nextDrag: nextDrag,
                    moved: Moved(label: forwardLabel, offset: forward, reported: reported))
                {
                    deferred = issues
                    unseen.removeAll { $0.frame.minY - forward >= visible.minY }
                    tried.append("\(forwardLabel): completed")
                    if let nextDrag, screen > 1, forward < Self.dragMargin {
                        let count = unseen.count
                        unseen.removeAll { $0.frame.maxY + nextDrag + Self.dragMargin <= visible.maxY }
                        seenBefore = count - unseen.count
                    }
                } else {
                    tried.append("\(forwardLabel): gave up again")
                }
            } else {
                tried.append("\(forwardLabel): \(onward.reason)")
            }

            // Moved back: a strip of b points off the bottom, for what is still not seen whole.
            if !unseen.isEmpty {
                let back = move(entry, entryID, screen: screen, from: atP, direction: -1)
                let backward = -back.offset
                unseen = Self.moving(unseen, after: back.elements, shift: backward)
                let label = String(format: "moved back by %.1f pt", backward)
                if back.held {
                    if let issues = try? performAudit(
                        app, entryID, configuration, types: types, screen: screen, nextDrag: nextDrag,
                        moved: Moved(label: label, offset: back.offset, reported: reported))
                    {
                        deferred = issues
                        unseen.removeAll { $0.frame.maxY + backward <= visible.maxY }
                        tried.append("\(label): completed")
                    } else {
                        tried.append("\(label): gave up again")
                    }
                } else {
                    tried.append("\(label): \(back.reason)")
                }
            }

            guard unseen.isEmpty, let deferred else {
                let names = unseen.map(\.description).joined(separator: "; ")
                XCTFail(
                    "\(Self.infrastructurePrefix)\(place): the audit did not complete (\(error)), and moved, it did "
                        + "not see the whole screenful (\(tried.joined(separator: ", "))); not audited: "
                        + (names.isEmpty ? "the screenful" : names))
                return []
            }
            print(
                "a11y: \(place): audited whole with the page moved (\(tried.joined(separator: ", "))): of the "
                    + "\(whole) elements it showed whole, \(whole - seenBefore) were seen whole by a moved audit and "
                    + "\(seenBefore) at the top by the screenful before")
            return deferred
        }

        /// Where a move of `auditMoved` left the page: how far from P, measured (positive on, negative back), the
        /// page's elements there, and whether that is within `leastMove...maxMove` in the direction asked; when not,
        /// why.
        struct Move {
            let offset: CGFloat
            let elements: [PageElement]
            let held: Bool
            let reason: String
        }

        /// Moves the page from P, where `atP` was taken, by `moveTarget` points on (`direction` 1) or back (-1), from
        /// wherever it is now, and measures the move after every drag. A drag that lands outside
        /// `leastMove...maxMove` is corrected by another drag, toward `moveTarget`, up to `moveAttempts` drags in all;
        /// a drag that does not move the page ends the tries (the end of the page). Each drag is logged with what it
        /// asked, where it left the page and how long it took.
        @MainActor
        private func move(
            _ entry: XCUIElement, _ entryID: String, screen: Int, from atP: [PageElement], direction: CGFloat
        ) -> Move {
            let way = direction > 0 ? "on" : "back"
            var elements = pageElements(entry)
            var offset = Self.shift(from: atP, to: elements)
            var drags = 0
            var stuck = false
            func held() -> Bool { (Self.leastMove...Self.maxMove).contains(direction * offset) }
            while !held() && !stuck && drags < Self.moveAttempts {
                let gap = direction * Self.moveTarget - offset
                let asked = gap + (gap > 0 ? Self.touchSlop : -Self.touchSlop)
                let started = Date()
                nudge(entry, by: asked)
                let took = Date().timeIntervalSince(started)
                settle(entry, entryID, screen: screen)
                drags += 1
                elements = pageElements(entry)
                let next = Self.shift(from: atP, to: elements)
                print(
                    "a11y: \(entryID), screen \(screen): moving \(way), drag \(drags) asked "
                        + String(format: "%.1f pt from %.1f pt, the page is now %.1f pt ", asked, offset, next)
                        + String(format: "from where it was (the drag took %.2f s)", took))
                stuck = abs(next - offset) < Self.leastMove
                offset = next
            }
            guard !held() else { return Move(offset: offset, elements: elements, held: true, reason: "") }
            let reason =
                stuck
                ? "the page did not move \(way)"
                : String(
                    format: "not within %.0f…%.0f pt %@ after %d drags: not audited there", Self.leastMove,
                    Self.maxMove, way, drags)
            return Move(offset: offset, elements: elements, held: false, reason: reason)
        }

        /// An element of the page, for `auditMoved`: what tells it apart, and its frame.
        struct PageElement: CustomStringConvertible {
            let type: XCUIElement.ElementType
            let label: String
            let identifier: String
            let frame: CGRect

            /// The same element after a move: everything but where it is.
            var key: String { "\(type.rawValue)|\(label)|\(identifier)|\(frame.minX)|\(frame.width)|\(frame.height)" }
            var description: String { "\(type.rawValue) \"\(label)\" [\(identifier)] at \(frame)" }
        }

        /// The kinds of element that only hold others: the audit judges what is in them.
        private static let containerTypes: Set<XCUIElement.ElementType> = [
            .any, .application, .window, .scrollView, .table, .collectionView, .group,
        ]

        /// The page's elements that the audit judges, from one snapshot of the entry's tree: every element with a
        /// frame, a control with its texts as well as the texts, but not a container, nor an `other` with no label
        /// (a stack's group, a guide's line).
        @MainActor
        private func pageElements(_ entry: XCUIElement) -> [PageElement] {
            guard let root = try? entry.snapshot() else { return [] }
            var elements: [PageElement] = []
            func walk(_ snapshot: XCUIElementSnapshot) {
                if !snapshot.frame.isEmpty, !Self.containerTypes.contains(snapshot.elementType),
                    snapshot.elementType != .other || !snapshot.label.isEmpty
                {
                    elements.append(
                        PageElement(
                            type: snapshot.elementType, label: snapshot.label, identifier: snapshot.identifier,
                            frame: snapshot.frame))
                }
                snapshot.children.forEach(walk)
            }
            root.children.forEach(walk)
            return elements
        }

        /// The elements that moved with the page between two snapshots, by `shift` points: not the system's scroll
        /// indicator, which stays where it is, and is not the page's to audit.
        static func moving(_ elements: [PageElement], after: [PageElement], shift: CGFloat) -> [PageElement] {
            guard abs(shift) >= leastMove else { return elements }
            let stationary = Set(after.map { "\($0.key)|\($0.frame.minY)" })
            return elements.filter { !stationary.contains("\($0.key)|\($0.frame.minY)") }
        }

        /// How far the page moved on between two snapshots, in points (negative when it moved back): the move most of
        /// the elements found in both made, so that an element that moved by itself or came and went does not count.
        static func shift(from before: [PageElement], to after: [PageElement]) -> CGFloat {
            let afterByKey = Dictionary(after.map { ($0.key, [$0]) }, uniquingKeysWith: +)
            var moves: [CGFloat: Int] = [:]
            for element in before {
                guard let match = afterByKey[element.key], match.count == 1 else { continue }
                // To a third of a point, the iPhone's pixel.
                let move = ((element.frame.minY - match[0].frame.minY) * 3).rounded() / 3
                moves[move, default: 0] += 1
            }
            return moves.max { $0.value < $1.value || ($0.value == $1.value && abs($0.key) > abs($1.key)) }?.key ?? 0
        }
    #endif

    /// A moved audit of `auditMoved`: its label for the log, how far the page is from where the screenful was
    /// (positive on, negative back), and the issues the screenful's moved audits have reported.
    struct Moved {
        let label: String
        let offset: CGFloat
        let reported: ReportedIssues
    }

    /// The issues a screenful's moved audits have reported, each by its element as it lies where the screenful was:
    /// an issue that the audit moved on reported is not reported again by the audit moved back, which sees the same
    /// element.
    final class ReportedIssues {
        /// Each issue by what tells it apart but where it is, with its element's top where the screenful was.
        private var issues: [(key: String, top: CGFloat?)] = []

        /// Records the issue; `false` when it was recorded already: the same issue on the same element, whose top
        /// where the screenful was lies within a point (the move is measured to a third of one).
        @MainActor
        func insert(_ issue: XCUIAccessibilityAuditIssue, offset: CGFloat) -> Bool {
            var key = "\(issue.auditType.rawValue)|\(issue.compactDescription)"
            var top: CGFloat?
            if let element = issue.element {
                let frame = element.frame
                key += "|\(element.elementType.rawValue)|\(element.label)|\(element.identifier)"
                key += "|\(frame.minX)|\(frame.width)|\(frame.height)"
                top = frame.minY + offset
            }
            let seen = issues.contains { old in
                guard old.key == key else { return false }
                guard let top, let oldTop = old.top else { return top == nil && old.top == nil }
                return abs(top - oldTop) < 1
            }
            if !seen { issues.append((key, top)) }
            return !seen
        }
    }

    @MainActor
    private func performAudit(
        _ app: XCUIApplication, _ entryID: String, _ configuration: Configuration, types: XCUIAccessibilityAuditType,
        screen: Int, nextDrag: CGFloat?, moved: Moved? = nil
    ) throws -> [String] {
        let visible = visibleArea(app)
        // The system's navigation bar of an entry that holds one; nil for every other entry.
        let bars = app.navigationBars
        let navigationBar = bars.count > 0 ? bars.firstMatch.frame : nil
        var deferred: [String] = []
        // Looked up at the first contrast issue only: most screenfuls report none.
        var clipping: ClippingScrollView.Lookup?
        func clippingScrollView() -> ClippingScrollView? {
            if let clipping { return clipping.scroll }
            let found = ClippingScrollView.look(app)
            clipping = found
            return found.scroll
        }
        // Each audit's time, for the audits that give up (#127): one that completes takes 0.2–3.5 s, one that gives
        // up 15 s.
        let started = Date()
        var outcome = "gave up"
        defer {
            print(
                "a11y: \(entryID), screen \(screen)\(moved.map { ", \($0.label)" } ?? ""): audit \(outcome) in "
                    + String(format: "%.2f s", Date().timeIntervalSince(started)))
        }
        try app.performAccessibilityAudit(for: types) { issue in
            // After a drag, the contrast audit also reports an element off the screen or under the status bar,
            // measured on pixels that are not its own (the clock over a line of text). Such an element is judged on
            // the screenful before, which showed it whole: a drag moves the page by two thirds of the screen.
            if issue.auditType == .contrast, let element = issue.element, !element.frame.isEmpty,
                element.frame.minY < visible.minY || !element.frame.intersects(visible)
            {
                print(
                    "a11y: suppressed in \(entryID): \(Self.describe(issue)) (off the screen or under the status bar)")
                return true
            }
            // The same below the edge of a scroll view that ends above the bottom of the screen, where a sample stands
            // under it (`ClippingScrollView`): the scroll view does not draw an element of its own there, and the
            // audit measures it on the sample's pixels. It is judged on the screenful that shows it. An element of
            // the sample itself is the sample's, and counts.
            if issue.auditType == .contrast, let element = issue.element, !element.frame.isEmpty,
                let scroll = clippingScrollView(), element.frame.minY >= scroll.bottom
            {
                print("a11y: \(entryID): \(scroll.explain(element))")
                if !scroll.standsOutside(element) {
                    print(
                        "a11y: suppressed in \(entryID): \(Self.describe(issue)) (below the scroll view's edge, "
                            + "under it a sample outside the scroll view)")
                    return true
                }
            }
            // The same under a navigation bar, which only a pattern's entry that is a sheet's content holds
            // (`choice-list-sheet`): the system's bar stays put and the page scrolls under it. A page's element that
            // reaches under the bar is measured on the bar's pixels, and is judged on the screenful before; the bar's
            // own title and buttons are measured on the page beneath them after a drag, and are judged on the first
            // screenful, where nothing of the page is under the bar.
            if issue.auditType == .contrast, let element = issue.element, !element.frame.isEmpty,
                let bar = navigationBar, bar.contains(element.frame) ? screen > 1 : element.frame.minY < bar.maxY
            {
                print("a11y: suppressed in \(entryID): \(Self.describe(issue)) (under or in the navigation bar)")
                return true
            }
            // A suppressed issue is not the entry's wherever it is, so it is not deferred to a screenful that may
            // never come (the text field's focus pages, whose last line the keyboard covers).
            if let suppression = Self.suppressions.first(where: {
                $0.matches(issue, entryID: entryID, configuration: configuration)
            }) {
                print("a11y: suppressed in \(entryID): \(Self.describe(issue)) (\(suppression.reason))")
                return true
            }
            // The same at the bottom: an element the bottom of the screen cuts is measured on the strip that shows,
            // under the home indicator, whose color changes with the page beneath it. On the CI runner "Report not
            // sent" on color-in-use, 18 pt of it on screen, failed contrast once and passed on the rerun (#74). It is
            // judged on the next screenful, but only if the next drag brings it whole into view; if no screenful
            // follows after all (the page ends), it counts (`auditScreens`). An element that the edge of a scroll view
            // with a sample under it cuts (`ClippingScrollView`) is measured on the sample's pixels too: the same.
            if issue.auditType == .contrast, let element = issue.element, let nextDrag,
                Self.cutByBottom(element.frame, visible: visible, nextDrag: nextDrag)
                    || clippingScrollView().map({ scroll in
                        var page = visible
                        page.size.height = max(scroll.bottom - visible.minY, 0)
                        return !scroll.standsOutside(element)
                            && Self.cutByBottom(element.frame, visible: page, nextDrag: nextDrag)
                    }) == true
            {
                let description = Self.describe(issue)
                print(
                    "a11y: deferred in \(entryID), screen \(screen): \(description) (cut by the bottom of the screen; "
                        + "the next screenful shows it whole)")
                deferred.append(description)
                return true
            }
            // Two moved audits of one screenful see much of it twice: an issue the first reported is not the second's.
            if let moved, !moved.reported.insert(issue, offset: moved.offset) {
                print(
                    "a11y: reported already in \(entryID), screen \(screen): \(Self.describe(issue)) (\(moved.label); "
                        + "the screenful's other moved audit reported it)")
                return true
            }
            print("a11y: issue in \(entryID), screen \(screen): \(Self.describe(issue))")
            if issue.auditType == .contrast, let clipping, clipping.scroll == nil {
                print("a11y: \(entryID): no scroll view with a sample under it: \(clipping.reason)")
            }
            return false
        }
        outcome = "completed"
        return deferred
    }

    /// How far inside the screenful an element must lie after the drag to count as whole: a drag's distance varies by
    /// a few points.
    private static let dragMargin: CGFloat = 24

    /// Whether the bottom of the screen cuts the element, and the drag of `nextDrag` points up brings it whole into
    /// view, below the status bar.
    static func cutByBottom(_ frame: CGRect, visible: CGRect, nextDrag: CGFloat) -> Bool {
        frame.maxY > visible.maxY && frame.minY < visible.maxY
            && frame.minY - nextDrag >= visible.minY + dragMargin
            && frame.maxY - nextDrag <= visible.maxY - dragMargin
    }

    /// The page's scroll view where a sample of the entry stands under it, directly in the window: the samples outside
    /// the scroll view of `icon` and `icon-tile` (#188), the status line of `errors`. The scroll view ends above the
    /// bottom of the screen and clips its content at its edge, but the audit still reports an element that it hides
    /// there, measured on the pixels of the sample in its place: on the CI runner (iOS 27) a section's heading of
    /// `icon-tile` failed contrast on the sample's tile and words (the audit's own screenshot of the element shows
    /// them). A page with no text under its scroll view has none: its scroll view reaches the bottom of the screen.
    ///
    /// An element wholly below the edge is told by what is there outside the scroll view: it is the sample's when an
    /// element of its type, label and frame stands in the entry outside the scroll view, and the scroll view's hidden
    /// content otherwise. The frame stays: a match by type and label alone reported hidden content as the sample's in
    /// the `rule` entry, whose samples outside the scroll view repeat labels inside it ("Garden", "Reports", 30 pt and
    /// more apart; run 46576573570). On the runner, a lookup of the element among the scroll view's own descendants did
    /// not find the hidden heading, so the hidden content is not asked to be found; the sample, which is on screen, is.
    struct ClippingScrollView {
        /// An element of the snapshot: its type, label and frame.
        struct Seen {
            let type: XCUIElement.ElementType
            let label: String
            let frame: CGRect

            /// The same element, its frame read again: within half a point.
            func matches(_ type: XCUIElement.ElementType, _ label: String, _ frame: CGRect) -> Bool {
                type == self.type && label == self.label && abs(frame.minX - self.frame.minX) < 0.5
                    && abs(frame.minY - self.frame.minY) < 0.5 && abs(frame.width - self.frame.width) < 0.5
                    && abs(frame.height - self.frame.height) < 0.5
            }

            var description: String { "\(type.rawValue) \"\(label)\" at \(frame)" }
        }

        /// What the lookup found: the scroll view, or why there is none, for the log.
        struct Lookup {
            let scroll: ClippingScrollView?
            let reason: String
        }

        /// Where the scroll view ends on screen.
        let bottom: CGFloat
        /// The scroll view's descendants, as the snapshot gives them: for the log only.
        let inside: [Seen]
        /// The entry's elements outside the scroll view, the sample under it among them.
        let outside: [Seen]

        /// The entry's first scroll view, read in one snapshot, when a text of the entry outside it stands below it;
        /// none for every other page.
        @MainActor
        static func look(_ app: XCUIApplication) -> Lookup {
            let entry = app.descendants(matching: .any)[CatalogAccessibilityID.entry]
            let root: XCUIElementSnapshot
            do { root = try entry.snapshot() } catch {
                return Lookup(scroll: nil, reason: "no snapshot of the entry (\(error))")
            }
            guard let scroll = firstScrollView(root) else {
                return Lookup(scroll: nil, reason: "the entry holds no scroll view")
            }
            let bottom = scroll.frame.maxY
            var inside: [Seen] = []
            for child in scroll.children { collect(child, into: &inside) }
            var outside: [Seen] = []
            collect(root, into: &outside, skipping: scroll)
            guard outside.contains(where: { $0.type == .staticText && $0.frame.minY >= bottom - 0.5 }) else {
                return Lookup(
                    scroll: nil, reason: "no text of the entry stands under its scroll view, which ends at \(bottom)")
            }
            return Lookup(
                scroll: ClippingScrollView(bottom: bottom, inside: inside, outside: outside),
                reason: "the scroll view ends at \(bottom)")
        }

        /// Whether the element is one the entry holds outside the scroll view: the sample's, on screen.
        @MainActor
        func standsOutside(_ element: XCUIElement) -> Bool {
            let (type, label, frame) = (element.elementType, element.label, element.frame)
            return outside.contains { $0.matches(type, label, frame) }
        }

        /// What the lookup saw of the element, for the log, so that a run on another system explains itself.
        @MainActor
        func explain(_ element: XCUIElement) -> String {
            let (type, label, frame) = (element.elementType, element.label, element.frame)
            let sameInside = inside.filter { $0.type == type && $0.label == label }.map(\.description)
            let sameOutside = outside.filter { $0.type == type && $0.label == label }.map(\.description)
            let hidden = inside.filter { $0.frame.minY >= bottom }.count
            // The sample's elements whose pixels the audit may have measured for this one.
            let overlapping = outside.filter { !$0.frame.isEmpty && $0.frame.intersects(frame) }.map(\.description)
            return "below the scroll view's edge at \(bottom): \(type.rawValue) \"\(label)\" at \(frame); the "
                + "scroll view's snapshot holds \(inside.count) elements, \(hidden) of them below its edge; of that "
                + "type and label, inside: \(sameInside), outside: \(sameOutside); outside and overlapping it: "
                + "\(overlapping)"
        }

        private static func firstScrollView(_ snapshot: XCUIElementSnapshot) -> XCUIElementSnapshot? {
            if snapshot.elementType == .scrollView { return snapshot }
            for child in snapshot.children {
                if let found = firstScrollView(child) { return found }
            }
            return nil
        }

        private static func collect(
            _ snapshot: XCUIElementSnapshot, into seen: inout [Seen], skipping skipped: XCUIElementSnapshot? = nil
        ) {
            if let skipped, (snapshot as AnyObject) === (skipped as AnyObject) { return }
            seen.append(Seen(type: snapshot.elementType, label: snapshot.label, frame: snapshot.frame))
            for child in snapshot.children { collect(child, into: &seen, skipping: skipped) }
        }
    }

    /// The part of the screen the page shows itself on: below the status bar on iOS. Looked up once per run.
    @MainActor
    private func visibleArea(_ app: XCUIApplication) -> CGRect {
        let window = app.windows.firstMatch.frame
        #if os(iOS)
            if statusBarBottom == nil {
                let statusBar = XCUIApplication(bundleIdentifier: "com.apple.springboard").statusBars.firstMatch
                statusBarBottom = statusBar.exists ? statusBar.frame.maxY : 0
            }
            let top = statusBarBottom ?? 0
            return CGRect(x: window.minX, y: top, width: window.width, height: max(window.maxY - top, 0))
        #else
            return window
        #endif
    }

    /// Waits until two pictures of the entry in a row are the same: the layout and its animations have finished, the
    /// scroll has stopped. A page that is still moving after `settleTimeout` is audited as it is, with a line in the
    /// log, and is not waited for again.
    @MainActor
    private func settle(_ entry: XCUIElement, _ entryID: String, screen: Int) {
        guard !restlessEntries.contains(entryID) else {
            Thread.sleep(forTimeInterval: Self.stillInterval)
            return
        }
        var previous = entry.screenshot().pngRepresentation
        let deadline = Date().addingTimeInterval(Self.settleTimeout)
        while Date() < deadline {
            Thread.sleep(forTimeInterval: Self.stillInterval)
            let current = entry.screenshot().pngRepresentation
            if current == previous { return }
            previous = current
        }
        restlessEntries.insert(entryID)
        print(
            "a11y: \(entryID), screen \(screen): the page was still moving after \(Int(Self.settleTimeout)) s; it is "
                + "audited as it is, and not waited for again")
    }

    /// Where the page's first text is on screen: it moves when the page scrolls.
    @MainActor
    private func scrollPosition(_ entry: XCUIElement) -> CGRect {
        // A pattern's entry that is a sheet's content (`choice-list-sheet`) holds the system's navigation bar, whose
        // title is the entry's first text and stays put while the page scrolls. Words that stand under the scroll view,
        // directly in the window, stay put too: the samples outside the scroll view of `icon` and `icon-tile`, the
        // status line of `errors`. On the CI runner (iOS 27) `icon-tile`'s page moved at the drag, as the screen
        // recording shows, while the entry's first text did not, and the audit took the page's end after one
        // screenful. So where the entry holds a scroll view, the page's first text is its scroll view's; an entry with
        // none (a list's) is read as before.
        let scroll = entry.scrollViews.firstMatch
        let page = scroll.exists ? scroll : entry
        return page.descendants(matching: .staticText).firstMatch.frame
    }

    #if os(iOS)
        /// Drags the page slowly by `distance` points from the middle of the page, without momentum: up for a positive
        /// distance, which moves the page on, down for a negative one. The page usually moves by `touchSlop` less, but not
        /// always: `move(_:_:screen:from:direction:)` measures it. Where a sample stands under the scroll view, the drag
        /// is the scroll view's, as in `scrollDown(_:)` (`draggedPage(_:)`).
        @MainActor
        private func nudge(_ entry: XCUIElement, by distance: CGFloat) {
            let page = draggedPage(entry)
            let height = max(page.frame.height, 1)
            let from = page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let to = page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5 - distance / height))
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.2)
        }
    #endif

    /// What a drag moves the page by: the entry, or its scroll view where the scroll view ends above the entry's
    /// bottom, a sample standing under it (`icon`, `icon-tile`, `errors`). At the largest text sizes the sample under
    /// `icon-tile`'s scroll view is a quarter of the screen, and a drag from the entry's lower part started on it and
    /// moved nothing: the audit took the page's end after one screenful of eight. A pattern's entry that is a sheet's
    /// content (`choice-list-sheet`) is dragged as before.
    @MainActor
    private func draggedPage(_ entry: XCUIElement) -> XCUIElement {
        guard entry.navigationBars.count == 0 else { return entry }
        let scroll = entry.scrollViews.firstMatch
        guard scroll.exists, scroll.frame.maxY < entry.frame.maxY - 1 else { return entry }
        return scroll
    }

    /// Scrolls the page up by most of a screen, so that consecutive screenfuls overlap, without momentum.
    @MainActor
    private func scrollDown(_ entry: XCUIElement) {
        #if os(iOS)
            let start = entry.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15 + Self.step))
            let end = entry.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .default, thenHoldForDuration: 0.2)
        #else
            entry.scroll(byDeltaX: 0, deltaY: -entry.frame.height * Self.step)
        #endif
    }

    private static func describe(_ issue: XCUIAccessibilityAuditIssue) -> String {
        let element =
            issue.element.map { "\($0.elementType.rawValue) \"\($0.label)\" [\($0.identifier)] at \($0.frame)" }
            ?? "no element"
        return
            "\(issue.compactDescription) (type \(issue.auditType.rawValue)); \(element); \(issue.detailedDescription)"
    }

    // MARK: - Suppressions

    /// An issue the audit reports that is not a problem of the entry, or that the catalog cannot fix. Each has its
    /// reason; an audit type is never ignored as a whole.
    struct Suppression: Sendable {
        enum Scope: Sendable {
            /// One entry by its id.
            case entry(String)
            /// Every entry of a catalog section.
            case section(CatalogEntry.Section)
        }

        let scope: Scope
        let type: XCUIAccessibilityAuditType
        let reason: String
        /// The issue's `compactDescription` it must have, if any.
        var description: String? = nil
        /// The configuration's theme it applies in; `nil` for both.
        var appearance: Configuration.Appearance? = nil
        /// Whether the configuration's contrast must be increased, the `-hc` themes; `nil` for both.
        var increasedContrast: Bool? = nil
        /// The configuration's `-WestronDynamicType` size it applies at; `nil` at every size, the system's included.
        var dynamicType: String? = nil
        /// The element's accessibility value it must have, if any.
        var value: String? = nil
        /// Whether the element must be enabled, if that matters: `false` for a disabled control's.
        var enabled: Bool? = nil
        /// Text the issue's `detailedDescription` must contain, if any, such as the class of a system view.
        var detail: String? = nil
        /// Whether the element must reach below the top of the system keyboard, which must be up: an element the
        /// keyboard covers is measured on the keyboard's pixels.
        var underKeyboard = false
        /// The element's type it must have, if any.
        var elementType: XCUIElement.ElementType? = nil
        /// The widest the element's frame may be, if that matters: a control's cell, not a row with the same name.
        var maxWidth: CGFloat? = nil
        /// Whether a text of the page must reach under the iOS status bar's clock while the issue is reported: the
        /// clock's text is then drawn over the page's. The clock's own frame, not the whole bar, which some text of the
        /// page crosses on nearly every screenful after the first. Never on macOS, which has no status bar over the page.
        var textUnderClock = false
        /// Tells the issue by its element's label; `nil` when the audit names no element.
        let label: @Sendable (String?) -> Bool

        init(
            _ scope: Scope, type: XCUIAccessibilityAuditType, reason: String, description: String? = nil,
            appearance: Configuration.Appearance? = nil, increasedContrast: Bool? = nil, dynamicType: String? = nil,
            value: String? = nil, enabled: Bool? = nil,
            detail: String? = nil, underKeyboard: Bool = false, elementType: XCUIElement.ElementType? = nil,
            maxWidth: CGFloat? = nil, textUnderClock: Bool = false,
            label: @escaping @Sendable (String?) -> Bool
        ) {
            self.elementType = elementType
            self.maxWidth = maxWidth
            self.scope = scope
            self.type = type
            self.reason = reason
            self.description = description
            self.appearance = appearance
            self.increasedContrast = increasedContrast
            self.dynamicType = dynamicType
            self.value = value
            self.enabled = enabled
            self.detail = detail
            self.underKeyboard = underKeyboard
            self.textUnderClock = textUnderClock
            self.label = label
        }

        @MainActor
        func matches(_ issue: XCUIAccessibilityAuditIssue, entryID: String, configuration: Configuration) -> Bool {
            switch scope {
            case .entry(let id): guard id == entryID else { return false }
            case .section(let section): guard Catalog.entry(id: entryID)?.section == section else { return false }
            }
            guard issue.auditType == type else { return false }
            if let description, issue.compactDescription != description { return false }
            if let appearance, configuration.appearance != appearance { return false }
            if let increasedContrast, configuration.increasedContrast != increasedContrast { return false }
            if let dynamicType, configuration.dynamicType != dynamicType { return false }
            // A value as text: iOS gives a switch's as a string, macOS a checkbox's as a number.
            if let value, issue.element?.value.map({ "\($0)" }) != value { return false }
            if let enabled, issue.element?.isEnabled != enabled { return false }
            if let detail, !issue.detailedDescription.contains(detail) { return false }
            if let elementType, issue.element?.elementType != elementType { return false }
            if let maxWidth, (issue.element?.frame.width ?? .infinity) > maxWidth { return false }
            if underKeyboard {
                let keyboard = XCUIApplication().keyboards.firstMatch
                guard keyboard.exists, let frame = issue.element?.frame, !frame.isEmpty,
                    frame.maxY > keyboard.frame.minY
                else { return false }
            }
            if textUnderClock && !Self.pageTextUnderClock() { return false }
            return label(issue.element?.label)
        }

        /// Whether a static text of the catalog reaches under the iOS status bar's clock now: SpringBoard's text whose
        /// label is a time ("19:39") inside the status bar's frame. The status bar's element lists no children; the
        /// clock is found among SpringBoard's descendants (iOS 26.3: a static text 45.7 × 20.3 pt at 51.3, 22.3).
        /// `false` where no clock is found, and always on macOS. What it finds is printed, for the report.
        @MainActor
        static func pageTextUnderClock() -> Bool {
            #if os(iOS)
                let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
                let bar = springboard.statusBars.firstMatch
                guard bar.exists else { return false }
                let times = springboard.descendants(matching: .staticText).matching(
                    NSPredicate(format: "label MATCHES %@", "^[0-9]{1,2}:[0-9]{2}.*"))
                guard
                    let clock = times.allElementsBoundByIndex.map(\.frame).first(where: {
                        !$0.isEmpty && bar.frame.contains($0)
                    }),
                    let page = try? XCUIApplication().snapshot()
                else {
                    print("a11y: no clock found in the status bar")
                    return false
                }
                func under(_ element: XCUIElementSnapshot) -> XCUIElementSnapshot? {
                    if element.elementType == .staticText, !element.frame.isEmpty, element.frame.intersects(clock) {
                        return element
                    }
                    return element.children.lazy.compactMap(under).first
                }
                let text = under(page)
                print(
                    "a11y: the status bar's clock at \(clock): "
                        + (text.map { "under it, \"\($0.label)\" at \($0.frame)" } ?? "no text of the page under it"))
                return text != nil
            #else
                return false
            #endif
        }
    }

    static let suppressions: [Suppression] = {
        var suppressions = [
            // "Label not human-readable" on a token name (`space.100`, `text.on-accent`, `color.background.*`) on
            // a foundation page. The page shows the token by its name, and the label is the visible text, as it
            // must be for Voice Control; a spoken paraphrase would no longer match what is on screen. A component
            // entry gets no such pass.
            Suppression(
                .section(.foundations), type: .sufficientElementDescription, reason: "a token name shown as written",
                description: "Label not human-readable"
            ) {
                $0?.wholeMatch(of: #/[a-z][a-z0-9-]*(\.([a-z0-9-]+|\*))+/#) != nil
            },
            // "Contrast failed" on the layers of a shadow sample (`y 4 pt, blur 12 pt`): the sample casts its
            // shadow on its own caption, and that shadow is the token being shown. The caption's colors,
            // text.secondary on background.canvas, pass on their own (`tools/westron tokens contrast`).
            Suppression(.entry("shape"), type: .contrast, reason: "a shadow sample's caption under its own shadow") {
                $0?.wholeMatch(of: #/y [0-9.]+ pt, blur [0-9.]+ pt/#) != nil
            },
            // "Contrast nearly passed" on the dash that stands for no delay in the motion table, in the light
            // themes. It is text.primary on background.canvas, the pair with the most contrast westron has; the
            // audit measures the pixels of a glyph that is a single thin stroke.
            Suppression(
                .entry("motion"), type: .contrast, reason: "a dash, a single thin stroke",
                description: "Contrast nearly passed", appearance: .light
            ) { $0 == "–" },
            // Contrast on the disabled buttons of the disabled row, drawn whole at opacity.disabled on purpose: WCAG
            // exempts an inactive control from the contrast minimum (design-language chapter 08). The system
            // disables them (`.disabled(true)`), so only an element that is not enabled matches; the enabled row and
            // the fill samples are audited as usual.
            Suppression(.entry("controls"), type: .contrast, reason: "an inactive control", enabled: false) {
                ["Save", "Delete", "Cancel"].contains($0 ?? "")
            },
        ]
        // Contrast on the disabled Button samples of the state pages, drawn whole at opacity.disabled by the
        // contract: WCAG exempts an inactive control from the contrast minimum (design-language chapter 08). The
        // system disables them (`.disabled(true)`), so only an element that is not enabled matches; the other rows,
        // loading included, are audited as usual.
        suppressions += ["button-states", "button-states-destructive", "button-states-destructive-disabled"].map {
            entryID in
            Suppression(.entry(entryID), type: .contrast, reason: "an inactive control", enabled: false) {
                ["Save", "Delete"].contains($0 ?? "")
            }
        }
        suppressions += [
            // Contrast on the disabled floating samples with a label, drawn whole at opacity.disabled by the contract:
            // WCAG exempts an inactive control (design-language chapter 08). The audit reports a button's text, never
            // an icon-only button, so only the words match (ButtonFloatingID): "Edit", the disabled row on glass of
            // `button-floating-states`, and "Disabled", the disabled row before OS 26 of `button-floating-before-26`.
            Suppression(
                .entry("button-floating-states"), type: .contrast, reason: "an inactive control", enabled: false
            ) { $0 == "Edit" },
            Suppression(
                .entry("button-floating-before-26"), type: .contrast, reason: "an inactive control", enabled: false
            ) { $0 == "Disabled" },
        ]
        // Contrast on the enabled floating secondary "Edit" over the striped ground, on the system's glass, which
        // westron does not draw, and the underlay westron lays over it (decisions/0015). The contract holds what
        // pixels measured there, 4.5:1 and 7:1 in the high-contrast themes (the note of 2026-12-01): on the catalog's
        // screen 11.73 and 9.88:1 at size l on iOS 26.3, light and dark, 15.45 to 15.56 in light-hc and 14.82 to 14.89
        // in dark-hc, where the audit flags it; the audit reports no colors, so what it sampled on the glass cannot be
        // shown. Only "Edit" matches, the samples on glass over the stripes (ButtonFloatingID): at every size, in each
        // state and loading, on the three entries that hold them; the primaries, "New" and "Delete", and the samples
        // before OS 26 are still audited.
        suppressions += ["button-floating-sizes", "button-floating-states", "button-floating-before-26"].map {
            entryID in
            Suppression(
                .entry(entryID), type: .contrast, reason: "a label on glass, measured by pixels", enabled: true
            ) { $0 == "Edit" }
        }
        suppressions += [
            // Contrast on "Open", the floating secondary on glass over the band of the opposite tone. Until #185 it was
            // the contract's recorded limitation (decisions/0015, Q5): 3.78 to 3.82:1 in the dark theme on iOS 26.3,
            // and 1.55 to 1.60:1 on OS 27. Since the underlay over the glass (the owner's decision of 2026-12-01) the
            // contract holds 4.5:1 there (7:1 in the high-contrast themes), and pixels measured it on the catalog's
            // screen, sizes s, m and l: on iOS 26.3 13.15, 12.44 and 12.45:1 in light, 8.11 to 8.16 in dark, 14.73 to
            // 16.07 in dark-hc; on iOS 27.1 9.87 to 10.07 in light, 5.21 to 5.27 in dark (decisions/0015, the note of
            // 2026-12-01). Run without this suppression for #185, the audit still reported it: on iOS 26.3 once, at
            // size s, in the dark increased-contrast run, where the pixels read 14.73:1; on iOS 27.1 at every size in
            // the default, increased-contrast and dark runs. As for "Edit", the audit reports no colors, so what it
            // sampled cannot be shown. That evidence on iOS is by hand, measured once; the catalog's band is measured
            // on screen, not by a test. So it stays suppressed, only "Open" on this entry; the primaries and the
            // samples before OS 26 are still audited.
            Suppression(
                .entry("button-floating-sizes"), type: .contrast,
                reason: "a label on glass over content of the opposite tone, measured by pixels (decisions/0015, "
                    + "the note of 2026-12-01)",
                enabled: true
            ) { $0 == "Open" },
            // Contrast on the list rows under the floating buttons of "Over a pressable list": the buttons stand in
            // the rows' frames (size l, 50 pt, reaches into the rows above and below), and the audit samples their
            // glass with the row's title. The rows are ListRow's own, audited without anything over them in
            // list-row. Only those three titles match: the second list, under buttons that do not float, has titles of
            // its own (Inbox, Archive, Notes, Photos, Music), audited as usual.
            Suppression(
                .entry("button-floating"), type: .contrast, reason: "a row under floating buttons", enabled: true
            ) { ["Groceries", "Work", "Home"].contains($0 ?? "") },
            // "Contrast failed" on the row "Inbox" (`button.floating.at-rest.row.inbox`, a button 370 × 44 pt at
            // 16, 647.7 on the first screen) of the list under buttons that do not float (#152): the size s buttons
            // stand across the line between Inbox and Archive at the row's trailing end, and the row-wide frame holds
            // the filled secondary icon-only's background.muted. The row's words stand at its leading end, clear of
            // every button (screenshots in light and dark, iOS 26.3, 2026-11-30). Reported by testDefaultSettings,
            // testIncreasedContrast, testDarkAppearance and testDarkIncreasedContrast on iPhone 17, iOS 26.3,
            // 2026-11-30; with that button made a tertiary, which paints no fill, testDefaultSettings passed, so the
            // audit samples the fill, not the words. Archive, Notes, Photos, Music and the card raise nothing. Only an
            // enabled button labelled exactly "Inbox", only "Contrast failed".
            Suppression(
                .entry("button-floating"), type: .contrast,
                reason: "a row whose frame holds a filled button beside its words", description: "Contrast failed",
                enabled: true, elementType: .button
            ) { $0 == "Inbox" },
            // "Contrast failed" on the row "Inbox" beneath `menuOverRow` (`button.live.menu-over-row`, #313) on
            // `button-behavior`: a floating Liquid Glass size l icon-only Menu button overlays the row's trailing end
            // inside its row-wide button frame (370 × 44 pt at x 16, y 697 on iPhone 17), and the audit samples the
            // floating button's fill/glass beside the row's words at its leading end (same mechanism as
            // `button-floating` above). Reported in testDefaultSettings, testIncreasedContrast, testDarkAppearance and
            // testDarkIncreasedContrast; only an enabled button labelled exactly "Inbox", only "Contrast failed".
            Suppression(
                .entry("button-behavior"), type: .contrast,
                reason: "a row whose frame holds a floating Menu button beside its words (#313)",
                description: "Contrast failed", enabled: true, elementType: .button
            ) { $0 == "Inbox" },
            // Contrast on the disabled Checkbox sample, drawn whole at opacity.disabled by the contract: WCAG exempts
            // an inactive control (design-language chapter 08). Only an element that is not enabled matches.
            Suppression(.entry("checkbox"), type: .contrast, reason: "an inactive control", enabled: false) {
                ["disabled", "disabled, checked"].contains($0 ?? "")
            },
            // "Contrast nearly passed" on a checked check: the audit measures its disc against the canvas and holds
            // it to text's 4.5:1, while the disc is a graphic, held to the non-text 3:1 (4.5:1 in high contrast,
            // where the audit passes it) by the non-text declarations of color.background.accent and
            // color.category.<name>.control, which `tools/westron tokens contrast` checks in every theme (WCAG
            // 1.4.11; decisions/0012). Only an enabled check that is on, with one of the page's checked labels,
            // matches, and only "nearly passed", which is at least 3:1; the same text.primary labels are audited
            // unsuppressed on the page's unchecked rows.
            Suppression(
                .entry("checkbox"), type: .contrast, reason: "a checked disc, a non-text graphic at 3:1",
                description: "Contrast nearly passed", value: "1", enabled: true
            ) { label in
                [
                    "checked", "pressed, checked", "focus, checked", "Outline the sections", "blue", "sky", "teal",
                    "emerald", "green", "olive", "amber",
                    "orange", "red", "pink", "violet", "indigo",
                ].contains(label ?? "")
            },
            // Contrast on the disabled Chip samples, selectable and pressable, drawn whole at opacity.disabled by the
            // contract: WCAG exempts an inactive control (design-language chapter 08). The system disables them
            // (`.disabled(true)`), so only an element that is not enabled matches; the other states are audited as
            // usual.
            Suppression(.entry("chip"), type: .contrast, reason: "an inactive control", enabled: false) {
                ["disabled", "disabled, on"].contains($0 ?? "")
            },
            // The hit area of the two decorative Icons given `.accessibilityLabel(_:)`, "Sunny" and "Bright": a use the
            // contract turns down (a label goes in `label:`), drawn so that `IconAccessibilityTests` measures what it
            // gives, an element of type other of the glyph's size, 18 × 18 pt (iOS 26.3). Nothing presses it. Only
            // those two elements of type other match.
            Suppression(.entry("icon"), type: .hitRegion, reason: "a measured misuse", elementType: .other) {
                ["Sunny", "Bright"].contains($0 ?? "")
            },
            // Contrast on the disabled ListRow samples, drawn whole at opacity.disabled by the contract, their slots
            // with them: WCAG exempts an inactive control (design-language chapter 08). Only an element that is not
            // enabled matches: the row's button and the texts under it, its title and its count; the same words in the
            // other states are audited as usual.
            Suppression(.entry("list-row"), type: .contrast, reason: "an inactive row", enabled: false) {
                [
                    "pressable, disabled", "pressable, disabled, 12", "static, disabled", "static, disabled, 12",
                    "Archived", "12",
                ].contains($0 ?? "")
            },
            // "Contrast nearly passed" on the single thin trailing digit "7" (`48 "7" []`, 8.33 × 18.0 pt at
            // (313.67, 728.08) on screen 3 and (313.67, 200.42) on screen 4) of `ListRowCellColumn`'s "Errands" row
            // (`ListRowPages.swift:216`) in `testDefaultSettings` when launched directly with `WESTRON_ENTRY=list-row`
            // on iOS 27.2 (`xcode-27-arm64`, Xcode 27.2, CI run 49049431356 job 150874696637, #315). Its colors are
            // text.secondary on background.canvas, 5.27:1 in light standard contrast (`tools/westron tokens contrast`),
            // and every other trailing count on the page ("2", "3", "4", "5", "6", "9", "12") passes unsuppressed; as
            // with `motion`'s thin dash "–", XCTest's pixel contrast audit samples a glyph that is a single thin
            // stroke at a fractional subpixel vertical offset (not reported in Nightly's `WESTRON_ENTRY_SHARD=1/3`,
            // run 49002648662 job 150722814209, where navigating from the catalog root shifts y by 47.33 / 75.67 pt).
            // Only an enabled `staticText` labelled "7" with "Contrast nearly passed" in the light standard-contrast
            // theme matches.
            Suppression(
                .entry("list-row"), type: .contrast,
                reason: "a single thin digit 7 in text.secondary on canvas (5.27:1, iOS 27.2, #315)",
                description: "Contrast nearly passed", appearance: .light, increasedContrast: false, enabled: true,
                elementType: .staticText
            ) { $0 == "7" },
            // The pattern `choice-list-sheet` (spec/patterns/choice-list-sheet.md), its rows ListRow's:
            // - Contrast on the unavailable choice, "Core", drawn whole at opacity.disabled by ListRow's contract: WCAG
            //   exempts an inactive control (design-language chapter 08), as on `list-row`. Only an element that is not
            //   enabled matches.
            Suppression(.entry("choice-list-sheet"), type: .contrast, reason: "an inactive row", enabled: false) {
                $0 == "Core"
            },
            // - Contrast on the sections' labels, "WORK" and "PERSONAL", each a labelled Rule as a row's title. The
            //   row's words are one element whose frame is the words' column at the row's height, not the label's
            //   alone (ListRow's accessibility representation; WORK 338 × 44 pt on the iPhone 17, iOS 26.3,
            //   ChoiceListSheetTests), so the frame holds the Rule's line beside the label, hidden as it is (Rule's
            //   contract), and the audit measures that line: "Contrast failed"
            //   in the light and dark themes and "nearly passed" in both high-contrast ones, as border.default on
            //   background.canvas is 1.27 and 1.46:1, and 3.19 and 3.45:1 (`tools/westron tokens contrast --all`), a
            //   separator held to no text minimum. The label itself, text.secondary on the canvas, is 5.27:1 and more,
            //   and the same labelled Rule passes on `rule`, where its element's frame is the label's alone. Only a
            //   text with one of the two labels matches; the pattern's other words are audited as usual. Since the
            //   line is no element (#205), the hierarchy lists no text under WORK's button, and the audit reports the
            //   same finding on the button itself, in the light and dark themes at the default size and at
            //   accessibility5 (iOS 26.3, 2026-11-30): only the button named WORK matches that. The unnamed section that
            //   can be chosen, "UNTITLED" (#171), is the same labelled Rule in the same row, a button in every run, so
            //   only the button entry names it.
            Suppression(
                .entry("choice-list-sheet"), type: .contrast,
                reason: "a labelled Rule's line inside a row-wide frame", elementType: .staticText
            ) { ["WORK", "PERSONAL"].contains($0 ?? "") },
            Suppression(
                .entry("choice-list-sheet"), type: .contrast,
                reason: "a labelled Rule's line inside a row-wide frame", elementType: .button
            ) { ["WORK", "UNTITLED"].contains($0 ?? "") },
            // - "Contrast failed" at accessibility5 alone (`testAccessibilityDynamicType`) on the two rows whose tile
            //   has a light ground, "Top level" (the neutral tile, background.muted) and "Website" (amber's fill). The
            //   rows with a darker tile (blue, violet, teal, orange, green, pink), the same two rows at the default
            //   size and in the other themes are not reported (measured on iOS 26.3, 2026-11-25). The cause is
            //   inferred, not proven: the audit reports no colors, and it is taken to measure the tile's light ground
            //   on the canvas, since at that size the tile is a large part of the row's frame; IconTile's contract
            //   holds that ground to no contrast minimum, and the glyph carries the tile's meaning, text.secondary on
            //   background.muted 4.74:1 and amber's on-fill on its fill 9.48:1 and more. Only "Top level", enabled, in
            //   the light theme at accessibility5, matches the first suppression below; "Website" the second.
            // - The same rows' tiles at the default size since iOS 27.2 (#290). On the CI runner's iPhone 17, iOS 27.2
            //   (24B8117, Xcode 27.2), 2026-12-06, runs 47640283569 and 47661658755 (both attempts): "Contrast failed" on
            //   "Website" in testDefaultSettings and testIncreasedContrast, and "Contrast nearly passed" on "Project"
            //   (violet) and "Reading" (pink) in testDarkAppearance; nothing on these rows in testDarkIncreasedContrast.
            //   Not reported in run 47512708158's testIncreasedContrast (Xcode 27.1, the same image's iOS 27.0, 24A434
            //   by the run's testDefaultSettings result bundle) nor on this Mac's iOS 27.1 (24A94425, Xcode 27.2,
            //   2026-12-06, the default, increased-contrast and dark runs). What changed is the row's element: on
            //   iOS 27.0 and 27.1 its frame is the words' column alone ("Core" 290 pt wide from x 80, after its tile;
            //   "WORK" 338 pt from x 32); on iOS 27.2 it is the whole row, 362 pt from x 20, tile included, at every
            //   size. That change is established; why it brings these findings is not. The
            //   audit's own element screenshots (the result bundles' attachments) show the tile and the words, and
            //   their pixels are the tokens': the ground #FFFFFF in light and #000000 in dark (the system's, under the
            //   entry's NavigationStack), amber's fill #F3B01D, violet's #7F51C1, pink's #B54481, about 4.7% of the
            //   frame; the words 1.1%. The fill on the ground is 1.90:1 for amber in light, under 3:1, and 3.85 and
            //   4.11:1 for violet and pink in dark, between 3 and 4.5:1, which is what "failed" and "nearly passed"
            //   each say; the enabled rows' other colored tiles, not reported, are 4.5:1 and more on that ground
            //   (blue, violet, pink, orange and green in light; green, orange and amber in dark). That the audit
            //   measures the tile's fill as the row's foreground is a correlation, not a finding, and it has
            //   exceptions it does not explain: "Top level", the neutral tile, #22272D on #000000, 1.40:1, is not
            //   reported in dark, nor at the default size in light (#EBEEF4 on #FFFFFF, 1.16:1); "Inbox", blue,
            //   3.86:1 on #000000, is not reported in dark. "Core", teal, is no control case: the inactive row, drawn
            //   at opacity.disabled, its tile #003535 on #000000 (1.56:1) and #99CECE on #FFFFFF (1.74:1), reported
            //   "Contrast failed" in every theme and suppressed above as an inactive row. (Pixels read from the
            //   audit's full-screen screenshots in run 47661658755.) The audit reports no colors, and no probe with
            //   another tile was run, since iOS 27.2 is not on this Mac. What the row draws meets its minimum: the
            //   words, text.primary, 15.02:1 on #FFFFFF and 15.63:1 on #000000; the glyphs, on-fill on the fill,
            //   9.49:1 on amber, 5.46:1 on violet, 5.11:1 on pink; IconTile's contract holds the fill to no contrast
            //   minimum on the ground. Only the enabled button "Website" with "Contrast failed" in the light themes, at
            //   both sizes the audit runs, and the enabled buttons "Project" and "Reading" with "Contrast nearly
            //   passed" in the dark theme of standard contrast, match.
            Suppression(
                .entry("choice-list-sheet"), type: .contrast, reason: "a light tile's ground in the row's frame",
                appearance: .light, dynamicType: "accessibility5", enabled: true, elementType: .button
            ) { $0 == "Top level" },
            Suppression(
                .entry("choice-list-sheet"), type: .contrast, reason: "a light tile's ground in the row's frame",
                description: "Contrast failed", appearance: .light, enabled: true, elementType: .button
            ) { $0 == "Website" },
            Suppression(
                .entry("choice-list-sheet"), type: .contrast, reason: "a tile's fill in the row's frame (iOS 27.2)",
                description: "Contrast nearly passed", appearance: .dark, increasedContrast: false, enabled: true,
                elementType: .button
            ) { ["Project", "Reading"].contains($0 ?? "") },
            // The pattern `empty-state` (spec/patterns/empty-state.md), the system's ContentUnavailableView:
            // - "Contrast failed" on the titles of the two samples with the neutral tile: "No deployments yet" in the
            //   light, dark and both high-contrast themes at the default text size, not at the accessibility sizes;
            //   "No tasks tagged #home" in the same four themes and also at accessibility5 (iOS 26.3, 2026-11-26 and
            //   2026-11-27). The label's icon and title are one element, named by the title, whose frame holds the tile
            //   above it, and those samples' tile is the neutral one, background.muted on the canvas. The cause is
            //   inferred, not proven: the audit reports no colors. With a list color in the same tile (teal, a probe on
            //   each of the two samples, 2026-11-26 and 2026-11-27) the finding goes, and the first sample's teal tile
            //   is never reported, so the audit is taken to measure the neutral tile's ground, which IconTile's contract holds
            //   to no contrast minimum; the title itself is text.primary on the canvas, and the glyph text.secondary
            //   on background.muted, 4.74:1. Only those two title texts match.
            Suppression(
                .entry("empty-state"), type: .contrast, reason: "a neutral tile's ground in the label's frame",
                elementType: .staticText
            ) { ["No deployments yet", "No tasks tagged #home"].contains($0 ?? "") },
            // No suppression for the checks with no drawn label beside separate titles (the live row here, the rows
            // of `checkbox-in-list`): written with `Toggle(isOn:accessibilityLabel:)`, their label is an `EmptyView`
            // carrying the name, and the audit reports neither contrast nor clipped text on them (measured on
            // iOS 26.3, 2026-11-19, #86). Hidden with `.labelsHidden()` instead, the label was measured as if drawn in
            // the circle's square, and needed three suppressions here.
        ]
        #if os(macOS)
            // The pattern `choice-list-sheet` on macOS, a real sheet over the catalog's window (ChoiceListSheetPage):
            // - "Contrast failed" on the sheet's title, "Move “Core” to…", in the light themes: the system draws it in
            //   the sheet's bar, and its pixels in the catalog's screenshot are #464646 on white, 9.44:1 (macOS 26.7,
            //   2026-11-25). The audit names no element by label; only that title, by the audit's detail, matches.
            // - "Contrast failed" on the hint in the dark themes: its pixels are #8F969F on the sheet's #20212D, 5.34:1;
            //   the hint is the scroll view's first line, right under the bar's divider, which its frame reaches.
            // The macOS audit's other findings on this entry are not suppressed. Most come on `list-row` on the same Mac
            // too: the catalog window's own title behind the sheet, the window's group and the menu bar with no
            // description, the zoom button's parent, a disabled ListRow's missing action. Two are this entry's own:
            // "Element has no description" on the sheet's group (549 × 465 pt) and on an element of type `other`
            // inside the sheet (461 × 305 pt). Like the rest of the macOS audit, none is triaged yet, and CI runs the
            // audit on iOS alone (platforms/apple/README.md, "Accessibility audit").
            suppressions += [
                Suppression(
                    .entry("choice-list-sheet"), type: .contrast, reason: "the sheet's title, the system's, 9.44:1",
                    appearance: .light, detail: "Contrast failed for Move “Core” to…"
                ) { $0 == "" },
                Suppression(
                    .entry("choice-list-sheet"), type: .contrast,
                    reason: "the hint under the sheet's bar, 5.34:1 by pixels", appearance: .dark,
                    detail: "Contrast failed for Choose where the list goes."
                ) { $0 == "" },
            ]
        #endif
        #if os(iOS)
            // "Text clipped", an audit of iOS alone, on the labelled rule whose name is longer than the column: the
            // Rule contract draws a label on one line and truncates it at its end, and design-language/03 allows that
            // when the whole text is still read, which it is: the element's label is the whole name
            // (spec/components/rule, decisions/0002). Only this one label matches; it is `RuleLabelled.longName` in
            // capitals, which this target cannot import.
            suppressions += [
                // "Text clipped" on the field "Repository" of the pattern `form` (spec/patterns/form.md), "Text of this
                // UITextField may be clipped at larger Dynamic Type sizes", at the default settings and at the
                // accessibility sizes (iOS 26.3, 2026-11-27). The message is a forecast: at the default size the
                // sample's address, "http://git.example.com/billing", takes about 60% of the field's width and shows
                // whole; at accessibility3 it is cut short, "http://git.exam…". The field is of one line, whose text
                // scrolls sideways when it is longer than the field, by TextField's contract (option lines, single).
                // The other fields of the page, with short words, are not reported. Only a text field with that label
                // matches; the error under it is audited as usual.
                Suppression(
                    .entry("form"), type: .textClipped, reason: "a one-line field's text scrolls sideways",
                    elementType: .textField
                ) { $0 == "Repository" },
                Suppression(.entry("rule"), type: .textClipped, reason: "a rule's label truncated by its contract") {
                    $0 == "HOUSEHOLD ERRANDS, REPAIRS AND EVERYTHING FOR THE GARDEN"
                },
                // "Text clipped" on the chips with a long label in a narrow place, with an icon or text only, in
                // every form: the Chip contract draws its label
                // on one line and truncates it at its end (spec/components/chip, decisions/0001), and the element's
                // label is the whole name. Only this one label matches; it is `ChipSample.long`, which this target
                // cannot import.
                Suppression(.entry("chip"), type: .textClipped, reason: "a chip's label truncated by its contract") {
                    $0 == "A tag whose name runs much longer than its chip"
                },
                // No suppression for the selected ListRow samples: with the accessibility representation's title laid
                // out in the drawn font, body.strong while selected (decisions/0001, D4), the text clipped audit
                // reports neither the pressable nor the static selected sample, at the default settings or at
                // accessibility5 (measured on iOS 26, 2026-11-22). Before, the representation's regular title was
                // reported on the pressable one.
                // "Text clipped" on the long title of the sample at level 4, which the page sets on one line: the
                // ListRow contract truncates a title the product sets on one line at its end and keeps the whole
                // title as the row's name (spec/components/list-row, decisions/0001, Q3), which it is. Only this one
                // label matches; it is `ListRowSample.long`, which this target cannot import.
                Suppression(
                    .entry("list-row"), type: .textClipped,
                    reason: "a row's title on one line, truncated by its contract"
                ) {
                    $0 == "A list whose name runs much longer than the room its row leaves"
                },
                // "Text clipped" on the pressable chip the catalog holds pressed, in every configuration that runs the
                // text clipped audit (the default settings and accessibility5): the contract draws a pressed chip at
                // 0.98 of its size (`ChipTokens.pressScale`, design-language/05), and the audit reports the scaled
                // text as clipped. Measured on iOS 26.3, 2026-11-22: with the scale set to 1 the finding is gone, and
                // the text is whole in the page's screenshots at the default size and at accessibility5. A real press
                // draws the same scale, only while it lasts, when no audit runs. Two samples on the page carry the
                // label "pressed", both enabled: the pressable chip held pressed, which is reported, and the unlit
                // selectable chip held pressed, which is not, since its text is behind its accessibility
                // representation, the system toggle; the suppression matches both. The lit selectable sample is
                // "pressed, on", and every other chip is audited as usual.
                Suppression(
                    .entry("chip"), type: .textClipped, reason: "a pressed chip drawn at 0.98 of its size",
                    enabled: true
                ) { $0 == "pressed" },
                // "Text clipped" on the floating secondary before OS 26 that the catalog holds pressed, at the default
                // settings and at accessibility5: the contract draws a pressed Button at 0.98 of its size
                // (ButtonTokens.pressScale), and the audit measures the scaled text against its unscaled line; its
                // frame is 0.98 of the unpressed sample's (112.4 of 114.7 points). On glass the press is the glass's
                // own, not drawn scaled. Only that sample says "Pressed" (ButtonFloatingID), as Chip's says "pressed".
                Suppression(
                    .entry("button-floating-before-26"), type: .textClipped,
                    reason: "a pressed button drawn at 0.98 of its size", enabled: true
                ) { $0 == "Pressed" },
                // "Potentially inaccessible text" with no element on `button-floating-before-26` at the default
                // settings, on its second and last screenful, where the page's title and summary lie under the status
                // bar and its clock is drawn over them (the audit's own screenshot of the issue shows it). Measured on
                // iOS 26.3, 2026-11-23: it came in every run of the page (six); with the page's status bar hidden, in
                // neither of two; with only the page's loading section, or only its states, the page ends elsewhere
                // and it came in none of two runs each. It is the status bar's text over the page's, not a sample's:
                // the floating entries with glass did not report it in three runs (decisions/0015, "The catalog page,
                // split in four"). Only an issue with no element, in the light appearance, while a text of the page
                // reaches under the status bar's clock, matches. The clock's own frame, not the whole bar, since
                // 2026-11-27 (#176): the page's title crosses it there, measured in both of two runs of the audit of
                // this entry with `list-row` and `choice-list-sheet` (iOS 26.3), each reporting the issue once and
                // the suppression matching it.
                Suppression(
                    .entry("button-floating-before-26"), type: .elementDetection,
                    reason: "the status bar's clock over the page's text", description: "Potentially inaccessible text",
                    appearance: .light, textUnderClock: true
                ) { $0 == nil },
                // The same on `list-row`, on its second screenful, where the row "pressable, disabled" lies under the
                // status bar and its clock is drawn over the row's words (the audit's own screenshot of the issue shows
                // it). Measured on iOS 26.3, 2026-11-27: it came when the state `chosen` added a row to each form's
                // states (#176), which moved the page's rows under the bar; the page did not report it before. It is
                // the status bar's text over the page's, not a row's: only an issue with no element, in the light
                // appearance, while a text of the page reaches under the clock's own frame, matches, so that the same
                // finding elsewhere on the page, which a fault in the row's accessibility representation would give,
                // still fails. The evidence is three runs (iOS 26.3, 2026-11-27), the audit's default settings alone
                // once and all five of its tests twice: in each the issue came at the default settings on the second
                // screenful, the clock at (51.3, 22.3, 45.7 × 20.3) and the words "pressable, disabled" at
                // (87.7, 39.1, 147.3 × 20.3) under it, and the suppression matched.
                Suppression(
                    .entry("list-row"), type: .elementDetection,
                    reason: "the status bar's clock over the page's text", description: "Potentially inaccessible text",
                    appearance: .light, textUnderClock: true
                ) { $0 == nil },
                // The same on `icon`, on its second screenful, where the line `Icon(.sun, label: "Today"): an image,
                // Today` lies under the status bar and its clock is drawn over its words (the audit's own screenshot of
                // the issue shows it). Measured on iOS 26.3, 2026-11-30: it came when #183's samples of the selected
                // trait lengthened the page, which moved that line under the bar; the page did not report it before.
                // It came in five of seven runs of the audit's default settings on this entry, always on the second
                // screenful (two of the five with one sample taken off the page), and in the one run that printed the
                // match the clock stood at (51.3, 22.3, 45.7 × 20.3) and that line at (48.7, 24.0, 249.0 × 14.3)
                // under it. Only an issue with no element, in the light appearance, while a text of the page reaches
                // under the clock's own frame, matches.
                Suppression(
                    .entry("icon"), type: .elementDetection,
                    reason: "the status bar's clock over the page's text", description: "Potentially inaccessible text",
                    appearance: .light, textUnderClock: true
                ) { $0 == nil },
            ]
            // The TextField focus pages focus a field for real, so the system keyboard is up while they are audited
            // (spec/components/text-field). The keyboard's own prediction cells, empty or carrying a suggestion
            // (`“groceries”`, typographic quotes included, on the CI runner, #96), have no description, and at the
            // accessibility text sizes the keyboard covers the page's last line, its "Focused: …" text and its
            // "Clear focus" button, so the audit measures them on the keyboard's pixels. Neither is the entry's: the
            // fields are audited above the keyboard, and the same lines with no keyboard on `text-field-behavior`.
            // A prediction cell is told by its class, which the audit names in its detailed description, not by its
            // label, which is whatever the keyboard suggests; no westron view is a `TUIPredictionViewCell`.
            // The contrast suppression holds only while the keyboard is up and the line reaches below its top; the
            // same line above the keyboard, in any theme or text size, is audited as usual.
            for entryID in ["text-field-focus-framed", "text-field-focus-inline"] {
                suppressions += [
                    Suppression(
                        .entry(entryID), type: .sufficientElementDescription,
                        reason: "the system keyboard's prediction cell", detail: "TUIPredictionViewCell"
                    ) { _ in true },
                    Suppression(
                        .entry(entryID), type: .contrast, reason: "a line under the system keyboard",
                        underKeyboard: true
                    ) {
                        ($0?.hasPrefix("Focused: ") ?? false) || $0 == "Clear focus"
                    },
                ]
            }
            suppressions += [
                // "Text clipped" with no element on the background colors. It appeared when the page got its
                // layout for accessibility sizes, which puts a name on a line above its cells. The audit names no
                // element, so there is nothing to fix by; the same page at accessibility5 passes the text clipped
                // audit with an element for each text (testAccessibilityDynamicType), and its screenshot at
                // accessibility3 shows every label whole.
                Suppression(.entry("color-backgrounds"), type: .textClipped, reason: "an issue with no element") {
                    $0 == nil
                },
                // "Text clipped" with no element on `list-row-pinned` in `testDefaultSettings` (screens 1 and 2,
                // iPhone 17, 2026-12-13): `deepLeafRow` places a wide single-line title inside a horizontal
                // `ScrollView` so it scrolls sideways under `.listRowPinsTrailing()` (#313), and the forecast
                // "Text of this SwiftUI.AccessibilityNode may be clipped at larger Dynamic Type sizes." names no
                // element. At `accessibility5` (`testAccessibilityDynamicType`), where `.lineLimit(nil)` lets titles
                // wrap per ListRow's contract, the page passes with 0 findings. Only an issue with no element on this
                // entry matches; any element-scoped clipping finding still fails.
                Suppression(
                    .entry("list-row-pinned"), type: .textClipped,
                    reason: "a sideways-scrolling row inside ScrollView(.horizontal), with no element (#313)",
                    description: "Text clipped"
                ) { $0 == nil },
            ]
            // The Disclosure chevron's cell (#120) on iOS: its accessibility representation is the system's Button on
            // the group's label, named by the label's words or a ListRow's title, laid out in the cell's frame, which
            // is what the system's own disclosure group is on iOS (spec/components/disclosure, decisions/0001,
            // "Measured"). Those words are drawn beside the cell, in the label; in the cell's frame only the chevron
            // is drawn. So the audit reports the button's text as clipped, and measures the chevron, a non-text glyph
            // held to 3:1 by color.icon.tertiary's declared pairs on the canvas and the hover and pressed tints
            // (`tools/westron tokens contrast`), as text held to 4.5:1. Only a button no wider than the cell (44 pt,
            // 44.3 at accessibility5) with one of the pages' cell names matches: the rows and labels with the same
            // words are a StaticText, or a Button as wide as the row, and are audited as usual.
            for (entryID, names) in [
                ("disclosure", ["rest", "hover", "focus", "pressed", "disabled", "Work", "Projects", "Archive"]),
                ("list-row", ["Work", "Projects"]),
                ("list-row-pinned", ["Pinned root"]),
            ] {
                suppressions += [
                    Suppression(
                        .entry(entryID), type: .contrast, reason: "the chevron's cell, a glyph named by its label",
                        elementType: .button, maxWidth: 48
                    ) { names.contains($0 ?? "") },
                    Suppression(
                        .entry(entryID), type: .textClipped,
                        reason: "the chevron's cell, named by words drawn beside it",
                        elementType: .button, maxWidth: 48
                    ) { names.contains($0 ?? "") },
                ]
            }
            // "Dynamic Type font sizes are partially unsupported" on a leaf's title, "Someday", in the tree that the
            // disclosure page puts in a system List: the Disclosure contract promises nothing inside a List
            // (decisions/0001, Q5), and the same row outside the List, "Home" on the same page, passes. The List's
            // tree names that leaf apart (`DisclosureNode.listTree`), so that nothing outside the List is suppressed.
            suppressions += [
                Suppression(
                    .entry("disclosure"), type: .dynamicType, reason: "a row in a system List, which Q5 leaves out"
                ) { $0 == "Someday" },
                // "Dynamic Type font sizes are partially unsupported" on the sheet's Cancel in `choice-list-sheet`: a
                // system Button at `.cancellationAction` in the navigation bar, which iOS draws at a size of its own
                // and does not grow with the text size (the pattern's screenshot at accessibility3 shows it as at
                // large); the pattern keeps the bar the system's (decisions/0014, 0015). Only that button matches.
                Suppression(
                    .entry("choice-list-sheet"), type: .dynamicType, reason: "the system's bar button",
                    elementType: .button
                ) { $0 == "Cancel" },
                // "Contrast failed" on the same Cancel, on the first screenful, in all five tests: the CI runner's
                // iPhone 17 simulator with iOS 27.0 (24A434), Xcode 27.1 (27A9275) on macOS 27.0.1 (run 45694052023,
                // PR #175). On this Mac's iPhone 17 with iOS 26.3.1 (23D8133) and the same Xcode it is not reported
                // in any of them, at the same frame, (20, 66, 76.7, 36); the darkest and lightest pixels in that frame
                // are #000000 and #FFFFFF in the light theme (2026-11-26). The button, its glass and the bar are the
                // system's, and westron draws nothing there: the pattern sets no style, tint, color or surface on the
                // bar (decisions/0014, 0015), and the catalog's root sets none either. Not known: why the runner's
                // audit fails it, since the audit reports no colors and iOS 27 is the runner's only, so no pixel
                // measurement here confirms or refutes it. Only that button, by type and label, matches; the title
                // and the page's words are audited as usual.
                Suppression(
                    .entry("choice-list-sheet"), type: .contrast, reason: "the system's bar button on iOS 27",
                    elementType: .button
                ) { $0 == "Cancel" },
            ]
        #endif
        return suppressions
    }()
}
