import Foundation
import SwiftUI
import Testing

@testable import WestronUI

/// ListRow against its contract, spec/components/list-row/list-row.spec.yaml: the tokens it draws in every
/// combination of states of each form, read from the contract's own bindings, and every binding drawn; a disabled row
/// that never tints; the selected row's bar; the drop target's ring; the motion; the metrics; the indent per level and
/// the horizontal spacing that stops growing at xxxLarge; the guides, their place and their width; the slots on the
/// title's first line; the trailing slot under the text at the accessibility sizes; right to left; the insertion mark,
/// at the default size and at accessibility5; what is drawn over what, read from pixels: the ring over a guide, and a
/// bottom mark over the next row's highlight; the level as more content; and the Disclosure chevron's place, measured
/// with a frame of the test's own, and a leaf lined up with its branch by the real Disclosure.
@Suite("ListRow")
@MainActor
struct ListRowTests {
    static let contractFile = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("spec/components/list-row/list-row.spec.yaml")

    // MARK: - The contract's token bindings

    /// A binding: its default token (nil when it has none) and its cases, each the states it names and its token.
    struct Binding {
        var token: String?
        var cases: [(states: [String], token: String)] = []

        /// The token for a row in `states`: the first case that matches, else the default.
        func resolve(_ states: Set<ListRowState>) -> String? {
            let names = Set(states.map(\.rawValue))
            return cases.first { $0.states.contains(where: names.contains) }?.token ?? token
        }
    }

    /// The lines of the contract's `tokens:` block, each binding's own line and its indented lines.
    static func tokenLines() throws -> [Substring] {
        let lines = try String(contentsOf: contractFile, encoding: .utf8).split(
            separator: "\n", omittingEmptySubsequences: false)
        let block = try #require(lines.firstIndex(of: "tokens:"))
        let rest = lines[(block + 1)...]
        let end = rest.firstIndex { !$0.isEmpty && !$0.hasPrefix(" ") } ?? rest.endIndex
        return Array(rest[..<end])
    }

    /// The names of every binding of the contract's `tokens:` block, in its order.
    static func bindingNames() throws -> [String] {
        try tokenLines().compactMap { line in
            guard line.hasPrefix("  "), !line.hasPrefix("   "), let colon = line.firstIndex(of: ":") else { return nil }
            return String(line[line.index(line.startIndex, offsetBy: 2)..<colon])
        }
    }

