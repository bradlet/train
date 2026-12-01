//
//  StrengthBoardInserterTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - StrengthBoardInserter Tests

struct StrengthBoardInserterTests {

    @Test func appendsAtLaneEndsSkippingDuplicatesAndCreatingLifts() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let existing = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", weekdayIndex: 1, sortOrder: 0)
        context.insert(existing)
        let cards = [
            StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", weekdayIndex: 1),
            StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press", weekdayIndex: 1),
            StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press", weekdayIndex: 3),
            StrengthExercise(name: "Rows", weekdayIndex: 3, groupID: "group-row"),
        ]
        cards[2].isOffloaded = true
        let outcome = StrengthBoardInserter.append(cards, all: [existing], liftMetric: { _ in .weight }, in: context)
        #expect(outcome.skipped == ["Back Squat"])
        #expect(outcome.inserted.map(\.name) == ["Bench", "Bench", "Rows"])
        #expect(cards[1].sortOrder == 1)
        #expect(cards[2].sortOrder == 0 && cards[2].isOffloaded == false)
        #expect(cards[3].sortOrder == 1)
        let lifts = try context.fetch(FetchDescriptor<StrengthLift>())
        #expect(lifts.map(\.liftKey) == ["barbell-bench-press"], "group cards create no lift; duplicates share one")
    }

    @Test func leavesLiftsAloneByDefault() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        StrengthBoardInserter.append([StrengthExercise(name: "Curl", weekdayIndex: 2)], all: [], in: context)
        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).count == 1)
    }
}
