import Foundation
import Observation
import SwiftData

/// Observable settings. Changes are persisted after `debounce` of quiet, via the `Observations` async sequence.
@Observable final class Preferences {
    var values: PreferencesValues

    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let debounce: Duration
    @ObservationIgnored private var observer: Task<Void, Never>?
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    @ObservationIgnored private(set) var saveCount = 0
    @ObservationIgnored private var lastSaved: PreferencesValues

    init(context: ModelContext, debounce: Duration = .milliseconds(500)) {
        self.context = context
        self.debounce = debounce
        let loaded = Self.load(from: context) ?? PreferencesValues()
        self.values = loaded
        self.lastSaved = loaded
        startObserving()
    }

    deinit { observer?.cancel(); pendingSave?.cancel() }

    /// Writes immediately (used on scene background and in tests).
    func saveNow() {
        pendingSave?.cancel()
        write(values)
    }

    /// Re-reads after a remote (CloudKit) change. Unsaved local edits win; they're written after the debounce.
    func reload() {
        guard values == lastSaved, let loaded = Self.load(from: context), loaded != values else { return }
        lastSaved = loaded
        values = loaded
    }

    private func startObserving() {
        observer = Task { [weak self] in
            guard let stream = self.map({ s in Observations { s.values } }) else { return }
            for await snapshot in stream {
                guard let self, !Task.isCancelled else { return }
                self.schedule(snapshot)
            }
        }
    }

    private func schedule(_ snapshot: PreferencesValues) {
        guard snapshot != lastSaved else { return }
        pendingSave?.cancel()
        pendingSave = Task { [weak self, debounce] in
            try? await Task.sleep(for: debounce)
            guard !Task.isCancelled, let self else { return }
            self.write(self.values)
        }
    }

    private func write(_ snapshot: PreferencesValues) {
        guard snapshot != lastSaved else { return }
        let records = (try? context.fetch(FetchDescriptor<PreferencesRecord>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]))) ?? []
        if let newest = records.first {
            newest.blob = try? JSONEncoder().encode(snapshot)
            newest.updatedAt = .now
        } else {
            context.insert(PreferencesRecord(values: snapshot))
        }
        try? context.save()
        lastSaved = snapshot
        saveCount += 1
    }

    private static func load(from context: ModelContext) -> PreferencesValues? {
        var d = FetchDescriptor<PreferencesRecord>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        d.fetchLimit = 1
        return (try? context.fetch(d).first)?.values
    }
}
