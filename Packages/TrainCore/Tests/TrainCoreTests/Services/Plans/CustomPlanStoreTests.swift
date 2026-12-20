//
//  CustomPlanStoreTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - CustomPlan / CustomPlanStore Tests

struct CustomPlanStoreTests {

    private func context() -> ModelContext { ModelContext(TrainSchema.makeInMemoryContainer()) }

    @Test func modelDefaultsAndPersistence() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let plan = CustomPlan(name: "Mine")
        #expect(plan.kind == .custom && !plan.isBackup)
        #expect(plan.preset == nil)
        #expect(plan.presetID == "custom-" + plan.id.uuidString)
        plan.kind = .backup
        #expect(plan.isBackup)
        let context = ModelContext(container)
        context.insert(plan)
        try context.save()
        let fetched = try ModelContext(container).fetch(FetchDescriptor<CustomPlan>())
        #expect(fetched.first?.kind == .backup)
        #expect(fetched.first?.name == "Mine")
    }

    @Test func duplicatingABuiltInCopiesItUnderACustomID() throws {
        let context = context()
        let copy = CustomPlanStore.duplicate(PlanFixtures.hybrid, in: context)
        let preset = try #require(copy.preset)
        #expect(preset.id == copy.presetID && preset.isCustom)
        #expect(preset.name == "Fixture Hybrid (copy)")
        #expect(copy.name == preset.name)
        #expect(copy.sourcePresetID == "fixture-hybrid")
        #expect(preset.strength == PlanFixtures.hybrid.strength, "content is copied as is")
        #expect(!PlanFixtures.hybrid.isCustom, "the built-in is untouched")

        let again = CustomPlanStore.duplicate(preset, in: context)
        #expect(again.sourcePresetID == nil, "a copy of a copy has no built-in source")
        #expect(again.presetID != copy.presetID)
    }

    @Test func saveRenameAndDelete() throws {
        let context = context()
        let plan = CustomPlanStore.duplicate(PlanFixtures.race, in: context, now: Date(timeIntervalSince1970: 0))
        var edited = try #require(plan.preset)
        edited.id = "something-else"
        edited.name = "Edited"
        CustomPlanStore.save(edited, to: plan, now: Date(timeIntervalSince1970: 10))
        #expect(plan.preset?.id == plan.presetID, "the id is the row's")
        #expect(plan.name == "Edited" && plan.updatedAt == Date(timeIntervalSince1970: 10))

        CustomPlanStore.rename(plan, to: "  Renamed ")
        #expect(plan.name == "Renamed" && plan.preset?.name == "Renamed")
        CustomPlanStore.rename(plan, to: "   ")
        #expect(plan.name == "Renamed", "a blank name is ignored")

        #expect(CustomPlanStore.plan(forPresetID: plan.presetID, in: [plan]) === plan)
        CustomPlanStore.delete(plan, in: context)
        #expect(try context.fetch(FetchDescriptor<CustomPlan>()).isEmpty)
    }

    @Test func orderedPutsOwnPlansBeforeBackupsNewestFirst() {
        let old = CustomPlan(name: "Old", createdAt: Date(timeIntervalSince1970: 1))
        let new = CustomPlan(name: "New", createdAt: Date(timeIntervalSince1970: 2))
        let backup = CustomPlan(name: "Backup", kind: .backup, createdAt: Date(timeIntervalSince1970: 3))
        #expect(CustomPlanStore.ordered([backup, old, new]).map(\.name) == ["New", "Old", "Backup"])
    }

    @Test func customValidationSkipsPromoButKeepsStructure() {
        var preset = PlanFixtures.hybrid
        preset.persona = ""
        preset.prerequisites = []
        preset.tagline = ""
        let ids = (PlanFixtures.libraryIDs, PlanFixtures.groupIDs)
        #expect(!PresetValidator.problems(preset, libraryIDs: ids.0, groupIDs: ids.1).isEmpty)
        #expect(PresetValidator.problems(preset, libraryIDs: ids.0, groupIDs: ids.1, mode: .custom).isEmpty)

        preset.strength?.base.append(PresetStrengthItem(id: "own", day: 1, lift: "user-123", name: "My Move"))
        preset.strength?.base.append(PresetStrengthItem(id: "free", day: 2, name: "Farmer Carry"))
        #expect(PresetValidator.problems(preset, libraryIDs: ids.0, groupIDs: ids.1, mode: .custom).isEmpty)
        preset.strength?.base.append(PresetStrengthItem(id: "bad", day: 2, lift: "nope"))
        #expect(PresetValidator.problems(preset, libraryIDs: ids.0, groupIDs: ids.1, mode: .custom) == ["bad: unknown lift nope"])
    }

    @Test func customItemsCarryNamesMetricsAndTargetsIntoTheBoard() throws {
        let context = context()
        var preset = PlanFixtures.hybrid
        preset.cardio = nil
        preset.disciplines = [.strength]
        preset.strength?.base = [
            PresetStrengthItem(id: "a", day: 0, name: "Farmer Carry", muscleGroup: "Forearms", metric: .distance, target: 0.05),
            PresetStrengthItem(id: "b", day: 1, lift: "back-squat", sets: 3, reps: 5, target: 225),
        ]
        let layout = PlanMaterializer.layout(preset, parameters: PlanParameters(startDate: PlanFixtures.monday, firstWeekday: 2),
                                             library: PlanFixtures.library, groups: PlanFixtures.groups)
        #expect(layout.cards[0].name == "Farmer Carry" && layout.cards[0].metric == .distance && layout.cards[0].libraryExerciseID == nil)
        #expect(layout.cards[1].name == "Back Squat" && layout.cards[1].target == 225)

        let outcome = try PlanApplier.apply(preset, parameters: PlanParameters(startDate: PlanFixtures.monday, firstWeekday: 2), in: context)
        let cards = try context.fetch(FetchDescriptor<StrengthExercise>()).filter { $0.planID == outcome.plan.id }
        #expect(cards.first { $0.name == "Back Squat" }?.targetValue == 225, "the plan's own target wins")
        let carry = try #require(cards.first { $0.name == "Farmer Carry" })
        #expect(carry.targetValue == 0.05)
        #expect(StrengthLiftRegistry.metric(for: carry, in: context) == .distance)
    }

    // MARK: Importing plan files

    private var dips: LibraryExercise {
        LibraryExercise(id: "user-dips", name: "Weighted Dips", details: "Lean forward", muscleGroup: .chest,
                        equipment: "Belt", difficulty: "Building", primaryMetric: .reps)
    }

    /// A strength plan naming a custom lift and a custom group (whose members include it).
    private var sharedFile: PlanFile {
        var preset = PlanFixtures.hybrid
        preset.strength?.base = [
            PresetStrengthItem(id: "dips", day: 0, lift: "user-dips", sets: 3, reps: 10, name: "Weighted Dips", metric: .reps),
            PresetStrengthItem(id: "push", day: 2, group: "user-group-push", sets: 3, reps: 8),
        ]
        let group = PlanFileGroup(id: "user-group-push", name: "My Push", pattern: .verticalPush,
                                  members: [GroupMember(dips), GroupMember(MuscleBalance.bundledLibraryByID["pull-up"]!)])
        return PlanFile(exportedAt: PlanFixtures.monday, plan: preset, groups: [group], customLifts: [dips])
    }

    @Test func importAddsThePlanWithItsLiftsAndGroupsWithoutApplyingIt() throws {
        let context = context()
        let plan = CustomPlanStore.importPlan(sharedFile, in: context, now: PlanFixtures.monday)
        #expect(plan.kind == .custom && plan.name == "Fixture Hybrid")
        #expect(plan.sourcePresetID == "fixture-hybrid", "a shared built-in remembers where it came from")
        let preset = try #require(plan.preset)
        #expect(preset.id == plan.presetID)
        #expect(preset.strength?.base.map(\.lift) == ["user-dips", nil])
        #expect(preset.strength?.base.map(\.group) == [nil, "user-group-push"])

        let lift = try #require(try context.fetch(FetchDescriptor<UserLibraryExercise>()).first)
        #expect(lift.id == "user-dips" && lift.name == "Weighted Dips" && lift.primaryMetric == .reps && lift.details == "Lean forward")
        let group = try #require(StrengthSlotResolver.groups(in: context)["user-group-push"])
        #expect(group.name == "My Push" && group.members.map(\.libraryID) == ["user-dips", "pull-up"])

        #expect(try context.fetch(FetchDescriptor<Exercise>()).isEmpty, "importing never applies")
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<TrainingPlan>()).isEmpty)
    }

    @Test func importKeepsACustomLiftsFormGuide() throws {
        let context = context()
        var file = sharedFile
        file.customLifts = [LibraryExercise(
            id: "user-dips", name: "Weighted Dips", details: "Lean forward", muscleGroup: .chest,
            equipment: "Belt", difficulty: "Building", primaryMetric: .reps,
            steps: ["Grip the bars", "Lower under control", "Press back up"], cues: ["Shoulders down"], commonMistakes: ["Shrugging"]
        )]
        CustomPlanStore.importPlan(file, in: context)
        let lift = try #require(try context.fetch(FetchDescriptor<UserLibraryExercise>()).first)
        #expect(lift.steps == ["Grip the bars", "Lower under control", "Press back up"])
        #expect(lift.cues == ["Shoulders down"] && lift.commonMistakes == ["Shrugging"])
    }

    @Test func reimportingNeverDuplicatesLiftsOrGroups() throws {
        let context = context()
        CustomPlanStore.importPlan(sharedFile, in: context)
        CustomPlanStore.importPlan(sharedFile, in: context)
        #expect(try context.fetch(FetchDescriptor<CustomPlan>()).count == 2, "each import is its own plan")
        #expect(try context.fetch(FetchDescriptor<UserLibraryExercise>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<UserMovementGroup>()).count == 1)
    }

    @Test func importUsesTheAthletesOwnLiftsAndGroupsByName() throws {
        let context = context()
        let mine = UserLibraryExercise(name: "weighted dips ", muscleGroup: .chest, primaryMetric: .reps)
        context.insert(mine)
        let myGroup = MovementGroup(id: "user-group-mine", name: "My Push", members: [GroupMember(mine.libraryEntry)])
        MovementGroupStore.save(myGroup, in: context)

        let preset = try #require(CustomPlanStore.importPlan(sharedFile, in: context).preset)
        #expect(preset.strength?.base.map(\.lift) == [mine.id, nil], "the plan points at the athlete's lift")
        #expect(preset.strength?.base.map(\.group) == [nil, "user-group-mine"], "and at their group")
        #expect(try context.fetch(FetchDescriptor<UserLibraryExercise>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<UserMovementGroup>()).count == 1)
    }

    @Test func snapshotSharedAndImportedOnAnotherDeviceRestoresTheSameSchedule() throws {
        // Device A: a session and a card on a custom lift, snapshotted and exported.
        let a = context()
        a.insert(Exercise(name: "Tempo", type: .tempoRun, durationSeconds: 1_800, distanceMiles: 0, notes: "steady",
                          date: PlanFixtures.day(3), isKeyWorkout: true))
        let entry = UserLibraryExercise(name: "Weighted Dips", muscleGroup: .chest, primaryMetric: .reps)
        a.insert(entry)
        let card = StrengthExercise(name: "Weighted Dips", libraryExerciseID: entry.id, muscleGroup: .chest, weekdayIndex: 4,
                                    plannedSets: 3, plannedReps: 10)
        a.insert(card)
        StrengthLiftRegistry.findOrCreate(for: card, metric: .reps, in: a)
        let snapshot = try #require(ScheduleSnapshot.save(disciplines: [.cardio, .strength], spanStart: PlanFixtures.monday,
                                                          weeks: 1, firstWeekday: 2, in: a, now: PlanFixtures.monday))
        let data = try PlanFile.make(try #require(snapshot.preset), in: a, now: PlanFixtures.monday).encoded()

        // Device B: import the bytes and lay the plan down in the same week.
        let b = context()
        let imported = CustomPlanStore.importPlan(try PlanFile.decode(data).file, in: b)
        let outcome = ScheduleBackup.restore(try #require(imported.preset), startDate: PlanFixtures.monday, firstWeekday: 2, in: b)
        #expect(outcome.sessionsAdded == 1 && outcome.cardsAdded == ["Weighted Dips"])
        let session = try #require(try b.fetch(FetchDescriptor<Exercise>()).first)
        #expect(session.date == PlanFixtures.day(3) && session.type == .tempoRun && session.durationSeconds == 1_800)
        #expect(session.isKeyWorkout && session.notes == "steady")
        let restored = try #require(try b.fetch(FetchDescriptor<StrengthExercise>()).first)
        #expect(restored.libraryExerciseID == entry.id && restored.weekdayIndex == 4)
        #expect(restored.plannedSets == 3 && restored.plannedReps == 10)
        #expect(try b.fetch(FetchDescriptor<UserLibraryExercise>()).map(\.id) == [entry.id], "the custom lift came along")
    }
}
