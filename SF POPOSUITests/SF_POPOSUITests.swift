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
    func testSmartSurpriseIsReachable() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()
        let surprise = app.buttons["home-surprise-button"]
        XCTAssertTrue(surprise.waitForExistence(timeout: 8))
        surprise.tap()
        XCTAssertTrue(app.otherElements["smart-surprise-sheet"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Open now"].exists)
    }

    @MainActor
    func testTripPlannerIsReachable() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()
        let planner = app.buttons["home-trip-planner-button"]
        XCTAssertTrue(planner.waitForExistence(timeout: 8))
        planner.tap()
        XCTAssertTrue(app.otherElements["trip-planner-sheet"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.navigationBars["Plan a walk"].exists)
        XCTAssertTrue(app.buttons["30 minutes"].exists)
        app.buttons["Create my walk"].tap()
        XCTAssertTrue(app.staticTexts["Approximate route"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