    /// A binding of the contract's `tokens:` block: `  <name>: token`, or `  <name>:` with an optional `token:` line and
    /// `cases:` of `- { when: { state: <one state> }, token: … }`, each on one line.
    static func binding(_ name: String) throws -> Binding {
        let lines = try tokenLines()
        let start = try #require(
            lines.firstIndex { $0 == "  \(name):" || $0.hasPrefix("  \(name): ") }, "no binding \(name)")
        if lines[start].hasPrefix("  \(name): ") {
            return Binding(token: String(lines[start].dropFirst("  \(name): ".count)))
        }
        var binding = Binding()
        for line in lines[(start + 1)...] {
            guard line.hasPrefix("    ") else { break }
            let text = line.trimmingCharacters(in: .whitespaces)
            if text.hasPrefix("token:") {
                binding.token = text.dropFirst("token:".count).trimmingCharacters(in: .whitespaces)
            } else if text.hasPrefix("- {") {
                let state = try #require(text.range(of: "state: "))
                let name = text[state.upperBound...].prefix { $0 != " " && $0 != "}" }
                let token = try #require(text.range(of: "token: ", options: .backwards))
                binding.cases.append(
                    ([String(name)], text[token.upperBound...].dropLast(2).trimmingCharacters(in: .whitespaces)))
            }
        }
        return binding
    }

    /// Every combination of the contract's states, the empty one (rest) included.
    static let stateCombinations: [Set<ListRowState>] = ListRowState.allCases.reduce([[]]) { sets, state in
        sets + sets.map { $0.union([state]) }
    }

    @Test("every combination of states of each form draws the tokens the contract's bindings give")
    func tokensMatchTheContract() throws {
        let background = try Self.binding("container.background")
        let ringColor = try Self.binding("ring.color")
        let ringWidth = try Self.binding("ring.width")
        let barColor = try Self.binding("bar.color")
        let barWidth = try Self.binding("bar.width")
        let opacity = try Self.binding("container.opacity")
        let title = try Self.binding("title.font")
        for form in ListRowForm.allCases {
            for states in Self.stateCombinations {
                let tokens = ListRowTokens(form: form, states: states)
                let drawn = ListRowTokens.effective(states, form: form)
                let what = "\(form) in \(states.map(\.rawValue).sorted())"
                #expect(tokens.background?.name == background.resolve(drawn), "\(what)")
                #expect(tokens.ringColor?.name == ringColor.resolve(drawn), "\(what)")
                #expect(tokens.ringWidth?.name == ringWidth.resolve(drawn), "\(what)")
                #expect(tokens.barColor?.name == barColor.resolve(drawn), "\(what)")
                #expect(tokens.barWidth?.name == barWidth.resolve(drawn), "\(what)")
                #expect(tokens.opacity?.name == opacity.resolve(drawn), "\(what)")
                #expect(tokens.titleFont.name == title.resolve(drawn), "\(what)")
            }
        }
    }

    @Test("every binding of the contract is one the row draws, with the contract's token")
    func everyBindingIsDrawn() throws {
        // The bindings that depend on the states are compared case by case above; these are the single ones.
        let single: [String: String] = [
            "container.minHeight": "size.target.minimum",
            "container.paddingHorizontal": ListRowMetrics.paddingHorizontal.name,
            "container.paddingVertical": ListRowMetrics.paddingVertical.name,
            "container.gap": ListRowMetrics.gap.name,
            "container.trailingGap": ListRowMetrics.trailingGap.name,
            "container.indent": ListRowMetrics.indent.name,
            "container.radius": ListRowMetrics.radius.name,
            "container.pressMotion": "motion.press",
            "container.highlightMotion": "motion.fade",
            "title.color": ListRowMetrics.titleColor.name,
            "subtitle.font": ListRowMetrics.subtitleFont.name,
            "subtitle.color": ListRowMetrics.subtitleColor.name,
            "subtitle.gap": ListRowMetrics.subtitleGap.name,
            "leading.font": ListRowMetrics.slotRole.name,
            "trailing.font": ListRowMetrics.slotRole.name,
            "guide.color": ListRowMetrics.guideColor.name,
            "guide.width": "stroke.thin",
        ]
        let bycase: Set<String> = [
            "container.background", "container.opacity", "ring.color", "ring.width", "bar.color", "bar.width",
            "title.font",
        ]
        let names = try Self.bindingNames()
        #expect(Set(names) == Set(single.keys).union(bycase), "\(names)")
        for (name, token) in single {
            #expect(try Self.binding(name).token == token, "\(name)")
        }
        #expect(ListRowMetrics.minHeight == .size.target.minimum)
        #expect(ListRowMetrics.guideWidth(compact: false) == .stroke.thin)
        #expect(ListRowMetrics.guideWidth(compact: true) == .stroke.regular)
    }

    @Test("a disabled row never tints: no hover, pressed or drop target, in either form, and it is dimmed")
    func disabledNeverTints() {
        for form in ListRowForm.allCases {
            for states in Self.stateCombinations where states.contains(.disabled) {
                let tokens = ListRowTokens(form: form, states: states)
                let drawn = ListRowTokens.effective(states, form: form)
                #expect(drawn.isDisjoint(with: [.hover, .pressed, .dropTarget]))
                #expect(tokens.background != .background.hover)
                #expect(tokens.background != .background.pressed)
                #expect(tokens.background != .background.accentSubtle)
                #expect(tokens.ringColor != .border.insertion)
                #expect(tokens.opacity == .opacity.disabled)
            }
        }
    }

    @Test("the static form enters neither hover, focus nor pressed; the pressable form enters every state")
    func formsEnterTheirStates() {
        #expect(ListRowForm.static.states == [.selected, .chosen, .disabled, .dropTarget])
        #expect(ListRowForm.pressable.states == Set(ListRowState.allCases))
        #expect(!ListRowForm.static.takesAction && ListRowForm.pressable.takesAction)
        let still = ListRowTokens(form: .static, states: [.hover, .pressed])
        #expect(still.background == nil)
    }

    @Test("chosen draws nothing: in either form, with any other states, the tokens are those without it")
    func chosenDrawsNothing() {
        for form in ListRowForm.allCases {
            for states in Self.stateCombinations where !states.contains(.chosen) {
                let chosen = ListRowTokens(form: form, states: states.union([.chosen]))
                #expect(
                    chosen == ListRowTokens(form: form, states: states), "\(form) in \(states.map(\.rawValue).sorted())"
                )
            }
            #expect(ListRowTokens(form: form, states: [.chosen]) == ListRowTokens(form: form, states: []))
        }
    }

    @Test("a chosen row draws no highlight, no bar and the title at rest; chosen and selected draws selected")
    func chosenDrawnAsAtRest() throws {
        for action in [true, false] {
            func row() -> ListRow {
                action
                    ? ListRow(action: {}) { Text("Inbox") }
                    : ListRow { Text("Inbox") }
            }
            let chosen = show(row().chosen(true).frame(width: 320))
            #expect(chosen["highlight"] == nil, "action \(action)")
            #expect(chosen["bar"] == nil, "action \(action)")
            let both = show(row().chosen(true).selected(true).frame(width: 320))
            #expect(both["highlight"] != nil, "action \(action)")
            #expect(both["bar"] != nil, "action \(action)")
        }
        // The title: a chosen row's is as wide as at rest, in body.regular, and narrower than a selected row's, which
        // body.strong sets wider.
        for action in [true, false] {
            func width(_ states: (ListRow) -> AnyView) throws -> CGFloat {
                let frames = Frames()
                let title = Text("Inbox").recordingFrame("title", in: frames)
                let row = action ? ListRow(action: {}) { title } : ListRow { title }
                TextFieldStyleTests.show(states(row).frame(width: 320))
                return try #require(frames["title"]).width
            }
            let rest = try width { AnyView($0) }
            let chosen = try width { AnyView($0.chosen(true)) }
            let selected = try width { AnyView($0.selected(true)) }
            #expect(abs(chosen - rest) < 0.01, "action \(action): chosen \(chosen), rest \(rest)")
            #expect(selected > rest + 0.5, "action \(action): selected \(selected), rest \(rest)")
        }
    }

    @Test("pressed over selected; a selected row keeps its highlight under the pointer")
    func stateOrder() {
        #expect(ListRowTokens(form: .pressable, states: [.selected, .pressed]).background == .background.pressed)
        #expect(ListRowTokens(form: .pressable, states: [.selected, .hover]).background == .background.selected)
        #expect(
            ListRowTokens(form: .pressable, states: [.selected, .dropTarget]).background == .background.accentSubtle)
    }

    @Test("a selected row draws its bar and no ring; the ring is a drop target's alone")
    func barAndRing() {
        for form in ListRowForm.allCases {
            for states in Self.stateCombinations {
                let tokens = ListRowTokens(form: form, states: states)
                let drawn = ListRowTokens.effective(states, form: form)
                #expect((tokens.barColor == .border.focus) == drawn.contains(.selected))
                #expect((tokens.ringColor == .border.insertion) == drawn.contains(.dropTarget))
                #expect(tokens.ringColor != .border.focus)
            }
        }
    }

    // MARK: - Drawn

    /// Shows a view in a window `width` wide and lets it lay out, with a probe for the row's parts.
    func show(_ view: some View, width: CGFloat = 320, height: CGFloat = 600) -> ListRowProbe {
        let probe = ListRowProbe()
        let probed = view.environment(\.listRowProbe, probe).frame(
            width: width, height: height, alignment: .topLeading)
        #if canImport(AppKit)
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: [.titled],
                backing: .buffered, defer: false)
            window.contentView = NSHostingView(rootView: probed)
            window.orderFront(nil)
            defer { window.orderOut(nil) }
            for _ in 0..<3 {
                window.contentView?.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            }
        #else
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: height))
            window.rootViewController = UIHostingController(rootView: probed)
            window.isHidden = false
            defer { window.isHidden = true }
            for _ in 0..<3 {
                window.layoutIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            }
        #endif
        return probe
    }

    /// Also when the product sets the title's role, and right to left.
    @Test(
        "the bar: at the highlight's leading edge, stroke.thick wide, inset by min(radius, space.150), in light and dark"
    )
    func barDrawn() throws {
        for scheme in [ColorScheme.light, .dark] {
            for ownRole in [false, true] {
                let probe = show(
                    ListRow(action: {}) {
                        if ownRole { Text("Inbox").textRole(.callout.regular) } else { Text("Inbox") }
                    }
                    .selected(true)
                    .frame(width: 320)
                    .environment(\.colorScheme, scheme))
                let bar = try #require(probe["bar"], "\(scheme) \(ownRole)")
                let highlight = try #require(probe["highlight"])
                let inset = min(CGFloat(ListRowMetrics.radius), CGFloat(Westron.Dimension.space150))
                #expect(abs(bar.minX - highlight.minX) < 0.5, "\(bar) \(highlight)")
                #expect(abs(bar.width - CGFloat(Westron.Dimension.stroke.thick)) < 0.5, "\(bar)")
                #expect(abs(bar.minY - (highlight.minY + inset)) < 0.5, "\(bar) \(highlight)")
                #expect(abs(bar.maxY - (highlight.maxY - inset)) < 0.5, "\(bar) \(highlight)")
                #expect(probe["ring"] == nil)
            }
        }
        // Right to left, the bar is at the right.
        let mirrored = show(
            ListRow(action: {}) { Text("Inbox") }.selected(true).frame(width: 320)
                .environment(\.layoutDirection, .rightToLeft))
        let bar = try #require(mirrored["bar"])
        let highlight = try #require(mirrored["highlight"])
        #expect(abs(bar.maxX - highlight.maxX) < 0.5, "\(bar) \(highlight)")
        // A row at rest draws none.
        #expect(show(ListRow(action: {}) { Text("Inbox") }.frame(width: 320))["bar"] == nil)
    }

    @Test("a press tints and never scales: the pressed row's highlight is as large as the row")
    func pressNeverScales() throws {
        let rest = show(ListRow(action: {}) { Text("Inbox") }.selected(true).frame(width: 320))
        let pressed = show(
            ListRow(action: {}) { Text("Inbox") }
                .environment(\.forcedListRowStates, [.pressed]).frame(width: 320))
        let still = try #require(rest["highlight"])
        let press = try #require(pressed["highlight"])
        #expect(still.size == press.size, "\(still) \(press)")
        #expect(abs(press.width - 320) < 0.5)
    }

    /// A view drawn by `ImageRenderer` in the light theme at twice its size, as 8-bit sRGB pixels: shapes only, which it
    /// draws as the screen does (it misdraws system controls, and the samples below avoid every text).
    @MainActor
    struct Drawn {
        static let scale: CGFloat = 2
        let width: Int
        let height: Int
        let bytes: [UInt8]

        /// The colour of the pixel at a point of the view, in points from its top leading corner.
        func color(x: CGFloat, y: CGFloat) -> Color.Resolved? {
            let column = Int((x * Self.scale).rounded(.down))
            let row = Int((y * Self.scale).rounded(.down))
            guard (0..<width).contains(column), (0..<height).contains(row) else { return nil }
            let index = (row * width + column) * 4
            return Color.Resolved(
                colorSpace: .sRGB, red: Float(bytes[index]) / 255, green: Float(bytes[index + 1]) / 255,
                blue: Float(bytes[index + 2]) / 255, opacity: Float(bytes[index + 3]) / 255)
        }

        /// The most opaque pixel's alpha, 0 to 1, in the columns from `minX` up to `maxX`, in points: on a transparent
        /// ground, how opaque the most opaque thing drawn there is.
        func maxAlpha(fromX minX: CGFloat = 0, toX maxX: CGFloat = .infinity) -> Double {
            let first = max(0, Int((minX * Self.scale).rounded(.down)))
            let last = min(width, maxX.isFinite ? Int((maxX * Self.scale).rounded(.up)) : width)
            var most: UInt8 = 0
            for row in 0..<height {
                for column in first..<max(first, last) {
                    most = max(most, bytes[(row * width + column) * 4 + 3])
                }
            }
            return Double(most) / 255
        }

        /// Whether the pixel at a point is a token's light colour, within three 8-bit steps in each channel.
        func shows(_ token: Westron.Color, x: CGFloat, y: CGFloat) -> Bool {
            guard let pixel = color(x: x, y: y) else { return false }
            let expected = TokenAccessorTests.resolved(token[.light])
            let step: Float = 3 / 255
            return abs(pixel.red - expected.red) <= step && abs(pixel.green - expected.green) <= step
                && abs(pixel.blue - expected.blue) <= step
        }
    }

    /// Drawn until two draws agree (`SettledDraw`): one draw on a loaded simulator may come back empty. `label` names
    /// the view in what the draw logs, the test and what it draws there, so that a line points at one draw.
    func draw(_ view: some View, label: String) async throws -> Drawn {
        let settled = try await SettledDraw.of(
            view.environment(\.colorScheme, .light), scale: Drawn.scale, label: "ListRowTests.\(label)")
        return Drawn(width: settled.width, height: settled.height, bytes: settled.bytes)
    }

    @Test("the selected bar is clipped to the highlight's rounded corners")
    func barClippedToHighlight() async throws {
        func row() -> some View {
            ListRow {
                Color.clear.frame(width: 80, height: 36)
            }
            .selected(true)
            .listRowProbed("row")
            .frame(width: 320)
        }
        let probe = show(row())
        let frame = try #require(probe["row"])
        #expect(frame.height >= 48 - 0.5, "\(frame)")
        let drawn = try await draw(row(), label: "barClippedToHighlight: a 48 pt selected row")
        // Halfway down the row, the bar shows at the leading edge.
        let middle = frame.height / 2
        #expect(
            drawn.shows(.border.focus, x: 1, y: middle),
            "\(String(describing: drawn.color(x: 1, y: middle)))")
        // Near the unclipped bar tip, outside the continuous 24 pt corner, the pixel is clipped out.
        let tip = drawn.color(x: 0.5, y: 12.5)
        #expect((tip?.opacity ?? 1) < 0.05, "\(String(describing: tip))")
    }

    @Test("the drop target's ring is drawn over the row's content: where a guide crosses the ring, the ring shows")
    func ringOverContent() async throws {
        func row() -> some View {
            ListRow(level: 2, action: {}) {
                Text("Inbox")
            } leading: {
                Color.clear.frame(width: 20, height: 20)
            }
            .dropTarget(true)
            .listRowProbed("row")
            .frame(width: 320)
        }
        let probe = show(row())
        let ring = try #require(probe["ring"])
        let frame = try #require(probe["row"])
        let guide = try #require(probe["guide 1"])
        #expect(abs(ring.width - 320) < 0.5)
        let drawn = try await draw(row(), label: "ringOverContent: a drop target's row at level 2, with its guide")
        // The guide's centre, from the row's leading edge, clear of the ring's rounded corners.
        let x = guide.midX - frame.minX
        #expect(x > CGFloat(ListRowMetrics.radius) + 1, "\(guide) \(frame)")
        // Halfway down the row, the guide is drawn there, over the highlight.
        let middle = frame.height / 2
        #expect(
            drawn.shows(ListRowMetrics.guideColor, x: x, y: middle),
            "\(String(describing: drawn.color(x: x, y: middle)))")
        // In the ring's band at the top and at the bottom, the ring covers the guide.
        let band = CGFloat(Westron.Dimension.stroke.thick) / 2
        for y in [band, frame.height - band] {
            #expect(
                drawn.shows(.border.insertion, x: x, y: y),
                "at \(y): \(String(describing: drawn.color(x: x, y: y)))")
        }
    }

    @Test("a bottom insertion mark is drawn above the next row's highlight: its half over the next row shows")
    func markAboveTheNextRow() async throws {
        func rows() -> some View {
            VStack(spacing: 0) {
                ListRow(action: {}) { Text("Garden") }
                    .listRowProbed("row")
                    .insertionMark(.bottom)
                ListRow(action: {}) { Text("Seeds") }.selected(true)
            }
            .frame(width: 320)
        }
        let probe = show(rows())
        let row = try #require(probe["row"])
        let mark = try #require(probe["mark"])
        let drawn = try await draw(
            rows(), label: "markAboveTheNextRow: a row with a bottom insertion mark over a selected row")
        // Half a point below the edge between the rows, on the selected row's highlight, in the middle of the line.
        let x = mark.midX - row.minX
        let edge = row.height
        #expect(
            drawn.shows(.border.insertion, x: x, y: edge + 0.5),
            "\(String(describing: drawn.color(x: x, y: edge + 0.5)))")
        // Below the line, the next row's highlight is there to be covered.
        let below = edge + CGFloat(Westron.Dimension.stroke.thick) + 1
        #expect(
            drawn.shows(.background.selected, x: x, y: below),
            "\(String(describing: drawn.color(x: x, y: below)))")
    }

    // MARK: - A disabled row dims its content once

    /// How far two alphas of the same drawing may differ: two 8-bit steps of rounding and antialiasing.
    static let alphaTolerance = 2.0 / 255 + 0.005

    /// The reference is the same control disabled alone, drawn the same way: SwiftUI's opacity on a container reaches
    /// each layer drawn inside it, so a control dimmed once by the row and the control dimmed once by itself draw the
    /// same pixels, however many layers the control draws, and the test does not assume the check's alpha is
    /// `opacity.disabled` times its enabled one. Measured here and by Core Animation's renderer (DisabledRowPixelTests):
    /// alone 1.0, disabled alone 0.4, in a disabled row 0.4, where the row dimmed it a second time 0.16.
    @Test("a Checkbox at the start of a disabled row is dimmed once: as a disabled Checkbox alone")
    func disabledRowDimsTheCheckOnce() async throws {
        func check() -> some View {
            Toggle(isOn: .constant(false), accessibilityLabel: "Call the plumber").toggleStyle(.check)
        }
        func row(disabled: Bool) -> some View {
            ListRow {
                Text("Call the plumber")
            } leading: {
                check()
            }
            .disabled(disabled)
            .frame(width: 320)
        }
        // The check's hit area at the row's start, clear of the title after it.
        let end = CGFloat(ListRowMetrics.paddingHorizontal) + max(CGFloat.size.target.minimum, .size.control.m)
        let test = "disabledRowDimsTheCheckOnce"
        let enabledAlone = try await draw(check(), label: "\(test): a Checkbox alone").maxAlpha()
        let disabledAlone = try await draw(check().disabled(true), label: "\(test): a disabled Checkbox alone")
            .maxAlpha()
        let enabledRow = try await draw(row(disabled: false), label: "\(test): a Checkbox in a row")
            .maxAlpha(toX: end)
        let disabledRow = try await draw(row(disabled: true), label: "\(test): a Checkbox in a disabled row")
            .maxAlpha(toX: end)
        print(
            String(
                format: "MEASURE list-row: check alpha: alone %.3f, alone disabled %.3f, in a row %.3f, "
                    + "in a disabled row %.3f", enabledAlone, disabledAlone, enabledRow, disabledRow))
        #expect(enabledAlone > 0.9, "no check drawn: \(enabledAlone)")
        #expect(abs(enabledRow - enabledAlone) < Self.alphaTolerance, "\(enabledRow) against \(enabledAlone)")
        #expect(
            abs(disabledRow - disabledAlone) < Self.alphaTolerance,
            "the check in a disabled row \(disabledRow), the check disabled alone \(disabledAlone)")
    }

    // Disclosure does not exist on watchOS (its contract's platforms block).
    #if !os(watchOS)
        /// The chevron's look follows its group's state, whatever the label (the contracts' disabled). The references
        /// are the chevron after a text label: disabled alone, the label leaves it enabled and whole; in a disabled
        /// group it is dimmed once, by itself, at `opacity.disabled`, and as the chevron is one layer, that is the
        /// enabled chevron's alpha times `opacity.disabled`. A row disabled alone draws its chevron as the text label's;
        /// a disabled group's row as the disabled group's after the text: dimmed once, never by the row too.
        @Test("the chevron in a disabled row is drawn as after a text label: whole, or dimmed once in a disabled group")
        func disabledRowDimsTheChevronOnce() async throws {
            let width: CGFloat = 320
            // The cell's place at the row's end; after a text label it stands at the header's end, inside this too.
            let cellStart = width - CGFloat(ListRowMetrics.paddingHorizontal) - DisclosureMetrics.minimumHitSide - 1
            /// `name` says what the group's label is, for the draw's label.
            func chevron(_ name: String, groupDisabled: Bool = false, @ViewBuilder _ label: () -> some View)
                async throws -> Double
            {
                try await draw(
                    DisclosureGroup(isExpanded: .constant(false)) {
                        EmptyView()
                    } label: {
                        label()
                    }
                    .disclosureGroupStyle(.chevron)
                    .disabled(groupDisabled)
                    .frame(width: width),
                    label: "disabledRowDimsTheChevronOnce: the chevron of "
                        + (groupDisabled ? "a disabled group" : "a group") + " after \(name)"
                )
                .maxAlpha(fromX: cellStart)
            }
            let enabled = try await chevron("a pressable row") { ListRow(action: {}) { Text("Work") } }
            let textDisabled = try await chevron("a disabled text label") { Text("Work").disabled(true) }
            let groupAfterText = try await chevron("a text label", groupDisabled: true) { Text("Work") }
            let pressableDisabled = try await chevron("a disabled pressable row") {
                ListRow(action: {}) { Text("Work") }.disabled(true)
            }
            let staticDisabled = try await chevron("a disabled static row") { ListRow { Text("Work") }.disabled(true) }
            let groupDisabled = try await chevron("a pressable row", groupDisabled: true) {
                ListRow(action: {}) { Text("Work") }
            }
            print(
                String(
                    format: "MEASURE list-row: chevron alpha: enabled %.3f, after a disabled text label %.3f, a "
                        + "disabled group's after a text %.3f, in a disabled pressable row %.3f, in a disabled static "
                        + "row %.3f, a disabled group's row %.3f",
                    enabled, textDisabled, groupAfterText, pressableDisabled, staticDisabled, groupDisabled))
            #expect(enabled > 0.9, "no chevron drawn: \(enabled)")
            let dimmed = Double(Westron.Number.opacity.disabled)
            #expect(
                abs(groupAfterText - enabled * dimmed) < Self.alphaTolerance,
                "\(groupAfterText) against \(enabled) × \(dimmed)")
            for (name, alpha) in [("pressable", pressableDisabled), ("static", staticDisabled)] {
                #expect(
                    abs(alpha - textDisabled) < Self.alphaTolerance,
                    "a disabled \(name) row: \(alpha), after a disabled text label \(textDisabled)")
            }
            #expect(
                abs(groupDisabled - groupAfterText) < Self.alphaTolerance,
                "a disabled group's row: \(groupDisabled), a disabled group's after a text \(groupAfterText)")
        }
    #endif

    @Test("the highlight and the mark change in their motion tokens, which Reduce Motion keeps")
    func motion() {
        #expect(ListRowMotion.press == .press)
        #expect(ListRowMotion.highlight == .fade)
        #expect(ListRowMotion.mark == .fade)
    }

    // MARK: - Layout

    @Test("a row is at least size.target.minimum high, its whole frame the hit area")
    func minimumHeight() {
        let size = fittingSize(ListRow(action: {}) { Text("Inbox") }, in: CGSize(width: 320, height: 1000))
        #expect(size.height >= .size.target.minimum - 0.5, "\(size)")
        #expect(size.width == 320)
    }

    /// The width a row needs at its ideal size, at a text size.
    func idealWidth(level: Int, size: DynamicTypeSize = .large) -> CGFloat {
        fittingSize(
            ListRow(level: level) {
                Text("Inbox")
            } leading: {
                Color.clear.frame(width: 20, height: 20)
            }
            .fixedSize()
            .dynamicTypeSize(size)
        )
        .width
    }

    @Test("each level indents the row by container.indent, scaled with the text up to xxxLarge")
    func indent() {
        let step = idealWidth(level: 1) - idealWidth(level: 0)
        #expect(abs(step - CGFloat(ListRowMetrics.indent)) < 0.5, "\(step)")
        #expect(abs(idealWidth(level: 3) - idealWidth(level: 0) - 3 * step) < 0.5)
        // macOS has no Dynamic Type: its text, and so the indent, keeps one size.
        #if os(iOS)
            let largest = idealWidth(level: 1, size: .xxxLarge) - idealWidth(level: 0, size: .xxxLarge)
            #expect(largest > step + 0.5, "the indent scales with the text: \(largest) at xxxLarge, \(step) at large")
            for size in [DynamicTypeSize.accessibility1, .accessibility3, .accessibility5] {
                let capped = idealWidth(level: 1, size: size) - idealWidth(level: 0, size: size)
                #expect(abs(capped - largest) < 0.5, "the indent stops at xxxLarge: \(capped) at \(size)")
            }
            let small = idealWidth(level: 1, size: .xSmall) - idealWidth(level: 0, size: .xSmall)
            #expect(small < step - 0.5, "\(small) at xSmall")
        #endif
        // A negative level is the top level.
        #expect(idealWidth(level: -2) == idealWidth(level: 0))
    }

    @Test("the horizontal spacing stops at xxxLarge; the vertical spacing and the text grow on")
    func spacingStopsAtTheStructureLimit() throws {
        #if os(iOS)
            func words(_ size: DynamicTypeSize) throws -> CGRect {
                let probe = show(ListRow(action: {}) { Text("Inbox") }.frame(width: 320).dynamicTypeSize(size))
                return try #require(probe["words"])
            }
            let largest = try words(.xxxLarge)
            let accessibility = try words(.accessibility5)
            // The padding at the start is the same; the words' column is taller.
            #expect(abs(largest.minX - accessibility.minX) < 0.5, "\(largest) \(accessibility)")
            #expect(accessibility.height > largest.height + 10, "\(largest) \(accessibility)")
        #endif
        #expect(ListRowMetrics.structureLimit == .xxxLarge)
    }

    @Test("at accessibility5 a row at level 4 on a phone's width keeps a column for its words")
    func wordsColumnAtDepth() throws {
        #if os(iOS)
            var widths: [Int: CGFloat] = [:]
            for level in 1...4 {
                let probe = show(
                    ListRow(level: level, action: {}) {
                        Text("Groceries")
                    } leading: {
                        Icon(.folder)
                    }
                    .frame(width: 402)
                    .dynamicTypeSize(.accessibility5), width: 402, height: 900)
                widths[level] = try #require(probe["words"]).width
                let leading = try #require(probe["leading"])
                print("list-row: accessibility5, level \(level): words \(widths[level] ?? 0), leading \(leading.width)")
            }
            #expect((widths[4] ?? 0) > 100, "\(widths)")
            #expect((widths[1] ?? 0) > (widths[4] ?? 0))
        #endif
    }

    @Test("guides: one per ancestor level, under that level's slot, never closer than half the gap to the next level's")
    func guides() {
        let spacing = ListRowSpacing(indent: 24, padding: 12, gap: 12, trailingGap: 8)
        #expect(ListRowMetrics.guideCentres(level: 0, spacing: spacing, slotWidth: 20).isEmpty)
        #expect(ListRowMetrics.guideCentres(level: 3, spacing: spacing, slotWidth: 20) == [22, 46, 70])
        // A row's own slot starts where its level's guide would be centred, less half its width.
        #expect(ListRowMetrics.slotStart(level: 3, indent: 24, padding: 12) == 84)
        // A row without a leading slot draws them at each ancestor level's slot start.
        #expect(ListRowMetrics.guideCentres(level: 1, spacing: spacing, slotWidth: 0) == [12])
        // A slot wider than the indent allows: the guide stops half the gap before the next level's slot.
        #expect(ListRowMetrics.guideCentres(level: 2, spacing: spacing, slotWidth: 60) == [30, 54])
        #expect(ListRowMetrics.guideOffset(indent: 24, gap: 12, slotWidth: 60) == 18)
        #expect(ListRowMetrics.guides(level: 2, enabled: false, spacing: spacing, slotWidth: 20).isEmpty)
    }

    @Test("the drawn guides stand under the slot and clear of the row's own slot, in the size class's width")
    func guidesDrawn() throws {
        for compact in [false, true] {
            let probe = show(
                ListRow(level: 2) {
                    Text("Seeds")
                } leading: {
                    Color.clear.frame(width: 60, height: 20)
                }
                .frame(width: 320)
                #if os(iOS)
                    .environment(\.horizontalSizeClass, compact ? .compact : .regular)
                #endif
            )
            let first = try #require(probe["guide 0"])
            let second = try #require(probe["guide 1"])
            let leading = try #require(probe["leading"])
            #expect(probe["guide 2"] == nil)
            let spacing = ListRowSpacing.base
            // Each guide stands half the gap before the next level's slot, as the 60 pt slot is wider than the indent.
            #expect(abs(second.midX - (leading.minX - spacing.gap / 2)) < 0.5, "\(second) \(leading)")
            #expect(abs(second.midX - first.midX - spacing.indent) < 0.5)
            #if os(iOS)
                let width: CGFloat = compact ? .stroke.regular : .stroke.thin
            #else
                let width: CGFloat = .stroke.thin
            #endif
            #expect(abs(first.width - width) < 0.01, "\(first) compact \(compact)")
        }
        let off = show(ListRow(level: 2, guides: false) { Text("Seeds") }.frame(width: 320))
        #expect(off["guide 0"] == nil)
    }

    @Test("the leading slot stands on the title's first line, centred on it")
    func slotsOnTheFirstLine() throws {
        let frames = Frames()
        TextFieldStyleTests.show(
            ListRow {
                Text("Call the plumber about the kitchen tap that drips at night").recordingFrame("title", in: frames)
            } leading: {
                Icon(.folder).recordingFrame("leading", in: frames)
            }
            .frame(width: 200))
        let title = try #require(frames["title"])
        let leading = try #require(frames["leading"])
        let line = fittingSize(Text("Call").textRole(.body.regular)).height
        #expect(title.height > line * 1.5, "the title wraps: \(title)")
        #expect(abs(leading.midY - (title.minY + line / 2)) < 2.5, "\(leading) \(title) \(line)")
    }

    @Test("a row with a check at the start is as high as the check's hit area: 44 pt on iOS, 32 on macOS")
    func checkRowHeight() {
        let size = fittingSize(
            ListRow {
                Text("Call the plumber")
            } leading: {
                Toggle(isOn: .constant(false), accessibilityLabel: "Call the plumber").toggleStyle(.check)
            },
            in: CGSize(width: 320, height: 1000))
        #if os(macOS)
            #expect(abs(size.height - .size.control.m) < 0.5, "\(size)")
        #else
            #expect(abs(size.height - .size.target.minimum) < 0.5, "\(size)")
        #endif
    }

    /// A row's height at a text size, at a width of 320.
    func rowHeight(_ size: DynamicTypeSize = .large, @ViewBuilder _ row: () -> some View) -> CGFloat {
        fittingSize(row().dynamicTypeSize(size), in: CGSize(width: 320, height: 2000)).height
    }

    /// A static Chip, a list's tag.
    func tag() -> some View {
        Label("Home", icon: .hash).labelStyle(.chip)
    }

    /// At the default size and at the largest size below the accessibility ones, where the trailing slot still stands
    /// at the end (macOS has no Dynamic Type: both are the same there).
    @Test(
        "a slot at the end stands in the row's padding as one at the start does: a static Chip at the end grows no row",
        arguments: [DynamicTypeSize.large, .xxxLarge])
    func trailingSlotStandsInThePadding(size: DynamicTypeSize) {
        let plain = rowHeight(size) { ListRow(action: {}) { Text("Groceries") } }
        let chipEnd = rowHeight(size) {
            ListRow(action: {}) {
                Text("Groceries")
            } trailing: {
                tag()
            }
        }
        let chipStart = rowHeight(size) {
            ListRow(action: {}) {
                Text("Groceries")
            } leading: {
                tag()
            }
        }
        let iconEnd = rowHeight(size) {
            ListRow(action: {}) {
                Text("Groceries")
            } trailing: {
                Icon(.hash)
            }
        }
        let second = rowHeight(size) {
            ListRow(action: {}) {
                Text("Groceries")
            } subtitle: {
                Text("Due today")
            }
        }
        let secondChip = rowHeight(size) {
            ListRow(action: {}) {
                Text("Groceries")
            } subtitle: {
                Text("Due today")
            } trailing: {
                tag()
            }
        }
        let tall = 3 * plain
        let tallEnd = rowHeight(size) {
            ListRow(action: {}) {
                Text("Groceries")
            } trailing: {
                Color.clear.frame(width: 20, height: tall)
            }
        }
        print(
            "MEASURE list-row: heights at \(size): plain \(plain), static chip at the end \(chipEnd), at the start "
                + "\(chipStart), Icon at the end \(iconEnd), second line \(second), second line and chip \(secondChip), "
                + "a slot \(tall) high at the end \(tallEnd)")
        #expect(abs(chipEnd - plain) < 0.5, "a static Chip at the end grew the row: \(chipEnd), plain \(plain)")
        #expect(abs(chipEnd - chipStart) < 0.5, "the end and the start differ: \(chipEnd), \(chipStart)")
        #expect(abs(iconEnd - plain) < 0.5, "\(iconEnd), plain \(plain)")
        #expect(abs(secondChip - second) < 0.5, "\(secondChip), without the chip \(second)")
        // A slot really taller than the row still grows it.
        #expect(tallEnd >= tall - 0.5, "a slot \(tall) high at the end: the row is \(tallEnd)")
    }

    /// The lists screen's row (decisions/0014, the pilot's main composition): an IconTile at body text is 1.5 lines,
    /// shorter than the line and its padding, so it stands in the row's padding and the row is as high as the title
    /// alone: 28 pt on macOS and the 44 pt minimum on iOS at the default size.
    @Test("a row with an IconTile at the start is as high as the title alone: 28 pt on macOS, 44 on iOS")
    func iconTileRowHeight() {
        let plain = rowHeight { ListRow(action: {}) { Text("Inbox") } }
        let tile = rowHeight {
            ListRow(action: {}) {
                Text("Inbox")
            } leading: {
                IconTile(.tray)
            } trailing: {
                Text("12").textRole(.subheadline.regular)
            }
        }
        print("MEASURE list-row: an IconTile row \(tile), the title alone \(plain)")
        #expect(abs(tile - plain) < 0.5, "\(tile), plain \(plain)")
        #expect(abs(tile - .size.target.minimum) < 0.5, "\(tile)")
    }

    @Test("at the accessibility sizes the trailing slot moves under the text; at the others it stays on the first line")
    func trailingStacks() {
        #expect(!ListRowMetrics.stacksTrailing(.xxxLarge))
        #expect(ListRowMetrics.stacksTrailing(.accessibility1))
        #expect(ListRowMetrics.stacksTrailing(.accessibility5))
        func height(_ size: DynamicTypeSize, trailing: Bool) -> CGFloat {
            fittingSize(
                Group {
                    if trailing {
                        ListRow {
                            Text("Inbox")
                        } trailing: {
                            Text("12")
                        }
                    } else {
                        ListRow { Text("Inbox") }
                    }
                }
                .dynamicTypeSize(size), in: CGSize(width: 320, height: 2000)
            ).height
        }
        #expect(abs(height(.large, trailing: true) - height(.large, trailing: false)) < 0.5)
        #expect(height(.accessibility5, trailing: true) > height(.accessibility5, trailing: false) + 10)
    }

    @Test("right to left, the leading slot is at the right and the trailing slot and the chevron's cell at the left")
    func rightToLeft() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let frames = Frames()
            TextFieldStyleTests.show(
                ListRow(level: 1) {
                    Text("Inbox")
                } leading: {
                    Color.clear.frame(width: 20, height: 20).recordingFrame("leading", in: frames)
                } trailing: {
                    Color.clear.frame(width: 20, height: 20).recordingFrame("trailing", in: frames)
                }
                .listRowDisclosureCell { Color.clear.frame(width: 30, height: 30).recordingFrame("cell", in: frames) }
                .frame(width: 320)
                .environment(\.layoutDirection, direction))
            let leading = try #require(frames["leading"])
            let trailing = try #require(frames["trailing"])
            let cell = try #require(frames["cell"])
            let padding = CGFloat(ListRowMetrics.paddingHorizontal)
            let start = ListRowMetrics.slotStart(level: 1, indent: CGFloat(ListRowMetrics.indent), padding: padding)
            if direction == .leftToRight {
                #expect(abs(leading.minX - start) < 0.5, "\(leading)")
                #expect(leading.maxX < trailing.minX && trailing.maxX < cell.minX)
                #expect(abs(cell.maxX - (320 - padding)) < 0.5, "\(cell)")
            } else {
                #expect(abs(leading.maxX - (320 - start)) < 0.5, "\(leading)")
                #expect(leading.minX > trailing.maxX && trailing.minX > cell.maxX)
                #expect(abs(cell.minX - padding) < 0.5, "\(cell)")
            }
        }
    }

    // MARK: - The insertion mark

    @Test("the mark: over the edge it names, from its level's slot start to the row's trailing padding, centred on it")
    func insertionMark() throws {
        let spacing = ListRowSpacing.base
        for edge in ListRowInsertionEdge.allCases {
            for level in [0, 2] {
                let probe = show(
                    VStack(spacing: 0) {
                        ListRow(level: 1, action: {}) { Text("Garden") }
                            .listRowProbed("row")
                            .insertionMark(edge, level: level)
                        ListRow(level: 1, action: {}) { Text("Seeds") }.selected(true)
                    }
                    .frame(width: 320))
                let mark = try #require(probe["mark"], "\(edge) \(level)")
                let row = try #require(probe["row"])
                let start = ListRowMetrics.slotStart(level: level, indent: spacing.indent, padding: spacing.padding)
                #expect(abs(mark.minX - (row.minX + start)) < 0.5, "\(mark) \(row)")
                #expect(abs(mark.maxX - (row.maxX - spacing.padding)) < 0.5, "\(mark) \(row)")
                let line = edge == .top ? row.minY : row.maxY
                #expect(abs(mark.midY - line) < 0.5, "\(edge): \(mark) \(row)")
            }
        }
        #expect(show(ListRow(action: {}) { Text("Garden") }.insertionMark(nil).frame(width: 320))["mark"] == nil)
    }

    /// At an accessibility size the row's horizontal spacing stops at its xxxLarge width (D2), and the mark reads the
    /// same spacing: it starts where a row at its level starts its words and ends at the row's trailing padding, as
    /// that row lays them out at that size.
    @Test("at accessibility5 the mark lines up with a row at its level, as laid out at that size")
    func insertionMarkAtAnAccessibilitySize() throws {
        let size = DynamicTypeSize.accessibility5
        for edge in ListRowInsertionEdge.allCases {
            for level in [0, 2] {
                let reference = show(
                    ListRow(level: level, action: {}) { Text("Seeds") }.listRowProbed("row").frame(width: 320)
                        .dynamicTypeSize(size))
                let referenceRow = try #require(reference["row"])
                let words = try #require(reference["words"])
                let probe = show(
                    VStack(spacing: 0) {
                        ListRow(level: 1, action: {}) { Text("Garden") }
                            .listRowProbed("row")
                            .insertionMark(edge, level: level)
                        ListRow(level: 1, action: {}) { Text("Seeds") }.selected(true)
                    }
                    .frame(width: 320)
                    .dynamicTypeSize(size), height: 900)
                let mark = try #require(probe["mark"], "\(edge) \(level)")
                let row = try #require(probe["row"])
                #expect(
                    abs((mark.minX - row.minX) - (words.minX - referenceRow.minX)) < 0.5,
                    "\(edge) \(level): \(mark) \(row), words at \(words) in \(referenceRow)")
                #expect(
                    abs((row.maxX - mark.maxX) - (referenceRow.maxX - words.maxX)) < 0.5,
                    "\(edge) \(level): \(mark) \(row), words at \(words) in \(referenceRow)")
                let line = edge == .top ? row.minY : row.maxY
                #expect(abs(mark.midY - line) < 0.5, "\(edge): \(mark) \(row)")
                #if os(iOS)
                    // The spacing is the scaled one, not the tokens' own: wider than at the default size.
                    if level == 2 {
                        let base = ListRowMetrics.slotStart(
                            level: level, indent: ListRowSpacing.base.indent, padding: ListRowSpacing.base.padding)
                        #expect(mark.minX - row.minX > base + 0.5, "\(mark) \(row)")
                    }
                #endif
            }
        }
    }

    // MARK: - The Disclosure chevron's cell

    @Test("a view in the chevron's place stands after the trailing slot by container.trailingGap, inside the row")
    func disclosureCell() throws {
        let frames = Frames()
        TextFieldStyleTests.show(
            ListRow(action: {}) {
                Text("Work")
            } trailing: {
                Color.clear.frame(width: 20, height: 20).recordingFrame("trailing", in: frames)
            }
            .listRowDisclosureCell { Color.clear.frame(width: 30, height: 30).recordingFrame("cell", in: frames) }
            .frame(width: 320))
        let trailing = try #require(frames["trailing"])
        let cell = try #require(frames["cell"])
        #expect(abs(cell.minX - trailing.maxX - CGFloat(ListRowMetrics.trailingGap)) < 0.5, "\(trailing) \(cell)")
        #expect(abs(cell.maxX - (320 - CGFloat(ListRowMetrics.paddingHorizontal))) < 0.5, "\(cell)")
        // Without the cell, nothing is reserved: the trailing slot ends at the padding.
        let alone = Frames()
        TextFieldStyleTests.show(
            ListRow(action: {}) {
                Text("Work")
            } trailing: {
                Color.clear.frame(width: 20, height: 20).recordingFrame("trailing", in: alone)
            }
            .frame(width: 320))
        let end = try #require(alone["trailing"])
        #expect(abs(end.maxX - (320 - CGFloat(ListRowMetrics.paddingHorizontal))) < 0.5, "\(end)")
    }

    // Disclosure does not exist on watchOS (its contract's platforms block).
    #if !os(watchOS)
        @Test(
            "under .disclosureAlignsLeaves(), a leaf's empty cell puts its trailing slot in the branch's column, at every text size",
            arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility2])
        func leafLinesUpWithBranch(size: DynamicTypeSize) throws {
            let frames = Frames()
            TextFieldStyleTests.show(
                VStack(spacing: 0) {
                    DisclosureGroup(isExpanded: .constant(false)) {
                        EmptyView()
                    } label: {
                        ListRow(action: {}) {
                            Text("Work")
                        } trailing: {
                            Color.clear.frame(width: 20, height: 20).recordingFrame("branch", in: frames)
                        }
                    }
                    ListRow(action: {}) {
                        Text("Errands")
                    } trailing: {
                        Color.clear.frame(width: 20, height: 20).recordingFrame("leaf", in: frames)
                    }
                }
                .disclosureGroupStyle(.chevron)
                .disclosureAlignsLeaves()
                .dynamicTypeSize(size)
                .frame(width: 320))
            let branch = try #require(frames["branch"])
            let leaf = try #require(frames["leaf"])
            #expect(abs(branch.maxX - leaf.maxX) < 0.5, "\(size): \(branch) \(leaf)")
            // The cell is size.target.minimum across, after the capped trailing gap.
            #expect(branch.maxX < 320 - CGFloat.size.target.minimum, "\(size): \(branch)")
        }
    #endif

    @Test("without .disclosureAlignsLeaves(), a leaf reserves nothing")
    func leafReservesNothingByDefault() throws {
        let frames = Frames()
        TextFieldStyleTests.show(
            ListRow(action: {}) {
                Text("Errands")
            } trailing: {
                Text("7").recordingFrame("leaf", in: frames)
            }
            .frame(width: 320))
        let leaf = try #require(frames["leaf"])
        #expect(abs(leaf.maxX - (320 - CGFloat(ListRowMetrics.paddingHorizontal))) < 0.5, "\(leaf)")
    }

    @Test("the cell is the row's own: a row inside one of its slots draws none")
    func disclosureCellIsTheRows() {
        let cells = Counter()
        TextFieldStyleTests.show(
            ListRow {
                Text("Outer")
            } subtitle: {
                ListRow { Text("Inner") }
            }
            .listRowDisclosureCell {
                Color.clear.frame(width: 30, height: 30).onAppear { cells.value += 1 }
            }
            .frame(width: 320))
        #expect(cells.value == 1)
    }

    // MARK: - Accessibility

    @Test("the level is more content from level 1 on, counted from 1: a row at level 1 carries Level 2")
    func spokenLevel() {
        #expect(ListRowMetrics.spokenLevel(0) == nil)
        #expect(ListRowMetrics.spokenLevel(1) == 2)
        #expect(ListRowMetrics.spokenLevel(3) == 4)
        // The representation's words carry it: the pressable row's and the static row's.
        let parts = ListRowParts(
            title: Text("Today"), subtitle: EmptyView(), leading: EmptyView(), trailing: EmptyView())
        for words in [ListRowWords.button(action: {}, selected: false), .text(selected: false)] {
            let probe = show(ListRowContent(level: 1, guides: false, parts: parts, cell: nil, words: words))
            #expect(probe.marks == ["level 2"])
            let top = show(ListRowContent(level: 0, guides: false, parts: parts, cell: nil, words: words))
            #expect(top.marks.isEmpty)
        }
    }

    @Test("the catalog names the contract's states, and which form enters each")
    func catalogStates() {
        #expect(ListRowCatalogState.all.map(\.name) == ListRowState.allCases.map(\.rawValue))
        #expect(ListRowCatalogState.all.filter(\.isForced).map(\.name) == ["hover", "focus", "pressed"])
        #expect(
            ListRowCatalogState.all.filter { $0.isEntered(by: .static) }.map(\.name)
                == ["selected", "chosen", "disabled", "dropTarget"])
        #expect(ListRowCatalogState.all.filter(\.isChosen).map(\.name) == ["chosen"])
    }

    // MARK: - Sideways-scrolling trees and pinned trailing (decisions/0004)

    @Test("ListRowPinning clamps the pinned trailing cluster to the row's bounds and clear of the leading slot")
    func pinningMath() {
        // Outside a scroll view: no shift.
        let outside = ListRowPinning.resolve(
            rowWidth: 500, visibleInlineEnd: nil, leadingEnd: 60, trailingClusterWidth: 80)
        #expect(outside.shift == 0 && !outside.isPinned && outside.clusterStart == 420)

        // Narrower than viewport: no shift.
        let fits = ListRowPinning.resolve(
            rowWidth: 250, visibleInlineEnd: 350, leadingEnd: 60, trailingClusterWidth: 80)
        #expect(fits.shift == 0 && !fits.isPinned && fits.clusterStart == 170)

        // Wider than viewport at scroll offset 0: pinned to visibleInlineEnd.
        let start = ListRowPinning.resolve(
            rowWidth: 500, visibleInlineEnd: 320, leadingEnd: 60, trailingClusterWidth: 80)
        #expect(start.shift == 180 && start.isPinned && start.clusterStart == 240)

        // Scrolled right by 100 pt: tracks visibleInlineEnd.
        let scrolled = ListRowPinning.resolve(
            rowWidth: 500, visibleInlineEnd: 420, leadingEnd: 60, trailingClusterWidth: 80)
        #expect(scrolled.shift == 80 && scrolled.isPinned && scrolled.clusterStart == 340)

        // Scrolled all the way to the inline end: zero shift.
        let end = ListRowPinning.resolve(
            rowWidth: 500, visibleInlineEnd: 500, leadingEnd: 60, trailingClusterWidth: 80)
        #expect(end.shift == 0 && !end.isPinned && end.clusterStart == 420)

        // Very deep row: clamped so the cluster never overlaps the leading slot.
        let deep = ListRowPinning.resolve(
            rowWidth: 500, visibleInlineEnd: 320, leadingEnd: 300, trailingClusterWidth: 80)
        #expect(deep.shift == 120 && deep.isPinned && deep.clusterStart == 300)
    }

    @Test("listRowPinsTrailing widens a horizontal scroll view for deep branches and pins trailing at the viewport end")
    func pinsTrailingInHorizontalScrollView() throws {
        let frames = Frames()
        TextFieldStyleTests.show(
            ScrollView([.horizontal, .vertical]) {
                VStack(alignment: .leading, spacing: 0) {
                    ListRow(level: 0, action: {}) {
                        Text("Work")
                    } leading: {
                        Icon(.briefcase)
                    } trailing: {
                        Text("9").recordingFrame("shallowTrailing", in: frames)
                    }
                    .recordingFrame("shallowRow", in: frames)
                    ListRow(level: 6, action: {}) {
                        Text("A deeply nested project list with a very long title that overflows the viewport")
                    } leading: {
                        Icon(.folder)
                    } trailing: {
                        Text("14").recordingFrame("deepTrailing", in: frames)
                    }
                    .recordingFrame("deepRow", in: frames)
                }
                .listRowPinsTrailing()
            }
            .recordingFrame("viewport", in: frames)
            .frame(width: 280, height: 220))

        let viewport = try #require(frames["viewport"])
        let shallowRow = try #require(frames["shallowRow"])
        let deepRow = try #require(frames["deepRow"])
        let shallowTrailing = try #require(frames["shallowTrailing"])
        let deepTrailing = try #require(frames["deepTrailing"])
        // The deep row widens the scrollable content past the viewport, and the shallow sibling expands to match.
        #expect(deepRow.width > viewport.width + 80, "deep \(deepRow) viewport \(viewport)")
        #expect(abs(shallowRow.width - deepRow.width) < 1, "shallow \(shallowRow) deep \(deepRow)")
        // The shallow row's trailing slot stays pinned inside the visible viewport edge.
        let pad = CGFloat(ListRowMetrics.paddingHorizontal)
        #expect(
            abs(shallowTrailing.maxX - (viewport.maxX - pad)) < 1.5,
            "shallowTrailing \(shallowTrailing) viewport \(viewport)")
        // The deep row's trailing slot is pinned too (or clamped clear of its deep leading slot).
        #expect(deepTrailing.maxX < deepRow.maxX - 40, "deepTrailing \(deepTrailing) deepRow \(deepRow)")
    }

    @Test("listRowPinsTrailing mirrors cleanly right to left and falls back to the row's edge outside a scroll view")
    func pinsTrailingRTLAndOutsideScrollView() throws {
        // Right to left inside a horizontal scroll view: trailing pins at the visible left edge.
        let rtl = Frames()
        TextFieldStyleTests.show(
            ScrollView([.horizontal, .vertical]) {
                VStack(alignment: .leading, spacing: 0) {
                    ListRow(level: 0, action: {}) {
                        Text("Work")
                    } leading: {
                        Icon(.briefcase)
                    } trailing: {
                        Text("9").recordingFrame("trailing", in: rtl)
                    }
                    ListRow(level: 5, action: {}) {
                        Text("A deeply nested project list with a very long title that overflows the viewport")
                    } leading: {
                        Icon(.folder)
                    }
                }
                .listRowPinsTrailing()
            }
            .recordingFrame("viewport", in: rtl)
            .frame(width: 280, height: 200)
            .environment(\.layoutDirection, .rightToLeft))
        let viewport = try #require(rtl["viewport"])
        let trailing = try #require(rtl["trailing"])
        let pad = CGFloat(ListRowMetrics.paddingHorizontal)
        #expect(
            abs(trailing.minX - (viewport.minX + pad)) < 1.5,
            "RTL trailing \(trailing) viewport \(viewport)")

        // Outside a ScrollView: falls back to the row's trailing edge.
        let outside = Frames()
        TextFieldStyleTests.show(
            ListRow(action: {}) {
                Text("Work")
            } trailing: {
                Text("9").recordingFrame("trailing", in: outside)
            }
            .listRowPinsTrailing()
            .frame(width: 320))
        let outsideTrailing = try #require(outside["trailing"])
        #expect(abs(outsideTrailing.maxX - (320 - pad)) < 1.5, "\(outsideTrailing)")
    }

    @Test("ListRowPinning maps container scroll bounds across horizontal padding and computes analytical fade alpha")
    func pinningPaddingAndFadeMath() {
        // Container has 8 pt horizontal padding inside .listRowPinsTrailing() (container 816 pt, row 8...808).
        let ltrStart = ListRowPinning.visibleInlineEnd(
            containerVisibleMinX: 0, containerVisibleMaxX: 392, rowMinX: 8, rowWidth: 800,
            layoutDirection: .leftToRight)
        #expect(ltrStart == 384)
        let ltrMin = ListRowPinning.minVisibleInlineEnd(
            containerWidth: 816, viewportWidth: 392, rowMinX: 8, rowWidth: 800, layoutDirection: .leftToRight)
        #expect(ltrMin == 384)

        // RTL: initial scroll sits at physical right [424, 816] -> local visible minX = 416 -> inlineEnd = 800 - 416 = 384.
        let rtlStart = ListRowPinning.visibleInlineEnd(
            containerVisibleMinX: 424, containerVisibleMaxX: 816, rowMinX: 8, rowWidth: 800,
            layoutDirection: .rightToLeft)
        #expect(rtlStart == 384)
        let rtlMin = ListRowPinning.minVisibleInlineEnd(
            containerWidth: 816, viewportWidth: 392, rowMinX: 8, rowWidth: 800, layoutDirection: .rightToLeft)
        #expect(rtlMin == 384)

        // Non-overflowing container: minVisibleInlineEnd returns nil so no offscreen mask is attached.
        #expect(
            ListRowPinning.minVisibleInlineEnd(
                containerWidth: 320, viewportWidth: 392, rowMinX: 8, rowWidth: 304, layoutDirection: .leftToRight)
                == nil)

        // Analytical fade alpha matches ListRowPinnedMask linear ramp between clusterStart - fadeWidth and clusterStart.
        let pinned = ListRowPinning.resolve(
            rowWidth: 800, visibleInlineEnd: 384, leadingEnd: 60, trailingClusterWidth: 64)
        #expect(pinned.isPinned && pinned.clusterStart == 320)
        #expect(ListRowPinning.maskAlpha(at: 200, pinning: pinned, fadeWidth: 12) == 1)
        #expect(ListRowPinning.maskAlpha(at: 308, pinning: pinned, fadeWidth: 12) == 1)
        #expect(abs(ListRowPinning.maskAlpha(at: 314, pinning: pinned, fadeWidth: 12) - 0.5) < 0.001)
        #expect(ListRowPinning.maskAlpha(at: 320, pinning: pinned, fadeWidth: 12) == 0)
        #expect(ListRowPinning.maskAlpha(at: 400, pinning: pinned, fadeWidth: 12) == 0)

        let unpinned = ListRowPinning.resolve(
            rowWidth: 800, visibleInlineEnd: 800, leadingEnd: 60, trailingClusterWidth: 64)
        #expect(!unpinned.isPinned)
        #expect(ListRowPinning.maskAlpha(at: 780, pinning: unpinned, fadeWidth: 12) == 1)

        // Shallow rows ending before clusterStart - fadeWidth require no content mask; deep rows do.
        #expect(!ListRowPinning.needsContentMask(pinning: pinned, naturalContentEnd: 120, fadeWidth: 12))
        #expect(!ListRowPinning.needsContentMask(pinning: pinned, naturalContentEnd: 308, fadeWidth: 12))
        #expect(ListRowPinning.needsContentMask(pinning: pinned, naturalContentEnd: 312, fadeWidth: 12))
        #expect(!ListRowPinning.needsContentMask(pinning: unpinned, naturalContentEnd: 600, fadeWidth: 12))

        // ListRowPinContext tracks hasEnclosingScrollView and keeps viewportWidth stable across jitter.
        let context = ListRowPinContext()
        #expect(context.hasEnclosingScrollView == nil)
        context.update(visibleMinX: 0, visibleMaxX: 392, viewportWidth: 392, containerWidth: 816)
        #expect(
            context.hasEnclosingScrollView == true && context.visibleMinX == 0 && context.visibleMaxX == 392
                && context.viewportWidth == 392)
        context.update(visibleMinX: 40, visibleMaxX: 432, viewportWidth: 392.001, containerWidth: 816)
        #expect(context.visibleMinX == 40 && context.visibleMaxX == 432 && context.viewportWidth == 392)
        context.update(visibleMinX: nil, visibleMaxX: nil, viewportWidth: nil, containerWidth: 816)
        #expect(context.hasEnclosingScrollView == false)

        // Pixel-snapped Canvas guide rects in LTR and RTL.
        let canvasSize = CGSize(width: 320, height: 44)
        let ltrGuide = ListRowPinning.guideRect(
            centre: 22, lineWidth: 1, canvasSize: canvasSize, layoutDirection: .leftToRight, displayScale: 2)
        #expect(ltrGuide == CGRect(x: 21.5, y: 0, width: 1, height: 44))
        let rtlGuide = ListRowPinning.guideRect(
            centre: 22, lineWidth: 1, canvasSize: canvasSize, layoutDirection: .rightToLeft, displayScale: 2)
        #expect(rtlGuide == CGRect(x: 297.5, y: 0, width: 1, height: 44))
        // Fractional pixel coordinates snap to displayScale pixel boundaries.
        let snapped3x = ListRowPinning.guideRect(
            centre: 22, lineWidth: 1, canvasSize: canvasSize, layoutDirection: .leftToRight, displayScale: 3)
        #expect(abs((snapped3x.minX * 3) - (snapped3x.minX * 3).rounded()) < 0.0001)
        #expect(abs(snapped3x.width - 1) < 0.0001)

        // Accessibility scrolling width trims the words element strictly before the shifted Disclosure cell.
        #expect(
            ListRowPinning.accessibilityScrollingWidth(rowWidth: 800, trailingClusterWidth: 64, shift: 180) == 556)
        #expect(
            ListRowPinning.accessibilityScrollingWidth(rowWidth: 800, trailingClusterWidth: 64, shift: 900) == 0)
    }

    @Test(
        "listRowPinsTrailing placed outside ScrollView falls back cleanly and pins trailing across horizontal scroll"
    )
    func pinsTrailingOutsideScrollViewFallback() throws {
        let frames = Frames()
        let perf = ListRowPerfProbe()
        let viewportWidth: CGFloat = 360
        let viewportHeight: CGFloat = 240
        let pad = CGFloat(ListRowMetrics.paddingHorizontal)

        // Placed OUTSIDE ScrollView (valid cascading environment placement per contract).
        let tree = ScrollView([.horizontal, .vertical]) {
            VStack(alignment: .leading, spacing: 0) {
                ListRow(level: 0, action: {}) {
                    Text("Work")
                } leading: {
                    Icon(.briefcase)
                } trailing: {
                    Text("9").recordingFrame("shallowTrailing", in: frames)
                }
                .recordingFrame("shallowRow", in: frames)
                ListRow(level: 6, action: {}) {
                    Text("A deeply nested project list with a very long title that overflows the viewport")
                } leading: {
                    Icon(.folder)
                } trailing: {
                    Text("14").recordingFrame("deepTrailing", in: frames)
                }
            }
        }
        .listRowPinsTrailing()
        .recordingFrame("viewport", in: frames)
        .environment(\.listRowPerfProbe, perf)
        .frame(width: viewportWidth, height: viewportHeight, alignment: .topLeading)

        #if canImport(AppKit)
            func findScrollView(in view: NSView) -> NSScrollView? {
                if let scroll = view as? NSScrollView { return scroll }
                for subview in view.subviews {
                    if let found = findScrollView(in: subview) { return found }
                }
                return nil
            }
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: viewportWidth, height: viewportHeight), styleMask: [.titled],
                backing: .buffered, defer: false)
            let hosting = NSHostingView(rootView: tree)
            window.contentView = hosting
            window.orderFront(nil)
            defer { window.orderOut(nil) }
            func pump(_ passes: Int = 1) {
                for _ in 0..<passes {
                    window.contentView?.layoutSubtreeIfNeeded()
                    RunLoop.main.run(until: Date().addingTimeInterval(0.02))
                }
            }
            pump(6)
            let scrollView = try #require(findScrollView(in: hosting))
            let maxScrollX = max(0, (scrollView.documentView?.bounds.width ?? 0) - scrollView.contentView.bounds.width)
            func scrollTo(_ x: CGFloat) {
                let clipView = scrollView.contentView
                clipView.scroll(to: NSPoint(x: x, y: clipView.bounds.origin.y))
                scrollView.reflectScrolledClipView(clipView)
                pump(2)
            }
        #else
            func findScrollView(in view: UIView) -> UIScrollView? {
                if let scroll = view as? UIScrollView { return scroll }
                for subview in view.subviews {
                    if let found = findScrollView(in: subview) { return found }
                }
                return nil
            }
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: viewportWidth, height: viewportHeight))
            let controller = UIHostingController(rootView: tree)
            window.rootViewController = controller
            window.isHidden = false
            defer { window.isHidden = true }
            func pump(_ passes: Int = 1) {
                for _ in 0..<passes {
                    window.layoutIfNeeded()
                    RunLoop.main.run(until: Date().addingTimeInterval(0.02))
                }
            }
            pump(6)
            let scrollView = try #require(findScrollView(in: controller.view))
            let maxScrollX = max(0, scrollView.contentSize.width - scrollView.bounds.width)
            func scrollTo(_ x: CGFloat) {
                scrollView.setContentOffset(CGPoint(x: x, y: scrollView.contentOffset.y), animated: false)
                scrollView.layoutIfNeeded()
                pump(2)
            }
        #endif

        #expect(maxScrollX > 80, "expected overflow: maxScrollX \(maxScrollX)")
        let viewport = try #require(frames["viewport"])
        let startTrailing = try #require(frames["shallowTrailing"])
        #expect(
            abs(startTrailing.maxX - (viewport.maxX - pad)) < 1.5,
            "start fallback trailing \(startTrailing) viewport \(viewport)")

        perf.reset()
        scrollTo(maxScrollX / 2)
        let midTrailing = try #require(frames["shallowTrailing"])
        #expect(
            abs(midTrailing.maxX - (viewport.maxX - pad)) < 1.5,
            "mid fallback trailing \(midTrailing) viewport \(viewport)")
        scrollTo(maxScrollX)
        let endTrailing = try #require(frames["shallowTrailing"])
        #expect(
            abs(endTrailing.maxX - (viewport.maxX - pad)) < 1.5,
            "end fallback trailing \(endTrailing) viewport \(viewport)")
        #expect(perf.bodyEvaluations == 0 && perf.pinnedLayoutSizeThatFits == 0)
    }

    @Test(
        "pinned accessibility representation trims words strictly clear of the shifted Disclosure cell in LTR and RTL"
    )
    func pinnedAccessibilityFramesDoNotOverlap() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let context = ListRowPinContext()
            // Row is 600 pt wide inside a 320 pt viewport (shift = 280 pt).
            if direction == .leftToRight {
                context.update(visibleMinX: 0, visibleMaxX: 320, viewportWidth: 320, containerWidth: 600)
            } else {
                context.update(visibleMinX: 280, visibleMaxX: 600, viewportWidth: 320, containerWidth: 600)
            }
            let shared = ListRowSharedPinMetrics()
            shared.updateRowSpan(ListRowHorizontalSpan(minX: 0, width: 600))
            shared.updateLeadingWidth(20)
            shared.updateDrawnTrailingClusterWidth(64)

            let parts = ListRowParts(
                title: Text("A long branch title that extends past the viewport"),
                subtitle: EmptyView(),
                leading: Color.clear.frame(width: 20, height: 20),
                trailing: Text("9"))
            let probe = show(
                ListRowContent(
                    level: 1, guides: false, parts: parts,
                    cell: AnyView(Color.clear.frame(width: 44, height: 44)),
                    words: .button(action: {}, selected: false),
                    sharedPinMetrics: shared
                )
                .listRowProbed("row")
                .environment(\.listRowPinsTrailing, true)
                .environment(\.listRowPinContext, context)
                .environment(\.layoutDirection, direction)
                .frame(width: 600),
                width: 600, height: 120)

            let row = try #require(probe["row"], "\(direction): missing row")
            let words = try #require(probe["words"], "\(direction): missing words")
            let cell = try #require(probe["cell"], "\(direction): missing cell")
            if direction == .leftToRight {
                #expect(
                    words.maxX <= cell.minX + 0.5,
                    "LTR overlap: words \(words) cell \(cell)")
                #expect(
                    abs(cell.maxX - (row.minX + 320 - CGFloat(ListRowMetrics.paddingHorizontal))) < 1.5,
                    "LTR cell not pinned: \(cell) row \(row)")
            } else {
                #expect(
                    words.minX >= cell.maxX - 0.5,
                    "RTL overlap: words \(words) cell \(cell)")
                #expect(
                    abs(cell.minX - (row.minX + 280 + CGFloat(ListRowMetrics.paddingHorizontal))) < 1.5,
                    "RTL cell not pinned: \(cell) row \(row)")
            }
        }
    }

    @Test(
        "scrolling a 13-level pinned-trailing tree performs zero ListRowBody or ListRowPinnedRowLayout relayouts and keeps every trailing slot pinned across horizontal padding"
    )
    func pinsTrailingScrollDoesNotRelayoutRows() throws {
        let perf = ListRowPerfProbe()
        let frames = Frames()
        let viewportWidth: CGFloat = 420
        let viewportHeight: CGFloat = 760
        let horizontalPad = CGFloat.space100
        let pad = CGFloat(ListRowMetrics.paddingHorizontal)
        let levels = Array(0...12)

        let tree = ScrollView([.horizontal, .vertical]) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(levels, id: \.self) { level in
                    ListRow(level: level, action: {}) {
                        if level == 12 {
                            Text(
                                "Level 12 deeply nested project list with a very long title that widens the scroll view"
                            )
                        } else {
                            Text("Level \(level)")
                        }
                    } leading: {
                        Icon(.folder)
                    } trailing: {
                        Text("\(level)").recordingFrame("trailing-\(level)", in: frames)
                    }
                    .recordingFrame("row-\(level)", in: frames)
                }
            }
            .padding(.horizontal, horizontalPad)
            .listRowPinsTrailing()
        }
        .recordingFrame("viewport", in: frames)
        .environment(\.listRowPerfProbe, perf)
        .frame(width: viewportWidth, height: viewportHeight, alignment: .topLeading)

        #if canImport(AppKit)
            func findScrollView(in view: NSView) -> NSScrollView? {
                if let scroll = view as? NSScrollView { return scroll }
                for subview in view.subviews {
                    if let found = findScrollView(in: subview) { return found }
                }
                return nil
            }
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: viewportWidth, height: viewportHeight), styleMask: [.titled],
                backing: .buffered, defer: false)
            let hosting = NSHostingView(rootView: tree)
            window.contentView = hosting
            window.orderFront(nil)
            defer { window.orderOut(nil) }
            func pump(_ passes: Int = 1) {
                for _ in 0..<passes {
                    window.contentView?.layoutSubtreeIfNeeded()
                    RunLoop.main.run(until: Date().addingTimeInterval(0.02))
                }
            }
            pump(5)
            let scrollView = try #require(findScrollView(in: hosting), "expected NSScrollView backing ScrollView")
            let documentWidth = scrollView.documentView?.bounds.width ?? 0
            let maxScrollX = max(0, documentWidth - scrollView.contentView.bounds.width)
            func scrollTo(_ x: CGFloat) {
                let clipView = scrollView.contentView
                clipView.scroll(to: NSPoint(x: x, y: clipView.bounds.origin.y))
                scrollView.reflectScrolledClipView(clipView)
                pump(2)
            }
        #else
            func findScrollView(in view: UIView) -> UIScrollView? {
                if let scroll = view as? UIScrollView { return scroll }
                for subview in view.subviews {
                    if let found = findScrollView(in: subview) { return found }
                }
                return nil
            }
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: viewportWidth, height: viewportHeight))
            let controller = UIHostingController(rootView: tree)
            window.rootViewController = controller
            window.isHidden = false
            defer { window.isHidden = true }
            func pump(_ passes: Int = 1) {
                for _ in 0..<passes {
                    window.layoutIfNeeded()
                    RunLoop.main.run(until: Date().addingTimeInterval(0.02))
                }
            }
            pump(5)
            let scrollView = try #require(
                findScrollView(in: controller.view), "expected UIScrollView backing ScrollView")
            let maxScrollX = max(0, scrollView.contentSize.width - scrollView.bounds.width)
            func scrollTo(_ x: CGFloat) {
                scrollView.setContentOffset(CGPoint(x: x, y: scrollView.contentOffset.y), animated: false)
                scrollView.layoutIfNeeded()
                pump(2)
            }
        #endif

        #expect(maxScrollX > 100, "deep tree did not overflow horizontally: maxScrollX \(maxScrollX)")
        #expect(perf.bodyEvaluations > 0 && perf.pinnedLayoutSizeThatFits > 0)

        let viewport = try #require(frames["viewport"])
        let startRow0MinX = try #require(frames["row-0"]).minX
        // Verify start offset pinning before scrolling.
        for level in levels {
            let trailing = try #require(frames["trailing-\(level)"], "missing start trailing-\(level)")
            #expect(
                abs(trailing.maxX - (viewport.maxX - pad)) < 1.5,
                "start level \(level): trailing \(trailing) viewport \(viewport)")
        }

        // Reset counters after warm-up and scroll across 20 horizontal steps.
        perf.reset()
        let steps = 20
        for step in 1...steps {
            let targetX = maxScrollX * CGFloat(step) / CGFloat(steps)
            scrollTo(targetX)
            if step == steps / 2 {
                let midRow0MinX = try #require(frames["row-0"]).minX
                #expect(
                    abs((startRow0MinX - midRow0MinX) - targetX) < 2,
                    "scroll did not advance at mid step: start \(startRow0MinX), mid \(midRow0MinX), target \(targetX)")
                for level in levels {
                    let trailing = try #require(frames["trailing-\(level)"], "missing mid trailing-\(level)")
                    #expect(
                        abs(trailing.maxX - (viewport.maxX - pad)) < 1.5,
                        "mid level \(level): trailing \(trailing) viewport \(viewport)")
                }
            } else if step == steps {
                let endRow0MinX = try #require(frames["row-0"]).minX
                #expect(
                    abs((startRow0MinX - endRow0MinX) - maxScrollX) < 2,
                    "scroll did not reach end: start \(startRow0MinX), end \(endRow0MinX), maxScrollX \(maxScrollX)")
                for level in levels {
                    let trailing = try #require(frames["trailing-\(level)"], "missing end trailing-\(level)")
                    #expect(
                        abs(trailing.maxX - (viewport.maxX - horizontalPad - pad)) < 1.5,
                        "end level \(level): trailing \(trailing) viewport \(viewport)")
                }
            }
        }

        #expect(
            perf.bodyEvaluations == 0,
            "horizontal scroll re-evaluated ListRowBody \(perf.bodyEvaluations) times")
        #expect(
            perf.pinnedLayoutSizeThatFits == 0,
            "horizontal scroll re-ran ListRowPinnedRowLayout.sizeThatFits \(perf.pinnedLayoutSizeThatFits) times")
    }

    // MARK: - Inline field exit transition (decisions/0005)

    @Test(
        "ListRowDepartingFieldMetrics computes inline insets, clamps pinned trailing shift, and clamps height to max(size.control.m, wordsHeight)"
    )
    func departingFieldMetrics() {
        let withoutLeading = ListRowDepartingFieldMetrics.resolve(
            slotStart: 12, leadingWidth: nil, gap: 12, wordsHeight: 22, trailingPadding: 12, controlHeight: 36)
        #expect(withoutLeading == ListRowDepartingFieldMetrics(leadingInset: 12, trailingInset: 12, height: 36))

        let withLeading = ListRowDepartingFieldMetrics.resolve(
            slotStart: 36, leadingWidth: 28, gap: 12, wordsHeight: 22, trailingPadding: 12, controlHeight: 36)
        #expect(withLeading == ListRowDepartingFieldMetrics(leadingInset: 76, trailingInset: 12, height: 36))

        let accessibilityHeight = ListRowDepartingFieldMetrics.resolve(
            slotStart: 36, leadingWidth: 28, gap: 12, wordsHeight: 65, trailingPadding: 12, controlHeight: 36)
        #expect(accessibilityHeight == ListRowDepartingFieldMetrics(leadingInset: 76, trailingInset: 12, height: 65))

        let pinnedShift = ListRowDepartingFieldMetrics.resolve(
            slotStart: 36, leadingWidth: 28, gap: 12, wordsHeight: 22, trailingPadding: 12, trailingShift: 180,
            rowWidth: 500, controlHeight: 36)
        #expect(pinnedShift == ListRowDepartingFieldMetrics(leadingInset: 76, trailingInset: 192, height: 36))

        let clampedShift = ListRowDepartingFieldMetrics.resolve(
            slotStart: 280, leadingWidth: 28, gap: 12, wordsHeight: 22, trailingPadding: 12, trailingShift: 220,
            rowWidth: 500, controlHeight: 36)
        #expect(clampedShift == ListRowDepartingFieldMetrics(leadingInset: 320, trailingInset: 180, height: 36))
    }

    @Test(
        "listRowAnimatesFromField defaults to false, cascades, mounts the departing capsule past leading, and leaves resting rows untouched"
    )
    func animatesFromFieldEnvironmentAndLayout() throws {
        #expect(!EnvironmentValues().listRowAnimatesFromField)
        let values = ListRowBoolBox()
        TextFieldStyleTests.show(
            VStack {
                ListRowAnimatesFromFieldReader { values.recorded.append($0) }
                ListRowAnimatesFromFieldReader { values.recorded.append($0) }
                    .listRowAnimatesFromField(false)
            }
            .listRowAnimatesFromField()
        )
        #expect(values.recorded.contains(true))
        #expect(values.recorded.contains(false))

        // Resting rows and rows explicitly opting out never mount the departing field capsule.
        let resting = show(
            ListRow(level: 1, action: {}) {
                Text("Groceries")
            } leading: {
                Icon(.folder)
            } trailing: {
                Text("4")
            }
            .listRowProbed("row")
            .frame(width: 320))
        #expect(resting["departingField"] == nil)

        let optedOut = show(
            ListRow(level: 1, action: {}) {
                Text("Groceries")
            } leading: {
                Icon(.folder)
            } trailing: {
                Text("4")
            }
            .listRowAnimatesFromField(false)
            .listRowAnimatesFromField(true)
            .frame(width: 320))
        #expect(optedOut["departingField"] == nil)

        // Live animated rows (LTR and RTL, pressable and static) mount the departing capsule past leading and keep
        // resting row geometry.
        let pad = CGFloat(ListRowMetrics.paddingHorizontal)
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let animated = show(
                ListRow(level: 1, action: {}) {
                    Text("Groceries")
                } leading: {
                    Icon(.folder)
                } trailing: {
                    Text("4")
                }
                .listRowAnimatesFromField(true)
                .listRowProbed("row")
                .frame(width: 320)
                .environment(\.layoutDirection, direction))
            let row = try #require(animated["row"])
            let leading = try #require(animated["leading"])
            #expect(abs(row.width - 320) < 0.5, "\(direction): \(row)")
            #if !os(watchOS)
                let departing = try #require(animated["departingField"], "\(direction)")
                #expect(departing.height >= CGFloat.size.control.m - 0.5, "\(direction): \(departing)")
                if direction == .leftToRight {
                    #expect(departing.minX >= leading.maxX - 0.5, "\(departing) vs leading \(leading)")
                    #expect(abs(departing.maxX - (row.maxX - pad)) < 1, "\(departing) vs row \(row)")
                } else {
                    #expect(departing.maxX <= leading.minX + 0.5, "\(departing) vs leading \(leading)")
                    #expect(abs(departing.minX - (row.minX + pad)) < 1, "\(departing) vs row \(row)")
                }
            #else
                #expect(animated["departingField"] == nil)
            #endif
        }

        // Static row with animatesFromField mounts the departing capsule too, and settles with the same row width.
        let staticAnimated = show(
            ListRow(level: 1) {
                Text("Groceries")
            } leading: {
                Icon(.folder)
            }
            .listRowAnimatesFromField(true)
            .listRowProbed("row")
            .frame(width: 320))
        #expect(abs(try #require(staticAnimated["row"]).width - 320) < 0.5)
        #if !os(watchOS)
            #expect(staticAnimated["departingField"] != nil)
        #endif

        // Accessibility representation leaves animatesFromField off even when the ancestor environment sets it true.
        let parts = ListRowParts(
            title: Text("Groceries"), subtitle: EmptyView(), leading: Icon(.folder), trailing: Text("4"))
        let representation = show(
            ListRowContent(
                level: 1, guides: false, parts: parts, cell: nil,
                words: .button(action: {}, selected: false)
            )
            .listRowAnimatesFromField(true)
            .frame(width: 320))
        #expect(representation["departingField"] == nil)

        #if os(iOS)
            let tall = show(
                ListRow(level: 0, action: {}) {
                    Text("Groceries")
                }
                .listRowAnimatesFromField(true)
                .frame(width: 320)
                .dynamicTypeSize(.accessibility5), height: 900)
            let tallDeparting = try #require(tall["departingField"])
            #expect(tallDeparting.height > CGFloat.size.control.m + 10, "\(tallDeparting)")
        #endif

        let pinnedAnimated = show(
            ListRow(level: 1, action: {}) {
                Text("Groceries")
            } leading: {
                Icon(.folder)
            } trailing: {
                Text("4")
            }
            .listRowPinsTrailing()
            .listRowAnimatesFromField(true)
            .listRowProbed("row")
            .frame(width: 320))
        let pinnedRow = try #require(pinnedAnimated["row"])
        #expect(pinnedRow.width >= 320 - 0.5)
        #if !os(watchOS)
            let pinnedDeparting = try #require(pinnedAnimated["departingField"])
            let pinnedLeading = try #require(pinnedAnimated["leading"])
            #expect(pinnedDeparting.minX >= pinnedLeading.maxX - 0.5, "\(pinnedDeparting) vs \(pinnedLeading)")
        #endif
    }

    // MARK: - Navigation rows (decisions/0006)

    @Test("listRowNavigation resolves resting title to body.medium and keeps body.strong when selected")
    func navigationTokens() {
        for form in ListRowForm.allCases {
            #expect(ListRowTokens(form: form, states: [], navigation: false).titleFont == .body.regular)
            #expect(ListRowTokens(form: form, states: [], navigation: true).titleFont == .body.medium)
            #expect(ListRowTokens(form: form, states: [.hover], navigation: true).titleFont == .body.medium)
            #expect(ListRowTokens(form: form, states: [.selected], navigation: true).titleFont == .body.strong)
            #expect(
                ListRowTokens(form: form, states: [.selected, .pressed], navigation: true).titleFont == .body.strong)
        }
    }

    @Test(
        "ListRowMetrics.effectivePaddingVertical adds space.100 on iOS navigation rows and absorbs positive curtain padding"
    )
    func navigationVerticalPaddingCalculation() {
        let base = CGFloat(ListRowMetrics.paddingVertical)
        let extra = CGFloat(ListRowMetrics.navigationExtraPaddingVertical)
        #expect(extra == .space100)
        // Touch navigation row adds space.100; non-touch (macOS/watchOS) keeps base.
        #expect(
            ListRowMetrics.effectivePaddingVertical(
                base: base, navigation: true, navigationExtra: extra, curtainExtra: 0,
                appliesTouchNavigationPadding: true) == base + extra)
        #expect(
            ListRowMetrics.effectivePaddingVertical(
                base: base, navigation: false, navigationExtra: extra, curtainExtra: 0,
                appliesTouchNavigationPadding: true) == base)
        #expect(
            ListRowMetrics.effectivePaddingVertical(
                base: base, navigation: true, navigationExtra: extra, curtainExtra: 0,
                appliesTouchNavigationPadding: false) == base)
        // Curtain overshoot adds positive extra padding on every OS and ignores negative values.
        #expect(
            ListRowMetrics.effectivePaddingVertical(
                base: base, navigation: true, navigationExtra: extra, curtainExtra: 4,
                appliesTouchNavigationPadding: true) == base + extra + 4)
        #expect(
            ListRowMetrics.effectivePaddingVertical(
                base: base, navigation: true, navigationExtra: extra, curtainExtra: 4,
                appliesTouchNavigationPadding: false) == base + 4)
        #expect(
            ListRowMetrics.effectivePaddingVertical(
                base: base, navigation: false, navigationExtra: extra, curtainExtra: -3,
                appliesTouchNavigationPadding: true) == base)
    }

    @Test("listRowNavigation defaults to false, cascades with false opt-out, and sizes touch rows taller on iOS")
    func navigationEnvironmentAndLayout() {
        #expect(!EnvironmentValues().listRowNavigation)
        #expect(EnvironmentValues().listRowCurtainExtraVerticalPadding == 0)
        let values = ListRowBoolBox()
        TextFieldStyleTests.show(
            VStack {
                ListRowNavigationReader { values.recorded.append($0) }
                ListRowNavigationReader { values.recorded.append($0) }
                    .listRowNavigation(false)
            }
            .listRowNavigation()
        )
        #expect(values.recorded.contains(true))
        #expect(values.recorded.contains(false))

        let plainHeight = rowHeight { ListRow(action: {}) { Text("Inbox") } }
        let navHeight = rowHeight { ListRow(action: {}) { Text("Inbox") }.listRowNavigation() }
        #if os(iOS)
            #expect(navHeight > plainHeight + 2, "touch navigation row \(navHeight) vs plain \(plainHeight)")
        #else
            #expect(abs(navHeight - plainHeight) < 0.5, "non-touch navigation row \(navHeight) vs plain \(plainHeight)")
        #endif
    }

    // MARK: - Inserted-row entry transition (decisions/0007)

    @Test(
        "ListRowInsertionMetrics computes normal motion unfold, overshoot opacity clamping, Reduce Motion full height, and fallback settle duration"
    )
    func insertionMetrics() {
        #expect(ListRowInsertionMetrics.revealAnimation(reduceMotion: false) == .enter)
        #expect(ListRowInsertionMetrics.revealAnimation(reduceMotion: true) == .fade)
        #expect(
            ListRowInsertionMetrics.fallbackSettleDuration(reduceMotion: false)
                == Westron.Transition.enter.duration + Westron.Transition.reveal.duration)
        #expect(ListRowInsertionMetrics.fallbackSettleDuration(reduceMotion: true) == Westron.Transition.fade.duration)

        // Opacity clamps both negative undershoot and spring overshoot above 1.
        #expect(ListRowInsertionMetrics.opacity(progress: -0.25) == 0)
        #expect(ListRowInsertionMetrics.opacity(progress: 0) == 0)
        #expect(abs(ListRowInsertionMetrics.opacity(progress: 0.5) - 0.5) < 0.0001)
        #expect(ListRowInsertionMetrics.opacity(progress: 1) == 1)
        #expect(ListRowInsertionMetrics.opacity(progress: 1.15) == 1)

        // Normal motion unfolds 0 -> naturalHeight (preserving spring overshoot while clamping negative inputs).
        #expect(ListRowInsertionMetrics.revealedHeight(naturalHeight: 48, progress: 0, reduceMotion: false) == 0)
        #expect(ListRowInsertionMetrics.revealedHeight(naturalHeight: 48, progress: 0.5, reduceMotion: false) == 24)
        #expect(ListRowInsertionMetrics.revealedHeight(naturalHeight: 48, progress: 1, reduceMotion: false) == 48)
        #expect(
            abs(ListRowInsertionMetrics.revealedHeight(naturalHeight: 48, progress: 1.1, reduceMotion: false) - 52.8)
                < 0.01)
        #expect(ListRowInsertionMetrics.revealedHeight(naturalHeight: 48, progress: -0.1, reduceMotion: false) == 0)
        #expect(ListRowInsertionMetrics.revealedHeight(naturalHeight: -12, progress: 0.5, reduceMotion: false) == 0)

        // Reduce Motion keeps full natural height immediately at every progress value.
        #expect(ListRowInsertionMetrics.revealedHeight(naturalHeight: 48, progress: 0, reduceMotion: true) == 48)
        #expect(ListRowInsertionMetrics.revealedHeight(naturalHeight: 48, progress: 0.5, reduceMotion: true) == 48)
        #expect(ListRowInsertionMetrics.revealedHeight(naturalHeight: 48, progress: 1.15, reduceMotion: true) == 48)
        #expect(ListRowInsertionMetrics.revealedHeight(naturalHeight: -12, progress: 0.5, reduceMotion: true) == 0)
    }

    @Test(
        "ListRowInsertionClipShape clips vertically with horizontal space.800 bleed while active and expands on all sides once settled"
    )
    func insertionClipShape() {
        let rect = CGRect(x: 10, y: 20, width: 300, height: 24)
        let bleed = CGFloat.space800

        let active = ListRowInsertionClipShape(clipsVertically: true, bleed: bleed).path(in: rect).boundingRect
        #expect(abs(active.minX - (rect.minX - bleed)) < 0.01, "\(active)")
        #expect(abs(active.width - (rect.width + bleed * 2)) < 0.01, "\(active)")
        #expect(abs(active.minY - rect.minY) < 0.01, "\(active)")
        #expect(abs(active.height - rect.height) < 0.01, "\(active)")

        let settled = ListRowInsertionClipShape(clipsVertically: false, bleed: bleed).path(in: rect).boundingRect
        #expect(abs(settled.minX - (rect.minX - bleed)) < 0.01, "\(settled)")
        #expect(abs(settled.minY - (rect.minY - bleed)) < 0.01, "\(settled)")
        #expect(abs(settled.width - (rect.width + bleed * 2)) < 0.01, "\(settled)")
        #expect(abs(settled.height - (rect.height + bleed * 2)) < 0.01, "\(settled)")
    }

    @Test(
        "listRowAnimatesInsertion passes resting geometry straight through when false, unfolds from 0 while preserving child natural height, and snaps settled when cleared"
    )
    func animatesInsertionLayoutAndLifecycle() throws {
        let proposal = CGSize(width: 320, height: 1000)
        let plain = fittingSize(ListRow(action: {}) { Text("New List") }, in: proposal)
        let disabled = fittingSize(
            ListRow(action: {}) { Text("New List") }.listRowAnimatesInsertion(false), in: proposal)
        #expect(abs(disabled.width - plain.width) < 0.5, "\(disabled) vs \(plain)")
        #expect(abs(disabled.height - plain.height) < 0.5, "\(disabled) vs \(plain)")

        // Active reveal layout unfolds 0 -> natural height under normal motion and stays full height under Reduce Motion.
        let collapsed = fittingSize(
            ListRowInsertionRevealLayout(progress: 0, isActive: true, reduceMotion: false) {
                ListRow(action: {}) { Text("New List") }
            }, in: proposal)
        #expect(abs(collapsed.width - plain.width) < 0.5, "\(collapsed) vs \(plain)")
        #expect(collapsed.height < 0.5, "\(collapsed)")

        let halfway = fittingSize(
            ListRowInsertionRevealLayout(progress: 0.5, isActive: true, reduceMotion: false) {
                ListRow(action: {}) { Text("New List") }
            }, in: proposal)
        #expect(abs(halfway.height - plain.height * 0.5) < 1, "\(halfway) vs \(plain)")

        let reduced = fittingSize(
            ListRowInsertionRevealLayout(progress: 0, isActive: true, reduceMotion: true) {
                ListRow(action: {}) { Text("New List") }
            }, in: proposal)
        #expect(abs(reduced.height - plain.height) < 0.5, "\(reduced) vs \(plain)")

        let passthrough = fittingSize(
            ListRowInsertionRevealLayout(progress: 0, isActive: false, reduceMotion: false) {
                ListRow(action: {}) { Text("New List") }
            }, in: proposal)
        #expect(abs(passthrough.height - plain.height) < 0.5, "\(passthrough) vs \(plain)")

        // Layout animatableData tracks progress directly for SwiftUI's Layout : Animatable interpolation.
        var animatableLayout = ListRowInsertionRevealLayout(progress: 0.25, isActive: true, reduceMotion: false)
        #expect(animatableLayout.animatableData == 0.25)
        animatableLayout.animatableData = 0.75
        #expect(animatableLayout.progress == 0.75)

        // Mounted inside a window, `.listRowAnimatesInsertion(true)` places the child at full natural height from Frame 0
        // and works on both a ListRow and a product inline field row standing in for a ListRow during creation.
        let rowProbe = show(
            ListRow(level: 1, action: {}) {
                Text("New List")
            } leading: {
                Icon(.folder)
            }
            .listRowProbed("row")
            .listRowAnimatesInsertion(true)
            .frame(width: 320))
        let rowFrame = try #require(rowProbe["row"])
        #expect(abs(rowFrame.width - 320) < 0.5, "\(rowFrame)")
        #expect(rowFrame.height >= plain.height - 0.5, "\(rowFrame) vs \(plain)")

        let fieldFrames = Frames()
        TextFieldStyleTests.show(
            HStack(spacing: .space150) {
                Icon(.folder)
                TextField("New List", text: .constant("")).textFieldStyle(.framed)
            }
            .recordingFrame("inlineField", in: fieldFrames)
            .listRowAnimatesInsertion(true)
            .frame(width: 320))
        let fieldFrame = try #require(fieldFrames["inlineField"])
        #expect(abs(fieldFrame.width - 320) < 0.5, "\(fieldFrame)")
        #expect(fieldFrame.height >= CGFloat.size.control.m - 0.5, "\(fieldFrame)")

        // Clearing `animatesInsertion` from true to false snaps immediately to resting full height.
        let state = ListRowInsertionToggleBox()
        let toggleFrames = Frames()
        let hosted = ListRowInsertionToggleHost(state: state, frames: toggleFrames)
            .frame(width: 320, height: 320, alignment: .topLeading)
        #if canImport(AppKit)
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 320, height: 320), styleMask: [.titled],
                backing: .buffered, defer: false)
            window.contentView = NSHostingView(rootView: hosted)
            window.orderFront(nil)
            defer { window.orderOut(nil) }
            func pump() {
                for _ in 0..<3 {
                    window.contentView?.layoutSubtreeIfNeeded()
                    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
                }
            }
            pump()
            state.animatesInsertion = false
            pump()
        #else
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 320))
            window.rootViewController = UIHostingController(rootView: hosted)
            window.isHidden = false
            defer { window.isHidden = true }
            func pump() {
                for _ in 0..<3 {
                    window.layoutIfNeeded()
                    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
                }
            }
            pump()
            state.animatesInsertion = false
            pump()
        #endif
        let settledOuter = try #require(toggleFrames["outer"])
        #expect(abs(settledOuter.height - plain.height) < 0.5, "\(settledOuter) vs \(plain)")
    }

    #if canImport(AppKit)
        @Test(
            "listRowAnimatesInsertion interpolates layout height across display frames rather than snapping on settle"
        )
        func animatesInsertionInterpolatesAcrossFrames() throws {
            let proposal = CGSize(width: 320, height: 1000)
            let naturalHeight = fittingSize(ListRow(action: {}) { Text("New List") }, in: proposal).height
            #expect(naturalHeight >= .size.target.minimum - 0.5, "\(naturalHeight)")

            for p in [CGFloat(0), 0.25, 0.5, 0.75, 1.0] {
                let sized = fittingSize(
                    ListRowInsertionRevealLayout(progress: p, isActive: true, reduceMotion: false) {
                        ListRow(action: {}) { Text("New List") }
                    },
                    in: proposal
                )
                #expect(
                    abs(sized.height - naturalHeight * p) < 0.5,
                    "progress \(p): expected \(naturalHeight * p), got \(sized.height)")
            }

            var animatableLayout = ListRowInsertionRevealLayout(progress: 0, isActive: true, reduceMotion: false)
            animatableLayout.animatableData = 0.5
            #expect(animatableLayout.progress == 0.5)
            let halfSized = fittingSize(
                animatableLayout {
                    ListRow(action: {}) { Text("New List") }
                },
                in: proposal
            )
            #expect(
                abs(halfSized.height - naturalHeight * 0.5) < 0.5,
                "animatableData 0.5: expected \(naturalHeight * 0.5), got \(halfSized.height)")

            let state = ListRowInsertionAnimationBox()
            let samples = ListRowInsertionSamples()
            let hosted = ListRowInsertionAnimationHost(state: state, samples: samples)

            let window = NSWindow(
                contentRect: NSRect(x: -10_000, y: -10_000, width: 320, height: 320), styleMask: [.titled],
                backing: .buffered, defer: false)
            let hosting = NSHostingView(rootView: hosted)
            window.contentView = hosting
            window.orderBack(nil)
            defer { window.orderOut(nil) }

            func step(_ seconds: TimeInterval = 0.016) {
                hosting.layoutSubtreeIfNeeded()
                hosting.displayIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(seconds))
            }

            // Settle baseline with only the follower sibling mounted at y = 0.
            for _ in 0..<3 { step(0.02) }
            let baselineY = try #require(samples.followerMinY.last)
            samples.followerMinY.removeAll()

            // Mount the newly inserted row with `.listRowAnimatesInsertion(true)` above the follower sibling and
            // sample ~16 ms ticks through `motion.enter` and settle.
            state.inserted = true
            for _ in 0..<60 {
                step(0.016)
            }

            let relativeOffsets = samples.followerMinY.map { $0 - baselineY }
            let intermediate = relativeOffsets.filter { $0 > 2 && $0 < naturalHeight - 2 }
            let settledOffset = try #require(relativeOffsets.last)
            if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                let firstOffset = try #require(relativeOffsets.first)
                #expect(
                    abs(firstOffset - naturalHeight) < 1,
                    "expected immediate full naturalHeight \(naturalHeight) under Reduce Motion, got \(firstOffset) (all: \(relativeOffsets))"
                )
                #expect(
                    intermediate.isEmpty,
                    "expected zero intermediate vertical travel under Reduce Motion, got \(relativeOffsets)")
            } else if relativeOffsets.count > 2 {
                #expect(
                    !intermediate.isEmpty,
                    "expected interpolated follower minY frames between 2 and \(naturalHeight - 2), got \(relativeOffsets)"
                )
            } else {
                let firstOffset = try #require(relativeOffsets.first)
                #expect(
                    firstOffset < 2,
                    "expected frame 0 to start collapsed (< 2), got \(firstOffset) (all: \(relativeOffsets))")
            }
            #expect(
                abs(settledOffset - naturalHeight) < 1,
                "expected settled follower offset \(naturalHeight), got \(settledOffset) (all: \(relativeOffsets))")
        }
    #endif
}

