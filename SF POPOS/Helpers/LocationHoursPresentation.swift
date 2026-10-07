import SwiftUI
import POPOSShared

extension POPOSHoursStatus {
    func localizedSummary(at date: Date = Date()) -> String {
        func time(_ minutes: Int) -> String {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: LanguageManager.shared.effectiveLanguage)
            formatter.timeZone = Self.sanFranciscoCalendar.timeZone
            formatter.dateFormat = minutes % 60 == 0 ? "h a" : "h:mm a"
            let reference = Self.sanFranciscoCalendar.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: minutes / 60, minute: minutes % 60))!
            return formatter.string(from: reference)
        }
        switch self {
        case .unknown: return "status.hours_unknown".localized
        case .closed: return "status.closed".localized
        case .open24Hours: return "status.open_24_7".localized
        case .closes(let minutes, let offset):
            return (offset == 0 ? "status.closes_at" : "status.closes_tomorrow").localized(with: time(minutes))
        case .opens(let minutes, let offset):
            if offset == 0 { return "status.opens_today".localized(with: time(minutes)) }
            if offset == 1 { return "status.opens_tomorrow".localized(with: time(minutes)) }
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: LanguageManager.shared.effectiveLanguage)
            formatter.timeZone = Self.sanFranciscoCalendar.timeZone
            formatter.dateFormat = "EEEE"
            let day = Self.sanFranciscoCalendar.date(byAdding: .day, value: offset, to: date)!
            return "status.opens_day".localized(with: formatter.string(from: day), time(minutes))
        }
    }
}

func locationEntranceNotes(_ location: POPOSLocation) -> String? {
    let notes = LocationOverrides.override(for: location.name)?.accessNotesOverride
    let description = location.localizedDescription.isEmpty ? (location.fullDescription ?? location.description) : location.localizedDescription
    return POPOSEntranceInstructions.from(accessNotes: notes, description: description)
}
