import SwiftUI
import Combine
import CoreData
import SwiftData
import TipKit

@main
struct AttnwireApp: App {
    @State private var env: AppEnvironment =
        ProcessInfo.processInfo.arguments.contains("-UITestStubAPI")
            // `-UITestBigStory` is a keyed reader on a 660-tweet story, so paging past the first 100 works.
            ? .preview(key: ProcessInfo.processInfo.arguments.contains("-UITestBigStory") ? "uitest" : nil) : .live()
    @Environment(\.scenePhase) private var scenePhase

    init() { AppTips.configure() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(env)
                .environment(env.prefs)
                .modelContainer(env.container)
                .task { await env.validateKey() }
                // The age-bracket request the law requires in some regions; see AgeSignal.
                .ageSignalCheck(enabled: !env.isPreview)
                // Saves synced from other devices show up in Spotlight too.
                .task { if !env.isPreview { SpotlightIndex.reindexAll(in: env.context) } }
                // CloudKit imports (e.g. a topic favorited on another device) show up without a relaunch.
                .onReceive(NotificationCenter.default.publisher(for: .NSPersistentStoreRemoteChange)
                    .receive(on: RunLoop.main)) { _ in env.prefs.reload() }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                env.prefs.reload()
                env.foregroundTick += 1
            case .background:
                env.prefs.saveNow()
            default: break
            }
        }
    }
}
