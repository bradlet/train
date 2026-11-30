//
//  TrainingPlansUITests.swift
//  TrainUITests
//
//  Functional UI tests for training plans (#33, #38): browse the library
//  from Cardio → Plan, read a plan's page, preview it over the calendar,
//  apply it, then nudge the whole plan a week later from its header.
//

import XCTest

final class TrainingPlansUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-uiTestSeed")
        app.launch()
        return app
    }

    /// Opens a plan's page from Cardio → Plan.
    @MainActor
    private func openPlan(_ id: String, in app: XCUIApplication) {
        app.tabBars.buttons["Cardio"].tap()
        let plans = app.buttons["cardio.plans"]
        XCTAssertTrue(plans.waitForExistence(timeout: 5), "Cardio → Plan offers Training Plans")
        plans.tap()
        XCTAssertTrue(app.navigationBars["Training Plans"].waitForExistence(timeout: 5))
        // The list is lazy: scroll until the row is built.
        let card = app.buttons["plans.card.\(id)"]
        for _ in 0..<8 where !card.waitForExistence(timeout: 1) { app.swipeUp() }
        XCTAssertTrue(card.exists, "the library lists \(id)")
        card.tap()
    }

    /// A plan's page shows its promo and the plan's sessions as ghosts over the calendar.
    @MainActor
    func testPlanPageShowsPromoAndPreview() {
        let app = launch()
        openPlan("first-5k", in: app)
        XCTAssertTrue(app.staticTexts["Before you start"].waitForExistence(timeout: 5), "prerequisites are on the page")
        let ghost = app.descendants(matching: .any)["plans.preview.ghost"].firstMatch
        for _ in 0..<8 where !ghost.exists { app.swipeUp() }
        XCTAssertTrue(ghost.exists, "the preview shows the plan's sessions")
    }

    /// Apply, see the plan's header on Cardio → Plan, nudge it a week later, and undo.
    @MainActor
    func testApplyThenNudgeThePlan() {
        let app = launch()
        openPlan("aerobic-base", in: app)
        let apply = app.buttons["plans.apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        apply.tap()
        XCTAssertTrue(app.staticTexts["plans.applied"].waitForExistence(timeout: 5), "apply confirms what it added")
        app.buttons["plans.done"].tap()

        let header = app.descendants(matching: .any)["plan.header"].firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 5), "the running plan's header shows on Cardio → Plan")
        let detail = app.staticTexts["plan.header.detail"].firstMatch
        XCTAssertTrue(detail.waitForExistence(timeout: 5))
        let before = detail.label
        XCTAssertTrue(before.hasPrefix("Starts "), "a plan applied for next week says when it starts: \(before)")
        app.buttons["plan.menu"].firstMatch.tap()
        let nudge = app.buttons["plan.nudgeLater"]
        XCTAssertTrue(nudge.waitForExistence(timeout: 5))
        nudge.tap()
        let moved = NSPredicate(format: "label != %@", before)
        expectation(for: moved, evaluatedWith: detail)
        waitForExpectations(timeout: 5)
        XCTAssertNotEqual(detail.label, before, "the whole plan moved a week later")

        app.buttons["plan.menu"].firstMatch.tap()
        let undo = app.buttons["plan.undoNudge"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "a nudge can be undone")
        undo.tap()
    }

    /// Replace a plan card's lift: the card keeps its plan slot (sets × reps) under the new name.
    @MainActor
    func testReplaceAPlanCardsLift() {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTestSeed", "-uiTestStrengthPlan"]
        app.launch()
        app.tabBars.buttons["Strength"].tap()

        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Trap Bar Deadlift'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "the plan card is on today's lane")
        XCTAssertTrue(card.label.contains("2×5"), "the plan prescribes 2×5: \(card.label)")
        card.press(forDuration: 1.2)
        let replace = app.buttons["strengthCard.replace"]
        XCTAssertTrue(replace.waitForExistence(timeout: 5), "plan cards offer Replace Lift…")
        replace.tap()

        XCTAssertTrue(app.navigationBars["Replace Trap Bar Deadlift"].waitForExistence(timeout: 5))
        let search = app.searchFields.firstMatch
        if !search.waitForExistence(timeout: 2) { app.swipeDown() }
        search.tap()
        search.typeText("Romanian")
        let row = app.staticTexts["Romanian Deadlift"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertFalse(app.steppers["planFields.setsStepper"].exists, "the plan sets sets × reps, so the fields hide")
        app.buttons["exerciseLibrary.replace"].tap()

        let replaced = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Romanian Deadlift'")).firstMatch
        XCTAssertTrue(replaced.waitForExistence(timeout: 5), "the card now plans the new lift")
        XCTAssertTrue(replaced.label.contains("2×5"), "and keeps the plan's sets × reps: \(replaced.label)")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Trap Bar Deadlift'")).firstMatch.exists)
    }
}
