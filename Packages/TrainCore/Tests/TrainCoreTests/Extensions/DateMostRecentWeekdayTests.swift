//
//  DateMostRecentWeekdayTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - Date mostRecent Tests

struct DateMostRecentWeekdayTests {

    /// Thursday 2026-11-26.
    private let thursday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 15))!

    @Test func todayWhenTheWeekdayMatches() {
        #expect(thursday.mostRecent(weekdayIndex: 4) == thursday.startOfDay)
    }

    @Test func earlierThisWeek() {
        let tuesday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 24))!
        #expect(thursday.mostRecent(weekdayIndex: 2) == tuesday)
    }

    @Test func wrapsBackToLastWeek() {
        let lastFriday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 20))!
        #expect(thursday.mostRecent(weekdayIndex: 5) == lastFriday)
    }
}
