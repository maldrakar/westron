// Hand-written. Inserted-row entry transition for ListRow (spec/components/list-row/decisions/0007, #337):
// `.listRowAnimatesInsertion(_:)` unfolds a newly inserted row (`ListRow` or an inline field row standing in for one
// during creation) from height 0 to its natural height while fading opacity from 0 to 1 on `motion.enter`
// (`motion.fade` at full natural height under Reduce Motion), with zero resting pixel change and zero steady-state
// scroll overhead once settled.

import SwiftUI

extension View {
    /// Unfolds a newly inserted row (`ListRow` or a product's inline field row standing in for a `ListRow` during
    /// creation) vertically from height `0` to its natural height while fading opacity from `0` to `1` on
    /// `motion.enter` (`motion.fade` at full natural height under Reduce Motion) (the contract's `context`,
    /// `animatesInsertion`).
    ///
    /// Apply this modifier directly to the newly inserted row view: it wraps the modified view directly in a stateful
    /// layout and vertical-only clip shape rather than cascading through the environment. While active, the child is
    /// measured and placed at its full natural height from frame 0 so view identity stays unbroken, clipped vertically
    /// only with horizontal bleed `space.800` so outer focus rings and leading tiles never clip horizontally. Once
    /// settled, or when `animatesInsertion` is `false`, layout and clipping pass straight through with zero resting
    /// pixel change and zero steady-state scroll overhead; clearing `animatesInsertion` snaps immediately to settled
    /// with animations disabled so it never reverse-animates. Off by default.
    ///
    /// - Parameter animatesInsertion: Whether the modified row view unfolds on insertion; `false` passes layout and
    ///   drawing straight through without animating.
    public func listRowAnimatesInsertion(_ animatesInsertion: Bool = true) -> some View {
        modifier(ListRowInsertionHostModifier(animatesInsertion: animatesInsertion))
    }
}

/// Pure calculations for `ListRow`'s opt-in inserted-row entry transition (`listRowAnimatesInsertion(_:)`).
enum ListRowInsertionMetrics: Sendable {
    /// Animation driving the row's reveal `progress` (`0 -> 1`): westron's `.enter` spring under normal motion and
    /// `.fade` under Reduce Motion.
    static func revealAnimation(reduceMotion: Bool) -> Animation {
        reduceMotion ? .fade : .enter
    }

    /// Fallback settle delay when a headless test host does not fire display-link `withAnimation` completion callbacks,
    /// composed strictly from westron transition tokens and longer than `motion.enter`'s `.removed` settle tail.
    static func fallbackSettleDuration(reduceMotion: Bool) -> Double {
        reduceMotion
            ? Westron.Transition.fade.duration
            : Westron.Transition.enter.duration + Westron.Transition.reveal.duration
    }

    /// Clamped opacity `[0, 1]` for a given `progress`, guarding against spring overshoot above `1` or undershoot
    /// below `0`.
    static func opacity(progress: CGFloat) -> Double {
        Double(min(max(progress, .zero), 1))
    }

    /// Revealed container height for a row of `naturalHeight` at `progress`: full `naturalHeight` immediately under
    /// Reduce Motion (zero vertical travel), and `naturalHeight * max(0, progress)` under normal motion.
    static func revealedHeight(naturalHeight: CGFloat, progress: CGFloat, reduceMotion: Bool) -> CGFloat {
        let clampedNatural = max(.zero, naturalHeight)
        if reduceMotion {
            return clampedNatural
        }
        return clampedNatural * max(.zero, progress)
    }
}

/// Stateful host driving the reveal progress (`0 -> 1`), animation completion settle, structured fallback settle task,
/// and instant non-animated reset when `animatesInsertion` turns `false`.
private struct ListRowInsertionHostModifier: ViewModifier {
    let animatesInsertion: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: CGFloat
    @State private var isSettled: Bool
    @State private var animationGeneration: UInt64 = 0
    @State private var fallbackTask: Task<Void, Never>?

    init(animatesInsertion: Bool) {
        self.animatesInsertion = animatesInsertion
        _progress = State(initialValue: animatesInsertion ? .zero : 1)
        _isSettled = State(initialValue: !animatesInsertion)
    }

    private var isActive: Bool {
        animatesInsertion && !isSettled
    }

    func body(content: Content) -> some View {
        content
            .modifier(
                ListRowInsertionRevealModifier(
                    progress: isActive ? progress : 1,
                    isActive: isActive,
                    reduceMotion: reduceMotion
                )
            )
            .onAppear {
                if isActive {
                    startReveal()
                }
            }
            .onChange(of: animatesInsertion) { _, newValue in
                if newValue {
                    restartReveal()
                } else {
                    cancelAndSnapSettled()
                }
            }
            .onDisappear {
                fallbackTask?.cancel()
                fallbackTask = nil
            }
    }

