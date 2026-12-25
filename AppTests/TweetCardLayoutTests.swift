import Foundation
import HuggingNewsKit
import SwiftUI
import Testing
@testable import Attnwire

/// A handle has no spaces, so a squeezed column breaks it in the middle. A card with a long name and handle
/// must need no more lines for its author than one with a short handle.
@MainActor
struct TweetCardLayoutTests {
    /// At regular sizes the author takes at most two lines, or three at the largest of them.
    @Test(arguments: [(DynamicTypeSize.large, 2), (.xxxLarge, 3)], ["commentary", ""])
    func longHandleFitsItsLines(size: (DynamicTypeSize, Int), role: String) throws {
        let long = try height(name: "Odette Lumière", handle: "odette_lumiere_ai", role: role, size: size.0)
        let single = try height(name: "", handle: "o", role: "", size: size.0)
        let traits = UITraitCollection(preferredContentSizeCategory: .init(size.0))
        let line = UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: traits).lineHeight
        // A single line already gets the 44 pt of the Open on X button. 4 pt more for the role's capsule.
        let allowed = single + max(0, (line + 2) * CGFloat(size.1) + 4 - 44)
        #expect(long <= allowed, "\(long) vs \(allowed) at \(size.0)")
    }

    /// At accessibility sizes each part has its own line, whatever its length.
    @Test(arguments: [DynamicTypeSize.accessibility3, .accessibility5], ["commentary", ""])
    func longHandleStaysOnOneLine(size: DynamicTypeSize, role: String) throws {
        let long = try height(name: "Odette Lumière", handle: "odette_lumiere_ai", role: role, size: size)
        let short = try height(name: "Odette Lumière", handle: "odette_lum", role: role, size: size)
        #expect(long <= short + 1, "\(long) vs \(short) at \(size)")
    }

    private func height(name: String, handle: String, role: String, size: DynamicTypeSize) throws -> CGFloat {
        let json = """
        {"tweetId":"1","authorHandle":"\(handle)","authorDisplayName":"\(name)","role":"\(role)","text":"Hi",
         "url":"https://x.com/a/status/1","tweetedAt":"2025-11-28T05:39:25.000Z"}
        """
        let tweet = try JSONDecoder.huggingNews.decode(Tweet.self, from: Data(json.utf8))
        let host = UIHostingController(rootView: TweetCard(tweet: tweet).environment(\.dynamicTypeSize, size))
        // An iPhone 18 Pro's story column.
        return host.sizeThatFits(in: CGSize(width: 370, height: 10_000)).height
    }
}
