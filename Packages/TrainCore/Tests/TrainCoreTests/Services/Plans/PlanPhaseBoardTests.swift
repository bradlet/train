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
            parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2),
            in: context, now: PlanFixtures.monday
        )
        let cards = try context.fetch(FetchDescriptor<StrengthExercise>())
        #expect(cards.count == 3)
        let deadlift = try #require(cards.first { $0.planItemID == "dl" })
        #expect(deadlift.isOffloaded && deadlift.planPhaseIndex == 0)
        #expect(cards.filter { $0.planItemID != "dl" }.allSatisfy { !$0.isOffloaded })
        #expect(outcome.cardsAdded.count == 3)
    }

    @Test func applyingAPlanThatStartsLaterParksEveryNewLiftUntilItStarts() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let plan = try PlanApplier.apply(
            PlanFixtures.phased,
            parameters: PlanParameters(startDate: PlanFixtures.day(7), raceDate: nil, longRunWeekday: nil, firstWeekday: 2),
            in: context, now: PlanFixtures.monday
        ).plan
        var cards = try context.fetch(FetchDescriptor<StrengthExercise>())
        #expect(cards.count == 3)
        #expect(cards.allSatisfy { $0.isOffloaded && $0.planPhaseIndex == PlanPhaseBoard.awaitingStart },
                "this week stays the athlete's")

        cards = try context.fetch(FetchDescriptor<StrengthExercise>())
        PlanPhaseBoard.reconcile(cards, planWeek: StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: PlanFixtures.day(7)))
        #expect(cards.filter { $0.planItemID != "dl" }.allSatisfy { !$0.isOffloaded && $0.planPhaseIndex == 0 },
                "on the start date the plan's lifts join")
        #expect(try #require(cards.first { $0.planItemID == "dl" }).isOffloaded, "Build's lift still waits")
    }

    @Test func aPlanWithoutPhaseScopedLiftsAlsoWaitsForItsStart() throws {
        var plain = PlanFixtures.phased
        plain.strength?.base = PlanFixtures.phased.strength!.base.map { var item = $0; item.phases = nil; item.phaseChanges = nil; return item }
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        _ = try PlanApplier.apply(
            plain,
            parameters: PlanParameters(startDate: PlanFixtures.day(14), raceDate: nil, longRunWeekday: nil, firstWeekday: 2),
            in: context, now: PlanFixtures.monday
        )
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).allSatisfy(\.isOffloaded))
    }

    /// The athlete's board (a bench press on Wednesday) replaced by a
    /// plan starting in two weeks, as Apply does it.
    private func appliedLater(_ preset: PlanPreset = PlanFixtures.phased) throws -> (ModelContext, TrainingPlan, StrengthExercise) {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let bench = StrengthExercise(name: "Bench Press", libraryExerciseID: "bench-press", muscleGroup: .chest, weekdayIndex: 4)
        context.insert(bench)
        let parameters = PlanParameters(startDate: PlanFixtures.day(14), raceDate: nil, longRunWeekday: nil, firstWeekday: 2)
        let layout = PlanMaterializer.layout(preset, parameters: parameters, library: PlanFixtures.library, groups: PlanFixtures.groups)
        let swap = ScheduleSwap.clear(for: Set(preset.disciplines), layout: layout, firstWeekday: 2, useMetricUnits: false,
                                      keepBackup: false, keepCardsUntilStart: true, in: context, now: PlanFixtures.monday)
        let plan = try PlanApplier.apply(preset, parameters: parameters, in: context, now: PlanFixtures.monday, retiring: swap.retiring).plan
        return (context, plan, bench)
    }

    @Test func theCardsAPlanReplacesStayUntilItStarts() throws {
        let (context, plan, bench) = try appliedLater()
        #expect(bench.retiresWithPlanID == plan.id && !bench.isOffloaded)
        let before = StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: PlanFixtures.day(13))
        let all = try context.fetch(FetchDescriptor<StrengthExercise>())
        #expect(PlanPhaseBoard.retiring(all, planWeek: before).isEmpty)
        let started = StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: PlanFixtures.day(14))
        #expect(PlanPhaseBoard.retiring(all, planWeek: started) == [bench])
    }

    @Test func stoppingBeforeTheStartLeavesTheAthletesWeekAsItWas() throws {
        let (context, plan, bench) = try appliedLater()
        let summary = PlanTransitions.stopSummary(plan, now: PlanFixtures.day(3), in: context)
        #expect(summary.parkedLifts == 3 && summary.beforeStart)
        PlanTransitions.stop(plan, keepSessions: true, now: PlanFixtures.day(3), useMetricUnits: false, in: context)
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()) == [bench], "the plan's waiting lifts go")
        #expect(bench.retiresWithPlanID == nil && !bench.isOffloaded)
    }

    @Test func undoingBeforeTheStartLeavesTheAthletesWeekAsItWas() throws {
        let (context, plan, bench) = try appliedLater()
        PlanRemover.undoApply(plan, in: context)
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()) == [bench])
        #expect(bench.retiresWithPlanID == nil)
    }

    @Test func attachingToACardioPlanThatHasntStartedWaitsToo() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        var cardio = PlanFixtures.hybrid
        cardio.disciplines = [.cardio]
        cardio.strength = nil
        let parent = try PlanApplier.apply(
            cardio, parameters: PlanParameters(startDate: PlanFixtures.day(14), firstWeekday: 2), in: context, now: PlanFixtures.monday
        ).plan
        var strength = PlanFixtures.hybrid
        strength.disciplines = [.strength]
        strength.cardio = nil
        let bench = StrengthExercise(name: "Bench Press", weekdayIndex: 4)
        context.insert(bench)
        let child = try PlanApplier.attach(strength, to: parent, firstWeekday: 2, strategy: .liftFree, pinned: [],
                                           in: context, now: PlanFixtures.monday, retiring: [bench]).plan
        let cards = try context.fetch(FetchDescriptor<StrengthExercise>()).filter { $0.planID == child.id }
        #expect(!cards.isEmpty && cards.allSatisfy(\.isOffloaded))
        #expect(bench.retiresWithPlanID == child.id)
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
        #expect(over?.week == 3 && over?.isHeld == true, "past the end, placement stays at the last week")
        let all = try context.fetch(FetchDescriptor<StrengthExercise>())
        PlanPhaseBoard.reconcile(all, planWeek: StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: PlanFixtures.day(15)))
        #expect(PlanPhaseBoard.waiting(all, planWeek: over).isEmpty, "no invitations once the plan is over")
        #expect(PlanPhaseBoard.isParked(deadlift, planWeek: over), "but Settle still knows to remove it")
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

    // MARK: Settle / Run it again confirmations

    @Test func settleSummaryListsWhatStaysAndWhatGoes() throws {
        let (context, plan) = try appliedPhased()
        let all = try context.fetch(FetchDescriptor<StrengthExercise>())
        PlanPhaseBoard.reconcile(all, planWeek: StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: PlanFixtures.day(15)))
        let summary = PlanTransitions.settleSummary(plan, now: PlanFixtures.day(30), in: context)
        #expect(summary.keptWeek == 4 && summary.keptLifts == 2 && summary.unrecordedSessions == 0)
        #expect(summary.removedLifts == ["Conventional Deadlift"])
        #expect(summary.message == """
            Your 2 lifts become your own steady week, keeping week 4's targets and sets.

            1 unused lift waiting in Offloaded is removed: Conventional Deadlift.

            The plan ends. Recorded workouts and lifts are never removed.
            """)
        // What it says is what settling does.
        PlanTransitions.settle(plan, now: PlanFixtures.day(30), useMetricUnits: false, in: context)
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).count == 2)
    }

    @Test func settleSummaryMentionsSessionsThatStay() {
        let summary = PlanSettleSummary(planName: "P", keptWeek: 7, keptLifts: 1, removedLifts: ["A", "B"], unrecordedSessions: 3)
        #expect(summary.message.hasPrefix("Your 1 lift becomes your own steady week, keeping week 7's target and sets."))
        #expect(summary.message.contains("2 unused lifts waiting in Offloaded are removed: A and B."))
        #expect(summary.message.contains("3 unrecorded sessions stay on your calendar as your own."))
    }

    @Test func runAgainSummaryListsWhatChanges() throws {
        let (context, plan) = try appliedPhased()
        let squat = try #require(card("sq", in: context))
        squat.targetValue = 200
        context.insert(StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(26), value: 250, metric: .weight, measurement: .average))
        let summary = try #require(PlanTransitions.runAgainSummary(plan, startDate: PlanFixtures.day(35), useMetricUnits: false,
                                                                   now: PlanFixtures.day(30), in: context))
        #expect(summary.lengthWeeks == 4 && summary.sessionsAdded == 0 && summary.reusedLifts == 3)
        #expect(summary.parkedAgain == 1, "the deadlift starts in Offloaded again")
        #expect(summary.backToWeek == 0)
        #expect(summary.targetChanges.map(\.name) == ["Back Squat"])
        #expect(summary.targetChanges.first?.text.contains("230") == true && summary.targetChanges.first?.text.contains("250") == true,
                "from what the board shows to the latest record")
        #expect(summary.message.contains("Your 3 lifts are reused, keeping their days and notes."))
        #expect(summary.message.contains("1 lift for later phases waits in Offloaded again."))
        #expect(summary.message.hasPrefix("Starts again "))
    }

    @Test func runAgainSummaryCountsLiftsGoingBackIntoTheWeek() throws {
        let (context, plan) = try appliedPhased()
        let press = try #require(card("press", in: context))
        let all = try context.fetch(FetchDescriptor<StrengthExercise>())
        StrengthBoardPlanner.move(press, toDay: press.weekdayIndex, offloaded: true, before: nil, in: all)
        let summary = try #require(PlanTransitions.runAgainSummary(plan, startDate: PlanFixtures.day(35), useMetricUnits: false,
                                                                   now: PlanFixtures.day(30), in: context))
        #expect(summary.backToWeek == 1)
        #expect(summary.message.contains("1 lift in Offloaded goes back into your week, including any you moved there yourself."))
        let many = PlanRunAgainSummary(planName: "P", startText: "Mon, Dec 14", lengthWeeks: 8, sessionsAdded: 24, reusedLifts: 6,
                                       backToWeek: 0, parkedAgain: 0,
                                       targetChanges: (1...6).map { .init(name: "L\($0)", text: "1 → 2") }, unrecordedSessions: 1)
        #expect(many.message.hasPrefix("Starts again Mon, Dec 14 for 8 weeks, adding 24 cardio sessions."))
        #expect(many.message.contains("L4 1 → 2; and 2 more."))
        #expect(many.message.contains("1 unrecorded session from this run stays as your own."))
    }

    // MARK: Before the plan starts (the "pre" phase)

    /// The plan's week while it hasn't started: it starts on `day(7)`.
    private func pre(preset: PlanPreset = PlanFixtures.phased) -> StrengthPlanWeek {
        StrengthPlanWeek(planID: planID, preset: preset, week: 0, lengthWeeks: 4, startsOn: PlanFixtures.day(7))
    }

    /// The board right after a future apply: squat and deadlift (Build
    /// only) new, the athlete's own press adopted, the curl not the plan's.
    private func placedBeforeStart() -> [StrengthExercise] {
        let cards = board()
        let press = named("Overhead Press", in: cards)
        let new = cards.filter { $0.planID == planID && $0 !== press }
        PlanPhaseBoard.placeBeforeStart(new: new, kept: [press], in: cards)
        return cards
    }

    @Test func beforeTheStartNewCardsWaitAndAdoptedOnesStay() {
        let cards = placedBeforeStart()
        for name in ["Back Squat", "Deadlift"] {
            #expect(named(name, in: cards).isOffloaded && named(name, in: cards).planPhaseIndex == PlanPhaseBoard.awaitingStart, "\(name)")
        }
        let press = named("Overhead Press", in: cards)
        #expect(!press.isOffloaded && press.planPhaseIndex == PlanPhaseBoard.placedBeforeStart)
        #expect(!named("Curl", in: cards).isOffloaded && named("Curl", in: cards).planPhaseIndex == nil, "not the plan's")
        #expect(!PlanPhaseBoard.reconcile(cards, planWeek: pre()), "nothing moves before the start")
        #expect(PlanPhaseBoard.waiting(cards, planWeek: pre()).isEmpty, "no Add All banner before the start")
    }

    @Test func onTheStartDateTheWaitingCardsJoinByThemselves() {
        let cards = placedBeforeStart()
        #expect(PlanPhaseBoard.reconcile(cards, planWeek: week(0)))
        let squat = named("Back Squat", in: cards), press = named("Overhead Press", in: cards)
        #expect(!squat.isOffloaded, "Apply was the go-ahead")
        #expect(!press.isOffloaded, "the adopted card stays")
        #expect(squat.planPhaseIndex == 0 && press.planPhaseIndex == 0)
        let deadlift = named("Deadlift", in: cards)
        #expect(deadlift.isOffloaded && deadlift.planPhaseIndex == 0, "not its phase yet")
        #expect(!named("Curl", in: cards).isOffloaded)
        PlanPhaseBoard.reconcile(cards, planWeek: week(2))
        #expect(PlanPhaseBoard.isWaiting(deadlift, planWeek: week(2)), "a later phase still waits for the athlete")
    }

    @Test func theAthletesMovesBeforeTheStartStand() {
        let cards = placedBeforeStart()
        // Pulled in early.
        let squat = named("Back Squat", in: cards)
        StrengthBoardPlanner.move(squat, toDay: 1, offloaded: false, before: nil, in: cards)
        PlanPhaseBoard.settle(squat, planWeek: pre())
        #expect(squat.planPhaseIndex == PlanPhaseBoard.placedBeforeStart)
        // Reordered inside Offloaded: still waiting for the start.
        let deadlift = named("Deadlift", in: cards)
        PlanPhaseBoard.settle(deadlift, planWeek: pre())
        #expect(deadlift.planPhaseIndex == PlanPhaseBoard.awaitingStart)
        // The adopted card offloaded on purpose.
        let press = named("Overhead Press", in: cards)
        StrengthBoardPlanner.move(press, toDay: 3, offloaded: true, before: nil, in: cards)
        PlanPhaseBoard.settle(press, planWeek: pre())

        PlanPhaseBoard.reconcile(cards, planWeek: week(0))
        #expect(!squat.isOffloaded)
        #expect(press.isOffloaded && PlanPhaseBoard.isWaiting(press, planWeek: week(0)),
                "offloaded before the start: it waits to be added, like a phase starting")
    }

    @Test func beforeTheStartWaitingCardsAreParked() {
        let cards = placedBeforeStart()
        #expect(PlanPhaseBoard.isParked(named("Back Squat", in: cards), planWeek: pre()))
        #expect(PlanPhaseBoard.isParked(named("Deadlift", in: cards), planWeek: pre()))
        #expect(!PlanPhaseBoard.isParked(named("Overhead Press", in: cards), planWeek: pre()), "adopted, in the week")
        let squat = named("Back Squat", in: cards)
        StrengthBoardPlanner.move(squat, toDay: 1, offloaded: false, before: nil, in: cards)
        PlanPhaseBoard.settle(squat, planWeek: pre())
        #expect(!PlanPhaseBoard.isParked(squat, planWeek: pre()), "added early")
    }

    @Test func replacedCardsRetireOnlyOnceThePlanStarts() {
        let own = StrengthExercise(name: "Bench Press", weekdayIndex: 2)
        own.retiresWithPlanID = planID
        let other = StrengthExercise(name: "Row", weekdayIndex: 2)
        other.retiresWithPlanID = UUID()
        let plain = StrengthExercise(name: "Curl", weekdayIndex: 2)
        let cards = [own, other, plain]
        #expect(PlanPhaseBoard.retiring(cards, planWeek: pre()).isEmpty)
        #expect(PlanPhaseBoard.retiring(cards, planWeek: nil).isEmpty)
        #expect(PlanPhaseBoard.retiring(cards, planWeek: week(0)).map(\.name) == ["Bench Press"])
    }

    @Test func labelsBeforeTheStart() {
        let cards = placedBeforeStart()
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("MMM d")
        let date = formatter.string(from: PlanFixtures.day(7))
        #expect(pre().isBeforeStart && !week(0).isBeforeStart)
        #expect(pre().joinsLabel(for: named("Back Squat", in: cards)) == "Starts \(date)")
        #expect(pre().joinsLabel(for: named("Deadlift", in: cards)) == "Joins wk 3 · Build", "a later phase says when it joins")
        #expect(pre().joinsLabel(for: named("Overhead Press", in: cards)) == nil, "already in the week")
        #expect(week(0).joinsLabel(for: named("Back Squat", in: cards)) == nil)

        let replaced = StrengthExercise(name: "Bench Press")
        replaced.retiresWithPlanID = planID
        #expect(pre().retiresLabel(for: replaced) == "Until \(date)")
        #expect(week(0).retiresLabel(for: replaced) == nil)
        #expect(pre().retiresLabel(for: named("Back Squat", in: cards)) == nil)
    }
}
