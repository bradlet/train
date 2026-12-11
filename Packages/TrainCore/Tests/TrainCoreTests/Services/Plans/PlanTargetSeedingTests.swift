//
//  PlanTargetSeedingTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Plan target seeding

struct PlanTargetSeedingTests {

    private func context() -> ModelContext { ModelContext(TrainSchema.makeInMemoryContainer()) }
    private let params = PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2)

    @Test func aLightSessionNeverSeedsAPlanTarget() throws {
        let context = context()
        context.insert(StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(-10), value: 225))
        let light = StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(-3), value: 185)
        light.isLight = true
        context.insert(light)
        _ = try PlanApplier.apply(PlanFixtures.hybrid, parameters: params, in: context, now: PlanFixtures.monday)
        let squat = try #require(try context.fetch(FetchDescriptor<StrengthExercise>()).first { $0.planItemID == "sq" })
        #expect(squat.targetValue == 225, "the last full session, not the light day")
    }

    @Test func onlyLightSessionsMeanNoTarget() throws {
        let context = context()
        let light = StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(-3), value: 185)
        light.isLight = true
        context.insert(light)
        _ = try PlanApplier.apply(PlanFixtures.hybrid, parameters: params, in: context, now: PlanFixtures.monday)
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).first { $0.planItemID == "sq" }?.targetValue == nil)
    }

    // MARK: Fresh start (#47)

    private var freshHybrid: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.freshStart = true
        return preset
    }

    private func squat(_ context: ModelContext) throws -> StrengthExercise {
        try #require(try context.fetch(FetchDescriptor<StrengthExercise>()).first { $0.planItemID == "sq" })
    }

    @Test func aFreshStartSeedsNoTargets() throws {
        let context = context()
        context.insert(StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(-300), value: 225))
        _ = try PlanApplier.apply(freshHybrid, parameters: params, in: context, now: PlanFixtures.monday)
        let card = try squat(context)
        #expect(card.targetValue == nil && card.awaitsBaseline)
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).filter(\.isGroup).allSatisfy { !$0.awaitsBaseline }, "groups track the trend")
        #expect(PlanCatalog.bundled.filter { $0.id.hasPrefix("postpartum-return") }.allSatisfy { $0.freshStart == true })
    }

    @Test func theFirstFullSessionSetsTheTarget() throws {
        let context = context()
        let plan = try PlanApplier.apply(freshHybrid, parameters: params, in: context, now: PlanFixtures.monday).plan
        let card = try squat(context)

        let light = StrengthRecord(liftKey: card.liftKey, slotID: card.id, date: PlanFixtures.day(0), value: 95)
        light.isLight = true
        light.planID = plan.id; light.planWeekIndex = 0
        context.insert(light)
        StrengthBaseline.adopt(after: light, in: context)
        let done = StrengthRecord(liftKey: card.liftKey, slotID: card.id, date: PlanFixtures.day(0))
        context.insert(done)
        StrengthBaseline.adopt(after: done, in: context)
        #expect(card.targetValue == nil && card.awaitsBaseline, "light and done-only sessions don't set it")

        let first = StrengthRecord(liftKey: card.liftKey, slotID: card.id, date: PlanFixtures.day(0), value: 135)
        first.planID = plan.id; first.planWeekIndex = 0
        context.insert(first)
        StrengthBaseline.adopt(after: first, in: context)
        #expect(card.targetValue == 135 && !card.awaitsBaseline)
        #expect(try context.fetch(FetchDescriptor<StrengthTargetChange>()).contains { $0.value == 135 }, "logged like any target")

        let later = StrengthRecord(liftKey: card.liftKey, slotID: card.id, date: PlanFixtures.day(1), value: 155)
        context.insert(later)
        StrengthBaseline.adopt(after: later, in: context)
        #expect(card.targetValue == 135, "only the first session")
    }

    @Test func aLaterWeeksFirstSessionIsRebased() throws {
        let context = context()
        var phased = PlanFixtures.phased   // 4 weeks, squat steps up weekly
        phased.freshStart = true
        let plan = try PlanApplier.apply(phased, parameters: params, in: context, now: PlanFixtures.monday).plan
        let card = try squat(context)
        #expect(card.awaitsBaseline)
        let record = StrengthRecord(liftKey: card.liftKey, slotID: card.id, date: PlanFixtures.day(14), value: 135)
        record.planID = plan.id; record.planWeekIndex = 2
        context.insert(record)
        StrengthBaseline.adopt(after: record, in: context)
        #expect(try #require(card.targetValue) < 135, "the base sits below so week 3 asks for 135")
        let week2 = StrengthPlanWeek(planID: plan.id, preset: phased, week: 2, lengthWeeks: 4)
        #expect(week2.prescription(for: card, metric: .weight, useMetricUnits: false)?.target == 135)
    }

    @Test func oldSessionsNeverPrefillAFreshCard() {
        let old = StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(-300), value: 225)
        #expect(StrengthPrefill.make(metric: .weight, lift: nil, records: [old], freshBaseline: true).value == nil)
        #expect(StrengthPrefill.make(metric: .reps, lift: nil, records: [old], planned: PlannedVolume(sets: 3, reps: 10), freshBaseline: true).value == 10)
    }

    @Test func settingATargetByHandEndsTheWait() throws {
        let context = context()
        _ = try PlanApplier.apply(freshHybrid, parameters: params, in: context, now: PlanFixtures.monday)
        let card = try squat(context)
        StrengthTargetEditor.setTarget(115, on: card, metric: .weight, in: context)
        #expect(!card.awaitsBaseline)
    }

    @Test func runningAFreshPlanAgainSaysTargetsRestart() throws {
        let context = context()
        let plan = try PlanApplier.apply(freshHybrid, parameters: params, in: context, now: PlanFixtures.monday).plan
        StrengthTargetEditor.setTarget(135, on: try squat(context), metric: .weight, in: context)
        let summary = try #require(PlanTransitions.runAgainSummary(plan, startDate: PlanFixtures.day(28), useMetricUnits: false, now: PlanFixtures.day(20), in: context))
        #expect(summary.targetChanges.contains { $0.text.hasSuffix("set by your first session") })
        _ = try PlanTransitions.runAgain(plan, startDate: PlanFixtures.day(28), firstWeekday: 2, in: context)
        let again = try squat(context)
        #expect(again.targetValue == nil && again.awaitsBaseline, "the summary matches what Run It Again does")
    }
}
