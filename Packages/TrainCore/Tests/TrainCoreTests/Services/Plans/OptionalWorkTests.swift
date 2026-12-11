//
//  OptionalWorkTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Optional sessions and lifts (#44)

struct OptionalWorkTests {

    private func context() -> ModelContext { ModelContext(TrainSchema.makeInMemoryContainer()) }

    /// Thursday 2026-11-26; Monday-start week Nov 23–29.
    private let thursday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 12))!
    private func day(_ dayOfMonth: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: dayOfMonth, hour: 7))!
    }

    private func run(_ dayOfMonth: Int, miles: Double = 5, optional: Bool = false, done: Bool = false) -> Exercise {
        let run = Exercise(name: "Run", type: .run, durationSeconds: 1800, distanceMiles: miles, date: day(dayOfMonth),
                           workout: done ? Workout(durationSeconds: 1800, distanceMiles: miles) : nil)
        run.isOptional = optional
        return run
    }

    private func card(_ name: String, lane: Int, optional: Bool = false) -> StrengthExercise {
        let card = StrengthExercise(name: name, muscleGroup: .core, weekdayIndex: lane)
        card.isOptional = optional
        return card
    }

    /// The steady hybrid fixture with its Thursday Easy Run and its RDL marked optional.
    private var preset: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.cardio?.weeks[0].sessions[0].optional = true
        preset.strength?.base[2].optional = true
        return preset
    }

    @Test func aPresetsOptionalFlagReachesTheSessionsAndCards() throws {
        let context = context()
        _ = try PlanApplier.apply(preset, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2),
                                  in: context, now: PlanFixtures.monday)
        let sessions = try context.fetch(FetchDescriptor<Exercise>())
        let easy = sessions.filter { $0.type == .easyRun }
        let long = sessions.filter { $0.type == .longRun }
        #expect(!easy.isEmpty && easy.allSatisfy { $0.isOptional })
        #expect(long.allSatisfy { !$0.isOptional })
        let cards = try context.fetch(FetchDescriptor<StrengthExercise>())
        #expect(cards.first { $0.planItemID == "rdl" }?.isOptional == true)
        #expect(cards.first { $0.planItemID == "sq" }?.isOptional == false)
    }

    @Test func theFlagRoundTripsThroughJSONAndABackup() throws {
        let round = try PlanCatalog.decode(try JSONEncoder().encode(preset))
        #expect(round.cardio?.weeks[0].sessions[0].optional == true && round.strength?.base[2].optional == true)
        #expect(PlanFixtures.hybrid.cardio?.weeks[0].sessions[0].optional == nil, "absent decodes as nil")

        let session = run(24, optional: true)
        let lift = card("Plank", lane: 0, optional: true)
        let replacement = ScheduleReplacement(disciplines: [.cardio, .strength], spanStart: day(23), spanEnd: day(29), sessions: [session], cards: [lift])
        let backup = try #require(ScheduleBackup.preset(from: replacement, name: "b", firstWeekday: 2, metric: { _ in .weight }, now: thursday))
        #expect(backup.cardio?.weeks.first?.sessions.first?.optional == true)
        #expect(backup.strength?.base.first?.optional == true)
    }

    @Test func copiesAndScopedEditsCarryIt() {
        let source = card("Plank", lane: 0, optional: true)
        #expect(StrengthBoardCopier.copy(of: source, toDay: 3, sortOrder: 0).isOptional)

        let edited = run(24)
        let sibling = run(25)
        let before = PlanSessionFields(edited)
        edited.isOptional = true
        PlanSessionEditor.carry(from: before, to: PlanSessionFields(edited), dayDelta: 0, siblings: [sibling])
        #expect(sibling.isOptional)
    }

    @Test func weekRingsLeaveOutAnUnrecordedOptionalRun() {
        #expect(WeekMileage.planned([run(24, miles: 5), run(25, miles: 3, optional: true)]) == 5)
        #expect(WeekMileage.planned([run(24, miles: 5), run(25, miles: 3, optional: true, done: true)]) == 8, "done, it counts")
    }

    @Test func homesStripAndStrengthFloorLeaveOutOptionalWork() {
        let sunday = card("Core", lane: 0, optional: true)
        let days = HybridWeek.days(cardio: [run(24), run(25, optional: true)], cards: [card("Squat", lane: 1), sunday],
                                   records: [], groups: [:], now: thursday, firstWeekday: 2)
        #expect(HybridWeek.progress(days).total == 2, "one run and one lift owed")
        let hints = HybridWeek.hints(days, records: [], lifts: [], now: thursday)
        #expect(hints.contains { $0.kind == .strengthFloor }, "an optional day isn't a second strength day")
    }

    @Test func anOptionalCardIsNeverStillToDo() {
        let result = StrengthWeek.carryover([card("Squat", lane: 1), card("Core", lane: 2, optional: true)],
                                            records: [], now: thursday, firstWeekday: 1)
        #expect(result.map(\.name) == ["Squat"])
    }

    @Test func skippingOptionalWorkIsNeverAMissedWeek() throws {
        let context = context()
        let plan = try PlanApplier.apply(preset, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2),
                                         in: context, now: PlanFixtures.monday).plan
        let sessions = try context.fetch(FetchDescriptor<Exercise>())
        let cards = try context.fetch(FetchDescriptor<StrengthExercise>())
        // Week 0: the long run and both required lifts done; the optional run and RDL skipped.
        for session in sessions where session.planWeekIndex == 0 && !session.isOptional {
            session.workout = Workout(durationSeconds: 3600, distanceMiles: session.distanceMiles)
        }
        let records = cards.filter { !$0.isOptional }.map { StrengthRecord(liftKey: $0.liftKey, slotID: $0.id, date: PlanFixtures.day(1)) }
        records.forEach { $0.planID = plan.id; $0.planWeekIndex = 0 }
        let missed = MissedWeekDetector.check(planID: plan.id, calendar: plan.calendar, preset: plan.preset, sessions: sessions,
                                              cards: cards, records: records, now: PlanFixtures.day(8))
        #expect(missed == nil)
    }

    @Test func libraryFactsCountOptionalWorkApart() throws {
        #expect(preset.sessionsPerWeek.cardio == 1 && preset.sessionsPerWeek.strengthDays == 1)
        #expect(preset.optionalPerWeek == 2, "the optional run, and Thursday's optional-only lift day")
        #expect(PlanCopy.facts(preset) == "Ongoing · 1 cardio + 1 lift day + 2 optional a week")
        let weekday = try #require(PlanCatalog.bundled.first { $0.id == "weekday-hybrid-base-performance" })
        #expect(weekday.strength?.base.filter { $0.day == 6 }.allSatisfy { $0.optional == true } == true, "the Sunday core circuit is optional")
        #expect(PlanCopy.facts(weekday).hasSuffix("4 lift days + 1 optional a week"))
    }
}
