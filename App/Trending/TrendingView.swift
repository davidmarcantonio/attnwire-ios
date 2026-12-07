import HuggingNewsKit
import SwiftData
import SwiftUI

struct TrendingView: View {
    /// Meter cells relative to the most-covered entity, so 11 and 7 stories don't both fill the meter.
    static func cells(_ count: Int, most: Int) -> Int {
        max(count > 0 ? 1 : 0, Int((Double(count) / Double(most) * Double(AttentionMeter.cells)).rounded()))
    }

    @Binding var showSettings: Bool
    @Environment(AppEnvironment.self) private var env
    @State private var model: TrendingModel?
    /// Rank column width that grows with Dynamic Type, so two digits never squeeze.
    @ScaledMetric(relativeTo: .title3) private var rankWidth: CGFloat = 28

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(AppSection.trending.title)
                .storyDestinations()
                .navigationDestination(for: TrendingEntity.self) { TrendingStoriesView(entity: $0) }
                .toolbar { SettingsButton(showSettings: $showSettings) }
        }
        .task {
            if model == nil { model = TrendingModel(api: env.api) }
            await model?.load()
        }
        .onChange(of: env.foregroundTick) { Task { await model?.load() } }
    }

    @ViewBuilder private var content: some View {
        switch model?.state {
        case nil, .loading?:
            ProgressView("Loading trends…")
        case .notYetAvailable?:
            ContentUnavailableView("Nothing Trending Yet", systemImage: "chart.line.flattrend.xyaxis",
                                   description: Text("Check back once today's stories are in."))
        case .offline?:
            ContentUnavailableView("You're Offline", systemImage: "wifi.slash",
                                   description: Text("Connect to the internet to see what's trending."))
        case .failed?:
            ContentUnavailableView {
                Label("Couldn't Load Trends", systemImage: "exclamationmark.triangle")
            } actions: {
                Button("Try Again") { Task { await model?.load() } }
            }
        case .loaded?:
            if let model {
                List {
                    if model.isStale { Label("Offline, showing saved copy", systemImage: "wifi.slash").font(.footnote).foregroundStyle(Color.mutedText) }
                    let most = max(1, model.entities.map(\.storyCount).max() ?? 1)
                    ForEach(Array(model.entities.enumerated()), id: \.element.id) { i, entity in
                        NavigationLink(value: entity) {
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                // Full-strength and title-sized: the iPad contrast audit intermittently misreads a lone thin
                                // subheadline "7" (black on white, identical pixels pass and fail); see PR #18.
                                Text("\(i + 1)").font(.title3.monospacedDigit().weight(.bold)).foregroundStyle(.primary)
                                    .frame(minWidth: rankWidth, alignment: .trailing).accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(entity.entityText).font(.headline)
                                    AttentionMeter(lit: Self.cells(entity.storyCount, most: most), axis: .horizontal, cellLength: 10, cellThickness: 5)
                                }
                                Spacer(minLength: 8)
                                Text("^[\(entity.storyCount) story](inflect: true)").font(.footnote).foregroundStyle(Color.mutedText)
                            }
                            .frame(minHeight: 44)
                            .accessibilityElement(children: .combine)
                        }
                        .navigationLinkIndicatorVisibility(.hidden)
                    }
                }
                .listStyle(.plain)
                .scrollEdgeEffectStyle(.soft, for: .top)
                .themedBackground()
                .refreshable { await model.load() }
            }
        }
    }
}

/// Stories behind one trending entity.
struct TrendingStoriesView: View {
    let entity: TrendingEntity
    @Environment(AppEnvironment.self) private var env
    @Query private var readMarks: [ReadMark]
    @State private var stories: [StorySummary]?

    var body: some View {
        Group {
            if let stories {
                if stories.isEmpty {
                    ContentUnavailableView("Stories Unavailable", systemImage: "doc.questionmark",
                                           description: Text("These stories may have been replaced by newer versions."))
                } else {
                    let read = Set(readMarks.map(\.slug))
                    List(stories, id: \.slug) { story in
                        StoryListRow(story: story, isRead: read.contains(story.slug))
                    }
                    .listStyle(.plain)
                    .themedBackground()
                }
            } else {
                ProgressView()
            }
        }
        .navigationTitle(entity.entityText)
        .task { if stories == nil { stories = await TrendingModel.stories(for: entity.storySlugs, api: env.api) } }
    }
}

#Preview {
    let env = AppEnvironment.preview()
    TrendingView(showSettings: .constant(false)).environment(env).environment(env.prefs).modelContainer(env.container)
}
