import Foundation
import HuggingNewsKit
import Observation
import WidgetKit

@Observable final class TLDRModel {
    enum State: Equatable { case loading, loaded, notYetAvailable, offline, failed }

    private(set) var tldr: TLDR?
    private(set) var state: State = .loading
    private(set) var isStale = false
    private(set) var fetchedAt: Date?
    @ObservationIgnored private let api: APIClient

    init(api: APIClient) { self.api = api }

    /// Hands the fresh TL;DR to the widget, and reloads it only when the bullets actually changed.
    static func shareWithWidget(_ tldr: TLDR, fetchedAt: Date, url: URL? = WidgetTLDRStore.defaultURL) {
        let shared = WidgetTLDR(tldr, fetchedAt: fetchedAt)
        let changed = !shared.sameContent(as: WidgetTLDRStore.load(from: url))
        WidgetTLDRStore.save(shared, to: url)
        if changed { WidgetCenter.shared.reloadTimelines(ofKind: "TLDRWidget") }
    }

    /// Store screenshot runs (`-UITestStubAPI`) stamp the widget's copy 9:41, matching the overridden status bar.
    /// The next 9:41 at or after now, so the widget still treats the fixture copy as fresh and never fetches.
    static func widgetFetchedAt(_ date: Date, stub: Bool = ProcessInfo.processInfo.arguments.contains("-UITestStubAPI")) -> Date {
        guard stub, let today = Calendar.current.date(bySettingHour: 9, minute: 41, second: 0, of: date) else { return date }
        return today >= date ? today : Calendar.current.date(byAdding: .day, value: 1, to: today) ?? date
    }

    func load() async {
        do {
            let result = try await api.cachedTLDR()
            tldr = result.value
            isStale = result.isStale
            fetchedAt = result.fetchedAt
            state = .loaded
            if !result.isStale { Self.shareWithWidget(result.value, fetchedAt: Self.widgetFetchedAt(result.fetchedAt)) }
        } catch APIError.notYetAvailable {
            state = .notYetAvailable
        } catch APIError.offline, APIError.timeout {
            state = tldr == nil ? .offline : .loaded
            isStale = true
        } catch {
            state = tldr == nil ? .failed : .loaded
        }
    }
}
