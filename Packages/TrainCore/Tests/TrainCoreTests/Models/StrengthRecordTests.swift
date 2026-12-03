//
//  StrengthRecordTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - StrengthRecord Tests

struct StrengthRecordTests {

    @Test func defaultValues() {
        let record = StrengthRecord(liftKey: "back-squat")
        #expect(record.liftKey == "back-squat")
        #expect(record.slotID == nil)
        #expect(record.value == nil)
        #expect(record.metric == .weight)
        #expect(record.measurement == nil)
        #expect(record.notes == "")
    }

    @Test func explicitInitPreservesValues() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let slot = UUID()
        let record = StrengthRecord(
            liftKey: "push-up", slotID: slot, date: date, value: 20,
            metric: .reps, measurement: .lastSet, notes: "slow eccentric"
        )
        #expect(record.slotID == slot)
        #expect(record.date == date)
        #expect(record.value == 20)
        #expect(record.metric == .reps)
        #expect(record.measurement == .lastSet)
        #expect(record.notes == "slow eccentric")
    }

    @Test func timeAndDistanceDropTheMeasurement() {
        #expect(StrengthRecord(liftKey: "plank", value: 60, metric: .time, measurement: .max).measurement == nil)
        #expect(StrengthRecord(liftKey: "sled-push", value: 0.01, metric: .distance, measurement: .max).measurement == nil)
    }

    @Test func summaryIncludesTheMeasurementOnlyWithAValue() {
        #expect(StrengthRecord(liftKey: "k", value: 185, metric: .weight, measurement: .max)
            .summary(useMetricUnits: false) == "185 lb · Max")
        #expect(StrengthRecord(liftKey: "k", value: 90, metric: .time).summary(useMetricUnits: false) == "1:30")
        #expect(StrengthRecord(liftKey: "k", metric: .weight, measurement: .max)
            .summary(useMetricUnits: false) == "Done")
    }

    @Test func persistsInModelContainer() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        let slot = UUID()
        context.insert(StrengthRecord(liftKey: "barbell-row", slotID: slot, value: 185, metric: .weight, measurement: .average))
        context.insert(StrengthRecord(liftKey: "plank", metric: .time))
        try context.save()

        let fetched = try ModelContext(container).fetch(FetchDescriptor<StrengthRecord>())
        let row = try #require(fetched.first { $0.liftKey == "barbell-row" })
        #expect(row.slotID == slot)
        #expect(row.value == 185)
        #expect(row.measurement == .average)
        let done = try #require(fetched.first { $0.liftKey == "plank" })
        #expect(done.value == nil, "a done record persists with no value, never 0")
        #expect(done.metric == .time)
    }

    @Test func setsAreKeptForRepsOnlyAndSummarised() throws {
        let reps = StrengthRecord(liftKey: "k", value: 12, metric: .reps, measurement: .average, sets: 3)
        #expect(reps.sets == 3)
        #expect(reps.summary(useMetricUnits: false) == "3 × 12 reps · Avg")
        let weight = StrengthRecord(liftKey: "k", value: 135, metric: .weight, sets: 3)
        #expect(weight.sets == nil)
        #expect(StrengthRecord(liftKey: "k").sets == nil)

        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        context.insert(reps)
        try context.save()
        let fetched = try ModelContext(container).fetch(FetchDescriptor<StrengthRecord>())
        #expect(fetched.first?.sets == 3)
    }
}
