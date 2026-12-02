//
//  OpenPOPOSIntent.swift
//  SF POPOS
//

import AppIntents
import Foundation

#if POPOS_SIRI_AI_TOOLS
@AppIntent(.tool)
#endif
@available(iOS 18.0, *)
struct OpenPOPOSIntent: AppIntent {
    static var title: LocalizedStringResource = "Open POPOS"
    static var description = IntentDescription(
        "Opens a privately owned public open space in the SF POPOS app so the person can see photos, hours, and directions.",
        categoryName: "Places"
    )

    static var openAppWhenRun = true

    @Parameter(
        title: "Place",
        description: "The POPOS place to open in the app."
    )
    var place: POPOSEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Open \(\.$place) in SF POPOS")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & OpensIntent {
        // Prefer the in-process deep-link path (same as widgets / Watch handoff),
        // then also hand the system URL to open/foreground the app if needed.
        WidgetURLHandler.shared.handleURL(place.deepLink)
        return .result(
            opensIntent: OpenURLIntent(place.deepLink),
            dialog: IntentDialog(stringLiteral: "Opening \(place.name) in SF POPOS.")
        )
    }
}
