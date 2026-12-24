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
    /// Lifts the `-uiTestSeed` fixture plans on today's lane
    /// (`UITestFixtures.todayStrengthCount`).
    private let todayStrengthCount = 2

    private func launchOnStrengthTab() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-uiTestSeed")
        app.launch()

        let strengthTab = app.tabBars.buttons["Strength"]
        XCTAssertTrue(strengthTab.waitForExistence(timeout: UITimeout.standard), "Strength tab should exist")
        strengthTab.tap()
        return app
    }

    // MARK: - Tests

    @MainActor
    func testCreateAndDeleteUserLibraryExercise() {
        let app = launchOnStrengthTab()

        // Open the exercise library sheet.
        app.openStrengthLibrary()

        // Open the creation form via the '+' button.
        let createButton = app.buttons["exerciseLibrary.create"]
        XCTAssertTrue(createButton.waitForExistence(timeout: UITimeout.standard), "Create button should exist")
        createButton.tap()

        // Fill in the name and save (all other fields keep their defaults).
        let nameField = app.textFields["userExerciseForm.name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: UITimeout.standard), "Name field should exist")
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
        XCTAssertTrue(searchField.waitForExistence(timeout: UITimeout.standard), "Search field should exist")
        searchField.tap()
        searchField.typeText("UITest")

        // The new entry appears in the reloaded, filtered library list.
        let newRow = app.staticTexts["UITest Custom Move"]
        XCTAssertTrue(newRow.waitForExistence(timeout: UITimeout.standard), "Created exercise should appear in the library")

        // Swipe the row and delete it.
        newRow.swipeLeft()
        let deleteButton = app.buttons["Delete"]
        XCTAssertTrue(deleteButton.waitForExistence(timeout: UITimeout.standard), "Swipe should reveal a Delete action")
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

        app.openStrengthLibrary()

        // Narrow the catalog to one muscle group with the filter chips.
        let chestChip = app.buttons["exerciseLibrary.filter.Chest"]
        XCTAssertTrue(chestChip.waitForExistence(timeout: UITimeout.standard), "Chest filter chip should exist")
        chestChip.tap()
        XCTAssertFalse(
            app.staticTexts["Barbell Row"].exists,
            "Filtering to Chest should hide other muscle groups"
        )

        let benchRow = app.staticTexts["Barbell Bench Press"]
        XCTAssertTrue(benchRow.waitForExistence(timeout: UITimeout.standard), "Chest section should list bench press")
        benchRow.tap()

        // Adjust the plan right in the add flow: 3×8 default -> 4×7.
        let setsStepper = app.steppers["planFields.setsStepper"]
        XCTAssertTrue(setsStepper.waitForExistence(timeout: UITimeout.standard), "Add flow should offer a sets stepper")
        setsStepper.buttons.element(boundBy: 1).tap()
        app.steppers["planFields.repsStepper"].buttons.element(boundBy: 0).tap()

        app.buttons["exerciseLibrary.add"].tap()

        // The card lands already carrying the plan badge.
        XCTAssertTrue(
            app.staticTexts["4×7"].waitForExistence(timeout: UITimeout.standard),
            "New card should show the plan drafted while adding"
        )
    }

    /// A time lift (Plank) is planned by its duration: the add flow offers no
    /// sets × reps, and the card lands without a sets × reps badge.
    @MainActor
    func testTimeLiftAddsWithoutSetsAndReps() {
        let app = launchOnStrengthTab()
        app.openStrengthLibrary()
        let searchField = app.searchFields.firstMatch
        if !searchField.waitForExistence(timeout: 2) { app.swipeDown() }
        XCTAssertTrue(searchField.waitForExistence(timeout: UITimeout.standard))
        searchField.tap()
        searchField.typeText("Side Plank")
        let row = app.staticTexts["Side Plank"]
        XCTAssertTrue(row.waitForExistence(timeout: UITimeout.standard))
        row.tap()

        let add = app.buttons["exerciseLibrary.add"]
        XCTAssertTrue(add.waitForExistence(timeout: UITimeout.standard))
        XCTAssertFalse(app.switches["planFields.toggle"].exists, "time lifts plan a duration, not sets × reps")
        add.tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Side Plank'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard))
        XCTAssertFalse(card.label.contains("×"), "no sets × reps badge: \(card.label)")
    }

    /// Moving an exercise to another day leaves the board on the day the user
    /// is looking at rather than following the exercise.
    @MainActor
    func testMovingExerciseToAnotherDayKeepsCurrentDay() {
        let app = launchOnStrengthTab()

        // Seed one card on today's lane through the library.
        app.openStrengthLibrary()
        let benchRow = app.staticTexts["Barbell Bench Press"]
        XCTAssertTrue(benchRow.waitForExistence(timeout: UITimeout.standard), "Library should load bench press")
        benchRow.tap()
        let addButton = app.buttons["exerciseLibrary.add"]
        XCTAssertTrue(addButton.waitForExistence(timeout: UITimeout.standard), "Detail view should offer Add")
        addButton.tap()

        let card = app.staticTexts["Barbell Bench Press"]
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard), "Card should appear on the current day")

        // Drag the card onto another day's chip.
        let todayIndex = Calendar.current.component(.weekday, from: Date()) - 1
        let destinationIndex = (todayIndex + 2) % 7
        let destinationChip = app.buttons["strength.dayChip.\(destinationIndex)"]
        XCTAssertTrue(destinationChip.exists, "Destination chip should exist")
        drag(card, to: destinationChip)
        let move = app.buttons["dayDrop.move"].firstMatch
        XCTAssertTrue(move.waitForExistence(timeout: UITimeout.standard), "dropping on another day asks Move or Duplicate")
        XCTAssertTrue(app.buttons["dayDrop.duplicate"].firstMatch.exists, "a lift new to that day can be duplicated")
        move.tap()

        // The board stayed on the day we were viewing: the card is gone from
        // it, and the chips' counts show where it went.
        XCTAssertTrue(card.waitForNonExistence(timeout: UITimeout.standard), "The moved card leaves the day we stayed on")
        XCTAssertTrue(
            app.buttons["strength.dayChip.\(todayIndex)"].staticTexts["\(todayStrengthCount)"].exists,
            "Today's chip is back to its seeded count"
        )
        XCTAssertTrue(
            destinationChip.staticTexts["1"].exists,
            "The destination day's chip count should reflect the moved exercise"
        )
    }

    /// Duplicating onto another day's chip keeps the card here and adds a
    /// copy there.
    @MainActor
    func testDuplicatingToAnotherDayKeepsTheCard() {
        let app = launchOnStrengthTab()
        addLift("Barbell Bench Press", in: app)
        let card = app.staticTexts["Barbell Bench Press"]
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard))

        let todayIndex = Calendar.current.component(.weekday, from: Date()) - 1
        let destinationChip = app.buttons["strength.dayChip.\((todayIndex + 3) % 7)"]
        drag(card, to: destinationChip)
        let duplicate = app.buttons["dayDrop.duplicate"].firstMatch
        XCTAssertTrue(duplicate.waitForExistence(timeout: UITimeout.standard))
        duplicate.tap()

        XCTAssertTrue(destinationChip.staticTexts["1"].waitForExistence(timeout: UITimeout.standard), "the copy lands on that day")
        XCTAssertTrue(card.exists, "the card stays where it was")
    }

    /// Dragging a planned card into Offloaded offloads it at once, with no
    /// confirmation. The card menu leaves moves, offloading and pairing to
    /// drags.
    @MainActor
    func testDraggingIntoOffloadedOffloadsWithoutAsking() {
        let app = launchOnStrengthTab()
        addLift("Barbell Bench Press", in: app)
        let card = app.staticTexts["Barbell Bench Press"]
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard))

        card.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Record"].waitForExistence(timeout: UITimeout.standard), "the menu opens")
        XCTAssertFalse(app.buttons["Offload"].exists, "offloading is a drag, not a menu item")
        XCTAssertFalse(app.buttons["Move to Day"].exists, "moving is a drag onto a day chip")
        XCTAssertFalse(app.buttons["Duplicate to Day"].exists, "duplicating is a drag onto a day chip")
        XCTAssertFalse(app.buttons["strengthCard.pairWith"].exists, "pairing is a drag onto a lone card")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.84)).tap()
        sleep(1)

        let todayChip = app.buttons["strength.dayChip.\(Calendar.current.component(.weekday, from: Date()) - 1)"]
        XCTAssertTrue(todayChip.staticTexts["\(todayStrengthCount + 1)"].exists, "bench joined today's plan")
        drag(card, to: app.staticTexts["Offloaded"].firstMatch)
        XCTAssertTrue(
            todayChip.staticTexts["\(todayStrengthCount)"].waitForExistence(timeout: UITimeout.standard),
            "the card left today's plan"
        )
        XCTAssertTrue(card.exists, "it waits in Offloaded")
        XCTAssertFalse(app.buttons["dayDrop.move"].exists, "offloading never asks")
    }

    /// Drags one element onto another: a short press lifts the card (a
    /// long one opens its menu instead), and the hold lets the drop land.
    @MainActor
    private func drag(_ element: XCUIElement, to destination: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
            forDuration: 0.6,
            thenDragTo: destination.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
            withVelocity: .fast,
            thenHoldForDuration: 0.5
        )
    }

    /// Adds a library lift to today's lane by name.
    @MainActor
    private func addLift(_ name: String, in app: XCUIApplication) {
        app.openStrengthLibrary()
        let search = app.searchFields.firstMatch
        if !search.waitForExistence(timeout: 2) { app.swipeDown() }
        XCTAssertTrue(search.waitForExistence(timeout: UITimeout.standard), "Search field should exist")
        search.tap()
        search.typeText(name)
        let row = app.staticTexts[name].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: UITimeout.standard), "Library should list \(name)")
        row.tap()
        let add = app.libraryAddButton()
        XCTAssertTrue(add.waitForExistence(timeout: UITimeout.standard), "Detail view should offer Add")
        add.tap()
    }

    /// Supersets (#54): a card dragged and held over a lone card offers a
    /// superset on drop, confirming makes one, and its link breaks it.
    @MainActor
    func testHoldingADraggedCardOverAnotherOffersASupersetAndItsLinkBreaksIt() {
        let app = launchOnStrengthTab()
        addLift("Barbell Bench Press", in: app)
        addLift("Barbell Row", in: app)
        XCTAssertFalse(app.buttons["superset.link.Barbell Bench Press"].exists, "no link between cards that aren't a superset")
        let row = app.staticTexts["Barbell Row"]
        let bench = app.staticTexts["Barbell Bench Press"]
        XCTAssertTrue(row.waitForExistence(timeout: UITimeout.standard), "both cards are on the lane")

        // A long press for the menu, dismissed, leaves no hints behind.
        row.press(forDuration: 1.2)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.84)).tap()
        sleep(1)
        let from = row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let to = bench.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 0.6, thenDragTo: to, withVelocity: .fast, thenHoldForDuration: 1.5)
        let confirm = app.buttons["superset.confirmDrop"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: UITimeout.standard), "holding first offers a superset")
        confirm.tap()
        let header = app.descendants(matching: .any)["superset.header"].firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: UITimeout.standard), "the two are a superset")

        // Leaving a superset is a drag or its link, never a menu item.
        row.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Record"].waitForExistence(timeout: UITimeout.standard), "the menu opens")
        XCTAssertFalse(app.buttons["strengthCard.unpair"].exists, "no Unpair in the menu")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.84)).tap()
        sleep(1)

        let link = app.buttons["superset.link.Barbell Bench Press"]
        XCTAssertTrue(link.waitForExistence(timeout: UITimeout.standard), "the superset's link can break it")
        link.tap()
        XCTAssertTrue(header.waitForNonExistence(timeout: UITimeout.standard), "breaking the link ends the superset")
        XCTAssertFalse(link.exists)
        sleep(1)
    }
}

extension XCUIApplication {
    /// Opens Strength → Plan's exercise library, which lives in the More menu.
    @MainActor
    func openStrengthLibrary() {
        let more = buttons["strength.moreMenu"]
        XCTAssertTrue(more.waitForExistence(timeout: UITimeout.standard), "More menu should exist")
        more.tap()
        let library = buttons["strength.libraryButton"]
        XCTAssertTrue(library.waitForExistence(timeout: UITimeout.standard), "Library item should exist")
        library.tap()
    }

    /// The library detail's Add button, scrolled into view first: the
    /// detail is a lazy list, and a long description plus the Form Guide
    /// row can push Add below the fold, out of the accessibility tree.
    func libraryAddButton() -> XCUIElement {
        let add = buttons["exerciseLibrary.add"]
        for _ in 0..<4 where !add.waitForExistence(timeout: 1) { swipeUp() }
        return add
    }
}
