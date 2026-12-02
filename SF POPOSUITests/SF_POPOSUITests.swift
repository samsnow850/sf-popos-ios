//
//  SF_POPOSUITests.swift
//  SF POPOSUITests
//
//  Created by Samuel Snow on 11/15/25.
//

import XCTest

final class SF_POPOSUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testExample() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launch()

        // Use XCTAssert and related functions to verify your tests produce the correct results.
    }

    @MainActor
    func testHomeDiscoveryOpensPlaceDetails() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-lastWhatsNewVersionShown", "3.7"]
        app.launch()
        let suggestion = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "home-featured-")).firstMatch
        XCTAssertTrue(suggestion.waitForExistence(timeout: 12))
        suggestion.tap()
        let directions = app.buttons["Directions"]
        XCTAssertTrue(directions.waitForExistence(timeout: 5))
        XCTAssertTrue(directions.isHittable)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(suggestion.waitForExistence(timeout: 5))
    }

    @MainActor
    func testPlaceDetailOpensHoursAndReviewsSheets() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-lastWhatsNewVersionShown", "3.7", "-AppleLanguages", "(en)"]
        app.launch()

        let suggestion = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "home-featured-")).firstMatch
        XCTAssertTrue(suggestion.waitForExistence(timeout: 12))
        suggestion.tap()

        let hours = app.buttons["place-hours-summary"]
        XCTAssertTrue(hours.waitForExistence(timeout: 5))
        hours.tap()
        let closeHours = app.buttons["place-hours-close"]
        XCTAssertTrue(closeHours.waitForExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars["Hours"].exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Monday")).firstMatch.exists)
        closeHours.tap()

        let reviews = app.buttons["place-reviews-summary"]
        XCTAssertTrue(reviews.waitForExistence(timeout: 5))
        reviews.tap()
        XCTAssertTrue(app.buttons["place-reviews-close"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars["Rating & Reviews"].exists)
    }

    @MainActor
    func testPlaceDetailShowsMapLibreZoomControls() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-lastWhatsNewVersionShown", "3.7", "-AppleLanguages", "(en)"]
        app.launch()

        let suggestion = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "home-featured-")).firstMatch
        XCTAssertTrue(suggestion.waitForExistence(timeout: 12))
        suggestion.tap()

        let zoomIn = app.buttons["Zoom In"]
        for _ in 0..<8 where !zoomIn.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(zoomIn.isHittable)
        zoomIn.tap()
        XCTAssertTrue(app.buttons["Zoom Out"].isHittable)
    }

    @MainActor
    func testReturningFromDetailsKeepsBrowsePosition() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing", "-lastWhatsNewVersionShown", "3.7"]
        app.launch()
        let cards = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "location-card-"))
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 12))
        app.swipeUp()
        app.swipeUp()
        let card = try XCTUnwrap(cards.allElementsBoundByIndex.first { $0.isHittable && $0.frame.midY > 150 && $0.frame.midY < app.frame.maxY - 100 })
        let identifier = card.identifier
        let originalY = card.frame.minY
        card.tap()
        let back = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        let restored = app.buttons[identifier]
        XCTAssertTrue(restored.waitForExistence(timeout: 5))
        XCTAssertTrue(restored.isHittable)
        XCTAssertEqual(restored.frame.minY, originalY, accuracy: 8)
    }

    @MainActor
    func testSearchEmptyResultsCanBeReset() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing", "-lastWhatsNewVersionShown", "3.7"]
        app.launch()
        // Search lives at the top of Home: pull down to reveal the search bar.
        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 12))
        app.swipeDown()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("no-such-popos-xyz")
        let reset = app.buttons["search-reset-results"]
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        reset.tap()
        XCTAssertFalse(reset.exists)
        XCTAssertEqual(search.value as? String, search.placeholderValue)
    }

    @MainActor
    private func launchLocationOnboarding(_ app: XCUIApplication) {
        app.launchArguments = ["-hasCompletedOnboarding", "NO", "-AppleLanguages", "(en)"]
        app.launch()
        let next = app.buttons["onboardingContinue"]
        XCTAssertTrue(next.waitForExistence(timeout: 15))
        next.tap()
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.tap()
        XCTAssertTrue(app.buttons["onboardingAllowLocation"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testLocationPermissionDenialAndReturningOnboarding() throws {
        let app = XCUIApplication()
        app.resetAuthorizationStatus(for: .location)
        launchLocationOnboarding(app)
        let allow = app.buttons["onboardingAllowLocation"]
        XCTAssertEqual(allow.label, "Enable Location")
        allow.tap()
        let deny = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Don’t Allow"]
        XCTAssertTrue(deny.waitForExistence(timeout: 5))
        deny.tap()
        XCTAssertTrue(allow.waitForNonExistence(timeout: 5))
        app.terminate()

        launchLocationOnboarding(app)
        XCTAssertEqual(allow.label, "Open Settings")
        allow.tap()
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        XCTAssertTrue(settings.wait(for: .runningForeground, timeout: 5))
        app.activate()
        XCTAssertTrue(allow.waitForExistence(timeout: 5))
        XCTAssertEqual(allow.label, "Open Settings")
        // Returning from Settings must leave step 2 visible.
        XCTAssertTrue(app.buttons["onboardingNotNow"].exists)
        app.buttons["onboardingNotNow"].tap()
        XCTAssertTrue(allow.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testLocationPermissionGrantAndReturningOnboarding() throws {
        let app = XCUIApplication()
        app.resetAuthorizationStatus(for: .location)
        launchLocationOnboarding(app)
        let allow = app.buttons["onboardingAllowLocation"]
        allow.tap()
        let grant = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow While Using App"]
        XCTAssertTrue(grant.waitForExistence(timeout: 5))
        grant.tap()
        XCTAssertTrue(allow.waitForNonExistence(timeout: 5))
        app.terminate()

        launchLocationOnboarding(app)
        XCTAssertEqual(allow.label, "Continue")
        allow.tap()
        XCTAssertTrue(allow.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testWelcomeContinueStartsOnboarding() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedOnboarding", "NO", "-lastWhatsNewVersionShown", "3.7", "-AppleLanguages", "(en)"]
        app.launch()
        let next = app.buttons["onboardingContinue"]
        XCTAssertTrue(next.waitForExistence(timeout: 15))
        XCTAssertEqual(next.label, "Continue")
        XCTAssertFalse(app.buttons["onboardingExploreNow"].exists)
        XCTAssertFalse(app.buttons["Find my first spaces"].exists)
        next.tap()
        XCTAssertTrue(app.buttons["Views & rooftops"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["home-filter-button"].exists)
    }

    @MainActor
    func testFilterResetWithoutFooter() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-lastWhatsNewVersionShown", "3.7", "-AppleLanguages", "(en)"]
        app.launch()
        let filters = app.buttons["home-filter-button"]
        XCTAssertTrue(filters.waitForExistence(timeout: 12))
        filters.tap()
        let reset = app.buttons["filter-reset"]
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["filter-show-results"].exists)
        XCTAssertFalse(reset.isEnabled)
        let district = app.buttons["Financial District"]
        if !district.isHittable { app.swipeUp() }
        district.tap()
        XCTAssertTrue(reset.isEnabled)
        reset.tap()
        XCTAssertFalse(reset.isEnabled)
        app.buttons["filter-close"].tap()
        XCTAssertTrue(filters.waitForExistence(timeout: 5))
    }

    @MainActor
    func testReportRequiresIssueAndKeepsFullIssueLabel() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-lastWhatsNewVersionShown", "3.7", "-AppleLanguages", "(en)"]
        app.launch()
        let suggestion = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "home-featured-")).firstMatch
        XCTAssertTrue(suggestion.waitForExistence(timeout: 12))
        suggestion.tap()
        let report = app.buttons["Report an issue"]
        XCTAssertTrue(report.waitForExistence(timeout: 5))
        report.tap()
        let submit = app.buttons["report-submit"]
        XCTAssertTrue(submit.waitForExistence(timeout: 5))
        XCTAssertFalse(submit.isEnabled)
        XCTAssertTrue(app.staticTexts["Select at least one issue before sending your report."].exists)
        let issue = app.switches["Place was closed during my visit"].firstMatch
        XCTAssertTrue(issue.waitForExistence(timeout: 5))
        // Native Form rows expose both a labeled wrapper and the switch control.
        let nativeSwitch = issue.switches.firstMatch
        let control = nativeSwitch.exists ? nativeSwitch : issue
        control.tap()
        XCTAssertTrue(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: submit)], timeout: 3) == .completed)
        control.tap()
        XCTAssertTrue(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == false"), object: submit)], timeout: 3) == .completed)
    }

    @MainActor
    func testMapPinsHavePlaceNames() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-lastWhatsNewVersionShown", "3.7"]
        app.launch()
        let map = app.tabBars.buttons["Map"]
        XCTAssertTrue(map.waitForExistence(timeout: 12))
        map.tap()
        let pins = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "map-pin-"))
        XCTAssertTrue(pins.firstMatch.waitForExistence(timeout: 8))
        for pin in pins.allElementsBoundByIndex {
            XCTAssertFalse(pin.label.isEmpty)
            XCTAssertNotEqual(pin.label, "Map Pin")
        }
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
