//
//  StrengthLiftRegistryTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - StrengthLiftRegistry Tests

struct StrengthLiftRegistryTests {

    @Test func liftForKeyResolvesDuplicatesToTheOldest() {
        let newer = StrengthLift(liftKey: "k", name: "New", createdAt: Date(timeIntervalSince1970: 2_000))
        let older = StrengthLift(liftKey: "k", name: "Old", createdAt: Date(timeIntervalSince1970: 1_000))
        let other = StrengthLift(liftKey: "x", name: "Other", createdAt: Date(timeIntervalSince1970: 0))
        #expect(StrengthLiftRegistry.lift(forKey: "k", in: [newer, other, older])?.name == "Old")
        #expect(StrengthLiftRegistry.lift(forKey: "missing", in: [newer]) == nil)
    }

    @Test func metricFallsBackToWeightWithoutALift() {
        let slot = StrengthExercise(name: "Plank", libraryExerciseID: "plank")
        #expect(StrengthLiftRegistry.metric(for: slot, in: []) == .weight)
        let lift = StrengthLift(liftKey: "plank", name: "Plank", primaryMetric: .time)
        #expect(StrengthLiftRegistry.metric(for: slot, in: [lift]) == .time)
    }

    @Test func cardMetricsFollowTheLiftOrTheGroupsUpNextMember() {
        let plank = StrengthExercise(name: "Plank", libraryExerciseID: "plank")
        let squat = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat")
        let group = StrengthExercise(name: "Core")
        let member = GroupMember(libraryID: "dead-bug", name: "Dead Bug", muscleGroup: .core, primaryMetric: .reps)
        let lifts = [StrengthLift(liftKey: "plank", name: "Plank", primaryMetric: .time)]
        let metrics = StrengthLiftRegistry.cardMetrics([plank, squat, group], members: [group.id: member], lifts: lifts)
        #expect(metrics[plank.id] == .time)
        #expect(metrics[squat.id] == .weight, "no lift yet")
        #expect(metrics[group.id] == .reps, "the member's own metric without a lift row")
        let edited = StrengthLift(liftKey: member.liftKey, name: "Dead Bug", primaryMetric: .time)
        #expect(StrengthLiftRegistry.cardMetrics([group], members: [group.id: member], lifts: [edited])[group.id] == .time)
        #expect(StrengthLiftRegistry.cardMetrics([], members: [:], lifts: lifts).isEmpty)
    }

