//
//  AerobicTrainingUITests.swift
//  TrainUITests
//
//  Functional UI tests for the Aerobic Training tab: monthly calendar
//  navigation, quick-add workflow, and schedule exercise workflow.
//
//  Launches the app with `-uiTestSeed` for deterministic fixture data.
//

import XCTest

final class AerobicTrainingUITests: XCTestCase {

    // MARK: - Lifecycle

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Helpers

    /// Launches the app with the UI test seed argument. The Training tab is
    /// selected by default (it's the first tab).
    @MainActor
    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-uiTestSeed")
        app.launch()

        // Cardio opens on its Plan segment (the weekly calendar).
        let cardioTab = app.tabBars.buttons["Cardio"]
        XCTAssertTrue(cardioTab.waitForExistence(timeout: UITimeout.standard), "Cardio tab should exist")
        cardioTab.tap()
        return app
    }

    /// Builds a "calendarDay.yyyy-MM-dd" identifier for the given date components.
    private func calendarDayID(year: Int, month: Int, day: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        let date = Calendar.current.date(from: components)!
        return "calendarDay.\(formatter.string(from: date))"
    }

    /// Builds a "calendarDay.yyyy-MM-dd" identifier for today.
    private func todayCalendarDayID() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return "calendarDay.\(formatter.string(from: Date()))"
    }

    /// Builds a "daySwimlane.quickAdd.yyyy-MM-dd" identifier for today.
    private func todayQuickAddID() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return "daySwimlane.quickAdd.\(formatter.string(from: Date()))"
    }

    /// Builds a "daySwimlane.schedule.yyyy-MM-dd" identifier for today.
    private func todayScheduleID() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return "daySwimlane.schedule.\(formatter.string(from: Date()))"
    }

    // MARK: - Tests

    @MainActor
    func testMonthCalendarTapNavigatesToCorrectWeek() {
        let app = launchApp()

        // Tap today in the month calendar
        let todayID = todayCalendarDayID()
        let todayCell = app.otherElements[todayID]

        // The monthly calendar should show today (it has a seeded workout)
        if todayCell.waitForExistence(timeout: 3) {
            todayCell.tap()

            // Verify the day swimlane for today is highlighted
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
            let swimlaneID = "daySwimlane.\(formatter.string(from: Date()))"
            let swimlane = app.otherElements[swimlaneID]
            XCTAssertTrue(swimlane.waitForExistence(timeout: UITimeout.standard), "Day swimlane for today should exist after calendar tap")
        }
    }

    @MainActor
    func testQuickAddButtonOpensRecordWorkoutSheet() {
        let app = launchApp()

        let quickAddButton = app.buttons[todayQuickAddID()]
        // May need to scroll to find today's swimlane
        if quickAddButton.waitForExistence(timeout: 5) {
            quickAddButton.tap()

            // The "Record Workout" sheet should appear
            let navTitle = app.navigationBars["Record Workout"]
            XCTAssertTrue(navTitle.waitForExistence(timeout: UITimeout.standard), "Record Workout sheet should appear")

            // The name field should be pre-filled with the default type name
            let nameField = app.textFields["workoutForm.nameField"]
            if nameField.waitForExistence(timeout: 2) {
                let nameValue = nameField.value as? String ?? ""
                XCTAssertFalse(nameValue.isEmpty, "Name should default to exercise type name")
            }
        }
    }

    @MainActor
    func testCompletedExerciseShowsPlannedDistance() {
        let app = launchApp()

        // Seeded recorded workouts show their completed distance with a
        // trailing PLAN label and a green ✓. The swimlane's accessibilityIdentifier
        // overrides descendants' identifiers, so match on the label.
        let planLabel = app.otherElements.matching(
            NSPredicate(format: "label BEGINSWITH 'Completed' AND label CONTAINS 'of planned'")
        ).firstMatch
        if !planLabel.waitForExistence(timeout: 5) {
            app.swipeUp()
        }
        XCTAssertTrue(
            planLabel.waitForExistence(timeout: UITimeout.standard),
            "Completed exercise card should show the planned distance label"
        )
    }

    @MainActor
    func testTapCompletedCardOpensEditWorkoutSheet() {
        let app = launchApp()

        // Any completed card's PLAN label carries the "Completed X of
        // planned Y" accessibility label; tapping it propagates to the
        // card's tap gesture, which opens the unified workout editor.
        let planLabel = app.otherElements.matching(
            NSPredicate(format: "label BEGINSWITH 'Completed' AND label CONTAINS 'of planned'")
        ).firstMatch
        if !planLabel.waitForExistence(timeout: 5) {
            app.swipeUp()
        }
        XCTAssertTrue(planLabel.waitForExistence(timeout: UITimeout.standard), "A completed card should exist")
        planLabel.tap()

        let navTitle = app.navigationBars["Edit Workout"]
        XCTAssertTrue(navTitle.waitForExistence(timeout: UITimeout.standard), "Unified Edit Workout sheet should appear")
        XCTAssertTrue(
            app.textFields["workoutForm.plannedDistanceField"].waitForExistence(timeout: UITimeout.standard),
            "Planned Target distance field should be present"
        )
        app.buttons["Cancel"].tap()
    }

    @MainActor
    func testTapPlannedCardOpensEditPlanSheet() {
        let app = launchApp()

        // "Test Concrete Run" is seeded tomorrow with no recorded workout,
        // so tapping its card opens the plan editor.
        let cardText = app.staticTexts["Test Concrete Run"]
        if !cardText.waitForExistence(timeout: 5) {
            app.swipeUp()
        }
        if cardText.waitForExistence(timeout: 3) {
            cardText.tap()

            let navTitle = app.navigationBars["Edit Exercise"]
            XCTAssertTrue(navTitle.waitForExistence(timeout: UITimeout.standard), "Edit Exercise sheet should appear")
            app.buttons["Cancel"].tap()
        }
    }

    @MainActor
    func testScheduleButtonOpensScheduleExerciseSheet() {
        let app = launchApp()

        let scheduleButton = app.buttons[todayScheduleID()]
        if scheduleButton.waitForExistence(timeout: 5) {
            scheduleButton.tap()

            // The "Schedule Exercise" sheet should appear
            let navTitle = app.navigationBars["Schedule Exercise"]
            XCTAssertTrue(navTitle.waitForExistence(timeout: UITimeout.standard), "Schedule Exercise sheet should appear")
        }
    }
}
