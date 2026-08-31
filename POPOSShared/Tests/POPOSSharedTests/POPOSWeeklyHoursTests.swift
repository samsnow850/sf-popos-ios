import XCTest
@testable import POPOSShared

/// Weekly hours are written to Firestore and read back by Android, so the format is a contract.
/// These mirror `ParityDataContractsTest` in the Android project.
final class POPOSWeeklyHoursTests: XCTestCase {

    func testSerializesInTheCanonicalPerDayFormat() {
        let schedule = POPOSWeeklyHoursSchedule(days: [
            .timeRange(openMinutes: 9 * 60, closeMinutes: 18 * 60),
            .open24Hours,
            .closed,
            .timeRange(openMinutes: 7 * 60 + 30, closeMinutes: 19 * 60 + 45),
            .closed,
            .closed,
            .closed
        ])

        XCTAssertEqual(
            schedule.serialize(),
            """
            Sun: 9AM-6PM
            Mon: Open 24/7
            Tue: Closed
            Wed: 7:30AM-7:45PM
            Thu: Closed
            Fri: Closed
            Sat: Closed
            """
        )
    }

    func testRoundTripsThroughSerialization() {
        let original = POPOSWeeklyHoursSchedule(days: [
            .closed,
            .timeRange(openMinutes: 8 * 60, closeMinutes: 22 * 60),
            .timeRange(openMinutes: 8 * 60, closeMinutes: 22 * 60),
            .open24Hours,
            .timeRange(openMinutes: 6 * 60 + 15, closeMinutes: 12 * 60),
            .closed,
            .open24Hours
        ])

        XCTAssertEqual(POPOSWeeklyHoursSchedule.parse(from: original.serialize()), original)
    }

    func testParsesLegacyBundledFormats() {
        let daily = POPOSWeeklyHoursSchedule.parse(from: "Daily: 8AM-10PM")
        XCTAssertTrue(daily.days.allSatisfy { $0 == .timeRange(openMinutes: 8 * 60, closeMinutes: 22 * 60) })

        let allDay = POPOSWeeklyHoursSchedule.parse(from: "Open 24/7")
        XCTAssertTrue(allDay.days.allSatisfy { $0 == .open24Hours })

        let weekdays = POPOSWeeklyHoursSchedule.parse(from: "Mon-Fri: 7AM-6PM")
        XCTAssertEqual(weekdays.days[0], .closed)
        XCTAssertEqual(weekdays.days[1], .timeRange(openMinutes: 7 * 60, closeMinutes: 18 * 60))
        XCTAssertEqual(weekdays.days[5], .timeRange(openMinutes: 7 * 60, closeMinutes: 18 * 60))
        XCTAssertEqual(weekdays.days[6], .closed)

        XCTAssertEqual(POPOSWeeklyHoursSchedule.parse(from: ""), .allClosed)
    }

    /// Regression: 12PM used to parse as minute 0, which made noon-closing places look shut all day.
    func testParsesNoonAndMidnightCorrectly() {
        let morning = POPOSWeeklyHoursSchedule.parseTimeRangeString("12AM-12PM")
        XCTAssertEqual(morning?.open, 0)
        XCTAssertEqual(morning?.close, 12 * 60)

        let lunch = POPOSWeeklyHoursSchedule.parseTimeRangeString("12PM-1PM")
        XCTAssertEqual(lunch?.open, 12 * 60)
        XCTAssertEqual(lunch?.close, 13 * 60)

        let partial = POPOSWeeklyHoursSchedule.parseTimeRangeString("6:15AM-12PM")
        XCTAssertEqual(partial?.open, 6 * 60 + 15)
        XCTAssertEqual(partial?.close, 12 * 60)
    }

    func testFormatsMinutes() {
        XCTAssertEqual(POPOSWeeklyHoursSchedule.formatMinutes(0), "12AM")
        XCTAssertEqual(POPOSWeeklyHoursSchedule.formatMinutes(9 * 60), "9AM")
        XCTAssertEqual(POPOSWeeklyHoursSchedule.formatMinutes(12 * 60), "12PM")
        XCTAssertEqual(POPOSWeeklyHoursSchedule.formatMinutes(19 * 60 + 45), "7:45PM")
    }

    func testNoonClosingPlaceIsOpenInTheMorning() {
        let schedule = POPOSWeeklyHoursSchedule(days: Array(
            repeating: .timeRange(openMinutes: 6 * 60, closeMinutes: 12 * 60),
            count: 7
        ))
        var components = DateComponents()
        components.year = 2026
        components.month = 8
        components.day = 20
        components.hour = 10
        let calendar = Calendar(identifier: .gregorian)
        let midMorning = calendar.date(from: components)!

        XCTAssertTrue(schedule.isOpen(at: midMorning, calendar: calendar))
    }
}
