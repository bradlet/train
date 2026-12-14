//
//  PlanStartWeekTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Plan Start Week Tests (a start-anchored plan joined at a chosen week, #40)

struct PlanStartWeekTests {

    /// A 6-week start-anchored hybrid plan: base 1–3 (week 3 light), build
    /// 4–6. An easy run on Tuesday and a long run on Sunday each week (mi);
    /// a squat that steps up every full week.
    static var sixWeekBase: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.id = "six-week-base"
        preset.anchor = .start
        preset.lengthWeeks = 6
        preset.unit = "mi"
        preset.phases = [PlanPhase(name: .base, weeks: [1, 3]), PlanPhase(name: .build, weeks: [4, 6])]
        preset.lightWeeks = [3]
        preset.cardio?.weeks = (1...6).map { week in
            PresetCardioWeek(week: week, sessions: [
                PresetCardioSession(day: 1, type: "Easy Run", distance: Double(3 + week)),
                PresetCardioSession(day: 6, type: "Long Run", distance: Double(7 + week), key: true)
            ])
        }
        return preset
    }

    private var preset: PlanPreset { Self.sixWeekBase }

    private func params(start: Date, week: Int, now: Date?) -> PlanParameters {
        PlanParameters(startDate: start, firstWeekday: 2, now: now, startWeek: week)
    }

    private func layout(start: Date, week: Int, now: Date?, preset: PlanPreset? = nil) -> PlanLayout {
        PlanMaterializer.layout(preset ?? self.preset, parameters: params(start: start, week: week, now: now),
                                library: PlanFixtures.library, groups: PlanFixtures.groups)
    }

    // MARK: Layout

    @Test func theChosenWeekFallsOnTheStartDate() {
        let joined = layout(start: PlanFixtures.day(16), week: 3, now: nil)
        #expect(joined.startDate == PlanFixtures.day(14 - 21), "week 0 moves back three weeks")
        #expect(joined.firstWeek == 3)
        #expect(joined.joinDate == PlanFixtures.day(14))
        #expect(joined.sessions.first?.week == 3)
        #expect(joined.sessions.first?.date == PlanFixtures.day(15))
        #expect(joined.sessions.count == 6, "weeks 4–6 only")
        #expect(joined.sessions.allSatisfy { $0.week >= 3 })
    }

    @Test func aFutureStartJoinsAtTheChosenWeekAndLaysNothingBeforeIt() {
        let joined = layout(start: PlanFixtures.day(7), week: 2, now: PlanFixtures.day(2))
        #expect(joined.firstWeek == 2, "today sits in a skipped week, which is before the plan")
        #expect(joined.joinDate == PlanFixtures.day(7))
        #expect(joined.sessions.allSatisfy { $0.date >= PlanFixtures.day(7) && $0.week >= 2 })
        #expect(joined.sessions.count == 8)
    }

    @Test func aStartWeekIsClampedToThePlan() {
        #expect(layout(start: PlanFixtures.monday, week: -2, now: nil).firstWeek == 0)
        let last = layout(start: PlanFixtures.monday, week: 99, now: nil)
        #expect(last.firstWeek == 5)
        #expect(last.joinDate == PlanFixtures.monday)
    }

    @Test func raceAndSteadyPlansIgnoreAStartWeek() {
        let race = PlanMaterializer.layout(
            PlanFixtures.race,
            parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), firstWeekday: 2,
                                       now: PlanFixtures.day(-3), startWeek: 2),
            library: [:], groups: [:])
        #expect(race.firstWeek == 0 && race.startDate == PlanFixtures.monday)
        let steady = layout(start: PlanFixtures.monday, week: 3, now: nil, preset: PlanFixtures.hybrid)
        #expect(steady.firstWeek == 0 && steady.startDate == PlanFixtures.monday)
    }

    // MARK: Join note

    @Test func theJoinNoteSaysWhereYouStart() throws {
        let join = try #require(PlanJoin.make(preset: preset, layout: layout(start: PlanFixtures.day(14), week: 3, now: PlanFixtures.day(2))))
        #expect(!join.isRace)
        #expect(join.firstWeek == 3 && join.skippedPhases == [.base])
        #expect(PlanCopy.joinNote(join, metric: false)
                == "You'll start at week 4 of 6 (Build), skipping 3 weeks of base. That week asks for about 18 mi with a long run of 11 mi.")
        let timed = PlanJoin(firstWeek: 1, lengthWeeks: 2, skippedPhases: [.base], joinedPhase: nil,
                             joinedWeekMiles: 0, joinedWeekMinutes: 90, joinedLongRunMiles: nil, isRace: false)
        #expect(PlanCopy.joinNote(timed, metric: false)
                == "You'll start at week 2 of 2, skipping 1 week of base. That week asks for about 90 minutes.")
        #expect(PlanJoin.make(preset: preset, layout: layout(start: PlanFixtures.day(14), week: 0, now: PlanFixtures.day(2))) == nil,
                "week 1 is no join")
    }

    // MARK: Apply

    private func applied(week: Int, start: Date = PlanFixtures.day(14), now: Date = PlanFixtures.day(2)) throws -> (ModelContext, TrainingPlan) {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        context.insert(StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(-2), value: 200, metric: .weight, measurement: .average))
        let plan = try PlanApplier.apply(preset, parameters: params(start: start, week: week, now: now), in: context, now: now).plan
        return (context, plan)
    }

    @Test func applyRemembersTheChosenWeek() throws {
        let (context, plan) = try applied(week: 3)
        #expect(plan.joinedWeek == 3)
        #expect(plan.calendar.weekStart(plan.joinedWeek) == PlanFixtures.day(14))
        #expect(plan.calendar.position(of: PlanFixtures.day(2)) == .before)
        let sessions = try context.fetch(FetchDescriptor<Exercise>())
        #expect(sessions.count == 6)
        #expect(sessions.allSatisfy { $0.date >= PlanFixtures.day(14) })
        let header = PlanHeaderState(name: plan.name, preset: plan.preset, calendar: plan.calendar, now: PlanFixtures.day(2))
        #expect(header.detail.hasPrefix("Starts ") && header.nudgeFromWeek == 3)
        let inside = PlanHeaderState(name: plan.name, preset: plan.preset, calendar: plan.calendar, now: PlanFixtures.day(15))
        #expect(inside.detail == "Week 4 of 6 · Build", "weeks keep their own numbers")
    }

    @Test func theChosenWeekAsksForTheAthletesLastValue() throws {
        let (context, plan) = try applied(week: 3)
        let squat = try #require(try context.fetch(FetchDescriptor<StrengthExercise>()).first { $0.libraryExerciseID == "back-squat" })
        #expect((squat.targetValue ?? 0) < 200, "the base sits below what week 4 asks for")
        let week = StrengthPlanWeek(planID: plan.id, preset: preset, week: 3, lengthWeeks: 6)
        #expect(week.prescription(for: squat, metric: .weight, useMetricUnits: false)?.target == 200)
        let before = StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: PlanFixtures.day(2))
        #expect(before?.week == 3, "before it starts, the board shows the chosen week")
        #expect(StrengthPlanWeek(plan: plan, overrides: [], now: PlanFixtures.day(2)) == nil, "nothing is stamped before the plan starts")
    }

    @Test func skippedWeeksAreNeverMissed() throws {
        let (context, plan) = try applied(week: 3)
        let cards = try context.fetch(FetchDescriptor<StrengthExercise>())
        let check = { (now: Date) in
            MissedWeekDetector.check(planID: plan.id, calendar: plan.calendar, preset: plan.preset, sessions: [],
                                     cards: cards, records: [], firstWeek: plan.joinedWeek, now: now)
        }
        #expect(check(PlanFixtures.day(2)) == nil, "before the plan starts")
        #expect(check(PlanFixtures.day(15)) == nil, "the week before the chosen one was skipped")
        #expect(check(PlanFixtures.day(22)) != nil, "the chosen week itself counts")
    }

    // MARK: Light weeks

    @Test func joiningOnALightWeekKeepsItLight() throws {
        let (context, plan) = try applied(week: 2, start: PlanFixtures.day(14))
        let squat = try #require(try context.fetch(FetchDescriptor<StrengthExercise>()).first { $0.libraryExerciseID == "back-squat" })
        let now = PlanFixtures.day(15)
        let header = PlanHeaderState(name: plan.name, preset: plan.preset, calendar: plan.calendar, now: now)
        #expect(header.detail == "Week 3 of 6 · Base · Light week")
        let week = try #require(StrengthPlanWeek(plan: plan, overrides: [], now: now))
        #expect(week.week == 2)
        let light = try #require(week.prescription(for: squat, metric: .weight, useMetricUnits: false))
        #expect(light.isLight && light.setsCut > 0)
        #expect(light.target == 200, "a light week keeps the target")
    }

    @Test func joiningBeforeALightWeekReachesItOnItsOwnWeek() throws {
        let (_, plan) = try applied(week: 1, start: PlanFixtures.day(14))
        let lightWeekDay = PlanFixtures.day(22)
        let header = PlanHeaderState(name: plan.name, preset: plan.preset, calendar: plan.calendar, now: lightWeekDay)
        #expect(header.detail == "Week 3 of 6 · Base · Light week")
        #expect(StrengthPlanWeek(plan: plan, overrides: [], now: lightWeekDay)?.week == 2)
    }
}

