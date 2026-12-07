//
//  StrengthRecordEditorTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - StrengthRecordEditor Tests

struct StrengthRecordEditorTests {

    @Test func draftLoadsTheRecordsValues() {
        let record = StrengthRecord(liftKey: "bench", date: Date(timeIntervalSince1970: 0), value: 185, metric: .weight, measurement: .max, notes: "Felt good")
        let draft = StrengthRecordEditor.draft(for: record, useMetricUnits: false)
        #expect(draft.valueText == "185")
        #expect(draft.measurement == .max)
        #expect(draft.notes == "Felt good")
        #expect(draft.date == record.date)
    }

    @Test func applyWritesValuesAndKeepsTheLiftAndCard() {
        let slot = UUID()
        let record = StrengthRecord(liftKey: "bench", slotID: slot, value: 185, metric: .weight, measurement: .max)
        var draft = StrengthRecordEditor.draft(for: record, useMetricUnits: false)
        draft.valueText = "190"
        draft.measurement = .average
        draft.notes = "  new  "
        #expect(StrengthRecordEditor.apply(draft, to: record, useMetricUnits: false))
        #expect(record.value == 190)
        #expect(record.measurement == .average)
        #expect(record.notes == "new")
        #expect(record.liftKey == "bench")
        #expect(record.slotID == slot)
    }

    @Test func blankingTheValueMakesItDoneWithoutAMeasurement() {
        let record = StrengthRecord(liftKey: "bench", value: 185, metric: .weight, measurement: .max)
        var draft = StrengthRecordEditor.draft(for: record, useMetricUnits: false)
        draft.valueText = ""
        #expect(StrengthRecordEditor.apply(draft, to: record, useMetricUnits: false))
        #expect(record.value == nil)
        #expect(record.measurement == nil)
    }

    @Test func anInvalidValueChangesNothing() {
        let record = StrengthRecord(liftKey: "bench", value: 185, metric: .weight, measurement: .max)
        var draft = StrengthRecordEditor.draft(for: record, useMetricUnits: false)
        draft.valueText = "-5"
        #expect(!StrengthRecordEditor.apply(draft, to: record, useMetricUnits: false))
        #expect(record.value == 185)
    }

    @Test func metricValuesRoundTrip() {
        let record = StrengthRecord(liftKey: "bench", value: 220.462, metric: .weight, measurement: .max)
        let draft = StrengthRecordEditor.draft(for: record, useMetricUnits: true)
        #expect(draft.valueText == "100")
    }

    @Test func deleteRemovesTheRecord() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let record = StrengthRecord(liftKey: "bench", value: 100)
        context.insert(record)
        StrengthRecordEditor.delete(record, in: context)
        #expect(try context.fetch(FetchDescriptor<StrengthRecord>()).isEmpty)
    }

    @Test func editingARepsRecordChangesItsSets() {
        let record = StrengthRecord(liftKey: "k", value: 10, metric: .reps, measurement: .max, sets: 3)
        var draft = StrengthRecordEditor.draft(for: record, useMetricUnits: false)
        #expect(draft.setsText == "3")
        draft.setsText = "4"
        #expect(StrengthRecordEditor.apply(draft, to: record, useMetricUnits: false))
        #expect(record.sets == 4)
        draft.setsText = "x"
        #expect(!StrengthRecordEditor.apply(draft, to: record, useMetricUnits: false))
        #expect(record.sets == 4)
    }

    @Test func lightRoundTripsThroughEditing() {
        let record = StrengthRecord(liftKey: "bench", value: 185, metric: .weight, measurement: .max)
        var draft = StrengthRecordEditor.draft(for: record, useMetricUnits: false)
        #expect(!draft.isLight)
        draft.isLight = true
        #expect(StrengthRecordEditor.apply(draft, to: record, useMetricUnits: false))
        #expect(record.isLight)
        #expect(StrengthRecordEditor.draft(for: record, useMetricUnits: false).isLight, "the edit sheet loads it back")
    }
}
