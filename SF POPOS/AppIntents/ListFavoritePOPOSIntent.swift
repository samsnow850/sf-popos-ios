//
//  ListFavoritePOPOSIntent.swift
//  SF POPOS
//

import AppIntents
import Foundation
import POPOSShared

#if POPOS_SIRI_AI_TOOLS
@AppIntent(.tool)
#endif
@available(iOS 18.0, *)
struct ListFavoritePOPOSIntent: AppIntent {
    static var title: LocalizedStringResource = "List Favorite POPOS"
    static var description = IntentDescription(
        "Lists the person’s saved favorite privately owned public open spaces in San Francisco, including whether each is open now.",
        categoryName: "Places"
    )

    static var parameterSummary: some ParameterSummary {
        Summary("Show my favorite POPOS")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<[POPOSEntity]> & ProvidesDialog & ShowsSnippetView {
        let favorites = FavoritesManager.shared.getVisibleFavoriteLocations()
            .filter { !LocationOverrides.isPermanentlyClosed($0) }
            .map(POPOSEntity.init(location:))
            .sorted { lhs, rhs in
                if lhs.isOpenNow == rhs.isOpenNow {
                    return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
                }
                return lhs.isOpenNow && !rhs.isOpenNow
            }

        let dialog: IntentDialog
        if favorites.isEmpty {
            dialog = IntentDialog(stringLiteral: "You don’t have any favorite POPOS saved yet.")
        } else {
            let openCount = favorites.filter(\.isOpenNow).count
            dialog = IntentDialog(stringLiteral: "You have \(favorites.count) favorite POPOS. \(openCount) \(openCount == 1 ? "is" : "are") open now.")
        }

        return .result(
            value: favorites,
            dialog: dialog,
            view: POPOSPlaceListCardSnippet(places: favorites, heading: "Favorite POPOS")
        )
    }
}
