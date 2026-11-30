import XCTest

#if os(iOS)
    import UIKit
#else
    import AppKit
#endif

/// The pattern `spec/patterns/loading.md` on the catalog's `loading` entry (decisions/0018, stage 2): what assistive
/// technology meets while a screen waits and after, measured, and what the pattern promises: a first read shows nothing
/// for its first second, then the system's indicator in the content's place, and comes to the content, an empty state
/// or a failure's line; the button that started work loads from the press, stays enabled, takes no second press and
/// leaves the rest of the screen usable; a refresh keeps what is shown where it stands. A test that reads a work while it
/// runs launches the page with `-WestronLoadingWorkEndsOnRequest`: each work lasts until the test presses its end button,
/// rather than its seconds, so every look reads a state that stays until the test moves on, on a machine of any speed.
final class LoadingTests: XCTestCase {
    private var app: XCUIApplication!

    /// The samples' words, `LoadingSample` in WestronCatalog.
    private enum Sample {
        static let deploy = "Deploy"
        static let refresh = "Refresh"
        static let reopen = "Reopen Deployments"
        static let running = "Running 4f2c1e"
        static let deployed = "Running 9b3d07"
        static let deployedTwice = "Running c5a913"
        static let deployments = ["4f2c1e · Deployed today", "a81c55 · Deployed yesterday", "77e0b2 · Deployed Mon"]
        static let builds = ["#41 · main", "#40 · main"]
        static let newBuild = "#42 · main"
        static let emptyTitle = "No deployments yet"
        static let notLoaded = "The deployments could not be loaded."
        static let retry = "Try again"
        /// The pattern's delay before the indicator shows (`ReadingIndicator.delay`).
        static let delay: TimeInterval = 1
        /// The flag that holds each work until its end button is pressed, and those buttons' words, `LoadingWork`.
        static let endsOnRequest = "-WestronLoadingWorkEndsOnRequest"
        static let endDeploy = "End the deploy"
        static let endRefresh = "End the refresh"
        static let endRead = "End the read"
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
    private func launch(_ arguments: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-WestronEntry", "loading"] + arguments
        app.launch()
        XCTAssertTrue(app.buttons[Sample.deploy].waitForExistence(timeout: 30), "the entry did not render")
    }

    /// The static texts that read `words`, as their label (iOS) or their value (macOS).
    @MainActor
    private func texts(_ words: String) -> XCUIElementQuery {
        app.staticTexts.matching(NSPredicate(format: "label == %@ OR value == %@", words, words))
    }

    /// The elements labelled `label`, of any type; on macOS a text's words are its value.
    @MainActor
    private func named(_ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR value == %@", label, label))
            .firstMatch
    }

    /// Every progress indicator in the window: on iOS an activity indicator, on macOS a progress indicator.
    @MainActor
    private var indicators: XCUIElementQuery {
        app.descendants(matching: .any).matching(
            NSPredicate(
                format: "elementType == %d OR elementType == %d",
                XCUIElement.ElementType.activityIndicator.rawValue,
                XCUIElement.ElementType.progressIndicator.rawValue))
    }

    /// The accessibility traits of the element, as the hierarchy's snapshot holds them (iOS); nil where it holds none.
    @MainActor
    private func traits(_ element: XCUIElement) -> UInt64? {
        guard let snapshot = (try? element.snapshot()) as? NSObject,
            snapshot.responds(to: NSSelectorFromString("traits"))
        else { return nil }
        return (snapshot.value(forKey: "traits") as? NSNumber)?.uint64Value
    }

