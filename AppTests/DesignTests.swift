import Foundation
import HuggingNewsKit
import Testing
import UIKit
@testable import Attnwire

struct DesignTests {
    @Test func meterLevelsFollowTweetVolume() {
        #expect(AttentionMeter.level(tweets: 0) == 0)
        #expect(AttentionMeter.level(tweets: 1) == 1)
        #expect(AttentionMeter.level(tweets: 3) == 1)
        #expect(AttentionMeter.level(tweets: 17) == 3)
        #expect(AttentionMeter.level(tweets: 55) == 4)
        #expect(AttentionMeter.level(tweets: 1369) == 7)
        #expect(AttentionMeter.level(tweets: 50_000) == 7)
    }

    @Test func meterLevelNeverDecreases() {
        let levels = (0...2000).map { AttentionMeter.level(tweets: $0) }
        #expect(zip(levels, levels.dropFirst()).allSatisfy { $0 <= $1 })
    }

    /// Lit meter cells take the accent colour, so every accent must stand out from unlit cells (WCAG 3:1 for graphics).
    @Test(arguments: PreferencesValues.Accent.allCases)
    func litMeterCellsContrastWithUnlitCells(accent: PreferencesValues.Accent) {
        for style in [UIUserInterfaceStyle.light, .dark] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            let ratio = Self.contrast(accent.uiColor.resolvedColor(with: traits), UIColor.meterOff.resolvedColor(with: traits))
            #expect(ratio >= 3, "\(accent) in \(style == .dark ? "dark" : "light"): \(ratio):1")
        }
    }

    private static func contrast(_ a: UIColor, _ b: UIColor) -> Double {
        func luminance(_ c: UIColor) -> Double {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, alpha: CGFloat = 0
            c.getRed(&r, green: &g, blue: &b, alpha: &alpha)
            func lin(_ v: CGFloat) -> Double { let v = Double(v); return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
            return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
        }
        let (l1, l2) = (luminance(a), luminance(b))
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

    @Test func trendingCellsAreRelativeToTheTopEntity() {
        #expect(TrendingView.cells(15, most: 15) == 7)
        #expect(TrendingView.cells(11, most: 15) == 5)
        #expect(TrendingView.cells(7, most: 15) == 3)
        #expect(TrendingView.cells(1, most: 15) == 1)
        #expect(TrendingView.cells(0, most: 15) == 0)
    }

    @MainActor @Test func freshStoriesAreAnnouncedAsNew() throws {
        let json = #"{"slug":"s","title":"T","isFreshStory":true,"tweetCount":3}"#
        let fresh = try JSONDecoder.huggingNews.decode(StorySummary.self, from: Data(json.utf8))
        #expect(MetaLine.metaText(fresh).hasPrefix("New story"))
        let old = try JSONDecoder.huggingNews.decode(StorySummary.self, from: Data(json.replacingOccurrences(of: "true", with: "false").utf8))
        #expect(!MetaLine.metaText(old).contains("New"))
    }

    @Test func topicNamesReadAsWords() {
        #expect(TopicName.display("business") == "Business")
        #expect(TopicName.display("us-markets") == "US markets")
        #expect(TopicName.display("ai") == "AI")
        #expect(TopicName.display("global-markets") == "Global markets")
        #expect(TopicName.display("ai-compute-chips") == "Compute & Chips")
    }

    @Test func shortAges() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        #expect(ShortAge.format(now.addingTimeInterval(-30), now: now) == "now")
        #expect(ShortAge.format(now.addingTimeInterval(-5 * 60), now: now) == "5m")
        #expect(ShortAge.format(now.addingTimeInterval(-13 * 3600), now: now) == "13h")
        #expect(ShortAge.format(now.addingTimeInterval(-3 * 86_400), now: now) == "3d")
    }
}
