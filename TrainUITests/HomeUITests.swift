//
//  HomeUITests.swift
//  TrainUITests
//
//  Functional UI tests for the Home tab: today's training, quick record, and
//  the coach conversation.
//
//  These tests launch with `-uiTestSeed`, which forces an in-memory container
//  (no CloudKit), seeds deterministic fixtures (see `UITestFixtures.swift`),
//  and injects `StubAICoachService` so the chat never downloads a real model.
//  The stub's trigger phrases drive each branch: "record" yields a workout
//  proposal, "change my plan" a schedule-change proposal, "garble" a rejected
//  tool call.


import XCTest

final class HomeUITests: XCTestCase {

    // MARK: - Lifecycle

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Helpers

    /// Launches the app with the UI test seed. Home is the first tab, so it is
    /// already showing.
    @MainActor
    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-uiTestSeed")
        app.launch()
        return app
    }

    /// Opens the coach conversation from the Home entry card.
    @MainActor
    private func openChat(in app: XCUIApplication) {
        let card = app.buttons["home.coachCard"]
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard), "coach card should exist")
        card.tap()
        XCTAssertTrue(
            app.textFields["coach.chat.input"].waitForExistence(timeout: UITimeout.standard),
            "composer should appear"
        )
    }

    /// Sends a message through the composer.
    @MainActor
    private func send(_ text: String, in app: XCUIApplication) {
        let input = app.textFields["coach.chat.input"]
        input.tap()
        input.typeText(text)
        let send = app.buttons["coach.chat.send"]
        XCTAssertTrue(send.waitForExistence(timeout: UITimeout.standard), "send button should exist")
        send.tap()
    }

    // MARK: - Landing

    @MainActor
    func testHomeIsTheLandingTab() throws {
        let app = launchApp()
        XCTAssertTrue(
            app.staticTexts["home.todayHeader"].waitForExistence(timeout: UITimeout.standard),
            "Home should be showing on launch without tapping a tab"
        )
        XCTAssertTrue(app.tabBars.buttons["Home"].isSelected, "Home tab should be selected")
    }

    @MainActor
    func testHomeTabCoexistsWithCardioAndStrength() throws {
        let app = launchApp()
        let tabs = app.tabBars.buttons
        for label in ["Home", "Cardio", "Strength"] {
            XCTAssertTrue(
                tabs[label].waitForExistence(timeout: UITimeout.standard),
                "\(label) tab should exist"
            )
        }
        XCTAssertEqual(tabs.count, 3, "History folded into Cardio → Progress (#12)")
    }

    @MainActor
    func testAskCoachToolbarButtonIsGoneFromTraining() throws {
        let app = launchApp()
        app.tabBars.buttons["Cardio"].tap()
        XCTAssertTrue(
            app.segmentedControls["cardio.segment"].waitForExistence(timeout: UITimeout.standard),
            "Cardio tab should load"
        )
        // The one-shot entry point was retired in favor of the Home chat.
        XCTAssertFalse(
            app.buttons["Ask Coach"].exists,
            "Ask Coach should no longer be on the Training tab"
        )
    }

    // MARK: - Today's training

    @MainActor
    func testTodaysSeededWorkoutAppears() throws {
        let app = launchApp()
        // UITestFixtures seeds "Test Workout 1" dated today.
        XCTAssertTrue(
            app.staticTexts["Test Workout 1"].waitForExistence(timeout: UITimeout.standard),
            "today's seeded workout should appear in the Today section"
        )
    }

    @MainActor
    func testTodaysStrengthLaneAppears() throws {
        let app = launchApp()
        XCTAssertTrue(
            app.buttons["home.strengthRow.Test Lift 1"].waitForExistence(timeout: UITimeout.standard),
            "today's strength lane should appear"
        )
        XCTAssertTrue(app.buttons["home.strengthRow.Test Lift 2"].exists)
    }

    @MainActor
    func testOffloadedLiftIsNotShown() throws {
        let app = launchApp()
        XCTAssertTrue(
            app.buttons["home.strengthRow.Test Lift 1"].waitForExistence(timeout: UITimeout.standard),
            "the lane should render before asserting an absence"
        )
        // Offloaded work is deliberately out of the week's plan.
        XCTAssertFalse(
            app.buttons["home.strengthRow.Test Offloaded Lift"].exists,
            "offloaded lifts should not appear on Home"
        )
    }

    // MARK: - Quick record

    @MainActor
    func testQuickRecordOpensTheWorkoutSheet() throws {
        let app = launchApp()
        let logWorkout = app.buttons["home.logWorkout"]
        XCTAssertTrue(logWorkout.waitForExistence(timeout: UITimeout.standard), "Log Workout should exist")
        logWorkout.tap()

        XCTAssertTrue(
            app.navigationBars["Record Workout"].waitForExistence(timeout: UITimeout.standard),
            "the record sheet should open"
        )
        app.buttons["Cancel"].tap()
    }

    /// With several lifts in today's lane, Log Lift opens the whole-day
    /// sheet (#14): each row is prefilled from its lift's last session, and
    /// Save records only the ticked rows.
    @MainActor
    func testLogLiftLogsTheWholeDay() throws {
        let app = launchApp()
        let logLift = app.buttons["home.logLift"]
        XCTAssertTrue(logLift.waitForExistence(timeout: UITimeout.standard), "Log Lift should exist")
        logLift.tap()

        let save = app.buttons["logDay.save"]
        XCTAssertTrue(save.waitForExistence(timeout: UITimeout.standard), "the whole-day sheet should open")
        XCTAssertFalse(save.isEnabled, "nothing is ticked yet")

        // Test Lift 1 has a seeded 135 lb record, so its row is prefilled.
        XCTAssertEqual(app.textFields["logDay.0.valueField"].value as? String, "135")

        app.buttons["logDay.tick.0"].tap()
        app.buttons["logDay.0.increment"].tap()
        app.buttons["logDay.tick.1"].tap()
        XCTAssertTrue(save.isEnabled)
        save.tap()

        // 140 beats the seeded 135 for Test Lift 1 (#15).
        XCTAssertTrue(
            app.descendants(matching: .any)["newBestBanner"].firstMatch.waitForExistence(timeout: UITimeout.standard),
            "a new best should be announced"
        )
        // Both rows are ticked for this week on Home.
        XCTAssertTrue(app.descendants(matching: .any)["home.strengthWeekCheck.Test Lift 1"].waitForExistence(timeout: UITimeout.standard))
        XCTAssertTrue(app.descendants(matching: .any)["home.strengthWeekCheck.Test Lift 2"].exists)

        // Both cards now show today's records on the board, with a ✓.
        app.tabBars.buttons["Strength"].tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["strengthCard.weekCheck.Test Lift 1"].waitForExistence(timeout: UITimeout.standard),
            "the card recorded this week shows a check"
        )
        XCTAssertTrue(
            app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH '140 lb'")).firstMatch
                .waitForExistence(timeout: UITimeout.standard),
            "the nudged value was recorded for Test Lift 1"
        )
        XCTAssertTrue(
            app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Done'")).firstMatch.exists,
            "the blank row was recorded as done for Test Lift 2"
        )
    }

    /// An unrecorded card from yesterday's lane is still to do this week
    /// (#15): recording it from Home logs it against that card, which drops
    /// it from the list and ticks it on the board.
    @MainActor
    func testMissedLiftCarriesOverUntilRecorded() throws {
        // The fixture uses the default Monday week start; on a Monday,
        // yesterday's lane belongs to last week, so nothing carries over.
        try XCTSkipIf(Calendar.current.component(.weekday, from: Date()) == 2, "yesterday is last week on a Monday")
        let app = launchApp()
        let row = app.buttons["home.carryoverRow.Test Missed Lift"]
        XCTAssertTrue(row.waitForExistence(timeout: UITimeout.standard), "yesterday's unrecorded lift should carry over")
        XCTAssertTrue(app.staticTexts["home.carryoverHeader"].exists)
        XCTAssertFalse(app.buttons["home.carryoverRow.Test Other Day Lift"].exists, "later days don't carry over")

        row.tap()
        let save = app.buttons["recordStrength.save"]
        XCTAssertTrue(save.waitForExistence(timeout: UITimeout.standard), "the record sheet should open")
        save.tap() // blank: logged as done

        XCTAssertTrue(row.waitForNonExistence(timeout: UITimeout.standard), "a recorded lift is no longer still to do")
        XCTAssertFalse(app.staticTexts["home.carryoverHeader"].exists)

        app.tabBars.buttons["Strength"].tap()
        let yesterday = (Calendar.current.component(.weekday, from: Date()) + 5) % 7
        app.buttons["strength.dayChip.\(yesterday)"].tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["strengthCard.weekCheck.Test Missed Lift"].waitForExistence(timeout: UITimeout.standard),
            "the missed card is ticked for this week"
        )
    }

    // MARK: - Log lifts as planned (#26)

    /// One tap logs today's lifts, strength only: the button sits in the
    /// strength section, the toast reports the count, and Undo removes
    /// exactly those records while the cardio card stays as it was.
    @MainActor
    func testLogLiftsAsPlannedThenUndo() throws {
        let app = launchApp()
        let section = app.otherElements["home.strengthSection"]
        XCTAssertTrue(section.waitForExistence(timeout: UITimeout.standard), "the strength header should show")
        let button = section.buttons["home.logAsPlanned"]
        XCTAssertTrue(button.exists, "the as-planned button lives in the strength section")
        XCTAssertTrue(app.staticTexts["Test Workout 1"].exists)

        button.tap()
        let message = app.staticTexts["plannedLog.message"]
        XCTAssertTrue(message.waitForExistence(timeout: UITimeout.standard), "a toast should confirm the log")
        XCTAssertEqual(message.label, "Logged 2 lifts")
        XCTAssertTrue(app.descendants(matching: .any)["home.strengthWeekCheck.Test Lift 1"].waitForExistence(timeout: UITimeout.standard))
        XCTAssertFalse(app.buttons["home.logAsPlanned"].exists, "nothing is left to log today")
        XCTAssertTrue(app.staticTexts["Test Workout 1"].exists, "cardio is untouched")

        app.buttons["plannedLog.undo"].tap()
        XCTAssertTrue(app.buttons["home.logAsPlanned"].waitForExistence(timeout: UITimeout.standard), "undo brings the button back")
        XCTAssertFalse(app.descendants(matching: .any)["home.strengthWeekCheck.Test Lift 1"].exists, "undo removes the records")
        XCTAssertTrue(app.staticTexts["Test Workout 1"].exists, "cardio is untouched")
    }

    /// Adjust swaps the one-tap log for the whole-day sheet, pre-ticked
    /// with the same values.
    @MainActor
    func testAdjustOpensTheDaySheetPreTicked() throws {
        let app = launchApp()
        let button = app.buttons["home.logAsPlanned"]
        XCTAssertTrue(button.waitForExistence(timeout: UITimeout.standard))
        button.tap()
        let adjust = app.buttons["plannedLog.adjust"]
        XCTAssertTrue(adjust.waitForExistence(timeout: UITimeout.standard))
        adjust.tap()

        let save = app.buttons["logDay.save"]
        XCTAssertTrue(save.waitForExistence(timeout: UITimeout.standard), "the whole-day sheet should open")
        XCTAssertTrue(save.isEnabled, "rows open ticked")
        XCTAssertFalse(app.buttons["logDay.tickAll"].exists, "everything is already ticked")
        XCTAssertEqual(app.textFields["logDay.0.valueField"].value as? String, "135", "same value as the tap")
        app.buttons["logDay.0.increment"].tap()
        save.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["home.strengthWeekCheck.Test Lift 1"].waitForExistence(timeout: UITimeout.standard),
            "the adjusted log is saved"
        )
        XCTAssertTrue(app.descendants(matching: .any)["newBestBanner"].firstMatch.exists, "140 beats 135")
    }

    /// The board's lane button logs today's lane as planned.
    @MainActor
    func testBoardDoneAsPlanned() throws {
        let app = launchApp()
        app.tabBars.buttons["Strength"].tap()
        let today = Calendar.current.component(.weekday, from: Date()) - 1
        let button = app.buttons["strengthDayColumn.logAsPlanned.\(today)"]
        XCTAssertTrue(button.waitForExistence(timeout: UITimeout.standard), "today's lane offers Done as planned")
        XCTAssertFalse(
            app.buttons["strengthDayColumn.logAsPlanned.\((today + 1) % 7)"].exists,
            "a day still to come has no button"
        )
        button.tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["strengthCard.weekCheck.Test Lift 2"].waitForExistence(timeout: UITimeout.standard),
            "the lane's cards are ticked"
        )
        XCTAssertFalse(button.exists, "nothing left to log in the lane")
    }

    // MARK: - Coach chat

    @MainActor
    func testChatShowsSuggestedPromptsWhenEmpty() throws {
        let app = launchApp()
        openChat(in: app)
        XCTAssertTrue(
            app.buttons["What should change about my upcoming plan?"].waitForExistence(timeout: UITimeout.standard),
            "the retired sheet's question should survive as a suggestion"
        )
    }

    @MainActor
    func testSendingRendersUserThenCoachBubble() throws {
        let app = launchApp()
        openChat(in: app)
        send("How am I doing?", in: app)

        let userBubble = app.otherElements["coach.chat.bubble.user"]
        XCTAssertTrue(
            userBubble.waitForExistence(timeout: UITimeout.standard),
            "the athlete's message should appear"
        )
        let coachBubble = app.otherElements["coach.chat.bubble.coach"]
        XCTAssertTrue(
            coachBubble.waitForExistence(timeout: UITimeout.standard),
            "the coach's streamed reply should appear"
        )
    }

    @MainActor
    func testSuggestedPromptSendsImmediately() throws {
        let app = launchApp()
        openChat(in: app)
        app.buttons["How did last week go?"].tap()

        XCTAssertTrue(
            app.otherElements["coach.chat.bubble.coach"].waitForExistence(timeout: UITimeout.standard),
            "tapping a suggestion should send it"
        )
    }

    @MainActor
    func testWorkoutProposalRendersAcceptAndDismiss() throws {
        let app = launchApp()
        openChat(in: app)
        // "record" is the stub's record_workout trigger.
        send("Please record my run", in: app)

        XCTAssertTrue(
            app.otherElements["coach.chat.proposal"].waitForExistence(timeout: UITimeout.standard),
            "a workout proposal card should appear"
        )
        XCTAssertTrue(app.buttons["coach.chat.accept"].exists)
        XCTAssertTrue(app.buttons["coach.chat.dismiss"].exists)
    }

    @MainActor
    func testAcceptingAWorkoutProposalOpensTheRecordSheet() throws {
        let app = launchApp()
        openChat(in: app)
        send("Please record my run", in: app)

        let accept = app.buttons["coach.chat.accept"]
        XCTAssertTrue(accept.waitForExistence(timeout: UITimeout.standard), "Accept should appear")
        accept.tap()

        // A proposal is never written straight through — it opens the form.
        XCTAssertTrue(
            app.navigationBars["Record Workout"].waitForExistence(timeout: UITimeout.standard),
            "accepting should open the record sheet for confirmation"
        )
    }

    @MainActor
    func testDismissingAProposalRemovesTheCard() throws {
        let app = launchApp()
        openChat(in: app)
        send("Please record my run", in: app)

        let dismiss = app.buttons["coach.chat.dismiss"]
        XCTAssertTrue(dismiss.waitForExistence(timeout: UITimeout.standard), "Dismiss should appear")
        dismiss.tap()

        XCTAssertFalse(
            app.otherElements["coach.chat.proposal"].exists,
            "the proposal card should be gone"
        )
    }

    @MainActor
    func testScheduleChangeProposalRenders() throws {
        let app = launchApp()
        openChat(in: app)
        // "change my plan" is the stub's suggest_schedule_change trigger.
        send("Can you change my plan?", in: app)

        XCTAssertTrue(
            app.otherElements["coach.chat.proposal"].waitForExistence(timeout: UITimeout.standard),
            "a schedule-change proposal card should appear"
        )
    }

    @MainActor
    func testRejectedToolCallIsSurfaced() throws {
        let app = launchApp()
        openChat(in: app)
        // "garble" is the stub's rejected-tool-call trigger.
        send("Please garble this", in: app)

        let coachBubble = app.otherElements["coach.chat.bubble.coach"]
        XCTAssertTrue(
            coachBubble.waitForExistence(timeout: UITimeout.standard),
            "a rejection should be reported, not swallowed into silence"
        )
    }

    @MainActor
    func testClearEmptiesTheTranscript() throws {
        let app = launchApp()
        openChat(in: app)
        send("How am I doing?", in: app)
        XCTAssertTrue(
            app.otherElements["coach.chat.bubble.coach"].waitForExistence(timeout: UITimeout.standard),
            "wait for the reply before clearing"
        )

        let clear = app.buttons["coach.chat.clear"]
        XCTAssertTrue(clear.waitForExistence(timeout: UITimeout.standard), "Clear should appear")
        clear.tap()

        XCTAssertFalse(
            app.otherElements["coach.chat.bubble.user"].exists,
            "the transcript should be empty"
        )
        XCTAssertTrue(
            app.buttons["What should change about my upcoming plan?"].exists,
            "suggestions return on an empty transcript"
        )
    }

    @MainActor
    func testConversationSurvivesLeavingAndReturning() throws {
        let app = launchApp()
        openChat(in: app)
        send("How am I doing?", in: app)
        XCTAssertTrue(
            app.otherElements["coach.chat.bubble.coach"].waitForExistence(timeout: UITimeout.standard),
            "wait for the reply"
        )

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(
            app.staticTexts["home.todayHeader"].waitForExistence(timeout: UITimeout.standard),
            "should be back on Home"
        )
        openChat(in: app)

        // The store is app-scope, so popping and pushing keeps the transcript.
        XCTAssertTrue(
            app.otherElements["coach.chat.bubble.user"].waitForExistence(timeout: UITimeout.standard),
            "the conversation should still be there"
        )
    }

    // MARK: - Voice entry

    @MainActor
    func testVoiceButtonOpensChatWithDictatedDraft() throws {
        let app = launchApp()
        let mic = app.buttons["home.coachVoiceButton"]
        XCTAssertTrue(mic.waitForExistence(timeout: UITimeout.standard), "voice button should exist")

        // Home checks availability on appear; the mic lights up once the stub
        // coach reports its weights cached.
        let micEnabled = expectation(description: "voice button becomes enabled")
        DispatchQueue.global().async {
            let deadline = Date().addingTimeInterval(5)
            while Date() < deadline {
                if mic.isEnabled { micEnabled.fulfill(); return }
                Thread.sleep(forTimeInterval: 0.2)
            }
        }
        wait(for: [micEnabled], timeout: 8)
        mic.tap()

        let input = app.textFields["coach.chat.input"]
        XCTAssertTrue(input.waitForExistence(timeout: UITimeout.standard), "composer should appear")

        // The stub speech service's canned transcript, duplicated as a literal
        // here the way the stub coach's trigger phrases are.
        let dictated = "How should I adjust my training this week?"
        let preloaded = expectation(description: "dictated text preloads the composer")
        DispatchQueue.global().async {
            let deadline = Date().addingTimeInterval(8)
            while Date() < deadline {
                if let value = input.value as? String, value == dictated {
                    preloaded.fulfill()
                    return
                }
                Thread.sleep(forTimeInterval: 0.2)
            }
        }
        wait(for: [preloaded], timeout: 10)

        // The dictated draft sends like any typed one.
        let send = app.buttons["coach.chat.send"]
        let sendEnabled = expectation(description: "send becomes enabled")
        DispatchQueue.global().async {
            let deadline = Date().addingTimeInterval(8)
            while Date() < deadline {
                if send.isEnabled { sendEnabled.fulfill(); return }
                Thread.sleep(forTimeInterval: 0.2)
            }
        }
        wait(for: [sendEnabled], timeout: 10)
        send.tap()
        XCTAssertTrue(
            app.otherElements["coach.chat.bubble.user"].waitForExistence(timeout: UITimeout.standard),
            "the dictated message should land in the transcript"
        )
    }
}

