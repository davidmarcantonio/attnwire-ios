import Foundation

enum AppLinks {
    static let site = URL(string: "https://huggingnews.com")!
    /// The API keys tab of HuggingNews's Clerk account portal (checked signed-in 2026-11-29).
    /// Signed out, the portal shows its sign-in page first and then returns here.
    static let keyPage = URL(string: "https://accounts.huggingnews.com/user/api-keys")!
    static let privacy = URL(string: "https://huggingnews.com/privacy")!
    /// Attnwire's own support and privacy pages (GitHub Pages, repo davidmarcantonio/attnwire).
    /// Must match the Support URL and Privacy Policy URL in docs/appstore/metadata.json.
    static let support = URL(string: "https://davidmarcantonio.github.io/attnwire/")!
    static let appPrivacy = URL(string: "https://davidmarcantonio.github.io/attnwire/privacy/")!
    static let iCloudDefaultsKey = "iCloudSyncEnabled"
}
