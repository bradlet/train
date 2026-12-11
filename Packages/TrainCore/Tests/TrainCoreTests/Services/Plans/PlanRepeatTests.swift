//
//  PlanRepeatTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Repeat a Week (#48)

struct PlanRepeatTests {

    private func context() -> ModelContext { ModelContext(TrainSchema.makeInMemoryContainer()) }

    /// A 4-week hybrid plan: a Sunday long run of 5, 6, 7, then 8 (or a
    /// 10 km race when race-anchored), and a squat that steps up weekly.
    private func preset(race: Bool) -> PlanPreset {
        let last = race ? #"{"day":6,"type":"Race","distance":10,"key":true}"# : #"{"day":6,"type":"Long Run","distance":8}"#
        let json = """
        {"schemaVersion":1,"id":"fixture-four","version":1,"name":"Four","persona":"p","disciplines":["cardio","strength"],
         "level":"building","prerequisites":[],"tagline":"t","summary":"s","goodFit":[],"notFor":[],
         "anchor":"\(race ? "race" : "start")",\(race ? #""event":"10k","# : "")"lengthWeeks":4,"unit":"km",
         "phases":[{"name":"build","weeks":[1,3]},{"name":"taper","weeks":[4,4]}],
         "cardio":{"weeks":[
           {"week":1,"sessions":[{"day":6,"type":"Long Run","distance":5}]},
           {"week":2,"sessions":[{"day":6,"type":"Long Run","distance":6}]},
           {"week":3,"sessions":[{"day":6,"type":"Long Run","distance":7}]},
           {"week":4,"sessions":[\(last)]}]},
         "strength":{"base":[{"id":"sq","day":0,"lift":"back-squat","sets":3,"reps":5,"progression":{"kind":"stepEvery","weeks":1}}]}}
        """
        return try! PlanCatalog.decode(Data(json.utf8))
    }

    private func apply(race: Bool, _ context: ModelContext) throws -> TrainingPlan {
        let params = PlanParameters(startDate: PlanFixtures.monday, raceDate: race ? PlanFixtures.day(27) : nil, longRunWeekday: nil, firstWeekday: 2)
        return try PlanApplier.apply(preset(race: race), parameters: params, in: context, now: PlanFixtures.monday).plan
    }

    private func longRuns(_ context: ModelContext) throws -> [Exercise] {
        try context.fetch(FetchDescriptor<Exercise>()).filter { $0.planID != nil }.sorted { $0.date < $1.date }
    }

    private func km(_ miles: Double) -> Double { (miles * 1.609344 * 10).rounded() / 10 }

    @Test func offeredFromAPlanWeekBeforeTheLast() throws {
        let context = context()
        let plan = try apply(race: false, context)
        #expect(PlanRepeat.options(for: plan, now: PlanFixtures.monday)?.choices == [.thisWeek], "nothing to go back to in week 1")
        #expect(PlanRepeat.options(for: plan, now: PlanFixtures.day(8))?.choices == [.thisWeek, .lastWeek])
        #expect(PlanRepeat.options(for: plan, now: PlanFixtures.day(22)) == nil, "not in the last week")
        #expect(PlanRepeat.options(for: plan, now: PlanFixtures.day(-3)) == nil, "not before it starts")
    }

