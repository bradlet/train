//
//  WeekEditUITests.swift
//  TrainUITests
//
//  This Week Only: the lever's on state shows on both Plan tabs, card
//  menus are replaced while it's on and come back untouched when it's off,
//  and a staged skip goes through Review → Apply → Undo.
//

import XCTest

final class WeekEditUITests: XCTestCase {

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

    /// Closes an open context menu by tapping its dimmed backdrop, retrying
    /// at another spot until `item` (one of the menu's buttons) is gone.
    @MainActor
    private func closeMenu(_ app: XCUIApplication, item: XCUIElement) {
        for offset in [CGVector(dx: 0.5, dy: 0.92), CGVector(dx: 0.08, dy: 0.85), CGVector(dx: 0.92, dy: 0.2)] {
            guard item.exists else { return }
            app.coordinate(withNormalizedOffset: offset).tap()
            _ = item.waitForNonExistence(timeout: 2)
        }
        XCTAssertFalse(item.exists, "the context menu closed")
    }

    @MainActor
    private func strengthCard(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Test Lift 1'")).firstMatch
    }

    @MainActor
    func testStrengthMenuIsReplacedOnlyWhileOn() {
        let app = launch()
        app.tabBars.buttons["Strength"].tap()
        let card = strengthCard(app)
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard))

        // Off: the normal menu, every item.
        card.press(forDuration: 1.2)
        for item in ["Record", "Edit Plan", "History", "Delete"] {
            XCTAssertTrue(app.buttons[item].waitForExistence(timeout: UITimeout.standard), "normal menu has \(item)")
        }
        XCTAssertFalse(app.buttons["weekEdit.menu.skip"].exists)
        closeMenu(app, item: app.buttons["Delete"])

        // On: only the This Week Only items.
        app.buttons["weekEdit.toggle"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["weekEdit.banner"].waitForExistence(timeout: UITimeout.standard))
        card.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["weekEdit.menu.skip"].waitForExistence(timeout: UITimeout.standard))
        for item in ["Record", "Edit Plan", "History", "Delete"] {
            XCTAssertFalse(app.buttons[item].exists, "\(item) is hidden while This Week Only is on")
        }
        closeMenu(app, item: app.buttons["weekEdit.menu.skip"])

        // Off again (nothing staged, so no dialog): the normal menu is back.
        app.buttons["weekEdit.toggle"].tap()
        XCTAssertFalse(app.descendants(matching: .any)["weekEdit.banner"].waitForExistence(timeout: 2))
        card.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Edit Plan"].waitForExistence(timeout: UITimeout.standard))
        XCTAssertTrue(app.buttons["Delete"].exists)
        closeMenu(app, item: app.buttons["Delete"])
    }

    @MainActor
    func testCardioMenuIsReplacedOnlyWhileOn() {
        let app = launch()
        app.tabBars.buttons["Cardio"].tap()
        let card = app.staticTexts["Test Workout 1"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard))

        card.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Edit Workout"].waitForExistence(timeout: UITimeout.standard), "normal menu")
        XCTAssertTrue(app.buttons["Delete"].exists)
        closeMenu(app, item: app.buttons["Delete"])

        app.buttons["weekEdit.toggle"].tap()
        card.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["weekEdit.menu.alreadyDone"].waitForExistence(timeout: UITimeout.standard), "a recorded session can't change")
        XCTAssertFalse(app.buttons["Edit Workout"].exists)
        XCTAssertFalse(app.buttons["Delete"].exists)
        closeMenu(app, item: app.buttons["weekEdit.menu.alreadyDone"])

        app.buttons["weekEdit.toggle"].tap()
        card.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Edit Workout"].waitForExistence(timeout: UITimeout.standard), "normal menu is back")
        closeMenu(app, item: app.buttons["Edit Workout"])
    }

    @MainActor
    func testLeverShowsOnBothPlanTabsButNotHome() {
        let app = launch()
        app.tabBars.buttons["Strength"].tap()
        app.buttons["weekEdit.toggle"].tap()
        let banner = app.descendants(matching: .any)["weekEdit.banner"]
        XCTAssertTrue(banner.waitForExistence(timeout: UITimeout.standard))
        app.tabBars.buttons["Home"].tap()
        XCTAssertTrue(app.tabBars.buttons["Home"].isSelected)
        XCTAssertFalse(banner.waitForExistence(timeout: 2), "Home leaves the banner out")
        app.tabBars.buttons["Cardio"].tap()
        XCTAssertTrue(banner.waitForExistence(timeout: UITimeout.standard), "the mode stays on in Cardio")
        app.buttons["weekEdit.discard"].firstMatch.tap()
        XCTAssertFalse(banner.waitForExistence(timeout: 2))
    }

    @MainActor
    func testSkipReviewApplyAndUndo() {
        let app = launch()
        app.tabBars.buttons["Strength"].tap()
        let card = strengthCard(app)
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard))

        app.buttons["weekEdit.toggle"].tap()
        card.press(forDuration: 1.2)
        app.buttons["weekEdit.menu.skip"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["weekEdit.pendingBadge"].firstMatch.waitForExistence(timeout: UITimeout.standard))
        XCTAssertTrue(app.staticTexts["weekEdit.pendingCount"].label.contains("1 pending"))

        app.buttons["weekEdit.review"].tap()
        let line = app.descendants(matching: .any)["weekEdit.reviewSheet.line"].firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: UITimeout.standard))
        XCTAssertTrue(line.label.contains("Test Lift 1"))
        let footer = app.staticTexts["weekEdit.reviewSheet.footer"]
        XCTAssertTrue(footer.exists)
        XCTAssertTrue(footer.label.contains("goes back to normal"), "the review says when the week returns to normal")
        app.buttons["weekEdit.reviewSheet.confirm"].tap()

        // Applied: the lever is off, the week shows as adjusted.
        let tag = app.descendants(matching: .any)["weekEdit.thisWeekTag"].firstMatch
        XCTAssertTrue(tag.waitForExistence(timeout: UITimeout.standard), "the card says it's skipped this week")
        XCTAssertFalse(app.descendants(matching: .any)["weekEdit.banner"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["weekEdit.appliedBanner"].exists, "Apply offers Undo")

        app.buttons["weekEdit.undo"].tap()
        XCTAssertFalse(tag.waitForExistence(timeout: 2), "Undo puts the week back")
        XCTAssertFalse(app.descendants(matching: .any)["weekEdit.adjustedBanner"].exists, "nothing left adjusted")
    }

    /// An altered week says so, with Restore, on the Plan segments only:
    /// Home leaves the bar out.
    @MainActor
    func testTheWeekAlteredBarShowsOnPlanNotHome() {
        let app = launch()
        app.tabBars.buttons["Strength"].tap()
        let card = strengthCard(app)
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard))

        app.buttons["weekEdit.toggle"].tap()
        card.press(forDuration: 1.2)
        app.buttons["weekEdit.menu.skip"].tap()
        app.buttons["weekEdit.review"].tap()
        let confirm = app.buttons["weekEdit.reviewSheet.confirm"]
        XCTAssertTrue(confirm.waitForExistence(timeout: UITimeout.standard))
        confirm.tap()

        let altered = app.descendants(matching: .any)["weekEdit.adjustedBanner"].firstMatch
        XCTAssertTrue(altered.waitForExistence(timeout: UITimeout.standard), "once Undo goes, the Plan segment says the week is altered")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Week altered")).firstMatch.exists)
        XCTAssertTrue(app.buttons["weekEdit.restore"].exists)

        app.tabBars.buttons["Home"].tap()
        XCTAssertTrue(app.tabBars.buttons["Home"].isSelected)
        XCTAssertFalse(altered.waitForExistence(timeout: 2), "Home leaves the altered bar out")
        XCTAssertFalse(app.buttons["weekEdit.restore"].exists)
    }

    /// The + is back while the lever is on: a lift added there is staged
    /// for this week only, shown as a dashed row, and after Apply it's a
    /// card tagged "This week only".
    @MainActor
    func testAddALiftForThisWeekOnly() {
        let app = launch()
        app.tabBars.buttons["Strength"].tap()
        app.buttons["weekEdit.toggle"].tap()

        let today = Calendar.current.component(.weekday, from: Date()) - 1
        let add = app.buttons["strengthDayColumn.add.\(today)"]
        XCTAssertTrue(add.waitForExistence(timeout: UITimeout.standard), "today's lane offers + while editing this week")
        add.tap()

        let chest = app.buttons["exerciseLibrary.filter.Chest"]
        XCTAssertTrue(chest.waitForExistence(timeout: UITimeout.standard))
        chest.tap()
        let bench = app.staticTexts["Barbell Bench Press"]
        XCTAssertTrue(bench.waitForExistence(timeout: UITimeout.standard))
        bench.tap()
        app.buttons["exerciseLibrary.add"].tap()

        let pending = app.descendants(matching: .any)["weekEdit.addition"].firstMatch
        XCTAssertTrue(pending.waitForExistence(timeout: UITimeout.standard), "the addition shows as a pending row")
        XCTAssertTrue(app.staticTexts["weekEdit.pendingCount"].label.contains("1 pending"))

        app.buttons["weekEdit.review"].tap()
        let line = app.descendants(matching: .any)["weekEdit.reviewSheet.line"].firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: UITimeout.standard))
        XCTAssertTrue(line.label.contains("added for this week only"))
        app.buttons["weekEdit.reviewSheet.confirm"].tap()

        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Barbell Bench Press'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard), "the lift is on the board")
        XCTAssertTrue(card.label.contains("This week only"), "and tagged as this week only")
    }
}
