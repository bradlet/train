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
}
