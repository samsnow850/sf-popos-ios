//
//  WatchStore.swift
//  SF POPOS Watch Watch App
//
//  The Watch app's single source of truth. It reads the same catalog, hours engine and live admin
//  patches as the iPhone app (through POPOSShared), instead of keeping its own copy.
//

import CoreLocation
import POPOSShared
import SwiftUI
import WidgetKit

@MainActor
final class WatchStore: ObservableObject {
    static let shared = WatchStore()

    let locationManager = LocationManager()

    /// Bumped whenever synced data or favorites change so views recompute.
    @Published private(set) var revision = 0
    @Published private(set) var ratings: [String: POPOSCachedRating] = [:]
    @Published private(set) var lastSyncedAt: Date?
    /// Ticks once a minute (and when the app becomes active) so open/closed text stays current.
    @Published private(set) var now = Date()

    private init() {
        POPOSSyncCache.applyCachedOverrides()
        ratings = POPOSSyncCache.ratings()
        lastSyncedAt = POPOSSyncCache.lastSyncedAt
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshNow() }
        }
    }

    func refreshNow() { now = Date() }

    // MARK: Catalog

    /// Bundled catalog with the iPhone's live patches applied, minus places an admin hid.
    var places: [POPOSLocation] {
        _ = revision
        return LocationOverrides.publicCatalog()
    }

    var favoritePlaces: [POPOSLocation] {
        _ = revision
        return FavoritesManager.shared.getVisibleFavoriteLocations()
            .sorted { $0.localizedName.localizedCaseInsensitiveCompare($1.localizedName) == .orderedAscending }
    }

    func isFavorite(_ place: POPOSLocation) -> Bool {
        _ = revision
        return FavoritesManager.shared.isFavorite(place)
    }

    func toggleFavorite(_ place: POPOSLocation) {
        FavoritesManager.shared.toggleFavorite(place)
        revision += 1
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Status, distance, ratings

    func status(for place: POPOSLocation, at date: Date? = nil) -> WatchPlaceStatus {
        WatchPlaceStatus.evaluate(place, at: date ?? now)
    }

    func distanceMeters(to place: POPOSLocation) -> Double? {
        calculateDistance(from: locationManager.location, to: place)
    }

    func distanceText(to place: POPOSLocation) -> String? {
        distanceMeters(to: place).map(formatDistance)
    }

    func rating(for place: POPOSLocation) -> POPOSCachedRating? {
        if let cached = ratings[place.name] { return cached }
        if let rating = place.rating, let count = place.reviewCount, rating > 0, count > 0 {
            return POPOSCachedRating(rating: rating, reviewCount: count)
        }
        return nil
    }

    /// Nearest first when the Watch has a location, otherwise alphabetical.
    func sortedByProximity(_ list: [POPOSLocation]) -> [POPOSLocation] {
        if locationManager.location != nil {
            return list.sorted { (distanceMeters(to: $0) ?? .infinity) < (distanceMeters(to: $1) ?? .infinity) }
        }
        return list.sorted { $0.localizedName.localizedCaseInsensitiveCompare($1.localizedName) == .orderedAscending }
    }

    func openNow() -> [POPOSLocation] {
        sortedByProximity(places.filter { status(for: $0).kind == .open })
    }

    // MARK: Sync from the iPhone

    func applySync(overrides: [String: [String: Any]]?, ratings newRatings: [String: [String: Any]]?, syncedAt: Date) {
        if let overrides {
            POPOSSyncCache.saveOverrides(overrides)
            POPOSSyncCache.applyCachedOverrides()
        }
        if let newRatings {
            POPOSSyncCache.saveRatings(newRatings)
            ratings = POPOSSyncCache.ratings()
        }
        POPOSSyncCache.lastSyncedAt = syncedAt
        lastSyncedAt = syncedAt
        revision += 1
        WidgetCenter.shared.reloadAllTimelines()
    }

    func favoritesChangedFromSync() {
        revision += 1
        WidgetCenter.shared.reloadAllTimelines()
    }
}

// MARK: - Status

struct WatchPlaceStatus {
    enum Kind { case open, closed, unknown, permanentlyClosed }

    let kind: Kind
    /// "Closes at 6 PM", "Opens tomorrow at 8 AM", ...
    let summary: String

    var color: Color {
        switch kind {
        case .open: return .green
        case .closed, .permanentlyClosed: return .red
        case .unknown: return .gray
        }
    }

    var label: String {
        switch kind {
        case .open: return "filter.open_now_label".localized
        case .closed: return "status.closed".localized
        case .unknown: return "status.hours_unknown".localized
        case .permanentlyClosed: return "status.permanently_closed".localized
        }
    }

    static func evaluate(_ place: POPOSLocation, at date: Date) -> WatchPlaceStatus {
        if LocationOverrides.isPermanentlyClosed(place) {
            let message = LocationOverrides.customClosedMessage(for: place.name) ?? "status.permanently_closed".localized
            return WatchPlaceStatus(kind: .permanentlyClosed, summary: message)
        }
        let status = POPOSHoursStatus.evaluate(LocationOverrides.effectiveHours(for: place), at: date)
        let kind: Kind = status.isOpen == true ? .open : (status.isOpen == false ? .closed : .unknown)
        return WatchPlaceStatus(kind: kind, summary: status.localizedSummary(at: date))
    }
}
