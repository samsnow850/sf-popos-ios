import XCTest
@testable import POPOSShared

final class POPOSHoursStatusTests: XCTestCase {
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        POPOSHoursStatus.sanFranciscoCalendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute))!
    }

    func testMissingAndUnsupportedHoursStayUnknown() {
        for hours in ["", "   ", "Under Construction", "Hours vary", "By appointment", "Daily: unknown", "Daily: 25AM-6PM"] {
            XCTAssertEqual(POPOSHoursStatus.evaluate(hours, at: at(1, 12)), .unknown, hours)
            XCTAssertNil(POPOSHoursStatus.evaluate(hours, at: at(1, 12)).isOpen)
        }
    }
    func testDailyHoursAndExactClosingBoundary() {
        XCTAssertEqual(POPOSHoursStatus.evaluate("Daily: 9AM-5PM", at: at(1, 12)), .closes(minutes: 1020, dayOffset: 0))
        XCTAssertEqual(POPOSHoursStatus.evaluate("Daily: 9AM-5PM", at: at(1, 8)), .opens(minutes: 540, dayOffset: 0))
        XCTAssertEqual(POPOSHoursStatus.evaluate("Daily: 9AM-5PM", at: at(1, 17)), .opens(minutes: 540, dayOffset: 1))
    }
    func testWeekdaysAndWeekWrapping() {
        XCTAssertEqual(POPOSHoursStatus.evaluate("Mon-Fri: 9AM-5PM", at: at(2, 18)), .opens(minutes: 540, dayOffset: 3))
        XCTAssertEqual(POPOSHoursStatus.evaluate("Fri-Mon: 9AM-5PM", at: at(3, 12)), .closes(minutes: 1020, dayOffset: 0))
    }
    func testPerDaySchedulesDoNotApplyTwentyFourHoursToEveryDay() {
        let hours = "Sun: Closed\nMon: Open 24/7\nTue: Closed\nWed: Closed\nThu: 9AM-5PM\nFri: Closed\nSat: Closed"
        XCTAssertEqual(POPOSHoursStatus.evaluate(hours, at: at(1, 12)), .closes(minutes: 1020, dayOffset: 0))
        XCTAssertEqual(POPOSHoursStatus.evaluate(hours, at: at(5, 12)), .open24Hours)
    }
    func testPartialSchedulesDoNotInventTimes() {
        XCTAssertEqual(POPOSHoursStatus.evaluate("Mon: 9AM-5PM", at: at(1, 12)), .unknown)
        XCTAssertEqual(POPOSHoursStatus.evaluate("Thu: 9AM-5PM", at: at(1, 18)), .closed)
    }
    func testOvernightHoursBelongToTheirOpeningDay() {
        XCTAssertEqual(POPOSHoursStatus.evaluate("Fri: 10PM-2AM\nSat: Closed", at: at(2, 23)), .closes(minutes: 120, dayOffset: 1))
        XCTAssertEqual(POPOSHoursStatus.evaluate("Fri: 10PM-2AM\nSat: Closed", at: at(3, 1)), .closes(minutes: 120, dayOffset: 0))
        XCTAssertEqual(POPOSHoursStatus.evaluate("Fri: 10PM-2AM\nSat: Closed", at: at(3, 2)), .closed)
    }
    func testNoonMidnightMinutesAndTimeFirstFormats() {
        XCTAssertEqual(POPOSHoursStatus.evaluate("Daily: 9:30AM-12PM", at: at(1, 10)), .closes(minutes: 720, dayOffset: 0))
        XCTAssertEqual(POPOSHoursStatus.evaluate("7AM-5:30PM, Mon-Fri", at: at(1, 12)), .closes(minutes: 1050, dayOffset: 0))
        XCTAssertEqual(POPOSHoursStatus.evaluate("Daily: 10PM-12AM", at: at(1, 23)), .closes(minutes: 0, dayOffset: 1))
    }
    func testExplicitClosureAndAlwaysOpen() {
        XCTAssertEqual(POPOSHoursStatus.evaluate("Closed", at: at(1, 12)), .closed)
        XCTAssertEqual(POPOSHoursStatus.evaluate("Open 24/7", at: at(1, 12)), .open24Hours)
    }
    func testSanFranciscoTimezoneIsIndependentOfDeviceTimezone() {
        // 01:00 UTC Friday is 18:00 Thursday in San Francisco.
        let date = ISO8601DateFormatter().date(from: "2026-10-02T01:00:00Z")!
        XCTAssertEqual(POPOSHoursStatus.evaluate("Mon-Fri: 9AM-5PM", at: date), .opens(minutes: 540, dayOffset: 1))
    }
    func testEntranceDirectionsPreferExplicitNotes() {
        XCTAssertEqual(POPOSEntranceInstructions.from(accessNotes: " Use the Mission entrance. ", description: "Take the elevator."), "Use the Mission entrance.")
        XCTAssertEqual(POPOSEntranceInstructions.from(accessNotes: nil, description: "A rooftop terrace with views. Accessible by elevator after checking in at the front desk."), "Accessible by elevator after checking in at the front desk.")
        XCTAssertNil(POPOSEntranceInstructions.from(accessNotes: nil, description: "A rooftop terrace with benches and views."))
    }
}
