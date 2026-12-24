//
//  MovementGroupUITests.swift
//  TrainUITests
//
//  Functional UI tests for movement groups (#24): a group card offers its
//  up-next member, recording swaps to another member through the sheet's
//  picker, and a group can be added from the library's Groups chip.
//
//  The `-uiTestSeed` fixtures put a built-in Chest Press group card on
//  tomorrow's lane.
//

import XCTest

final class MovementGroupUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Launches on the Strength tab showing tomorrow's lane.
    @MainActor
    private func launchOnTomorrow() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-uiTestSeed")
        app.launch()
        app.tabBars.buttons["Strength"].tap()
        let tomorrow = Calendar.current.component(.weekday, from: Date()) % 7
        let chip = app.buttons["strength.dayChip.\(tomorrow)"]
        XCTAssertTrue(chip.waitForExistence(timeout: UITimeout.standard))
        chip.tap()
        return app
    }

    /// The card shows the never-done first member, and recording a swapped
    /// member shows that member as done this week.
    @MainActor
    func testGroupCardOffersUpNextAndRecordsASwap() {
        let app = launchOnTomorrow()
        let member = app.staticTexts["strengthCard.member.Chest Press"]
        XCTAssertTrue(member.waitForExistence(timeout: UITimeout.standard), "the group card should render")
        XCTAssertEqual(member.label, "Up next: Barbell Bench Press")

        app.buttons.containing(NSPredicate(format: "identifier BEGINSWITH 'strengthCard.'"))
            .matching(NSPredicate(format: "label CONTAINS 'Chest Press'")).firstMatch.tap()

        let picker = app.buttons["recordStrength.memberPicker"]
        XCTAssertTrue(picker.waitForExistence(timeout: UITimeout.standard), "a group card's sheet offers its members")
        picker.tap()
        let incline = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Incline Dumbbell Press'")).firstMatch
        XCTAssertTrue(incline.waitForExistence(timeout: UITimeout.standard))
        incline.tap()

        let value = app.textFields["recordStrength.valueField"]
        XCTAssertTrue(value.waitForExistence(timeout: UITimeout.standard))
        value.tap()
        value.typeText("50")
        app.buttons["recordStrength.save"].tap()

        XCTAssertTrue(
            app.staticTexts["strengthCard.member.Chest Press"].waitForExistence(timeout: UITimeout.standard)
        )
        let recorded = NSPredicate(format: "label == 'Incline Dumbbell Press'")
        expectation(for: recorded, evaluatedWith: app.staticTexts["strengthCard.member.Chest Press"])
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.descendants(matching: .any)["strengthCard.weekCheck.Chest Press"].exists)
    }

    /// The library's Groups chip lists groups and adds one to the day.
    @MainActor
    func testAddAGroupFromTheLibrary() {
        let app = launchOnTomorrow()
        app.openStrengthLibrary()
        let chip = app.buttons["exerciseLibrary.filter.Groups"]
        XCTAssertTrue(chip.waitForExistence(timeout: UITimeout.standard))
        chip.tap()

        let row = app.buttons["exerciseLibrary.group.Calves"]
        XCTAssertTrue(row.waitForExistence(timeout: UITimeout.standard), "built-in groups are listed")
        row.tap()
        let add = app.buttons["exerciseLibrary.addGroup"]
        XCTAssertTrue(add.waitForExistence(timeout: UITimeout.standard))
        add.tap()

        let member = app.staticTexts["strengthCard.member.Calves"]
        XCTAssertTrue(member.waitForExistence(timeout: UITimeout.standard), "the group card lands on the day")
        XCTAssertEqual(member.label, "Up next: Standing Calf Raise")
    }

    // MARK: - Movement Groups screen

    /// Opens Strength → More → Movement Groups.
    @MainActor
    private func openMovementGroups(_ app: XCUIApplication) {
        app.buttons["strength.moreMenu"].tap()
        let item = app.buttons["strength.movementGroups"]
        XCTAssertTrue(item.waitForExistence(timeout: UITimeout.standard))
        item.tap()
        XCTAssertTrue(app.buttons["movementGroups.new"].waitForExistence(timeout: UITimeout.standard))
    }

    /// Deleting a default the board plans turns its card into the lift that
    /// was up next, and Restore brings the default back.
    @MainActor
    func testDeletingADefaultKeepsTheCardsUpNextLiftAndRestores() {
        let app = launchOnTomorrow()
        XCTAssertTrue(app.staticTexts["strengthCard.member.Chest Press"].waitForExistence(timeout: UITimeout.standard))
        openMovementGroups(app)

        let row = app.buttons["movementGroups.group.Chest Press"]
        XCTAssertTrue(row.waitForExistence(timeout: UITimeout.standard), "defaults are listed like any group")
        row.swipeLeft()
        app.buttons["Delete"].tap()
        let confirm = app.buttons["movementGroups.confirmDelete"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: UITimeout.standard))
        confirm.tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: UITimeout.standard), "the deleted default leaves the list")

        // Restore sits below the last group.
        let restore = app.buttons["movementGroups.restoreDefaults"]
        for _ in 0..<3 where !restore.exists { app.swipeUp() }
        XCTAssertTrue(restore.waitForExistence(timeout: UITimeout.standard))
        restore.tap()
        XCTAssertFalse(restore.waitForExistence(timeout: 2), "nothing left to restore")
        for _ in 0..<3 where !row.exists { app.swipeDown() }
        XCTAssertTrue(row.waitForExistence(timeout: UITimeout.standard), "Restore brings the default back")

        app.buttons["movementGroups.done"].tap()
        XCTAssertFalse(app.staticTexts["strengthCard.member.Chest Press"].exists, "the card no longer plans the group")
        let card = app.buttons.containing(NSPredicate(format: "identifier BEGINSWITH 'strengthCard.'"))
            .matching(NSPredicate(format: "label CONTAINS 'Barbell Bench Press'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard), "the card became its up-next lift")
    }

    /// A new group can hold any exercises the athlete picks.
    @MainActor
    func testCreatingAGroupWithAnyExercises() {
        let app = launchOnTomorrow()
        openMovementGroups(app)
        app.buttons["movementGroups.new"].tap()

        let name = app.textFields["groupEditor.name"]
        XCTAssertTrue(name.waitForExistence(timeout: UITimeout.standard))
        name.tap()
        name.typeText("Finisher")
        app.buttons["groupEditor.addMembers"].tap()
        // A squat, then a core exercise: nothing restricts a group to one
        // pattern. Scroll to each, so the test doesn't depend on where the
        // (growing) library places them.
        for id in ["back-squat", "ab-wheel-rollout"] {
            let candidate = app.buttons["groupEditor.candidate.\(id)"]
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'groupEditor.candidate.'"))
                .firstMatch.waitForExistence(timeout: UITimeout.standard), "the candidates load")
            for _ in 0..<20 where !(candidate.exists && candidate.isHittable) {
                app.swipeUp()
            }
            XCTAssertTrue(candidate.isHittable, "\(id) is offered")
            candidate.tap()
            XCTAssertTrue(candidate.waitForNonExistence(timeout: UITimeout.standard), "an added exercise leaves the candidates")
        }
        app.buttons["groupEditor.doneAdding"].tap()
        XCTAssertTrue(app.buttons["Pause Ab Wheel Rollout"].waitForExistence(timeout: UITimeout.standard), "both exercises are members")
        app.buttons["groupEditor.save"].tap()

        let row = app.buttons["movementGroups.group.Finisher"]
        XCTAssertTrue(row.waitForExistence(timeout: UITimeout.standard), "the new group is listed")
        XCTAssertTrue(row.label.contains("Back Squat") && row.label.contains("Ab Wheel Rollout"))
    }
}
