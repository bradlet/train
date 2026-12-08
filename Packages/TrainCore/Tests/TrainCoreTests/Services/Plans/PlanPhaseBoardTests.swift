//
//  PlanPhaseBoardTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - PlanPhaseBoard Tests

struct PlanPhaseBoardTests {

    private let planID = UUID()

    /// Squat and deadlift on Monday (deadlift only in Build), press Wednesday.
    private func board() -> [StrengthExercise] {
        let squat = card("Back Squat", item: "sq", day: 1, order: 0)
        let deadlift = card("Deadlift", item: "dl", day: 1, order: 1)
        let press = card("Overhead Press", item: "press", day: 3, order: 0)
        let extra = StrengthExercise(name: "Curl", muscleGroup: .biceps, weekdayIndex: 1, sortOrder: 2)
        return [squat, deadlift, press, extra]
    }

    private func card(_ name: String, item: String, day: Int, order: Int) -> StrengthExercise {
        let card = StrengthExercise(name: name, muscleGroup: .quads, weekdayIndex: day, sortOrder: order)
        card.planID = planID
        card.planItemID = item
        return card
    }

    private func week(_ week: Int, preset: PlanPreset = PlanFixtures.phased) -> StrengthPlanWeek {
        StrengthPlanWeek(planID: planID, preset: preset, week: week, lengthWeeks: 4)
    }

    private func named(_ name: String, in cards: [StrengthExercise]) -> StrengthExercise { cards.first { $0.name == name }! }

    @Test func aLiftFromALaterPhaseStartsOffloaded() {
        let cards = board()
        #expect(PlanPhaseBoard.reconcile(cards, planWeek: week(0)))
        #expect(named("Deadlift", in: cards).isOffloaded)
        #expect(!named("Back Squat", in: cards).isOffloaded && !named("Overhead Press", in: cards).isOffloaded)
        #expect(cards.filter { $0.planID == planID }.allSatisfy { $0.planPhaseIndex == 0 })
        #expect(named("Curl", in: cards).planPhaseIndex == nil, "cards outside the plan are untouched")
        #expect(!PlanPhaseBoard.reconcile(cards, planWeek: week(1)), "nothing to do inside a phase")
    }

    @Test func aLiftWhosePhaseStartsWaitsForTheAthlete() {
        let cards = board()
        PlanPhaseBoard.reconcile(cards, planWeek: week(0))
        let deadlift = named("Deadlift", in: cards)
        #expect(!PlanPhaseBoard.isWaiting(deadlift, planWeek: week(0)), "not its phase yet")
        PlanPhaseBoard.reconcile(cards, planWeek: week(2))
        #expect(deadlift.isOffloaded, "the plan never adds work on its own")
        #expect(PlanPhaseBoard.isWaiting(deadlift, planWeek: week(2)))
        #expect(PlanPhaseBoard.waiting(cards, planWeek: week(2)).map(\.name) == ["Deadlift"])
        #expect(PlanPhaseBoard.waitingMessage(count: 1, planWeek: week(2)) == "Build starts: 1 lift is ready to add")
        #expect(PlanPhaseBoard.waitingMessage(count: 2, planWeek: week(2)) == "Build starts: 2 lifts are ready to add")
        #expect(PlanPhaseBoard.waitingMessage(count: 0, planWeek: week(2)) == nil)
        #expect(PlanPhaseBoard.waitingLabel(planWeek: week(2)) == "New in Build")
        #expect(!PlanPhaseBoard.reconcile(cards, planWeek: week(3)) || PlanPhaseBoard.isWaiting(deadlift, planWeek: week(3)),
                "still waiting later in the phase")

