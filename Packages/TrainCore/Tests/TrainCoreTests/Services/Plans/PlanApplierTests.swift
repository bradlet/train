//
//  PlanApplierTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - PlanApplier / Remover / Shifter Tests

struct PlanApplierTests {

    private func context() -> ModelContext { ModelContext(TrainSchema.makeInMemoryContainer()) }
    private func raceParams() -> PlanParameters {
        PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2)
    }

    @Test func applyAddsLinkedSessionsAndCards() throws {
        let context = context()
        let existing = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", weekdayIndex: 1)
        context.insert(existing)
        let outcome = try PlanApplier.apply(PlanFixtures.hybrid, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2), in: context, now: PlanFixtures.monday)
        #expect(outcome.sessionsAdded == 2 * PlanMaterializer.steadyHorizonWeeks)
        #expect(outcome.cardsAdopted == ["Back Squat"], "the athlete's own card joins the plan instead of being doubled")
        #expect(existing.planID == outcome.plan.id && existing.planItemID == "sq" && existing.plannedSets == 3)
        #expect(outcome.cardsSkipped.isEmpty)
        #expect(outcome.cardsAdded.count == 2)
        let sessions = try context.fetch(FetchDescriptor<Exercise>())
        #expect(sessions.allSatisfy { $0.planID == outcome.plan.id && $0.planWeekIndex != nil && $0.planDayOffset != nil })
        #expect(sessions.filter(\.isKeyWorkout).count == PlanMaterializer.steadyHorizonWeeks)
        let cards = try context.fetch(FetchDescriptor<StrengthExercise>()).filter { $0.planID == outcome.plan.id }
        #expect(Set(cards.compactMap(\.planItemID)) == ["sq", "row", "rdl"])
        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).contains { $0.liftKey == "romanian-deadlift" })
        #expect(outcome.plan.preset?.id == "fixture-hybrid", "the preset is snapshotted")
        #expect(outcome.plan.disciplines == [.cardio, .strength])
    }

    @Test func oneActivePlanPerTrackAndRaceNeedsADate() throws {
        let context = context()
        _ = try PlanApplier.apply(PlanFixtures.race, parameters: raceParams(), in: context)
        #expect(throws: PlanApplyError.trackBusy(.cardio, planName: "Fixture 10K")) {
            try PlanApplier.apply(PlanFixtures.hybrid, parameters: raceParams(), in: context)
        }
        var noDate = raceParams()
        noDate.raceDate = nil
        #expect(throws: PlanApplyError.missingRaceDate) {
            try PlanApplier.apply(PlanFixtures.race, parameters: noDate, in: ModelContext(TrainSchema.makeInMemoryContainer()))
        }
    }

    @Test func trainingInclusionFollowsTheAthletesDefaults() throws {
        let context = context()
        var preset = PlanFixtures.race
        preset.cardio?.weeks[0].sessions.append(PresetCardioSession(day: 4, type: "Walk", duration: 30))
        _ = try PlanApplier.apply(preset, parameters: raceParams(), in: context)
        let walk = try context.fetch(FetchDescriptor<Exercise>()).first { $0.type == .walk }
        #expect(walk?.countsTowardTraining == false, "walks are excluded on a fresh install")
    }

    @Test func steadyTopUpAddsOnlyMissingWeeks() throws {
        let context = context()
        let params = PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2)
        let plan = try PlanApplier.apply(PlanFixtures.hybrid, parameters: params, in: context, now: PlanFixtures.monday).plan
        var sessions = try context.fetch(FetchDescriptor<Exercise>())
        #expect(PlanApplier.topUp(plan, sessions: sessions, in: context, now: PlanFixtures.monday) == 0)
        let threeWeeksOn = PlanFixtures.day(21)
        #expect(PlanApplier.topUp(plan, sessions: sessions, in: context, now: threeWeeksOn) == 6)
        sessions = try context.fetch(FetchDescriptor<Exercise>())
        #expect(sessions.compactMap(\.planWeekIndex).max() == 3 + PlanMaterializer.steadyHorizonWeeks - 1)
        #expect(PlanApplier.topUp(plan, sessions: sessions, in: context, now: threeWeeksOn) == 0, "idempotent")
    }

    @Test func topUpSteadyPlansCoversEveryRunningRepeatingPlan() throws {
        let context = context()
        let params = PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2)
        let plan = try PlanApplier.apply(PlanFixtures.hybrid, parameters: params, in: context, now: PlanFixtures.monday).plan
        #expect(PlanApplier.topUpSteadyPlans(in: context, now: PlanFixtures.day(21)) == 6)
        #expect(PlanApplier.topUpSteadyPlans(in: context, now: PlanFixtures.day(21)) == 0, "idempotent")
        PlanTransitions.stop(plan, keepSessions: true, now: PlanFixtures.day(21), useMetricUnits: false, in: context)
        #expect(PlanApplier.topUpSteadyPlans(in: context, now: PlanFixtures.day(60)) == 0, "a stopped plan isn't topped up")
    }

    @Test func undoRemovesUnrecordedWorkAndKeepsRecords() throws {
        let context = context()
        let outcome = try PlanApplier.apply(PlanFixtures.hybrid, parameters: raceParams(), in: context, now: PlanFixtures.monday)
        let sessions = try context.fetch(FetchDescriptor<Exercise>())
        sessions[0].workout = Workout(draftFrom: sessions[0])
        context.insert(StrengthRecord(liftKey: "romanian-deadlift", value: 135))
        PlanRemover.undoApply(outcome.plan, in: context)
        let left = try context.fetch(FetchDescriptor<Exercise>())
        #expect(left.count == 1 && left[0].planID == nil, "the recorded session stays, unlinked from the deleted plan")
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<StrengthRecord>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<TrainingPlan>()).isEmpty)
    }

    @Test func stopKeepingAsOwnUnlinksEverything() throws {
        let context = context()
        let outcome = try PlanApplier.apply(PlanFixtures.hybrid, parameters: raceParams(), in: context, now: PlanFixtures.monday)
        PlanRemover.end(outcome.plan, sessions: .keepAsOwn, cards: .keepAsOwn, in: context)
        #expect(outcome.plan.status == .stopped)
        #expect(try context.fetch(FetchDescriptor<Exercise>()).allSatisfy { $0.planID == nil })
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).allSatisfy { $0.planID == nil && $0.planItemID == nil })
        #expect(PlanApplier.activePlan(for: .cardio, in: PlanApplier.livePlans(in: context)) == nil)
    }
}

