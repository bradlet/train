//
//  PlanHeaderStateTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - PlanProgress Tests

struct PlanHeaderStateTests {

    private let calendar = PlanCalendar(startDate: PlanFixtures.monday, lengthWeeks: 3)

    @Test func insideAWeekShowsWeekPhaseAndLight() {
        let state = PlanHeaderState(name: "Fixture 10K", preset: PlanFixtures.race, calendar: calendar, now: PlanFixtures.day(9))
        #expect(state.detail == "Week 2 of 3 · Build · Light week")
        #expect(state.currentWeek == 1 && state.nudgeFromWeek == 1)
        #expect(!state.canNudgeEarlier, "would overlap week 1")
        #expect(!state.canUndoNudge && !state.offersWhatNext)
        #expect(state.segments == [PlanTimelineSegment(phase: .build, weeks: 0..<2), PlanTimelineSegment(phase: .taper, weeks: 2..<3)])
    }

    @Test func beforeGapAfterAndTheLastWeek() {
        let before = PlanHeaderState(name: "P", preset: PlanFixtures.race, calendar: calendar, now: PlanFixtures.day(-3))
        #expect(before.detail.hasPrefix("Starts ") && before.nudgeFromWeek == 0 && before.canNudgeEarlier)
        let shifted = calendar.shifted(fromWeek: 1, byDays: 7)
        let gap = PlanHeaderState(name: "P", preset: PlanFixtures.race, calendar: shifted, now: PlanFixtures.day(9))
        #expect(gap.position == .gap && gap.nudgeFromWeek == 1 && gap.detail.hasPrefix("Resumes "))
        #expect(gap.canNudgeEarlier && gap.canUndoNudge)
        let last = PlanHeaderState(name: "P", preset: PlanFixtures.race, calendar: calendar, now: PlanFixtures.day(15))
        #expect(last.offersWhatNext && last.currentWeek == 2)
        let after = PlanHeaderState(name: "P", preset: PlanFixtures.race, calendar: calendar, now: PlanFixtures.day(30))
        #expect(after.detail == "Finished · choose what’s next" && after.offersWhatNext && !after.canNudgeEarlier)
    }

    @Test func beforeAPlanJoinedLaterItStartsAtTheJoinedWeek() {
        let joined = PlanCalendar(startDate: PlanFixtures.monday, lengthWeeks: 3, firstWeek: 1)
        let before = PlanHeaderState(name: "P", preset: PlanFixtures.race, calendar: joined, now: PlanFixtures.day(3))
        #expect(before.position == .before && before.currentWeek == nil)
        #expect(before.nudgeFromWeek == 1)
        let joinDay = PlanCalendar(startDate: PlanFixtures.day(7), lengthWeeks: 2)
        let expected = PlanHeaderState(name: "P", preset: PlanFixtures.race, calendar: joinDay, now: PlanFixtures.day(3)).detail
        #expect(before.detail == expected, "starts on the joined week's first day")
        let inside = PlanHeaderState(name: "P", preset: PlanFixtures.race, calendar: joined, now: PlanFixtures.day(9))
        #expect(inside.detail == "Week 2 of 3 · Build · Light week", "weeks keep their own numbers")
    }

    @Test func steadyPlansHaveNoTimelineOrEnd() {
        let steady = PlanHeaderState(name: "Base", preset: PlanFixtures.hybrid, calendar: PlanCalendar(startDate: PlanFixtures.monday, lengthWeeks: 0), now: PlanFixtures.day(40))
        #expect(steady.detail == "Steady plan" && steady.segments.isEmpty && !steady.offersWhatNext)
    }
}

struct MissedWeekDetectorTests {