        PlanPhaseBoard.add(deadlift, in: cards, planWeek: week(3))
        #expect(!deadlift.isOffloaded && deadlift.sortOrder == 2, "appended after squat and the curl")
        #expect(!PlanPhaseBoard.isWaiting(deadlift, planWeek: week(3)))
    }

    @Test func aLiftWhosePhaseEndsMovesOutByItself() {
        var dropped = PlanFixtures.phased
        dropped.strength?.base[0].phases = [0]
        let cards = board()
        PlanPhaseBoard.reconcile(cards, planWeek: week(0, preset: dropped))
        PlanPhaseBoard.reconcile(cards, planWeek: week(2, preset: dropped))
        let squat = named("Back Squat", in: cards)
        #expect(squat.isOffloaded && !PlanPhaseBoard.isWaiting(squat, planWeek: week(2, preset: dropped)))
    }

    @Test func aWaitingLiftThatIsNeverAddedStopsWaitingWhenItsPhaseEnds() {
        var preset = PlanFixtures.phased
        preset.phases = [PlanPhase(name: .base, weeks: [1, 1]), PlanPhase(name: .build, weeks: [2, 2]), PlanPhase(name: .peak, weeks: [3, 4])]
        let cards = board()
        PlanPhaseBoard.reconcile(cards, planWeek: week(0, preset: preset))
        PlanPhaseBoard.reconcile(cards, planWeek: week(1, preset: preset))
        let deadlift = named("Deadlift", in: cards)
        #expect(PlanPhaseBoard.isWaiting(deadlift, planWeek: week(1, preset: preset)))
        PlanPhaseBoard.reconcile(cards, planWeek: week(2, preset: preset))
        #expect(deadlift.isOffloaded && !PlanPhaseBoard.isWaiting(deadlift, planWeek: week(2, preset: preset)))
    }

    @Test func theAthletesMovesInsideAPhaseStand() {
        let cards = board()
        PlanPhaseBoard.reconcile(cards, planWeek: week(0))
        // Pulled in early.
        let deadlift = named("Deadlift", in: cards)
        StrengthBoardPlanner.move(deadlift, toDay: 1, offloaded: false, before: nil, in: cards)
        PlanPhaseBoard.settle(deadlift, planWeek: week(0))
        // Offloaded on purpose.
        let press = named("Overhead Press", in: cards)
        StrengthBoardPlanner.move(press, toDay: 3, offloaded: true, before: nil, in: cards)
        PlanPhaseBoard.settle(press, planWeek: week(0))

        PlanPhaseBoard.reconcile(cards, planWeek: week(1))
        #expect(!deadlift.isOffloaded && press.isOffloaded, "same phase: nothing moves")
        PlanPhaseBoard.reconcile(cards, planWeek: week(2))
        #expect(press.isOffloaded && !PlanPhaseBoard.isWaiting(press, planWeek: week(2)),
                "its membership didn't change, so the athlete's choice stands")
        #expect(!deadlift.isOffloaded)
    }

    @Test func aLiftDraggedInWhileWaitingStillLeavesWhenItsPhaseEnds() {
        var preset = PlanFixtures.phased
        preset.phases = [PlanPhase(name: .base, weeks: [1, 1]), PlanPhase(name: .build, weeks: [2, 2]), PlanPhase(name: .peak, weeks: [3, 4])]
        let cards = board()
        PlanPhaseBoard.reconcile(cards, planWeek: week(0, preset: preset))
        PlanPhaseBoard.reconcile(cards, planWeek: week(1, preset: preset))
        let deadlift = named("Deadlift", in: cards)
        StrengthBoardPlanner.move(deadlift, toDay: 1, offloaded: false, before: nil, in: cards)
        PlanPhaseBoard.settle(deadlift, planWeek: week(1, preset: preset))
        PlanPhaseBoard.reconcile(cards, planWeek: week(2, preset: preset))
        #expect(deadlift.isOffloaded, "out of phase again")
        PlanPhaseBoard.settle(StrengthExercise(name: "Curl"), planWeek: week(2))  // not a plan card: no-op
    }

    @Test func plansWithoutPhaseScopedLiftsNeverMoveCards() {
        let cards = board()
        var plain = PlanFixtures.phased
        let unscoped = PlanFixtures.phased.strength!.base.map { var item = $0; item.phases = nil; item.phaseChanges = nil; return item }
        plain.strength?.base = unscoped
        PlanPhaseBoard.reconcile(cards, planWeek: week(0, preset: plain))
        PlanPhaseBoard.reconcile(cards, planWeek: week(2, preset: plain))
        #expect(cards.allSatisfy { !$0.isOffloaded })
        #expect(!PlanPhaseBoard.reconcile(cards, planWeek: nil))
    }

    @Test func applyingAPhasedPlanOffloadsLaterLifts() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let outcome = try PlanApplier.apply(
            PlanFixtures.phased,
            parameters: PlanParameters(startDate: PlanFixtures.day(7), raceDate: nil, longRunWeekday: nil, firstWeekday: 2),
            in: context, now: PlanFixtures.monday
        )
        let cards = try context.fetch(FetchDescriptor<StrengthExercise>())
        #expect(cards.count == 3)
        let deadlift = try #require(cards.first { $0.planItemID == "dl" })
        #expect(deadlift.isOffloaded && deadlift.planPhaseIndex == 0, "placed for the first week of a plan that starts next week")
        #expect(cards.filter { $0.planItemID != "dl" }.allSatisfy { !$0.isOffloaded })
        #expect(outcome.cardsAdded.count == 3)
    }

    @Test func phaseWeekCoversAPlanThatHasntStarted() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let plan = try PlanApplier.apply(
            PlanFixtures.phased,
            parameters: PlanParameters(startDate: PlanFixtures.day(7), raceDate: nil, longRunWeekday: nil, firstWeekday: 2),
            in: context, now: PlanFixtures.monday
        ).plan
        #expect(StrengthPlanWeek(plan: plan, overrides: [], now: PlanFixtures.monday) == nil, "no prescriptions before it starts")
        let upcoming = try #require(StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: PlanFixtures.monday))
        #expect(upcoming.week == 0 && upcoming.phaseIndex == 0)
        let deadlift = try #require(try context.fetch(FetchDescriptor<StrengthExercise>()).first { $0.planItemID == "dl" })
        #expect(upcoming.joinsLabel(for: deadlift) == "Joins wk 3 · Build", "the badge shows before the plan starts")
        #expect(StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: PlanFixtures.day(22))?.week == 2)
        let over = StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: PlanFixtures.day(60))
        #expect(over?.week == 3 && over?.isHeld == false, "past the end, placement stays at the last week")
    }

    // MARK: Ending a phased plan

    private func appliedPhased() throws -> (ModelContext, TrainingPlan) {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let plan = try PlanApplier.apply(
            PlanFixtures.phased,
            parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2),
            in: context, now: PlanFixtures.monday
        ).plan
        return (context, plan)
    }

    private func card(_ item: String, in context: ModelContext) -> StrengthExercise? {
        try? context.fetch(FetchDescriptor<StrengthExercise>()).first { $0.planItemID == item || $0.name == item }
    }

    @Test func isParkedMeansOutOfPhaseOrWaitingInOffloaded() {
        let cards = board()
        PlanPhaseBoard.reconcile(cards, planWeek: week(0))
        let deadlift = named("Deadlift", in: cards)
        #expect(PlanPhaseBoard.isParked(deadlift, planWeek: week(0)), "out of phase")
        PlanPhaseBoard.reconcile(cards, planWeek: week(2))
        #expect(PlanPhaseBoard.isParked(deadlift, planWeek: week(2)), "waiting")
        let press = named("Overhead Press", in: cards)
        StrengthBoardPlanner.move(press, toDay: 3, offloaded: true, before: nil, in: cards)
        PlanPhaseBoard.settle(press, planWeek: week(2))
        #expect(!PlanPhaseBoard.isParked(press, planWeek: week(2)), "offloaded by the athlete, in its phase")
        PlanPhaseBoard.add(deadlift, in: cards, planWeek: week(2))
        #expect(!PlanPhaseBoard.isParked(deadlift, planWeek: week(2)))
        #expect(!PlanPhaseBoard.isParked(named("Curl", in: cards), planWeek: week(2)))
    }

    @Test func stoppingRemovesOnlyTheLiftsTheAthleteNeverAdded() throws {
        let (context, plan) = try appliedPhased()
        context.insert(StrengthRecord(liftKey: "conventional-deadlift", date: PlanFixtures.day(1), value: 300, metric: .weight, measurement: .average))
        let summary = PlanTransitions.stopSummary(plan, now: PlanFixtures.day(1), in: context)
        #expect(summary.parkedLifts == 1 && summary.hasLifts && !summary.offersSessionChoice)
        PlanTransitions.stop(plan, keepSessions: true, now: PlanFixtures.day(1), useMetricUnits: false, in: context)
        #expect(card("dl", in: context) == nil && card("Conventional Deadlift", in: context) == nil, "the parked lift is gone")
        let squat = try #require(card("Back Squat", in: context))
        #expect(squat.planID == nil && !squat.isOffloaded, "the rest stay as the athlete's own")
        #expect(try context.fetch(FetchDescriptor<StrengthRecord>()).count == 1, "records stay")
    }

    @Test func settlingRemovesWaitingLiftsToo() throws {
        let (context, plan) = try appliedPhased()
        let deadlift = try #require(card("dl", in: context))
        let all = try context.fetch(FetchDescriptor<StrengthExercise>())
        PlanPhaseBoard.reconcile(all, planWeek: StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: PlanFixtures.day(15)))
        #expect(deadlift.isOffloaded, "waiting in Build, never added")
        PlanTransitions.settle(plan, now: PlanFixtures.day(30), useMetricUnits: false, in: context)
        #expect(card("Conventional Deadlift", in: context) == nil)
        #expect(plan.status == .finished)
    }

    @Test func pastTheEndTheBoardHoldsTheLastFullWeek() throws {
        let (context, plan) = try appliedPhased()
        let squat = try #require(card("sq", in: context))
        squat.targetValue = 200
        let lastWeek = try #require(StrengthPlanWeek(plan: plan, overrides: [], now: PlanFixtures.day(24)))
        let after = try #require(StrengthPlanWeek(plan: plan, overrides: [], now: PlanFixtures.day(40)))
        #expect(!lastWeek.isHeld && after.isHeld && after.week == 3)
        let during = lastWeek.prescription(for: squat, metric: .weight, useMetricUnits: false)
        let held = after.prescription(for: squat, metric: .weight, useMetricUnits: false)
        #expect(held == during, "nothing falls back to week 1: 230 lb at 5×5")
        #expect(held?.target == 230 && held?.sets == 5)
        #expect(StrengthTargets.cardTarget(squat, lift: nil, records: [], changes: [], lowerBody: true, useMetricUnits: false,
                                           now: PlanFixtures.day(40), planWeek: after)?.nudge == nil, "no nudges while held")
        let record = StrengthRecord(liftKey: "back-squat")
        after.stamp(record, slot: squat)
        #expect(record.planID == nil, "a held week never stamps records")
        #expect(StrengthPlanWeek(plan: plan, overrides: [], now: PlanFixtures.monday.addingTimeInterval(-86_400 * 3)) == nil, "before it starts")
    }

    @Test func aHeldWeekSkipsLightAndTaperWeeks() throws {
        var preset = PlanFixtures.phased
        preset.lightWeeks = [4]
        let plan = TrainingPlan(name: "P", startDate: PlanFixtures.monday, lengthWeeks: 4, disciplines: [.strength],
                                specData: try JSONEncoder().encode(preset))
        let held = try #require(StrengthPlanWeek(plan: plan, overrides: [], now: PlanFixtures.day(40)))
        #expect(held.week == 2 && !held.isLightWeek, "the last full week, not the light one")
        #expect(StrengthPlanWeek.lastFullWeek(atOrBefore: 3, in: preset) == 2)
        #expect(StrengthPlanWeek.lastFullWeek(atOrBefore: 0, in: preset) == 0)
    }

    @Test func runningAgainReusesTheCardsWhereTheAthleteHasThem() throws {
        let (context, plan) = try appliedPhased()
        let squat = try #require(card("sq", in: context))
        squat.weekdayIndex = 5
        squat.notes = "belt"
        let deadlift = try #require(card("dl", in: context))
        // Build reached and the deadlift added.
        let all = try context.fetch(FetchDescriptor<StrengthExercise>())
        PlanPhaseBoard.add(deadlift, in: all, planWeek: StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: PlanFixtures.day(15)))
        context.insert(StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(26), value: 250, metric: .weight, measurement: .average))

        let again = try #require(try PlanTransitions.runAgain(plan, startDate: PlanFixtures.day(28), firstWeekday: 2, in: context))
        let cards = try context.fetch(FetchDescriptor<StrengthExercise>())
        #expect(cards.count == 3, "no duplicates")
        #expect(squat.planID == again.plan.id && squat.weekdayIndex == 5 && squat.notes == "belt", "same card, same day")
        #expect(squat.targetValue == 250, "rebased on what was lifted")
        #expect(deadlift.planID == again.plan.id && deadlift.isOffloaded && deadlift.planPhaseIndex == 0,
                "parked again for the new run's Base phase")
        #expect(Set(again.cardsAdopted) == Set(cards.map(\.name)))
    }
}
