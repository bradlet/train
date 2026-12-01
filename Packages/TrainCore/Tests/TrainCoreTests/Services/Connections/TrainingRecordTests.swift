//
//  TrainingRecordTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - TrainingRecord

struct TrainingRecordTests {

    @Test func cardioReadsRecordedActualsAndAnchors() throws {
        let exercise = Exercise(
            name: "Tempo", type: .tempoRun, durationSeconds: 2000, distanceMiles: 5, date: Date(),
            countsTowardTraining: false, isKeyWorkout: true,
            workout: Workout(durationSeconds: 1900, distanceMiles: 4.8, notes: "n", feeling: 4, perceivedExertion: 8)
        )
        let record = try #require(TrainingRecord.Cardio(exercise: exercise))
        #expect(record.externalID == exercise.id.uuidString, "the app's own ID when there's no source ID")
        #expect(record.durationSeconds == 1900)
        #expect(record.distanceMiles == 4.8)
        #expect(record.feeling == 4)
        #expect(record.perceivedExertion == 8)
        #expect(!record.countsTowardTraining)
        #expect(record.isKeyWorkout)
        #expect(TrainingRecord.cardio(record).externalID == exercise.id.uuidString)
        #expect(TrainingRecord.cardio(record).date == exercise.date)
    }

    @Test func plannedExerciseIsNoRecord() {
        #expect(TrainingRecord.Cardio(exercise: Exercise(name: "P", type: .run, durationSeconds: 0, distanceMiles: 1, date: Date())) == nil)
    }

    @Test func makeExerciseMirrorsActualsAndStampsTheBatch() {
        let batch = UUID()
        let record = TrainingRecord.Cardio(externalID: "X", source: "CSV", date: Date(), name: "Run", type: .run,
                                           durationSeconds: 600, distanceMiles: 1, feeling: 3)
        let exercise = record.makeExercise(importBatchID: batch)
        #expect(exercise.importBatchID == batch)
        #expect(exercise.durationSeconds == 600)
        #expect(exercise.workout?.externalID == "X")
        #expect(exercise.workout?.source == "CSV")
        #expect(exercise.workout?.feeling == 3)
    }

    @Test func strengthReadsTheLiftOrFallsBackToTheKey() {
        let record = StrengthRecord(liftKey: "name:row", value: 100, metric: .weight, measurement: .average, notes: "x")
        record.isLight = true
        let lift = StrengthLift(liftKey: "name:row", name: "Barbell Row", muscleGroup: .back, primaryMetric: .weight)
        lift.countsTowardTraining = false
        let read = TrainingRecord.Strength(record: record, lift: lift)
        #expect(read.liftName == "Barbell Row")
        #expect(read.muscleGroup == .back)
        #expect(read.externalID == record.id.uuidString)
        #expect(read.isLight)
        #expect(!read.countsTowardTraining)
        #expect(TrainingRecord.Strength(record: record, lift: nil).liftName == "row")

        record.externalID = "src-9"
        #expect(TrainingRecord.Strength(record: record, lift: lift).externalID == "src-9")
    }

    @Test func snapshotReadsCompletedCardioAndAllStrength() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        context.insert(AppConfiguration(useMetricUnits: true))
        context.insert(Exercise(name: "Done", type: .run, durationSeconds: 1, distanceMiles: 1, date: Date(), workout: Workout()))
        context.insert(Exercise(name: "Planned", type: .run, durationSeconds: 1, distanceMiles: 1, date: Date()))
        context.insert(StrengthLift(liftKey: "name:squat", name: "Squat", muscleGroup: .quads, primaryMetric: .weight))
        context.insert(StrengthRecord(liftKey: "name:squat", value: 200))
        try context.save()

        let snapshot = try TrainingSnapshot.load(from: context)
        #expect(snapshot.useMetricUnits)
        #expect(snapshot.cardio.map(\.name) == ["Done"])
        #expect(snapshot.strength.map(\.liftName) == ["Squat"])
    }
}