    private func applied() throws -> (ModelContext, TrainingPlan) {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let plan = try PlanApplier.apply(PlanFixtures.race, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2), in: context).plan
        return (context, plan)
    }

    @Test func previousWeekOnlyDuringTheFollowingWeek() {
        let calendar = PlanCalendar(startDate: PlanFixtures.monday, lengthWeeks: 3)
        #expect(MissedWeekDetector.previousWeek(calendar: calendar, now: PlanFixtures.day(3)) == nil)
        #expect(MissedWeekDetector.previousWeek(calendar: calendar, now: PlanFixtures.day(8)) == 0)
        #expect(MissedWeekDetector.previousWeek(calendar: calendar, now: PlanFixtures.day(15)) == 1)
        #expect(MissedWeekDetector.previousWeek(calendar: calendar, now: PlanFixtures.day(40)) == nil)
    }

    @Test func aMostlyUndoneWeekIsReportedAndDismissible() throws {
        let (context, plan) = try applied()
        let sessions = PlanShifter.sessions(of: plan, in: context)
        let missed = try #require(MissedWeekDetector.check(planID: plan.id, calendar: plan.calendar, preset: plan.preset,
                                                            sessions: sessions, cards: [], records: [], now: PlanFixtures.day(8)))
        #expect(missed.week == 0 && missed.planned == 3 && missed.done == 0)
        let raw = MissedWeekDetector.dismiss(missed, in: "")
        #expect(MissedWeekDetector.isDismissed(missed, in: raw))
        for session in sessions where session.planWeekIndex == 0 { session.workout = Workout(draftFrom: session) }
        #expect(MissedWeekDetector.check(planID: plan.id, calendar: plan.calendar, preset: plan.preset,
                                         sessions: sessions, cards: [], records: [], now: PlanFixtures.day(8)) == nil)
    }

    @Test func strengthCountsLoggedPlanCards() {
        let planID = UUID()
        let preset = PlanFixtures.hybrid
        let card = StrengthExercise(name: "Squat", libraryExerciseID: "back-squat")
        card.planID = planID
        card.planItemID = "sq"
        let calendar = PlanCalendar(startDate: PlanFixtures.monday, lengthWeeks: 0)
        let missed = MissedWeekDetector.check(planID: planID, calendar: calendar, preset: preset, sessions: [], cards: [card], records: [], now: PlanFixtures.day(8))
        #expect(missed?.planned == 1 && missed?.done == 0)
        let record = StrengthRecord(liftKey: "back-squat", slotID: card.id)
        record.planID = planID
        record.planWeekIndex = 0
        #expect(MissedWeekDetector.check(planID: planID, calendar: calendar, preset: preset, sessions: [], cards: [card], records: [record], now: PlanFixtures.day(8)) == nil)
    }

    @Test func raceAnchoredPlansDefaultToCarryingOn() {
        #expect(MissedWeekDetector.choices(raceAnchored: true).first == .carryOn)
        #expect(MissedWeekDetector.choices(raceAnchored: false).first == .repeatWeek)
        #expect(MissedWeekDetector.choices(raceAnchored: true) == [.carryOn, .repeatWeek], "no manual light week")
    }
}

struct PlanSessionEditorTests {

    @Test func scopeEditsReachTheSameSlotAndScale() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        var preset = PlanFixtures.race
        preset.cardio?.weeks[1].sessions[0].distance = 6
        let plan = try PlanApplier.apply(preset, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2), in: context).plan
        let sessions = PlanShifter.sessions(of: plan, in: context)
        let easy = sessions.filter { $0.type == .easyRun }.sorted { $0.date < $1.date }
        #expect(easy.count == 3)
        let first = easy[0]
        #expect(PlanSessionEditor.siblings(of: first, originalType: .easyRun, in: sessions, scope: .thisSession).isEmpty)
        let later = PlanSessionEditor.siblings(of: first, originalType: .easyRun, in: sessions, scope: .thisAndLater)
        #expect(Set(later.map(\.id)) == Set([easy[1].id, easy[2].id]), "same plan day, same type, later weeks")
        let before = PlanSessionFields(first)
        let oldSecond = easy[1].distanceMiles
        first.distanceMiles *= 2
        first.name = "Steady run"
        first.date = PlanCalendar.adding(days: 1, to: first.date)
        PlanSessionEditor.carry(from: before, to: PlanSessionFields(first), dayDelta: 1, siblings: later)
        #expect(abs(easy[1].distanceMiles - oldSecond * 2) < 0.0001, "scaled, not copied")
        #expect(easy[1].name == "Steady run")
        #expect(PlanShifter.isMoved(easy[1], plan: plan))
        #expect(easy[1].planID == plan.id)
    }

    @Test func wholePlanIncludesEarlierWeeksButNeverRecorded() {
        let planID = UUID()
        func session(_ week: Int, done: Bool = false) -> Exercise {
            let e = Exercise(name: "Run", type: .easyRun, durationSeconds: 1800, distanceMiles: 3, date: PlanFixtures.day(7 * week))
            e.planID = planID
            e.planWeekIndex = week
            e.planDayOffset = 0
            if done { e.workout = Workout(draftFrom: e) }
            return e
        }
        let edited = session(2)
        let all = [session(0), session(1, done: true), edited, session(3)]
        let whole = PlanSessionEditor.siblings(of: edited, originalType: .easyRun, in: all, scope: .wholePlan)
        #expect(whole.map(\.planWeekIndex) == [0, 3])
        let before = PlanSessionFields(edited)
        var after = before
        after.durationSeconds = 2700
        after.type = .tempoRun
        PlanSessionEditor.carry(from: before, to: after, dayDelta: 0, siblings: whole)
        #expect(whole.allSatisfy { $0.durationSeconds == 2700 && $0.type == .tempoRun })
        #expect(all[1].type == .easyRun)
    }
}

