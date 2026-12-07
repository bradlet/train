//
//  ScheduleSnapshotTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - ScheduleSnapshot Tests

struct ScheduleSnapshotTests {

    private func context() -> ModelContext { ModelContext(TrainSchema.makeInMemoryContainer()) }
    private let monday = PlanFixtures.monday
    private func run(_ day: Int, recorded: Bool = false) -> Exercise {
        Exercise(name: "Run \(day)", type: .easyRun, durationSeconds: 0, distanceMiles: 5, date: PlanFixtures.day(day),
                 workout: recorded ? Workout(durationSeconds: 2_700, distanceMiles: 5) : nil)
    }

    @Test func spanSelectionTakesUnrecordedSessionsInTheSpanAndActiveCards() {
        let before = run(-1), first = run(0), done = run(2, recorded: true), last = run(13), after = run(14)
        let active = StrengthExercise(name: "Squat", libraryExerciseID: "back-squat", weekdayIndex: 3)
        let early = StrengthExercise(name: "Row", libraryExerciseID: "barbell-row", weekdayIndex: 1)
        let offloaded = StrengthExercise(name: "Plank", libraryExerciseID: "plank", weekdayIndex: 1, isOffloaded: true)
        let planned = StrengthExercise(name: "Press", libraryExerciseID: "overhead-press", weekdayIndex: 2)
        planned.planID = UUID()
        let selection = ScheduleReplacement.make(
            disciplines: [.cardio, .strength], spanStart: PlanFixtures.day(0).addingTimeInterval(3_600), weeks: 2,
            sessions: [after, last, done, first, before], cards: [active, early, offloaded, planned]
        )
        #expect(selection.sessions.map(\.name) == ["Run 0", "Run 13"], "sorted, unrecorded, inside two weeks")
        #expect(selection.cards.map(\.name) == ["Row", "Press", "Squat"], "a plan's cards count too; offloaded don't")
        #expect(selection.spanStart == monday && selection.spanEnd == PlanFixtures.day(14))
    }

    @Test func spanSelectionHonoursTracksAndAtLeastOneWeek() {
        let card = StrengthExercise(name: "Squat", weekdayIndex: 1)
        let cardio = ScheduleReplacement.make(disciplines: [.cardio], spanStart: monday, weeks: 0, sessions: [run(3), run(7)], cards: [card])
        #expect(cardio.sessions.map(\.name) == ["Run 3"] && cardio.cards.isEmpty)
        let strength = ScheduleReplacement.make(disciplines: [.strength], spanStart: monday, weeks: 4, sessions: [run(3)], cards: [card])
        #expect(strength.sessions.isEmpty && strength.cards.count == 1)
    }

    @Test func snapshotNamesAvoidCollisions() {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 6))!
        #expect(ScheduleSnapshot.name(on: date, existing: []) == "My schedule Dec 6, 2026")
        #expect(ScheduleSnapshot.name(on: date, existing: ["My schedule Dec 6, 2026"]) == "My schedule Dec 6, 2026 (2)")
    }

    @Test func snapshotPresetKeepsTrailingRestWeeksAndItsOwnCopy() throws {
        let selection = ScheduleReplacement.make(disciplines: [.cardio], spanStart: monday, weeks: 3, sessions: [run(1)], cards: [])
        let preset = try #require(ScheduleSnapshot.preset(from: selection, weeks: 3, name: "Mine", firstWeekday: 2, metric: { _ in .weight }, now: monday))
        #expect(preset.lengthWeeks == 3 && preset.cardio?.weeks.map(\.week) == [1, 2, 3])
        #expect(preset.cardio?.weeks[1].sessions.isEmpty == true)
        #expect(preset.tagline.hasPrefix("My schedule as of") && preset.summary == "A snapshot of 1 cardio session.")
        #expect(PresetValidator.problems(preset, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs, mode: .custom).isEmpty)

        let empty = ScheduleReplacement.make(disciplines: [.cardio], spanStart: monday, weeks: 3, sessions: [], cards: [])
        #expect(ScheduleSnapshot.preset(from: empty, weeks: 3, name: "x", firstWeekday: 2, metric: { _ in .weight }) == nil)
    }

    @Test func saveStoresACustomPlanAndRemovesNothing() throws {
        let context = context()
        context.insert(run(2))
        let card = StrengthExercise(name: "Pull-Up", libraryExerciseID: "pull-up", muscleGroup: .back, weekdayIndex: 2, plannedSets: 3, plannedReps: 8)
        context.insert(card)
        StrengthLiftRegistry.findOrCreate(for: card, metric: .reps, in: context)

        let plan = try #require(ScheduleSnapshot.save(disciplines: [.cardio, .strength], spanStart: PlanFixtures.day(3), weeks: 2,
                                                      firstWeekday: 2, in: context, now: monday))
        #expect(plan.kind == .custom && plan.name.hasPrefix("My schedule"))
        let preset = try #require(plan.preset)
        #expect(preset.id == plan.presetID && preset.lengthWeeks == 2)
        #expect(preset.strength?.base.first?.metric == .reps)
        #expect(try context.fetch(FetchDescriptor<Exercise>()).count == 1, "a snapshot removes nothing")
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).count == 1)

        #expect(ScheduleSnapshot.save(disciplines: [.cardio], spanStart: PlanFixtures.day(30), weeks: 1, firstWeekday: 2, in: context) == nil)
    }
}
