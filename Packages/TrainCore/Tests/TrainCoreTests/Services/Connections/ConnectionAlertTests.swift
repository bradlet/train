//
//  ConnectionAlertTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Connection alert (Home banner)

struct ConnectionAlertTests {

    @Test func noAlertWhenNothingNeedsAttention() {
        #expect(ConnectionAlert.current([(.googleSheets, .connected(lastSync: nil)), (.csvFile, .syncing)], dismissedKey: "") == nil)
    }

    @Test func firstPausedTargetIsShown() {
        let alert = ConnectionAlert.current(
            [(.googleSheets, .needsAttention(reason: "Signed out", action: .signIn)),
             (.csvFile, .needsAttention(reason: "Gone", action: .chooseFolder))],
            dismissedKey: ""
        )
        #expect(alert?.id == .googleSheets)
        #expect(alert?.message == "Google Sheets sync paused: Signed out")
        #expect(alert?.actionTitle == "Sign In")
        #expect(alert?.key == "googleSheets|Signed out")
    }

    @Test func dismissedAlertGivesWayToTheNextUntilTheReasonChanges() {
        let statuses: [(id: ConnectionID, status: ConnectionStatus)] = [
            (.googleSheets, .needsAttention(reason: "Signed out", action: .signIn)),
            (.csvFile, .needsAttention(reason: "Gone", action: .chooseFolder))
        ]
        let next = ConnectionAlert.current(statuses, dismissedKey: "googleSheets|Signed out")
        #expect(next?.id == .csvFile)
        #expect(next?.actionTitle == "Choose Folder")
        let changed = ConnectionAlert.current(
            [(.googleSheets, .needsAttention(reason: "Quota", action: .retry))],
            dismissedKey: "googleSheets|Signed out"
        )
        #expect(changed?.actionTitle == "Retry", "a new reason shows again")
    }
}
