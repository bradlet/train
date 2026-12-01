//
//  ExerciseCascadeDeleteTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Exercise Cascade Delete Tests

struct ExerciseCascadeDeleteTests {

    private func makeContext() throws -> ModelContext {
        let container = TrainSchema.makeInMemoryContainer()
        return ModelContext(container)
    }

    @Test func deleteCompletedExerciseRemovesItAndItsInlineWorkout() throws {
        // The recorded workout is inline on the exercise (no second table), so
        // deleting the exercise removes its recorded data in one step.
        let context = try makeContext()
        let exercise = Exercise(
            name: "Tempo Run",
            type: .tempoRun,
            durationSeconds: 2400,
            distanceMiles: 5.0,
            date: Date(),
            workout: Workout(durationSeconds: 2400, distanceMiles: 5.0, perceivedExertion: 7)
        )
        context.insert(exercise)
        try context.save()

        #expect(exercise.isCompleted)

        context.delete(exercise)
        try context.save()

        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        #expect(exercises.isEmpty)
    }

    @Test func deletePlannedOnlyExercise() throws {
        let context = try makeContext()
        let exercise = Exercise(
            name: "Easy Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date()
        )
        context.insert(exercise)
        try context.save()

        #expect(exercise.workout == nil)

        context.delete(exercise)
        try context.save()

        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        #expect(exercises.isEmpty)
    }

    @Test func clearingWorkoutRevertsToPlannedOnly() throws {
        // Equivalent of "un-recording" — drop the inline workout while keeping
        // the planned exercise.
        let context = try makeContext()
        let exercise = Exercise(
            name: "Long Run",
            type: .longRun,
            durationSeconds: 3600,
            distanceMiles: 8.0,
            date: Date(),
            workout: Workout(durationSeconds: 3600, distanceMiles: 8.0, perceivedExertion: 8)
        )
        context.insert(exercise)
        try context.save()
        #expect(exercise.isCompleted)

        exercise.workout = nil
        try context.save()

        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        #expect(exercises.count == 1, "Exercise itself is preserved")
        #expect(exercises.first?.isCompleted == false, "Recorded workout cleared")
    }

}
