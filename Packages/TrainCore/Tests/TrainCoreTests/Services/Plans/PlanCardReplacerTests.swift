//
//  PlanCardReplacerTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - PlanCardReplacer Tests

@MainActor
struct PlanCardReplacerTests {

    /// 8 weeks: base 1–3, build 4–6, peak 7, taper 8; light week 4.
    private var program: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.lengthWeeks = 8
        preset.phases = [
            PlanPhase(name: .base, weeks: [1, 3]), PlanPhase(name: .build, weeks: [4, 6]),
            PlanPhase(name: .peak, weeks: [7, 7]), PlanPhase(name: .taper, weeks: [8, 8]),
        ]
        preset.lightWeeks = [4]
        preset.cardio?.weeks = (1...8).map { PresetCardioWeek(week: $0, sessions: [PresetCardioSession(day: 2, type: "Easy Run", distance: 4)]) }
        return preset
    }

    private func entry(_ id: String) -> LibraryExercise { MuscleBalance.bundledLibraryByID[id]! }
    private func group(_ id: String) -> MovementGroup { MovementGroupCatalog.bundled.first { $0.id == id }! }

    /// A plan, its back-squat card (Monday, 3×5, base 200, a note) and a row group card the same day.
    private func setUp(week: Int = 2) -> (ModelContext, TrainingPlan, StrengthPlanWeek, StrengthExercise, [StrengthExercise]) {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let preset = program
        let plan = TrainingPlan(name: preset.name, presetID: preset.id, startDate: Date(), lengthWeeks: 8,
                                disciplines: [.cardio, .strength], specData: try? JSONEncoder().encode(preset))
        context.insert(plan)
        let squat = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", muscleGroup: MuscleBalance.bundledLibraryByID["back-squat"]!.muscleGroup, weekdayIndex: 1,
                                     sortOrder: 2, notes: "belt on", plannedSets: 3, plannedReps: 5)
        squat.planID = plan.id
        squat.planItemID = "sq"
        squat.targetValue = 200
        let row = StrengthExercise(name: "Row", weekdayIndex: 1, sortOrder: 3, groupID: "group-row")
        row.planID = plan.id
        row.planItemID = "row"
        context.insert(squat)
        context.insert(row)
        let planWeek = StrengthPlanWeek(planID: plan.id, preset: preset, week: week, lengthWeeks: 8)
        return (context, plan, planWeek, squat, [squat, row])
    }

    @Test func keepsTheSlotAndSwapsTheLift() {
        let (context, plan, planWeek, squat, board) = setUp()
        let planID = squat.planID
        let result = PlanCardReplacer.replace(squat, with: .lift(entry("front-squat")), plan: plan, planWeek: planWeek,
                                              board: board, useMetricUnits: false, in: context)
        #expect(result == .replaced)
        #expect(squat.name == entry("front-squat").name && squat.libraryExerciseID == "front-squat" && squat.groupID == nil)
        #expect(squat.planID == planID && squat.planItemID == "sq")
        #expect(squat.weekdayIndex == 1 && squat.sortOrder == 2 && squat.notes == "belt on")
        #expect(squat.plannedSets == 3 && squat.plannedReps == 5)
        #expect(planWeek.owns(squat), "still a plan card")
        let liftKey = squat.liftKey
        let lifts = (try? context.fetch(FetchDescriptor<StrengthLift>(predicate: #Predicate { $0.liftKey == liftKey }))) ?? []
        #expect(lifts.count == 1, "the new lift exists")
    }

    @Test func rebasesSoThisWeekAsksForTheLastValue() {
        let (context, plan, planWeek, squat, board) = setUp(week: 2)
        let key = StrengthLiftKey.make(libraryID: "front-squat", name: entry("front-squat").name)
        context.insert(StrengthRecord(liftKey: key, value: 185, metric: .weight, measurement: .average))
        PlanCardReplacer.replace(squat, with: .lift(entry("front-squat")), plan: plan, planWeek: planWeek,
                                 board: board, useMetricUnits: false, in: context)
        #expect(squat.targetValue == 165, "two steps of 10 lb earned before week 3")
        #expect(planWeek.prescription(for: squat, metric: .weight, useMetricUnits: false)?.target == 185)
        let changes = (try? context.fetch(FetchDescriptor<StrengthTargetChange>())) ?? []
        #expect(changes.contains { $0.liftKey == key && $0.value == 165 }, "logged under the new lift")
    }

    @Test func noHistoryMeansTrendOnly() {
        let (context, plan, planWeek, squat, board) = setUp()
        PlanCardReplacer.replace(squat, with: .lift(entry("goblet-squat")), plan: plan, planWeek: planWeek,
                                 board: board, useMetricUnits: false, in: context)
        #expect(squat.targetValue == nil)
        let changes = (try? context.fetch(FetchDescriptor<StrengthTargetChange>())) ?? []
        #expect(changes.contains { $0.liftKey == squat.liftKey && $0.value == nil })
    }

    @Test func aGroupCanReplaceALift() {
        let (context, plan, planWeek, squat, board) = setUp()
        let result = PlanCardReplacer.replace(squat, with: .group(group("group-squat")), plan: plan, planWeek: planWeek,
                                              board: board, useMetricUnits: false, in: context)
        #expect(result == .replaced)
        #expect(squat.groupID == "group-squat" && squat.libraryExerciseID == nil && squat.name == group("group-squat").name)
        #expect(squat.targetValue == nil, "group cards track the trend")
        #expect(plan.preset?.strength?.base.first { $0.id == "sq" }?.group == "group-squat")
        #expect(plan.preset?.strength?.base.first { $0.id == "sq" }?.lift == nil)
    }

    @Test func refusesTheSameLiftOrOneAlreadyInTheLane() {
        let (context, plan, planWeek, squat, board) = setUp()
        #expect(PlanCardReplacer.isCurrent(.lift(entry("back-squat")), for: squat))
        #expect(PlanCardReplacer.replace(squat, with: .lift(entry("back-squat")), plan: plan, planWeek: planWeek,
                                         board: board, useMetricUnits: false, in: context) == .unchanged)
        #expect(squat.targetValue == 200)
        let result = PlanCardReplacer.replace(squat, with: .group(group("group-row")), plan: plan, planWeek: planWeek,
                                              board: board, useMetricUnits: false, in: context)
        #expect(result == .alreadyInLane(day: 1, name: group("group-row").name))
        #expect(squat.libraryExerciseID == "back-squat", "nothing changed")

        board[1].isOffloaded = true
        #expect(PlanCardReplacer.replace(squat, with: .group(group("group-row")), plan: plan, planWeek: planWeek,
                                         board: board, useMetricUnits: false, in: context) == .replaced,
                "an offloaded card doesn't block")
    }

    @Test func dropsFutureOverrideTargetsOnly() {
        let (context, plan, planWeek, squat, board) = setUp(week: 2)
        let past = PlanWeekOverride(planID: plan.id, itemID: "sq", weekIndex: 1)
        past.target = 190
        let future = PlanWeekOverride(planID: plan.id, itemID: "sq", weekIndex: 4)
        future.target = 240
        future.sets = 4
        let other = PlanWeekOverride(planID: plan.id, itemID: "rdl", weekIndex: 4)
        other.target = 150
        [past, future, other].forEach(context.insert)
        PlanCardReplacer.replace(squat, with: .lift(entry("front-squat")), plan: plan, planWeek: planWeek,
                                 board: board, useMetricUnits: false, in: context)
        #expect(past.target == 190)
        #expect(future.target == nil && future.sets == 4)
        #expect(other.target == 150)
    }

    @Test func theSnapshotLearnsTheSwapForRunItAgain() throws {
        let (context, plan, planWeek, squat, board) = setUp()
        PlanCardReplacer.replace(squat, with: .lift(entry("front-squat")), plan: plan, planWeek: planWeek,
                                 board: board, useMetricUnits: false, in: context)
        #expect(plan.preset?.strength?.base.first { $0.id == "sq" }?.lift == "front-squat")
        let layout = PlanMaterializer.layout(try #require(plan.preset),
                                             parameters: PlanParameters(startDate: Date(), raceDate: nil, longRunWeekday: nil, firstWeekday: 1),
                                             library: MuscleBalance.bundledLibraryByID, groups: PlanApplier.bundledGroups)
        #expect(layout.cards.first { $0.id == "sq" }?.libraryExerciseID == "front-squat")
    }

    @Test func recordsAreUntouched() {
        let (context, plan, planWeek, squat, board) = setUp()
        let oldKey = squat.liftKey
        let record = StrengthRecord(liftKey: oldKey, slotID: squat.id, value: 205, metric: .weight, measurement: .average)
        record.planID = plan.id
        record.planWeekIndex = 1
        context.insert(record)
        PlanCardReplacer.replace(squat, with: .lift(entry("front-squat")), plan: plan, planWeek: planWeek,
                                 board: board, useMetricUnits: false, in: context)
        #expect(record.liftKey == oldKey && record.slotID == squat.id && record.planID == plan.id && record.planWeekIndex == 1)
    }

    @Test func replaceItemIgnoresUnknownItems() {
        let (_, plan, _, _, _) = setUp()
        let before = plan.specData
        plan.replaceItem(id: "nope", lift: "front-squat", group: nil)
        #expect(plan.specData == before)
    }
}
