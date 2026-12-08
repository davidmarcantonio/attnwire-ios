import HuggingNewsKit
import SwiftUI

/// Earlier versions and follow-ups, oldest first, as a dot timeline. Tap a version to open it.
/// The heading folds the list away; the choice is saved as `timelineDisplay`, so it sticks across stories and devices.
struct TimelineSection: View {
    let chain: [StorySummary]
    let isCurrent: (StorySummary) -> Bool
    let rotorSpace: Namespace.ID

    @Environment(Preferences.self) private var prefs
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var expanded: Bool { prefs.values.timelineDisplay.isExpanded(versions: chain.count) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading
                .padding(.bottom, expanded ? 8 : 0)
            if expanded {
                ForEach(Array(chain.enumerated()), id: \.element.slug) { index, item in
                    row(item, isLast: index == chain.count - 1)
                        .accessibilityRotorEntry(id: "tl-\(item.slug)", in: rotorSpace)
                }
            }
        }
    }

    private var heading: some View {
        let detail = "\(chain.count) versions"
        return Button(action: toggle) {
            SectionTitle(title: "Timeline", systemImage: "point.topleft.down.to.point.bottomright.curvepath",
                         detail: detail, trailingSymbol: expanded ? "chevron.down" : "chevron.right")
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // SwiftUI has no expanded-state trait, so the state is the value VoiceOver reads after the label.
        .accessibilityLabel("Timeline, \(detail)")
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")
        .accessibilityHint(expanded ? "Hides the versions" : "Shows the versions")
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("timeline-toggle")
    }

    private func toggle() {
        let next: PreferencesValues.TimelineDisplay = expanded ? .collapsed : .expanded
        if reduceMotion { prefs.values.timelineDisplay = next }
        else { withAnimation(.snappy) { prefs.values.timelineDisplay = next } }
    }

    @ViewBuilder private func row(_ item: StorySummary, isLast: Bool) -> some View {
        let current = isCurrent(item)
        let label = HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Image(systemName: current ? "largecircle.fill.circle" : "circle.fill")
                    .font(current ? .body : .caption2)
                    .foregroundStyle(current ? Color.accentColor : Color.secondary)
                    .frame(width: 22, height: 22)
                if !isLast {
                    Rectangle().fill(.quaternary).frame(width: 2).frame(maxHeight: .infinity)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.weight(current ? .semibold : .regular))
                    .foregroundStyle(current ? .primary : .secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    if current { Text("Current").fontWeight(.semibold).foregroundStyle(Color.accentColor) }
                    if let date = item.publishedAt { Text(date, format: .relative(presentation: .named)) }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.bottom, isLast ? 0 : 14)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44, alignment: .top)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)

        if current {
            label.accessibilityAddTraits(.isSelected)
        } else {
            NavigationLink(value: item) { label }
                .buttonStyle(.plain)
                .accessibilityHint("Opens this version")
        }
    }
}

/// Bold section heading with a symbol and an optional count.
struct SectionTitle: View {
    let title: String
    let systemImage: String
    var detail: String?
    /// A symbol after the count, such as a disclosure chevron.
    var trailingSymbol: String?

    var body: some View {
        // Built from Text so every part scales and wraps with Dynamic Type (Label's icon column does not).
        let icon = Text(Image(systemName: systemImage)).foregroundStyle(.tint)
        let count = Text(detail.map { "  \($0)" } ?? "").font(.subheadline).foregroundStyle(.secondary)
        let trailing = (trailingSymbol.map { Text("  \(Image(systemName: $0))") } ?? Text(""))
            .font(.subheadline.weight(.semibold)).foregroundStyle(.tint)
        return Text("\(icon) \(title)\(count)\(trailing)")
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(detail.map { "\(title), \($0)" } ?? title)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