struct PlanShifterTests {

    private func applied() throws -> (ModelContext, TrainingPlan, [Exercise]) {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let plan = try PlanApplier.apply(PlanFixtures.race, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2), in: context).plan
        let sessions = PlanShifter.sessions(of: plan, in: context).sorted { $0.date < $1.date }
        return (context, plan, sessions)
    }

    @Test func aMovedSessionKeepsItsMoveThroughANudge() throws {
        let (_, plan, sessions) = try applied()
        let moved = sessions[1] // week 0 tempo, Thursday (day 3)
        let original = moved.date
        moved.date = PlanCalendar.adding(days: 1, to: original) // athlete drags it to Friday
        let untouched = sessions[0]
        let untouchedDate = untouched.date
        #expect(PlanShifter.isMoved(moved, plan: plan))
        #expect(!PlanShifter.isMoved(untouched, plan: plan))

        #expect(PlanShifter.shift(plan, fromWeek: 0, byDays: 7, sessions: sessions))
        #expect(moved.date == PlanCalendar.adding(days: 8, to: original), "moved session shifts by the same week, keeping its +1 day")
        #expect(untouched.date == PlanCalendar.adding(days: 7, to: untouchedDate))
        #expect(PlanShifter.isMoved(moved, plan: plan), "still marked moved")
        #expect(!PlanShifter.isMoved(untouched, plan: plan), "still on plan")
        #expect(moved.planID == plan.id, "the link is never broken")
    }

    @Test func recordedSessionsAndEarlierWeeksNeverMove() throws {
        let (_, plan, sessions) = try applied()
        let recorded = sessions.last { $0.planWeekIndex == 1 }!
        recorded.workout = Workout(draftFrom: recorded)
        let recordedDate = recorded.date
        let weekZero = sessions.first!
        let weekZeroDate = weekZero.date
        let laterUnrecorded = sessions.first { $0.planWeekIndex == 1 && !$0.isCompleted }!
        let laterDate = laterUnrecorded.date
        PlanShifter.shift(plan, fromWeek: 1, byDays: 7, sessions: sessions)
        #expect(recorded.date == recordedDate)
        #expect(weekZero.date == weekZeroDate)
        #expect(laterUnrecorded.date == PlanCalendar.adding(days: 7, to: laterDate))
        #expect(plan.calendar.position(of: PlanCalendar.adding(days: 1, to: laterDate)) == .gap)
    }

    @Test func undoRestoresDatesAndOverlapsAreRefused() throws {
        let (_, plan, sessions) = try applied()
        let before = sessions.map(\.date)
        #expect(!PlanShifter.shift(plan, fromWeek: 1, byDays: -7, sessions: sessions), "would overlap week 0")
        #expect(PlanShifter.shift(plan, fromWeek: 1, byDays: 7, sessions: sessions))
        #expect(PlanShifter.undoLastShift(plan, sessions: sessions))
        #expect(sessions.map(\.date) == before)
        #expect(plan.shifts.isEmpty)
        #expect(!PlanShifter.undoLastShift(plan, sessions: sessions))
    }

}