// MARK: - Model gating

extension HomeUITests {

    /// Launches with a coach whose weights are reported missing, so the
    /// pre-download call to action is showing.
    @MainActor
    private func launchWithoutModel() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-uiTestSeed")
        app.launchArguments.append("-uiTestCoachNotDownloaded")
        app.launch()
        return app
    }

    @MainActor
    func testHomeCardAdvertisesTheDownloadWhenModelIsMissing() throws {
        let app = launchWithoutModel()
        let card = app.buttons["home.coachCard"]
        XCTAssertTrue(card.waitForExistence(timeout: UITimeout.standard), "coach card should exist")
        XCTAssertTrue(
            card.label.contains("download") || card.label.contains("Download"),
            "the card should read as a call to action, got: \(card.label)"
        )
    }

    @MainActor
    func testVoiceButtonIsGreyedOutWithDownloadCTAWhenModelIsMissing() throws {
        let app = launchWithoutModel()
        let mic = app.buttons["home.coachVoiceButton"]
        XCTAssertTrue(mic.waitForExistence(timeout: UITimeout.standard), "voice button should exist")
        XCTAssertFalse(
            mic.isEnabled,
            "voice input must be gated until the model exists"
        )

        // The greyed-out mic's way forward: a slim CTA onto the download prompt.
        let cta = app.buttons["home.coachVoiceDownloadCTA"]
        XCTAssertTrue(cta.waitForExistence(timeout: UITimeout.standard), "the slim CTA should be offered")
        cta.tap()
        XCTAssertTrue(
            app.otherElements["coach.chat.downloadPrompt"].waitForExistence(timeout: UITimeout.standard),
            "the CTA should land on the coach's download call to action"
        )
    }

    @MainActor
    func testChatShowsDownloadCallToActionAndBlocksSending() throws {
        let app = launchWithoutModel()
        app.buttons["home.coachCard"].tap()

        XCTAssertTrue(
            app.otherElements["coach.chat.downloadPrompt"].waitForExistence(timeout: UITimeout.standard),
            "the download call to action should be showing"
        )
        let download = app.buttons["coach.chat.download"]
        XCTAssertTrue(download.exists, "a Download button should be offered")
        XCTAssertTrue(
            download.label.contains("GB"),
            "the button should state the size, got: \(download.label)"
        )

        // Chat is gated: the composer exists but cannot be used.
        let send = app.buttons["coach.chat.send"]
        XCTAssertTrue(send.exists)
        XCTAssertFalse(send.isEnabled, "send must be disabled before download")
        XCTAssertFalse(
            app.textFields["coach.chat.input"].isEnabled,
            "the composer must be disabled before download"
        )
    }

    @MainActor
    func testSuggestionsAreNotTappableBeforeDownload() throws {
        let app = launchWithoutModel()
        app.buttons["home.coachCard"].tap()
        XCTAssertTrue(
            app.otherElements["coach.chat.downloadPrompt"].waitForExistence(timeout: UITimeout.standard),
            "wait for the gated state"
        )
        XCTAssertFalse(
            app.buttons["What should change about my upcoming plan?"].isEnabled,
            "suggestions must be inert until the coach is ready"
        )
    }

    @MainActor
    func testDownloadShowsProgressThenEnablesChat() throws {
        let app = launchWithoutModel()
        app.buttons["home.coachCard"].tap()
        let download = app.buttons["coach.chat.download"]
        XCTAssertTrue(download.waitForExistence(timeout: UITimeout.standard), "Download should be offered")
        download.tap()

        // The progress card appears while bytes are moving.
        XCTAssertTrue(
            app.otherElements["coach.chat.downloadProgress"].waitForExistence(timeout: UITimeout.standard),
            "a progress card should appear during the download"
        )

        // And once finished, chat becomes usable.
        let input = app.textFields["coach.chat.input"]
        let enabled = expectation(description: "composer becomes enabled")
        let start = Date()
        DispatchQueue.global().async {
            while Date().timeIntervalSince(start) < 20 {
                if input.isEnabled { enabled.fulfill(); return }
                Thread.sleep(forTimeInterval: 0.3)
            }
        }
        wait(for: [enabled], timeout: 25)
        XCTAssertFalse(
            app.otherElements["coach.chat.downloadPrompt"].exists,
            "the call to action should be gone once the model is ready"
        )
    }
}

