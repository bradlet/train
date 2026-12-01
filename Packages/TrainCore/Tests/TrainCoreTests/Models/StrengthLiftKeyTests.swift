//
//  StrengthLiftKeyTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - StrengthLiftKey Tests

struct StrengthLiftKeyTests {

    @Test func libraryIDWins() {
        #expect(StrengthLiftKey.make(libraryID: "barbell-bench-press", name: "Bench") == "barbell-bench-press")
    }

    @Test func unlinkedLiftsKeyByNormalisedName() {
        #expect(StrengthLiftKey.make(libraryID: nil, name: "  Zercher   Squat ") == "name:zercher squat")
        #expect(StrengthLiftKey.make(libraryID: "", name: "Zercher Squat") == "name:zercher squat")
        #expect(StrengthLiftKey.make(libraryID: nil, name: "zercher squat")
            == StrengthLiftKey.make(libraryID: nil, name: "ZERCHER SQUAT"))
    }

    @Test func boardSlotExposesItsLiftKey() {
        #expect(StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press").liftKey == "barbell-bench-press")
        #expect(StrengthExercise(name: "Sled Drag").liftKey == "name:sled drag")
    }
}
