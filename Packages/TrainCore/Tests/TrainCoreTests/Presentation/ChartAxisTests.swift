//
//  ChartAxisTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - ChartAxis Tests

struct ChartAxisTests {

    private let calendar = Calendar.current

    private func weeklyDates(_ count: Int) -> [Date] {
        let start = calendar.date(from: DateComponents(year: 2026, month: 5, day: 25))!
        return (0..<count).map { calendar.date(byAdding: .day, value: $0 * 7, to: start)! }
    }

    @Test func monthlyLabelsNeverRepeatAMonth() {
        // The 6M bug: 26 weeks used to label every week of alternate months.
        let labels = ChartAxis.labelDates(weeklyDates(26), monthly: true)
        let months = labels.map { calendar.component(.month, from: $0) }
        #expect(Set(months).count == months.count)
        #expect(labels.count <= ChartAxis.maxLabels)
        #expect(labels.count >= 3)
    }

    @Test func dayLabelsAreEvenlyThinned() {
        let dates = weeklyDates(13)
        let labels = ChartAxis.labelDates(dates, monthly: false)
        #expect(labels.first == dates.first)
        #expect(labels.count <= ChartAxis.maxLabels)
        #expect(ChartAxis.labelDates(weeklyDates(4), monthly: false).count == 3, "the edge label is dropped")
        #expect(labels.last != dates.last)
        #expect(ChartAxis.labelDates(weeklyDates(2), monthly: false).count == 2, "two labels are always kept")
    }

    @Test func emptyAndZeroBudget() {
        #expect(ChartAxis.labelDates([], monthly: true).isEmpty)
        #expect(ChartAxis.labelDates(weeklyDates(4), monthly: false, maxLabels: 0).isEmpty)
    }
}
