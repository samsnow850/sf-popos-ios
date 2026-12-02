//
//  POPOSEntity.swift
//  SF POPOS
//
//  App Entity for a privately owned public open space (POPOS) in San Francisco.
//

import AppIntents
import CoreSpotlight
import Foundation
import POPOSShared

@available(iOS 18.0, *)
struct POPOSEntity: AppEntity, IndexedEntity, URLRepresentableEntity {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "POPOS",
        numericFormat: "\(placeholder: .int) POPOS places"
    )

    static var defaultQuery = POPOSEntityQuery()

    static var urlRepresentation: EntityURLRepresentation<POPOSEntity> {
        "sfpopos://location?id=\(.id)"
    }

    /// Stable place identifier used by deep links and favorites.
    var id: UUID

    /// Display name of the POPOS place.
    var name: String

    /// Street address in San Francisco.
    var address: String

    /// Kind of space, such as plaza, indoor park, or sky terrace.
    var placeType: String?

    /// Published hours text for the place.
    var hours: String

    /// Whether the space is open right now, closed, or unknown.
    var openStatus: String

    /// True when the place is open at the moment of the request.
    var isOpenNow: Bool

    /// Amenities such as seating, restrooms, or Wi‑Fi.
    var amenities: String?

    /// Short description of the place.
    var summary: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(name)",
            subtitle: "\(openStatus) · \(address)",
            image: .init(systemName: isOpenNow ? "leaf.fill" : "leaf")
        )
    }

    var attributeSet: CSSearchableItemAttributeSet {
        let attributes = CSSearchableItemAttributeSet(contentType: .content)
        attributes.title = name
        attributes.contentDescription = [summary, openStatus, hours].joined(separator: ". ")
        attributes.namedLocation = address
        attributes.keywords = [
            "POPOS",
            "San Francisco",
            "public open space",
            placeType,
            amenities
        ].compactMap { $0 }
        return attributes
    }

    init(location: POPOSLocation) {
        self.id = location.id
        self.name = location.localizedName
        self.address = location.address
        self.placeType = location.localizedType ?? location.type
        self.hours = LocationOverrides.effectiveHours(for: location)
        self.openStatus = POPOSCatalogAccess.openStatusSummary(for: location)
        self.isOpenNow = POPOSCatalogAccess.isOpen(location)
        self.amenities = location.localizedAmenities ?? location.amenities
        let description = location.localizedDescription
        self.summary = description.isEmpty ? (location.fullDescription ?? location.description) : description
    }

    var deepLink: URL {
        POPOSCatalogAccess.deepLink(for: id)
    }
}

@available(iOS 18.0, *)
struct POPOSEntityQuery: EntityStringQuery, EnumerableEntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [POPOSEntity] {
        identifiers.compactMap { id in
            POPOSCatalogAccess.location(id: id).map(POPOSEntity.init(location:))
        }
    }

    func entities(matching string: String) async throws -> [POPOSEntity] {
        POPOSCatalogAccess.search(string).map(POPOSEntity.init(location:))
    }

    func suggestedEntities() async throws -> [POPOSEntity] {
        let open = POPOSCatalogAccess.openLocations()
        let pool = open.isEmpty ? POPOSCatalogAccess.visibleLocations() : open
        return Array(pool.prefix(12)).map(POPOSEntity.init(location:))
    }

    func allEntities() async throws -> [POPOSEntity] {
        POPOSCatalogAccess.visibleLocations().map(POPOSEntity.init(location:))
    }
}
