import Foundation
import OSLog
import SwiftData

extension ModelContainer {
    static let cloudKitContainerID = "iCloud.com.davidmarcantonio.attnwire"
    static let schema = Schema([SavedStory.self, ReadMark.self, ReadingPosition.self, PreferencesRecord.self])

    /// App store. iCloud toggle takes effect next launch. On open failure the local store is rebuilt (CloudKit refills it).
    static func app(iCloud: Bool = true, inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let cloud: ModelConfiguration.CloudKitDatabase = (iCloud && !inMemory) ? .private(cloudKitContainerID) : .none
        let config = url.map { ModelConfiguration(schema: schema, url: $0, cloudKitDatabase: cloud) }
            ?? ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: cloud)
        do {
            return try ModelContainer(for: schema, configurations: config)
        } catch {
            Logger(subsystem: "com.davidmarcantonio.attnwire", category: "store")
                .error("Store open failed, rebuilding: \(error.localizedDescription)")
            let url = config.url
            for suffix in ["", "-shm", "-wal"] {
                try? FileManager.default.removeItem(at: URL(filePath: url.path() + suffix))
            }
            return try ModelContainer(for: schema, configurations: config)
        }
    }
}
