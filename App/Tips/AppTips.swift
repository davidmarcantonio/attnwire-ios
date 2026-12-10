import SwiftUI
import TipKit

/// One-time hints for features that are easy to miss. TipKit shows at most one a day and never repeats a tip
/// once it's closed or the feature has been used.
enum AppTips {
    /// Counted each time a story opens, so the later tips wait until someone has read a few.
    nonisolated static let storyOpened = Tips.Event(id: "storyOpened")

    /// Sets up TipKit at launch. UI tests hide every tip unless `-UITestShowTips` asks for all of them.
    static func configure(arguments: [String] = ProcessInfo.processInfo.arguments) {
        if arguments.contains("-UITestShowTips") {
            try? Tips.resetDatastore()
            Tips.showAllTipsForTesting()
        } else if arguments.contains("-UITestStubAPI") {
            Tips.hideAllTipsForTesting()
        }
        try? Tips.configure([.displayFrequency(.daily)])
    }

    /// Story page: section headings fold and open, and each story keeps its own choice.
    struct FoldSections: Tip {
        var title: Text { Text("Fold what you skip") }
        var message: Text? { Text("Tap Timeline or Tweets to fold or open it. Each story remembers your choice.") }
        var image: Image? { Image(systemName: "chevron.up.chevron.down") }
    }

    /// Story page, after a few stories: the section order and starting tweet list are settings.
    struct StoryPageSettings: Tip {
        var title: Text { Text("Set up the story page") }
        var message: Text? { Text("In Settings > Story Page, put Tweets above Timeline or start with key tweets only.") }
        var image: Image? { Image(systemName: "slider.horizontal.3") }
        var rules: [Rule] { #Rule(AppTips.storyOpened) { $0.donations.count >= 3 } }
    }

    /// Feed: the default swipe actions. Only shown while both swipes are unchanged.
    struct SwipeActions: Tip {
        var title: Text { Text("Swipe to save or mark read") }
        var message: Text? { Text("Swipe a story right to save it, or left to mark it read. Change either in Settings > Gestures.") }
        var image: Image? { Image(systemName: "hand.draw") }
    }

    /// Feed, once someone has read a few stories and has no favorites yet.
    struct FavoriteTopics: Tip {
        @Parameter static var hasFavorites: Bool = false
        var title: Text { Text("Pin the topics you follow") }
        var message: Text? { Text("Add favorite topics in Settings > Feed. They become one-tap shortcuts at the top of the feed.") }
        var image: Image? { Image(systemName: "pin") }
        var rules: [Rule] {
            #Rule(Self.$hasFavorites) { $0 == false }
            #Rule(AppTips.storyOpened) { $0.donations.count >= 3 }
        }
    }
}
