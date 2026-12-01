//
//  StrengthStepperTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Strength Stepper Tests

struct StrengthStepperTests {

    @Test func stepIncrementsPerMetricAndUnit() {
        #expect(LiftMetric.weight.stepIncrement(metric: false) == 5)
        #expect(LiftMetric.weight.stepIncrement(metric: true) == 2.5)
        #expect(LiftMetric.reps.stepIncrement(metric: false) == 1)
        #expect(LiftMetric.time.stepIncrement(metric: true) == 15)
        #expect(LiftMetric.distance.stepIncrement(metric: false) == 10)
        #expect(LiftMetric.distance.stepIncrement(metric: true) == 10)
    }

    @Test func prefillSeedsTheTextFields() {
        let weight = StrengthRecordDraft(metric: .weight, prefill: StrengthPrefill(measurement: .max, value: 185), useMetricUnits: false)
        #expect(weight.valueText == "185")
        #expect(weight.measurement == .max)
        let time = StrengthRecordDraft(metric: .time, prefill: StrengthPrefill(measurement: .average, value: 95), useMetricUnits: false)
        #expect(time.minutesText == "1")
        #expect(time.secondsText == "35")
        let blank = StrengthRecordDraft(metric: .reps, prefill: .empty, useMetricUnits: false)
        #expect(blank.valueText.isEmpty)
    }

    @Test func kilogramPrefillRoundsToOneDecimal() {
        let draft = StrengthRecordDraft(metric: .weight, prefill: StrengthPrefill(measurement: .average, value: 185), useMetricUnits: true)
        #expect(draft.valueText == "83.9")
    }

    @Test func nudgeStepsWeightInDisplayUnits() {
        var lb = StrengthRecordDraft(metric: .weight)
        lb.valueText = "185"
        lb.nudge(by: 1, useMetricUnits: false)
        #expect(lb.valueText == "190")
        lb.nudge(by: -2, useMetricUnits: false)
        #expect(lb.valueText == "180")

        var kg = StrengthRecordDraft(metric: .weight)
        kg.valueText = "80"
        kg.nudge(by: 1, useMetricUnits: true)
        #expect(kg.valueText == "82.5")
    }

    @Test func nudgeFromBlankStartsAtOneStepAndNeverDropsBelowIt() {
        var reps = StrengthRecordDraft(metric: .reps)
        reps.nudge(by: 1, useMetricUnits: false)
        #expect(reps.valueText == "1")
        reps.nudge(by: -5, useMetricUnits: false)
        #expect(reps.valueText == "1")

        var weight = StrengthRecordDraft(metric: .weight)
        weight.nudge(by: -1, useMetricUnits: false)
        #expect(weight.valueText == "5")
    }

    @Test func nudgeRollsTimeOverMinutes() {
        var draft = StrengthRecordDraft(metric: .time)
        draft.secondsText = "50"
        draft.nudge(by: 1, useMetricUnits: false)
        #expect(draft.minutesText == "1")
        #expect(draft.secondsText == "5")
    }

    @Test func nudgeStepsDistanceInYardsOrMetres() {
        var draft = StrengthRecordDraft(metric: .distance)
        draft.valueText = "40"
        draft.nudge(by: 1, useMetricUnits: true)
        #expect(draft.valueText == "50")
        #expect(draft.entry(useMetricUnits: true) != .invalid)
    }
}
