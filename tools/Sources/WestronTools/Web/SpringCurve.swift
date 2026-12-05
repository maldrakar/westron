import Foundation

/// A spring (`$extensions.dev.westron.spring`) as CSS draws it: sampled at build time into a `linear()` easing over
/// the time the spring takes to settle (decisions/0013, "One spring for every platform").
///
/// The spring is SwiftUI's `Spring(duration:bounce:)`, the one libadwaita and Compose take too: mass 1, stiffness
/// `(2π / duration)²` and damping ratio `1 − bounce` (for a negative bounce, `1 / (1 + bounce)`), released at rest. A
/// CSS transition stops at its duration, so the web's duration is the settling time, when the spring stays within
/// `epsilon` of its target, as SwiftUI's `settlingDuration` measures it, and the `linear()` easing holds the spring's
/// position at evenly spaced times across it.
///
/// The token check takes a bounce from −1 to 1, as Apple does, but CSS draws only a spring that settles: a bounce of 1
/// is undamped and never settles, one of −1 has an infinite damping ratio and never moves, and a spring that takes
/// longer than `maximumMilliseconds` to settle is not drawn either. `problem` says which; generation fails on it.
public struct SpringCurve: Equatable, Sendable {
    /// The perceptual duration in seconds: SwiftUI's `duration`.
    public let duration: Double
    /// From -1 to 1; 0 is critically damped, above 0 overshoots.
    public let bounce: Double

    /// How close to the target the spring settles: 0.1 % of the distance, SwiftUI's default.
    public static let epsilon = 0.001
    /// The fewest intervals of the `linear()` easing, its points less one; doubled until the easing is within
    /// `tolerance` of the spring at every millisecond.
    public static let minimumSegments = 40
    public static let tolerance = 0.01
    /// The longest settling time drawn: 600 s, past any motion a person waits for.
    public static let maximumMilliseconds = 600_000

    public init(duration: Double, bounce: Double) {
        self.duration = duration
        self.bounce = bounce
    }

    public init(_ spring: WestronExtensions.Spring) {
        self.init(duration: spring.duration, bounce: spring.bounce)
    }

    /// The natural angular frequency, `2π / duration`.
    var omega: Double { 2 * Double.pi / duration }

    /// The damping ratio: `1 − bounce`, or `1 / (1 + bounce)` for a negative bounce.
    var dampingRatio: Double { bounce >= 0 ? 1 - bounce : 1 / (1 + bounce) }

    /// The position at `time` seconds, from 0 at rest to 1 at the target.
    public func position(at time: Double) -> Double {
        let zeta = dampingRatio
        let omega = omega
        let decay = exp(-zeta * omega * time)
        if abs(zeta - 1) < 1e-9 {
            return 1 - decay * (1 + omega * time)
        }
        if zeta < 1 {
            let damped = omega * (1 - zeta * zeta).squareRoot()
            return 1 - decay * (cos(damped * time) + zeta * omega / damped * sin(damped * time))
        }
        // Overdamped: 1 − (r₂e^(r₁t) − r₁e^(r₂t)) / (r₂ − r₁), with both roots negative, so that no term overflows
        // however large ζ is (a product of cosh and a vanishing decay would turn into NaN). The slow root is written as
        // ω / (ζ + √(ζ² − 1)), not ω(ζ − √(ζ² − 1)), which loses its digits to cancellation.
        let root = (zeta * zeta - 1).squareRoot()
        let slow = -omega / (zeta + root)
        let fast = -omega * (zeta + root)
        return 1 - (fast * exp(slow * time) - slow * exp(fast * time)) / (fast - slow)
    }

    /// Why CSS cannot draw this spring, or nil when it can: a bounce of 1 or −1, or a spring that does not settle
    /// within `maximumMilliseconds`.
    public var problem: String? {
        let spring =
            "a spring of duration \(WebTokensCSS.number(duration)) s and bounce \(WebTokensCSS.number(bounce))"
        if bounce >= 1 {
            return spring + " is undamped and never settles; the web draws a spring as a linear() easing over the time "
                + "it takes to settle, so its bounce must be below 1"
        }
        if bounce <= -1 {
            return spring + " has an infinite damping ratio and never moves; the web draws a spring as a linear() "
                + "easing over the time it takes to settle, so its bounce must be above -1"
        }
        if settling == nil {
            return spring + " does not settle within 0.1 % of its target in \(Self.maximumMilliseconds / 1000) s; "
                + "the web draws a spring as a linear() easing over the time it takes to settle"
        }
        return nil
    }

    /// The settling time in whole milliseconds: one past the last millisecond at which the spring is more than
    /// `epsilon` from its target. Only for a spring without a `problem`.
    public var settlingMilliseconds: Int {
        guard let settling else { preconditionFailure(problem ?? "a spring the web can draw") }
        return settling
    }

    /// The settling time, or nil for a bounce of 1 or −1 or a spring not shown to settle within `maximumMilliseconds`.
    var settling: Int? {
        guard bounce > -1 && bounce < 1 else { return nil }
        let zeta = dampingRatio
        // Past this time the envelope of an underdamped spring, e^(−ζωt) / √(1 − ζ²), is within epsilon, so no later
        // millisecond can be farther; a spring that does not overshoot approaches the target without crossing it, so
        // the first millisecond within epsilon is the last one outside it.
        let envelope =
            zeta < 1 && abs(zeta - 1) >= 1e-9
            ? log(1 / (Self.epsilon * (1 - zeta * zeta).squareRoot())) / (zeta * omega) : nil
        var last = 0
        for millisecond in 1..<Self.maximumMilliseconds {
            let time = Double(millisecond) / 1000
            if abs(1 - position(at: time)) > Self.epsilon {
                last = millisecond
            } else if envelope == nil {
                return last + 1
            }
            if let envelope, time > envelope { return last + 1 }
        }
        return nil
    }

    /// The positions at `segments + 1` evenly spaced times from 0 to the settling time: the first 0, the last 1.
    func samples(segments: Int) -> [Double] {
        let total = Double(settlingMilliseconds) / 1000
        return (0...segments).map { index in
            if index == 0 { return 0 }
            if index == segments { return 1 }
            return position(at: total * Double(index) / Double(segments))
        }
    }

    /// The largest distance, at any whole millisecond, between the spring and the easing through `samples`.
    func largestError(_ samples: [Double]) -> Double {
        let total = settlingMilliseconds
        var worst = 0.0
        for millisecond in 0...total {
            let progress = Double(millisecond) / Double(total) * Double(samples.count - 1)
            let index = min(Int(progress), samples.count - 2)
            let eased = samples[index] + (samples[index + 1] - samples[index]) * (progress - Double(index))
            worst = max(worst, abs(eased - position(at: Double(millisecond) / 1000)))
        }
        return worst
    }

    /// The samples of the easing: `minimumSegments` intervals, doubled until it is within `tolerance` of the spring.
    public var samples: [Double] {
        var segments = Self.minimumSegments
        var result = samples(segments: segments)
        while largestError(result) > Self.tolerance && segments < 1280 {
            segments *= 2
            result = samples(segments: segments)
        }
        return result
    }

    /// `linear(0, 0.1234, …, 1)`: the samples, evenly spaced, so the easing needs no percentages; 4 decimals.
    public var linearFunction: String {
        "linear(" + samples.map { DecimalFormat.fixed($0, decimals: 4, trimmingZeros: true) }.joined(separator: ", ")
            + ")"
    }
}