    /// One line of what the hierarchy holds for an element, printed for the report.
    @MainActor
    private func line(_ name: String, _ element: XCUIElement) -> String {
        var text =
            "loading: \(name): type \(element.elementType.rawValue), label \"\(element.label)\", "
            + "value \(String(describing: element.value)), enabled \(element.isEnabled), frame \(element.frame)"
        #if os(iOS)
            if let traits = traits(element) {
                let names: [(UIAccessibilityTraits, String)] = [
                    (.button, "button"), (.header, "header"), (.staticText, "staticText"), (.image, "image"),
                    (.notEnabled, "notEnabled"), (.updatesFrequently, "updatesFrequently"),
                ]
                text += ", traits \(names.filter { traits & $0.0.rawValue != 0 }.map(\.1).joined(separator: " "))"
            }
        #endif
        return text
    }

    /// Prints and attaches the hierarchy of the app's windows and a screenshot, under `name`.
    @MainActor
    private func record(_ name: String) {
        let windows = app.debugDescription
        let hierarchy = XCTAttachment(string: windows)
        hierarchy.name = "loading-\(name)"
        hierarchy.lifetime = .keepAlways
        add(hierarchy)
        for text in windows.split(separator: "\n") {
            print("loading: \(name): \(text)")
        }
        #if os(macOS)
            // The catalog's window alone: the Mac's screen holds other windows too.
            let screenshot = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        #else
            let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        #endif
        screenshot.name = "loading-\(name)"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    private func press(_ element: XCUIElement) {
        #if os(macOS)
            element.click()
        #else
            element.tap()
        #endif
    }

    /// Whether `condition` holds within the timeout, looked at every tenth of a second.
    @MainActor
    private func becomes(_ timeout: TimeInterval, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        } while Date() < deadline
        return condition()
    }

    @MainActor
    private func isLoading(_ button: XCUIElement) -> Bool {
        (button.value as? String) == "Loading"
    }

    /// The window's texts and indicators in the hierarchy's own order, depth first, the order in which the
    /// accessibility containers hold them; an indicator is "<indicator>". `app.staticTexts` lists by depth instead.
    @MainActor
    private func inOrder() -> [String] { layout().map(\.words) }

    /// The same, each with its frame, from one snapshot of the window: one look at one moment.
    @MainActor
    private func layout() -> [(words: String, frame: CGRect)] {
        guard let root = try? app.windows.firstMatch.snapshot() else {
            XCTFail("the window has no snapshot")
            return []
        }
        var found: [(words: String, frame: CGRect)] = []
        func walk(_ node: XCUIElementSnapshot) {
            switch node.elementType {
            case .staticText:
                found.append((node.label.isEmpty ? (node.value as? String ?? "") : node.label, node.frame))
            case .activityIndicator, .progressIndicator:
                // One indicator, though the system's may hold another of the same frame (iOS 26.3).
                found.append(("<indicator>", node.frame))
                return
            default: break
            }
            node.children.forEach(walk)
        }
        walk(root)
        return found
    }

    /// Every wait of the page at once, launched to have none end: the first read's indicator, Deploy and Refresh
    /// loading. The hierarchy and a screenshot are attached.
    @MainActor
    private func waitForEverything(_ arguments: [String] = []) {
        launch(["-WestronLoadingEnds", "never"] + arguments)
        press(app.buttons[Sample.reopen])
        press(app.buttons[Sample.deploy])
        press(app.buttons[Sample.refresh])
        XCTAssertTrue(becomes(4) { indicators.count > 0 }, "the first read's indicator did not show")
    }

