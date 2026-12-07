//
//  StrengthRecordDraftTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - StrengthRecordDraft Tests

struct StrengthRecordDraftTests {

    @Test func blankValueIsDoneAndSavable() {
        for metric in LiftMetric.allCases {
            let draft = StrengthRecordDraft(metric: metric)
            #expect(draft.entry(useMetricUnits: false) == .done)
            #expect(draft.canSave(useMetricUnits: false))
        }
    }

    @Test func doneRecordHasNoValueOrMeasurement() throws {
        var draft = StrengthRecordDraft(metric: .weight)
        draft.measurement = .average
        let record = try #require(draft.makeRecord(liftKey: "k", slotID: nil, useMetricUnits: false))
        #expect(record.value == nil)
        #expect(record.measurement == nil)
    }

    @Test func recordCarriesLiftKeySlotDateMetricAndTrimmedNotes() throws {
        let slot = UUID()
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        var draft = StrengthRecordDraft(metric: .reps, date: date)
        draft.valueText = "12"
        draft.measurement = .firstSet
        draft.notes = "  strict  "
        let record = try #require(draft.makeRecord(liftKey: "push-up", slotID: slot, useMetricUnits: false))
        #expect(record.liftKey == "push-up")
        #expect(record.slotID == slot)
        #expect(record.date == date)
        #expect(record.metric == .reps)
        #expect(record.value == 12)
        #expect(record.measurement == .firstSet)
        #expect(record.notes == "strict")
    }

    @Test func weightConvertsFromKilogramsAndAcceptsCommaDecimals() {
        var draft = StrengthRecordDraft(metric: .weight)
        draft.valueText = "100"
        guard case .value(let pounds) = draft.entry(useMetricUnits: true) else { Issue.record("expected value"); return }
        #expect(abs(pounds - 220.462) < 0.001)
        draft.valueText = "62,5"
        #expect(draft.entry(useMetricUnits: false) == .value(62.5))
    }

    @Test func distanceConvertsYardsAndMetresToMiles() {
        var draft = StrengthRecordDraft(metric: .distance)
        draft.valueText = "1760"
        #expect(draft.entry(useMetricUnits: false) == .value(1))
        draft.valueText = "20"
        guard case .value(let miles) = draft.entry(useMetricUnits: true) else { Issue.record("expected value"); return }
        #expect(abs(miles - 20 / 1609.344) < 0.000001)
    }

    @Test func invalidTextBlocksSaving() {
        var weight = StrengthRecordDraft(metric: .weight)
        for text in ["abc", "0", "-5"] {
            weight.valueText = text
            #expect(weight.entry(useMetricUnits: false) == .invalid, "\(text)")
            #expect(!weight.canSave(useMetricUnits: false))
            #expect(weight.makeRecord(liftKey: "k", slotID: nil, useMetricUnits: false) == nil)
        }
        var reps = StrengthRecordDraft(metric: .reps)
        reps.valueText = "12.5"
        #expect(reps.entry(useMetricUnits: false) == .invalid, "reps are whole numbers")
    }

    @Test func timeCombinesMinutesAndSeconds() {
        var draft = StrengthRecordDraft(metric: .time)
        draft.minutesText = "1"
        draft.secondsText = "30"
        #expect(draft.entry(useMetricUnits: false) == .value(90))
        draft.minutesText = ""
        draft.secondsText = "90"
        #expect(draft.entry(useMetricUnits: false) == .value(90), "seconds alone may exceed 59")
        draft.minutesText = "2"
        draft.secondsText = ""
        #expect(draft.entry(useMetricUnits: false) == .value(120))
    }

    @Test func timeRejectsOverflowingSecondsZeroAndJunk() {
        var draft = StrengthRecordDraft(metric: .time)
        draft.minutesText = "1"
        draft.secondsText = "75"
        #expect(draft.entry(useMetricUnits: false) == .invalid)
        draft.minutesText = "0"
        draft.secondsText = "0"
        #expect(draft.entry(useMetricUnits: false) == .invalid)
        draft.minutesText = "x"
        draft.secondsText = ""
        #expect(draft.entry(useMetricUnits: false) == .invalid)
    }

    @Test func timeRecordsHaveNoMeasurement() throws {
        var draft = StrengthRecordDraft(metric: .time)
        draft.secondsText = "45"
        draft.measurement = .max
        let record = try #require(draft.makeRecord(liftKey: "plank", slotID: nil, useMetricUnits: false))
        #expect(record.measurement == nil)
    }

    @Test func repsDraftCarriesSetsIntoTheRecord() {
        var draft = StrengthRecordDraft(metric: .reps, prefill: StrengthPrefill(measurement: .max, value: 12, sets: 3), useMetricUnits: false)
        #expect(draft.setsText == "3")
        #expect(draft.valueText == "12")
        draft.nudgeSets(by: 1)
        #expect(draft.sets == 4)
        draft.setsText = ""
        draft.nudgeSets(by: -1)
        #expect(draft.sets == 1, "never below one set")
        draft.setsText = "2"
        let record = draft.makeRecord(liftKey: "k", slotID: nil, useMetricUnits: false)
        #expect(record?.sets == 2)
        #expect(record?.value == 12)
    }

    @Test func invalidSetsBlockSavingAndBlankSetsAreFine() {
        var draft = StrengthRecordDraft(metric: .reps)
        draft.valueText = "10"
        draft.setsText = "abc"
        #expect(!draft.canSave(useMetricUnits: false))
        #expect(draft.makeRecord(liftKey: "k", slotID: nil, useMetricUnits: false) == nil)
        draft.setsText = ""
        #expect(draft.canSave(useMetricUnits: false))
        #expect(draft.makeRecord(liftKey: "k", slotID: nil, useMetricUnits: false)?.sets == nil)
    }

    @Test func doneAndNonRepsRecordsCarryNoSets() {
        var done = StrengthRecordDraft(metric: .reps)
        done.setsText = "3"
        #expect(done.makeRecord(liftKey: "k", slotID: nil, useMetricUnits: false)?.sets == nil)
        var weight = StrengthRecordDraft(metric: .weight, prefill: StrengthPrefill(measurement: .max, value: 100, sets: 3), useMetricUnits: false)
        #expect(weight.setsText == "")
        weight.setsText = "3"
        #expect(weight.sets == nil)
    }

    @Test func aLightSessionCarriesIntoTheRecord() {
        var draft = StrengthRecordDraft(metric: .weight)
        draft.valueText = "185"
        #expect(draft.makeRecord(liftKey: "k", slotID: nil, useMetricUnits: false)?.isLight == false, "off by default")
        draft.isLight = true
        #expect(draft.makeRecord(liftKey: "k", slotID: nil, useMetricUnits: false)?.isLight == true)
    }
}
