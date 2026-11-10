//
//  OnboardingPlanBuilder.swift
//  SF POPOS
//
//  Interests the user picks during onboarding, and the ranking that turns them (plus the
//  user's location, when shared) into the short "plan" of places shown at the end.
//

import CoreLocation
import Foundation

enum OnboardingInterest: String, CaseIterable, Identifiable {
    case views
    case gardens
    case indoor
    case food
    case art
    case work

    var id: String { rawValue }

    var titleKey: String { "onboarding.interest.\(rawValue)" }

    var systemImage: String {
        switch self {
        case .views: return "sun.horizon.fill"
        case .gardens: return "leaf.fill"
        case .indoor: return "building.2.fill"
        case .food: return "cup.and.saucer.fill"
        case .art: return "paintpalette.fill"
        case .work: return "laptopcomputer"
        }
    }

    func matches(_ location: POPOSLocation) -> Bool {
        let blob = (location.description + " " + (location.fullDescription ?? "")).lowercased()
        switch self {
        case .views:
            let type = location.type?.lowercased() ?? ""
            return type.contains("terrace") || type.contains("sky")
                || blob.contains("rooftop") || blob.contains("roof terrace") || blob.contains("views")
        case .gardens:
            let amenities = location.amenities?.lowercased() ?? ""
            return amenities.contains("garden") || blob.contains("garden") || blob.contains("landscap")
        case .indoor:
            return isIndoorAmenityMatch(location)
        case .food:
            return hasFoodService(location)
        case .art:
            return hasArt(location)
        case .work:
            return hasWiFiAmenity(location)
        }
    }
}

struct OnboardingPlanItem: Identifiable {
    let location: POPOSLocation
    let distanceMeters: Double?
    let matchedInterests: [OnboardingInterest]
    let isOpenNow: Bool

    var id: UUID { location.id }
}

struct OnboardingPlan {
    let items: [OnboardingPlanItem]
    /// True when the ranking used the user's real position (and they are actually near the city).
    let isNearby: Bool
}

@MainActor
enum OnboardingPlanBuilder {
    static let planSize = 4

    /// Farther than this from every space means the user is not in San Francisco, so
    /// "closest to you" would be meaningless and we fall back to city highlights.
    private static let maxNearbyMeters: Double = 40_000
    /// Each matched interest counts as this many meters of extra closeness.
    private static let interestBonusMeters: Double = 300
    private static let openNowBonusMeters: Double = 200

    static var totalSpaceCount: Int {
        visibleLocations.count
    }

    static func build(userLocation: CLLocation?, interests: Set<OnboardingInterest>) -> OnboardingPlan {
        let candidates = visibleLocations.map { location -> OnboardingPlanItem in
            OnboardingPlanItem(
                location: location,
                distanceMeters: calculateDistance(from: userLocation, to: location),
                matchedInterests: OnboardingInterest.allCases.filter { interests.contains($0) && $0.matches(location) },
                isOpenNow: isLocationOpenNow(location)
            )
        }

        let nearestMeters = candidates.compactMap(\.distanceMeters).min()
        let isNearby = nearestMeters.map { $0 <= maxNearbyMeters } ?? false

        let ranked: [OnboardingPlanItem]
        if isNearby {
            ranked = candidates.sorted { score($0) < score($1) }
        } else {
            // No usable position: lead with interest matches, then the best-reviewed spaces.
            ranked = candidates.sorted {
                if $0.matchedInterests.count != $1.matchedInterests.count {
                    return $0.matchedInterests.count > $1.matchedInterests.count
                }
                if ($0.rating ?? 0) != ($1.rating ?? 0) {
                    return ($0.rating ?? 0) > ($1.rating ?? 0)
                }
                return $0.location.name < $1.location.name
            }
        }

        let items = Array(ranked.prefix(planSize)).map { item in
            // Distances are only worth showing when they are real and local.
            isNearby ? item : OnboardingPlanItem(
                location: item.location,
                distanceMeters: nil,
                matchedInterests: item.matchedInterests,
                isOpenNow: item.isOpenNow
            )
        }
        return OnboardingPlan(items: items, isNearby: isNearby)
    }

    /// Lower is better.
    private static func score(_ item: OnboardingPlanItem) -> Double {
        var value = item.distanceMeters ?? .greatestFiniteMagnitude
        value -= Double(item.matchedInterests.count) * interestBonusMeters
        if item.isOpenNow { value -= openNowBonusMeters }
        return value
    }

    private static var visibleLocations: [POPOSLocation] {
        LocationDataManager.shared.allLocations.filter {
            !LocationOverrides.isHidden($0) &&
                !isPermanentlyClosed($0) &&
                $0.latitude != nil &&
                $0.longitude != nil &&
                POPOSImageCatalogStore.showsImages(for: $0)
        }
    }
}

private extension OnboardingPlanItem {
    var rating: Double? { location.rating }
}
