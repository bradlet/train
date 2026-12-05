//
//  HealthImportUITests.swift
//  TrainUITests
//
//  A tapped new-workout notification (#37) opens the Apple Health import
//  sheet with the app's own import service, not the environment's default
//  stub. Regression: the sheet was presented outside the app root's
//  environment and listed the stub's made-up workouts.
//

import XCTest

final class HealthImportUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// The notification's sheet lists the injected service's workouts
    /// (`UITestFixtures.healthWorkouts`), with the notified one ticked.
    @MainActor
    func testNotificationOpensImportWithTheAppsHealthWorkouts() {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTestSeed", "-uiTestHealthNotification"]
        app.launch()

        XCTAssertTrue(app.navigationBars["Import from Apple Health"].waitForExistence(timeout: 10))

        // The injected fixtures: a 7.7 mi run and a 21.3 mi ride.
        XCTAssertTrue(app.staticTexts["7.7 mi"].waitForExistence(timeout: 5), "Lists the app's Health workouts")
        XCTAssertTrue(app.staticTexts["21.3 mi"].exists)

        // The default stub's 12.4 mi ride and 3.1 mi run must not appear.
        XCTAssertFalse(app.staticTexts["12.4 mi"].exists, "Fell back to the default stub service")
        XCTAssertFalse(app.staticTexts["3.1 mi"].exists, "Fell back to the default stub service")

        // The notified workout is ticked, so its ID matched the service's list.
        let importButton = app.navigationBars["Import from Apple Health"].buttons.matching(
            NSPredicate(format: "label CONTAINS %@", "Import 1")
        ).firstMatch
        XCTAssertTrue(importButton.exists, "The notified workout starts ticked")
    }
}