    /// At rest, and while every wait runs: the parts as assistive technology meets them.
    @MainActor
    func testWhatAssistiveTechnologyMeets() {
        launch()
        record("rest")
        let rest = (deploy: app.buttons[Sample.deploy].frame, refresh: app.buttons[Sample.refresh].frame)
        print(line("Deploy at rest", app.buttons[Sample.deploy]))
        print(line("Refresh at rest", app.buttons[Sample.refresh]))
        XCTAssertEqual(indicators.count, 0, "an indicator at rest")
        XCTAssertFalse(isLoading(app.buttons[Sample.deploy]), "Deploy loads at rest")
        for words in Sample.deployments + Sample.builds + [Sample.running] {
            XCTAssertTrue(texts(words).firstMatch.exists, "no text \"\(words)\" at rest")
        }
        app.terminate()

        // In the light theme, for the picture of every wait at once; the audit's test keeps the system's.
        waitForEverything(["-WestronAppearance", "light"])
        record("waiting")
        let deploy = app.buttons[Sample.deploy]
        let refresh = app.buttons[Sample.refresh]
        for (index, indicator) in indicators.allElementsBoundByIndex.enumerated() {
            print(line("indicator #\(index)", indicator))
        }
        print(line("Deploy loading", deploy))
        print(line("Refresh loading", refresh))
        // One indicator, the first read's: the buttons' own are decorative, and say "Loading" as their value. On iOS
        // the system's indicator is an unnamed activity indicator holding another of the same frame (iOS 26.3).
        let frames = Set(indicators.allElementsBoundByIndex.map { "\($0.frame)" })
        XCTAssertEqual(frames.count, 1, "not one indicator while every wait runs")
        // A button with only words widens by its indicator and the gap, and stands at the end of its line (G4).
        print(
            "loading: Deploy at rest \(rest.deploy), loading \(deploy.frame); Refresh at rest \(rest.refresh), loading \(refresh.frame)"
        )
        XCTAssertGreaterThan(deploy.frame.width, rest.deploy.width, "Deploy, words only, kept its width while loading")
        XCTAssertEqual(deploy.frame.maxX, rest.deploy.maxX, accuracy: 0.5, "Deploy's end moved while it loads")
        for (button, title) in [(deploy, Sample.deploy), (refresh, Sample.refresh)] {
            XCTAssertTrue(isLoading(button), "\(title) does not say Loading")
            XCTAssertTrue(button.isEnabled, "\(title) is announced as unavailable while it loads")
            XCTAssertEqual(button.label, title, "\(title) lost its label while it loads")
        }
        // The indicator stands in the content's place: after the section's heading and before the next section.
        let order = inOrder()
        print("loading: in the hierarchy's order: \(order)")
        if let heading = order.firstIndex(of: "Deployments") {
            XCTAssertEqual(
                order.dropFirst(heading + 1).first, "<indicator>", "the indicator is not read after its heading")
        } else {
            XCTFail("no heading \"Deployments\"")
        }
        XCTAssertFalse(order.contains(Sample.deployments[0]), "the content stands beside its indicator")
        // What was shown stays while it is refreshed.
        for words in Sample.builds {
            XCTAssertTrue(texts(words).firstMatch.exists, "the refresh took \"\(words)\" away")
        }
    }

    /// The accessibility audit while every wait runs, which the catalog's audit, of the page as it appears, never sees.
    /// On macOS the audit reports on the catalog's window and its menu bar for every entry (the pattern `form`,
    /// "Accessibility"): those findings are printed and left out; any other fails, but for one text of the page that
    /// the audit misreads on the CI runner, measured by its pixels instead (`isMisreadText(_:)`).
    @MainActor
    func testTheWaitPassesTheAudit() throws {
        waitForEverything()
        record("audit")
        // The entry's own elements stand inside its scroll view; the window's group, its title and the menu bar do not.
        let entry = app.descendants(matching: .any)["westron.catalog.entry"].frame
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            print(
                "loading: audit: \(issue.auditType) \"\(issue.compactDescription)\" on "
                    + "\(element.map { self.line("element", $0) } ?? "no element")")
            #if os(macOS)
                if let element, !entry.contains(element.frame) { return true }
                if issue.auditType == .contrast, let element, self.isMisreadText(element) { return true }
            #endif
            return false
        }
    }