// MARK: - External entry (widget deep link)

extension HomeUITests {

    /// The widget's deep link — duplicated as a literal, like the widget does.
    private static let voiceLink = URL(string: "com.bradlet.train://coach/voice")!

    @MainActor
    func testWidgetLinkDictatesAndSendsWithoutATap() throws {
        let app = launchApp()
        // Start somewhere other than Home: the link must bring Home forward.
        app.tabBars.buttons["Cardio"].tap()
        app.open(Self.voiceLink)

        // The stub hears its canned phrase and then goes quiet, so the pause
        // ends capture and the draft sends itself — no Send tap.
        let userBubble = app.otherElements["coach.chat.bubble.user"]
        XCTAssertTrue(
            userBubble.waitForExistence(timeout: UITimeout.standard),
            "the dictated message should send itself after the pause"
        )
        XCTAssertTrue(
            app.otherElements["coach.chat.bubble.coach"].waitForExistence(timeout: UITimeout.standard),
            "the coach should start replying"
        )
    }

    @MainActor
    func testMessageLinkSendsTheMessage() throws {
        let app = launchApp()
        app.open(URL(string: "com.bradlet.train://coach?message=How%20did%20last%20week%20go%3F")!)
        let userBubble = app.otherElements["coach.chat.bubble.user"]
        XCTAssertTrue(userBubble.waitForExistence(timeout: UITimeout.standard), "the message should send")
        XCTAssertTrue(
            app.staticTexts["How did last week go?"].exists,
            "the bubble should carry the linked text"
        )
    }

