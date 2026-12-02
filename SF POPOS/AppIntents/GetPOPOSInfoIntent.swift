//
//  GetPOPOSInfoIntent.swift
//  SF POPOS
//

import AppIntents
import Foundation

#if POPOS_SIRI_AI_TOOLS
@AppIntent(.tool)
#endif
@available(iOS 18.0, *)
struct GetPOPOSInfoIntent: AppIntent {
    static var title: LocalizedStringResource = "Get POPOS Info"
    static var description = IntentDescription(
        "Looks up a privately owned public open space (POPOS) in San Francisco and returns its hours, address, open status, and description.",
        categoryName: "Places"
    )

    @Parameter(
        title: "Place",
        description: "The POPOS place to look up, by name such as 100 First or Salesforce Park style names."
    )
    var place: POPOSEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Get info for \(\.$place)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<POPOSEntity> & ProvidesDialog & ShowsSnippetView {
        let dialog = IntentDialog(stringLiteral: "\(place.name) is at \(place.address). \(place.openStatus). Hours: \(place.hours).")
        return .result(
            value: place,
            dialog: dialog,
            view: POPOSPlaceCardSnippet(place: place)
        )
    }
}
