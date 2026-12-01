//
//  AppConfigurationSheetsSyncDefaultsTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - AppConfiguration Sheets Sync Defaults

struct AppConfigurationSheetsSyncDefaultsTests {

    @Test func defaultsHaveSyncDisabledAndEmptyID() {
        let config = AppConfiguration()
        #expect(config.googleSheetsSyncEnabled == false)
        #expect(config.googleSheetsSpreadsheetID == "")
    }

    @Test func explicitInitPreservesValues() {
        let config = AppConfiguration(
            useMetricUnits: true,
            googleSheetsSyncEnabled: true,
            googleSheetsSpreadsheetID: "abc-123"
        )
        #expect(config.useMetricUnits == true)
        #expect(config.googleSheetsSyncEnabled == true)
        #expect(config.googleSheetsSpreadsheetID == "abc-123")
    }
}
