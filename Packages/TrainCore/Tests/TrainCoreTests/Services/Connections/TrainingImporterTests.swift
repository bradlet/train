//
//  TrainingImporterTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - TrainingImporter

struct TrainingImporterTests {

    private func cardio(_ id: String?, name: String = "Run") -> TrainingRecord {
        .cardio(TrainingRecord.Cardio(externalID: id, source: "CSV", date: Date(), name: name, type: .run, durationSeconds: 60))
    }

    private func strength(_ id: String?, key: String = "name:squat", counts: Bool = true) -> TrainingRecord {
        .strength(TrainingRecord.Strength(externalID: id, date: Date(), liftKey: key, liftName: "Squat",
                                          muscleGroup: .quads, metric: .weight, value: 200, measurement: .max,
                                          isLight: true, countsTowardTraining: counts))
    }

    @Test func importsAndLogsABatch() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let outcome = try TrainingImporter.importRecords([cardio("a"), strength("b")], from: .csvFile, into: context)

        #expect(outcome.cardioAdded == 1)
        #expect(outcome.strengthAdded == 1)
        #expect(outcome.duplicates == 0)
        #expect(outcome.added == 2)
        let batch = try #require(TrainingImporter.batches(in: context).first)
        #expect(batch.id == outcome.batchID)
        #expect(batch.cardioCount == 1)
        #expect(batch.strengthCount == 1)
        #expect(try context.fetch(FetchDescriptor<Exercise>()).first?.importBatchID == batch.id)
        let record = try #require(try context.fetch(FetchDescriptor<StrengthRecord>()).first)
        #expect(record.importBatchID == batch.id)
        #expect(record.externalID == "b")
        #expect(record.isLight)
        #expect(record.measurement == .max)
    }

    @Test func createsAnUnknownLiftWithTheRecordsSettings() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        try TrainingImporter.importRecords([strength("b", counts: false)], from: .csvFile, into: context)
        let lift = try #require(try context.fetch(FetchDescriptor<StrengthLift>()).first)
        #expect(lift.name == "Squat")
        #expect(lift.muscleGroup == .quads)
        #expect(lift.libraryExerciseID == nil)
        #expect(!lift.countsTowardTraining)
        #expect(lift.defaultMeasurement == .max)
    }

    @Test func libraryKeyedLiftKeepsItsLibraryID() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        try TrainingImporter.importRecords([strength("b", key: "back-squat")], from: .csvFile, into: context)
        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).first?.libraryExerciseID == "back-squat")
    }

    @Test func existingLiftIsReusedUnchanged() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let lift = StrengthLift(liftKey: "name:squat", name: "My Squat", muscleGroup: .glutes, primaryMetric: .reps)
        context.insert(lift)
        try context.save()
        try TrainingImporter.importRecords([strength("b", counts: false)], from: .csvFile, into: context)
        let lifts = try context.fetch(FetchDescriptor<StrengthLift>())
        #expect(lifts.count == 1)
        #expect(lifts[0].name == "My Squat")
        #expect(lifts[0].primaryMetric == .reps)
        #expect(lifts[0].countsTowardTraining)
    }

    @Test func skipsRecordsAlreadyPresentOrRepeated() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let own = Exercise(name: "Mine", type: .run, durationSeconds: 1, distanceMiles: 1, date: Date(), workout: Workout())
        let health = Exercise(name: "HK", type: .run, durationSeconds: 1, distanceMiles: 1, date: Date(),
                              workout: Workout(externalID: "HK-1"))
        context.insert(own)
        context.insert(health)
        try context.save()

        let outcome = try TrainingImporter.importRecords(
            [cardio(own.id.uuidString), cardio("HK-1"), cardio("new"), cardio("new"), cardio(nil)],
            from: .csvFile, into: context
        )
        #expect(outcome.cardioAdded == 2, "one new anchor plus one with no anchor")
        #expect(outcome.duplicates == 3)
        #expect(TrainingImporter.batches(in: context).first?.duplicateCount == 3)
    }

    @Test func nothingNewLogsNoBatch() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        try TrainingImporter.importRecords([cardio("a")], from: .csvFile, into: context)
        let second = try TrainingImporter.importRecords([cardio("a")], from: .csvFile, into: context)
        #expect(second.batchID == nil)
        #expect(second.added == 0)
        #expect(TrainingImporter.batches(in: context).count == 1)
        #expect(try TrainingImporter.importRecords([], from: .csvFile, into: context).batchID == nil)
    }

    @Test func knownIDsCoverEveryAnchor() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let exercise = Exercise(name: "R", type: .run, durationSeconds: 1, distanceMiles: 1, date: Date(), workout: Workout(externalID: "HK"))
        let record = StrengthRecord(liftKey: "k")
        record.externalID = "EXT"
        context.insert(exercise)
        context.insert(record)
        try context.save()
        #expect(TrainingImporter.knownIDs(in: context) == [exercise.id.uuidString, "HK", record.id.uuidString, "EXT"])
        #expect(TrainingImporter.isNew(cardio(nil), known: ["x"]))
        #expect(!TrainingImporter.isNew(cardio("x"), known: ["x"]))
    }

    @Test func batchesAreNewestFirst() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        try TrainingImporter.importRecords([cardio("a")], from: .csvFile, into: context, now: Date(timeIntervalSince1970: 100))
        try TrainingImporter.importRecords([cardio("b")], from: .appleHealth, into: context, now: Date(timeIntervalSince1970: 200))
        #expect(TrainingImporter.batches(in: context).map(\.source) == [.appleHealth, .csvFile])
    }

    @Test func undoRemovesOnlyThatBatchAndItsNewLifts() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let mine = Exercise(name: "Mine", type: .run, durationSeconds: 1, distanceMiles: 1, date: Date(), workout: Workout())
        context.insert(mine)
        try context.save()
        try TrainingImporter.importRecords([cardio("a"), strength("b")], from: .csvFile, into: context)
        let batch = try #require(TrainingImporter.batches(in: context).first)

        let removed = try TrainingImporter.undo(batch, in: context)

        #expect(removed.cardio == 1)
        #expect(removed.strength == 1)
        #expect(try context.fetch(FetchDescriptor<Exercise>()).map(\.name) == ["Mine"])
        #expect(try context.fetch(FetchDescriptor<StrengthRecord>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).isEmpty, "the lift the import made goes too")
        #expect(TrainingImporter.batches(in: context).isEmpty)
    }

    @Test func undoKeepsALiftStillOnTheBoard() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        try TrainingImporter.importRecords([strength("b")], from: .csvFile, into: context)
        context.insert(StrengthExercise(name: "squat", muscleGroup: .quads))
        try context.save()
        let batch = try #require(TrainingImporter.batches(in: context).first)

        try TrainingImporter.undo(batch, in: context)

        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).count == 1)
    }

    @Test func undoKeepsALiftWithOtherRecords() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        try TrainingImporter.importRecords([strength("b")], from: .csvFile, into: context)
        context.insert(StrengthRecord(liftKey: "name:squat", value: 1))
        try context.save()
        let batch = try #require(TrainingImporter.batches(in: context).first)

        try TrainingImporter.undo(batch, in: context)

        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<StrengthRecord>()).count == 1)
    }
}
