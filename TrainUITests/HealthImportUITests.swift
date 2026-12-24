//
//  HealthImportUITests.swift
//  TrainUITests
//
//  A tapped new-workout notification (#37) opens the Apple Health import
//  sheet with the app's own import service, not the environment's default
//  stub. Regression: the sheet was presented outside the app root's
//  environment and listed the stub's made-up workouts.
//
//  Importing fills a planned run on the same day (#55), hides what was left
//  unticked after a review, and Show Hidden brings it back.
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

        XCTAssertTrue(app.navigationBars["Import from Apple Health"].waitForExistence(timeout: UITimeout.standard))

        // The injected fixtures: a 7.7 mi run and a 21.3 mi ride.
        XCTAssertTrue(app.staticTexts["7.7 mi"].waitForExistence(timeout: UITimeout.standard), "Lists the app's Health workouts")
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

    /// Opens Settings → Connections → Import from Apple Health from Home.
    @MainActor
    private func openHealthImport(_ app: XCUIApplication) {
        app.buttons["settingsButton"].firstMatch.tap()
        let link = app.buttons["settings.connections"]
        for _ in 0..<6 where !link.isHittable { app.swipeUp() }
        link.tap()
        XCTAssertTrue(app.navigationBars["Connections"].waitForExistence(timeout: UITimeout.standard))
        let importHealth = app.buttons["settings.importHealth"]
        for _ in 0..<4 where !importHealth.isHittable { app.swipeUp() }
        importHealth.tap()
        XCTAssertTrue(app.navigationBars["Import from Apple Health"].waitForExistence(timeout: UITimeout.standard))
    }

    /// The notified run fills the run planned that day (#55), the unticked
    /// ride is hidden after a review that says where to find it, and Show
    /// Hidden brings the ride back to import.
    @MainActor
    func testImportFillsThePlannedRunAndHidesTheRest() {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTestSeed", "-uiTestHealthNotification", "-uiTestHealthPlannedRun"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Import from Apple Health"].waitForExistence(timeout: UITimeout.standard))

        // The ticked run offers to fill the planned run.
        let fillMenu = app.buttons["healthImport.fillMenu"]
        XCTAssertTrue(fillMenu.waitForExistence(timeout: UITimeout.standard))
        XCTAssertTrue(fillMenu.label.contains("Fills planned Health Plan Run"), fillMenu.label)

        // Importing first reviews the fill and the hide.
        app.buttons["healthImport.confirm"].tap()
        XCTAssertTrue(app.navigationBars["Review"].waitForExistence(timeout: UITimeout.standard))
        XCTAssertTrue(app.staticTexts["Fill planned sessions"].exists || app.staticTexts["FILL PLANNED SESSIONS"].exists)
        let footer = app.staticTexts["healthImport.review.footer"]
        for _ in 0..<3 where !footer.exists { app.swipeUp() }
        XCTAssertTrue(footer.exists)
        XCTAssertTrue(footer.label.contains("Show Hidden"), footer.label)
        let confirm = app.buttons["healthImport.review.confirm"]
        XCTAssertEqual(confirm.label, "Import 1 & Hide 1")
        confirm.tap()
        XCTAssertTrue(app.navigationBars["Import from Apple Health"].waitForNonExistence(timeout: UITimeout.standard))

        // The import history says it filled a planned session.
        openHealthImport(app)
        XCTAssertTrue(app.staticTexts["7.7 mi"].waitForExistence(timeout: UITimeout.standard), "The imported run is listed as imported")
        XCTAssertFalse(app.staticTexts["21.3 mi"].exists, "The ride is hidden")

        // Show Hidden lists the ride again, and it can be imported.
        let showHidden = app.switches["healthImport.showHidden"]
        XCTAssertTrue(showHidden.waitForExistence(timeout: UITimeout.standard))
        // Tap the switch itself; tapping the row's centre can land on its label.
        let knob = showHidden.switches.firstMatch
        if knob.exists { knob.tap() } else { showHidden.tap() }
        XCTAssertTrue(app.staticTexts["21.3 mi"].waitForExistence(timeout: UITimeout.standard))
        XCTAssertTrue(app.descendants(matching: .any)["healthImport.hiddenLabel"].exists)
        app.staticTexts["21.3 mi"].tap()
        let importOne = app.buttons["healthImport.confirm"]
        XCTAssertTrue(importOne.label.contains("Import 1"), importOne.label)
        importOne.tap()
        XCTAssertTrue(app.navigationBars["Import from Apple Health"].waitForNonExistence(timeout: UITimeout.standard), "A plain import needs no review")

        let history = app.staticTexts["1 cardio (1 planned) from Apple Health"]
        for _ in 0..<6 where !history.exists { app.swipeUp() }
        XCTAssertTrue(history.exists, "The first import filled the planned run")
    }
}
