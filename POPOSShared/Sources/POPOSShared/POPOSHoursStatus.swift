import Foundation

/// A display status that never turns missing or unsupported hours into a closure.
public enum POPOSHoursStatus: Equatable, Sendable {
    case unknown, closed, open24Hours
    case closes(minutes: Int, dayOffset: Int)
    case opens(minutes: Int, dayOffset: Int)

    public var isOpen: Bool? {
        switch self {
        case .unknown: return nil
        case .closed, .opens: return false
        case .open24Hours, .closes: return true
        }
    }

    public static var sanFranciscoCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return calendar
    }

    public static func evaluate(_ hours: String, at date: Date = Date(), calendar: Calendar = sanFranciscoCalendar) -> Self {
        let days = dayValues(hours)
        let today = calendar.component(.weekday, from: date) - 1
        let now = calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
        // Overnight openings belong to the previous day's schedule.
        if case .timeRange(let open, let close)? = days[(today + 6) % 7], open > close, now < close {
            return .closes(minutes: close, dayOffset: 0)
        }
        guard let day = days[today] else { return .unknown }
        switch day {
        case .open24Hours: return .open24Hours
        case .timeRange(let open, let close):
            if open < close, now >= open, now < close {
                return .closes(minutes: close, dayOffset: 0)
            }
            if open > close, now >= open {
                return .closes(minutes: close, dayOffset: 1)
            }
            if now < open { return .opens(minutes: open, dayOffset: 0) }
        case .closed: break
        }
        for offset in 1...7 {
            // Don't promise a later opening across days with unknown hours.
            guard let next = days[(today + offset) % 7] else { return .closed }
            switch next {
            case .open24Hours: return .opens(minutes: 0, dayOffset: offset)
            case .timeRange(let open, _): return .opens(minutes: open, dayOffset: offset)
            case .closed: continue
            }
        }
        return .closed
    }

    /// Nil entries mean unknown, including omitted days in partial per-day schedules.
    public static func dayValues(_ hours: String) -> [POPOSDayHours?] {
        let text = hours.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "–", with: "-").replacingOccurrences(of: "—", with: "-")
        let keys = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
        func dayIndex(_ name: String) -> Int? {
            keys.firstIndex(of: name.lowercased())
                ?? POPOSWeeklyHoursSchedule.dayNames.map { $0.lowercased() }.firstIndex(of: name.lowercased())
        }
        func value(_ raw: String) -> POPOSDayHours? {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = trimmed.lowercased()
            if lower == "closed" { return .closed }
            if ["open 24/7", "24/7", "open at all times", "open all the time", "open 24 hours"].contains(lower) { return .open24Hours }
            guard trimmed.range(of: #"^\d{1,2}(?::\d{2})?\s*(?:AM|PM)\s*-\s*\d{1,2}(?::\d{2})?\s*(?:AM|PM)$"#, options: [.regularExpression, .caseInsensitive]) != nil,
                  let range = POPOSWeeklyHoursSchedule.parseTimeRangeString(trimmed), range.open != range.close else { return nil }
            return .timeRange(openMinutes: range.open, closeMinutes: range.close)
        }
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if lines.contains(where: { $0.range(of: #"^(Sun|Mon|Tue|Wed|Thu|Fri|Sat)\s*:"#, options: [.regularExpression, .caseInsensitive]) != nil }) {
            var days = Array<POPOSDayHours?>(repeating: nil, count: 7)
            for line in lines {
                let parts = line.split(separator: ":", maxSplits: 1).map(String.init)
                if parts.count == 2, let index = dayIndex(parts[0].trimmingCharacters(in: .whitespaces)) { days[index] = value(parts[1]) }
            }
            return days
        }
        if let direct = value(text) { return Array(repeating: direct, count: 7) }
        let daily = text.replacingOccurrences(of: #"^Daily\s*:?\s*"#, with: "", options: [.regularExpression, .caseInsensitive])
        if daily != text { return Array(repeating: value(daily), count: 7) }
        // Legacy day ranges, single days, and time-first ranges are all supported.
        var dayText = ""
        var timeText = ""
        if let comma = text.firstIndex(of: ",") {
            timeText = String(text[..<comma])
            dayText = String(text[text.index(after: comma)...])
        } else if let colon = text.firstIndex(of: ":"), text[..<colon].contains(where: { $0.isLetter }) {
            dayText = String(text[..<colon])
            timeText = String(text[text.index(after: colon)...])
        }
        let dayParts = dayText.split(separator: "-").map { $0.trimmingCharacters(in: .whitespaces) }
        if (1...2).contains(dayParts.count), let start = dayIndex(dayParts[0]), let end = dayIndex(dayParts.last!), let hours = value(timeText) {
            var days = Array<POPOSDayHours?>(repeating: .closed, count: 7)
            var index = start
            while true {
                days[index] = hours
                if index == end { break }
                index = (index + 1) % 7
            }
            return days
        }
        return Array(repeating: nil, count: 7)
    }
}
