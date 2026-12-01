//
//  FavoriteWorkoutEditorTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - FavoriteWorkoutEditor Tests

struct FavoriteWorkoutEditorTests {

    @Test func makeTrimsNameConvertsUnitsAndSaves() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        let values = FavoriteFormValues(
            name: "  Track 6x800  ", type: .intervalRun, durationSeconds: 3000,
            displayDistance: 8.0467, countsTowardTraining: true
        )
        let favorite = try #require(try FavoriteWorkoutEditor.make(from: values, metric: true, in: context))
        #expect(favorite.name == "Track 6x800")
        #expect(favorite.type == .intervalRun)
        #expect(abs(favorite.distanceMiles - 5) < 0.001)
        #expect(favorite.durationSeconds == 3000)

        let fetched = try context.fetch(FetchDescriptor<FavoriteWorkout>())
        #expect(fetched.count == 1)
    }

    @Test func makeRejectsBlankName() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        let favorite = try FavoriteWorkoutEditor.make(
            from: FavoriteFormValues(name: "  \n "), metric: false, in: context
        )
        #expect(favorite == nil)
        #expect(try context.fetch(FetchDescriptor<FavoriteWorkout>()).isEmpty)
    }

    @Test func makeAppendsAfterHighestSortOrder() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        let first = try #require(try FavoriteWorkoutEditor.make(
            from: FavoriteFormValues(name: "A"), metric: false, in: context
        ))
        context.insert(FavoriteWorkout(name: "Gap", sortOrder: 7))
        let last = try #require(try FavoriteWorkoutEditor.make(
            from: FavoriteFormValues(name: "B"), metric: false, in: context
        ))
        #expect(first.sortOrder == 0)
        #expect(last.sortOrder == 8)
    }

    @Test func updateOverwritesFields() {
        let favorite = FavoriteWorkout(name: "Old", type: .run, distanceMiles: 3, durationSeconds: 1500)
        let updated = FavoriteWorkoutEditor.update(
            favorite,
            with: FavoriteFormValues(
                name: " New ", type: .hike, durationSeconds: 5400,
                displayDistance: nil, countsTowardTraining: false
            ),
            metric: false
        )
        #expect(updated)
        #expect(favorite.name == "New")
        #expect(favorite.type == .hike)
        #expect(favorite.distanceMiles == 0)
        #expect(favorite.durationSeconds == 5400)
        #expect(!favorite.countsTowardTraining)
    }

    @Test func updateRejectsBlankNameAndLeavesFavoriteUntouched() {
        let favorite = FavoriteWorkout(name: "Keep", distanceMiles: 3)
        let updated = FavoriteWorkoutEditor.update(
            favorite, with: FavoriteFormValues(name: " ", displayDistance: 9), metric: false
        )
        #expect(!updated)
        #expect(favorite.name == "Keep")
        #expect(favorite.distanceMiles == 3)
    }

    @Test func deleteRemovesOnlyThatFavorite() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        let keep = FavoriteWorkout(name: "Keep")
        let remove = FavoriteWorkout(name: "Remove")
        context.insert(keep)
        context.insert(remove)
        try context.save()

        try FavoriteWorkoutEditor.delete(remove, in: context)

        let fetched = try context.fetch(FetchDescriptor<FavoriteWorkout>())
        #expect(fetched.map(\.name) == ["Keep"])
    }

    @Test func moveRenumbersSortOrderToNewPositions() {
        let a = FavoriteWorkout(name: "A", sortOrder: 0)
        let b = FavoriteWorkout(name: "B", sortOrder: 4)
        let c = FavoriteWorkout(name: "C", sortOrder: 4)
        FavoriteWorkoutEditor.move([a, b, c], fromOffsets: IndexSet(integer: 2), toOffset: 0)
        #expect(c.sortOrder == 0)
        #expect(a.sortOrder == 1)
        #expect(b.sortOrder == 2)
    }

    @Test func moveWithEmptyListIsNoOp() {
        FavoriteWorkoutEditor.move([], fromOffsets: IndexSet(), toOffset: 0)
    }
}
