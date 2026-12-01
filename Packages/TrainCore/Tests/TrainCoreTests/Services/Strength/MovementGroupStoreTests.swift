//
//  MovementGroupStoreTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - MovementGroupStore Tests

struct MovementGroupStoreTests {

    @Test func savingABuiltInCopiesItOnceAndUpdatesInPlace() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        var group = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-row" })
        group.name = "Rows"
        MovementGroupStore.save(group, in: context)
        group.name = "My Rows"
        MovementGroupStore.save(group, in: context)
        let rows = try context.fetch(FetchDescriptor<UserMovementGroup>())
        #expect(rows.count == 1)
        #expect(rows[0].group.name == "My Rows")
        #expect(StrengthSlotResolver.groups(in: context)["group-row"]?.name == "My Rows")
    }

    @Test func savingRenamesTheGroupsCards() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let card = StrengthExercise(name: "Row", groupID: "group-row")
        context.insert(card)
        var group = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-row" })
        group.name = "Pulls"
        MovementGroupStore.save(group, in: context)
        #expect(card.name == "Pulls")
    }

    @Test func assignTurnsACardIntoAGroupCard() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let card = StrengthExercise(name: "Barbell Bench Press", libraryExerciseID: "barbell-bench-press", muscleGroup: .chest)
        context.insert(card)
        let group = MovementGroupDraft.seed(from: card, entry: MovementGroupCatalog.bundledLibrary.first { $0.id == "barbell-bench-press" })
        MovementGroupStore.assign(group, to: card, in: context)
        #expect(card.groupID == group.id)
        #expect(card.name == "Chest Press")
        #expect(card.libraryExerciseID == nil)
        #expect(try context.fetch(FetchDescriptor<UserMovementGroup>()).count == 1)
    }

    @Test func revertDeletesOnlyBuiltInCopies() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let builtIn = try #require(MovementGroupCatalog.bundled.first)
        MovementGroupStore.save(builtIn, in: context)
        let own = MovementGroup(id: MovementGroup.userPrefix + "x", name: "Mine", members: builtIn.members)
        MovementGroupStore.save(own, in: context)
        MovementGroupStore.revert(builtIn.id, in: context)
        MovementGroupStore.revert(own.id, in: context)
        let left = try context.fetch(FetchDescriptor<UserMovementGroup>()).map(\.groupID)
        #expect(left == [own.id])
    }

    // MARK: Delete (defaults are ordinary groups)

    @Test func deletingADefaultTombstonesIt() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        MovementGroupStore.delete("group-row", in: context, firstWeekday: 1)
        #expect(StrengthSlotResolver.groups(in: context)["group-row"] == nil)
        let rows = try context.fetch(FetchDescriptor<UserMovementGroup>())
        #expect(rows.map(\.groupID) == ["group-row"])
        #expect(rows[0].isTombstone)
        #expect(MovementGroupStore.hasDeletedDefaults(in: context))
    }

    @Test func deletingAnEditedDefaultTombstonesItsCopy() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        var group = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-row" })
        group.name = "My Rows"
        MovementGroupStore.save(group, in: context)
        MovementGroupStore.delete("group-row", in: context, firstWeekday: 1)
        let rows = try context.fetch(FetchDescriptor<UserMovementGroup>())
        #expect(rows.count == 1, "the copy becomes the tombstone, no second row")
        #expect(StrengthSlotResolver.groups(in: context)["group-row"] == nil)
    }

    @Test func deletingAnOwnGroupRemovesItsRow() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let builtIn = try #require(MovementGroupCatalog.bundled.first)
        let own = MovementGroup(id: MovementGroup.userPrefix + "x", name: "Mine", members: builtIn.members)
        MovementGroupStore.save(own, in: context)
        MovementGroupStore.delete(own.id, in: context, firstWeekday: 1)
        #expect(try context.fetch(FetchDescriptor<UserMovementGroup>()).isEmpty)
        #expect(StrengthSlotResolver.groups(in: context)[own.id] == nil)
        #expect(!MovementGroupStore.hasDeletedDefaults(in: context))
    }

    @Test func deletingTurnsCardsIntoTheirUpNextLift() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let group = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-row" })
        let card = StrengthExercise(name: "Row", groupID: "group-row")
        card.plannedSets = 3
        card.plannedReps = 8
        card.targetValue = 135
        let other = StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press", muscleGroup: .chest)
        context.insert(card)
        context.insert(other)
        // Everything but the last member has been done, so the last is up next.
        let upNext = try #require(group.members.last)
        for (index, member) in group.members.dropLast().enumerated() {
            context.insert(StrengthRecord(liftKey: member.liftKey, date: Date().addingTimeInterval(-Double(index + 1) * 86_400), value: 100))
        }

        let converted = MovementGroupStore.delete("group-row", in: context, firstWeekday: 1)

        #expect(converted == 1)
        #expect(card.groupID == nil)
        #expect(card.name == upNext.name)
        #expect(card.libraryExerciseID == upNext.libraryID)
        #expect(card.liftKey == upNext.liftKey)
        #expect(card.muscleGroup == upNext.muscleGroup)
        #expect(card.plannedSets == 3 && card.plannedReps == 8 && card.targetValue == 135, "the plan stays on the card")
        #expect(other.name == "Bench", "cards planning other things are untouched")
        #expect(try context.fetch(FetchDescriptor<StrengthRecord>()).count == group.members.count - 1, "records are never deleted")
        #expect(StrengthLiftRegistry.lift(forKey: upNext.liftKey, in: try context.fetch(FetchDescriptor<StrengthLift>())) != nil)
    }

    @Test func cardsPlanningFindsOnlyThatGroupsCards() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let row = StrengthExercise(name: "Row", groupID: "group-row")
        let press = StrengthExercise(name: "Press", groupID: "group-chest-press")
        let plain = StrengthExercise(name: "Curl")
        [row, press, plain].forEach(context.insert)
        #expect(MovementGroupStore.cardsPlanning("group-row", in: context).map(\.id) == [row.id])
        #expect(MovementGroupStore.cardsPlanning("group-none", in: context).isEmpty)
    }

    @Test func savingADeletedDefaultBringsItBack() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let group = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-row" })
        MovementGroupStore.delete(group.id, in: context, firstWeekday: 1)
        MovementGroupStore.save(group, in: context)
        #expect(StrengthSlotResolver.groups(in: context)[group.id] != nil)
        #expect(!MovementGroupStore.hasDeletedDefaults(in: context))
    }

    @Test func restoreDefaultsBringsBackDeletedOnesAndKeepsEdits() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        MovementGroupStore.delete("group-row", in: context, firstWeekday: 1)
        var press = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-chest-press" })
        press.name = "Pressing"
        MovementGroupStore.save(press, in: context)

        MovementGroupStore.restoreDefaults(in: context)

        let groups = StrengthSlotResolver.groups(in: context)
        #expect(groups["group-row"] != nil)
        #expect(groups["group-chest-press"]?.name == "Pressing")
        #expect(!MovementGroupStore.hasDeletedDefaults(in: context))
    }

    @Test func orderedGroupsSortByNameAndSkipTombstones() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        MovementGroupStore.save(MovementGroup(id: MovementGroup.userPrefix + "a", name: "Arms", members: []), in: context)
        MovementGroupStore.delete("group-row", in: context, firstWeekday: 1)
        let names = StrengthSlotResolver.orderedGroups(in: context).map(\.name)
        #expect(names == names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending })
        #expect(names.contains("Arms"))
        #expect(!StrengthSlotResolver.orderedGroups(in: context).contains { $0.id == "group-row" })
    }
}
