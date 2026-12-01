//
//  ExerciseMileageCountingTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Exercise Mileage Counting Tests

struct ExerciseMileageCountingTests {

    private func makeContext() throws -> ModelContext {
        let container = TrainSchema.makeInMemoryContainer()
        return ModelContext(container)
    }

    @Test func countsTowardTrainingDefaultsTrue() {
        let exercise = Exercise(
            name: "Morning Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date()
        )
        #expect(exercise.countsTowardTraining == true)
    }

    @Test func countsTowardTrainingCanBeSetFalse() {
        let exercise = Exercise(
            name: "Lunch Walk",
            type: .other,
            durationSeconds: 1200,
            distanceMiles: 1.0,
            date: Date(),
            countsTowardTraining: false
        )
        #expect(exercise.countsTowardTraining == false)
    }

    @Test func countsTowardTrainingPersistsThroughSwiftData() throws {
        let context = try makeContext()
        let walk = Exercise(
            name: "Evening Walk",
            type: .other,
            durationSeconds: 1800,
            distanceMiles: 1.5,
            date: Date(),
            countsTowardTraining: false,
            workout: Workout(durationSeconds: 1800, distanceMiles: 1.5)
        )
        let run = Exercise(
            name: "Tempo Run",
            type: .tempoRun,
            durationSeconds: 2400,
            distanceMiles: 5.0,
            date: Date(),
            workout: Workout(durationSeconds: 2400, distanceMiles: 5.0)
        )
        context.insert(walk)
        context.insert(run)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.count == 2)
        #expect(fetched.first { $0.name == "Evening Walk" }?.countsTowardTraining == false)
        #expect(fetched.first { $0.name == "Tempo Run" }?.countsTowardTraining == true)
    }
}
