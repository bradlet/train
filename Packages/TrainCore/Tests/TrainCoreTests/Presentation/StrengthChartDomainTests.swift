//
//  StrengthChartDomainTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - StrengthChartDomain Tests

struct StrengthChartDomainTests {

    private let now = Date(timeIntervalSince1970: 1_780_000_000)
    private func daysAgo(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }

    @Test func aLoneSessionGetsAFortnightEndingToday() {
        let domain = StrengthChartDomain.xDomain(dates: [daysAgo(7)], since: nil, now: now)
        #expect(domain.lowerBound < daysAgo(14))
        #expect(domain.upperBound > now)
        #expect(domain.contains(daysAgo(7)))
    }

    @Test func noDatesStillGiveARange() {
        let domain = StrengthChartDomain.xDomain(dates: [], since: nil, now: now)
        #expect(domain.upperBound.timeIntervalSince(domain.lowerBound) >= StrengthChartDomain.minimumSpan)
    }

    @Test func aWindowStartsAtItsSinceDate() {
        let since = daysAgo(28)
        let domain = StrengthChartDomain.xDomain(dates: [daysAgo(3)], since: since, now: now)
        #expect(domain.lowerBound <= since)
        #expect(domain.lowerBound > daysAgo(31))
    }

    @Test func longHistorySpansFirstSessionToToday() {
        let domain = StrengthChartDomain.xDomain(dates: [daysAgo(200), daysAgo(10)], since: nil, now: now)
        #expect(domain.lowerBound < daysAgo(200))
        #expect(domain.lowerBound > daysAgo(220))
        #expect(domain.upperBound >= now)
    }

    @Test func aSingleValueIsPaddedByAStep() {
        let domain = StrengthChartDomain.yDomain(values: [135], step: 5)
        #expect(domain == 130...140)
    }

    @Test func aSpreadIsPaddedByFifteenPercentAndNeverBelowZero() {
        let domain = StrengthChartDomain.yDomain(values: [100, 200], step: 5)
        #expect(domain == 85...215)
        #expect(StrengthChartDomain.yDomain(values: [2], step: 5).lowerBound == 0)
        #expect(StrengthChartDomain.yDomain(values: [], step: 5) == 0...5)
    }

    @Test func unitCaptions() {
        #expect(StrengthChartDomain.unitCaption(metric: .weight, measurement: .max, useMetricUnits: false) == "lb · Max")
        #expect(StrengthChartDomain.unitCaption(metric: .weight, measurement: nil, useMetricUnits: true) == "kg")
        #expect(StrengthChartDomain.unitCaption(metric: .time, measurement: nil, useMetricUnits: false) == "min:sec")
        #expect(StrengthChartDomain.unitCaption(metric: .reps, measurement: .average, useMetricUnits: false) == "reps · Average")
    }

    @Test func axisLabels() {
        #expect(LiftMetric.time.axisLabel(90) == "1:30")
        #expect(LiftMetric.reps.axisLabel(12.4) == "12")
        #expect(LiftMetric.weight.axisLabel(135) == "135")
        #expect(LiftMetric.weight.axisLabel(62.5) == "62.5")
    }
}
