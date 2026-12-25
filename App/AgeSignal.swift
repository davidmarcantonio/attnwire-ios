import DeclaredAgeRange
import SwiftUI

/// The age-bracket request some regions require of every app (California's Digital Age Assurance Act,
/// Civil Code 1798.500 to 1798.504, from January 1, 2027; Texas since June 4, 2026).
///
/// Attnwire has nothing age-restricted, so the answer changes nothing. It is not read, stored, logged or sent
/// anywhere. Only the fact that the request was made is remembered, so the app asks once per install.
enum AgeSignal {
    static let doneKey = "ageSignal.requested"
    static let failedKey = "ageSignal.failedAttempts"
    /// A request that keeps failing (no network, no Apple Account) is retried on later launches, up to this many.
    static let maxFailedAttempts = 5

    /// Asks only where the system says the law requires it; the law forbids asking anywhere else.
    /// "Not required" isn't remembered, because that changes with the person's region and the date.
    static func requestIfRequired(
        defaults: UserDefaults = .standard,
        isRequired: () async throws -> Bool = systemRequiresSignal,
        request: () async throws -> Void
    ) async {
        guard !defaults.bool(forKey: doneKey) else { return }
        guard (try? await isRequired()) == true else { return }
        do {
            try await request()
            defaults.set(true, forKey: doneKey)
        } catch {
            let failed = defaults.integer(forKey: failedKey) + 1
            defaults.set(failed, forKey: failedKey)
            if failed >= maxFailedAttempts { defaults.set(true, forKey: doneKey) }
        }
    }

    /// True where the person's region and account make the request mandatory. The system decides; the app keeps
    /// no list of regions. Needs iOS 26.4; California's signal needs 27.3, so older systems have nothing to ask.
    static func systemRequiresSignal() async throws -> Bool {
        guard #available(iOS 26.4, *) else { return false }
        return try await AgeRangeService.shared.requiredRegulatoryFeatures.contains(.declaredAgeRangeRequired)
    }
}

private struct AgeSignalCheck: ViewModifier {
    let enabled: Bool
    @Environment(\.requestAgeRange) private var requestAgeRange

    func body(content: Content) -> some View {
        content.task {
            guard enabled else { return }
            // 13, 16 and 18 are California's brackets. The response is dropped on purpose.
            await AgeSignal.requestIfRequired { _ = try await requestAgeRange(ageGates: 13, 16, 18) }
        }
    }
}

extension View {
    /// Makes the legally required age-bracket request once, at first launch. Off for previews and UI tests.
    func ageSignalCheck(enabled: Bool) -> some View { modifier(AgeSignalCheck(enabled: enabled)) }
}
