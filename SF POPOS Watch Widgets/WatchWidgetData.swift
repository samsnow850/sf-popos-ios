//
//  WatchWidgetData.swift
//  SF POPOS Watch Widgets
//
//  Reads the same catalog, hours engine and synced live patches as the Watch app (through POPOSShared).
//

import CoreLocation
import Foundation
import POPOSShared
import WidgetKit

struct WatchWidgetPlace: Identifiable {
    let id: UUID
    let name: String
    let isOpen: Bool
    let summary: String
    let distanceMeters: Double?
}

struct WatchWidgetEntry: TimelineEntry {
    let date: Date
    /// Every (visible) place that is open at `date`, nearest first.
    let open: [WatchWidgetPlace]
    let totalPlaces: Int
    /// Saved places, open ones first.
    let saved: [WatchWidgetPlace]
    var savedOpenCount: Int { saved.filter(\.isOpen).count }
}

enum WatchWidgetData {
    static func entry(at date: Date) -> WatchWidgetEntry {
        POPOSSyncCache.applyCachedOverrides()
        let places = LocationOverrides.publicCatalog()
        let location = lastKnownLocation()

        func make(_ place: POPOSLocation) -> WatchWidgetPlace {
            let permanentlyClosed = LocationOverrides.isPermanentlyClosed(place)
            let status = POPOSHoursStatus.evaluate(LocationOverrides.effectiveHours(for: place), at: date)
            return WatchWidgetPlace(
                id: place.id,
                name: place.localizedName,
                isOpen: !permanentlyClosed && status.isOpen == true,
                summary: permanentlyClosed ? "status.permanently_closed".localized : status.localizedSummary(at: date),
                distanceMeters: calculateDistance(from: location, to: place)
            )
        }

        let all = places.map(make)
        let open = all.filter(\.isOpen).sorted(by: nearestFirst)

        let favoriteIDs = FavoritesManager.shared.favoriteIDs
        let saved = all.filter { favoriteIDs.contains($0.id) }
            .sorted { lhs, rhs in
                if lhs.isOpen != rhs.isOpen { return lhs.isOpen }
                return nearestFirst(lhs, rhs)
            }

        return WatchWidgetEntry(date: date, open: open, totalPlaces: places.count, saved: saved)
    }

    /// Entries every half hour for the next 12 hours, so open/closed changes without the app running.
    static func timeline() -> Timeline<WatchWidgetEntry> {
        let calendar = Calendar.current
        let now = Date()
        let start = calendar.dateInterval(of: .hour, for: now).map { interval -> Date in
            let minutes = calendar.component(.minute, from: now)
            return minutes >= 30 ? interval.start.addingTimeInterval(30 * 60) : interval.start
        } ?? now
        var entries = [entry(at: now)]
        for step in 0..<24 {
            let date = start.addingTimeInterval(Double(step + 1) * 30 * 60)
            entries.append(entry(at: date))
        }
        return Timeline(entries: entries, policy: .after(entries.last?.date ?? now.addingTimeInterval(12 * 3600)))
    }

    private static func nearestFirst(_ lhs: WatchWidgetPlace, _ rhs: WatchWidgetPlace) -> Bool {
        switch (lhs.distanceMeters, rhs.distanceMeters) {
        case let (l?, r?): return l < r
        case (nil, _?): return false
        case (_?, nil): return true
        default: return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    /// The Watch app saves the last location it got into the shared app group.
    private static func lastKnownLocation() -> CLLocation? {
        guard let defaults = UserDefaults(suiteName: POPOSSyncCache.appGroup),
              defaults.object(forKey: "lastKnownLatitude") != nil else { return nil }
        let latitude = defaults.double(forKey: "lastKnownLatitude")
        let longitude = defaults.double(forKey: "lastKnownLongitude")
        guard latitude != 0 || longitude != 0 else { return nil }
        return CLLocation(latitude: latitude, longitude: longitude)
    }
}
