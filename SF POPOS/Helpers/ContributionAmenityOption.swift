//
//  ContributionAmenityOption.swift
//  SF POPOS
//

import Foundation
import SwiftUI

enum ContributionAmenityOption: String, CaseIterable, Identifiable, Hashable {
    case seating
    case wifi
    case restrooms
    case food
    case indoor
    case outdoor
    case terrace
    case garden
    case art
    case view

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .seating: return "popos.amenity.seating".localized
        case .wifi: return "popos.amenity.wifi".localized
        case .restrooms: return "popos.amenity.restroom".localized
        case .food: return "popos.amenity.food".localized
        case .indoor: return "popos.amenity.indoor".localized
        case .outdoor: return "popos.amenity.outdoor".localized
        case .terrace: return "amenity.terrace".localized
        case .garden: return "amenity.garden".localized
        case .art: return "popos.amenity.art".localized
        case .view: return "popos.amenity.view".localized
        }
    }

    var systemImageName: String {
        switch self {
        case .seating: return "chair.fill"
        case .wifi: return "wifi"
        case .restrooms: return "toilet.fill"
        case .food: return "fork.knife"
        case .indoor: return "building.2.fill"
        case .outdoor: return "sun.max.fill"
        case .terrace: return "building.fill"
        case .garden: return "leaf.fill"
        case .art: return "paintpalette.fill"
        case .view: return "binoculars.fill"
        }
    }

    /// Catalog-style English label written into `amenitiesOverride`.
    var catalogLabel: String {
        switch self {
        case .seating: return "Seating"
        case .wifi: return "Wi-Fi"
        case .restrooms: return "Restrooms"
        case .food: return "Food"
        case .indoor: return "Indoor"
        case .outdoor: return "Outdoor"
        case .terrace: return "Terrace"
        case .garden: return "Garden"
        case .art: return "Art"
        case .view: return "View"
        }
    }

    static let allKeys: [String] = allCases.map(\.rawValue)

    static func parseCatalogAmenities(_ raw: String?) -> Set<ContributionAmenityOption> {
        guard let raw, !raw.isEmpty else { return [] }
        let parts = raw.lowercased()
            .components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        var result = Set<ContributionAmenityOption>()
        for option in allCases {
            let label = option.catalogLabel.lowercased()
            let key = option.rawValue
            if parts.contains(where: { $0 == label || $0 == key || $0.contains(label) || $0.contains(key) }) {
                result.insert(option)
            }
        }
        return result
    }

    static func catalogString(from keys: [String]) -> String {
        keys.compactMap { ContributionAmenityOption(rawValue: $0)?.catalogLabel }.joined(separator: ", ")
    }
}
