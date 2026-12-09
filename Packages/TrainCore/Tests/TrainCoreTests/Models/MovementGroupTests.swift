//
//  MovementGroupTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - MovementGroup Tests

struct MovementGroupTests {

    private func entry(_ id: String, _ pattern: MovementPattern? = .horizontalPush, metric: LiftMetric = .weight) -> LibraryExercise {
        LibraryExercise(id: id, name: id.capitalized, details: "", muscleGroup: .chest, equipment: "", difficulty: "Beginner", primaryMetric: metric, pattern: pattern)
    }

    @Test func libraryPatternDecodesTolerantly() throws {
        let json = #"[{"id":"a","name":"A","description":"","muscleGroup":"Chest","equipment":"","difficulty":"Beginner","pattern":"hinge"},"#
            + #"{"id":"b","name":"B","description":"","muscleGroup":"Chest","equipment":"","difficulty":"Beginner","pattern":"teleport"},"#
            + #"{"id":"c","name":"C","description":"","muscleGroup":"Chest","equipment":"","difficulty":"Beginner"}]"#
        let decoded = try JSONDecoder().decode([LibraryExercise].self, from: Data(json.utf8))
        #expect(decoded.map(\.pattern) == [.hinge, nil, nil])
    }

    @Test func catalogResolvesMembersAndDropsUnknownOnes() {
        let definitions = [
            BundledMovementGroup(id: "group-press", name: "Press", pattern: "horizontal push", memberIDs: ["bench", "ghost", "push-up"]),
            BundledMovementGroup(id: "group-empty", name: "Empty", pattern: "hinge", memberIDs: ["ghost"]),
        ]
        let groups = MovementGroupCatalog.groups(from: definitions, library: [entry("bench"), entry("push-up", metric: .reps)])
        #expect(groups.map(\.id) == ["group-press"], "a group with no known members is dropped")
        #expect(groups[0].members.map(\.libraryID) == ["bench", "push-up"])
        #expect(groups[0].members[1].primaryMetric == .reps)
        #expect(groups[0].pattern == .horizontalPush)
        #expect(groups[0].isBuiltIn)
    }

    @Test func bundledCatalogShipsTheDesignedGroups() {
        let groups = MovementGroupCatalog.bundled
        #expect(groups.count == 14)
        let chest = groups.first { $0.id == "group-chest-press" }
        #expect(chest?.members.count == 6, "every built-in member exists in the library")
        #expect(groups.allSatisfy { group in group.members.allSatisfy { _ in group.pattern != nil } })
        #expect(groups.first { $0.id == "group-power" }?.members.contains { $0.libraryID == "box-jump" } == true)
    }

    /// The deadlift-free hinge and the three core slots behind the Weekday
    /// Hybrid Base Performance presets keep every member they were designed with.
    @Test func bundledCatalogShipsTheHomeGymHingeAndCoreSlots() throws {
        let byID = Dictionary(uniqueKeysWithValues: MovementGroupCatalog.bundled.map { ($0.id, $0) })
        let hinge = try #require(byID["group-hinge-dumbbell-cable"])
        #expect(hinge.pattern == .hinge)
        #expect(hinge.members.map(\.libraryID) == ["dumbbell-romanian-deadlift", "cable-pull-through", "dumbbell-hip-thrust"])
        #expect(!hinge.members.contains { $0.libraryID.contains("conventional") || $0.libraryID.contains("sumo") }, "no traditional deadlifts")
        let core = ["group-core-anti-extension": 4, "group-core-flexion": 5, "group-core-rotation": 3]
        for (id, size) in core {
            let group = try #require(byID[id])
            #expect(group.pattern == .core)
            #expect(group.members.count == size, "every member of \(id) exists in the library")
        }
    }

    @Test func userRowsOverrideBuiltInsAndAddTheirOwn() {
        let builtIn = MovementGroup(id: "group-row", name: "Row", members: [GroupMember(entry("row"))])
        var edited = builtIn
        edited.name = "My Row"
        let own = MovementGroup(id: "user-group-1", name: "Arms", members: [GroupMember(entry("curl"))])
        let merged = MovementGroupCatalog.merged(builtIns: [builtIn], user: [own, edited])
        #expect(merged.map(\.name) == ["Arms", "My Row"], "defaults and own groups sort together by name")
    }

    @Test func mergedDropsDeletedDefaults() {
        let row = MovementGroup(id: "group-row", name: "Row", members: [GroupMember(entry("row"))])
        let squat = MovementGroup(id: "group-squat", name: "Squat", members: [GroupMember(entry("squat"))])
        let merged = MovementGroupCatalog.merged(builtIns: [row, squat], user: [], deletedIDs: ["group-row"])
        #expect(merged.map(\.id) == ["group-squat"])
    }

    @Test func userRowIsTombstoneDefaultsAndPersists() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        let row = UserMovementGroup(MovementGroup(id: "group-row", name: "Row", members: []))
        #expect(!row.isTombstone)
        row.isTombstone = true
        context.insert(row)
        try context.save()
        #expect(try ModelContext(container).fetch(FetchDescriptor<UserMovementGroup>()).first?.isTombstone == true)
    }

    @Test func activeMembersSkipPausedButNeverEmpty() {
        var group = MovementGroup(id: "g", name: "G", members: [GroupMember(entry("a")), GroupMember(entry("b"))])
        group.pausedLiftKeys = ["a"]
        #expect(group.activeMembers.map(\.libraryID) == ["b"])
        group.pausedLiftKeys = ["a", "b"]
        #expect(group.activeMembers.count == 2)
    }

    @Test func userRowRoundTripsAndPersists() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        var group = MovementGroup(id: "user-group-x", name: "Press", pattern: .verticalPush,
                                  members: [GroupMember(entry("ohp")), GroupMember(entry("push-press"))])
        group.pausedLiftKeys = ["ohp"]
        group.rotationMode = .onePerBlock
        group.blockWeeks = 3
        group.heldLiftKey = "push-press"
        group.heldBlockIndex = 2
        context.insert(UserMovementGroup(group))
        try context.save()
        let fetched = try ModelContext(container).fetch(FetchDescriptor<UserMovementGroup>())
        #expect(fetched.count == 1)
        #expect(fetched[0].group == group)
    }

    @Test func userRowDefaults() {
        let row = UserMovementGroup(MovementGroup(id: "user-group-y", name: "", members: []))
        #expect(row.group.rotationMode == .shuffleWithinBlock)
        #expect(row.group.blockWeeks == 4)
        #expect(row.group.members.isEmpty)
        #expect(row.group.pausedLiftKeys.isEmpty)
    }

    @Test func slotGroupIDDefaultsToNil() {
        #expect(StrengthExercise(name: "Bench").groupID == nil)
        #expect(!StrengthExercise(name: "Bench").isGroup)
        #expect(StrengthExercise(name: "Press", groupID: "group-chest-press").isGroup)
    }
}
