//
//  StrengthDayLogTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - StrengthDayLog Tests

struct StrengthDayLogTests {

    private func row(_ name: String, metric: LiftMetric = .weight, value: String = "", done: Bool) -> StrengthDayLogRow {
        var draft = StrengthRecordDraft(metric: metric)
        draft.valueText = value
        return StrengthDayLogRow(
            slotID: UUID(), liftKey: "name:\(name.lowercased())", name: name,
            muscleGroup: .other, draft: draft, isDone: done
        )
    }

    @Test func allTickedTicksEveryRowAndKeepsValues() {
        let rows = [row("Squat", value: "185", done: false), row("Row", done: true)]
        let ticked = StrengthDayLog.allTicked(rows)
        let allDone = ticked.allSatisfy { $0.isDone }
        let tickedDrafts = ticked.map { $0.draft }
        let originalDrafts = rows.map { $0.draft }
        #expect(allDone)
        #expect(tickedDrafts == originalDrafts)
        #expect(StrengthDayLog.allTicked([]).isEmpty)
    }

    @Test func saveNeedsATickedRow() {
        #expect(!StrengthDayLog.canSave([], useMetricUnits: false))
        #expect(!StrengthDayLog.canSave([row("A", value: "100", done: false)], useMetricUnits: false))
        #expect(StrengthDayLog.canSave([row("A", value: "100", done: true)], useMetricUnits: false))
    }

    @Test func anInvalidTickedRowBlocksSaveButAnUntickedOneDoesNot() {
        #expect(!StrengthDayLog.canSave([row("A", value: "abc", done: true)], useMetricUnits: false))
        #expect(StrengthDayLog.canSave([
            row("A", value: "100", done: true),
            row("B", value: "abc", done: false),
        ], useMetricUnits: false))
    }

    @Test func recordsOnlyTickedRowsWithTheirSlotAndDate() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let ticked = row("Squat", value: "225", done: true)
        let blank = row("Plank", metric: .time, done: true)
        let skipped = row("Curl", value: "30", done: false)
        let records = StrengthDayLog.makeRecords([ticked, blank, skipped], date: date, useMetricUnits: false)
        #expect(records.count == 2)
        #expect(records[0].slotID == ticked.slotID)
        #expect(records[0].liftKey == "name:squat")
        #expect(records[0].value == 225)
        #expect(records[0].date == date)
        #expect(records[1].value == nil, "a blank ticked row logs done")
        #expect(records[1].metric == .time)
    }

    @Test func rowsArePrefilledAndUnticked() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let squat = StrengthExercise(name: "Squat", libraryExerciseID: "back-squat")
        let plank = StrengthExercise(name: "Plank", libraryExerciseID: "plank")
        context.insert(squat)
        context.insert(plank)
        StrengthLiftRegistry.findOrCreate(for: plank, metric: .time, in: context)
        context.insert(StrengthRecord(liftKey: "back-squat", value: 225, metric: .weight, measurement: .max))

        let rows = StrengthDayLog.rows(for: [squat, plank], in: context, useMetricUnits: false, date: Date())
        #expect(rows.map(\.name) == ["Squat", "Plank"])
        #expect(rows.allSatisfy { !$0.isDone })
        #expect(rows[0].draft.valueText == "225")
        #expect(rows[0].draft.measurement == .max)
        #expect(rows[1].draft.metric == .time)
        #expect(rows[1].slotID == plank.id)
    }

    @Test func aLightDayMarksEveryTickedRecord() {
        let rows = [row("Squat", value: "225", done: true), row("Row", value: "135", done: true), row("Curl", value: "30", done: false)]
        let light = StrengthDayLog.makeRecords(rows, date: Date(), isLight: true, useMetricUnits: false)
        #expect(light.count == 2 && light.allSatisfy(\.isLight))
        #expect(StrengthDayLog.makeRecords(rows, date: Date(), useMetricUnits: false).allSatisfy { !$0.isLight }, "off by default")
    }
}
