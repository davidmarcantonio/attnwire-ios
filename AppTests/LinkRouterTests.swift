import Foundation
import Testing
@testable import Attnwire

struct LinkRouterTests {
    let article = URL(string: "https://www.bloomberg.com/news/articles/abc")!
    func prefs(_ change: (inout PreferencesValues) -> Void = { _ in }) -> PreferencesValues {
        var p = PreferencesValues(); change(&p); return p
    }

    @Test func readerWhenPreferenceOn() {
        #expect(LinkRouter.route(article, prefs: prefs()) == .reader(article))
    }

    @Test func inAppWhenReaderOff() {
        #expect(LinkRouter.route(article, prefs: prefs { $0.openInReader = false }) == .inApp(article))
    }

    @Test func safariPreferenceOpensExternally() {
        #expect(LinkRouter.route(article, prefs: prefs { $0.openLinksIn = .safari }) == .safari(article))
    }

    @Test func xLinkGoesToXAppWhenEnabled() {
        for s in ["https://x.com/a/status/1", "https://twitter.com/a/status/1", "https://www.x.com/a"] {
            let u = URL(string: s)!
            #expect(LinkRouter.route(u, prefs: prefs()) == .xApp(u))
        }
    }

    @Test func xLinkStaysInAppWhenDisabled() {
        let u = URL(string: "https://x.com/a/status/1")!
        #expect(LinkRouter.route(u, prefs: prefs { $0.openXInApp = false }) == .inApp(u))
    }

    @Test func shortLinksAndSiteSkipReader() {
        let tco = URL(string: "https://t.co/abc")!
        let site = URL(string: "https://huggingnews.com/business/x")!
        #expect(LinkRouter.route(tco, prefs: prefs()) == .inApp(tco))
        #expect(LinkRouter.route(site, prefs: prefs()) == .inApp(site))
    }

    @Test func nonHTTPSchemesRejected() {
        for s in ["javascript:alert(1)", "file:///etc/passwd", "ftp://example.com/x", "tel:123"] {
            #expect(LinkRouter.route(URL(string: s)!, prefs: prefs()) == .rejected)
        }
    }

    @Test func signInPageOpensInAppNotReader() {
        #expect(AppLinks.keyPage.host() == "accounts.huggingnews.com")
        #expect(LinkRouter.route(AppLinks.keyPage, prefs: prefs()) == .inApp(AppLinks.keyPage))
    }

    /// Aikido 1270222717: plain-HTTP links are upgraded to HTTPS before any browser or universal-link dispatch.
    @Test func httpLinksAreUpgradedToHTTPS() {
        let http = URL(string: "http://www.bloomberg.com/news/articles/abc?x=1#frag")!
        let https = URL(string: "https://www.bloomberg.com/news/articles/abc?x=1#frag")!
        #expect(LinkRouter.route(http, prefs: prefs()) == .reader(https))
        #expect(LinkRouter.route(http, prefs: prefs { $0.openLinksIn = .safari }) == .safari(https))
        let x = URL(string: "http://x.com/a/status/1")!
        #expect(LinkRouter.route(x, prefs: prefs()) == .xApp(URL(string: "https://x.com/a/status/1")!))
        #expect(LinkRouter.secured(URL(string: "http://example.com:80/a")!) == URL(string: "https://example.com/a")!)
    }

    @Test func tweetTextLinksRouteOverHTTPS() throws {
        let text = TweetText.attributed("read http://example.com/story now", highlight: nil)
        let link = try #require(text.runs.compactMap(\.link).first)
        guard case .reader(let routed) = LinkRouter.route(link, prefs: prefs()) else { Issue.record("not reader"); return }
        #expect(routed.scheme == "https")
    }
}
