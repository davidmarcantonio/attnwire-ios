import Foundation

/// Top-level destinations. Non-optional selection avoids the sidebarAdaptable invalid-selection crash.
enum AppSection: String, CaseIterable, Hashable, Codable, Sendable {
    case feed, tldr, trending, saved, search

    var title: String {
        switch self {
        case .feed: "Feed"
        case .tldr: "TL;DR"
        case .trending: "Trending"
        case .saved: "Saved"
        case .search: "Search"
        }
    }

    var systemImage: String {
        switch self {
        case .feed: "newspaper"
        case .tldr: "text.append"
        case .trending: "chart.line.uptrend.xyaxis"
        case .saved: "bookmark"
        case .search: "magnifyingglass"
        }
    }
}
