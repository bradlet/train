//
//  ConnectionsUITests.swift
//  TrainUITests
//
//  Settings → Connections (#23): every connection has its card, the manual
//  CSV and Health actions are there, and each Progress segment offers its
//  own CSV export.
//

import XCTest

final class ConnectionsUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Launches with the deterministic fixture seed.
    @MainActor
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-uiTestSeed")
        app.launchArguments += extra
        app.launch()
        return app
    }

    /// Opens Settings → Connections from Home.
    @MainActor
    private func openConnections(_ app: XCUIApplication) {
        app.buttons["settingsButton"].firstMatch.tap()
        let link = app.buttons["settings.connections"]
        for _ in 0..<6 where !link.isHittable { app.swipeUp() }
        link.tap()
        XCTAssertTrue(app.navigationBars["Connections"].waitForExistence(timeout: UITimeout.standard))
    }

    @MainActor
    func testDashboardListsEveryConnectionAndItsActions() {
        let app = launch()
        openConnections(app)

        for id in ["googleSheets", "csvFile", "appleHealth"] {
            XCTAssertTrue(app.descendants(matching: .any)["connections.\(id)"].waitForExistence(timeout: UITimeout.standard), "\(id) card")
        }
        for id in ["settings.enableSheetsSync", "settings.exportWorkouts", "settings.importWorkouts",
                   "connections.csvAutoExport.setUp", "settings.importHealth"] {
            let button = app.buttons[id]
            for _ in 0..<4 where !button.exists { app.swipeUp() }
            XCTAssertTrue(button.exists, "\(id) should be on the dashboard")
        }
        XCTAssertFalse(app.descendants(matching: .any)["connections.garmin"].exists, "Garmin has no card of its own")
    }

    /// Apple Health offers new-workout notifications, on by default, and
    /// tells Garmin users how their activities get there.
    @MainActor
    func testHealthNotifiesByDefaultAndCarriesTheGarminTip() {
        let app = launch()
        openConnections(app)
        let healthSwitch = app.switches["connections.health.notify"]
        for _ in 0..<4 where !healthSwitch.isHittable { app.swipeUp() }
        XCTAssertTrue(healthSwitch.exists)
        XCTAssertEqual(healthSwitch.value as? String, "1")
        let tip = app.descendants(matching: .any)["connections.health.garminTip"]
        for _ in 0..<4 where !tip.isHittable { app.swipeUp() }
        XCTAssertTrue(tip.exists, "Garmin tip under Apple Health")
        XCTAssertFalse(app.switches["connections.garmin.notify"].exists, "No separate Garmin switch")
    }

    @MainActor
    func testEachProgressSegmentExportsItsOwnCSV() {
        let app = launch()
        app.tabBars.buttons["Cardio"].tap()
        app.segmentedControls["cardio.segment"].buttons["Progress"].tap()
        XCTAssertTrue(app.buttons["progress.exportCSV"].waitForExistence(timeout: UITimeout.standard), "Cardio → Progress export")

        app.tabBars.buttons["Strength"].tap()
        app.segmentedControls.firstMatch.buttons["Progress"].tap()
        XCTAssertTrue(app.buttons["progress.exportCSV"].waitForExistence(timeout: UITimeout.standard), "Strength → Progress export")
    }
}
