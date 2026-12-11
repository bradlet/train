//
//  PlanCardioEditTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Scoped cardio edits reach the snapshot (#50)

struct PlanCardioEditTests {

    private func context() -> ModelContext { ModelContext(TrainSchema.makeInMemoryContainer()) }
    private let steadyParams = PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2)

    /// Edits one session the way the edit sheet does: carry to siblings,
    /// then to the plan's snapshot.
    private func edit(_ session: Exercise, of plan: TrainingPlan, scope: PlanEditScope, in context: ModelContext,
                      moveDays: Int = 0, change: (Exercise) -> Void) throws {
        let before = PlanSessionFields(session)
        let oldDate = session.date
        change(session)
        session.date = PlanCalendar.adding(days: moveDays, to: session.date)
        let after = PlanSessionFields(session)
        let all = try context.fetch(FetchDescriptor<Exercise>())
        let dayDelta = PlanCalendar.days(from: oldDate, to: session.date)
        PlanSessionEditor.carry(from: before, to: after, dayDelta: dayDelta,
                                siblings: PlanSessionEditor.siblings(of: session, originalType: before.type, in: all, scope: scope))
        plan.carryCardioEdit(week: session.planWeekIndex!, dayOffset: session.planDayOffset!, scope: scope,
                             before: before, after: after, dayDelta: dayDelta)
    }

    @Test func steadyTopUpKeepsAWholePlanEdit() throws {
        let context = context()
        let plan = try PlanApplier.apply(PlanFixtures.hybrid, parameters: steadyParams, in: context, now: PlanFixtures.monday).plan
        let long = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.type == .longRun && $0.planWeekIndex == 0 })
        try edit(long, of: plan, scope: .wholePlan, in: context) { $0.distanceMiles = 6 }

        #expect(plan.preset?.cardioSessions(forWeek: 0).first { $0.type == "Long Run" }?.distance == 6)
        let added = PlanApplier.topUp(plan, sessions: try context.fetch(FetchDescriptor<Exercise>()), in: context, now: PlanFixtures.day(21))
        #expect(added == 6)
        let longRuns = try context.fetch(FetchDescriptor<Exercise>()).filter { $0.type == .longRun }
        #expect(longRuns.allSatisfy { abs($0.distanceMiles - 6) < 0.001 }, "laid-out and topped-up weeks both read 6 mi")
    }

    @Test func aDayMoveMovesTheSnapshotSession() throws {
        let context = context()
        let plan = try PlanApplier.apply(PlanFixtures.hybrid, parameters: steadyParams, in: context, now: PlanFixtures.monday).plan
        let easy = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.type == .easyRun && $0.planWeekIndex == 0 })
        try edit(easy, of: plan, scope: .thisAndLater, in: context, moveDays: 1) { _ in }

        #expect(plan.preset?.cardioSessions(forWeek: 0).first { $0.type == "Easy Run" }?.day == 3)
        _ = PlanApplier.topUp(plan, sessions: try context.fetch(FetchDescriptor<Exercise>()), in: context, now: PlanFixtures.day(21))
        let topped = try context.fetch(FetchDescriptor<Exercise>()).filter { $0.type == .easyRun && ($0.planWeekIndex ?? 0) >= PlanMaterializer.steadyHorizonWeeks }
        #expect(!topped.isEmpty && topped.allSatisfy { $0.planDayOffset == 3 }, "new weeks land on the new day")
    }

    @Test func aMoveAcrossTheWeekBoundaryLeavesTheSnapshotDay() throws {
        let context = context()
        let plan = try PlanApplier.apply(PlanFixtures.hybrid, parameters: steadyParams, in: context, now: PlanFixtures.monday).plan
        let long = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.type == .longRun && $0.planWeekIndex == 0 })
        try edit(long, of: plan, scope: .wholePlan, in: context, moveDays: 2) { _ in }
        #expect(plan.preset?.cardioSessions(forWeek: 0).first { $0.type == "Long Run" }?.day == 5)
    }

    @Test func aThisSessionEditLeavesTheSnapshotUntouched() throws {
        let context = context()
        let plan = try PlanApplier.apply(PlanFixtures.hybrid, parameters: steadyParams, in: context, now: PlanFixtures.monday).plan
        let snapshot = plan.specData
        let long = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.type == .longRun && $0.planWeekIndex == 0 })
        try edit(long, of: plan, scope: .thisSession, in: context) { $0.distanceMiles = 6 }
        #expect(plan.specData == snapshot)
    }

    @Test func aRotatedPlanMatchesThePresetDay() throws {
        let context = context()
        let plan = try PlanApplier.apply(PlanFixtures.hybrid, parameters: steadyParams, in: context, now: PlanFixtures.monday).plan
        plan.rotation = 1
        let before = PlanSessionFields(name: "Long Run", type: .longRun, distanceMiles: 8, durationSeconds: 0, notes: "", isKeyWorkout: true, countsTowardTraining: true)
        var after = before
        after.distanceMiles = 10
        plan.carryCardioEdit(week: 0, dayOffset: 6, scope: .wholePlan, before: before, after: after, dayDelta: 0)
        #expect(plan.preset?.cardioSessions(forWeek: 0).first { $0.type == "Long Run" }?.distance == 10)
    }

    @Test func aFixedPlanCarriesLaterWeeksOnlyAndScalesInItsUnit() throws {
        var preset = PlanFixtures.race   // km
        let before = PlanSessionFields(name: "Easy Run", type: .easyRun, distanceMiles: 5 * preset.milesPerUnit, durationSeconds: 0, notes: "", isKeyWorkout: false, countsTowardTraining: true)
        var after = before
        after.distanceMiles = before.distanceMiles * 1.2
        after.notes = "Hilly"
        preset.carryCardioEdit(week: 1, day: 1, scope: .thisAndLater, before: before, after: after, newDay: nil)
        let easy = { (week: Int) in preset.cardioSessions(forWeek: week).first { $0.type == "Easy Run" } }
        #expect(easy(0)?.distance == 5 && easy(0)?.notes == nil, "earlier weeks keep their own")
        #expect(easy(1)?.distance == 6 && easy(1)?.notes == "Hilly")
        #expect(easy(2)?.distance == nil && easy(2)?.duration == 20, "a time-only session stays time-only")
    }

    @Test func runAgainKeepsAScopedEdit() throws {
        let context = context()
        let plan = try PlanApplier.apply(PlanFixtures.race, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2), in: context, now: PlanFixtures.monday).plan
        let easy = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.type == .easyRun && $0.planWeekIndex == 0 })
        let target = easy.distanceMiles * 1.2
        try edit(easy, of: plan, scope: .wholePlan, in: context) { $0.distanceMiles = target }

        _ = try #require(try PlanTransitions.runAgain(plan, startDate: PlanFixtures.day(28), firstWeekday: 2, in: context))
        let again = try context.fetch(FetchDescriptor<Exercise>()).filter { $0.planID != plan.id && $0.planWeekIndex == 0 && $0.type == .easyRun }
        #expect(again.count == 1 && abs(again[0].distanceMiles - target) < 0.01)
    }
}
