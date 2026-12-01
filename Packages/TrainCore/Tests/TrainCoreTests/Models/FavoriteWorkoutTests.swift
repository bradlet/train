//
//  FavoriteWorkoutTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - FavoriteWorkout Tests

struct FavoriteWorkoutTests {

    @Test func defaultValues() {
        let favorite = FavoriteWorkout(name: "Easy Loop")
        #expect(favorite.name == "Easy Loop")
        #expect(favorite.type == .run)
        #expect(favorite.distanceMiles == 0)
        #expect(favorite.durationSeconds == 0)
        #expect(favorite.countsTowardTraining)
        #expect(favorite.sortOrder == 0)
    }

    @Test func generatedIDsAreUnique() {
        #expect(FavoriteWorkout(name: "A").id != FavoriteWorkout(name: "A").id)
    }

    @Test func explicitInitPreservesValues() {
        let favorite = FavoriteWorkout(
            name: "Trail Hike",
            type: .hike,
            distanceMiles: 6.5,
            durationSeconds: 7200,
            countsTowardTraining: false,
            sortOrder: 3
        )
        #expect(favorite.name == "Trail Hike")
        #expect(favorite.type == .hike)
        #expect(favorite.distanceMiles == 6.5)
        #expect(favorite.durationSeconds == 7200)
        #expect(!favorite.countsTowardTraining)
        #expect(favorite.sortOrder == 3)
    }

    @Test func persistsInModelContainer() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        context.insert(FavoriteWorkout(
            name: "Tempo Tuesday",
            type: .tempoRun,
            distanceMiles: 5,
            durationSeconds: 2400,
            countsTowardTraining: true,
            sortOrder: 1
        ))
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<FavoriteWorkout>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.name == "Tempo Tuesday")
        #expect(fetched.first?.type == .tempoRun)
        #expect(fetched.first?.distanceMiles == 5)
        #expect(fetched.first?.durationSeconds == 2400)
        #expect(fetched.first?.sortOrder == 1)
    }

    @Test func targetSummaryJoinsSetTargets() {
        let favorite = FavoriteWorkout(name: "Loop", distanceMiles: 5, durationSeconds: 2700)
        #expect(favorite.targetSummary(metric: false) == "5.0 mi · 45:00")
        #expect(favorite.targetSummary(metric: true) == "8.05 km · 45:00")
    }

    @Test func targetSummaryOmitsUnsetTargets() {
        #expect(FavoriteWorkout(name: "Swim", durationSeconds: 1800).targetSummary(metric: false) == "30:00")
        #expect(FavoriteWorkout(name: "Ride", distanceMiles: 20).targetSummary(metric: false) == "20.0 mi")
        #expect(FavoriteWorkout(name: "Blank").targetSummary(metric: false) == "")
    }
}
