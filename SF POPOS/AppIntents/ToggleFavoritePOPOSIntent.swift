//
//  ToggleFavoritePOPOSIntent.swift
//  SF POPOS
//

import AppIntents
import Foundation
import POPOSShared

#if POPOS_SIRI_AI_TOOLS
@AppIntent(.tool)
#endif
@available(iOS 18.0, *)
struct ToggleFavoritePOPOSIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle Favorite POPOS"
    static var description = IntentDescription(
        "Adds a POPOS place to the person’s favorites, or removes it if it is already saved.",
        categoryName: "Places"
    )

    @Parameter(
        title: "Place",
        description: "The POPOS place to add or remove from favorites."
    )
    var place: POPOSEntity

    @Parameter(
        title: "Make Favorite",
        description: "When true, saves the place. When false, removes it. Leave unset to toggle."
    )
    var makeFavorite: Bool?

    static var parameterSummary: some ParameterSummary {
        Summary("Update favorite for \(\.$place)") {
            \.$makeFavorite
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<POPOSEntity> & ProvidesDialog & ShowsSnippetView {
        guard let location = POPOSCatalogAccess.location(id: place.id) else {
            throw POPOSIntentError.placeNotFound
        }

        let favorites = FavoritesManager.shared
        let currentlyFavorite = favorites.isFavorite(location)
        let shouldFavorite = makeFavorite ?? !currentlyFavorite

        if shouldFavorite, !currentlyFavorite {
            favorites.addFavorite(location)
        } else if !shouldFavorite, currentlyFavorite {
            favorites.removeFavorite(location)
        }

        let updated = POPOSEntity(location: location)
        let dialog = IntentDialog(
            stringLiteral: shouldFavorite
                ? "Saved \(updated.name) to your favorites."
                : "Removed \(updated.name) from your favorites."
        )

        return .result(
            value: updated,
            dialog: dialog,
            view: POPOSPlaceCardSnippet(place: updated)
        )
    }
}

enum POPOSIntentError: Error, CustomLocalizedStringResourceConvertible {
    case placeNotFound

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .placeNotFound:
            "That POPOS place couldn’t be found."
        }
    }
}
