//
//  AppStructureUITests.swift
//  TrainUITests
//
//  The two-flow app structure (#12): Home · Cardio · Strength, each
//  discipline split into Plan | Progress, and Settings — with import and
//  export under Data — reachable from a gear on every tab.
//

import XCTest

final class AppStructureUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Launches with the deterministic UI test seed.
    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-uiTestSeed")
        app.launch()
        return app
    }

    /// Cardio opens on Plan (the weekly calendar) and switches to Progress
    /// (the former History tab's workout log).
    @MainActor
    func testCardioSwitchesBetweenPlanAndProgress() {
        let app = launch()
        app.tabBars.buttons["Cardio"].tap()

        let segment = app.segmentedControls["cardio.segment"]
        XCTAssertTrue(segment.waitForExistence(timeout: UITimeout.standard), "Cardio should show Plan | Progress")
        XCTAssertTrue(segment.buttons["Plan"].isSelected, "Cardio opens on Plan")

        segment.buttons["Progress"].tap()
        XCTAssertTrue(
            app.staticTexts["Recent Workouts"].waitForExistence(timeout: UITimeout.standard),
            "Progress shows the workout log"
        )

        segment.buttons["Plan"].tap()
        XCTAssertFalse(app.staticTexts["Recent Workouts"].waitForExistence(timeout: 2))
    }

    /// Strength opens on the board; its Progress segment is the lift list
    /// (#16).
    @MainActor
    func testStrengthProgressShowsTheLiftList() {
        let app = launch()
        app.tabBars.buttons["Strength"].tap()

        let segment = app.segmentedControls["strength.segment"]
        XCTAssertTrue(segment.waitForExistence(timeout: UITimeout.standard), "Strength should show Plan | Progress")
        XCTAssertTrue(app.buttons["strength.moreMenu"].exists, "Plan shows the board")

        segment.buttons["Progress"].tap()
        XCTAssertTrue(
            app.staticTexts["strengthProgress.weekLifts"].waitForExistence(timeout: UITimeout.standard),
            "Strength → Progress shows the week's headline"
        )
        XCTAssertTrue(app.buttons["strengthProgress.lift.Test Lift 1"].exists, "and the lift list")
    }

    /// Every tab has the Settings gear, and Settings holds the data actions
    /// that used to sit in History's toolbar menu.
    @MainActor
    func testSettingsGearOnEveryTabLinksToConnections() {
        let app = launch()
        for tab in ["Home", "Cardio", "Strength"] {
            app.tabBars.buttons[tab].tap()
            let gear = app.buttons["settingsButton"]
            XCTAssertTrue(gear.waitForExistence(timeout: UITimeout.standard), "\(tab) should have the Settings gear")
            gear.tap()

            XCTAssertTrue(
                app.navigationBars["Settings"].waitForExistence(timeout: UITimeout.standard),
                "Gear on \(tab) should open Settings"
            )
            app.swipeUp()
            XCTAssertTrue(
                app.buttons["settings.connections"].waitForExistence(timeout: UITimeout.standard),
                "Settings → Data should link to Connections"
            )
            app.buttons["settings.doneButton"].tap()
        }
    }
}
