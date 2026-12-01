//
//  ExerciseModelTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Exercise Model Tests

struct ExerciseModelTests {

    /// Creates a fresh in-memory container for each test.
    private func makeContext() throws -> ModelContext {
        let container = TrainSchema.makeInMemoryContainer()
        return ModelContext(container)
    }

    @Test func exerciseInitPreservesDateTimeComponent() {
        // The merged Exercise no longer normalizes the date to midnight — it
        // stores the full timestamp it was given so the History tab can show
        // time-of-day.
        let date = Calendar.current.date(
            bySettingHour: 15, minute: 30, second: 45,
            of: Date()
        )!
        let exercise = Exercise(
            name: "Test Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: date
        )
        let cal = Calendar.current
        #expect(cal.component(.hour, from: exercise.date) == 15)
        #expect(cal.component(.minute, from: exercise.date) == 30)
        #expect(cal.component(.second, from: exercise.date) == 45)
    }

    @Test func exerciseDefaultValues() {
        let exercise = Exercise(
            name: "Morning 5K",
            type: .easyRun,
            durationSeconds: 1500,
            distanceMiles: 3.1,
            date: Date()
        )
        #expect(exercise.name == "Morning 5K")
        #expect(exercise.type == .easyRun)
        #expect(exercise.durationSeconds == 1500)
        #expect(exercise.distanceMiles == 3.1)
        #expect(exercise.notes == "")
        // A freshly planned exercise has no recorded workout and counts
        // toward mileage totals.
        #expect(exercise.workout == nil)
        #expect(exercise.isCompleted == false)
        #expect(exercise.countsTowardTraining == true)
    }

    @Test func settingWorkoutMarksExerciseCompleted() {
        let exercise = Exercise(
            name: "Morning 5K",
            type: .easyRun,
            durationSeconds: 1500,
            distanceMiles: 3.1,
            date: Date()
        )
        #expect(exercise.isCompleted == false)

        exercise.workout = Workout(durationSeconds: 1500, distanceMiles: 3.1, perceivedExertion: 7)
        #expect(exercise.isCompleted == true)
    }

    @Test func exercisePersistence() throws {
        let context = try makeContext()
        let exercise = Exercise(
            name: "Tempo Run",
            type: .tempoRun,
            durationSeconds: 2400,
            distanceMiles: 5.0,
            date: Date()
        )
        context.insert(exercise)
        try context.save()

        let descriptor = FetchDescriptor<Exercise>()
        let fetched = try context.fetch(descriptor)
        #expect(fetched.count == 1)
        #expect(fetched.first?.name == "Tempo Run")
        #expect(fetched.first?.type == .tempoRun)
    }

    @Test func nestedWorkoutRoundTripsThroughSwiftData() throws {
        // The recorded workout is stored inline as a Codable composite
        // attribute (no second table). Verify every nested field survives a
        // save + fetch cycle.
        let context = try makeContext()
        let exercise = Exercise(
            name: "Long Run",
            type: .longRun,
            durationSeconds: 3600,
            distanceMiles: 8.0,
            date: Date(),
            workout: Workout(
                durationSeconds: 3550,
                distanceMiles: 8.2,
                notes: "negative split",
                perceivedExertion: 9,
                source: WorkoutSource.appleHealth.rawValue,
                externalID: "hk-uuid-123"
            )
        )
        context.insert(exercise)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.count == 1)
        let workout = try #require(fetched.first?.workout)
        #expect(workout.durationSeconds == 3550)
        #expect(workout.distanceMiles == 8.2)
        #expect(workout.notes == "negative split")
        #expect(workout.perceivedExertion == 9)
        #expect(workout.source == WorkoutSource.appleHealth.rawValue)
        #expect(workout.externalID == "hk-uuid-123")
        #expect(fetched.first?.isCompleted == true)
    }

    @Test func completedVsPlannedFilteringInMemory() throws {
        let context = try makeContext()
        let planned1 = Exercise(name: "Planned A", type: .run, durationSeconds: 1800, distanceMiles: 3.0, date: Date())
        let planned2 = Exercise(name: "Planned B", type: .easyRun, durationSeconds: 2400, distanceMiles: 4.0, date: Date())
        let completed1 = Exercise(
            name: "Done A", type: .tempoRun, durationSeconds: 2400, distanceMiles: 5.0, date: Date(),
            workout: Workout(durationSeconds: 2400, distanceMiles: 5.0, perceivedExertion: 7)
        )
        let completed2 = Exercise(
            name: "Done B", type: .longRun, durationSeconds: 3600, distanceMiles: 8.0, date: Date(),
            workout: Workout(durationSeconds: 3600, distanceMiles: 8.0, perceivedExertion: 8)
        )
        for e in [planned1, completed1, planned2, completed2] { context.insert(e) }
        try context.save()

        let all = try context.fetch(FetchDescriptor<Exercise>())
        let completed = all.filter { $0.workout != nil }
        #expect(completed.count == 2)
        #expect(Set(completed.map(\.name)) == ["Done A", "Done B"])
    }
}
