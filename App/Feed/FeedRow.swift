import HuggingNewsKit
import SwiftUI

struct FeedRow: View {
    let story: StorySummary
    let isRead: Bool
    let density: PreferencesValues.Density
    var showTickers = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityDifferentiateWithoutColor) private var noColorOnly

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            if !typeSize.isAccessibilitySize {
                // The meter sits in the gutter where the rank number used to be, level with the first line.
                AttentionMeter(tweets: story.tweetCount)
                    .padding(.top, density == .compact ? 3 : 5)
                    .opacity(isRead ? 0.45 : 1)
            }
            VStack(alignment: .leading, spacing: density == .compact ? 3 : 6) {
                // Read state is dimming; with Differentiate Without Color it also gets a checkmark.
                (isRead && noColorOnly ? Text("\(Image(systemName: "checkmark.circle")) \(story.title)") : Text(story.title))
                    .font(density == .compact ? .headline : .title3.weight(.semibold))
                    .foregroundStyle(isRead ? .secondary : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                MetaLine(story: story, showTickers: showTickers)
            }
        }
        .padding(.vertical, density == .compact ? 4 : 8)
        .frame(minHeight: 44)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(MetaLine.accessibilityText(story) + (isRead ? ". Read" : ""))
    }
}
