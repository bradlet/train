//
//  ProgressPillsTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - ProgressPills Tests

struct ProgressPillsTests {

    private func exercise(_ type: ExerciseType) -> Exercise {
        Exercise(name: type.rawValue, type: type, durationSeconds: 1800, distanceMiles: 3, date: Date())
    }

    @Test func unsetFallsBackToTheFamiliesPresent() {
        let history = [exercise(.walk), exercise(.tempoRun), exercise(.bike)]
        #expect(ProgressPills.pinned(raw: "", exercises: history) == [.family(.running), .family(.bike), .family(.walk)])
        #expect(ProgressPills.defaultPills(in: []) == [])
    }

    @Test func encodedPillsRoundTripInOrder() {
        let pills: [TrainingScope] = [.type(.tempoRun), .family(.walk), .family(.running)]
        #expect(ProgressPills.pinned(raw: ProgressPills.encoded(pills), exercises: []) == pills)
    }

    @Test func anExplicitlyEmptyRowStaysEmpty() {
        let raw = ProgressPills.encoded([])
        #expect(raw == "[]")
        #expect(ProgressPills.pinned(raw: raw, exercises: [exercise(.easyRun)]).isEmpty)
    }

    @Test func unknownDuplicateAndFixedValuesAreDropped() {
        let raw = #"["family:Running","type:Teleport","family:Running","training","all","type:Tempo Run"]"#
        #expect(ProgressPills.pinned(raw: raw, exercises: []) == [.family(.running), .type(.tempoRun)])
    }

    @Test func unreadableStorageFallsBackToTheDefault() {
        #expect(ProgressPills.pinned(raw: "not json", exercises: [exercise(.swim)]) == [.family(.swim)])
    }

    @Test func trainingAndAllAreNeverStored() {
        #expect(ProgressPills.encoded([.training, .all, .family(.bike)]) == #"["family:Bike"]"#)
    }

    @Test func togglePinsAtTheEndAndUnpins() {
        var pills: [TrainingScope] = [.family(.running)]
        pills = ProgressPills.toggled(.type(.tempoRun), in: pills)
        #expect(pills == [.family(.running), .type(.tempoRun)])
        pills = ProgressPills.toggled(.family(.running), in: pills)
        #expect(pills == [.type(.tempoRun)])
        #expect(ProgressPills.toggled(.all, in: pills) == pills, "fixed pills can't be toggled")
    }

    @Test func moveFollowsListOnMoveSemantics() {
        let pills: [TrainingScope] = [.family(.running), .family(.bike), .family(.walk)]
        #expect(ProgressPills.moved(pills, from: [0], to: 3) == [.family(.bike), .family(.walk), .family(.running)])
        #expect(ProgressPills.moved(pills, from: [2], to: 0) == [.family(.walk), .family(.running), .family(.bike)])
        #expect(ProgressPills.moved(pills, from: [1], to: 1) == pills)
    }

    @Test func selectionSurvivesOnlyWhileItsPillIsShown() {
        let pills: [TrainingScope] = [.family(.running), .type(.walk)]
        #expect(ProgressPills.selection(keeping: .training, pinned: []) == .training)
        #expect(ProgressPills.selection(keeping: .all, pinned: []) == .all)
        #expect(ProgressPills.selection(keeping: .family(.running), pinned: pills) == .family(.running))
        #expect(ProgressPills.selection(keeping: .family(.bike), pinned: pills) == .training)
        #expect(ProgressPills.selection(keeping: .type(.walk), pinned: pills) == .type(.walk))
        #expect(ProgressPills.selection(keeping: .type(.tempoRun), pinned: pills) == .type(.tempoRun), "drilled in from a pinned family")
        #expect(ProgressPills.selection(keeping: .type(.bike), pinned: pills) == .training)
    }
}
