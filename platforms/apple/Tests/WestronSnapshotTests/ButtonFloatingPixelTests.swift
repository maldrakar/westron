// Button's floating look by its pixels (#121, decisions/0015), on the snapshot matrix's own sheets, drawn in-process as
// the matrix draws them (SnapshotRenderer): what the accessibility audit does not see, since it never reports an
// icon-only button, and what no pure function shows, the order of the glass and the disabled opacity.
// macOS only, in every `swift test`: on iOS the renderer needs the catalog app's window scene, and the catalog's hosted
// bundle runs only the matrix's render (WESTRON_SNAPSHOTS), where these are off as FieldHeightsTests are.
#if os(macOS)

    import CoreGraphics
    import Foundation
    import SwiftUI
    import Testing
    import WestronUI

    @testable import WestronCatalog

    @Suite("Button floating, by its pixels", .enabled(if: snapshotOutput == nil), .serialized)
    @MainActor
    struct ButtonFloatingPixelTests {
        /// A sheet drawn once in a capture: its picture, cut to the sheet, and the frame of each cell in the picture's
        /// points.
        struct Drawn {
            let image: CGImage
            let scale: CGFloat
            let cells: [ComponentMatrix.Combination: CGRect]
            let bytes: [UInt8]

            /// The pixel at a point of the picture, 8-bit sRGB.
            func color(_ point: CGPoint) -> (red: Int, green: Int, blue: Int)? {
                let column = Int((point.x * scale).rounded(.down))
                let row = Int((point.y * scale).rounded(.down))
                guard (0..<image.width).contains(column), (0..<image.height).contains(row) else { return nil }
                let index = (row * image.width + column) * 4
                return (Int(bytes[index]), Int(bytes[index + 1]), Int(bytes[index + 2]))
            }
        }

        /// The pauses before each draw of `settledDraw`: the first lets the main queue run once, the next are short, as
        /// two draws almost always agree at once, and they grow, so that a loaded machine has time to catch up. Seven
        /// draws in all, over 3.7 s of pauses at most (`SnapshotRenderer.pause` waits on the main queue and then turns
        /// the run loop, each as long), where a fixed pause of 0.5 s, 1 s in all, stood before the one draw.
        static let pauses: [TimeInterval] = [0, 0.01, 0.05, 0.1, 0.2, 0.5, 1]

        /// Draws `window` as the matrix does (`SnapshotRenderer.draw`) until two draws in a row give the same pixels
        /// within one level a channel, with more than the canvas, while `ready` holds, and returns the later of them;
        /// throws with `label` and what each draw gave when they never agree. Measured on macOS 27.2.1: the fixed pause
        /// of 0.5 s before one draw was no wait for an animation or for glass that comes late (the glass is drawn as
        /// soon as it is laid out), since a draw taken later is the settled draw to the pixel; the first draw after
        /// `show` is usually that draw already, and sometimes not (once it differed in 53 pixels), so the pause was a
        /// wait for the sheet to settle, which two agreeing draws show directly.
        ///
        /// Agreement allows the matrix's own compare tolerance, one level a channel (`differingPixels`), and not
        /// exact equality: under heavy CPU load one pixel of the dark icon-only floating sheet flips one channel
        /// between 146 and 147 from draw to draw, and in about one of 30 loaded runs it took until the sixth draw of
        /// seven to agree exactly, so a busy runner could fail a correct button with no two equal draws.
        static func settledDraw(
            _ window: NSWindow, probe: MatrixSheetProbe, label: String, ready: () -> Bool = { true }
        ) async throws -> SnapshotDraw {
            var log: [String] = []
            var previous: SnapshotDraw?
            for (index, pause) in pauses.enumerated() {
                await SnapshotRenderer.pause(pause)
                let number = index + 1
                let result = try SnapshotRenderer.draw(window, probe: probe)
                guard case .success(let draw) = result else {
                    log.append("#\(number) \(result)")
                    previous = nil
                    continue
                }
                guard ready() else {
                    log.append("#\(number) drawn before the view was laid out")
                    previous = nil
                    continue
                }
                let colors = SnapshotRenderer.colorCount(draw.image, upTo: 3)
                guard colors >= 3 else {
                    log.append("#\(number) blank (\(colors) colors)")
                    previous = nil
                    continue
                }
                if let previous, SnapshotRenderer.differingPixels(previous.image, draw.image, tolerance: 1) == 0 {
                    return draw
                }
                log.append(
                    previous == nil
                        ? "#\(number) drawn" : "#\(number) differed from the draw before by more than a level")
                previous = draw
            }
            throw SnapshotRenderError.noImage(
                "\(label): no two draws in a row gave the same pixels within a level, in \(log.count) draws: "
                    + log.joined(separator: "; "))
        }

        static func draw(_ key: String, theme: ComponentMatrix.Theme) async throws -> Drawn {
            let probe = MatrixSheetProbe()
            let capture = ComponentMatrix.Capture(theme: theme, textSize: .large)
            let window = try SnapshotRenderer.show(
                try SnapshotRenderer.view(key: key, capture: capture, probe: probe), dark: theme.isDark)
            defer { SnapshotRenderer.hide(window) }
            let draw = try await settledDraw(window, probe: probe, label: "\(key), \(theme.rawValue)")
            let image = draw.image
            let scale = CGFloat(image.width) / draw.size.width
            // The picture starts at the sheet's top: the cells' frames are in the window's points.
            let top = max(0, draw.sheet.minY)
            let cells = probe.cells.mapValues { $0.offsetBy(dx: 0, dy: -top) }
            let context = try #require(SnapshotRenderer.context(width: image.width, height: image.height, alpha: true))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            let data = try #require(context.data)
            let bytes = Array(
                UnsafeBufferPointer(
                    start: data.assumingMemoryBound(to: UInt8.self), count: image.width * image.height * 4))
            return Drawn(image: image, scale: scale, cells: cells, bytes: bytes)
        }

        /// WCAG 2's relative luminance of an 8-bit sRGB color.
        static func luminance(_ color: (red: Int, green: Int, blue: Int)) -> Double {
            func linear(_ channel: Int) -> Double {
                let value = Double(channel) / 255
                return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
        }

        static func ratio(_ a: (red: Int, green: Int, blue: Int), _ b: (red: Int, green: Int, blue: Int)) -> Double {
            let (x, y) = (luminance(a), luminance(b))
            return (max(x, y) + 0.05) / (min(x, y) + 0.05)
        }

        static func ratio(_ a: Westron.RGB, _ b: Westron.RGB) -> Double {
            func byte(_ value: Double) -> Int { Int((value * 255).rounded()) }
            return ratio((byte(a.red), byte(a.green), byte(a.blue)), (byte(b.red), byte(b.green), byte(b.blue)))
        }

        static func distance(_ a: (red: Int, green: Int, blue: Int), _ b: (red: Int, green: Int, blue: Int)) -> Double {
            let (r, g, b) = (Double(a.red - b.red), Double(a.green - b.green), Double(a.blue - b.blue))
            return (r * r + g * g + b * b).squareRoot()
        }

        /// The icon-only samples where there is no glass, the generated sheet of size m: a floating primary's glyph on its
        /// accent fill and a floating secondary's on the surface. The audit never reports an icon-only button, so this is
        /// what measures them: the glyph's darkest or lightest pixel against the fill reaches the non-text target of the
        /// theme (WCAG 1.4.11: 3:1, 4.5:1 in the high-contrast themes) and, so that the glyph is drawn in its token, at
        /// least 90 % of the ratio of the two tokens, which `tools/westron tokens contrast` checks as a declared pair.
        @Test(
            "an icon-only floating button's glyph reaches its declared contrast, primary and before OS 26 secondary",
            arguments: ComponentMatrix.Theme.allCases)
        func iconOnlyGlyphContrast(theme: ComponentMatrix.Theme) async throws {
            let drawn = try await Self.draw("button.size-m_role-default_iconOnly-true_floating-true", theme: theme)
            let westronTheme = try #require(Westron.Theme(rawValue: theme.rawValue))
            let samples: [(variant: String, ink: Westron.Color, fill: Westron.Color)] = [
                ("primary", .text.onAccent, .background.accent), ("secondary", .text.primary, .background.surface),
            ]
            for sample in samples {
                let combination = ComponentMatrix.Combination(
                    [sample.variant, "m", "default", "true", "true"], state: nil)
                let frame = try #require(drawn.cells[combination], "no cell \(sample.variant)")
                // The fill near the circle's top, clear of the glyph; the ink, the pixel of the middle that stands out most.
                let fill = try #require(drawn.color(CGPoint(x: frame.midX, y: frame.minY + frame.height * 0.15)))
                var ink = fill
                var stride: CGFloat = 0
                let reach = frame.height * 0.25
                while stride <= 2 * reach {
                    var across: CGFloat = 0
                    while across <= 2 * reach {
                        let point = CGPoint(x: frame.midX - reach + across, y: frame.midY - reach + stride)
                        if let pixel = drawn.color(point), Self.ratio(pixel, fill) > Self.ratio(ink, fill) {
                            ink = pixel
                        }
                        across += 0.5 / drawn.scale * 2
                    }
                    stride += 0.5 / drawn.scale * 2
                }
                let measured = Self.ratio(ink, fill)
                let declared = Self.ratio(sample.ink[westronTheme], sample.fill[westronTheme])
                let target = theme.rawValue.hasSuffix("-hc") ? 4.5 : 3
                print(
                    String(
                        format: "MEASURE icon-only %@ %@: glyph %.2f:1, tokens %.2f:1", sample.variant, theme.rawValue,
                        measured, declared))
                #expect(measured >= target, "\(sample.variant), \(theme.rawValue): \(measured)")
                #expect(measured >= declared * 0.9, "\(sample.variant), \(theme.rawValue): \(measured) of \(declared)")
            }
        }

        /// The disabled opacity is laid outside the glass, so a disabled floating secondary dims its glass too
        /// (decisions/0015, the contract's description): over the inverse band, a plain ground, the disabled glass stands
        /// at most about the opacity's share as far from the band as the glass at rest does.
        @Test("a disabled floating secondary dims its glass with it", arguments: ComponentMatrix.Theme.allCases)
        func disabledDimsTheGlass(theme: ComponentMatrix.Theme) async throws {
            guard #available(iOS 26, macOS 26, *) else { return }
            let drawn = try await Self.draw(
                "button.floating-on-glass-inverse_size-m_role-default_iconOnly-true_floating-true", theme: theme)
            func cell(_ state: String?) throws -> CGRect {
                let combination = ComponentMatrix.Combination(
                    ["secondary", "m", "default", "true", "true"], state: state)
                return try #require(drawn.cells[combination], "no cell \(state ?? "rest")")
            }
            let rest = try cell(nil)
            let disabled = try cell("disabled")
            // The panel pads the button by space.200 on the band: the band at the panel's left, the glass near the top of
            // the circle, clear of the glyph.
            func band(_ frame: CGRect) throws -> (red: Int, green: Int, blue: Int) {
                try #require(drawn.color(CGPoint(x: frame.minX + 6, y: frame.midY)))
            }
            func glass(_ frame: CGRect) throws -> (red: Int, green: Int, blue: Int) {
                let side = CGFloat(Westron.Dimension.size.control.m)
                return try #require(drawn.color(CGPoint(x: frame.midX, y: frame.midY - side * 0.35)))
            }
            let ground = try band(rest)
            let atRest = Self.distance(try glass(rest), ground)
            let dimmed = Self.distance(try glass(disabled), try band(disabled))
            print(
                String(
                    format: "MEASURE glass %@: at rest %.1f from the band, disabled %.1f", theme.rawValue, atRest,
                    dimmed))
            #expect(atRest > 30, "the glass stands off the band at rest: \(atRest)")
            #expect(dimmed < atRest * 0.7, "\(theme.rawValue): disabled \(dimmed), at rest \(atRest)")
        }

        /// Where the views of `UnderlaySample` were laid out, in the window's points.
        final class SampleFrames {
            var button = CGRect.zero
            var glass = CGRect.zero
        }

        /// Over the inverse band, a floating secondary of size l, icon-only, at rest, and beside it the bare glass the
        /// button stands on, the same glass in the same circle over the same band, with nothing over it.
        struct UnderlaySample: View {
            let frames: SampleFrames

            var body: some View {
                let side = CGFloat(Westron.Dimension.size.control.l)
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(.text.primary)
                    HStack(spacing: side) {
                        Button {
                        } label: {
                            Label("More", systemImage: "ellipsis")
                        }
                        .buttonStyle(.secondary, size: .l, iconOnly: true, floating: true)
                        .onGeometryChange(for: CGRect.self) {
                            $0.frame(in: .global)
                        } action: {
                            frames.button = $0
                        }
                        if #available(macOS 26, *) {
                            Color.clear
                                .frame(width: side, height: side)
                                .glassEffect(.regular.interactive(true), in: Capsule())
                                .onGeometryChange(for: CGRect.self) {
                                    $0.frame(in: .global)
                                } action: {
                                    frames.glass = $0
                                }
                        }
                    }
                    .padding(side)
                }
            }
        }

        /// The underlay is there (#185, the owner's decision of 2026-12-01): on glass over the inverse band, the ground
        /// of a floating secondary, clear of its glyph, stands from color.background.surface at most a little more than
        /// the share of the glass that shows through the underlay (1 − opacity.underlay, 0.4) of the bare glass's
        /// distance from it. Without the underlay the two grounds are the same glass, a ratio near 1; at a lower amount
        /// the ratio grows. This test holds a removal, not a lighter amount: mutated to 0.5 and 0.45 it passed, with
        /// ratios 0.50 and 0.55, and only the label's test below caught them, so the amount is held by that test. The
        /// bound allows 0.6, since the system may composite in linear light rather than in gamma-encoded sRGB. Where
        /// the renderer draws the glass near the surface (the CI runner's macOS VM draws an opaque fallback, #185), the
        /// ratio means nothing and only the ground's nearness to the surface is held.
        @Test(
            "a floating secondary on glass lays its underlay over the glass", arguments: ComponentMatrix.Theme.allCases)
        func underlayOverTheGlass(theme: ComponentMatrix.Theme) async throws {
            guard #available(macOS 26, *) else { return }
            let westronTheme = try #require(Westron.Theme(rawValue: theme.rawValue))
            let frames = SampleFrames()
            let window = try SnapshotRenderer.show(
                UnderlaySample(frames: frames)
                    .preferredColorScheme(theme.isDark ? .dark : .light)
                    .environment(\._colorSchemeContrast, theme.rawValue.hasSuffix("-hc") ? .increased : .standard),
                dark: theme.isDark)
            defer { SnapshotRenderer.hide(window) }
            let probe = MatrixSheetProbe()
            probe.sheet = CGRect(origin: .zero, size: CatalogScene.windowSize)
            let draw = try await Self.settledDraw(
                window, probe: probe, label: "the underlay's sample, \(theme.rawValue)",
                ready: { frames.button.width > 0 && frames.glass.width > 0 })
            let image = draw.image
            let scale = CGFloat(image.width) / draw.size.width
            let context = try #require(SnapshotRenderer.context(width: image.width, height: image.height, alpha: true))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            let data = try #require(context.data)
            let drawn = Drawn(
                image: image, scale: scale, cells: [:],
                bytes: Array(
                    UnsafeBufferPointer(
                        start: data.assumingMemoryBound(to: UInt8.self), count: image.width * image.height * 4)))
            try #require(frames.button.width > 0 && frames.glass.width > 0, "not laid out")
            /// The median of each channel over a patch near the top of the circle, clear of the glyph.
            func ground(_ frame: CGRect) throws -> (red: Int, green: Int, blue: Int) {
                var pixels: [(red: Int, green: Int, blue: Int)] = []
                var y = frame.midY - frame.height * 0.38
                while y < frame.midY - frame.height * 0.28 {
                    var x = frame.midX - frame.width * 0.1
                    while x < frame.midX + frame.width * 0.1 {
                        if let pixel = drawn.color(CGPoint(x: x, y: y)) { pixels.append(pixel) }
                        x += 1 / scale
                    }
                    y += 1 / scale
                }
                try #require(!pixels.isEmpty)
                func median(_ values: [Int]) -> Int { values.sorted()[values.count / 2] }
                return (median(pixels.map(\.red)), median(pixels.map(\.green)), median(pixels.map(\.blue)))
            }
            let surfaceRGB = Westron.Color.background.surface[westronTheme]
            func byte(_ value: Double) -> Int { Int((value * 255).rounded()) }
            let surface = (red: byte(surfaceRGB.red), green: byte(surfaceRGB.green), blue: byte(surfaceRGB.blue))
            let bare = try ground(frames.glass)
            let button = try ground(frames.button)
            let glassFromSurface = Self.distance(bare, surface)
            let buttonFromSurface = Self.distance(button, surface)
            print(
                String(
                    format:
                        "MEASURE underlay %@: bare glass %.1f from the surface, the button's ground %.1f (%.2f of it)",
                    theme.rawValue, glassFromSurface, buttonFromSurface, buttonFromSurface / max(glassFromSurface, 1)))
            // A known thin margin: in dark-hc on macOS 27.2.1 the bare glass stands 30.7 from the surface, one level
            // above this cut-off; below it the else branch passes even with no underlay.
            if glassFromSurface > 30 {
                #expect(
                    buttonFromSurface <= glassFromSurface * 0.6,
                    "\(theme.rawValue): the button's ground \(button) is \(buttonFromSurface) from the surface, the bare glass \(bare) \(glassFromSurface)"
                )
            } else {
                #expect(buttonFromSurface <= 30, "\(theme.rawValue): \(button)")
            }
        }

        /// Q5's test (decisions/0015): text.primary, the label and the glyph of a floating secondary at rest, on the
        /// system's glass and its underlay over the inverse band, dark in the light themes and light in the dark ones,
        /// and over the busy stripes. The ink is the pixels of the capsule's middle within 60 levels of text.primary; the
        /// ground every other pixel there. It prints the ink against the ground's median and against its 5 % nearest the
        /// ink, and holds the label and the glyph to text's target against the median (4.5:1, 7:1 in the high-contrast
        /// themes) over both grounds, what the contract holds (#185).
        ///
        /// On OS 27 the glass alone over the inverse band turned mid-gray and the label read 1.6:1 in the dark theme
        /// (#185); the underlay, color.background.surface at opacity.underlay over the glass, is what passes it now (the
        /// owner's decision of 2026-12-01, decisions/0015). It holds the supplement's cell, a band only space.200 wider
        /// than the button; the catalog's wider band was measured on screen for the decision. A pass here says the
        /// supplement's picture holds, not that text.primary does on glass over any content.
        @Test(
            "text.primary on glass over the inverse band and the stripes, by pixels",
            arguments: ComponentMatrix.Theme.allCases, ["floating-on-glass-inverse", "floating-on-glass"])
        func labelOnGlass(theme: ComponentMatrix.Theme, supplement: String) async throws {
            guard #available(iOS 26, macOS 26, *) else { return }
            let westronTheme = try #require(Westron.Theme(rawValue: theme.rawValue))
            let ink = Westron.Color.text.primary[westronTheme]
            func byte(_ value: Double) -> Int { Int((value * 255).rounded()) }
            let inkColor = (red: byte(ink.red), green: byte(ink.green), blue: byte(ink.blue))
            let target = theme.rawValue.hasSuffix("-hc") ? 7.0 : 4.5
            for iconOnly in ["false", "true"] {
                let drawn = try await Self.draw(
                    "button.\(supplement)_size-m_role-default_iconOnly-\(iconOnly)_floating-true", theme: theme)
                let combination = ComponentMatrix.Combination(
                    ["secondary", "m", "default", iconOnly, "true"], state: nil)
                let panel = try #require(drawn.cells[combination], "no cell")
                let capsule = panel.insetBy(dx: CGFloat.space200, dy: CGFloat.space200)
                // The middle of the capsule, clear of its round ends and its edge.
                let middle =
                    iconOnly == "true"
                    ? capsule.insetBy(dx: capsule.height * 0.2, dy: capsule.height * 0.2)
                    : capsule.insetBy(dx: capsule.height / 2, dy: capsule.height * 0.12)
                var inkPixels: [(red: Int, green: Int, blue: Int)] = []
                var glass: [Double] = []
                let step = 1 / drawn.scale
                var y = middle.minY
                while y < middle.maxY {
                    var x = middle.minX
                    while x < middle.maxX {
                        if let pixel = drawn.color(CGPoint(x: x, y: y)) {
                            if Self.distance(pixel, inkColor) < 60 {
                                inkPixels.append(pixel)
                            } else {
                                glass.append(Self.luminance(pixel))
                            }
                        }
                        x += step
                    }
                    y += step
                }
                try #require(!inkPixels.isEmpty && !glass.isEmpty, "no ink or no glass in \(middle)")
                let inkLuminance = inkPixels.map(Self.luminance).reduce(0, +) / Double(inkPixels.count)
                let median = glass.sorted()[glass.count / 2]
                // The glass's 5 % whose luminance is nearest the ink's: the worst ground under the label.
                let nearest = glass.sorted { abs($0 - inkLuminance) < abs($1 - inkLuminance) }
                let worst = nearest[min(nearest.count - 1, nearest.count / 20)]
                func contrast(_ a: Double, _ b: Double) -> Double { (max(a, b) + 0.05) / (min(a, b) + 0.05) }
                let onMedian = contrast(inkLuminance, median)
                let onWorst = contrast(inkLuminance, worst)
                print(
                    String(
                        format:
                            "MEASURE %@ %@ %@: text.primary on glass %.2f:1 against its median, %.2f:1 against its worst 5 %%",
                        supplement, iconOnly == "true" ? "glyph" : "label", theme.rawValue, onMedian, onWorst))
                #expect(onMedian >= target, "\(supplement), \(theme.rawValue), iconOnly \(iconOnly): \(onMedian)")
            }
        }
    }
#endif
