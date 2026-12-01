//
//  StrengthSlotResolverTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - StrengthSlotResolver Tests

struct StrengthSlotResolverTests {

    @Test func singleCardsTargetTheirOwnLift() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let bench = StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press")
        context.insert(bench)
        let target = StrengthSlotResolver.target(for: bench, in: context, firstWeekday: 2)
        #expect(target == LiftTarget(slot: bench))
        #expect(target.liftKey == "barbell-bench-press")
    }

    @Test func groupCardsTargetTheirUpNextMember() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let card = StrengthExercise(name: "Chest Press", weekdayIndex: 1, groupID: "group-chest-press")
        context.insert(card)
        // Bench was done, so the next never-done member comes up.
        context.insert(StrengthRecord(liftKey: "barbell-bench-press", date: Date(), value: 185))
        let target = StrengthSlotResolver.target(for: card, in: context, firstWeekday: 2)
        #expect(target.liftKey == "incline-barbell-bench-press")
        #expect(target.name == "Incline Barbell Bench Press")
    }

    @Test func anEditedBuiltInWins() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        var edited = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-chest-press" })
        edited.pausedLiftKeys = ["barbell-bench-press"]
        MovementGroupStore.save(edited, in: context)
        let card = StrengthExercise(name: "Chest Press", weekdayIndex: 1, groupID: "group-chest-press")
        context.insert(card)
        #expect(StrengthSlotResolver.target(for: card, in: context, firstWeekday: 2).liftKey == "incline-barbell-bench-press")
    }

    @Test func groupMembersGetTheirLibraryMetricWhenCreated() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let member = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-core" }?.members.first)
        #expect(member.libraryID == "plank")
        let lift = StrengthLiftRegistry.findOrCreate(for: LiftTarget(member: member), metric: member.primaryMetric, in: context)
        #expect(lift.primaryMetric == .time)
        #expect(StrengthPrefill.resolve(for: LiftTarget(member: member), in: context).metric == .time)
    }
}