    @Test func findOrCreateIsIdempotentAndKeepsTheExistingMetric() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let slot = StrengthExercise(name: "Plank", libraryExerciseID: "plank", muscleGroup: .core)
        context.insert(slot)
        let first = StrengthLiftRegistry.findOrCreate(for: slot, metric: .time, in: context)
        let second = StrengthLiftRegistry.findOrCreate(for: slot, metric: .reps, in: context)
        #expect(first === second)
        #expect(second.primaryMetric == .time, "metric only seeds a new lift")
        #expect(first.name == "Plank")
        #expect(first.muscleGroup == .core)
        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).count == 1)
        #expect(StrengthLiftRegistry.metric(for: slot, in: context) == .time)
    }

    @Test func contextMetricIsWeightWithoutALift() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        #expect(StrengthLiftRegistry.metric(for: StrengthExercise(name: "Curl"), in: context) == .weight)
    }

    @Test func recordsAreFilteredByKeyOldestFirst() {
        let newer = StrengthRecord(liftKey: "k", date: Date(timeIntervalSince1970: 2_000), value: 110)
        let older = StrengthRecord(liftKey: "k", date: Date(timeIntervalSince1970: 1_000), value: 100)
        let other = StrengthRecord(liftKey: "x", value: 5)
        #expect(StrengthLiftRegistry.records(forKey: "k", in: [newer, other, older]).map(\.value) == [100, 110])
    }

    @Test func latestByLiftKeyPicksTheMostRecentPerLift() {
        let old = StrengthRecord(liftKey: "k", date: Date(timeIntervalSince1970: 1_000), value: 100)
        let new = StrengthRecord(liftKey: "k", date: Date(timeIntervalSince1970: 3_000), value: 120)
        let x = StrengthRecord(liftKey: "x", date: Date(timeIntervalSince1970: 2_000), value: 5)
        let latest = StrengthLiftRegistry.latestByLiftKey([new, x, old])
        #expect(latest["k"]?.value == 120)
        #expect(latest["x"]?.value == 5)
        #expect(StrengthLiftRegistry.latestByLiftKey([]).isEmpty)
    }

    @Test func twoCardsForTheSameLiftShareOneHistory() {
        let monday = StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press", weekdayIndex: 1)
        let thursday = StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press", weekdayIndex: 4)
        let record = StrengthRecord(liftKey: monday.liftKey, slotID: monday.id, value: 185)
        let latest = StrengthLiftRegistry.latestByLiftKey([record])
        #expect(latest[monday.liftKey] === record)
        #expect(latest[thursday.liftKey] === record)
    }

    @Test func deletingACardKeepsItsRecords() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        let slot = StrengthExercise(name: "Deadlift", libraryExerciseID: "deadlift")
        context.insert(slot)
        StrengthLiftRegistry.findOrCreate(for: slot, metric: .weight, in: context)
        context.insert(StrengthRecord(liftKey: slot.liftKey, slotID: slot.id, value: 315))
        try context.save()

        context.delete(slot)
        try context.save()

        let fresh = ModelContext(container)
        #expect(try fresh.fetch(FetchDescriptor<StrengthExercise>()).isEmpty)
        #expect(try fresh.fetch(FetchDescriptor<StrengthLift>()).count == 1)
        let records = try fresh.fetch(FetchDescriptor<StrengthRecord>())
        #expect(records.map(\.value) == [315])

        // Re-adding the lift finds the same history.
        let readded = StrengthExercise(name: "Deadlift", libraryExerciseID: "deadlift", weekdayIndex: 3)
        #expect(StrengthLiftRegistry.records(forKey: readded.liftKey, in: records).count == 1)
    }

    @Test func setMetricChangesTheLiftKeepsRecordsAndClearsTargets() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let slot = StrengthExercise(name: "Single-Leg Calf Raise", libraryExerciseID: "single-leg-calf-raise")
        slot.targetValue = 25
        context.insert(slot)
        let lift = StrengthLiftRegistry.findOrCreate(for: slot, metric: .weight, in: context)
        lift.defaultMeasurement = .max
        context.insert(StrengthRecord(liftKey: slot.liftKey, slotID: slot.id, value: 25, metric: .weight, measurement: .max))

        StrengthLiftRegistry.setMetric(.reps, for: lift, in: context)
        #expect(lift.primaryMetric == .reps)
        #expect(lift.defaultMeasurement == .max, "reps still uses a measurement")
        #expect(slot.targetValue == nil)
        let changes = try context.fetch(FetchDescriptor<StrengthTargetChange>())
        #expect(changes.count == 1)
        let records = try context.fetch(FetchDescriptor<StrengthRecord>())
        #expect(records.map(\.metric) == [.weight], "old records keep their metric")

        StrengthLiftRegistry.setMetric(.time, for: lift, in: context)
        #expect(lift.defaultMeasurement == nil, "time has no measurement")
        #expect(try context.fetch(FetchDescriptor<StrengthTargetChange>()).count == 1, "no target left to clear")
    }

    @Test func setMetricToTheSameMetricIsANoOp() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let slot = StrengthExercise(name: "Plank", libraryExerciseID: "plank")
        slot.targetValue = 60
        context.insert(slot)
        let lift = StrengthLiftRegistry.findOrCreate(for: slot, metric: .time, in: context)
        StrengthLiftRegistry.setMetric(.time, for: lift, in: context)
        #expect(slot.targetValue == 60)
    }
}
