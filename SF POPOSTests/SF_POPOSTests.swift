//
//  SF_POPOSTests.swift
//  SF POPOSTests
//
//  Created by Samuel Snow on 11/15/25.
//

import Testing
import Foundation
@testable import SF_POPOS

struct SF_POPOSTests {

    @Test func defaultProfileLoadsValidData() throws {
        let profile = DeveloperProfile.default
        #expect(profile.name == "Sam")
        #expect(!profile.bio.isEmpty)
        #expect(profile.badges.count >= 3)
        #expect(profile.apps.map(\.slug) == ["shelf-track"])
        #expect(profile.socialLinks.count >= 5)
        #expect(profile.contactEmail == "support@snowstudios.app")
        #expect(profile.websiteURL?.absoluteString == "https://snowstudios.app/")
    }

    @Test func selfExclusionFiltersOutHostApp() throws {
        let profile = DeveloperProfile.default
        let hostID = DeveloperAppConfiguration.currentAppCatalogID
        let hostSlug = DeveloperAppConfiguration.currentAppSlug

        #expect(hostID == "sf_popos")
        #expect(hostSlug == "sf-popos")

        let filtered = profile.apps.filter { $0.id != hostID && $0.slug != hostSlug }
        #expect(!filtered.contains(where: { $0.id == "sf_popos" }))
        #expect(filtered.count == profile.apps.count)
    }

    @Test func appStoreOverlayEligibility() throws {
        // iOS app with numeric ID: eligible for iOS SKOverlay
        let popos = DeveloperAppInfo(
            id: "sf_popos",
            name: "SF POPOS",
            description: "Test",
            appStoreID: "6749281919",
            platforms: ["iOS", "Android"]
        )
        #expect(popos.supportsIOS)
        #expect(popos.hasValidNumericStoreID)

        // macOS-only app: NEVER eligible for iOS SKOverlay
        let pocketpane = DeveloperAppInfo(
            id: "pocketpane",
            name: "PocketPane",
            description: "Mac utility",
            appStoreID: "6806356936",
            webURL: URL(string: "https://snowstudios.app/apps/pocketpane"),
            platforms: ["macOS"]
        )
        #expect(!pocketpane.supportsIOS)
        #expect(pocketpane.supportsMacOS)
        // Guard check used in handleAppAction
        let pocketpaneEligibleForIOSOverlay = pocketpane.supportsIOS && pocketpane.hasValidNumericStoreID
        #expect(!pocketpaneEligibleForIOSOverlay)

        // Chrome extension: no iOS overlay
        let inspotab = DeveloperAppInfo(
            id: "inspotab",
            name: "InspoTab",
            description: "Extension",
            appStoreID: nil,
            webURL: URL(string: "https://snowstudios.app/apps/inspotab"),
            platforms: ["Chrome"]
        )
        #expect(!inspotab.supportsIOS)
        #expect(!inspotab.hasValidNumericStoreID)

        // App without any valid links
        let noLinksApp = DeveloperAppInfo(
            id: "nolinks",
            name: "No Links",
            description: "No links test",
            appStoreID: nil,
            appStoreURL: nil,
            playStoreURL: nil,
            webURL: nil,
            platforms: []
        )
        #expect(!noLinksApp.hasAnyValidLink)
    }

    @Test func displayOrderPreservedAndInvisibleExcluded() throws {
        let app1 = DeveloperAppInfo(id: "app1", name: "One", description: "", visible: true, displayOrder: 10)
        let app2 = DeveloperAppInfo(id: "app2", name: "Two", description: "", visible: true, displayOrder: 5)
        let app3 = DeveloperAppInfo(id: "app3", name: "Three", description: "", visible: false, displayOrder: 1)

        let all = [app1, app2, app3]
        let visibleSorted = all.filter { $0.visible }.sorted { $0.displayOrder < $1.displayOrder }

        #expect(visibleSorted.count == 2)
        #expect(visibleSorted.first?.id == "app2")
        #expect(visibleSorted.last?.id == "app1")
    }
}
