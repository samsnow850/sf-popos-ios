//
//  POPOSAppIntentsTests.swift
//  SF POPOSTests
//
//  Catalog + entity coverage for Siri / App Intents place tools.
//

import Testing
import Foundation
@testable import SF_POPOS

struct POPOSAppIntentsTests {

    @Test func visibleCatalogExcludesHiddenAndClosed() {
        let visible = POPOSCatalogAccess.visibleLocations()
        #expect(!visible.isEmpty)
        for location in visible {
            #expect(!LocationOverrides.isHidden(location))
            #expect(!LocationOverrides.isPermanentlyClosed(location))
        }
    }

    @Test func searchMatchesKnownPlaceNames() {
        let all = POPOSCatalogAccess.visibleLocations()
        guard let sample = all.first else {
            Issue.record("Expected bundled POPOS catalog")
            return
        }
        let matches = POPOSCatalogAccess.search(sample.name)
        #expect(matches.contains(where: { $0.id == sample.id }))
    }

    @Test func deepLinkUsesStableLocationID() {
        let all = POPOSCatalogAccess.visibleLocations()
        guard let sample = all.first else {
            Issue.record("Expected bundled POPOS catalog")
            return
        }
        let url = POPOSCatalogAccess.deepLink(for: sample.id)
        #expect(url.scheme == "sfpopos")
        #expect(url.host == "location")
        #expect(url.query?.contains(sample.id.uuidString) == true)
    }

    @Test @available(iOS 18.0, *)
    func entityMapsCorePlaceFields() {
        let all = POPOSCatalogAccess.visibleLocations()
        guard let sample = all.first else {
            Issue.record("Expected bundled POPOS catalog")
            return
        }
        let entity = POPOSEntity(location: sample)
        #expect(entity.id == sample.id)
        #expect(!entity.name.isEmpty)
        #expect(!entity.address.isEmpty)
        #expect(!entity.openStatus.isEmpty)
        #expect(entity.deepLink == POPOSCatalogAccess.deepLink(for: sample.id))
    }

    @Test @available(iOS 18.0, *)
    func entityQueryResolvesIdentifiers() async throws {
        let all = POPOSCatalogAccess.visibleLocations()
        guard let sample = all.first else {
            Issue.record("Expected bundled POPOS catalog")
            return
        }
        let query = POPOSEntityQuery()
        let entities = try await query.entities(for: [sample.id])
        #expect(entities.count == 1)
        #expect(entities.first?.id == sample.id)
    }

    /// Phrases to exercise manually on an Apple Intelligence device (dev / internal TestFlight).
    @Test func siriManualTestPhrasesAreDocumented() {
        let phrases = POPOSSiriManualTestPlan.phrases
        #expect(phrases.count >= 8)
        #expect(phrases.contains(where: { $0.localizedCaseInsensitiveContains("open") }))
        #expect(phrases.contains(where: { $0.localizedCaseInsensitiveContains("favorite") }))
    }
}

enum POPOSSiriManualTestPlan {
    static let phrases: [String] = [
        "Hey Siri, find open POPOS near me in SF POPOS",
        "Hey Siri, show my favorite POPOS in SF POPOS",
        "Hey Siri, is 100 First open in SF POPOS",
        "Hey Siri, get info about Empire Park in SF POPOS",
        "Hey Siri, find a rooftop POPOS that’s open in SF POPOS",
        "Hey Siri, find an indoor POPOS near me in SF POPOS",
        "Hey Siri, open 343 Sansome in SF POPOS",
        // Foreground-only (app open / Live Activity / continued Siri chat):
        "Are any POPOS open near me?",
        "Add Empire Park to my favorites"
    ]
}
