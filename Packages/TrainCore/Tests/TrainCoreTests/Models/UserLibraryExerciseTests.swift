//
//  UserLibraryExerciseTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - UserLibraryExercise Tests

struct UserLibraryExerciseTests {

    @Test func defaultValues() {
        let exercise = UserLibraryExercise(name: "Weighted Dips")
        #expect(exercise.id.hasPrefix(UserLibraryExercise.idPrefix))
        #expect(exercise.name == "Weighted Dips")
        #expect(exercise.details == "")
        #expect(exercise.muscleGroup == .other)
        #expect(exercise.secondaryMuscleGroups.isEmpty)
        #expect(exercise.equipment == "")
        #expect(exercise.difficulty == "Foundational")
        #expect(exercise.primaryMetric == .weight)
    }

    @Test func primaryMetricIsSetAndMappedToTheLibraryEntry() {
        let exercise = UserLibraryExercise(name: "Farmer Carry", primaryMetric: .distance)
        #expect(exercise.primaryMetric == .distance)
        #expect(exercise.libraryEntry.primaryMetric == .distance)
        exercise.primaryMetric = .time
        #expect(exercise.libraryEntry.primaryMetric == .time)
    }

    @Test func primaryMetricPersists() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        context.insert(UserLibraryExercise(name: "L-Sit", primaryMetric: .time))
        try context.save()
        let fetched = try ModelContext(container).fetch(FetchDescriptor<UserLibraryExercise>())
        #expect(fetched.first?.primaryMetric == .time)
    }

    @Test func generatedIDsAreUnique() {
        let first = UserLibraryExercise(name: "A")
        let second = UserLibraryExercise(name: "A")
        #expect(first.id != second.id)
    }

    @Test func explicitInitPreservesValues() {
        let exercise = UserLibraryExercise(
            name: "Landmine Press",
            details: "Press the barbell end from the shoulder.",
            muscleGroup: .shoulders,
            secondaryMuscleGroups: [.triceps, .core],
            equipment: "Barbell",
            difficulty: "Intermediate"
        )
        #expect(exercise.name == "Landmine Press")
        #expect(exercise.details == "Press the barbell end from the shoulder.")
        #expect(exercise.muscleGroup == .shoulders)
        #expect(exercise.secondaryMuscleGroups == [.triceps, .core])
        #expect(exercise.equipment == "Barbell")
        #expect(exercise.difficulty == "Intermediate") // legacy rows keep their stored label…
        #expect(exercise.difficultyLevel == .building)  // …and read as the new level
    }

    @Test func secondaryMuscleGroupsRoundTripThroughBackingData() {
        let exercise = UserLibraryExercise(name: "Zercher Squat")
        exercise.secondaryMuscleGroups = [.core, .glutes]
        #expect(exercise.secondaryMuscleGroups == [.core, .glutes])
        exercise.secondaryMuscleGroups = []
        #expect(exercise.secondaryMuscleGroups.isEmpty)
    }

    @Test func libraryEntryMapsAllFields() {
        let exercise = UserLibraryExercise(
            name: "Landmine Press",
            details: "Press the barbell end from the shoulder.",
            muscleGroup: .shoulders,
            secondaryMuscleGroups: [.triceps],
            equipment: "Barbell",
            difficulty: "Advanced"
        )
        let entry = exercise.libraryEntry
        #expect(entry.id == exercise.id)
        #expect(entry.name == "Landmine Press")
        #expect(entry.details == "Press the barbell end from the shoulder.")
        #expect(entry.muscleGroup == .shoulders)
        #expect(entry.secondaryMuscleGroups == [.triceps])
        #expect(entry.equipment == "Barbell")
        #expect(entry.difficulty == "Challenging")
    }

    @Test func persistsInModelContainer() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        let exercise = UserLibraryExercise(
            name: "Sled Push",
            details: "Drive the sled forward.",
            muscleGroup: .quads,
            secondaryMuscleGroups: [.glutes, .calves],
            equipment: "Sled",
            difficulty: "Intermediate"
        )
        context.insert(exercise)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<UserLibraryExercise>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.name == "Sled Push")
        #expect(fetched.first?.muscleGroup == .quads)
        #expect(fetched.first?.secondaryMuscleGroups == [.glutes, .calves])
        #expect(fetched.first?.equipment == "Sled")
    }

    @Test func isUserCreatedDetectsPrefix() {
        let user = UserLibraryExercise(name: "Custom Move")
        #expect(user.libraryEntry.isUserCreated)
        let bundled = LibraryExercise(
            id: "barbell-bench-press", name: "Barbell Bench Press", details: "d",
            muscleGroup: .chest, equipment: "Barbell", difficulty: "Intermediate"
        )
        #expect(!bundled.isUserCreated)
    }

    // MARK: Form guide (#42)

    @Test func guideListsDefaultToEmpty() {
        let exercise = UserLibraryExercise(name: "Custom")
        #expect(exercise.steps.isEmpty)
        #expect(exercise.cues.isEmpty)
        #expect(exercise.commonMistakes.isEmpty)
        #expect(!exercise.libraryEntry.hasGuide)
    }

    @Test func guideListsAreSetAndMappedToTheLibraryEntry() {
        let exercise = UserLibraryExercise(name: "Custom", steps: ["One", "Two"], cues: ["Brace"], commonMistakes: ["Rushing"])
        exercise.steps.append("Three")
        let entry = exercise.libraryEntry
        #expect(entry.steps == ["One", "Two", "Three"])
        #expect(entry.cues == ["Brace"])
        #expect(entry.commonMistakes == ["Rushing"])
        exercise.cues = []
        #expect(exercise.cues.isEmpty)
    }

    @Test func guideListsPersist() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        context.insert(UserLibraryExercise(name: "Custom", steps: ["One", "Two", "Three"], cues: ["Brace"], commonMistakes: ["Rushing"]))
        try context.save()
        let fetched = try #require(try ModelContext(container).fetch(FetchDescriptor<UserLibraryExercise>()).first)
        #expect(fetched.steps == ["One", "Two", "Three"])
        #expect(fetched.cues == ["Brace"])
        #expect(fetched.commonMistakes == ["Rushing"])
    }
}
