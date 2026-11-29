import SwiftUI
import WestronUI

// The catalog entry of the pattern spec/patterns/loading.md (decisions/0018, stage 2): the pattern's own example
// (Loading.swift) with three samples of a technical product, on the canvas at the page margin. The pilot has no wait
// to show: its store is local and answers at once (the pattern's "When to use").
//
// The first is an action in flight: the service "api-gateway" and its "Deploy", which loads for two seconds and then
// runs the next version. The second is a screen's first read: "Deployments", read in the content's place, nothing for
// the first second, then the system's indicator, then the content after three seconds in all. The third is a refresh
// over what is shown: "Builds" and its "Refresh", and on iOS the system's pull to refresh on the page's scroll view;
// the builds stay while it runs, and a new one comes at its end.
//
// The page is still as it appears, so that the screenshots and the audit see it settled: the deployments have been
// read already, as on a screen opened before. "Reopen Deployments", the catalog's own control at the page's end, shows
// the screen anew and starts its first read, for the UI test. Launched with `-WestronLoadingEnds <end>`, that read ends
// in `content` (the default), `empty` (the pattern `empty-state`), `failed` (the pattern `errors`, whose retry
// succeeds after three seconds) or `never`; `never` keeps Deploy and Refresh running too, for a picture and an audit of
// every wait at once. Launched with `-WestronLoadingWorkEndsOnRequest`, each timed work of the page, the deploy, the
// refresh and the read with its retry, lasts until its button "End the deploy", "End the refresh" or "End the read",
// drawn after "Reopen Deployments" with that flag alone, is pressed, rather than its seconds, so that a UI test reads
// the work while it runs on a machine of any speed; a button ends every run of its work that waits, and is enabled
// only while one does. That code is the page's, not the pattern's example (Loading.swift).
//
// No Rule parts the samples, as on the pattern `errors`' entry: drawn here, Rule would put this entry in the
// pull-request audit of every change to Rule (`fan_out_limit` in tools/apple/audit-scope.sh). The samples are told
// apart by their space and their headings. The entry draws two other patterns' catalog code, `EmptyState` and
// `StatusLine`, so a change to Patterns/EmptyState/ or Patterns/Errors/ audits this entry too (audit-scope.sh follows
// a pattern's users, as it does a component page's).

extension CatalogEntry {
    static let loading = CatalogEntry(id: "loading", title: "Pattern: loading", section: .patterns) {
        LoadingPage()
    }
}

/// The samples' words, a technical product's.
enum LoadingSample {
    static let service = "api-gateway"
    /// The versions each deploy runs in turn.
    static let versions = ["4f2c1e", "9b3d07", "c5a913"]
    static func running(_ version: String) -> String { "Running \(version)" }
    static func deployed(_ version: String) -> String { "Deployed \(version)." }
    static let deployments = ["4f2c1e · Deployed today", "a81c55 · Deployed yesterday", "77e0b2 · Deployed Mon"]
    static let builds = ["#41 · main", "#40 · main"]
    static let newBuild = "#42 · main"
    static let refreshed = "1 new build."
    /// The empty state's words, the pattern `empty-state`'s.
    static let emptyTitle = "No deployments yet"
    static let emptyMessage = "Each deployment of this service will show up here."
    /// The failure's sentence, the pattern `errors`'.
    static let notLoaded = "The deployments could not be loaded."
    static let reopen = "Reopen Deployments"
    /// How long the first read and each work take.
    static let read = Duration.seconds(3)
    static let work = Duration.seconds(2)
    /// How the reopened read ends, `-WestronLoadingEnds <end>`.
    static let end: LoadingEnd = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let flag = arguments.firstIndex(of: "-WestronLoadingEnds"), flag + 1 < arguments.count else {
            return .content
        }
        return LoadingEnd(rawValue: arguments[flag + 1]) ?? .content
    }()
    /// Whether each work lasts until its end button is pressed, rather than its seconds.
    static let workEndsOnRequest = ProcessInfo.processInfo.arguments.contains("-WestronLoadingWorkEndsOnRequest")

    /// Waits `duration`, or for good when the page is launched to end in `never`.
    static func wait(_ duration: Duration) async {
        try? await Task.sleep(for: end == .never ? .seconds(86_400) : duration)
    }
}

/// What the page's first read comes to: the three ends of the pattern, or no end.
enum LoadingEnd: String {
    case content
    case empty
    case failed
    case never
}

/// The page's timed work, which `-WestronLoadingWorkEndsOnRequest` holds until its button ends it.
enum LoadingWork: CaseIterable {
    case deploy
    case refresh
    case read  // the first read, and the failed read's retry

    /// How long it takes without the flag.
    var duration: Duration {
        switch self {
        case .deploy, .refresh: LoadingSample.work
        case .read: LoadingSample.read
        }
    }

    /// The words of the button that ends it, with `-WestronLoadingWorkEndsOnRequest`.
    var endTitle: String {
        switch self {
        case .deploy: "End the deploy"
        case .refresh: "End the refresh"
        case .read: "End the read"
        }
    }
}

