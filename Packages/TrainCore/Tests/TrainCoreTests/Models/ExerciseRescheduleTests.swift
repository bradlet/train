//
//  ExerciseRescheduleTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Exercise Reschedule Tests

struct ExerciseRescheduleTests {

    private func makeContext() throws -> ModelContext {
        let container = TrainSchema.makeInMemoryContainer()
        return ModelContext(container)
    }

    @Test func rescheduleUpdatesExerciseDate() throws {
        // With the merged model the recorded data is inline, so rescheduling
        // is just a write to the exercise's single `date`.
        let context = try makeContext()
        let weekStart = Date().startOfWeek
        let exercise = Exercise(
            name: "Easy Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: weekStart,
            workout: Workout(durationSeconds: 1800, distanceMiles: 3.0, perceivedExertion: 6)
        )
        context.insert(exercise)
        try context.save()

        let wednesday = Calendar.current.date(byAdding: .day, value: 2, to: weekStart)!.startOfDay
        exercise.date = wednesday
        try context.save()

        #expect(exercise.date == wednesday)
        // The recorded workout rides along on the exercise — its single date
        // moved with it.
        #expect(exercise.workout != nil)
    }

    @Test func rescheduleKeepsSeriesMembership() throws {
        // Dragging a series member to another day moves its date but leaves
        // it in the series — date-keyed scopes handle the new position.
        let context = try makeContext()
        let weekStart = Date().startOfWeek
        let seriesID = UUID()
        let exercise = Exercise(
            name: "Series Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: weekStart,
            seriesID: seriesID
        )
        context.insert(exercise)
        try context.save()

        let thursday = Calendar.current.date(byAdding: .day, value: 3, to: weekStart)!.startOfDay
        exercise.date = thursday
        try context.save()

        #expect(exercise.date == thursday)
        #expect(exercise.seriesID == seriesID)
    }
}
