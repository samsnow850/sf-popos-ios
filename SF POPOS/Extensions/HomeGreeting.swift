//
//  HomeGreeting.swift
//  SF POPOS
//
//  Short home-screen title based on the time of day (and a weekend / Friday touch).
//

import Foundation

enum HomeGreeting {
    static func current(at date: Date = Date(), calendar: Calendar = .current) -> String {
        let hour = calendar.component(.hour, from: date)
        let weekday = calendar.component(.weekday, from: date) // 1 = Sunday … 7 = Saturday

        // Day-of-week greeting for the daytime hours only; evenings and nights keep their own.
        if (6...17).contains(hour) {
            switch weekday {
            case 6 where hour >= 12:
                return dayGreeting("day.friday")
            case 7:
                return dayGreeting("day.saturday")
            case 1:
                return dayGreeting("day.sunday")
            default:
                break
            }
        }

        switch hour {
        case 4..<6: return "home.greeting.early_bird".localized
        case 6..<12: return "home.greeting.morning".localized
        case 12..<17: return "home.greeting.afternoon".localized
        case 17..<21: return "home.greeting.evening".localized
        case 21..<24: return "home.greeting.night".localized
        default: return "home.greeting.late_night".localized
        }
    }

    private static func dayGreeting(_ dayKey: String) -> String {
        "home.greeting.happy_day".localized(with: dayKey.localized)
    }
}
