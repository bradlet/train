//
//  WorkoutModelTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Workout Model Tests

struct WorkoutModelTests {

    private func makeContext() throws -> ModelContext {
        let container = TrainSchema.makeInMemoryContainer()
        return ModelContext(container)
    }

    @Test func workoutDraftFromExercise() {
        // `Workout(draftFrom:)` copies the planned target metrics into the
        // actuals and starts unrated with empty notes (notes are NOT copied
        // from the planning notes) and a manual source.
        let exercise = Exercise(
            name: "5K Run",
            type: .run,
            durationSeconds: 1500,
            distanceMiles: 3.1,
            notes: "Easy pace",
            date: Date()
        )
        let workout = Workout(draftFrom: exercise)
        #expect(workout.durationSeconds == 1500)
        #expect(workout.distanceMiles == 3.1)
        #expect(workout.notes == "") // planning notes NOT copied
        #expect(workout.perceivedExertion == nil)
        #expect(workout.source == WorkoutSource.manual.rawValue)
        #expect(workout.externalID == nil)
    }

    @Test func workoutDefaultValues() {
        let workout = Workout()
        #expect(workout.durationSeconds == 0)
        #expect(workout.distanceMiles == 0.0)
        #expect(workout.notes == "")
        #expect(workout.perceivedExertion == nil)
        #expect(workout.source == WorkoutSource.manual.rawValue)
        #expect(workout.externalID == nil)
    }

    @Test func workoutCodableRoundTrip() throws {
        // Workout is a plain Codable value type; verify it round-trips
        // through JSON (the same machinery SwiftData uses for the inline
        // composite attribute).
        let original = Workout(
            durationSeconds: 1800,
            distanceMiles: 3.0,
            notes: "Felt great",
            perceivedExertion: 8,
            source: WorkoutSource.csv.rawValue,
            externalID: "abc"
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(Workout.self, from: data)
        #expect(decoded == original)
    }

    @Test func importBatchIDDefaultsToNilAndRoundTrips() throws {
        #expect(Workout().importBatchID == nil)
        let batchID = UUID()
        let original = Workout(externalID: "hk", importBatchID: batchID)
        let decoded = try JSONDecoder().decode(Workout.self, from: JSONEncoder().encode(original))
        #expect(decoded.importBatchID == batchID)
    }

    @Test func workoutJSONFromBeforeImportBatchIDStillDecodes() throws {
        let old = #"{"durationSeconds":60,"distanceMiles":1,"notes":"","source":"Manual"}"#
        let decoded = try JSONDecoder().decode(Workout.self, from: Data(old.utf8))
        #expect(decoded.importBatchID == nil)
        #expect(decoded.durationSeconds == 60)
    }

    @Test func nestedWorkoutPersistsOnExercise() throws {
        // Workout is not a model — it persists only as part of an Exercise.
        let context = try makeContext()
        let exercise = Exercise(
            name: "Morning Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date(),
            workout: Workout(
                durationSeconds: 1800,
                distanceMiles: 3.0,
                notes: "Felt great"
            )
        )
        context.insert(exercise)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.name == "Morning Run")
        #expect(fetched.first?.workout?.notes == "Felt great")
    }
}
