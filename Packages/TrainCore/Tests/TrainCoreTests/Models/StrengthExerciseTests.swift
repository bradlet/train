//
//  StrengthExerciseTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - StrengthExercise Tests

struct StrengthExerciseTests {

    @Test func defaultValues() {
        let exercise = StrengthExercise(name: "Bench Press")
        #expect(exercise.name == "Bench Press")
        #expect(exercise.libraryExerciseID == nil)
        #expect(exercise.muscleGroup == .other)
        #expect(exercise.weekdayIndex == 0)
        #expect(exercise.isOffloaded == false)
        #expect(exercise.sortOrder == 0)
        #expect(exercise.notes == "")
        #expect(exercise.plannedSets == nil)
        #expect(exercise.plannedReps == nil)
        #expect(exercise.plannedSummary == nil)
    }

    @Test func plannedSummaryFormatsSetsByReps() {
        let exercise = StrengthExercise(name: "Bench Press", plannedSets: 3, plannedReps: 8)
        #expect(exercise.plannedSummary == "3×8")
    }

    @Test func plannedSummaryNilWhenEitherFieldMissing() {
        let setsOnly = StrengthExercise(name: "A", plannedSets: 3)
        #expect(setsOnly.plannedSummary == nil)
        let repsOnly = StrengthExercise(name: "B", plannedReps: 8)
        #expect(repsOnly.plannedSummary == nil)
    }

    @Test func plannedFieldsPersistInModelContainer() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        context.insert(StrengthExercise(name: "Front Squat", plannedSets: 5, plannedReps: 5))
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<StrengthExercise>())
        #expect(fetched.first?.plannedSets == 5)
        #expect(fetched.first?.plannedReps == 5)
        #expect(fetched.first?.plannedSummary == "5×5")
    }

    @Test func explicitInitPreservesValues() {
        let exercise = StrengthExercise(
            name: "Back Squat",
            libraryExerciseID: "back-squat",
            muscleGroup: .quads,
            weekdayIndex: 3,
            isOffloaded: true,
            sortOrder: 2,
            notes: "pause reps"
        )
        #expect(exercise.libraryExerciseID == "back-squat")
        #expect(exercise.muscleGroup == .quads)
        #expect(exercise.weekdayIndex == 3)
        #expect(exercise.isOffloaded == true)
        #expect(exercise.sortOrder == 2)
        #expect(exercise.notes == "pause reps")
    }

    @Test func persistsInModelContainer() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        let exercise = StrengthExercise(
            name: "Barbell Row",
            libraryExerciseID: "barbell-row",
            muscleGroup: .back,
            weekdayIndex: 5,
            sortOrder: 1
        )
        context.insert(exercise)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<StrengthExercise>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.name == "Barbell Row")
        #expect(fetched.first?.weekdayIndex == 5)
        #expect(fetched.first?.liftKey == "barbell-row")
    }

    @Test func retiresWithPlanIDDefaultsToNil() {
        #expect(StrengthExercise(name: "Bench Press").retiresWithPlanID == nil)
    }

    @Test func retiresWithPlanIDPersists() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let planID = UUID()
        let exercise = StrengthExercise(name: "Bench Press")
        exercise.retiresWithPlanID = planID
        #expect(exercise.retiresWithPlanID == planID)
        context.insert(exercise)
        try context.save()
        let fetched = try context.fetch(FetchDescriptor<StrengthExercise>())
        #expect(fetched.first?.retiresWithPlanID == planID)
    }
}
