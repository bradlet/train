//
//  MuscleBalanceTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - MuscleBalance Tests

struct MuscleBalanceTests {

    private let groups = StrengthSlotResolver.byID(MovementGroupCatalog.bundled)
    private let library = MuscleBalance.bundledLibraryByID

    private func card(_ name: String, muscle: MuscleGroup = .other, library id: String? = nil, group: String? = nil, offloaded: Bool = false) -> StrengthExercise {
        StrengthExercise(name: name, libraryExerciseID: id, muscleGroup: muscle, isOffloaded: offloaded, groupID: group)
    }

    @Test func patternsMapToRegions() {
        #expect(MuscleBalance.regions(for: .verticalPush) == [.push])
        #expect(MuscleBalance.regions(for: .hinge) == [.legsBack])
        #expect(MuscleBalance.regions(for: .singleLeg) == [.legsFront, .legsBack])
        #expect(MuscleBalance.regions(for: MovementPattern.core) == [.core])
    }

    @Test func aCardUsesItsGroupThenLibraryPatternThenMuscle() {
        #expect(MuscleBalance.regions(for: card("Squat", group: "group-squat"), groups: groups, library: library) == [.legsFront])
        // Romanian Deadlift is a Hamstrings entry with the hinge pattern.
        #expect(MuscleBalance.regions(for: card("RDL", muscle: .quads, library: "romanian-deadlift"), groups: groups, library: library) == [.legsBack])
        #expect(MuscleBalance.regions(for: card("Curl", muscle: .biceps), groups: groups, library: library) == [.pull])
        #expect(MuscleBalance.regions(for: card("Mystery"), groups: groups, library: library).isEmpty)
    }

    @Test func coverageIgnoresOffloadedCards() {
        let cards = [
            card("Bench", library: "barbell-bench-press"),
            card("Plank", library: "plank"),
            card("Row", library: "barbell-row", offloaded: true),
        ]
        #expect(MuscleBalance.covered(cards, groups: groups, library: library) == [.push, .core])
        #expect(MuscleBalance.covered([], groups: groups, library: library).isEmpty)
    }

    @Test func fullBodyCoversEveryLimbRegion() {
        #expect(MuscleBalance.regions(for: .fullBody) == [.push, .pull, .legsFront, .legsBack])
    }
}
