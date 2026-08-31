//
//  POPOSWeeklyHours.swift
//  POPOSShared
//

import Foundation

/// Hours for a single day of the week.
public enum POPOSDayHours: Equatable, Hashable, Sendable {
    case closed
    case open24Hours
    case timeRange(openMinutes: Int, closeMinutes: Int)

    public var isOpen: Bool {
        switch self {
        case .closed: return false
        case .open24Hours, .timeRange: return true
        }
    }
}

/// Seven-day schedule (index 0 = Sunday … 6 = Saturday), matching app calendar weekday indexing.
public struct POPOSWeeklyHoursSchedule: Equatable, Sendable {
    public static let dayKeys = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    public static let dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    public var days: [POPOSDayHours]

    public init(days: [POPOSDayHours]) {
        precondition(days.count == 7)
        self.days = days
    }

    public static var allClosed: POPOSWeeklyHoursSchedule {
        POPOSWeeklyHoursSchedule(days: Array(repeating: .closed, count: 7))
    }

    // MARK: - Parse

    public static func parse(from hoursString: String) -> POPOSWeeklyHoursSchedule {
        let trimmed = hoursString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .allClosed }

        if isPerDayFormat(trimmed) {
            return parsePerDayLines(trimmed)
        }

        return parseLegacyFormat(trimmed)
    }

    private static func isPerDayFormat(_ text: String) -> Bool {
        let pattern = #"^(Sun|Mon|Tue|Wed|Thu|Fri|Sat)\s*:"#
        return text.components(separatedBy: .newlines).contains { line in
            line.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
        }
    }

    private static func parsePerDayLines(_ text: String) -> POPOSWeeklyHoursSchedule {
        var result = Array(repeating: POPOSDayHours.closed, count: 7)
        let abbrToIndex: [String: Int] = [
            "sun": 0, "mon": 1, "tue": 2, "wed": 3, "thu": 4, "fri": 5, "sat": 6
        ]

        for line in text.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            guard let colon = trimmed.firstIndex(of: ":") else { continue }
            let dayPart = String(trimmed[..<colon]).trimmingCharacters(in: .whitespaces).lowercased()
            let valuePart = String(trimmed[trimmed.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            guard let index = abbrToIndex[dayPart] else { continue }
            result[index] = parseDayValue(valuePart)
        }
        return POPOSWeeklyHoursSchedule(days: result)
    }

    private static func parseDayValue(_ value: String) -> POPOSDayHours {
        let lower = value.lowercased()
        if lower.isEmpty || lower == "closed" {
            return .closed
        }
        if lower.contains("24/7") || lower.contains("open 24") {
            return .open24Hours
        }
        if let range = parseTimeRangeString(value) {
            return .timeRange(openMinutes: range.open, closeMinutes: range.close)
        }
        return .closed
    }

    private static func parseLegacyFormat(_ hours: String) -> POPOSWeeklyHoursSchedule {
        var dayHours: [String: String] = [:]
        let dayNames = dayNames

        let hoursLower = hours.lowercased()
        if hoursLower.contains("24/7") || hoursLower.contains("open 24/7") || hoursLower.contains("open at all times") {
            return POPOSWeeklyHoursSchedule(days: Array(repeating: .open24Hours, count: 7))
        }

        for day in dayNames {
            dayHours[day] = "Closed"
        }

        let dailyPattern = #"^(Daily:?\s*)(.+)$"#
        if let regex = try? NSRegularExpression(pattern: dailyPattern, options: .caseInsensitive),
           let match = regex.firstMatch(in: hours, range: NSRange(hours.startIndex..., in: hours)) {
            let timeOnly = String(hours[Range(match.range(at: 2), in: hours)!]).trimmingCharacters(in: .whitespaces)
            for day in dayNames {
                dayHours[day] = timeOnly
            }
            return scheduleFromDayStrings(dayHours)
        }

        let dayMap: [String: Int] = [
            "sun": 0, "sunday": 0,
            "mon": 1, "monday": 1,
            "tue": 2, "tuesday": 2,
            "wed": 3, "wednesday": 3,
            "thu": 4, "thursday": 4,
            "fri": 5, "friday": 5,
            "sat": 6, "saturday": 6
        ]

        var parsedRange: ClosedRange<Int>?
        var timeString = ""

        if let regex = try? NSRegularExpression(pattern: #"([A-Za-z]+)-([A-Za-z]+):\s*([\d:APM\s-]+)"#, options: .caseInsensitive),
           let match = regex.firstMatch(in: hours, range: NSRange(hours.startIndex..., in: hours)) {
            let startDay = String(hours[Range(match.range(at: 1), in: hours)!]).lowercased()
            let endDay = String(hours[Range(match.range(at: 2), in: hours)!]).lowercased()
            timeString = String(hours[Range(match.range(at: 3), in: hours)!]).trimmingCharacters(in: .whitespaces)
            if let startIndex = dayMap[startDay], let endIndex = dayMap[endDay] {
                parsedRange = startIndex...endIndex
            }
        } else if let regex = try? NSRegularExpression(pattern: #"([\d:APM\s-]+),\s*([A-Za-z]+)-([A-Za-z]+)"#, options: .caseInsensitive),
                  let match = regex.firstMatch(in: hours, range: NSRange(hours.startIndex..., in: hours)) {
            timeString = String(hours[Range(match.range(at: 1), in: hours)!]).trimmingCharacters(in: .whitespaces)
            let startDay = String(hours[Range(match.range(at: 2), in: hours)!]).lowercased()
            let endDay = String(hours[Range(match.range(at: 3), in: hours)!]).lowercased()
            if let startIndex = dayMap[startDay], let endIndex = dayMap[endDay] {
                parsedRange = startIndex...endIndex
            }
        }

        if let range = parsedRange, !timeString.isEmpty {
            for i in range {
                dayHours[dayNames[i]] = timeString
            }
        } else {
            for day in dayNames {
                dayHours[day] = hours
            }
        }

        return scheduleFromDayStrings(dayHours)
    }

    private static func scheduleFromDayStrings(_ dayHours: [String: String]) -> POPOSWeeklyHoursSchedule {
        let ordered = dayNames
        let days = ordered.map { parseDayValue(dayHours[$0] ?? "Closed") }
        return POPOSWeeklyHoursSchedule(days: days)
    }

    // MARK: - Serialize

    /// Canonical storage format: one line per day (`Sun: Closed`, `Mon: 8AM-6PM`, …).
    public func serialize() -> String {
        Self.dayKeys.enumerated().map { index, key in
            "\(key): \(displayString(for: days[index]))"
        }.joined(separator: "\n")
    }

    public func displayString(for dayHours: POPOSDayHours) -> String {
        switch dayHours {
        case .closed:
            return "Closed"
        case .open24Hours:
            return "Open 24/7"
        case .timeRange(let open, let close):
            return "\(Self.formatMinutes(open))-\(Self.formatMinutes(close))"
        }
    }

    /// Multi-line summary for admin confirmation sheets.
    public func summaryLines() -> [String] {
        Self.dayNames.enumerated().map { index, name in
            "\(name): \(displayString(for: days[index]))"
        }
    }

    /// Compact single-line preview for list rows.
    public func compactSummary() -> String {
        let openDays = days.enumerated().filter { $0.element.isOpen }
        if openDays.isEmpty { return "Closed every day" }
        if openDays.count == 7, days.allSatisfy({ if case .open24Hours = $0 { return true }; return false }) {
            return "Open 24/7"
        }
        if Set(openDays.map(\.element)).count == 1,
           let first = openDays.first?.element,
           openDays.count >= 5 {
            switch first {
            case .timeRange(let open, let close):
                return "Mon–Sun \(Self.formatMinutes(open))–\(Self.formatMinutes(close)) (varies by day — see editor)"
            default:
                break
            }
        }
        return summaryLines().prefix(3).joined(separator: " · ") + (summaryLines().count > 3 ? "…" : "")
    }

    // MARK: - Open-now check

    public func isOpen(at date: Date = Date(), calendar: Calendar = .current) -> Bool {
        let weekday = calendar.component(.weekday, from: date)
        let index = weekday - 1
        guard days.indices.contains(index) else { return false }

        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let nowMinutes = hour * 60 + minute

        switch days[index] {
        case .closed:
            return false
        case .open24Hours:
            return true
        case .timeRange(let open, let close):
            return nowMinutes >= open && nowMinutes <= close
        }
    }

    // MARK: - Time parsing / formatting

    public static func parseTimeRangeString(_ timeStr: String) -> (open: Int, close: Int)? {
        let pattern = #"(\d{1,2}):?(\d{2})?\s*(AM|PM)\s*[-–]\s*(\d{1,2}):?(\d{2})?\s*(AM|PM)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: timeStr, range: NSRange(timeStr.startIndex..., in: timeStr)) else {
            return nil
        }

        func component(_ group: Int) -> String {
            String(timeStr[Range(match.range(at: group), in: timeStr)!])
        }

        guard let openH = Int(component(1)),
              let closeH = Int(component(4)) else { return nil }

        let openM = match.range(at: 2).location != NSNotFound ? (Int(component(2)) ?? 0) : 0
        let closeM = match.range(at: 5).location != NSNotFound ? (Int(component(5)) ?? 0) : 0
        let openPeriod = component(3).uppercased()
        let closePeriod = component(6).uppercased()

        guard let openMinutes = minutes(hour: openH, minute: openM, period: openPeriod),
              let closeMinutes = minutes(hour: closeH, minute: closeM, period: closePeriod) else {
            return nil
        }
        return (openMinutes, closeMinutes)
    }

    public static func formatMinutes(_ minutes: Int) -> String {
        let hours = minutes / 60
        let mins = minutes % 60
        let period = hours >= 12 ? "PM" : "AM"
        var displayHour = hours % 12
        if displayHour == 0 { displayHour = 12 }
        if mins == 0 {
            return "\(displayHour)\(period)"
        }
        return "\(displayHour):\(String(format: "%02d", mins))\(period)"
    }

    public static func minutes(hour: Int, minute: Int, period: String) -> Int? {
        guard (1...12).contains(hour) else { return nil }
        // 12AM is midnight (0) and 12PM is noon (720); `hour % 12` already handles both AM cases.
        var hour24 = hour % 12
        if period == "PM" { hour24 += 12 }
        guard hour24 >= 0, hour24 < 24, minute >= 0, minute < 60 else { return nil }
        return hour24 * 60 + minute
    }

    public static func date(fromMinutes minutes: Int, calendar: Calendar = .current) -> Date {
        var components = calendar.dateComponents([.year, .month, .day], from: Date())
        components.hour = minutes / 60
        components.minute = minutes % 60
        return calendar.date(from: components) ?? Date()
    }

    public static func minutes(from date: Date, calendar: Calendar = .current) -> Int {
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        return hour * 60 + minute
    }
}
