import Foundation
import Testing
@testable import SF_POPOS

struct SeasonalAppIconTests {
    @Test(arguments: [
        ("2026-10-15T12:00:00Z", "HauntedIcon" as String?),
        ("2026-12-01T07:59:59Z", nil),
        ("2026-12-01T08:00:00Z", "ChristmasIcon"),
        ("2027-01-01T07:59:59Z", "ChristmasIcon"),
        ("2027-01-01T08:00:00Z", nil)
    ])
    func seasonalIconSchedule(timestamp: String, expectedIcon: String?) throws {
        let date = try #require(ISO8601DateFormatter().date(from: timestamp))
        #expect(SeasonalAppIconManager.desiredAlternateIconName(at: date) == expectedIcon)
    }
}
