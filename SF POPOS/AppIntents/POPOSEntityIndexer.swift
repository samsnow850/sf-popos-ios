//
//  POPOSEntityIndexer.swift
//  SF POPOS
//
//  Keeps POPOS entities in the Spotlight index for Siri name resolution.
//

import AppIntents
import CoreSpotlight
import Foundation

enum POPOSEntityIndexer {
    @MainActor
    static func reindexIfNeeded() {
        guard #available(iOS 18.0, *) else { return }
        Task {
            let entities = POPOSCatalogAccess.visibleLocations().map(POPOSEntity.init(location:))
            do {
                try await CSSearchableIndex.default().indexAppEntities(entities)
            } catch {
                #if DEBUG
                print("POPOS entity indexing failed: \(error.localizedDescription)")
                #endif
            }
        }
    }
}
