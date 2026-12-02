//
//  POPOSCatalogAccess.swift
//  SF POPOS
//
//  Shared catalog helpers for App Intents — same visibility rules as widgets.
//

import AppIntents
import CoreLocation
import Foundation
import POPOSShared

enum POPOSCatalogAccess {
    /// Places people can ask Siri about: not hidden, not permanently closed.
    static func visibleLocations() -> [POPOSLocation] {
        LocationDataManager.shared.allLocations
            .filter { !LocationOverrides.isHidden($0) && !LocationOverrides.isPermanentlyClosed($0) }
            .map { LocationOverrides.resolved($0) }
    }

    static func location(id: UUID) -> POPOSLocation? {
        visibleLocations().first { $0.id == id }
    }

    static func deepLink(for id: UUID) -> URL {
        URL(string: "sfpopos://location?id=\(id.uuidString)")!
    }

    static func favoritesURL() -> URL {
        URL(string: "sfpopos://favorites")!
    }

    static func mapURL() -> URL {
        URL(string: "sfpopos://map")!
    }

    static func openStatusSummary(for location: POPOSLocation, at date: Date = Date()) -> String {
        POPOSHoursStatus.evaluate(LocationOverrides.effectiveHours(for: location), at: date)
            .localizedSummary(at: date)
    }

    static func isOpen(_ location: POPOSLocation, at date: Date = Date()) -> Bool {
        isLocationOpenNow(location)
    }

    static func subtitle(for location: POPOSLocation) -> String {
        if let type = location.localizedType ?? location.type, !type.isEmpty {
            return type
        }
        return "Public open space"
    }

    static func search(_ query: String) -> [POPOSLocation] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return visibleLocations() }
        let needle = trimmed.lowercased()
        return visibleLocations().filter { location in
            location.name.lowercased().contains(needle)
                || location.localizedName.lowercased().contains(needle)
                || location.address.lowercased().contains(needle)
                || (location.type?.lowercased().contains(needle) ?? false)
                || (location.amenities?.lowercased().contains(needle) ?? false)
                || location.description.lowercased().contains(needle)
        }
    }

    static func openLocations(matching typeHint: String? = nil) -> [POPOSLocation] {
        visibleLocations().filter { location in
            guard isOpen(location) else { return false }
            if let typeHint {
                let hint = typeHint.lowercased()
                let blob = [
                    location.type ?? "",
                    location.amenities ?? "",
                    location.description,
                    location.name
                ].joined(separator: " ").lowercased()
                if !blob.contains(hint) { return false }
            }
            return true
        }
    }

    @available(iOS 18.0, *)
    static func openLocations(matching typeHint: String? = nil, amenity: POPOSAmenityFilter?) -> [POPOSLocation] {
        openLocations(matching: typeHint).filter { location in
            guard let amenity else { return true }
            return amenity.matches(location)
        }
    }

    static func sortedByDistance(_ locations: [POPOSLocation], from userLocation: CLLocation?) -> [POPOSLocation] {
        guard let userLocation else {
            return locations.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
        return locations.sorted { lhs, rhs in
            let ld = calculateDistance(from: userLocation, to: lhs) ?? .greatestFiniteMagnitude
            let rd = calculateDistance(from: userLocation, to: rhs) ?? .greatestFiniteMagnitude
            if ld == rd {
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
            return ld < rd
        }
    }

    static func currentUserLocation() -> CLLocation? {
        let manager = CLLocationManager()
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            return manager.location
        default:
            return nil
        }
    }
}

/// Amenity filters Siri can pass into find intents.
@available(iOS 18.0, *)
enum POPOSAmenityFilter: String, AppEnum {
    case outdoor
    case indoor
    case restrooms
    case seating
    case food
    case wifi
    case rooftop

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Amenity")

    static var caseDisplayRepresentations: [POPOSAmenityFilter: DisplayRepresentation] = [
        .outdoor: "Outdoor",
        .indoor: "Indoor",
        .restrooms: "Restrooms",
        .seating: "Seating",
        .food: "Food",
        .wifi: "Wi‑Fi",
        .rooftop: "Rooftop"
    ]

    func matches(_ location: POPOSLocation) -> Bool {
        switch self {
        case .outdoor:
            return matchesAmenityListFilter(location, .outdoor)
        case .indoor:
            return matchesAmenityListFilter(location, .indoor)
        case .restrooms:
            return matchesAmenityListFilter(location, .restrooms)
        case .seating:
            return matchesAmenityListFilter(location, .seating)
        case .food:
            return matchesAmenityListFilter(location, .food)
        case .wifi:
            return matchesAmenityListFilter(location, .outdoorWifi)
        case .rooftop:
            let tags = POPOSDiscoveryEngine.tags(for: location)
            return tags.contains(.rooftop)
        }
    }
}
