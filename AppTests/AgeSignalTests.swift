import Foundation
import Testing
@testable import Attnwire

@MainActor
struct AgeSignalTests {
    struct Failure: Error {}

    func defaults() -> UserDefaults {
        let name = "AgeSignalTests-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    @Test func doesNotAskWhereNotRequired() async {
        let d = defaults()
        var asked = 0
        await AgeSignal.requestIfRequired(defaults: d, isRequired: { false }) { asked += 1 }
        #expect(asked == 0)
        // Not remembered: the region or the date can change, so the next launch checks again.
        #expect(!d.bool(forKey: AgeSignal.doneKey))
    }

    @Test func doesNotAskWhenTheCheckFails() async {
        let d = defaults()
        var asked = 0
        await AgeSignal.requestIfRequired(defaults: d, isRequired: { throw Failure() }) { asked += 1 }
        #expect(asked == 0)
        #expect(!d.bool(forKey: AgeSignal.doneKey))
        #expect(d.integer(forKey: AgeSignal.failedKey) == 0)
    }

    @Test func asksOncePerInstall() async {
        let d = defaults()
        var asked = 0
        for _ in 0..<3 {
            await AgeSignal.requestIfRequired(defaults: d, isRequired: { true }) { asked += 1 }
        }
        #expect(asked == 1)
        #expect(d.bool(forKey: AgeSignal.doneKey))
    }

    @Test func retriesAFailedRequestThenGivesUp() async {
        let d = defaults()
        var asked = 0
        for _ in 0..<(AgeSignal.maxFailedAttempts + 3) {
            await AgeSignal.requestIfRequired(defaults: d, isRequired: { true }) { asked += 1; throw Failure() }
        }
        #expect(asked == AgeSignal.maxFailedAttempts)
        #expect(d.bool(forKey: AgeSignal.doneKey))
    }

    @Test func aRetryThatWorksEndsTheAsking() async {
        let d = defaults()
        var asked = 0
        await AgeSignal.requestIfRequired(defaults: d, isRequired: { true }) { asked += 1; throw Failure() }
        await AgeSignal.requestIfRequired(defaults: d, isRequired: { true }) { asked += 1 }
        await AgeSignal.requestIfRequired(defaults: d, isRequired: { true }) { asked += 1 }
        #expect(asked == 2)
    }

    @Test func storesOnlyThatItAsked() async {
        let name = "AgeSignalTests-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        await AgeSignal.requestIfRequired(defaults: d, isRequired: { true }) {}
        #expect(Set((d.persistentDomain(forName: name) ?? [:]).keys) == [AgeSignal.doneKey])
    }
}
