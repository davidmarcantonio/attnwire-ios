import HuggingNewsKit
import SwiftUI

/// The stories of one feed side by side: swipe left for the next one, right for the one before.
struct StoryPager: View {
    /// The feed's order when the story was opened, so a refresh behind the page can't reshuffle the pages.
    @State private var stories: [StorySummary]
    /// The page the scroll view is on or heading for. It follows the finger.
    @State private var position: ScrollPosition
    /// The story the reader has settled on. It owns the title, toolbar and keys, and only it loads and is marked read.
    @State private var current: String
    @State private var isScrolling = false
    /// False while another page is pushed on top of this one.
    @State private var isOnTop = false
    /// Running while the pages are put back in line after the width changed.
    @State private var realign: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Told each time the reader settles on a story.
    var onSettle: (String) -> Void = { _ in }

    init(stories: [StorySummary], opening story: StorySummary, onSettle: @escaping (String) -> Void = { _ in }) {
        _stories = State(initialValue: StoryPages.snapshot(stories, opening: story))
        _position = State(initialValue: ScrollPosition(id: story.slug))
        _current = State(initialValue: story.slug)
        self.onSettle = onSettle
    }

    var body: some View {
        // A page is as wide as the window, so the next story comes in from the very edge. The scroll view therefore
        // ignores the safe area at the sides (the camera housing in landscape, a floating sidebar) and each page gets
        // it back, which keeps its text clear of it exactly as on a story page that isn't in a pager.
        GeometryReader { window in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(stories, id: \.slug) { story in
                        StoryView(slug: story.slug, summary: story, isActive: story.slug == current)
                            .safeAreaPadding(.leading, window.safeAreaInsets.leading)
                            .safeAreaPadding(.trailing, window.safeAreaInsets.trailing)
                            .containerRelativeFrame(.horizontal)
                            // The pages either side are laid out off screen; VoiceOver and Switch Control shouldn't
                            // wander into them.
                            .accessibilityHidden(story.slug != current)
                    }
                }
                .scrollTargetLayout()
                .background { PagerBackSwipe(onFirstPage: onFirstPage, isOnTop: isOnTop) }
            }
            .ignoresSafeArea(.container, edges: .horizontal)
            .scrollTargetBehavior(.paging)
            .scrollPosition($position)
            .scrollIndicators(.hidden)
            .onScrollPhaseChange { _, phase in
                isScrolling = phase != .idle
                if phase == .idle { settle() }
            }
            .onChange(of: position.viewID(type: String.self)) { if !isScrolling { settle() } }
            // Rotating, folding or resizing the window leaves a paging scroll view part-way between two pages (and can
            // report a neighbour as the page it's on), so the story is put back squarely once the new width is in.
            .onGeometryChange(for: CGFloat.self, of: { $0.size.width.rounded() }) { old, new in
                guard old > 0, old != new else { return }
                realign?.cancel()
                realign = Task { @MainActor in
                    position.scrollTo(id: current)
                    try? await Task.sleep(for: .milliseconds(300))
                    guard !Task.isCancelled else { return }
                    position.scrollTo(id: current)
                    realign = nil
                }
            }
        }
        .onAppear { isOnTop = true }
        .onDisappear { isOnTop = false }
        .environment(\.storyStep, StoryStepAction { step(by: $0) })
    }

    /// Follows the scroll view rather than waiting for it to settle, so a second quick swipe right, made while the
    /// first story is still sliding into place, already goes back.
    private var onFirstPage: Bool {
        (position.viewID(type: String.self) ?? current) == stories.first?.slug
    }

    private func settle() {
        guard realign == nil, let slug = position.viewID(type: String.self), slug != current else { return }
        current = slug
        onSettle(slug)
    }

    /// Next Story, Previous Story and J/K: slides to the neighbouring page.
    private func step(by offset: Int) {
        guard let slug = StoryPages.neighbour(of: current, by: offset, in: stories.map(\.slug)) else { return }
        withAnimation(reduceMotion ? nil : .default) { position.scrollTo(id: slug) }
    }
}

/// The paging rules, kept apart from the view so they can be tested.
enum StoryPages {
    /// The pages for a story opened from `stories`: the list without repeats, or just the story if it isn't in it.
    static func snapshot(_ stories: [StorySummary], opening story: StorySummary) -> [StorySummary] {
        var seen = Set<String>()
        let unique = stories.filter { seen.insert($0.slug).inserted }
        return seen.contains(story.slug) ? unique : [story]
    }

    /// The slug `offset` pages from `slug`, or nil past either end.
    static func neighbour(of slug: String, by offset: Int, in slugs: [String]) -> String? {
        guard let i = slugs.firstIndex(of: slug), slugs.indices.contains(i + offset) else { return nil }
        return slugs[i + offset]
    }
}
