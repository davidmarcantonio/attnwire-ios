import Foundation
import Testing
@testable import Attnwire

/// Day keys are Eastern-Time dates. The label must name that date wherever the phone is.
@MainActor
struct DayLabelTests {
    @Test(arguments: ["America/Los_Angeles", "America/New_York", "Europe/London"])
    func namesTheKeysOwnDate(zone: String) throws {
        let before = NSTimeZone.default
        defer { NSTimeZone.default = before }
        NSTimeZone.default = try #require(TimeZone(identifier: zone))
        // A Wednesday.
        let label = DayLabel.format("2025-11-26")
        #expect(label.contains("26"), "\(label) in \(zone)")
        #expect(label.contains("Wed"), "\(label) in \(zone)")
    }

    @Test(arguments: ["America/Los_Angeles", "America/New_York", "Europe/London"])
    func todayIsTheEasternDay(zone: String) throws {
        let before = NSTimeZone.default
        defer { NSTimeZone.default = before }
        NSTimeZone.default = try #require(TimeZone(identifier: zone))
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = TimeZone(identifier: "America/New_York")
        f.dateFormat = "yyyy-MM-dd"
        #expect(DayLabel.format(f.string(from: .now)) == "Today")
    }
}