    #if os(macOS)
        /// "Contrast failed" on the action sample's "Running 4f2c1e", which the audit reports on the CI runner's
        /// macOS 27.0.1, a virtual machine at one pixel per point (run 46211013754), and not on macOS 27.2.1 at two.
        /// The text is text.primary on background.canvas, 14.35:1 by the tokens (`tools/westron tokens contrast`), and
        /// 14.36:1 by the pixels of the element's own screenshot from that run: darkest (35, 39, 44), lightest
        /// (247, 250, 255). The same role and colors pass the same audit on "#41 · main" and "#40 · main" a few lines
        /// below; "Running 4f2c1e" is the page's one body text at a half-point frame (y 122.5), set on the baseline
        /// of the Deploy button beside it. Why the audit fails it is not known. So only that text, and only a contrast
        /// finding, is measured again here by its pixels on every run, and is left out only while they give at least
        /// WCAG's 4.5:1 for text; the measure is printed either way.
        @MainActor
        private func isMisreadText(_ element: XCUIElement) -> Bool {
            guard element.elementType == .staticText, element.value as? String == Sample.running else { return false }
            guard let ratio = pixelContrast(element) else {
                print("loading: audit: \"\(Sample.running)\" not measured: its screenshot gave no pixels")
                return false
            }
            print(
                "loading: audit: \"\(Sample.running)\" by its pixels \(String(format: "%.2f", ratio)):1, "
                    + (ratio >= 4.5 ? "left out (the audit misreads it)" : "under 4.5:1, counted"))
            return ratio >= 4.5
        }