    @Test func neverOfferedOnASteadyPlan() throws {
        let context = context()
        let plan = try PlanApplier.apply(PlanFixtures.hybrid, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2), in: context, now: PlanFixtures.monday).plan
        #expect(PlanRepeat.options(for: plan, now: PlanFixtures.day(8)) == nil)
    }

    @Test func repeatingThisWeekMovesTheRestLaterAndReplaysIt() throws {
        let context = context()
        let plan = try apply(race: false, context)
        let now = PlanFixtures.day(8)   // week 2
        #expect(PlanRepeat.apply(.thisWeek, to: plan, now: now, in: context))

        #expect(plan.calendar.endDate == PlanFixtures.day(34), "the end moves a week later")
        #expect(plan.calendar.replayedWeek(at: PlanFixtures.day(15)) == 1)
        let runs = try longRuns(context)
        #expect(runs.map { km($0.distanceMiles) } == [5, 6, 6, 7, 8])
        let replay = try #require(runs.first { $0.date == PlanFixtures.day(20) })
        #expect(replay.planWeekIndex == nil && !PlanShifter.isMoved(replay, plan: plan), "a replay isn't a plan week of its own")
        #expect(runs.last?.date == PlanFixtures.day(34))

        let strength = try #require(StrengthPlanWeek(plan: plan, overrides: [], now: PlanFixtures.day(15)))
        #expect(strength.week == 1 && !strength.isHeld, "strength repeats the week too")
        #expect(PlanHeaderState(name: "", preset: plan.preset, calendar: plan.calendar, now: PlanFixtures.day(15)).detail.hasPrefix("Repeating week 2"))
    }

    @Test func goingBackReplaysLastWeek() throws {
        let context = context()
        let plan = try apply(race: false, context)
        #expect(PlanRepeat.apply(.lastWeek, to: plan, now: PlanFixtures.day(8), in: context))
        #expect(try longRuns(context).map { km($0.distanceMiles) } == [5, 6, 5, 7, 8])
        #expect(StrengthPlanWeek(plan: plan, overrides: [], now: PlanFixtures.day(15))?.week == 0)
        #expect(!PlanRepeat.apply(.lastWeek, to: plan, now: PlanFixtures.day(15), in: context), "not again while repeating")
    }

    @Test func recordedSessionsStayPut() throws {
        let context = context()
        let plan = try apply(race: false, context)
        let first = try #require(try longRuns(context).first)
        first.workout = Workout(durationSeconds: 1800, distanceMiles: first.distanceMiles)
        #expect(PlanRepeat.apply(.thisWeek, to: plan, now: PlanFixtures.monday, in: context))
        #expect(first.date == PlanFixtures.day(6) && first.planWeekIndex == 0)
    }

    @Test func undoRemovesTheReplayAndMovesTheRestBack() throws {
        let context = context()
        let plan = try apply(race: false, context)
        #expect(PlanRepeat.apply(.thisWeek, to: plan, now: PlanFixtures.day(8), in: context))
        #expect(PlanShifter.undoNudge(plan, in: context))
        let runs = try longRuns(context)
        #expect(runs.map { km($0.distanceMiles) } == [5, 6, 7, 8])
        #expect(runs.map(\.date) == [6, 13, 20, 27].map(PlanFixtures.day))
        #expect(plan.shifts.isEmpty)
    }

    @Test func aRacePlanReplacesNextWeekAndKeepsRaceDay() throws {
        let context = context()
        let plan = try apply(race: true, context)
        let options = try #require(PlanRepeat.options(for: plan, now: PlanFixtures.monday))
        #expect(options.replacesNextWeek && options.message.contains("race day stays put"))
        #expect(PlanRepeat.apply(.thisWeek, to: plan, now: PlanFixtures.monday, in: context))

        let runs = try longRuns(context)
        #expect(runs.map { km($0.distanceMiles) } == [5, 5, 7, 10])
        #expect(runs.last?.type == .race && runs.last?.date == PlanFixtures.day(27))
        #expect(runs[1].planWeekIndex == 1 && !PlanShifter.isMoved(runs[1], plan: plan))
        #expect(StrengthPlanWeek(plan: plan, overrides: [], now: PlanFixtures.day(8))?.week == 0)
        #expect(PlanHeaderState(name: "", preset: plan.preset, calendar: plan.calendar, now: PlanFixtures.day(8)).detail == "Week 2 of 4 · Repeating week 1")

        #expect(PlanShifter.undoNudge(plan, in: context))
        #expect(try longRuns(context).map { km($0.distanceMiles) } == [5, 6, 7, 10])
        #expect(StrengthPlanWeek(plan: plan, overrides: [], now: PlanFixtures.day(8))?.week == 1)
    }

    @Test func aRacePlanNeverGivesUpItsTaper() throws {
        let context = context()
        let plan = try apply(race: true, context)
        #expect(PlanRepeat.options(for: plan, now: PlanFixtures.day(15)) == nil, "next week is the taper")
    }
}
