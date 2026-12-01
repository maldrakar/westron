// The Apple example of spec/patterns/loading.md, the pattern's code: below this comment, the document's swift block as
// it stands, which PatternExampleTests holds equal to this file. Change the two together.

import SwiftUI
import WestronUI

/// The content's place while a screen reads its content for the first time: nothing for the first second, then the
/// system's indicator where the content will stand; once the read has ended, what it came to: the content, an empty
/// state (the pattern `empty-state`) or the failure's status line (the pattern `errors`).
struct FirstRead<Content: View>: View {
    let isReading: Bool  // from the screen's first appearance until its read has ended
    @ViewBuilder let content: () -> Content  // what the read came to

    var body: some View {
        if isReading {
            ReadingIndicator()
        } else {
            content()
        }
    }
}

/// The system's indicator as it is, with no label, tint or style, centred in the room it is given. It takes that room
/// from the start, so that nothing moves when it shows, and shows only once the read has run for a second.
private struct ReadingIndicator: View {
    /// Under a second a person keeps their flow and needs no sign; a sign for a shorter wait only flickers.
    static let delay = Duration.seconds(1)  // westron-lint: allow no token holds this wait yet (G3, #194)
    @State private var isLong = false

    var body: some View {
        ProgressView()
            .opacity(isLong ? 1 : 0)
            .accessibilityHidden(!isLong)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .task {
                try? await Task.sleep(for: Self.delay)
                if !Task.isCancelled { isLong = true }
            }
    }
}

/// Runs work a person started and waits on, a deploy or a refresh, once at a time: `isRunning` holds true from the
/// start until the work has ended, for the `.loading(_:)` of the button that started it. The work returns how it
/// ended, in the product's words ("Deployed 9b3d07."), which is announced; or nil where the end tells itself, as a
/// failure's status line does (the pattern `errors`).
@MainActor
func perform(_ work: @MainActor () async -> String?, showing isRunning: Binding<Bool>) async {
    guard !isRunning.wrappedValue else { return }
    isRunning.wrappedValue = true
    let ending = await work()
    isRunning.wrappedValue = false
    if let ending { AccessibilityNotification.Announcement(ending).post() }
}

/// The button that starts work a person waits on. It loads from the press until the work has ended: it keeps its
/// label, takes no second press and says "Loading" (Button's contract), and the rest of the screen stays as it was.
struct WorkButton: View {
    let title: LocalizedStringKey  // a verb: "Deploy", "Refresh"
    let variant: ButtonVariant
    @Binding var isRunning: Bool  // the screen's own, so that a pull to refresh loads the same button
    let work: @MainActor () async -> String?

    var body: some View {
        Button(title) {
            Task { await perform(work, showing: $isRunning) }
        }
        .buttonStyle(variant, size: .m)
        .loading(isRunning)
    }
}
