//
//  FindOpenPOPOSIntent.swift
//  SF POPOS
//

import AppIntents
import Foundation

#if POPOS_SIRI_AI_TOOLS
@AppIntent(.tool)
#endif
@available(iOS 18.0, *)
struct FindOpenPOPOSIntent: AppIntent {
    static var title: LocalizedStringResource = "Find Open POPOS"
    static var description = IntentDescription(
        "Finds privately owned public open spaces in San Francisco that are open now. Optionally filters by amenity or place type, and can sort by distance near the person.",
        categoryName: "Places"
    )

    @Parameter(
        title: "Near Me",
        description: "When true, sorts results by walking distance from the person’s current location.",
        default: true
    )
    var nearMe: Bool

    @Parameter(
        title: "Amenity",
        description: "Optional amenity filter such as indoor, outdoor, rooftop, restrooms, seating, food, or Wi‑Fi."
    )
    var amenity: POPOSAmenityFilter?

    @Parameter(
        title: "Place Type",
        description: "Optional free-text type hint such as plaza, rooftop, indoor park, terrace, or garden."
    )
    var placeType: String?

    @Parameter(
        title: "Limit",
        description: "Maximum number of places to return, from 1 to 10.",
        default: 5
    )
    var limit: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Find open POPOS") {
            \.$nearMe
            \.$amenity
            \.$placeType
            \.$limit
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<[POPOSEntity]> & ProvidesDialog & ShowsSnippetView {
        let capped = min(max(limit, 1), 10)
        var matches = POPOSCatalogAccess.openLocations(matching: placeType, amenity: amenity)
        if nearMe {
            matches = POPOSCatalogAccess.sortedByDistance(matches, from: POPOSCatalogAccess.currentUserLocation())
        } else {
            matches.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }

        let entities = Array(matches.prefix(capped)).map(POPOSEntity.init(location:))
        let heading: String
        if let amenity {
            heading = "Open POPOS with \(amenity.rawValue)"
        } else if let placeType, !placeType.isEmpty {
            heading = "Open \(placeType) POPOS"
        } else {
            heading = nearMe ? "Open POPOS near you" : "Open POPOS"
        }

        let dialog: IntentDialog
        if entities.isEmpty {
            dialog = IntentDialog(stringLiteral: "I couldn’t find any open POPOS that match right now.")
        } else if entities.count == 1, let only = entities.first {
            dialog = IntentDialog(stringLiteral: "\(only.name) is open. \(only.openStatus). It’s at \(only.address).")
        } else {
            let names = entities.prefix(3).map(\.name).joined(separator: ", ")
            dialog = IntentDialog(stringLiteral: "I found \(entities.count) open POPOS, including \(names).")
        }

        return .result(
            value: entities,
            dialog: dialog,
            view: POPOSPlaceListCardSnippet(places: entities, heading: heading)
        )
    }
}