/// The three samples, live.
struct LoadingPage: View {
    @State private var deploys = 0
    @State private var isDeploying = false
    @State private var isReading = false
    @State private var readEnd = LoadingEnd.content
    @State private var builds = LoadingSample.builds
    @State private var isRefreshing = false
    /// The runs of each work that wait for its end button, with `-WestronLoadingWorkEndsOnRequest`.
    @State private var waiting: [LoadingWork: [CheckedContinuation<Void, Never>]] = [:]
    @Environment(\.dynamicTypeSize) private var textSize
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: .space.betweenGroups) {
                // An action in flight.
                VStack(alignment: .leading, spacing: .space.withinGroup) {
                    heading(LoadingSample.service)
                    line {
                        Text(verbatim: LoadingSample.running(version(deploys)))
                            .textRole(.body.regular)
                            .foregroundStyle(.text.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        WorkButton(title: "Deploy", variant: .primary, isRunning: $isDeploying, work: deploy)
                    }
                }
                // A screen's first read.
                VStack(alignment: .leading, spacing: .space.withinGroup) {
                    heading("Deployments")
                    FirstRead(isReading: isReading) {
                        switch readEnd {
                        case .content, .never:
                            rows(LoadingSample.deployments)
                        case .empty:
                            EmptyState(
                                icon: .tray, category: nil, title: LoadingSample.emptyTitle,
                                message: LoadingSample.emptyMessage)
                        case .failed:
                            StatusLine(
                                sentence: LoadingSample.notLoaded,
                                action: StatusAction(title: "Try again", run: readAgain))
                        }
                    }
                }
                // A refresh over what is shown.
                VStack(alignment: .leading, spacing: .space.withinGroup) {
                    line {
                        heading("Builds")
                            .frame(maxWidth: .infinity, alignment: .leading)
                        WorkButton(title: "Refresh", variant: .secondary, isRunning: $isRefreshing, work: refresh)
                    }
                    rows(builds)
                }
                // The catalog's own control: the deployments' screen shown anew.
                Button(LoadingSample.reopen, action: reopen)
                    .buttonStyle(.tertiary, size: .s)
                if LoadingSample.workEndsOnRequest {
                    // Only with the flag, so that the screenshots and the audit see the samples alone.
                    ForEach(LoadingWork.allCases, id: \.self) { work in
                        Button(work.endTitle) { end(work) }
                            .buttonStyle(.tertiary, size: .s)
                            .disabled(waiting[work, default: []].isEmpty)
                    }
                }
            }
            .padding(.horizontal, pageMargin)
            .padding(.vertical, .space.betweenGroups)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // The system's pull to refresh, on iOS: it runs the same refresh, and loads the same button.
        .refreshable { await perform(refresh, showing: $isRefreshing) }
        .background(.background.canvas)
    }

    private func heading(_ words: String) -> some View {
        Text(verbatim: words)
            .textRole(.heading.small)
            .foregroundStyle(.text.primary)
            .accessibilityAddTraits(.isHeader)
    }

    private func rows(_ words: [String]) -> some View {
        VStack(alignment: .leading, spacing: .space.withinGroup) {
            ForEach(words, id: \.self) { row in
                Text(verbatim: row)
                    .textRole(.body.regular)
                    .foregroundStyle(.text.primary)
            }
        }
    }

    private func version(_ deploys: Int) -> String {
        LoadingSample.versions[deploys % LoadingSample.versions.count]
    }

    /// Waits as long as `work` takes, or with `-WestronLoadingWorkEndsOnRequest` until its end button is pressed.
    private func wait(for work: LoadingWork) async {
        if LoadingSample.workEndsOnRequest {
            await withCheckedContinuation { waiting[work, default: []].append($0) }
        } else {
            await LoadingSample.wait(work.duration)
        }
    }

    /// Ends every run of `work` that waits for its end button.
    private func end(_ work: LoadingWork) {
        let runs = waiting[work, default: []]
        waiting[work] = nil
        runs.forEach { $0.resume() }
    }

    /// The deploy: after two seconds the service runs the next version, and the end is told.
    private func deploy() async -> String? {
        await wait(for: .deploy)
        deploys += 1
        return LoadingSample.deployed(version(deploys))
    }

    /// The refresh: after two seconds one new build comes, at the top, the first time; the builds stay meanwhile.
    private func refresh() async -> String? {
        await wait(for: .refresh)
        guard !builds.contains(LoadingSample.newBuild) else { return "No new build." }
        builds.insert(LoadingSample.newBuild, at: 0)
        return LoadingSample.refreshed
    }

    /// The deployments' screen shown anew: its first read runs, and ends as the page was launched to end.
    private func reopen() {
        guard !isReading else { return }
        isReading = true
        Task {
            await wait(for: .read)
            readEnd = LoadingSample.end
            isReading = false
        }
    }

    /// The failed read's retry, the pattern `errors`' rule 6: it succeeds after three seconds, as long as the first read,
    /// so that the UI test can look for the indicator while it runs, past the pattern's delay.
    private func readAgain() async {
        await wait(for: .read)
        readEnd = .content
    }

    private func line<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let layout =
            textSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: .space.withinGroup))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: .space.withinGroup))
        return layout(content)
    }

    private var pageMargin: CGFloat {
        #if os(iOS)
            sizeClass == .compact ? .space.page.narrow : .space.page.wide
        #else
            .space.page.wide
        #endif
    }
}
