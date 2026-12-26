import CoreSpotlight
import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(Preferences.self) private var prefs
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var selection: RootTab = .section(.feed)
    @State private var showSettings = false
    @State private var didApplyDefaultTab = false
    /// Set when the sidebar goes away (iPad Split View narrowed to compact width) while a sidebar topic
    /// is open: the Feed tab picks it up as its filter, so the reader keeps the topic they were in.
    @State private var topicHandoff: String?
    /// A story opened from outside the app (widget link), shown in a sheet over the current tab.
    @State private var linkedStory: StoryLink?

    private var hasSidebar: Bool { SidebarLayout.isShown(sizeClass) }

    /// The Theme setting, or dark when UI tests ask for it (`-UITestDarkMode`) and the theme follows the system.
    private var colorScheme: ColorScheme? {
        prefs.values.theme.colorScheme
            ?? (ProcessInfo.processInfo.arguments.contains("-UITestDarkMode") ? .dark : nil)
    }

    /// The Accent setting, or the one UI tests pass with `-UITestAccent <name>` (for screenshots).
    private var accentColor: Color {
        let override = UserDefaults.standard.string(forKey: "UITestAccent").flatMap(PreferencesValues.Accent.init(rawValue:))
        return (override ?? prefs.values.accent).color
    }

    var body: some View {
        @Bindable var prefs = prefs
        TabView(selection: visibleSelection) {
            Tab(AppSection.feed.title, systemImage: AppSection.feed.systemImage, value: RootTab.section(.feed)) {
                FeedView(showSettings: $showSettings, topicHandoff: $topicHandoff)
            }
            Tab(AppSection.tldr.title, systemImage: AppSection.tldr.systemImage, value: RootTab.section(.tldr)) {
                TLDRView(showSettings: $showSettings)
            }
            Tab(AppSection.trending.title, systemImage: AppSection.trending.systemImage, value: RootTab.section(.trending)) {
                TrendingView(showSettings: $showSettings)
            }
            Tab(AppSection.saved.title, systemImage: AppSection.saved.systemImage, value: RootTab.section(.saved)) {
                SavedView(showSettings: $showSettings)
            }
            Tab(value: RootTab.section(.search), role: .search) {
                SearchView()
            }
            // Sidebar only (iPad, Mac). iPhone shows the same favorites as chips above the Feed; even
            // sidebar-only tabs count toward the compact tab bar's limit and push Saved into "More".
            if hasSidebar {
                TabSection("Topics") {
                    ForEach(sidebarTopics, id: \.self) { slug in
                        Tab(KnownTags.name(slug), systemImage: "tag", value: RootTab.topic(slug)) {
                            FeedView(showSettings: $showSettings, topic: slug)
                        }
                        .tabPlacement(.sidebarOnly)
                    }
                    Tab("Add Topics", systemImage: "plus", value: RootTab.addTopics) {
                        NavigationStack {
                            TagPicker(title: "Add Topics", selection: $prefs.values.favoriteTags,
                                      footer: "Shown in the sidebar on iPad and above the Feed on iPhone. They sync to your other devices when iCloud Sync is on.")
                                .toolbar { ToolbarSpacer(.flexible); ToolbarItem { SettingsButton(showSettings: $showSettings) } }
                        }
                    }
                    .tabPlacement(.sidebarOnly)
                }
                // Keep the section itself out of the iPad portrait tab bar too; it's a sidebar-only group.
                .tabPlacement(.sidebarOnly)
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tabBarMinimizeBehavior(.onScrollDown)
        .tint(accentColor)
        .preferredColorScheme(colorScheme)
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .linkHandling(inSheet: true) // its own, so Reader can open on top of this sheet rather than under it
                .tint(accentColor)
                .preferredColorScheme(colorScheme)
        }
        .linkHandling()
        .onOpenURL { url in if let link = DeepLink(url) { open(link) } }
        // Tapping a saved story in Spotlight.
        .onContinueUserActivity(CSSearchableItemActionType) { activity in
            if let slug = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String { open(.story(slug)) }
        }
        .sheet(item: $linkedStory) { link in
            NavigationStack {
                StoryView(slug: link.slug)
                    .storyDestinations()
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { linkedStory = nil } } }
            }
            .linkHandling(inSheet: true) // sheets attached out here don't get the one above
            .tint(accentColor)
            .preferredColorScheme(colorScheme)
        }
        .onChange(of: hasSidebar) { _, shown in
            guard !shown, case .topic(let slug) = selection else { return }
            topicHandoff = slug
            selection = .section(.feed)
        }
        .onAppear {
            guard !didApplyDefaultTab else { return }
            didApplyDefaultTab = true
            selection = .section(prefs.values.defaultTab)
        }
    }

    /// Routes a widget, Shortcut or Spotlight link to its screen.
    private func open(_ link: DeepLink) {
        switch link {
        case .tldr: selection = .section(.tldr)
        case .saved: selection = .section(.saved)
        case .story(let slug): linkedStory = StoryLink(slug: slug)
        case .search(let text):
            env.pendingSearch = text
            selection = .section(.search)
        case .topic(let slug):
            if hasSidebar {
                selection = .topic(slug)
            } else {
                topicHandoff = slug
                selection = .section(.feed)
            }
        }
    }

    /// The selection, falling back to Feed when a topic tab is selected but the Topics section isn't shown
    /// (iPad window narrowed to compact width), so it never points at a missing tab.
    private var visibleSelection: Binding<RootTab> {
        Binding(get: {
            if !hasSidebar, case .section = selection { return selection }
            return hasSidebar ? selection : .section(.feed)
        }, set: { selection = $0 })
    }

    /// Favorite topics, plus the selected topic if it was just unpinned (here or on another device), so the
    /// selection never points at a tab that no longer exists (sidebarAdaptable crashes on that).
    private var sidebarTopics: [String] {
        let favorites = prefs.values.favoriteTags
        if case .topic(let slug) = selection, !favorites.contains(slug) { return favorites + [slug] }
        return favorites
    }
}

/// TabView selection: a fixed section, a favorite topic in the sidebar, or the sidebar's Add Topics page.
enum RootTab: Hashable {
    case section(AppSection)
    case topic(String)
    case addTopics
}

/// Shared toolbar button that opens Settings.
struct SettingsButton: View {
    @Binding var showSettings: Bool
    var body: some View {
        Button("Settings", systemImage: "gearshape") { showSettings = true }
            .keyboardShortcut(",", modifiers: .command)
    }
}

#Preview {
    let env = AppEnvironment.preview()
    RootView().environment(env).environment(env.prefs).modelContainer(env.container)
}