struct PlanTransitionsTests {

    private var program: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.lengthWeeks = 4
        preset.anchor = .start
        preset.phases = [PlanPhase(name: .build, weeks: [1, 3]), PlanPhase(name: .peak, weeks: [4, 4])]
        preset.strength?.phaseRules = ["peak": .maintain]
        preset.cardio?.weeks = (1...4).map { PresetCardioWeek(week: $0, sessions: [PresetCardioSession(day: 2, type: "Easy Run", distance: 4)]) }
        return preset
    }

    private func applied() throws -> (ModelContext, TrainingPlan) {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        context.insert(StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(-2), value: 200, metric: .weight, measurement: .average))
        let plan = try PlanApplier.apply(program, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2), in: context, now: PlanFixtures.monday).plan
        return (context, plan)
    }

    private func squat(_ context: ModelContext) throws -> StrengthExercise {
        try #require(try context.fetch(FetchDescriptor<StrengthExercise>()).first { $0.libraryExerciseID == "back-squat" })
    }

    @Test func stopKeepsTheCurrentWeeksTargetsAndCards() throws {
        let (context, plan) = try applied()
        PlanTransitions.stop(plan, keepSessions: false, now: PlanFixtures.day(15), useMetricUnits: false, in: context)
        let card = try squat(context)
        #expect(card.targetValue == 220, "week 3: two steps of 10 lb, so nothing jumps backwards")
        #expect(card.planID == nil, "the card stays as the athlete's own")
        #expect(plan.status == .stopped)
        #expect(try context.fetch(FetchDescriptor<Exercise>()).isEmpty, "unrecorded sessions removed")
    }

    @Test func freezingInAMaintenanceWeekUsesTheLastFullWeek() throws {
        let (context, plan) = try applied()
        PlanTransitions.settle(plan, useMetricUnits: false, in: context)
        let card = try squat(context)
        #expect(card.targetValue == 220 && card.plannedSets == 3, "week 3 (full), not the maintenance set count")
        #expect(plan.status == .finished)
    }

    @Test func runItAgainRebasesOnRecords() throws {
        let (context, plan) = try applied()
        context.insert(StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(26), value: 235, metric: .weight, measurement: .average))
        let again = try #require(try PlanTransitions.runAgain(plan, startDate: PlanFixtures.day(28), firstWeekday: 2, in: context))
        #expect(plan.status == .finished)
        #expect(again.plan.startDate == PlanFixtures.day(28))
        let card = try squat(context)
        #expect(card.planID == again.plan.id && card.targetValue == 235)
        #expect(try context.fetch(FetchDescriptor<StrengthRecord>()).count == 2, "records untouched")
    }

    @Test func stopSummaryWordsTheDialog() {
        let none = PlanStopSummary(planName: "P", upcomingSessions: 0, missedSessions: 0, parkedLifts: 0, hasLifts: true)
        #expect(!none.offersSessionChoice)
        #expect(none.message == "Your lifts stay on the board with this week's targets and sets. Recorded workouts and lifts are never removed.")
        let both = PlanStopSummary(planName: "P", upcomingSessions: 6, missedSessions: 2, parkedLifts: 1, hasLifts: true)
        #expect(both.keepTitle == "Keep 6 Upcoming Sessions" && both.removeTitle == "Remove 8 Unrecorded Sessions")
        #expect(both.message.contains("including 2 missed ones from past weeks"))
        #expect(both.message.contains("1 lift waiting in Offloaded for a phase you won't reach is removed."))
        let missedOnly = PlanStopSummary(planName: "P", upcomingSessions: 0, missedSessions: 1, parkedLifts: 2, hasLifts: false)
        #expect(missedOnly.keepTitle == "Keep Unrecorded Sessions" && missedOnly.removeTitle == "Remove 1 Unrecorded Session")
        #expect(missedOnly.message.contains("including 1 missed one") && !missedOnly.message.contains("Your lifts"))
        #expect(missedOnly.message.contains("2 lifts waiting in Offloaded for a phase you won't reach are removed."))
        let early = PlanStopSummary(planName: "P", upcomingSessions: 0, missedSessions: 0, parkedLifts: 3, hasLifts: true, beforeStart: true)
        #expect(early.message == "Your lifts stay as they are. The plan's 3 lifts waiting in Offloaded for its start are removed. "
                + "Recorded workouts and lifts are never removed.")
    }
}
