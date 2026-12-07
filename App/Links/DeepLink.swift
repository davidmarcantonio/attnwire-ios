import Foundation

/// `attnwire://` links opened from the widget (and later from Shortcuts).
/// `attnwire://tldr`, `attnwire://saved`, `attnwire://story/<slug>`, `attnwire://topic/<slug>`,
/// `attnwire://search?q=<text>`.
nonisolated enum DeepLink: Equatable {
    case tldr
    case saved
    case story(String)
    case topic(String)
    case search(String)

    var url: URL {
        var parts = URLComponents()
        parts.scheme = "attnwire"
        switch self {
        case .tldr: parts.host = "tldr"
        case .saved: parts.host = "saved"
        case .story(let slug): parts.host = "story"; parts.path = "/" + slug
        case .topic(let slug): parts.host = "topic"; parts.path = "/" + slug
        case .search(let text): parts.host = "search"; parts.queryItems = [URLQueryItem(name: "q", value: text)]
        }
        return parts.url!
    }

    /// Slugs are lowercase words and hyphens; anything else is refused rather than passed to the API.
    private static func validSlug(_ slug: String) -> Bool {
        !slug.isEmpty && slug.count <= 200 && slug.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" }
    }

    init?(_ url: URL) {
        guard url.scheme?.lowercased() == "attnwire" else { return nil }
        switch url.host()?.lowercased() {
        case "tldr":
            self = .tldr
        case "saved":
            self = .saved
        case "story", "topic":
            let slug = url.pathComponents.dropFirst().first ?? ""
            guard Self.validSlug(slug) else { return nil }
            self = url.host()?.lowercased() == "story" ? .story(slug) : .topic(slug)
        case "search":
            let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "q" }?.value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !q.isEmpty, q.count <= 200 else { return nil }
            self = .search(q)
        default:
            return nil
        }
    }
}