#if canImport(AppKit)
    @Observable private final class ListRowInsertionAnimationBox: @unchecked Sendable {
        var inserted = false
    }

    private final class ListRowInsertionSamples: @unchecked Sendable {
        var followerMinY: [CGFloat] = []
    }

    private struct ListRowInsertionAnimationHost: View {
        let state: ListRowInsertionAnimationBox
        let samples: ListRowInsertionSamples

        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                if state.inserted {
                    ListRow(action: {}) {
                        Text("New List")
                    }
                    .listRowAnimatesInsertion(true)
                }
                Color.clear
                    .frame(height: 20)
                    .onGeometryChange(for: CGFloat.self) {
                        $0.frame(in: .named("insertionHost")).minY
                    } action: { y in
                        samples.followerMinY.append(y)
                    }
                Spacer(minLength: 0)
            }
            .frame(width: 320, height: 320, alignment: .topLeading)
            .coordinateSpace(.named("insertionHost"))
        }
    }
#endif

@Observable private final class ListRowInsertionToggleBox: @unchecked Sendable {
    var animatesInsertion = true
}

private struct ListRowInsertionToggleHost: View {
    let state: ListRowInsertionToggleBox
    let frames: Frames

    var body: some View {
        ListRow(action: {}) {
            Text("New List")
        }
        .listRowAnimatesInsertion(state.animatesInsertion)
        .recordingFrame("outer", in: frames)
    }
}

