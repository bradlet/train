//
//  PlacementDismissalsTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - PlacementDismissals Tests

struct PlacementDismissalsTests {

    private let thursday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 12))!

    @Test func aDismissalLastsTheWeek() {
        let raw = PlacementDismissals.dismiss(day: 2, in: "", now: thursday, firstWeekday: 2)
        #expect(PlacementDismissals.isDismissed(day: 2, in: raw, now: thursday, firstWeekday: 2))
        #expect(!PlacementDismissals.isDismissed(day: 3, in: raw, now: thursday, firstWeekday: 2))
        let nextWeek = Calendar.current.date(byAdding: .day, value: 7, to: thursday)!
        #expect(!PlacementDismissals.isDismissed(day: 2, in: raw, now: nextWeek, firstWeekday: 2))
    }

    @Test func oldWeeksAreDroppedAndRepeatsIgnored() {
        let lastWeek = Calendar.current.date(byAdding: .day, value: -7, to: thursday)!
        var raw = PlacementDismissals.dismiss(day: 1, in: "", now: lastWeek, firstWeekday: 2)
        raw = PlacementDismissals.dismiss(day: 2, in: raw, now: thursday, firstWeekday: 2)
        raw = PlacementDismissals.dismiss(day: 2, in: raw, now: thursday, firstWeekday: 2)
        #expect(raw.split(separator: ",").count == 1)
    }
}