    @MainActor
    func testWidgetLinkReplacesAnOpenChat() throws {
        let app = launchApp()
        openChat(in: app)
        app.open(Self.voiceLink)
        XCTAssertTrue(
            app.otherElements["coach.chat.bubble.user"].waitForExistence(timeout: UITimeout.standard),
            "a fresh hands-free chat should open and send, even over an open one"
        )
    }

    @MainActor
    func testWidgetLinkWithoutModelKeepsDraftAndNeverDownloads() throws {
        let app = launchWithoutModel()
        app.open(Self.voiceLink)

        XCTAssertTrue(
            app.otherElements["coach.chat.downloadPrompt"].waitForExistence(timeout: UITimeout.standard),
            "the download call to action should be offered, not started"
        )
        XCTAssertTrue(
            app.staticTexts["coach.chat.pendingAutoSend"].waitForExistence(timeout: UITimeout.standard)
                || app.otherElements["coach.chat.pendingAutoSend"].exists,
            "the finished draft should wait for the coach"
        )
        XCTAssertFalse(
            app.otherElements["coach.chat.bubble.user"].exists,
            "nothing may send before the model exists"
        )
        XCTAssertFalse(
            app.otherElements["coach.chat.downloadProgress"].exists,
            "a deep link must never start the download"
        )
    }
}
