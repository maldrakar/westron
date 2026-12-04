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
/// A wholly transparent draw is never taken, since that is what the bad draws were: it starts the agreement anew, and
/// so does a draw that gave no image. When the draws run out without two that agree, the draw fails with what each
/// one gave, apart from the test's own expectations, which are left to read only a settled draw.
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
        let log: [String]

        var description: String {
            "ImageRenderer's draws never agreed: no two draws in a row gave the same pixels, with ink, in "
                + "\(log.count) draws: " + log.joined(separator: "; ")
        }
    }

    /// Draws `content` at `scale` pixels a point until two draws in a row give the same pixels, not all transparent,
    /// and returns the last of them; throws `Unsettled` when none do.
    static func of(_ content: some View, scale: CGFloat) async throws -> SettledDraw {
        var log: [String] = []
        var previous: SettledDraw?
        for attempt in 0...waits.count {
            if attempt > 0 { try await Task.sleep(for: waits[attempt - 1]) }
            let number = attempt + 1
            guard let draw = once(content, scale: scale) else {
                log.append("#\(number) no image")
                previous = nil
                continue
            }
            guard stride(from: 3, to: draw.bytes.count, by: 4).contains(where: { draw.bytes[$0] > 0 }) else {
                log.append("#\(number) wholly transparent (\(draw.width)×\(draw.height) px)")
                previous = nil
                continue
            }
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
        throw Unsettled(log: log)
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
