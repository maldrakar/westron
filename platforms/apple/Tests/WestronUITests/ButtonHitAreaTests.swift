#if canImport(AppKit)
    import AppKit
    import SwiftUI
    import Testing

    @testable import WestronUI

    /// On macOS the hit area is the drawn button (contract, `platforms.apple.macos`): a click anywhere in what is drawn
    /// reaches it, an unfilled button's empty inside included, and a click past the drawn edge misses. The
    /// clicks are AppKit events sent to a window, so the screen is not used; the catalog's UI test
    /// (ButtonBehaviorTests) clicks the real pointer.
    @Suite("Button hit area on macOS")
    @MainActor
    struct ButtonHitAreaTests {
        /// Counts the actions a button runs, and keeps the button's frame in the hosting view; the same of the
        /// sentinel, the button a click to know the events before it were handled goes to (`clickMisses`).
        @MainActor
        final class Presses {
            var count = 0
            var frame = CGRect.zero
            var sentinelCount = 0
            var sentinelFrame = CGRect.zero
        }

        /// The button in the middle of a window larger than it, and a sentinel button in the window's top leading
        /// corner, far from it.
        struct Sample: View {
            static let space = "host"
            let presses: Presses
            let variant: ButtonVariant
            let size: ButtonSize
            let iconOnly: Bool
            var floating = false
            var withoutGlass = false

            var body: some View {
                Button {
                    presses.count += 1
                } label: {
                    Label("Add", icon: .plus)
                }
                .buttonStyle(variant, size: size, iconOnly: iconOnly, floating: floating)
                .drawingButtonsWithoutGlass(withoutGlass)
                .background {
                    GeometryReader { proxy in
                        Color.clear.onAppear { presses.frame = proxy.frame(in: .named(Self.space)) }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .topLeading) {
                    Button {
                        presses.sentinelCount += 1
                    } label: {
                        Text("Sentinel")
                    }
                    .buttonStyle(.secondary, size: .s)
                    .background {
                        GeometryReader { proxy in
                            Color.clear.onAppear { presses.sentinelFrame = proxy.frame(in: .named(Self.space)) }
                        }
                    }
                }
                // The hosting view's own space: `.global` starts above it, at the window's title bar.
                .coordinateSpace(name: Self.space)
            }
        }

        /// How long a condition the checks wait on may take to become true: far longer than it takes (a few
        /// milliseconds locally), so that a loaded runner still passes, and longer than the fixed waits it replaces,
        /// 0.1 s for the layout and 0.12 s for a click.
        static let limit: TimeInterval = 2

        /// The limit of a sample's waits once one of them has timed out: a broken hit area makes every click that
        /// should reach the button wait, and at `limit` each the suite took 338 s to fail with the interaction shape
        /// inset by 3 pt; with this, 118 s, with the same 168 issues. A sample's first wait keeps `limit`, so a slow
        /// runner still has it; after a timeout the sample is failing already, and its other clicks are still sent
        /// and their expectations recorded, sooner. Still longer than the fixed wait of 0.12 s for a click that this
        /// replaces.
        static let limitAfterTimeout: TimeInterval = 0.25

        /// A sample's limit for its waits: `limit` until one times out, `limitAfterTimeout` after.
        @MainActor
        final class Waits {
            private(set) var limit = ButtonHitAreaTests.limit

            /// Turns the run loop until `condition` holds, within the current limit; returns whether it held, and
            /// shortens the limit when it did not.
            func turnRunLoop(until condition: () -> Bool) -> Bool {
                let held = ButtonHitAreaTests.turnRunLoop(within: limit, until: condition)
                if !held { limit = ButtonHitAreaTests.limitAfterTimeout }
                return held
            }
        }

        /// Turns the main run loop in short steps until `condition` holds, at most `limit` seconds; returns whether it
        /// held. What AppKit and SwiftUI scheduled there (a layout, a button's action) runs on these turns.
        static func turnRunLoop(within limit: TimeInterval, until condition: () -> Bool) -> Bool {
            let deadline = Date().addingTimeInterval(limit)
            while !condition() {
                guard Date() < deadline else { return condition() }
                RunLoop.main.run(until: Date().addingTimeInterval(0.005))
            }
            return true
        }

        /// Sends a click at `point`, in the window's coordinates (origin bottom left): a mouse down, then up.
        private func send(_ window: NSWindow, clickAt point: NSPoint) {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                guard
                    let event = NSEvent.mouseEvent(
                        with: type, location: point, modifierFlags: [],
                        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                        context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
                else {
                    Issue.record("no mouse event \(type) at \(point)")
                    return
                }
                window.sendEvent(event)
            }
        }

        /// Clicks `point`, which should reach the button, and returns whether the button ran within the sample's limit.
        private func clickReaches(_ window: NSWindow, at point: NSPoint, presses: Presses, waits: Waits) -> Bool {
            let before = presses.count
            send(window, clickAt: point)
            return waits.turnRunLoop { presses.count > before }
        }

        /// Clicks `point`, which should miss the button, and returns whether the button ran. A miss gives nothing to
        /// wait for, so a click on the sentinel follows it: the window handles its events in the order they are sent,
        /// so once the sentinel has run, the button has run too if the first click reached it.
        private func clickMisses(
            _ window: NSWindow, at point: NSPoint, sentinel: NSPoint, presses: Presses, waits: Waits, name: String
        ) -> Bool {
            let before = presses.count
            let sentinelBefore = presses.sentinelCount
            send(window, clickAt: point)
            send(window, clickAt: sentinel)
            let limit = waits.limit
            if !waits.turnRunLoop(until: { presses.sentinelCount > sentinelBefore }) {
                let why =
                    "\(name): the click on the sentinel, sent after the one at \(point) to know it was handled, never "
                    + "ran the sentinel in \(limit) s"
                Issue.record("\(why)")
            }
            return presses.count > before
        }

        @Test(
            "a click inside the drawn edge reaches the button, past it misses",
            arguments: ButtonVariant.allCases, [false, true])
        func clicksInsideTheDrawnButton(variant: ButtonVariant, iconOnly: Bool) {
            for size in ButtonSize.allCases {
                checkHitArea(Sample(presses: Presses(), variant: variant, size: size, iconOnly: iconOnly))
            }
        }

        /// A floating button keeps Button's hit area: on the system's glass, which is laid after the button is drawn
        /// and before its content shape, and on the surface before OS 26 (decisions/0015).
        @Test(
            "a floating button's hit area is its drawn capsule too, on glass and before OS 26",
            arguments: [ButtonVariant.primary, .secondary], [false, true])
        func floatingClicksInsideTheDrawnButton(variant: ButtonVariant, withoutGlass: Bool) {
            for size in ButtonSize.allCases {
                for iconOnly in [false, true] {
                    checkHitArea(
                        Sample(
                            presses: Presses(), variant: variant, size: size, iconOnly: iconOnly, floating: true,
                            withoutGlass: withoutGlass))
                }
            }
        }

        /// A Menu styled with `.buttonStyle(_:size:iconOnly:floating:)` keeps Button's full capsule/circle hit area
        /// rather than shrinking the interactive control to the inner glyph or text (#313).
        struct MenuSample: View {
            static let space = "host"
            let presses: Presses
            let variant: ButtonVariant
            let size: ButtonSize
            let iconOnly: Bool
            var floating = false
            var isLoading = false

            var body: some View {
                Menu {
                    Button("Rename") {}
                } label: {
                    if iconOnly {
                        Label("More", icon: .ellipsis)
                    } else {
                        Text("Actions")
                    }
                } primaryAction: {
                    presses.count += 1
                }
                .buttonStyle(variant, size: size, iconOnly: iconOnly, floating: floating)
                .loading(isLoading)
                .background {
                    GeometryReader { proxy in
                        Color.clear.onAppear { presses.frame = proxy.frame(in: .named(Self.space)) }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .topLeading) {
                    Button {
                        presses.sentinelCount += 1
                    } label: {
                        Text("Sentinel")
                    }
                    .buttonStyle(.secondary, size: .s)
                    .background {
                        GeometryReader { proxy in
                            Color.clear.onAppear { presses.sentinelFrame = proxy.frame(in: .named(Self.space)) }
                        }
                    }
                }
                .coordinateSpace(name: Self.space)
            }
        }

        @Test("a styled Menu's hit area covers the full drawn capsule and circle, and refuses clicks while loading")
        func styledMenuHitArea() {
            for (variant, iconOnly, floating) in [
                (ButtonVariant.secondary, true, true),
                (ButtonVariant.primary, false, false),
                (ButtonVariant.secondary, false, false),
            ] {
                let presses = Presses()
                let sample = MenuSample(
                    presses: presses, variant: variant, size: .l, iconOnly: iconOnly, floating: floating)
                let host = NSHostingView(rootView: sample)
                let window = NSWindow(
                    contentRect: NSRect(x: 0, y: 0, width: 320, height: 200), styleMask: [.titled],
                    backing: .buffered, defer: false)
                window.contentView = host
                window.makeKeyAndOrderFront(nil)
                host.layoutSubtreeIfNeeded()
                defer { window.orderOut(nil) }

                let name = "Menu \(variant), iconOnly \(iconOnly), floating \(floating)"
                let waits = Waits()
                #expect(
                    waits.turnRunLoop {
                        presses.frame.width > 0 && presses.frame.height > 0 && presses.sentinelFrame.width > 0
                    },
                    "\(name): frames were not reported")

                let trigger = host.convert(presses.frame, to: nil)
                let sentinelFrame = host.convert(presses.sentinelFrame, to: nil)
                let sentinel = NSPoint(x: sentinelFrame.midX, y: sentinelFrame.midY)
                // Click 2 pt inside every drawn edge (outside the inner glyph/text).
                let inside = [
                    ("bottom", NSPoint(x: trigger.midX, y: trigger.minY + 2)),
                    ("top", NSPoint(x: trigger.midX, y: trigger.maxY - 2)),
                    ("left", NSPoint(x: trigger.minX + 2, y: trigger.midY)),
                    ("right", NSPoint(x: trigger.maxX - 2, y: trigger.midY)),
                ]
                for (edge, point) in inside {
                    #expect(
                        clickReaches(window, at: point, presses: presses, waits: waits),
                        "\(name): 2 pt inside the \(edge) edge missed (frame \(trigger))")
                }
                // Outside misses.
                #expect(
                    !clickMisses(
                        window, at: NSPoint(x: trigger.midX, y: trigger.minY - 2), sentinel: sentinel,
                        presses: presses, waits: waits, name: name),
                    "\(name): 2 pt past the bottom edge reached it")
            }

            // Loading menu refuses clicks.
            let loadingPresses = Presses()
            let loadingSample = MenuSample(
                presses: loadingPresses, variant: .secondary, size: .l, iconOnly: true, floating: true, isLoading: true)
            let host = NSHostingView(rootView: loadingSample)
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 320, height: 200), styleMask: [.titled],
                backing: .buffered, defer: false)
            window.contentView = host
            window.makeKeyAndOrderFront(nil)
            host.layoutSubtreeIfNeeded()
            defer { window.orderOut(nil) }
            let waits = Waits()
            #expect(waits.turnRunLoop { loadingPresses.frame.width > 0 && loadingPresses.sentinelFrame.width > 0 })
            let trigger = host.convert(loadingPresses.frame, to: nil)
            let sentinelFrame = host.convert(loadingPresses.sentinelFrame, to: nil)
            let sentinel = NSPoint(x: sentinelFrame.midX, y: sentinelFrame.midY)
            #expect(
                !clickMisses(
                    window, at: NSPoint(x: trigger.midX, y: trigger.midY), sentinel: sentinel,
                    presses: loadingPresses, waits: waits, name: "loading Menu"),
                "loading Menu ran its primaryAction on click")
        }

        /// Toggling `.loading(_:)` on a styled Menu keeps one unconditional view tree so label state and identity
        /// survive the transition (#313).
        @Test("toggling loading on a styled Menu preserves view identity")
        func styledMenuPreservesIdentityWhenLoadingToggles() {
            @MainActor
            final class Tracker {
                var appearCount = 0
                var frame = CGRect.zero
            }
            struct LoadingMenuSample: View {
                let tracker: Tracker
                let isLoading: Bool
                var body: some View {
                    Menu {
                        Button("Rename") {}
                    } label: {
                        Label("More", icon: .ellipsis)
                            .onAppear { tracker.appearCount += 1 }
                    }
                    .buttonStyle(.secondary, size: .l, iconOnly: true, floating: true)
                    .loading(isLoading)
                    .background {
                        GeometryReader { proxy in
                            Color.clear.onAppear { tracker.frame = proxy.frame(in: .global) }
                        }
                    }
                    .frame(width: 200, height: 120)
                }
            }

            let tracker = Tracker()
            let host = NSHostingView(rootView: LoadingMenuSample(tracker: tracker, isLoading: false))
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 200, height: 120), styleMask: [.titled],
                backing: .buffered, defer: false)
            window.contentView = host
            window.makeKeyAndOrderFront(nil)
            host.layoutSubtreeIfNeeded()
            defer { window.orderOut(nil) }

            let waits = Waits()
            #expect(waits.turnRunLoop { tracker.appearCount == 1 && tracker.frame.width > 0 })
            #expect(abs(tracker.frame.width - 40) <= 1)
            #expect(abs(tracker.frame.height - 40) <= 1)

            // Toggle loading on and off: the Menu's label stays mounted without recreation.
            host.rootView = LoadingMenuSample(tracker: tracker, isLoading: true)
            host.layoutSubtreeIfNeeded()
            _ = Self.turnRunLoop(within: 0.05) { false }
            host.rootView = LoadingMenuSample(tracker: tracker, isLoading: false)
            host.layoutSubtreeIfNeeded()
            _ = Self.turnRunLoop(within: 0.05) { false }
            #expect(tracker.appearCount == 1, "toggling .loading(_:) recreated the styled Menu subtree")
        }

        private func checkHitArea(_ sample: Sample) {
            let presses = sample.presses
            let (variant, size, iconOnly) = (sample.variant, sample.size, sample.iconOnly)
            do {
                let host = NSHostingView(rootView: sample)
                let window = NSWindow(
                    contentRect: NSRect(x: 0, y: 0, width: 320, height: 200), styleMask: [.titled],
                    backing: .buffered, defer: false)
                window.contentView = host
                window.makeKeyAndOrderFront(nil)
                host.layoutSubtreeIfNeeded()
                defer { window.orderOut(nil) }
                let name =
                    "\(variant), size \(size), iconOnly \(iconOnly)"
                    + (sample.floating ? ", floating\(sample.withoutGlass ? " without glass" : "")" : "")

                let waits = Waits()
                // Laid out: both frames reported, each with an area. `onAppear` writes each once, so there is no
                // later frame to wait for.
                let laidOut = waits.turnRunLoop {
                    presses.frame.width > 0 && presses.frame.height > 0 && presses.sentinelFrame.width > 0
                        && presses.sentinelFrame.height > 0
                }
                let notLaidOut =
                    "\(name): the button's and the sentinel's frames were not both reported with an area within "
                    + "\(Self.limit) s: \(presses.frame), \(presses.sentinelFrame)"
                #expect(laidOut, "\(notLaidOut)")

                // The hosting view is flipped, so the conversion turns its top-left frame into the window's.
                let button = host.convert(presses.frame, to: nil)
                #expect(button.width > 0, "the button's frame was not reported")
                let sentinelFrame = host.convert(presses.sentinelFrame, to: nil)
                let sentinel = NSPoint(x: sentinelFrame.midX, y: sentinelFrame.midY)
                #expect(
                    !sentinelFrame.insetBy(dx: -4, dy: -4).intersects(button),
                    "\(name): the sentinel \(sentinelFrame) stands near the button \(button)")
                // 1.5 pt in from each edge, at its middle: off the label, which a click on an unfilled button
                // must not need.
                let inside = [
                    ("bottom", NSPoint(x: button.midX, y: button.minY + 1.5)),
                    ("top", NSPoint(x: button.midX, y: button.maxY - 1.5)),
                    ("left", NSPoint(x: button.minX + 1.5, y: button.midY)),
                    ("right", NSPoint(x: button.maxX - 1.5, y: button.midY)),
                ]
                for (edge, point) in inside {
                    #expect(
                        clickReaches(window, at: point, presses: presses, waits: waits),
                        "\(name): 1.5 pt inside the \(edge) edge missed")
                }
                let outside = [
                    ("bottom", NSPoint(x: button.midX, y: button.minY - 1.5)),
                    ("right", NSPoint(x: button.maxX + 1.5, y: button.midY)),
                ]
                for (edge, point) in outside {
                    #expect(
                        !clickMisses(window, at: point, sentinel: sentinel, presses: presses, waits: waits, name: name),
                        "\(name): 1.5 pt past the \(edge) edge reached it")
                }
                // The capsule's corners (#85): the hit area is the drawn capsule, so the corner of its frame outside
                // the capsule takes no click, where the rounded rectangle of radius.control took one before. A click
                // 3 pt in from the left and the bottom edges lies outside the capsule's end, whose radius is half the
                // height; one at 45° on a circle of 0.4 × the height around the end's center lies inside it.
                let radius = button.height / 2
                let corner = NSPoint(x: button.minX + 3, y: button.minY + 3)
                #expect(
                    hypot(corner.x - (button.minX + radius), corner.y - button.midY) > radius,
                    "\(name): the corner point is not outside the capsule")
                #expect(
                    !clickMisses(window, at: corner, sentinel: sentinel, presses: presses, waits: waits, name: name),
                    "\(name): a click 3 pt in from the left and bottom edges, outside the capsule, reached it")
                let reach = radius * 0.8 / 2.squareRoot()
                let insideEnd = NSPoint(x: button.minX + radius - reach, y: button.midY - reach)
                #expect(
                    clickReaches(window, at: insideEnd, presses: presses, waits: waits),
                    "\(name): a click inside the capsule's end, off its frame's corner, missed")
            }
        }
    }
#endif