// MARK: - Start-week options

struct PlanStartWeekOptionTests {

    @Test func everyWeekOfAFixedStartPlanIsAnOption() {
        let options = PlanStartWeek.options(PlanStartWeekTests.sixWeekBase)
        #expect(options.map(\.week) == Array(0..<6))
        let first = options[0]
        #expect(first.phase == .base && !first.isLight)
        #expect(first.miles == 12 && first.longRunMiles == 8 && first.minutes == 0)
        #expect(options[3].phase == .build && options[3].miles == 18 && options[3].longRunMiles == 11)
    }

    @Test func liftSetsDropOnALightWeek() {
        let options = PlanStartWeek.options(PlanStartWeekTests.sixWeekBase)
        #expect(options[1].liftSets == 9, "3 × 3 sets")
        #expect(options[2].isLight)
        #expect(options[2].liftSets == 6, "one set fewer each: volume, never load")
    }

    @Test func liftSetsFollowPhasesAndSkipOutOfPhaseAndOptionalLifts() {
        var phased = PlanFixtures.phased
        #expect(PlanStartWeek.option(week: 0, in: phased).liftSets == 6, "the deadlift waits for Build")
        #expect(PlanStartWeek.option(week: 2, in: phased).liftSets == 11, "squat 5 × 5, deadlift 3, press 3")
        #expect(PlanStartWeek.option(week: 0, in: phased).miles == 0)
        phased.strength?.base[2].optional = true
        #expect(PlanStartWeek.option(week: 0, in: phased).liftSets == 3, "optional work is never owed")
    }