    private func startReveal() {
        animationGeneration &+= 1
        let generation = animationGeneration
        runRevealAnimation(generation: generation)
    }

    private func restartReveal() {
        animationGeneration &+= 1
        let generation = animationGeneration
        fallbackTask?.cancel()
        fallbackTask = nil
        var reset = Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) {
            progress = .zero
            isSettled = false
        }
        // Yield once on the main actor so SwiftUI commits progress = 0 before starting the 0 -> 1 animation.
        fallbackTask = Task { @MainActor in
            await Task.yield()
            guard !Task.isCancelled, animatesInsertion, !isSettled, animationGeneration == generation else { return }
            runRevealAnimation(generation: generation)
        }
    }

    private func runRevealAnimation(generation: UInt64) {
        fallbackTask?.cancel()
        withAnimation(ListRowInsertionMetrics.revealAnimation(reduceMotion: reduceMotion), completionCriteria: .removed)
        {
            progress = 1
        } completion: {
            MainActor.assumeIsolated {
                settle(generation: generation)
            }
        }
        let fallbackSeconds = ListRowInsertionMetrics.fallbackSettleDuration(reduceMotion: reduceMotion)
        fallbackTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(fallbackSeconds))
            guard !Task.isCancelled else { return }
            settle(generation: generation)
        }
    }

    private func settle(generation: UInt64) {
        guard animationGeneration == generation else { return }
        fallbackTask?.cancel()
        fallbackTask = nil
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            progress = 1
            isSettled = true
        }
    }

    private func cancelAndSnapSettled() {
        animationGeneration &+= 1
        fallbackTask?.cancel()
        fallbackTask = nil
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            progress = 1
            isSettled = true
        }
    }
}

/// Animatable reveal wrapper interpolating `progress` across display frames while unfolding the row vertically
/// (`0 -> naturalHeight`) with vertical-only clipping and clamped opacity (`0 -> 1`).
private struct ListRowInsertionRevealModifier: ViewModifier, Animatable {
    nonisolated var progress: CGFloat
    let isActive: Bool
    let reduceMotion: Bool

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        ListRowInsertionRevealLayout(
            progress: progress,
            isActive: isActive,
            reduceMotion: reduceMotion
        ) {
            content
        }
        .clipShape(
            ListRowInsertionClipShape(
                clipsVertically: isActive && !reduceMotion,
                bleed: .space800
            )
        )
        .opacity(isActive ? ListRowInsertionMetrics.opacity(progress: progress) : 1)
    }
}

/// Clips only vertically `[minY, maxY]` during active row unfold while bleeding horizontally by `space.800` so outer
/// focus rings and leading tiles never clip; expands on all four sides once settled so steady-state rows never clip.
struct ListRowInsertionClipShape: Shape {
    let clipsVertically: Bool
    let bleed: CGFloat

    func path(in rect: CGRect) -> Path {
        if clipsVertically {
            Path(
                CGRect(
                    x: rect.minX - bleed,
                    y: rect.minY,
                    width: rect.width + bleed + bleed,
                    height: max(.zero, rect.height)
                )
            )
        } else {
            Path(rect.insetBy(dx: -bleed, dy: -bleed))
        }
    }
}

/// Passes sizing and placement straight through when inactive/settled; while active, measures the child at
/// unconstrained height (cached per width within the pass), places it at full natural height from frame 0, and reports
/// `ListRowInsertionMetrics.revealedHeight(...)`.
struct ListRowInsertionRevealLayout: Layout {
    struct Cache {
        var width: CGFloat?
        var naturalSize: CGSize?
    }

    let progress: CGFloat
    let isActive: Bool
    let reduceMotion: Bool

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = Cache()
    }

    private func measureNatural(width: CGFloat?, child: LayoutSubview, cache: inout Cache) -> CGSize {
        if let cached = cache.naturalSize, cache.width == width {
            return cached
        }
        let size = child.sizeThatFits(ProposedViewSize(width: width, height: nil))
        cache.width = width
        cache.naturalSize = size
        return size
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        guard let child = subviews.first else { return .zero }
        guard isActive else {
            return child.sizeThatFits(proposal)
        }
        let natural = measureNatural(width: proposal.width, child: child, cache: &cache)
        let height = ListRowInsertionMetrics.revealedHeight(
            naturalHeight: natural.height,
            progress: progress,
            reduceMotion: reduceMotion
        )
        return CGSize(width: natural.width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        guard let child = subviews.first else { return }
        guard isActive else {
            child.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
            return
        }
        let natural = measureNatural(width: bounds.width, child: child, cache: &cache)
        child.place(
            at: bounds.origin,
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: natural.height)
        )
    }
}
