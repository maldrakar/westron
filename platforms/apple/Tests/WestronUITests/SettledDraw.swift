import CoreGraphics
import SwiftUI
import Testing

/// A view drawn by `ImageRenderer`, taken only once two draws in a row give the same pixels, as 8-bit sRGB.
///
/// One draw on a loaded iOS simulator on the CI runner sometimes came back wholly transparent: in 7 of 93 runs of
/// `package-ios` (2026-11-26 to 12-04), one test each time read a draw with no ink at all, a pixel of `#00000000` where
/// a filled rectangle or a drop target's ring is, a check of alpha 0 between draws of the same check that gave 1.0
/// (#153). The next run of the same tree passed. So no single draw is trusted: the view is drawn again after a short
/// wait until two consecutive draws agree pixel for pixel, as `SnapshotRenderer.render` does for the snapshot matrix.
/// A wholly transparent draw is not taken while a draw with ink may still come, since that is what the bad draws were:
/// it starts the agreement anew, and so does a draw that gave no image. A view that is wholly transparent in every draw
/// from the second to the last, all of one size, draws nothing: the last draw is returned, with a line in the log that
/// names the view, so that the test's own expectations fail with their own messages ("no ink", the pixel against the
/// token). The first draw is left out of that, as it is the one seen to differ: an icon made transparent drew its ink
/// in the first draw at 3x and 4x and none in the five after it. When the draws run out otherwise, without two with
/// ink that agree, the draw fails with what each one gave and the view's label.
@MainActor
struct SettledDraw {
    /// The image of the last of the two draws that agreed.
    let image: CGImage
    let width: Int
    let height: Int
    /// The pixels as premultiplied RGBA, 4 bytes each, from the top row down.
    let bytes: [UInt8]

    /// The waits before the second and each later draw: short while draws agree, as they do almost always, longer
    /// after one that did not, so that a loaded machine has time to catch up. Six draws in all.
    static let waits: [Duration] = [
        .milliseconds(10), .milliseconds(50), .milliseconds(200), .milliseconds(500), .seconds(1),
    ]

    /// Why no draw was taken: what each draw gave, in order.
    struct Unsettled: Error, CustomStringConvertible {
        let label: String
        let log: [String]

        /// How many draws at the end were wholly transparent.
        let blankAtTheEnd: Int

        var description: String {
            "\(label): ImageRenderer's draws never agreed: no two draws in a row gave the same pixels with ink, in "
                + "\(log.count) draws: " + log.joined(separator: "; ")
                + (blankAtTheEnd > 1
                    ? "; the last \(blankAtTheEnd) wholly transparent: the view may draw nothing, or not always" : "")
        }
    }

    /// Draws `content` at `scale` pixels a point until two draws in a row give the same pixels, not all transparent,
    /// and returns the last of them; returns the last draw when every draw from the second on was wholly transparent,
    /// of one size; throws `Unsettled` otherwise. `label` names the view in the log and the error.
    static func of(_ content: some View, scale: CGFloat, label: String) async throws -> SettledDraw {
        var log: [String] = []
        var previous: SettledDraw?
        // The last draw while every draw from the second on was wholly transparent and of its size; nil once one was
        // not.
        var blank: SettledDraw?
        var blankAtTheEnd = 0
        for attempt in 0...waits.count {
            if attempt > 0 { try await Task.sleep(for: waits[attempt - 1]) }
            let number = attempt + 1
            guard let draw = once(content, scale: scale) else {
                log.append("#\(number) no image")
                previous = nil
                blank = nil
                blankAtTheEnd = 0
                continue
            }
            guard stride(from: 3, to: draw.bytes.count, by: 4).contains(where: { draw.bytes[$0] > 0 }) else {
                log.append("#\(number) wholly transparent (\(draw.width)×\(draw.height) px)")
                previous = nil
                blankAtTheEnd += 1
                if attempt <= 1 || blank.map({ $0.width == draw.width && $0.height == draw.height }) == true {
                    blank = draw
                } else {
                    blank = nil
                }
                continue
            }
            blank = nil
            blankAtTheEnd = 0
            if let previous, previous.width == draw.width, previous.height == draw.height,
                previous.bytes == draw.bytes
            {
                return draw
            }
            log.append(
                previous == nil
                    ? "#\(number) drawn (\(draw.width)×\(draw.height) px)"
                    : "#\(number) differed from the draw before (\(draw.width)×\(draw.height) px)")
            previous = draw
        }
        if let blank {
            print(
                "SettledDraw: \(label) drew nothing: wholly transparent from the second of \(log.count) draws on, "
                    + "taken as drawn: " + log.joined(separator: "; "))
            return blank
        }
        throw Unsettled(label: label, log: log, blankAtTheEnd: blankAtTheEnd)
    }

    /// One draw by a renderer of its own, read back as 8-bit sRGB; nil when the renderer gave no image.
    private static func once(_ content: some View, scale: CGFloat) -> SettledDraw? {
        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        guard let image = renderer.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard
                let context = CGContext(
                    data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                    bytesPerRow: image.width * 4, space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        guard drawn else { return nil }
        return SettledDraw(image: image, width: image.width, height: image.height, bytes: bytes)
    }
}
