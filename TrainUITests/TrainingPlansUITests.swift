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
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-uiTestSeed")
        app.launchArguments += extra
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

    /// "Race prep" narrows the library to badged race plans; a marathon
    /// whose race is only six weeks away joins mid-plan, says so, and
    /// applies from the join week.
    @MainActor
    func testATooSoonMarathonJoinsMidPlan() {
        let app = launch(["-uiTestRaceSoon"])
        app.tabBars.buttons["Cardio"].tap()
        let plans = app.buttons["cardio.plans"]
        XCTAssertTrue(plans.waitForExistence(timeout: 5))
        plans.tap()
        let racePrep = app.buttons["plans.filter.race"]
        XCTAssertTrue(racePrep.waitForExistence(timeout: 5), "the library offers a Race prep filter")
        racePrep.tap()
        XCTAssertFalse(app.buttons["plans.card.aerobic-base"].waitForExistence(timeout: 1), "ongoing plans are filtered out")
        XCTAssertTrue(app.descendants(matching: .any)["plans.eventBadge"].firstMatch.waitForExistence(timeout: 5), "race plans carry an event badge")

        let card = app.buttons["plans.card.marathon-builder"]
        for _ in 0..<8 where !card.waitForExistence(timeout: 1) { app.swipeUp() }
        card.tap()
        let note = app.descendants(matching: .any)["plans.joinNote"].firstMatch
        for _ in 0..<8 where !note.exists { app.swipeUp() }
        XCTAssertTrue(note.exists, "a too-soon race explains where the plan joins")
        XCTAssertTrue(note.label.contains("you'll join at week"), note.label)

        app.buttons["plans.apply"].tap()
        let confirm = app.buttons["plans.confirmApply"].firstMatch
        if confirm.waitForExistence(timeout: 2) { confirm.tap() }
        let applied = app.staticTexts["plans.applied"]
        XCTAssertTrue(applied.waitForExistence(timeout: 5))
        XCTAssertTrue(applied.label.contains("You join at week"), applied.label)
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
        // Depending on the weekday, the seeded "tomorrow" session may sit in
        // the plan's first week and need the replace-and-back-up go-ahead.
        let confirm = app.buttons["plans.confirmApply"].firstMatch
        if confirm.waitForExistence(timeout: 2) { confirm.tap() }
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

    /// Applying a strength plan over the seeded board asks first, naming the
    /// backup; the backup lands in My Plans and restoring it puts the
    /// athlete's own cards back.
    @MainActor
    func testApplyBacksUpTheBoardAndTheBackupRestoresIt() {
        let app = launch()
        app.tabBars.buttons["Strength"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Test Lift 1'")).firstMatch.waitForExistence(timeout: 5))
        openStrengthPlans(app)
        let card = app.buttons["plans.card.strength-foundations"]
        for _ in 0..<8 where !card.waitForExistence(timeout: 1) { app.swipeUp() }
        card.tap()

        let apply = app.buttons["plans.apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        apply.tap()
        let confirm = app.buttons["plans.confirmApply"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "replacing the board asks first")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Schedule backup'")).firstMatch.exists,
                      "the confirmation names the backup")
        confirm.tap()
        let applied = app.staticTexts["plans.applied"]
        XCTAssertTrue(applied.waitForExistence(timeout: 5))
        XCTAssertTrue(applied.label.contains("Schedule backup"), applied.label)
        app.buttons["plans.done"].tap()
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Test Lift 1'")).firstMatch.waitForExistence(timeout: 2),
                       "the plan replaced the board")

        openStrengthPlans(app)
        let backupRow = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'plans.card.backup.'")).firstMatch
        XCTAssertTrue(backupRow.waitForExistence(timeout: 5), "the backup is in My Plans")
        backupRow.tap()
        let restore = app.buttons["plans.apply"]
        XCTAssertTrue(restore.waitForExistence(timeout: 5))
        XCTAssertEqual(restore.label, "Restore Schedule")
        restore.tap()
        if confirm.waitForExistence(timeout: 5) { confirm.tap() }
        XCTAssertTrue(app.staticTexts["plans.restored"].waitForExistence(timeout: 5))
        app.buttons["plans.done"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Test Lift 1'")).firstMatch.waitForExistence(timeout: 5),
                      "restoring puts the athlete's own cards back")
    }

    /// A built-in can't be edited, only duplicated; the copy opens in the editor.
    @MainActor
    func testDuplicateABuiltInIntoACustomPlan() {
        let app = launch()
        openPlan("first-5k", in: app)
        app.buttons["plans.menu"].tap()
        XCTAssertFalse(app.buttons["plans.edit"].exists, "built-ins are never edited in place")
        app.buttons["plans.duplicate"].tap()
        let name = app.textFields["planEditor.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "First 5K (copy)")
        app.buttons["planEditor.save"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let copy = app.buttons["plans.card.custom.First 5K (copy)"]
        for _ in 0..<3 where !copy.waitForExistence(timeout: 1) { app.swipeDown() }
        XCTAssertTrue(copy.exists, "the copy is listed in My Plans")
    }

    /// Opens Training Plans from Strength → Plan.
    @MainActor
    private func openStrengthPlans(_ app: XCUIApplication) {
        app.buttons["strength.moreMenu"].tap()
        let plans = app.buttons["strength.plans"]
        XCTAssertTrue(plans.waitForExistence(timeout: 5))
        plans.tap()
        XCTAssertTrue(app.navigationBars["Training Plans"].waitForExistence(timeout: 5))
    }
}
