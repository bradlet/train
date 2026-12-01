//
//  ChartBucketingTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - ChartBucketing Tests

struct ChartBucketingTests {

    private let calendar = Calendar.current

    /// Midnight on a date.
    private func day(_ year: Int, _ month: Int, _ dayOfMonth: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: dayOfMonth))!
    }

    /// Consecutive weekly points from a Monday, with the given values.
    private func weeks(from start: Date, _ values: [Double?]) -> [WeeklyMetricPoint] {
        values.enumerated().map { index, value in
            WeeklyMetricPoint(weekStart: calendar.date(byAdding: .day, value: index * 7, to: start)!, value: value)
        }
    }

    @Test func weeklyBucketsAreUnchanged() {
        let points = weeks(from: day(2026, 11, 2), [1, nil, 3])
        #expect(ChartBucketing.bucket(points, size: .week, firstWeekday: 2) == points)
    }

    @Test func twoWeekBucketsAverageTheirWeeks() {
        let points = weeks(from: day(2026, 1, 5), [10, 20, 30, 50, 6, 8])
        let buckets = ChartBucketing.bucket(points, size: .twoWeeks, firstWeekday: 2)
        let values = buckets.compactMap(\.value)
        #expect(values.reduce(0, +) > 0)
        // Every bucket holds one or two weeks, and the weekly total is kept
        // as an average: summing bucket × weeks gives the original total.
        let weeksPerBucket = buckets.indices.map { index -> Int in
            let start = buckets[index].weekStart
            let end = index + 1 < buckets.count ? buckets[index + 1].weekStart : .distantFuture
            return points.filter { $0.weekStart >= start && $0.weekStart < end }.count
        }
        #expect(weeksPerBucket.allSatisfy { $0 == 1 || $0 == 2 })
        #expect(weeksPerBucket.dropFirst().dropLast().allSatisfy { $0 == 2 }, "only the ends may be partial")
        let total = zip(buckets, weeksPerBucket).reduce(0.0) { $0 + ($1.0.value ?? 0) * Double($1.1) }
        #expect(total == 124)
    }

    @Test func twoWeekBucketsAreStableAsWeeksPass() {
        let points = weeks(from: day(2026, 1, 5), Array(repeating: 1, count: 10))
        let shifted = Array(points.dropFirst())
        let a = Set(ChartBucketing.bucket(points, size: .twoWeeks, firstWeekday: 2).map(\.weekStart))
        let b = Set(ChartBucketing.bucket(shifted, size: .twoWeeks, firstWeekday: 2).map(\.weekStart))
        // Dropping the oldest week only changes the first bucket's start.
        #expect(a.subtracting(b).count <= 1)
        #expect(b.subtracting(a).count <= 1)
    }

    @Test func monthBucketsHoldFourOrFiveWeeks() {
        // Mondays from Jun 1 2026: June has 5 Mondays (1, 8, 15, 22, 29),
        // July 4 (6, 13, 20, 27).
        let points = weeks(from: day(2026, 6, 1), [5, 5, 5, 5, 10, 4, 4, 4, 4])
        let buckets = ChartBucketing.bucket(points, size: .month, firstWeekday: 2)
        #expect(buckets.count == 2)
        #expect(buckets[0].weekStart == day(2026, 6, 1))
        #expect(buckets[0].value == 6, "(5×4 + 10) / 5 weeks")
        #expect(buckets[1].weekStart == day(2026, 7, 6))
        #expect(buckets[1].value == 4)
    }

    @Test func aRangeStartingMidMonthMakesAPartialFirstBucket() {
        let points = weeks(from: day(2026, 6, 22), [3, 9, 2, 2, 2, 2])
        let buckets = ChartBucketing.bucket(points, size: .month, firstWeekday: 2)
        #expect(buckets.first?.weekStart == day(2026, 6, 22))
        #expect(buckets.first?.value == 6, "June holds just its last two weeks")
    }

    @Test func emptyBucketsAreGapsNeverZero() {
        let points = weeks(from: day(2026, 6, 1), [nil, nil, nil, nil, nil, 4, nil, 2, nil])
        let buckets = ChartBucketing.bucket(points, size: .month, firstWeekday: 2)
        #expect(buckets[0].value == nil)
        #expect(buckets[1].value == 3, "nil weeks don't drag the average down")
    }

    @Test func emptyInputIsEmpty() {
        #expect(ChartBucketing.bucket([], size: .month, firstWeekday: 1).isEmpty)
        #expect(ChartBucketing.bucket([], size: .twoWeeks, firstWeekday: 1).isEmpty)
    }

    @Test func weekStartSettingMovesMonthMembership() {
        // The week of Sun May 31 2026: Sunday-start puts it in May,
        // Monday-start's week (Jun 1) in June.
        let sundayWeeks = weeks(from: day(2026, 5, 31), [7, 1])
        let mondayWeeks = weeks(from: day(2026, 6, 1), [7, 1])
        #expect(ChartBucketing.bucket(sundayWeeks, size: .month, firstWeekday: 1).count == 2)
        #expect(ChartBucketing.bucket(mondayWeeks, size: .month, firstWeekday: 2).count == 1)
    }
}
