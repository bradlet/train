//
//  ExerciseLibraryProviderTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Exercise Library Provider Tests

/// Test double returning a fixed list of entries, or throwing.
private struct FixedLibraryProvider: ExerciseLibraryProvider {
    let entries: [LibraryExercise]
    var shouldThrow = false

    func loadExercises() async throws -> [LibraryExercise] {
        if shouldThrow { throw ExerciseLibraryError.missingBundledCatalog }
        return entries
    }
}

struct ExerciseLibraryProviderTests {

    /// Helper building a minimal library entry.
    private func entry(id: String, name: String) -> LibraryExercise {
        LibraryExercise(
            id: id, name: name, details: "d",
            muscleGroup: .chest, equipment: "Barbell", difficulty: "Beginner"
        )
    }

    @Test func bundledCatalogLoadsAtLeastOneHundredUniqueExercises() async throws {
        let provider = BundledExerciseLibraryProvider()
        let exercises = try await provider.loadExercises()
        #expect(exercises.count >= 100)
        let ids = Set(exercises.map(\.id))
        #expect(ids.count == exercises.count, "library ids must be unique")
        for exercise in exercises {
            #expect(!exercise.name.isEmpty)
            #expect(!exercise.details.isEmpty)
            #expect(exercise.muscleGroup != .other, "bundled entries should have a known muscle group")
            #expect(!exercise.id.hasPrefix(UserLibraryExercise.idPrefix), "bundled ids must never collide with user entries")
        }
    }

    @Test func missingBundledCatalogThrows() async {
        let provider = BundledExerciseLibraryProvider(resourceName: "DoesNotExist")
        await #expect(throws: ExerciseLibraryError.missingBundledCatalog) {
            _ = try await provider.loadExercises()
        }
    }

    @Test func compositeMergesLaterProvidersOverEarlier() async throws {
        let bundled = FixedLibraryProvider(entries: [
            entry(id: "a", name: "Bundled A"),
            entry(id: "b", name: "Bundled B"),
        ])
        let server = FixedLibraryProvider(entries: [
            entry(id: "b", name: "Server B Override"),
            entry(id: "c", name: "Server C"),
        ])
        let composite = CompositeExerciseLibraryProvider(providers: [bundled, server])
        let merged = try await composite.loadExercises()
        #expect(merged.count == 3)
        #expect(merged.first(where: { $0.id == "b" })?.name == "Server B Override")
    }

    @Test func compositeSkipsFailingProviders() async throws {
        let good = FixedLibraryProvider(entries: [entry(id: "a", name: "A")])
        let bad = FixedLibraryProvider(entries: [], shouldThrow: true)
        let composite = CompositeExerciseLibraryProvider(providers: [good, bad])
        let merged = try await composite.loadExercises()
        #expect(merged.count == 1)
    }

    @Test func userLocalProviderReturnsEmptyForFreshStore() async throws {
        let container = TrainSchema.makeInMemoryContainer()
        let provider = UserLocalExerciseLibraryProvider(container: container)
        let exercises = try await provider.loadExercises()
        #expect(exercises.isEmpty)
    }

    @Test func userLocalProviderReturnsMappedEntries() async throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        context.insert(UserLibraryExercise(name: "Sled Push", muscleGroup: .quads, equipment: "Sled"))
        context.insert(UserLibraryExercise(name: "Landmine Press", muscleGroup: .shoulders))
        try context.save()

        let provider = UserLocalExerciseLibraryProvider(container: container)
        let exercises = try await provider.loadExercises()
        #expect(exercises.count == 2)
        let names = Set(exercises.map(\.name))
        #expect(names == ["Sled Push", "Landmine Press"])
        let allUserCreated = exercises.allSatisfy(\.isUserCreated)
        #expect(allUserCreated)
        let sledPush = exercises.first(where: { $0.name == "Sled Push" })
        #expect(sledPush?.muscleGroup == .quads)
        #expect(sledPush?.equipment == "Sled")
    }

    @Test func compositeMergesBundledAndUserEntries() async throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        context.insert(UserLibraryExercise(name: "Custom Carry", muscleGroup: .forearms))
        try context.save()

        let bundled = FixedLibraryProvider(entries: [entry(id: "a", name: "Bundled A")])
        let composite = CompositeExerciseLibraryProvider(providers: [
            bundled,
            UserLocalExerciseLibraryProvider(container: container),
        ])
        let merged = try await composite.loadExercises()
        let names = merged.map(\.name)
        #expect(names == ["Bundled A", "Custom Carry"], "merged entries sort by name")
    }
}