        /// The WCAG contrast ratio of the darkest and the lightest pixel of an element's screenshot, in sRGB: for a
        /// text in one color on a flat ground, its color against the ground's.
        @MainActor
        private func pixelContrast(_ element: XCUIElement) -> Double? {
            guard let image = element.screenshot().image.cgImage(forProposedRect: nil, context: nil, hints: nil),
                let space = CGColorSpace(name: CGColorSpace.sRGB)
            else { return nil }
            let width = image.width
            let height = image.height
            var pixels = [UInt8](repeating: 0, count: width * height * 4)
            let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
                guard
                    let context = CGContext(
                        data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                        bytesPerRow: width * 4, space: space,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                else { return false }
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
                return true
            }
            guard drawn, width > 0, height > 0 else { return nil }
            func linear(_ channel: UInt8) -> Double {
                let value = Double(channel) / 255
                return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            var darkest = 1.0
            var lightest = 0.0
            for pixel in stride(from: 0, to: pixels.count, by: 4) {
                let luminance =
                    0.2126 * linear(pixels[pixel]) + 0.7152 * linear(pixels[pixel + 1]) + 0.0722
                    * linear(pixels[pixel + 2])
                darkest = min(darkest, luminance)
                lightest = max(lightest, luminance)
            }
            return (lightest + 0.05) / (darkest + 0.05)
        }
    #endif

    /// A first read shows nothing for its first second: the content's place is empty, no indicator, no element; then
    /// the indicator shows, nothing else on the screen moving, and the content takes its place at the read's end.
    ///
    /// The clock starts before the press, so a look it times within the delay was certainly taken before the delay
    /// ended in the app. Almost all of the first look's time is the synthesized press (0.3–0.6 s locally, and the CI
    /// runner is 2.4–3 times slower): a look that comes too late says nothing of the delay, so it is reported as not
    /// measured, and not asserted on. The read lasts until the test ends it (`-WestronLoadingWorkEndsOnRequest`), so the
    /// indicator, once it shows, stays for the looks that follow.
    @MainActor
    func testNothingShowsBeforeTheDelay() {
        launch([Sample.endsOnRequest])
        let endRead = app.buttons[Sample.endRead]
        let start = Date()
        press(app.buttons[Sample.reopen])
        // One snapshot of the window: the indicator, the content and the order, at one moment.
        let early = layout()
        let earlyAt = Date().timeIntervalSince(start)
        let order = early.map(\.words)
        let next = early.first { $0.words == "Builds" }?.frame
        print(
            "loading: the first look \(String(format: "%.2f", earlyAt)) s after the press: "
                + "\(order.filter { $0 == "<indicator>" }.count) indicators, "
                + "content gone \(!order.contains(Sample.deployments[0])), Builds at \(String(describing: next))")
        let measured = earlyAt < Sample.delay
        if measured {
            XCTAssertFalse(order.contains("<indicator>"), "an indicator before the delay")
            XCTAssertFalse(order.contains(Sample.deployments[0]), "the old content stayed while the screen read anew")
            // The place holds no element before the delay: the heading is followed by the next section.
            if let heading = order.firstIndex(of: "Deployments") {
                XCTAssertEqual(
                    order.dropFirst(heading + 1).first, "Builds", "something stands in the place before the delay")
            } else {
                XCTFail("no heading \"Deployments\"")
            }
        } else {
            print(
                "loading: NOT MEASURED: the first look came \(String(format: "%.2f", earlyAt)) s after the press, "
                    + "past the delay of \(Sample.delay) s, so what stands before the delay was not seen on this run")
        }
        XCTAssertTrue(becomes(4) { indicators.count > 0 }, "the indicator did not show")
        let shownAt = Date().timeIntervalSince(start)
        print("loading: the indicator seen \(String(format: "%.2f", shownAt)) s after the press")
        XCTAssertGreaterThanOrEqual(shownAt, Sample.delay * 0.9, "the indicator showed before the delay")
        print(line("the indicator", indicators.firstMatch))
        // Nothing moves when it shows: its room was taken from the start (`.opacity`, `.accessibilityHidden`).
        let shown = layout().first { $0.words == "Builds" }?.frame
        print(
            "loading: Builds before the delay \(String(describing: next)), with the indicator \(String(describing: shown))"
        )
        if measured {
            XCTAssertNotNil(next, "no heading \"Builds\" before the delay")
            XCTAssertEqual(shown, next, "the next section moved when the indicator showed")
        }
        XCTAssertTrue(indicators.count > 0, "the read ended before its end was asked")
        XCTAssertFalse(texts(Sample.deployments[0]).firstMatch.exists, "the content came before the read ended")
        XCTAssertTrue(endRead.isEnabled, "the read does not wait for its end")
        press(endRead)
        XCTAssertTrue(becomes(5) { texts(Sample.deployments[0]).firstMatch.exists }, "the read did not end")
        XCTAssertEqual(indicators.count, 0, "the indicator stays beside the content")
    }

    /// The button that started work loads at once, stays enabled, takes no second press, and the rest of the screen
    /// stays usable meanwhile: Refresh runs while Deploy loads. At its end the result is shown. Each lasts until the test
    /// ends it (`-WestronLoadingWorkEndsOnRequest`), so "still loading" is read while it certainly runs.
    @MainActor
    func testTheActionLoadsAndTheRestStaysUsable() {
        launch([Sample.endsOnRequest])
        let deploy = app.buttons[Sample.deploy]
        let refresh = app.buttons[Sample.refresh]
        let endDeploy = app.buttons[Sample.endDeploy]
        let endRefresh = app.buttons[Sample.endRefresh]
        XCTAssertFalse(endDeploy.isEnabled, "a deploy waits before a press")
        let start = Date()
        press(deploy)
        XCTAssertTrue(becomes(1) { isLoading(deploy) }, "Deploy does not load at once")
        print("loading: Deploy loading \(String(format: "%.2f", Date().timeIntervalSince(start))) s after the press")
        print(line("Deploy loading", deploy))
        XCTAssertTrue(deploy.isEnabled, "Deploy is disabled while it loads")
        XCTAssertEqual(indicators.count, 0, "an indicator beside the button that loads")
        // A second press, which must be refused: the service runs the next version once, not the one after.
        press(deploy)
        // The rest of the screen stays usable.
        press(refresh)
        XCTAssertTrue(becomes(1) { isLoading(refresh) }, "Refresh did not run while Deploy loads")
        XCTAssertTrue(isLoading(deploy), "Deploy ended before its end was asked")
        XCTAssertTrue(texts(Sample.running).firstMatch.exists, "the service's line changed before the deploy ended")
        XCTAssertTrue(endDeploy.isEnabled, "the deploy does not wait for its end")
        press(endDeploy)
        XCTAssertTrue(becomes(5) { !isLoading(deploy) }, "Deploy did not end")
        XCTAssertTrue(becomes(2) { texts(Sample.deployed).firstMatch.exists }, "the deploy's result is not shown")
        XCTAssertTrue(isLoading(refresh), "Refresh ended with the deploy")
        XCTAssertFalse(texts(Sample.newBuild).firstMatch.exists, "the refresh's build came before it ended")
        press(endRefresh)
        XCTAssertTrue(becomes(5) { texts(Sample.newBuild).firstMatch.exists }, "Refresh did not end")
        XCTAssertFalse(isLoading(refresh), "Refresh still loads after its end")
        // "End the deploy" ends every deploy that waits, so a second deploy, had the second press started one, ended
        // with the first, before the refresh did, and shows its version by now; none waits after it either.
        XCTAssertFalse(endDeploy.isEnabled, "a deploy still waits after the deploy ended")
        XCTAssertFalse(texts(Sample.deployedTwice).firstMatch.exists, "a second press while loading deployed again")
        XCTAssertTrue(texts(Sample.deployed).firstMatch.exists, "the deploy's result did not stay")
    }

    /// A refresh keeps what is shown, where it stands, with no indicator in the content's place; at its end the new
    /// build comes at the top. The refresh lasts until the test ends it (`-WestronLoadingWorkEndsOnRequest`).
    @MainActor
    func testARefreshKeepsWhatIsShown() {
        launch([Sample.endsOnRequest])
        let refresh = app.buttons[Sample.refresh]
        let before = Sample.builds.map { texts($0).firstMatch.frame }
        press(refresh)
        XCTAssertTrue(becomes(1) { isLoading(refresh) }, "Refresh does not load")
        RunLoop.current.run(until: Date().addingTimeInterval(1.2))
        XCTAssertTrue(isLoading(refresh), "Refresh ended before the measure")
        let during = Sample.builds.map { texts($0).firstMatch.frame }
        print("loading: the builds before \(before), during the refresh \(during)")
        XCTAssertEqual(during, before, "the builds moved while they were refreshed")
        XCTAssertEqual(indicators.count, 0, "an indicator in the content's place during a refresh")
        XCTAssertFalse(texts(Sample.newBuild).firstMatch.exists, "the new build came before the refresh ended")
        press(app.buttons[Sample.endRefresh])
        XCTAssertTrue(becomes(5) { texts(Sample.newBuild).firstMatch.exists }, "the refresh did not end")
        XCTAssertLessThan(
            texts(Sample.newBuild).firstMatch.frame.minY, texts(Sample.builds[0]).firstMatch.frame.minY,
            "the new build is not at the top")
        for words in Sample.builds {
            XCTAssertTrue(texts(words).firstMatch.exists, "the refresh took \"\(words)\" away")
        }
    }

    #if os(iOS)
        /// The system's pull to refresh runs the same refresh, and what was shown stays. The gesture returns only once
        /// the app is idle, after the refresh has ended: 5.4 s for the page's two seconds on iOS 26.3. That it loads the
        /// Refresh button while it runs was measured once, with `-WestronLoadingEnds never` (2026-11-29): the button
        /// said "Loading" beside the system's refresh control, but the gesture took 63 s, XCUITest's own limit, so the
        /// test does not repeat it.
        @MainActor
        func testPullToRefresh() {
            launch()
            pull()
            record("pull")
            XCTAssertTrue(becomes(5) { texts(Sample.newBuild).firstMatch.exists }, "the pull did not run the refresh")
            for words in Sample.builds {
                XCTAssertTrue(texts(words).firstMatch.exists, "the pull took \"\(words)\" away")
            }
            XCTAssertFalse(isLoading(app.buttons[Sample.refresh]), "Refresh loads after the pull's end")
            XCTAssertEqual(indicators.count, 0, "an indicator stays after the pull's end")
        }

        /// Drags the page down from near its top, as a person pulls to refresh.
        @MainActor
        private func pull() {
            let scroll = app.scrollViews.firstMatch
            let from = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15))
            let to = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
            let started = Date()
            from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.5)
            print("loading: pull: the gesture took \(String(format: "%.2f", Date().timeIntervalSince(started))) s")
        }
    #endif

    /// What a first read comes to: the content, an empty state (the pattern `empty-state`) or the failure's line with
    /// its retry (the pattern `errors`), each in the indicator's place, and no indicator after. The read and the retry
    /// last until the test ends them (`-WestronLoadingWorkEndsOnRequest`).
    @MainActor
    func testWhatTheReadComesTo() {
        for end in ["content", "empty", "failed"] {
            launch(["-WestronLoadingEnds", end, Sample.endsOnRequest])
            let endRead = app.buttons[Sample.endRead]
            press(app.buttons[Sample.reopen])
            XCTAssertTrue(becomes(4) { indicators.count > 0 }, "\(end): the indicator did not show")
            XCTAssertTrue(endRead.isEnabled, "\(end): the read does not wait for its end")
            press(endRead)
            XCTAssertTrue(becomes(5) { indicators.count == 0 }, "\(end): the read did not end")
            record(end)
            let order = inOrder()
            print("loading: \(end): in the hierarchy's order: \(order)")
            switch end {
            case "content":
                for words in Sample.deployments {
                    XCTAssertTrue(texts(words).firstMatch.exists, "content: no \"\(words)\"")
                }
            case "empty":
                XCTAssertTrue(named(Sample.emptyTitle).exists, "empty: no empty state")
                XCTAssertFalse(texts(Sample.deployments[0]).firstMatch.exists, "empty: content beside the empty state")
            default:
                XCTAssertTrue(named(Sample.notLoaded).exists, "failed: no status line")
                XCTAssertTrue(app.buttons[Sample.retry].exists, "failed: no retry")
                XCTAssertFalse(named(Sample.emptyTitle).exists, "failed: an empty state for a failure")
                XCTAssertFalse(texts(Sample.deployments[0]).firstMatch.exists, "failed: content beside the line")
                // The retry is the pattern `errors`' rule 6: it loads, and the content takes the line's place. It
                // brings no indicator back: looked for while it runs, once the pattern's delay has passed, counted
                // from when the press returned, which is after the app took it, and the line still standing; the
                // retry waits for "End the read", so it still runs at the look.
                let retry = app.buttons[Sample.retry]
                press(retry)
                let pressed = Date()
                RunLoop.current.run(until: pressed.addingTimeInterval(Sample.delay + 0.5))
                let during = indicators.count
                let stillRunning = named(Sample.notLoaded).exists && isLoading(retry)
                let lookAt = Date().timeIntervalSince(pressed)
                print(
                    "loading: failed: \(String(format: "%.2f", lookAt)) s after the retry's press returned: "
                        + "\(during) indicators, the line standing and the retry loading: \(stillRunning)")
                XCTAssertTrue(stillRunning, "failed: the retry ended before its end was asked")
                XCTAssertEqual(during, 0, "failed: the retry showed the first read's indicator while it ran")
                XCTAssertTrue(endRead.isEnabled, "failed: the retry does not wait for its end")
                press(endRead)
                XCTAssertTrue(becomes(5) { texts(Sample.deployments[0]).firstMatch.exists }, "failed: the retry")
                XCTAssertEqual(indicators.count, 0, "failed: the retry's end left the first read's indicator")
            }
            app.terminate()
        }
    }
}
