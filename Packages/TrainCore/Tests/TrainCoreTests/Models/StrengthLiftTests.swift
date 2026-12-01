//
//  StrengthLiftTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - StrengthLift Tests

struct StrengthLiftTests {

    @Test func defaultValues() {
        let lift = StrengthLift(liftKey: "name:l-sit", name: "L-Sit")
        #expect(lift.libraryExerciseID == nil)
        #expect(lift.muscleGroup == .other)
        #expect(lift.primaryMetric == .weight)
    }

    @Test func explicitInitAndPersistence() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        context.insert(StrengthLift(
            liftKey: "plank", name: "Plank", libraryExerciseID: "plank",
            muscleGroup: .core, primaryMetric: .time
        ))
        try context.save()
        let lift = try #require(try ModelContext(container).fetch(FetchDescriptor<StrengthLift>()).first)
        #expect(lift.liftKey == "plank")
        #expect(lift.name == "Plank")
        #expect(lift.libraryExerciseID == "plank")
        #expect(lift.muscleGroup == .core)
        #expect(lift.primaryMetric == .time)
    }
}
