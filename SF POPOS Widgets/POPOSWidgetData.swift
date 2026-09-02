//
//  POPOSWidgetData.swift
//  SF POPOS Widgets
//
//  Reads the bundled catalog (and the shared favorites written by the app) and
//  turns it into the small, Sendable snapshots the timeline providers hand to SwiftUI.
//

import Foundation
import POPOSShared

/// One space as the widget needs it: already resolved, already formatted, no live lookups in the view.
struct POPOSWidgetSpace: Identifiable, Hashable {
    let id: UUID
    let name: String
    let subtitle: String
    let status: String
    let isOpen: Bool
    let closesSoon: Bool

    var deepLink: URL { POPOSWidgetLink.location(id) }
}

enum POPOSWidgetLink {
    static let favorites = URL(string: "sfpopos://favorites")!
    static let map = URL(string: "sfpopos://map")!

    static func location(_ id: UUID) -> URL {
        URL(string: "sfpopos://location?id=\(id.uuidString)") ?? map
    }
}

enum POPOSWidgetData {
    static let appGroupName = "group.com.sfpopos.app"

    private static let favoriteIDsKey = "favoriteLocationIDs"
    private static let favoriteNamesKey = "favoriteLocationNames"

    // MARK: - Catalog

    /// Everything the app would show in a list: hidden and permanently closed places stay out.
    static func visibleLocations() -> [POPOSLocation] {
        LocationDataManager.shared.allLocations
            .filter { !LocationOverrides.isHidden($0) && !LocationOverrides.isPermanentlyClosed($0) }
            .map { LocationOverrides.resolved($0) }
    }

    // MARK: - Open now

    static func openNow(at date: Date, calendar: Calendar = .current) -> [POPOSWidgetSpace] {
        visibleLocations()
            .compactMap { location in
                let schedule = schedule(for: location)
                guard schedule.isOpen(at: date, calendar: calendar) else { return nil }
                return space(for: location, schedule: schedule, at: date, calendar: calendar)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Rotates the list so the featured space changes through the day — a widget that never
    /// changes stops being read. Deterministic per 30-minute slot, so it matches the timeline entries.
    static func rotated(_ spaces: [POPOSWidgetSpace], at date: Date) -> [POPOSWidgetSpace] {
        guard spaces.count > 1 else { return spaces }
        let slot = Int(date.timeIntervalSince1970 / rotationInterval)
        let offset = ((slot % spaces.count) + spaces.count) % spaces.count
        return Array(spaces[offset...] + spaces[..<offset])
    }

    // MARK: - Favorites

    /// Favorites are written to the shared app group by `FavoritesManager`; read them directly so
    /// the widget process never mutates the user's saved list.
    static func favorites(at date: Date, calendar: Calendar = .current) -> [POPOSWidgetSpace] {
        let defaults = UserDefaults(suiteName: appGroupName)
        let savedIDs = Set(((defaults?.array(forKey: favoriteIDsKey) as? [String]) ?? []).compactMap(UUID.init(uuidString:)))
        let savedNames = Set((defaults?.array(forKey: favoriteNamesKey) as? [String]) ?? [])

        let all = visibleLocations()
        var matched = all.filter { savedIDs.contains($0.id) }
        if matched.isEmpty, !savedNames.isEmpty {
            // Same name fallback `FavoritesManager` uses when stored IDs predate a catalog change.
            matched = all.filter { savedNames.contains($0.name) }
        }

        return matched
            .map { space(for: $0, schedule: schedule(for: $0), at: date, calendar: calendar) }
            .sorted { lhs, rhs in
                lhs.isOpen == rhs.isOpen
                    ? lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
                    : lhs.isOpen
            }
    }

    // MARK: - Timeline refresh points

    static let rotationInterval: TimeInterval = 30 * 60

    /// Half-hour marks covering the rest of the day, so status lines and the featured pick stay honest
    /// without the widget having to ask the app to reload.
    static func refreshDates(from date: Date, count: Int = 24) -> [Date] {
        let start = date.timeIntervalSince1970
        let firstSlot = (start / rotationInterval).rounded(.down) * rotationInterval
        return (0..<count).map { index in
            Date(timeIntervalSince1970: firstSlot + Double(index) * rotationInterval)
        }
    }

    // MARK: - Helpers

    private static func schedule(for location: POPOSLocation) -> POPOSWeeklyHoursSchedule {
        POPOSWeeklyHoursSchedule.parse(from: LocationOverrides.effectiveHours(for: location))
    }

    private static func space(
        for location: POPOSLocation,
        schedule: POPOSWeeklyHoursSchedule,
        at date: Date,
        calendar: Calendar
    ) -> POPOSWidgetSpace {
        let status = POPOSDiscoveryEngine.statusText(schedule: schedule, date: date, calendar: calendar)
        return POPOSWidgetSpace(
            id: location.id,
            name: location.name,
            subtitle: subtitle(for: location),
            status: status,
            isOpen: schedule.isOpen(at: date, calendar: calendar),
            closesSoon: status.hasPrefix("Closes in")
        )
    }

    /// Amenity words that describe what kind of space it is, best first. A record with no `type`
    /// falls back to one of these rather than to whatever amenity happens to be listed first —
    /// "Plaza" tells you something; "Seating" does not.
    private static let descriptiveAmenities = ["Terrace", "Rooftop", "Garden", "Plaza", "Park", "Indoor", "Walkway", "Atrium"]

    private static func subtitle(for location: POPOSLocation) -> String {
        if let type = location.type?.trimmingCharacters(in: .whitespaces), !type.isEmpty {
            return type
        }
        let amenities = (location.amenities ?? "")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        if let descriptive = descriptiveAmenities.first(where: { word in
            amenities.contains { $0.caseInsensitiveCompare(word) == .orderedSame }
        }) {
            return descriptive
        }
        return "Public open space"
    }
}

// MARK: - Placeholder content

extension POPOSWidgetSpace {
    /// Used for gallery previews and redacted placeholders, where hitting the catalog would be wasted work.
    static let samples: [POPOSWidgetSpace] = [
        POPOSWidgetSpace(id: UUID(), name: "343 Sansome", subtitle: "Sun Terrace", status: "Open until 6PM", isOpen: true, closesSoon: false),
        POPOSWidgetSpace(id: UUID(), name: "101 California", subtitle: "Plaza", status: "Open 24/7", isOpen: true, closesSoon: false),
        POPOSWidgetSpace(id: UUID(), name: "181 Fremont", subtitle: "Indoor Park", status: "Closes in 45 min", isOpen: true, closesSoon: true),
        POPOSWidgetSpace(id: UUID(), name: "150 California", subtitle: "Urban Garden", status: "Open until 6PM", isOpen: true, closesSoon: false),
        POPOSWidgetSpace(id: UUID(), name: "100 Pine", subtitle: "Garden", status: "Open until 6PM", isOpen: true, closesSoon: false),
        POPOSWidgetSpace(id: UUID(), name: "Empire Park", subtitle: "Park", status: "Open until 6PM", isOpen: true, closesSoon: false)
    ]
}
