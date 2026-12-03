//
//  StrengthPrefillTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - StrengthPrefill Tests

struct StrengthPrefillTests {

    private func record(_ value: Double?, _ metric: LiftMetric = .weight, _ measurement: LiftMeasurement? = .average, day: Double) -> StrengthRecord {
        StrengthRecord(liftKey: "k", date: Date(timeIntervalSince1970: day * 86_400), value: value, metric: metric, measurement: measurement)
    }

    @Test func noHistoryStartsOnAverageAndBlank() {
        #expect(StrengthPrefill.make(metric: .weight, lift: nil, records: []) == .empty)
        #expect(StrengthPrefill.empty.measurement == .average)
    }

    @Test func liftDefaultWinsOverTheLatestRecord() {
        let lift = StrengthLift(liftKey: "k", name: "Bench")
        lift.defaultMeasurement = .max
        let prefill = StrengthPrefill.make(metric: .weight, lift: lift, records: [
            record(185, .weight, .max, day: 1),
            record(155, .weight, .average, day: 2),
        ])
        #expect(prefill.measurement == .max)
        #expect(prefill.value == 185, "value matches the chosen measurement")
    }

    @Test func withoutADefaultTheLatestRecordsMeasurementIsUsed() {
        let prefill = StrengthPrefill.make(metric: .weight, lift: nil, records: [
            record(185, .weight, .max, day: 1),
            record(160, .weight, .lastSet, day: 3),
        ])
        #expect(prefill.measurement == .lastSet)
        #expect(prefill.value == 160)
    }

    @Test func fallsBackToTheLatestValueWhenNoneMatchesTheMeasurement() {
        let lift = StrengthLift(liftKey: "k", name: "Bench")
        lift.defaultMeasurement = .min
        let prefill = StrengthPrefill.make(metric: .weight, lift: lift, records: [
            record(185, .weight, .max, day: 1),
            record(175, .weight, .average, day: 2),
        ])
        #expect(prefill.value == 175)
    }

    @Test func doneRecordsAndOtherMetricsNeverPrefill() {
        let prefill = StrengthPrefill.make(metric: .reps, lift: nil, records: [
            record(12, .reps, .average, day: 1),
            record(nil, .reps, nil, day: 3),
            record(200, .weight, .average, day: 4),
        ])
        #expect(prefill.value == 12)
    }

    @Test func timeUsesTheLatestValueRegardlessOfMeasurement() {
        let prefill = StrengthPrefill.make(metric: .time, lift: nil, records: [
            record(60, .time, nil, day: 1),
            record(75, .time, nil, day: 2),
        ])
        #expect(prefill.value == 75)
    }

    @Test func resolveReadsTheLiftAndRecordsFromAContext() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let slot = StrengthExercise(name: "Plank", libraryExerciseID: "plank")
        context.insert(slot)
        StrengthLiftRegistry.findOrCreate(for: slot, metric: .time, in: context)
        context.insert(StrengthRecord(liftKey: "plank", value: 90, metric: .time))
        let resolved = StrengthPrefill.resolve(for: slot, in: context)
        #expect(resolved.metric == .time)
        #expect(resolved.prefill.value == 90)
    }

    @Test func resolveHonoursAnUnsavedTrackByOverride() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let slot = StrengthExercise(name: "Single-Leg Calf Raise", libraryExerciseID: "single-leg-calf-raise")
        context.insert(slot)
        StrengthLiftRegistry.findOrCreate(for: slot, metric: .weight, in: context)
        context.insert(StrengthRecord(liftKey: slot.liftKey, value: 25, metric: .weight, measurement: .average))
        let resolved = StrengthPrefill.resolve(for: LiftTarget(slot: slot), in: context, metricOverride: .reps)
        #expect(resolved.metric == .reps)
        #expect(resolved.prefill.value == nil, "weight records never prefill reps")
    }

    @Test func repsStartOnThePlannedCountAndSets() {
        let history = [StrengthRecord(liftKey: "k", date: Date(timeIntervalSince1970: 86_400), value: 8, metric: .reps, measurement: .average, sets: 2)]
        let planned = StrengthPrefill.make(metric: .reps, lift: nil, records: history, planned: PlannedVolume(sets: 3, reps: 12))
        #expect(planned.value == 12)
        #expect(planned.sets == 3)

        let unplanned = StrengthPrefill.make(metric: .reps, lift: nil, records: history)
        #expect(unplanned.value == 8, "no plan: the last session")
        #expect(unplanned.sets == 2)

        let targeted = StrengthPrefill.make(metric: .reps, lift: nil, records: history, target: 15, planned: PlannedVolume(sets: 3, reps: 12))
        #expect(targeted.value == 15, "a target beats the plan")
    }

    @Test func plannedVolumeIgnoredOutsideReps() {
        let prefill = StrengthPrefill.make(metric: .weight, lift: nil, records: [record(100, day: 1)], planned: PlannedVolume(sets: 3, reps: 8))
        #expect(prefill.value == 100)
        #expect(prefill.sets == nil)
    }

    @Test func plannedVolumeReadsTheCardsOwnPlan() {
        let card = StrengthExercise(name: "Pull-Up", libraryExerciseID: "pull-up")
        #expect(PlannedVolume.of(card, planWeek: nil) == .none)
        card.plannedSets = 4
        card.plannedReps = 6
        #expect(PlannedVolume.of(card, planWeek: nil) == PlannedVolume(sets: 4, reps: 6))
    }
}
