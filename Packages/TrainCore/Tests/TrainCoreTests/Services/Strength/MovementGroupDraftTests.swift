//
//  MovementGroupDraftTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - MovementGroupDraft Tests

struct MovementGroupDraftTests {

    private func entry(_ id: String, _ pattern: MovementPattern?) -> LibraryExercise {
        LibraryExercise(id: id, name: id.capitalized, details: "", muscleGroup: .chest, equipment: "", difficulty: "Beginner", pattern: pattern)
    }

    @Test func deleteImpactNamesEachDayOnceInWeekOrder() {
        func card(_ day: Int) -> StrengthExercise {
            let card = StrengthExercise(name: "Row", groupID: "group-row")
            card.weekdayIndex = day
            return card
        }
        let symbols = Calendar.current.shortWeekdaySymbols
        let message = MovementGroupDraft.deleteImpact(cards: [card(4), card(1), card(4)])
        #expect(message?.hasPrefix("It's planned on \(symbols[1]) and \(symbols[4]).") == true)
        #expect(message?.contains("up next") == true)
        let three = MovementGroupDraft.deleteImpact(cards: [card(5), card(0), card(3)])
        #expect(three?.hasPrefix("It's planned on \(symbols[0]), \(symbols[3]) and \(symbols[5]).") == true)
    }

    @Test func deleteImpactIsNilWhenNothingPlansTheGroup() {
        #expect(MovementGroupDraft.deleteImpact(cards: []) == nil)
    }

    @Test func saveNeedsANameAndAMember() {
        var group = MovementGroup(id: "g", name: " ", members: [])
        #expect(!MovementGroupDraft.canSave(group))
        group.name = "Press"
        #expect(!MovementGroupDraft.canSave(group))
        group.members = [GroupMember(entry("bench", .horizontalPush))]
        #expect(MovementGroupDraft.canSave(group))
    }

    @Test func candidatesPutTheSamePatternFirstAndSkipMembers() {
        let library = [entry("zebra-press", .horizontalPush), entry("curl", nil), entry("bench", .horizontalPush), entry("apple-row", .horizontalPull)]
        let group = MovementGroup(id: "g", name: "Press", pattern: .horizontalPush, members: [GroupMember(entry("bench", .horizontalPush))])
        #expect(MovementGroupDraft.candidates(library, for: group).map(\.id) == ["zebra-press", "apple-row", "curl"])
        #expect(MovementGroupDraft.candidates(library, for: group, searchText: "ROW").map(\.id) == ["apple-row"])
    }

    @Test func switchingToOnePerBlockAnchorsAndClearsTheOverride() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        var group = MovementGroup(id: "g", name: "G", members: [])
        group.heldLiftKey = "bench"
        group.heldBlockIndex = 3
        MovementGroupDraft.setRotation(.onePerBlock, on: &group, now: now)
        #expect(group.rotationMode == .onePerBlock)
        #expect(group.blockAnchor == now)
        #expect(group.heldLiftKey == nil)
        MovementGroupDraft.setRotation(.onePerBlock, on: &group, now: now.addingTimeInterval(99))
        #expect(group.blockAnchor == now, "re-choosing the same mode keeps the anchor")
        MovementGroupDraft.setRotation(.shuffleWithinBlock, on: &group)
        #expect(group.rotationMode == .shuffleWithinBlock)
    }

    @Test func togglePausedPausesAndResumes() {
        var group = MovementGroup(id: "g", name: "G", members: [])
        MovementGroupDraft.togglePaused("bench", in: &group)
        #expect(group.pausedLiftKeys == ["bench"])
        MovementGroupDraft.togglePaused("bench", in: &group)
        #expect(group.pausedLiftKeys.isEmpty)
    }

    @Test func seedUsesTheCardsLiftAndTheBuiltInNameForItsPattern() {
        let bench = MovementGroupCatalog.bundledLibrary.first { $0.id == "barbell-bench-press" }
        let slot = StrengthExercise(name: "Barbell Bench Press", libraryExerciseID: "barbell-bench-press", muscleGroup: .chest)
        let group = MovementGroupDraft.seed(from: slot, entry: bench)
        #expect(group.name == "Chest Press")
        #expect(group.pattern == .horizontalPush)
        #expect(group.members.map(\.liftKey) == [slot.liftKey], "the card's history carries into the group")
        #expect(group.id.hasPrefix(MovementGroup.userPrefix))

        let custom = StrengthExercise(name: "Landmine Press", muscleGroup: .shoulders)
        let seeded = MovementGroupDraft.seed(from: custom, entry: nil)
        #expect(seeded.name == "Landmine Press")
        #expect(seeded.members.first?.liftKey == custom.liftKey)
    }
}
