import Foundation

enum LinkDestination: Equatable {
    /// Safari view opened straight into Reader (articles, when "Open Articles in Reader" is on).
    case reader(URL)
    /// System in-app browser.
    case inApp(URL)
    /// Hand off to Safari.
    case safari(URL)
    /// Try the X app via universal link; fall back to in-app if it isn't installed.
    case xApp(URL)
    case rejected
}

enum LinkRouter {
    static let xHosts: Set<String> = ["x.com", "twitter.com", "mobile.twitter.com", "t.co"]
    static let siteHosts: Set<String> = ["huggingnews.com"]

    static func route(_ original: URL, prefs: PreferencesValues) -> LinkDestination {
        guard let url = secured(original), let host = url.host()?.lowercased() else { return .rejected }
        let bareHost = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host

        if xHosts.contains(bareHost), bareHost != "t.co", prefs.openXInApp { return .xApp(url) }
        if prefs.openLinksIn == .safari { return .safari(url) }
        // Our own source site (and its sign-in subdomain) and X pages aren't articles: Reader would strip them.
        let isSite = siteHosts.contains(bareHost) || siteHosts.contains { bareHost.hasSuffix("." + $0) }
        if isSite || xHosts.contains(bareHost) { return .inApp(url) }
        return prefs.openInReader ? .reader(url) : .inApp(url)
    }

    /// Web links only, always over HTTPS: `http` links from the API or tweet text are upgraded so they
    /// can't be tampered with in transit. Anything else (javascript:, file:, tel:…) is refused.
    static func secured(_ url: URL) -> URL? {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let scheme = parts.scheme?.lowercased(), scheme == "https" || scheme == "http",
              parts.host?.isEmpty == false else { return nil }
        guard scheme == "http" else { return url }
        parts.scheme = "https"
        if parts.port == 80 { parts.port = nil }
        return parts.url
    }
}
