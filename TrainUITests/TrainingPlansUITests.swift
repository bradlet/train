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

    /// Opens a plan's page from Cardio → Plan. A race plan is reached
    /// through its distance chip (`distance`, e.g. "5k"): browsing every
    /// goal collapses race prep into those chips.
    @MainActor
    private func openPlan(_ id: String, distance: String? = nil, in app: XCUIApplication) {
        app.tabBars.buttons["Cardio"].tap()
        let plans = app.buttons["cardio.plans"]
        XCTAssertTrue(plans.waitForExistence(timeout: UITimeout.standard), "Cardio → Plan offers Training Plans")
        plans.tap()
        XCTAssertTrue(app.navigationBars["Training Plans"].waitForExistence(timeout: UITimeout.standard))
        if let distance { tapRaceChip(distance, in: app) }
        // The list is lazy: scroll until the row is built.
        let card = app.buttons["plans.card.\(id)"]
        for _ in 0..<8 where !card.waitForExistence(timeout: 1) { app.swipeUp() }
        XCTAssertTrue(card.exists, "the library lists \(id)")
        card.tap()
    }

    /// Scrolls to a race-distance chip on the library's landing and taps it.
    @MainActor
    private func tapRaceChip(_ distance: String, in app: XCUIApplication) {
        let chip = app.buttons["plans.race.\(distance)"]
        for _ in 0..<8 where !chip.waitForExistence(timeout: 1) { app.swipeUp() }
        XCTAssertTrue(chip.exists, "race prep offers a \(distance) chip")
        chip.tap()
    }

    /// Browsing every goal leaves race plans out; a distance chip narrows
    /// the library to badged race plans; a marathon
    /// whose race is only six weeks away joins mid-plan, says so, and
    /// applies from the join week.
    @MainActor
    func testATooSoonMarathonJoinsMidPlan() {
        let app = launch(["-uiTestRaceSoon"])
        app.tabBars.buttons["Cardio"].tap()
        let plans = app.buttons["cardio.plans"]
        XCTAssertTrue(plans.waitForExistence(timeout: UITimeout.standard))
        plans.tap()
        XCTAssertTrue(app.buttons["plans.goal.race"].waitForExistence(timeout: UITimeout.standard), "the goal picker offers Race")
        XCTAssertFalse(app.buttons["plans.card.marathon-builder"].exists, "race plans don't fill the landing")
        tapRaceChip("marathon", in: app)
        XCTAssertFalse(app.buttons["plans.card.aerobic-base"].waitForExistence(timeout: 1), "ongoing plans are filtered out")
        XCTAssertTrue(app.descendants(matching: .any)["plans.eventBadge"].firstMatch.waitForExistence(timeout: UITimeout.standard), "race plans carry an event badge")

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
        XCTAssertTrue(applied.waitForExistence(timeout: UITimeout.standard))
        XCTAssertTrue(applied.label.contains("You join at week"), applied.label)
    }

    /// A start-anchored plan can start at a chosen week (#40): the page
    /// lists each week with its load, says where you start, and the plan
    /// applies from that week.
    @MainActor
    func testAStartPlanStartsAtAChosenWeek() {
        let app = launch()
        openPlan("weekday-hybrid-base-performance-long-run", in: app)
        let picker = app.buttons["plans.startWeek"].firstMatch
        for _ in 0..<8 where !picker.exists { app.swipeUp() }
        XCTAssertTrue(picker.exists, "a fixed start plan offers a start week")
        XCTAssertTrue(picker.label.contains("Week 1"), picker.label)
        picker.tap()
        let week3 = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Week 3 ·")).firstMatch
        XCTAssertTrue(week3.waitForExistence(timeout: UITimeout.standard), "each week is listed with its load")
        week3.tap()

        let note = app.descendants(matching: .any)["plans.joinNote"].firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: UITimeout.standard), "the page says where you start")
        XCTAssertTrue(note.label.contains("You'll start at week 3"), note.label)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Week 3 of")).firstMatch.exists,
                      "the preview opens on the chosen week")

        app.buttons["plans.apply"].tap()
        let confirm = app.buttons["plans.confirmApply"].firstMatch
        if confirm.waitForExistence(timeout: 2) { confirm.tap() }
        let applied = app.staticTexts["plans.applied"]
        XCTAssertTrue(applied.waitForExistence(timeout: UITimeout.standard))
        XCTAssertTrue(applied.label.contains("You join at week 3"), applied.label)
    }

    /// A plan's page shows its promo and the plan's sessions as ghosts over the calendar.
    @MainActor
    func testPlanPageShowsPromoAndPreview() {
        let app = launch()
        openPlan("first-5k", distance: "5k", in: app)
        XCTAssertTrue(app.staticTexts["Before you start"].waitForExistence(timeout: UITimeout.standard), "prerequisites are on the page")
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
        XCTAssertTrue(apply.waitForExistence(timeout: UITimeout.standard))
        apply.tap()
        // Depending on the weekday, the seeded "tomorrow" session may sit in
        // the plan's first week and need the replace-and-back-up go-ahead.
        let confirm = app.buttons["plans.confirmApply"].firstMatch
        if confirm.waitForExistence(timeout: 2) { confirm.tap() }
        XCTAssertTrue(app.staticTexts["plans.applied"].waitForExistence(timeout: UITimeout.standard), "apply confirms what it added")
        app.buttons["plans.done"].tap()

        let header = app.descendants(matching: .any)["plan.header"].firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: UITimeout.standard), "the running plan's header shows on Cardio → Plan")
        let detail = app.staticTexts["plan.header.detail"].firstMatch
        XCTAssertTrue(detail.waitForExistence(timeout: UITimeout.standard))
        let before = detail.label
        XCTAssertTrue(before.hasPrefix("Starts "), "a plan applied for next week says when it starts: \(before)")
        app.buttons["plan.menu"].firstMatch.tap()
        let nudge = app.buttons["plan.nudgeLater"]
        XCTAssertTrue(nudge.waitForExistence(timeout: UITimeout.standard))
        nudge.tap()
        let moved = NSPredicate(format: "label != %@", before)
        expectation(for: moved, evaluatedWith: detail)
        waitForExpectations(timeout: 5)
        XCTAssertNotEqual(detail.label, before, "the whole plan moved a week later")

        app.buttons["plan.menu"].firstMatch.tap()
        let undo = app.buttons["plan.undoNudge"]
        XCTAssertTrue(undo.waitForExistence(timeout: UITimeout.standard), "a nudge can be undone")
        undo.tap()
    }

    /// A steady plan run at plan for three weeks offers more miles (#49):
    /// the sheet shows the diff, leaving a run out changes the total, and
    /// confirming quiets the offer.
    @MainActor
    func testASteadyPlanOffersMoreMiles() {
        let app = launch(["-uiTestSteadyPlanAtPlan"])
        app.tabBars.buttons["Cardio"].tap()
        let offer = app.buttons["plan.moreMiles"]
        XCTAssertTrue(offer.waitForExistence(timeout: UITimeout.standard), "three weeks at plan earns the offer")
        offer.tap()
        XCTAssertTrue(app.buttons["moreMiles.confirm"].waitForExistence(timeout: UITimeout.standard))
        app.buttons["+10%"].tap()
        let runs = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'moreMiles.run.'"))
        XCTAssertGreaterThan(runs.count, 1, "a chip per run")
        let before = app.descendants(matching: .any)["moreMiles.total"].firstMatch.label
        runs.element(boundBy: 0).tap()
        XCTAssertNotEqual(app.descendants(matching: .any)["moreMiles.total"].firstMatch.label, before, "leaving a run out changes the week")
        app.buttons["moreMiles.confirm"].tap()
        XCTAssertFalse(offer.waitForExistence(timeout: 2), "accepting quiets the offer")
    }

    /// Repeat a Week (#48): from a fixed plan's header menu, the dialog
    /// offers this week or last week, and choosing one says so.
    @MainActor
    func testRepeatAWeekFromThePlanHeader() {
        let app = launch(["-uiTestPhasedPlan"])
        app.tabBars.buttons["Strength"].tap()
        let menu = app.buttons["plan.menu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: UITimeout.standard))
        menu.tap()
        let repeatWeek = app.buttons["plan.repeatWeek"]
        XCTAssertTrue(repeatWeek.waitForExistence(timeout: UITimeout.standard), "a fixed plan offers Repeat a Week")
        repeatWeek.tap()
        XCTAssertTrue(app.buttons["Go Back to Last Week"].waitForExistence(timeout: UITimeout.standard), "week 2 can go back to week 1")
        app.buttons["Repeat This Week"].firstMatch.tap()
        let detail = app.staticTexts["plan.header.detail"].firstMatch
        XCTAssertTrue(detail.waitForExistence(timeout: UITimeout.standard))
        XCTAssertEqual(detail.label, "Next week repeats this one")
    }

    /// Optional work (#44): the weekday hybrid's Sunday core circuit lands
    /// on the board marked Optional.
    @MainActor
    func testAPlansOptionalLiftsSayOptional() {
        let app = launch()
        openPlan("weekday-hybrid-base-performance", in: app)
        app.buttons["plans.apply"].tap()
        let confirm = app.buttons["plans.confirmApply"].firstMatch
        if confirm.waitForExistence(timeout: 2) { confirm.tap() }
        XCTAssertTrue(app.staticTexts["plans.applied"].waitForExistence(timeout: UITimeout.standard))
        app.buttons["plans.done"].tap()
        app.tabBars.buttons["Strength"].tap()
        let sunday = app.buttons["strength.dayChip.0"]
        XCTAssertTrue(sunday.waitForExistence(timeout: UITimeout.standard))
        sunday.tap()
        XCTAssertTrue(app.descendants(matching: .any)["optionalTag"].firstMatch.waitForExistence(timeout: UITimeout.standard), "Sunday's core cards say Optional")
    }

    /// Suggested settings (#46): Postpartum Return I suggests counting
    /// walks; Apply shows only that difference, and applying with it
    /// finishes the apply.
    @MainActor
    func testApplyOffersAPlansSuggestedSettings() {
        let app = launch()
        openPlan("postpartum-return-1", in: app)
        app.buttons["plans.apply"].tap()
        let change = app.descendants(matching: .any)["planPrefs.change"].firstMatch
        XCTAssertTrue(change.waitForExistence(timeout: UITimeout.standard), "the plan's differing setting is shown")
        XCTAssertTrue(change.label.contains("Walk counts toward training"), change.label)
        app.buttons["planPrefs.applyWith"].tap()
        let confirm = app.buttons["plans.confirmApply"].firstMatch
        if confirm.waitForExistence(timeout: 2) { confirm.tap() }
        XCTAssertTrue(app.staticTexts["plans.applied"].waitForExistence(timeout: UITimeout.standard))
    }

    /// Supersets (#41): the weekday hybrid's pairs show as A1/A2, and
    /// moving one card to another day takes its partner along.
    @MainActor
    func testASupersetShowsAndMovesTogether() {
        let app = launch()
        openPlan("weekday-hybrid-base-performance", in: app)
        app.buttons["plans.apply"].tap()
        let confirm = app.buttons["plans.confirmApply"].firstMatch
        if confirm.waitForExistence(timeout: 2) { confirm.tap() }
        XCTAssertTrue(app.staticTexts["plans.applied"].waitForExistence(timeout: UITimeout.standard))
        app.buttons["plans.done"].tap()
        app.tabBars.buttons["Strength"].tap()
        let tuesday = app.buttons["strength.dayChip.2"]
        XCTAssertTrue(tuesday.waitForExistence(timeout: UITimeout.standard))
        tuesday.tap()
        XCTAssertTrue(app.descendants(matching: .any)["superset.header"].firstMatch.waitForExistence(timeout: UITimeout.standard), "the plan's superset is headed")

        let bench = app.staticTexts["Dumbbell Bench Press"].firstMatch
        XCTAssertTrue(bench.waitForExistence(timeout: UITimeout.standard))
        bench.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
            forDuration: 0.6,
            thenDragTo: app.buttons["strength.dayChip.5"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
            withVelocity: .fast,
            thenHoldForDuration: 0.5
        )
        let move = app.buttons["dayDrop.move"].firstMatch
        XCTAssertTrue(move.waitForExistence(timeout: UITimeout.standard), "dropping on Friday's chip asks first")
        move.tap()
        XCTAssertFalse(app.staticTexts["Seated Cable Row"].waitForExistence(timeout: 2), "the partner left Tuesday too")
        app.buttons["strength.dayChip.5"].tap()
        XCTAssertTrue(app.staticTexts["Dumbbell Bench Press"].waitForExistence(timeout: UITimeout.standard))
        XCTAssertTrue(app.staticTexts["Seated Cable Row"].exists, "they arrive together")
    }

    /// Replace a plan card's lift: the card keeps its plan slot (sets × reps) under the new name.
    @MainActor
    func testReplaceAPlanCardsLift() {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTestSeed", "-uiTestStrengthPlan"]
        app.launch()
        app.tabBars.buttons["Strength"].tap()

        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Trap Bar Deadlift'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard), "the plan card is on today's lane")
        XCTAssertTrue(card.label.contains("2×5"), "the plan prescribes 2×5: \(card.label)")
        card.press(forDuration: 1.2)
        let replace = app.buttons["strengthCard.replace"]
        XCTAssertTrue(replace.waitForExistence(timeout: UITimeout.standard), "plan cards offer Replace Lift…")
        replace.tap()

        XCTAssertTrue(app.navigationBars["Replace Trap Bar Deadlift"].waitForExistence(timeout: UITimeout.standard))
        let search = app.searchFields.firstMatch
        if !search.waitForExistence(timeout: 2) { app.swipeDown() }
        search.tap()
        search.typeText("Romanian")
        let row = app.staticTexts["Romanian Deadlift"]
        XCTAssertTrue(row.waitForExistence(timeout: UITimeout.standard))
        row.tap()
        XCTAssertFalse(app.steppers["planFields.setsStepper"].exists, "the plan sets sets × reps, so the fields hide")
        app.buttons["exerciseLibrary.replace"].tap()

        let replaced = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Romanian Deadlift'")).firstMatch
        XCTAssertTrue(replaced.waitForExistence(timeout: UITimeout.standard), "the card now plans the new lift")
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
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Test Lift 1'")).firstMatch.waitForExistence(timeout: UITimeout.standard))
        openStrengthPlans(app)
        let card = app.buttons["plans.card.strength-foundations"]
        for _ in 0..<8 where !card.waitForExistence(timeout: 1) { app.swipeUp() }
        card.tap()

        let apply = app.buttons["plans.apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: UITimeout.standard))
        apply.tap()
        let confirm = app.buttons["plans.confirmApply"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: UITimeout.standard), "replacing the board asks first")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Schedule backup'")).firstMatch.exists,
                      "the confirmation names the backup")
        confirm.tap()
        let applied = app.staticTexts["plans.applied"]
        XCTAssertTrue(applied.waitForExistence(timeout: UITimeout.standard))
        XCTAssertTrue(applied.label.contains("Schedule backup"), applied.label)
        app.buttons["plans.done"].tap()
        // A plan starting later leaves this week alone: the replaced card
        // stays, badged "Until <start>". On a week-start day it starts today
        // and the card is gone at once.
        let ownCard = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Test Lift 1'")).firstMatch
        let retiring = app.descendants(matching: .any)["strengthCard.retires.Test Lift 1"]
        XCTAssertTrue(retiring.waitForExistence(timeout: UITimeout.standard) || !ownCard.exists,
                      "the plan replaces the board, now or at its start")

        openStrengthPlans(app)
        let backupRow = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'plans.card.backup.'")).firstMatch
        XCTAssertTrue(backupRow.waitForExistence(timeout: UITimeout.standard), "the backup is in My Plans")
        backupRow.tap()
        let restore = app.buttons["plans.apply"]
        XCTAssertTrue(restore.waitForExistence(timeout: UITimeout.standard))
        XCTAssertEqual(restore.label, "Restore Schedule")
        restore.tap()
        if confirm.waitForExistence(timeout: 5) { confirm.tap() }
        XCTAssertTrue(app.staticTexts["plans.restored"].waitForExistence(timeout: UITimeout.standard))
        app.buttons["plans.done"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Test Lift 1'")).firstMatch.waitForExistence(timeout: UITimeout.standard),
                      "restoring puts the athlete's own cards back")
    }

    /// Applying without a backup leaves My Plans empty; back on the plan's
    /// page, it says the athlete is on it and offers nothing to apply (#51, #52).
    @MainActor
    func testApplyWithoutABackupThenThePageKnowsYouAreOnIt() {
        let app = launch()
        openPlan("aerobic-base", in: app)
        let apply = app.buttons["plans.apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: UITimeout.standard))
        apply.tap()
        let noBackup = app.buttons["plans.confirmApplyNoBackup"].firstMatch
        if noBackup.waitForExistence(timeout: 2) {
            XCTAssertTrue(app.buttons["plans.confirmApply"].firstMatch.exists, "backing up is still offered")
            noBackup.tap()
        }
        XCTAssertTrue(app.staticTexts["plans.applied"].waitForExistence(timeout: UITimeout.standard))
        app.buttons["plans.done"].tap()

        openPlan("aerobic-base", in: app)
        XCTAssertTrue(app.staticTexts["plans.onThisPlanNote"].waitForExistence(timeout: UITimeout.standard), "the page says you're on this plan")
        XCTAssertFalse(app.buttons["plans.apply"].exists, "nothing to apply on the plan you're on")
        XCTAssertFalse(app.buttons["plans.reset"].exists, "nothing to reset before an edit")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let backups = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'plans.card.backup.'"))
        for _ in 0..<3 { app.swipeDown() }
        XCTAssertEqual(backups.count, 0, "no backup was saved")
    }

    /// Swiping one of the athlete's plans offers Delete, which asks first.
    @MainActor
    func testSwipeToDeleteOwnPlanAsksFirst() {
        let app = launch()
        openPlan("first-5k", distance: "5k", in: app)
        app.buttons["plans.menu"].tap()
        app.buttons["plans.duplicate"].tap()
        XCTAssertTrue(app.buttons["planEditor.save"].waitForExistence(timeout: UITimeout.standard))
        app.buttons["planEditor.save"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let copy = app.buttons["plans.card.custom.First 5K (copy)"]
        for _ in 0..<3 where !copy.waitForExistence(timeout: 1) { app.swipeDown() }
        XCTAssertTrue(copy.exists)

        copy.swipeLeft()
        let delete = app.buttons["plans.swipeDelete"]
        XCTAssertTrue(delete.waitForExistence(timeout: UITimeout.standard), "swiping offers Delete")
        delete.tap()
        let confirm = app.buttons["plans.confirmDelete"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: UITimeout.standard), "deleting asks first")
        XCTAssertTrue(copy.exists, "the row stays until confirmed")
        confirm.tap()
        XCTAssertTrue(copy.waitForNonExistence(timeout: UITimeout.standard), "the plan is gone")
    }

    /// A built-in can't be edited, only duplicated; the copy opens in the editor.
    @MainActor
    func testDuplicateABuiltInIntoACustomPlan() {
        let app = launch()
        openPlan("first-5k", distance: "5k", in: app)
        app.buttons["plans.menu"].tap()
        XCTAssertFalse(app.buttons["plans.edit"].exists, "built-ins are never edited in place")
        app.buttons["plans.duplicate"].tap()
        let name = app.textFields["planEditor.name"]
        XCTAssertTrue(name.waitForExistence(timeout: UITimeout.standard))
        XCTAssertEqual(name.value as? String, "First 5K (copy)")
        app.buttons["planEditor.save"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let copy = app.buttons["plans.card.custom.First 5K (copy)"]
        for _ in 0..<3 where !copy.waitForExistence(timeout: 1) { app.swipeDown() }
        XCTAssertTrue(copy.exists, "the copy is listed in My Plans")
    }

    /// A plan built from scratch gets phases, and a lift can sit a phase
    /// out; the plan's page lists the change.
    @MainActor
    func testBuildAPhasedPlanFromScratch() {
        let app = launch()
        app.tabBars.buttons["Strength"].tap()
        openStrengthPlans(app)
        app.buttons["plans.new"].tap()

        let name = app.textFields["planEditor.name"]
        XCTAssertTrue(name.waitForExistence(timeout: UITimeout.standard))
        name.tap()
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12) + "Phased Test\n")
        app.segmentedControls["planEditor.length"].buttons["Fixed length"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["planEditor.phase.0"].waitForExistence(timeout: UITimeout.standard), "a fixed plan starts with one phase")
        let addPhase = app.buttons["planEditor.addPhase"]
        let build = app.buttons["Build"]
        for _ in 0..<3 where !build.exists {
            addPhase.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).tap()
            _ = build.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(build.exists, "Add Phase offers the phase kinds")
        build.tap()
        XCTAssertTrue(app.descendants(matching: .any)["planEditor.phase.1"].waitForExistence(timeout: UITimeout.standard))

        let addLift = app.buttons["planEditor.addLift"]
        for _ in 0..<4 where !addLift.isHittable { app.swipeUp() }
        addLift.tap()
        let chest = app.buttons["exerciseLibrary.filter.Chest"]
        XCTAssertTrue(chest.waitForExistence(timeout: UITimeout.standard))
        chest.tap()
        app.staticTexts["Barbell Bench Press"].tap()
        app.libraryAddButton().tap()

        // Show Build and keep the bench out of it.
        let phasePicker = app.buttons["planEditor.strengthPhase"]
        for _ in 0..<4 where !phasePicker.isHittable { app.swipeUp() }
        phasePicker.tap()
        let buildOption = app.buttons["Build · wk 5–6"]
        XCTAssertTrue(buildOption.waitForExistence(timeout: UITimeout.standard))
        buildOption.tap()
        let row = app.buttons["planEditor.item.Barbell Bench Press"]
        XCTAssertTrue(row.waitForExistence(timeout: UITimeout.standard))
        row.tap()
        let runs = app.switches["planItem.runsInPhase"]
        XCTAssertTrue(runs.waitForExistence(timeout: UITimeout.standard))
        XCTAssertEqual(runs.value as? String, "1")
        runs.switches.firstMatch.tap()
        XCTAssertEqual(runs.value as? String, "0")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Off in Build"].waitForExistence(timeout: UITimeout.standard), "the row says it sits Build out")

        app.buttons["planEditor.save"].tap()
        let card = app.buttons["plans.card.custom.Phased Test"]
        for _ in 0..<3 where !card.waitForExistence(timeout: 1) { app.swipeDown() }
        card.tap()
        let line = app.staticTexts["plans.phaseStrength"]
        for _ in 0..<6 where !line.waitForExistence(timeout: 1) { app.swipeUp() }
        XCTAssertEqual(line.label, "Build: Barbell Bench Press off")
    }

    /// When a lift's phase starts it waits in Offloaded, flagged on the
    /// card, the board and the day chip, until the athlete adds it.
    @MainActor
    func testALiftWhosePhaseStartsWaitsToBeAdded() {
        let app = launch(["-uiTestPhasedPlan"])
        app.tabBars.buttons["Strength"].tap()
        let banner = app.descendants(matching: .any)["strength.phaseWaiting"].firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: UITimeout.standard), "the board says a phase started")
        XCTAssertTrue(app.staticTexts["Build starts: 1 lift is ready to add"].exists)
        let todayChip = app.buttons["strength.dayChip.\(Calendar.current.component(.weekday, from: Date()) - 1)"]
        XCTAssertTrue((todayChip.value as? String)?.contains("Plan lift ready to add") == true, "the day chip is flagged")

        let waiting = app.descendants(matching: .any)["strengthCard.waiting.Conventional Deadlift"].firstMatch
        for _ in 0..<4 where !waiting.exists { app.swipeUp() }
        XCTAssertTrue(waiting.exists, "the card says it's new in Build")
        XCTAssertTrue(app.staticTexts["New in Build"].exists)
        // The card's own identifier covers its children, so find it by label.
        let add = app.buttons.matching(NSPredicate(format: "label == 'Add to week'")).firstMatch
        XCTAssertTrue(add.exists)
        add.tap()
        XCTAssertTrue(banner.waitForNonExistence(timeout: UITimeout.standard), "nothing waits once it's added")
        XCTAssertFalse(add.exists)
    }

    /// Stopping says what happens, then removes the lift the plan parked
    /// and the athlete never added; the others stay as their own.
    @MainActor
    func testStoppingAPhasedPlanRemovesUnusedLifts() {
        let app = launch(["-uiTestPhasedPlan"])
        app.tabBars.buttons["Strength"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["strength.phaseWaiting"].firstMatch.waitForExistence(timeout: UITimeout.standard))
        app.buttons["plan.menu"].firstMatch.tap()
        let stop = app.buttons["plan.stop"]
        XCTAssertTrue(stop.waitForExistence(timeout: UITimeout.standard))
        stop.tap()
        let message = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'waiting in Offloaded'")).firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: UITimeout.standard), "the dialog says the unused lift goes")
        XCTAssertTrue(message.label.contains("Your lifts stay on the board"), message.label)
        app.buttons["Stop Plan"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["strength.phaseWaiting"].firstMatch.waitForNonExistence(timeout: UITimeout.standard))
        XCTAssertFalse(app.buttons["plan.menu"].exists, "the plan's header is gone")
        XCTAssertFalse(app.staticTexts["Conventional Deadlift"].exists, "the never-added lift is removed")
        XCTAssertTrue(app.staticTexts["Goblet Squat"].exists, "the rest stay as your own")
    }

    /// Settle Into It and Run It Again list exactly what they'll change,
    /// and nothing happens until the athlete confirms.
    @MainActor
    func testFinishingAPlanAsksBeforeChangingAnything() {
        let app = launch(["-uiTestFinishedPhasedPlan"])
        app.tabBars.buttons["Strength"].tap()
        let menu = app.buttons["plan.menu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: UITimeout.standard))
        XCTAssertTrue(app.staticTexts["Finished · choose what’s next"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["strength.phaseWaiting"].exists, "no phase to join once the plan is over")

        // Run It Again: read, then cancel.
        menu.tap()
        app.buttons["plan.runAgain"].tap()
        let line = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Starts again'")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: UITimeout.standard), "the sheet says when it restarts")
        app.buttons["planChange.cancel"].tap()
        XCTAssertTrue(menu.waitForExistence(timeout: UITimeout.standard), "cancel changes nothing")

        // Settle: it names the unused lift it removes.
        menu.tap()
        app.buttons["plan.settle"].tap()
        let removed = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'is removed: Conventional Deadlift'")).firstMatch
        XCTAssertTrue(removed.waitForExistence(timeout: UITimeout.standard))
        app.buttons["planChange.confirm"].tap()
        XCTAssertTrue(menu.waitForNonExistence(timeout: UITimeout.standard), "the plan has ended")
        XCTAssertFalse(app.staticTexts["Conventional Deadlift"].exists)
        XCTAssertTrue(app.staticTexts["Goblet Squat"].exists)
    }

    /// Strength → Plan opens pre-filtered; the Filters sheet's equipment
    /// never hides a plan but marks what's missing, and the summary line
    /// clears everything.
    @MainActor
    func testFiltersMarkMissingEquipmentWithoutHidingPlans() {
        let app = launch()
        app.tabBars.buttons["Strength"].tap()
        openStrengthPlans(app)
        XCTAssertTrue(app.descendants(matching: .any)["plans.filterSummary"].waitForExistence(timeout: UITimeout.standard),
                      "Strength opens filtered to strength and hybrid plans")
        app.buttons["plans.goal.strength"].tap()
        app.buttons["plans.filters"].tap()
        XCTAssertTrue(app.navigationBars["Filters"].waitForExistence(timeout: UITimeout.standard), "Filters opens a sheet")
        let equipment = app.switches["planFilters.equipment"]
        for _ in 0..<6 where !equipment.waitForExistence(timeout: 1) { app.swipeUp() }
        XCTAssertTrue(equipment.exists)
        equipment.switches.firstMatch.tap()
        let dumbbells = app.buttons["planFilters.equipment.dumbbells"]
        XCTAssertTrue(dumbbells.waitForExistence(timeout: UITimeout.standard))
        dumbbells.tap()
        app.buttons["planFilters.done"].tap()

        let barbellPlan = app.buttons["plans.card.strength-foundations"]
        for _ in 0..<8 where !barbellPlan.waitForExistence(timeout: 1) { app.swipeUp() }
        XCTAssertTrue(barbellPlan.exists, "a plan needing a barbell still shows")
        XCTAssertTrue(app.descendants(matching: .any)["plans.needs"].firstMatch.exists, "and says what it needs")

        for _ in 0..<8 where !app.buttons["plans.clearFilters"].isHittable { app.swipeDown() }
        app.buttons["plans.clearFilters"].tap()
        XCTAssertFalse(app.descendants(matching: .any)["plans.needs"].firstMatch.waitForExistence(timeout: 1), "clearing drops the marks")
    }

    /// Opens Training Plans from Strength → Plan.
    @MainActor
    private func openStrengthPlans(_ app: XCUIApplication) {
        app.buttons["strength.moreMenu"].tap()
        let plans = app.buttons["strength.plans"]
        XCTAssertTrue(plans.waitForExistence(timeout: UITimeout.standard))
        plans.tap()
        XCTAssertTrue(app.navigationBars["Training Plans"].waitForExistence(timeout: UITimeout.standard))
    }

    /// Opening a shared `.trainplan` file previews it; Add puts it in My
    /// Plans without touching the schedule, and it applies (and undoes)
    /// like any plan. Its page offers the file back for sharing.
    @MainActor
    func testOpenASharedPlanFileAddApplyAndUndo() {
        let app = launch(["-uiTestOpenPlanFile"])
        let name = app.staticTexts["plans.import.name"]
        XCTAssertTrue(name.waitForExistence(timeout: UITimeout.standard), "an opened plan file shows its import preview")
        XCTAssertEqual(name.label, "Shared 5K")
        app.buttons["plans.import.add"].tap()

        XCTAssertTrue(app.navigationBars["Shared 5K"].waitForExistence(timeout: UITimeout.standard), "Add opens the imported plan's page")
        app.buttons["plans.menu"].tap()
        XCTAssertTrue(app.buttons["plans.share"].waitForExistence(timeout: UITimeout.standard), "every plan can be shared as a file")
        // Dismiss the menu without choosing, by tapping the page beside it.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()

        let apply = app.buttons["plans.apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: UITimeout.standard))
        apply.tap()
        let confirm = app.buttons["plans.confirmApply"].firstMatch
        if confirm.waitForExistence(timeout: 2) { confirm.tap() }
        XCTAssertTrue(app.staticTexts["plans.applied"].waitForExistence(timeout: UITimeout.standard))
        app.buttons["plans.undo"].tap()
        XCTAssertTrue(apply.waitForExistence(timeout: UITimeout.standard), "Undo takes the plan back off the schedule")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        let mine = app.buttons["plans.card.custom.Shared 5K"]
        XCTAssertTrue(mine.waitForExistence(timeout: UITimeout.standard), "the shared plan is in My Plans")
    }

    /// Share My Schedule saves the board as one of the athlete's plans and
    /// offers the file to share.
    @MainActor
    func testShareMyScheduleSavesASnapshotPlan() {
        let app = launch()
        app.tabBars.buttons["Cardio"].tap()
        let plans = app.buttons["cardio.plans"]
        XCTAssertTrue(plans.waitForExistence(timeout: UITimeout.standard))
        plans.tap()
        app.buttons["plans.transferMenu"].tap()
        app.buttons["plans.shareSchedule"].tap()
        let save = app.buttons["plans.shareSchedule.save"]
        XCTAssertTrue(save.waitForExistence(timeout: UITimeout.standard))
        save.tap()

        let saved = app.descendants(matching: .any)["plans.shareSchedule.saved"].firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: UITimeout.standard), "the schedule is saved as a plan")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'My schedule'")).firstMatch.exists,
                      "named after the day it was saved")
        XCTAssertTrue(app.buttons["plans.shareSchedule.share"].exists, "and offered as a file to share")
        app.buttons["plans.shareSchedule.done"].tap()
        XCTAssertTrue(app.navigationBars.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'My schedule'")).firstMatch
            .waitForExistence(timeout: UITimeout.standard), "Done opens the saved plan's page")
    }
}
