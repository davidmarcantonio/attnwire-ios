import HuggingNewsKit
import SwiftUI
import TipKit

/// Earlier versions and follow-ups, oldest first, as a dot timeline. Tap a version to open it.
/// The heading folds the list away. The choice is saved per story (`timelineFolds`); stories the reader hasn't touched
/// follow the Timeline setting, so a new hot story still starts folded. Folded, it shows the nearest other version.
struct TimelineSection: View {
    let chain: [StorySummary]
    let isCurrent: (StorySummary) -> Bool
    let rotorSpace: Namespace.ID

    /// Brings the heading back on screen after folding from the bottom of a long list.
    var onFold: () -> Void = {}

    @Environment(Preferences.self) private var prefs
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var storyKey: String { chain.first?.slug ?? "" }
    private var expanded: Bool { prefs.values.timelineExpanded(story: storyKey, versions: chain.count) }
    /// What a folded timeline previews: the newest version after this one if there is one (worth knowing), else the
    /// version just before it.
    private var preview: (item: StorySummary, isNewer: Bool)? {
        guard let i = chain.firstIndex(where: isCurrent) else { return chain.last.map { ($0, true) } }
        if let newest = chain.indices.last, newest > i { return (chain[newest], true) }
        return i > 0 ? (chain[i - 1], false) : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading
                .padding(.bottom, expanded ? 8 : 0)
            if !expanded, let preview {
                previewLink(preview.item, isNewer: preview.isNewer)
            }
            if expanded {
                ForEach(Array(chain.enumerated()), id: \.element.slug) { index, item in
                    row(item, isLast: index == chain.count - 1)
                        .accessibilityRotorEntry(id: "tl-\(item.slug)", in: rotorSpace)
                }
                // A long list puts the heading far above; fold from where the reader ended up.
                if chain.count > PreferencesValues.TimelineDisplay.automaticLimit { foldButton }
            }
        }
    }

    private var heading: some View {
        let detail = "\(chain.count) versions"
        return Button(action: toggle) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                SectionTitle(title: "Timeline", systemImage: "point.topleft.down.to.point.bottomright.curvepath", detail: detail)
                // Turns a quarter as the list opens, so the motion shows which way the content went.
                // An Image, not Text(Image): the audit reads a symbol in Text as text, and flags it clipped while it turns.
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.tint)
                    .rotationEffect(.degrees(expanded ? 90 : 0))
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // SwiftUI has no expanded-state trait, so the state is the value VoiceOver reads after the label.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Timeline, \(detail)")
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")
        .accessibilityHint(expanded ? "Hides the versions" : "Shows the versions")
        .accessibilityAddTraits([.isHeader, .isButton])
        .accessibilityIdentifier("timeline-toggle")
    }

    private var foldButton: some View {
        Button {
            // Go to the heading first, then fold. Folding first leaves the page past the end of the shorter content,
            // and with lazy tweet rows below, the stack can't find its way back (a blank screen).
            onFold()
            Task { @MainActor in
                // Let the scroll land before the list shrinks under it.
                try? await Task.sleep(for: .milliseconds(50))
                set(expanded: false)
            }
        } label: {
            Label("Fold Timeline", systemImage: "chevron.up")
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .padding(.leading, 34) // lines up with the version titles, past the dot rail
        .accessibilityIdentifier("timeline-fold")
    }

    /// One line under the folded heading, lined up with the heading's title. Tapping it opens that version.
    private func previewLink(_ item: StorySummary, isNewer: Bool) -> some View {
        let lead = isNewer ? "Latest version" : "Previous version"
        return NavigationLink(value: item) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    Text(lead).fontWeight(.semibold).foregroundStyle(isNewer ? Color.accentColor : .secondary)
                    if let date = item.publishedAt { Text(date, format: .relative(presentation: .named)) }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.leading, 34) // under the title, past the heading's symbol
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens this version")
        .accessibilityIdentifier("timeline-preview")
        .transition(.opacity)
    }

    private func toggle() {
        AppTips.FoldSections().invalidate(reason: .actionPerformed)
        set(expanded: !expanded)
    }

    private func set(expanded: Bool) {
        let change = { prefs.values.setTimeline(story: storyKey, expanded: expanded) }
        if reduceMotion { change() } else { withAnimation(.snappy, change) }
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

    var body: some View {
        // Built from Text so every part scales and wraps with Dynamic Type (Label's icon column does not).
        let icon = Text(Image(systemName: systemImage)).foregroundStyle(.tint)
        let count = Text(detail.map { "  \($0)" } ?? "").font(.subheadline).foregroundStyle(.secondary)
        return Text("\(icon) \(title)\(count)")
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(detail.map { "\(title), \($0)" } ?? title)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