private struct ListRowNavigationReader: View {
    let onRead: @MainActor (Bool) -> Void
    @Environment(\.listRowNavigation) private var navigation

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .onAppear { onRead(navigation) }
    }
}

private final class ListRowBoolBox: @unchecked Sendable {
    var recorded: [Bool] = []
}

private struct ListRowAnimatesFromFieldReader: View {
    let onRead: @MainActor (Bool) -> Void
    @Environment(\.listRowAnimatesFromField) private var animatesFromField

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .onAppear { onRead(animatesFromField) }
    }
}

/// A count kept across a view's callbacks.
final class Counter: @unchecked Sendable {
    var value = 0
}

/// The frames of named views in the global space, recorded as they lay out.
final class Frames: @unchecked Sendable {
    private var frames: [String: CGRect] = [:]

    subscript(name: String) -> CGRect? { frames[name] }
    var count: Int { frames.count }
    var names: [String] { frames.keys.sorted() }

    func record(_ name: String, _ frame: CGRect) { frames[name] = frame }
}

extension View {
    /// Records the view's frame in the global space under `name`.
    func recordingFrame(_ name: String, in frames: Frames) -> some View {
        onGeometryChange(for: CGRect.self) {
            $0.frame(in: .global)
        } action: {
            frames.record(name, $0)
        }
    }
}
