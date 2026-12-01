//
//  ExerciseDifficultyTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - ExerciseDifficulty Tests

struct ExerciseDifficultyTests {

    @Test func currentLabelsReadAsThemselves() {
        for level in ExerciseDifficulty.allCases {
            #expect(ExerciseDifficulty(label: level.rawValue) == level)
        }
    }

    @Test func legacyLabelsMapOntoTheNewLevels() {
        #expect(ExerciseDifficulty(label: "Beginner") == .foundational)
        #expect(ExerciseDifficulty(label: "Intermediate") == .building)
        #expect(ExerciseDifficulty(label: "Advanced") == .challenging)
    }

    @Test func matchingIgnoresCaseAndWhitespace() {
        #expect(ExerciseDifficulty(label: " challenging ") == .challenging)
        #expect(ExerciseDifficulty(label: "ADVANCED") == .challenging)
    }

    @Test func unknownLabelsAreFoundational() {
        #expect(ExerciseDifficulty(label: "Expert") == .foundational)
        #expect(ExerciseDifficulty(label: "") == .foundational)
    }

    @Test func orderAndSummaries() {
        #expect(ExerciseDifficulty.allCases.map(\.rawValue) == ["Foundational", "Building", "Challenging"])
        for level in ExerciseDifficulty.allCases {
            #expect(!level.summary.isEmpty)
        }
    }

    @Test func libraryEntryInitNormalisesLegacyLabels() {
        let entry = LibraryExercise(id: "a", name: "A", details: "", muscleGroup: .chest, equipment: "", difficulty: "Advanced")
        #expect(entry.difficulty == "Challenging")
        #expect(entry.difficultyLevel == .challenging)
    }
}
