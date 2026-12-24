//
//  StrengthProgressUITests.swift
//  TrainUITests
//
//  Functional UI tests for Strength → Progress (#16): the lift list shows
//  every lift with history, a lift's detail shows its latest and best, a
//  session can be edited from there, and a board card's History item and
//  the record sheet both reach the same detail.
//
//  The `-uiTestSeed` fixtures give Test Lift 1 one 135 lb session.
//

import XCTest

final class StrengthProgressUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launchOnStrength() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-uiTestSeed")
        app.launch()
        app.tabBars.buttons["Strength"].tap()
        return app
    }

    @MainActor
    private func openProgress(_ app: XCUIApplication) {
        let progress = app.segmentedControls["strength.segment"].buttons["Progress"]
        XCTAssertTrue(progress.waitForExistence(timeout: UITimeout.standard))
        progress.tap()
    }

    /// A session recorded as light is tagged in the Progress list (as the
    /// latest value) and on Lift detail's session row.
    @MainActor
    func testLightSessionShowsInProgress() {
        let app = launchOnStrength()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Test Lift 1'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard))
        card.tap()

        let toggle = app.switches["recordStrength.lightSession"]
        XCTAssertTrue(toggle.waitForExistence(timeout: UITimeout.standard), "Record Lift offers a light session")
        if !toggle.isHittable { app.swipeUp() }
        XCTAssertEqual(toggle.value as? String, "0", "off outside a plan light week")
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "1")
        app.buttons["recordStrength.save"].tap()

        openProgress(app)
        let latestLight = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'progress.latestLight.'")).firstMatch
        XCTAssertTrue(latestLight.waitForExistence(timeout: UITimeout.standard), "the latest value says it was light")
        app.buttons["strengthProgress.lift.Test Lift 1"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["liftDetail.light"].firstMatch.waitForExistence(timeout: UITimeout.standard),
                      "the session row carries the Light tag")
    }

    /// The list shows the recorded lift; its detail shows the numbers, and
    /// editing a session updates them.
    @MainActor
    func testLiftListDetailAndEdit() {
        let app = launchOnStrength()
        openProgress(app)

        let row = app.buttons["strengthProgress.lift.Test Lift 1"]
        XCTAssertTrue(row.waitForExistence(timeout: UITimeout.standard), "a lift with history is listed")
        XCTAssertFalse(app.buttons["strengthProgress.lift.Test Lift 2"].exists, "a lift without records is not")
        row.tap()

        let latest = app.staticTexts["liftDetail.latest"]
        XCTAssertTrue(latest.waitForExistence(timeout: UITimeout.standard))
        XCTAssertEqual(latest.label, "135 lb")
        XCTAssertEqual(app.staticTexts["liftDetail.sessions"].label, "1")
        // One session still draws a chart, with gentle copy instead of a blank plot.
        XCTAssertTrue(app.otherElements["liftDetail.chart"].exists || app.images["liftDetail.chart"].exists
                      || app.descendants(matching: .any)["liftDetail.chart"].exists)
        XCTAssertTrue(app.staticTexts["liftDetail.chartCaption"].label.hasPrefix("First session logged"))

        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'liftDetail.record.'")).firstMatch.tap()
        let field = app.textFields["editRecord.valueField"]
        XCTAssertTrue(field.waitForExistence(timeout: UITimeout.standard), "tapping a session edits it")
        XCTAssertEqual(field.value as? String, "135")
        app.buttons["editRecord.increment"].tap()
        app.buttons["editRecord.save"].tap()

        let updated = NSPredicate(format: "label == '140 lb'")
        expectation(for: updated, evaluatedWith: app.staticTexts["liftDetail.latest"])
        waitForExpectations(timeout: 5)
    }

    /// A board card's History item opens its lift's detail.
    @MainActor
    func testCardHistoryOpensTheLiftDetail() {
        let app = launchOnStrength()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Test Lift 1'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard))
        card.press(forDuration: 1.2)
        let history = app.buttons["History"]
        XCTAssertTrue(history.waitForExistence(timeout: UITimeout.standard), "the card menu offers History")
        history.tap()
        XCTAssertTrue(app.staticTexts["liftDetail.latest"].waitForExistence(timeout: UITimeout.standard))
    }

    /// The record sheet links to the lift's history.
    @MainActor
    func testRecordSheetLinksToHistory() {
        let app = launchOnStrength()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Test Lift 1'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard))
        card.tap()
        let history = app.buttons["recordStrength.history"]
        XCTAssertTrue(history.waitForExistence(timeout: UITimeout.standard))
        history.tap()
        XCTAssertTrue(app.staticTexts["liftDetail.best"].waitForExistence(timeout: UITimeout.standard))
    }

    /// "Track by" switches a weight lift to reps: the record is reps, and
    /// the lift's detail reads in reps from then on.
    @MainActor
    func testTrackByRecordsAWeightLiftAsSetsAndReps() {
        let app = launchOnStrength()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Test Lift 1'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard))
        card.tap()
        let trackBy = app.buttons["recordStrength.trackBy"]
        XCTAssertTrue(trackBy.waitForExistence(timeout: UITimeout.standard))
        trackBy.tap()
        app.buttons["Reps"].tap()
        // The card plans 3 × 8: reps and sets start on the plan, never on 135 lb.
        let field = app.textFields["recordStrength.valueField"]
        XCTAssertTrue(field.waitForExistence(timeout: UITimeout.standard))
        XCTAssertEqual(field.value as? String, "8")
        XCTAssertEqual(app.textFields["recordStrength.setsField"].value as? String, "3")
        app.buttons["recordStrength.setsIncrement"].tap()
        app.buttons["recordStrength.increment"].tap()
        app.buttons["recordStrength.save"].tap()

        openProgress(app)
        app.buttons["strengthProgress.lift.Test Lift 1"].tap()
        let latest = app.staticTexts["liftDetail.latest"]
        XCTAssertTrue(latest.waitForExistence(timeout: UITimeout.standard))
        XCTAssertEqual(latest.label, "9 reps")
        XCTAssertTrue(app.staticTexts["liftDetail.chartCaption"].label.contains("tracked another way"),
                      "the earlier weight session is noted, not plotted on a reps axis")
        app.swipeUp()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '4 × 9 reps'")).firstMatch.waitForExistence(timeout: UITimeout.standard),
                      "the session row shows sets × reps")
    }
}
