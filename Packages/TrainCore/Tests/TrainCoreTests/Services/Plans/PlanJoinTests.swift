//
//  PlanJoinTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Plan Join Tests (a too-soon race joins mid-plan)

struct PlanJoinTests {

    /// A 6-week hybrid 10K: base 1–2, build 3–4, taper 5–6. An easy run on
    /// Tuesday and a long run on Sunday each week (mi), the race on the
    /// final Sunday; a squat that steps up every full week.
    private var sixWeekRace: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.id = "six-week-race"
        preset.anchor = .race
        preset.event = .tenK
        preset.lengthWeeks = 6
        preset.unit = "mi"
        preset.phases = [PlanPhase(name: .base, weeks: [1, 2]), PlanPhase(name: .build, weeks: [3, 4]), PlanPhase(name: .taper, weeks: [5, 6])]
        preset.cardio?.weeks = (1...6).map { week in
            let last: PresetCardioSession = week == 6
                ? PresetCardioSession(day: 6, type: "Race", distance: 6.2, key: true)
                : PresetCardioSession(day: 6, type: "Long Run", distance: Double(7 + week), key: true)
            return PresetCardioWeek(week: week, sessions: [PresetCardioSession(day: 1, type: "Easy Run", distance: Double(3 + week)), last])
        }
        return preset
    }

    /// Race on the Sunday of week 6 (Monday weeks from 2026-11-30).
    private let race = PlanFixtures.day(7 * 5 + 6)

    private func params(now: Date?) -> PlanParameters {
        PlanParameters(startDate: PlanFixtures.monday, raceDate: race, firstWeekday: 2, now: now)
    }

    private func layout(now: Date?, preset: PlanPreset? = nil) -> PlanLayout {
        PlanMaterializer.layout(preset ?? sixWeekRace, parameters: params(now: now), library: PlanFixtures.library, groups: PlanFixtures.groups)
    }

    // MARK: Layout

    @Test func aRaceFarEnoughOutLaysEveryWeek() {
        let full = layout(now: PlanFixtures.day(-3))
        #expect(full.firstWeek == 0)
        #expect(full.startDate == PlanFixtures.monday)
        #expect(full.sessions.count == 12)
        #expect(PlanJoin.make(preset: sixWeekRace, layout: full) == nil)
        #expect(layout(now: nil).sessions.count == 12, "no today: every week, as a backup restore lays it")
    }

    @Test func aTooSoonRaceJoinsMidPlanFromToday() {
        // Wednesday of week 4: week 4's Tuesday run has passed.
        let now = PlanFixtures.day(7 * 3 + 2)
        let joined = layout(now: now)
        #expect(joined.firstWeek == 3)
        #expect(joined.startDate == PlanFixtures.monday, "weeks stay numbered from the race")
        #expect(joined.sessions.allSatisfy { $0.date >= now.startOfDay }, "nothing laid in the past")
        #expect(joined.sessions.count == 5)
        #expect(joined.sessions.first?.week == 3 && joined.sessions.first?.type == .longRun)
        #expect(joined.sessions.last?.type == .race && joined.sessions.last?.date == race, "the race still lands on race day")
        #expect(joined.joinDate == now.startOfDay)
        #expect(PlanPreview.weekStarts(joined) == [PlanFixtures.day(21), PlanFixtures.day(28), PlanFixtures.day(35)])
    }

    @Test func aRaceThisWeekLeavesOnlyRaceWeek() {
        let joined = layout(now: PlanFixtures.day(7 * 5 + 2))
        #expect(joined.firstWeek == 5)
        #expect(joined.sessions.map(\.type) == [.race])
    }

    @Test func aStartThisWeekSkipsDaysAlreadyGone() {
        var preset = sixWeekRace
        preset.anchor = .start
        let now = PlanFixtures.day(3)
        let joined = PlanMaterializer.layout(preset, parameters: PlanParameters(startDate: now, firstWeekday: 2, now: now),
                                             library: [:], groups: [:])
        #expect(joined.firstWeek == 0)
        #expect(joined.sessions.first?.date == PlanFixtures.day(6), "Tuesday's run is already gone")
        #expect(joined.sessions.count == 11)
    }

    @Test func steadyPlansNeverJoinMidWay() {
        let steady = PlanMaterializer.layout(PlanFixtures.hybrid, parameters: PlanParameters(startDate: PlanFixtures.monday, firstWeekday: 2, now: PlanFixtures.day(20)),
                                             library: [:], groups: [:])
        #expect(steady.firstWeek == 0)
        #expect(PlanMaterializer.firstWeek(PlanFixtures.hybrid, calendar: PlanCalendar(startDate: PlanFixtures.monday, lengthWeeks: 0), now: PlanFixtures.day(50)) == 0)
    }

    @Test func aPlanAlreadyOverJoinsPastItsEnd() {
        let calendar = PlanCalendar(startDate: PlanFixtures.monday, lengthWeeks: 6)
        #expect(PlanMaterializer.firstWeek(sixWeekRace, calendar: calendar, now: PlanFixtures.day(60)) == 6)
        #expect(PlanMaterializer.firstWeek(sixWeekRace, calendar: calendar, now: nil) == 0)
    }

    // MARK: Summary and copy

    @Test func theJoinNamesWhatIsSkippedAndWhatTheWeekAsks() throws {
        let join = try #require(PlanJoin.make(preset: sixWeekRace, layout: layout(now: PlanFixtures.day(23))))
        #expect(join.firstWeek == 3 && join.skippedWeeks == 3 && join.weeksLeft == 3)
        #expect(join.skippedPhases == [.base, .build])
        #expect(join.joinedPhase == .build)
        #expect(join.joinedWeekMiles == 18)
        #expect(join.joinedLongRunMiles == 11)
    }

    @Test func joinNoteReadsInMilesAndKilometres() throws {
        let join = try #require(PlanJoin.make(preset: sixWeekRace, layout: layout(now: PlanFixtures.day(23))))
        #expect(PlanCopy.joinNote(join, metric: false)
                == "With 3 weeks to go, you'll join at week 4 of 6 (Build), skipping 3 weeks of base and build. That week asks for about 18 mi with a long run of 11 mi, so it's worth being close to that already.")
        #expect(PlanCopy.joinNote(join, metric: true).contains("about 29 km with a long run of 18 km"))

        let oneWeek = PlanJoin(firstWeek: 1, lengthWeeks: 2, skippedPhases: [.base], joinedPhase: nil,
                               joinedWeekMiles: 0, joinedWeekMinutes: 90, joinedLongRunMiles: nil)
        #expect(PlanCopy.joinNote(oneWeek, metric: false)
                == "With 1 week to go, you'll join at week 2 of 2, skipping 1 week of base. That week asks for about 90 minutes, so it's worth being close to that already.")
    }

    // MARK: Apply

    private func appliedJoined() throws -> (ModelContext, TrainingPlan) {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        context.insert(StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(-2), value: 200, metric: .weight, measurement: .average))
        let now = PlanFixtures.day(23)
        let plan = try PlanApplier.apply(sixWeekRace, parameters: params(now: now), in: context, now: now).plan
        return (context, plan)
    }

    @Test func applyRemembersTheJoinAndLaysNothingInThePast() throws {
        let (context, plan) = try appliedJoined()
        #expect(plan.joinedWeek == 3)
        #expect(plan.startDate == PlanFixtures.monday)
        let sessions = try context.fetch(FetchDescriptor<Exercise>())
        #expect(sessions.count == 5)
        #expect(sessions.allSatisfy { $0.date >= PlanFixtures.day(23) })
    }

    @Test func theJoinedWeekAsksForTheAthletesLastValue() throws {
        let (context, plan) = try appliedJoined()
        let squat = try #require(try context.fetch(FetchDescriptor<StrengthExercise>()).first { $0.libraryExerciseID == "back-squat" })
        #expect((squat.targetValue ?? 0) < 200, "the base sits below what week 4 asks for")
        let week = StrengthPlanWeek(planID: plan.id, preset: sixWeekRace, week: 3, lengthWeeks: 6)
        #expect(week.prescription(for: squat, metric: .weight, useMetricUnits: false)?.target == 200, "presets never invent weights")
    }

    @Test func weeksBeforeTheJoinAreNeverMissed() throws {
        let (context, plan) = try appliedJoined()
        let cards = try context.fetch(FetchDescriptor<StrengthExercise>())
        let check = { (first: Int) in
            MissedWeekDetector.check(planID: plan.id, calendar: plan.calendar, preset: plan.preset, sessions: [],
                                     cards: cards, records: [], firstWeek: first, now: PlanFixtures.day(23))
        }
        #expect(check(0) != nil, "without the join, week 3's lifts would read as missed")
        #expect(check(plan.joinedWeek) == nil)
    }

    @Test func attachingStrengthJoinsWhereTheCardioPlanIs() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        var cardio = sixWeekRace
        cardio.disciplines = [.cardio]
        cardio.strength = nil
        let now = PlanFixtures.day(23)
        let parent = try PlanApplier.apply(cardio, parameters: params(now: now), in: context, now: now).plan
        var strength = PlanFixtures.hybrid
        strength.disciplines = [.strength]
        strength.cardio = nil
        let child = try PlanApplier.attach(strength, to: parent, firstWeekday: 2, strategy: .liftFree, pinned: [], in: context, now: now).plan
        #expect(child.joinedWeek == 3)
        let attached = try #require(HybridPlanCoupling.attachedLayout(strength: strength, parent: parent, firstWeekday: 2, strategy: .liftFree,
                                                                     pinned: [], groups: PlanFixtures.groups, library: PlanFixtures.library))
        #expect(attached.layout.firstWeek == 3)
    }

    // MARK: Replacement

    @Test func joiningNeverReplacesThePast() {
        let past = Exercise(name: "Old plan run", type: .easyRun, durationSeconds: 0, distanceMiles: 3, date: PlanFixtures.day(10))
        let future = Exercise(name: "My run", type: .easyRun, durationSeconds: 0, distanceMiles: 3, date: PlanFixtures.day(30))
        let replacement = ScheduleReplacement.make(disciplines: [.cardio], layout: layout(now: PlanFixtures.day(23)), sessions: [past, future], cards: [])
        #expect(replacement.sessions.map(\.name) == ["My run"])
        #expect(replacement.spanStart == PlanFixtures.day(23))
        let full = ScheduleReplacement.make(disciplines: [.cardio], layout: layout(now: nil), sessions: [past, future], cards: [])
        #expect(full.sessions.count == 2, "without today, the whole span as before")
    }
}