    @Test func raceSteadyAndOneWeekPlansOfferNoChoice() {
        #expect(PlanStartWeek.options(PlanFixtures.race).isEmpty)
        #expect(PlanStartWeek.options(PlanFixtures.hybrid).isEmpty)
        var short = PlanStartWeekTests.sixWeekBase
        short.lengthWeeks = 1
        #expect(PlanStartWeek.options(short).isEmpty)
    }

    @Test func labelsNameTheWeekAndItsLoad() {
        let options = PlanStartWeek.options(PlanStartWeekTests.sixWeekBase)
        #expect(PlanCopy.startWeekLabel(options[3], metric: false) == "Week 4 · Build · 18 mi · long 11 mi · 9 sets")
        #expect(PlanCopy.startWeekLabel(options[2], metric: false) == "Week 3 · Base · light · 16 mi · long 10 mi · 6 sets")
        #expect(PlanCopy.startWeekLabel(options[0], metric: true) == "Week 1 · Base · 19 km · long 13 km · 9 sets")
        let strengthOnly = PlanStartWeek.option(week: 2, in: PlanFixtures.phased)
        #expect(PlanCopy.startWeekLabel(strengthOnly, metric: false) == "Week 3 · Build · 11 sets")
        let timed = PlanStartWeekOption(week: 0, phase: nil, isLight: false, miles: 0, minutes: 90, longRunMiles: nil, liftSets: nil)
        #expect(PlanCopy.startWeekLabel(timed, metric: false) == "Week 1 · 90 min")
    }
}
