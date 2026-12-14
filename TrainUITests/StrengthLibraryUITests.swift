//
//  StrengthLibraryUITests.swift
//  TrainUITests
//
//  Functional UI tests for the strength library flows: creating a custom
//  exercise through the library sheet's '+' form and removing it again with
//  swipe-to-delete, filtering the library by muscle group, and adding an
//  exercise with its planned sets × reps in one pass.
//
//  Launches the app with `-uiTestSeed` for a deterministic in-memory store,
//  so the user library always starts empty.
//

import XCTest

final class StrengthLibraryUITests: XCTestCase {

    // MARK: - Lifecycle

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Helpers

    /// Launches the app with the UI test seed argument and switches to the
    /// Strength tab.
    @MainActor
    private func launchOnStrengthTab() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-uiTestSeed")
        app.launch()

        let strengthTab = app.tabBars.buttons["Strength"]
        XCTAssertTrue(strengthTab.waitForExistence(timeout: 5), "Strength tab should exist")
        strengthTab.tap()
        return app
    }

    // MARK: - Tests

    @MainActor
    func testCreateAndDeleteUserLibraryExercise() {
        let app = launchOnStrengthTab()

        // Open the exercise library sheet.
        let libraryButton = app.buttons["strength.libraryButton"]
        XCTAssertTrue(libraryButton.waitForExistence(timeout: 5), "Library button should exist")
        libraryButton.tap()

        // Open the creation form via the '+' button.
        let createButton = app.buttons["exerciseLibrary.create"]
        XCTAssertTrue(createButton.waitForExistence(timeout: 5), "Create button should exist")
        createButton.tap()

        // Fill in the name and save (all other fields keep their defaults).
        let nameField = app.textFields["userExerciseForm.name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5), "Name field should exist")
        nameField.tap()
        nameField.typeText("UITest Custom Move")

        let saveButton = app.buttons["userExerciseForm.save"]
        XCTAssertTrue(saveButton.isEnabled, "Save should enable once a name is entered")
        saveButton.tap()

        // The new entry lands in the "Other" section at the bottom of the
        // long list, so filter with search to bring it on screen.
        let searchField = app.searchFields.firstMatch
        if !searchField.waitForExistence(timeout: 2) {
            app.swipeDown()
        }
        XCTAssertTrue(searchField.waitForExistence(timeout: 5), "Search field should exist")
        searchField.tap()
        searchField.typeText("UITest")

        // The new entry appears in the reloaded, filtered library list.
        let newRow = app.staticTexts["UITest Custom Move"]
        XCTAssertTrue(newRow.waitForExistence(timeout: 5), "Created exercise should appear in the library")

        // Swipe the row and delete it.
        newRow.swipeLeft()
        let deleteButton = app.buttons["Delete"]
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 5), "Swipe should reveal a Delete action")
        deleteButton.tap()

        // The entry is gone after the list reloads.
        XCTAssertFalse(
            app.staticTexts["UITest Custom Move"].waitForExistence(timeout: 2),
            "Deleted exercise should no longer appear in the library"
        )
    }

    /// Filtering by muscle group and adding the exercise with a plan in one
    /// pass: the drafted sets × reps must land on the new board card without a
    /// follow-up trip through the plan editor.
    @MainActor
    func testFilterByMuscleGroupAndAddWithPlan() {
        let app = launchOnStrengthTab()

        let libraryButton = app.buttons["strength.libraryButton"]
        XCTAssertTrue(libraryButton.waitForExistence(timeout: 5), "Library button should exist")
        libraryButton.tap()

        // Narrow the catalog to one muscle group with the filter chips.
        let chestChip = app.buttons["exerciseLibrary.filter.Chest"]
        XCTAssertTrue(chestChip.waitForExistence(timeout: 5), "Chest filter chip should exist")
        chestChip.tap()
        XCTAssertFalse(
            app.staticTexts["Barbell Row"].exists,
            "Filtering to Chest should hide other muscle groups"
        )

        let benchRow = app.staticTexts["Barbell Bench Press"]
        XCTAssertTrue(benchRow.waitForExistence(timeout: 5), "Chest section should list bench press")
        benchRow.tap()

        // Adjust the plan right in the add flow: 3×8 default -> 4×7.
        let setsStepper = app.steppers["planFields.setsStepper"]
        XCTAssertTrue(setsStepper.waitForExistence(timeout: 5), "Add flow should offer a sets stepper")
        setsStepper.buttons.element(boundBy: 1).tap()
        app.steppers["planFields.repsStepper"].buttons.element(boundBy: 0).tap()

        app.buttons["exerciseLibrary.add"].tap()

        // The card lands already carrying the plan badge.
        XCTAssertTrue(
            app.staticTexts["4×7"].waitForExistence(timeout: 5),
            "New card should show the plan drafted while adding"
        )
    }

    /// A time lift (Plank) is planned by its duration: the add flow offers no
    /// sets × reps, and the card lands without a sets × reps badge.
    @MainActor
    func testTimeLiftAddsWithoutSetsAndReps() {
        let app = launchOnStrengthTab()
        app.buttons["strength.libraryButton"].tap()
        let searchField = app.searchFields.firstMatch
        if !searchField.waitForExistence(timeout: 2) { app.swipeDown() }
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("Side Plank")
        let row = app.staticTexts["Side Plank"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()

        let add = app.buttons["exerciseLibrary.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        XCTAssertFalse(app.switches["planFields.toggle"].exists, "time lifts plan a duration, not sets × reps")
        add.tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Side Plank'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertFalse(card.label.contains("×"), "no sets × reps badge: \(card.label)")
    }

    /// Moving an exercise to another day leaves the board on the day the user
    /// is looking at rather than following the exercise.
    @MainActor
    func testMovingExerciseToAnotherDayKeepsCurrentDay() {
        let app = launchOnStrengthTab()

        // Seed one card on today's lane through the library.
        app.buttons["strength.libraryButton"].tap()
        let benchRow = app.staticTexts["Barbell Bench Press"]
        XCTAssertTrue(benchRow.waitForExistence(timeout: 10), "Library should load bench press")
        benchRow.tap()
        let addButton = app.buttons["exerciseLibrary.add"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5), "Detail view should offer Add")
        addButton.tap()

        let card = app.staticTexts["Barbell Bench Press"]
        XCTAssertTrue(card.waitForExistence(timeout: 5), "Card should appear on the current day")

        // Drag the card onto another day's chip.
        let todayIndex = Calendar.current.component(.weekday, from: Date()) - 1
        let destinationIndex = (todayIndex + 2) % 7
        let destinationChip = app.buttons["strength.dayChip.\(destinationIndex)"]
        XCTAssertTrue(destinationChip.exists, "Destination chip should exist")
        card.press(forDuration: 1.0, thenDragTo: destinationChip)

        // The board stayed on the day we were viewing, so its plan reads empty
        // again while the destination chip picks up the exercise.
        XCTAssertTrue(
            app.staticTexts["No exercises planned.\nTap + to add from the library."]
                .waitForExistence(timeout: 5),
            "The current day's plan should be empty again, meaning the board stayed put"
        )
        XCTAssertFalse(
            app.staticTexts["Barbell Bench Press"].exists,
            "The moved card should not be visible on the day we stayed on"
        )
        XCTAssertTrue(
            destinationChip.staticTexts["1"].exists,
            "The destination day's chip count should reflect the moved exercise"
        )
    }

    /// Adds a library lift to today's lane by name.
    @MainActor
    private func addLift(_ name: String, in app: XCUIApplication) {
        app.buttons["strength.libraryButton"].tap()
        let search = app.searchFields.firstMatch
        if !search.waitForExistence(timeout: 2) { app.swipeDown() }
        XCTAssertTrue(search.waitForExistence(timeout: 5), "Search field should exist")
        search.tap()
        search.typeText(name)
        let row = app.staticTexts[name].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Library should list \(name)")
        row.tap()
        let add = app.buttons["exerciseLibrary.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 5), "Detail view should offer Add")
        add.tap()
    }

    /// Supersets (#54): the link between two cards joins them, the
    /// superset is headed with what it means, and the link breaks it.
    @MainActor
    func testLinkingTwoCardsMakesASupersetAndBreakingItUndoes() {
        let app = launchOnStrengthTab()
        addLift("Barbell Bench Press", in: app)
        addLift("Barbell Row", in: app)
        XCTAssertTrue(app.staticTexts["Barbell Row"].waitForExistence(timeout: 5), "both cards are on the lane")

        let link = app.buttons["superset.link.Barbell Bench Press"]
        XCTAssertTrue(link.waitForExistence(timeout: 5), "the gap between the cards offers a link")
        link.tap()
        let header = app.descendants(matching: .any)["superset.header"].firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 5), "the superset is headed")

        link.tap()
        XCTAssertTrue(header.waitForNonExistence(timeout: 5), "breaking the link ends the superset")
    }

    /// Supersets (#54): a card dragged and held over a lone card offers a
    /// superset on drop, and confirming makes one.
    @MainActor
    func testHoldingADraggedCardOverAnotherOffersASuperset() {
        let app = launchOnStrengthTab()
        addLift("Barbell Bench Press", in: app)
        addLift("Barbell Row", in: app)
        let row = app.staticTexts["Barbell Row"]
        let bench = app.staticTexts["Barbell Bench Press"]
        XCTAssertTrue(row.waitForExistence(timeout: 5), "both cards are on the lane")

        let from = row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let to = bench.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 0.6, thenDragTo: to, withVelocity: .fast, thenHoldForDuration: 1.5)
        let confirm = app.buttons["superset.confirmDrop"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "holding first offers a superset")
        confirm.tap()
        XCTAssertTrue(app.descendants(matching: .any)["superset.header"].firstMatch.waitForExistence(timeout: 5),
                      "the two are a superset")
    }
}
