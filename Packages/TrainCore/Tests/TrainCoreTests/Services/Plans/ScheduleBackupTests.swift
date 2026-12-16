//
//  ScheduleBackupTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - ScheduleReplacement / ScheduleBackup / ScheduleSwap Tests

struct ScheduleBackupTests {

    private func context() -> ModelContext { ModelContext(TrainSchema.makeInMemoryContainer()) }
    private let monday = PlanFixtures.monday
    private func params(_ start: Date? = nil) -> PlanParameters {
        PlanParameters(startDate: start ?? PlanFixtures.monday, firstWeekday: 2)
    }
    private func layout(_ preset: PlanPreset) -> PlanLayout {
        PlanMaterializer.layout(preset, parameters: params(), library: PlanFixtures.library, groups: PlanFixtures.groups)
    }
    private func run(_ day: Int, miles: Double = 5, recorded: Bool = false) -> Exercise {
        Exercise(name: "Run \(day)", type: .easyRun, durationSeconds: 0, distanceMiles: miles, date: PlanFixtures.day(day),
                 workout: recorded ? Workout(durationSeconds: 2_700, distanceMiles: miles) : nil)
    }

    /// A 3-week cardio-only start plan (the race fixture, re-anchored).
    private var cardioPlan: PlanPreset {
        var preset = PlanFixtures.race
        preset.anchor = .start
        return preset
    }

    @Test func cardioReplacesUnrecordedSessionsInsideTheSpanOnly() {
        let before = run(-1), inside = run(3), done = run(4, recorded: true), lastDay = run(20), after = run(21)
        let replacement = ScheduleReplacement.make(
            disciplines: [.cardio], layout: layout(cardioPlan),
            sessions: [before, inside, done, lastDay, after], cards: [StrengthExercise(name: "Squat")]
        )
        #expect(replacement.sessions.map(\.name) == ["Run 3", "Run 20"])
        #expect(replacement.cards.isEmpty, "a cardio plan leaves the board alone")
        #expect(replacement.spanStart == monday)
        #expect(replacement.spanEnd == PlanFixtures.day(21))
    }

    @Test func steadySpanIsTheMaterialisedHorizon() {
        let far = run(7 * PlanMaterializer.steadyHorizonWeeks - 1), beyond = run(7 * PlanMaterializer.steadyHorizonWeeks)
        let replacement = ScheduleReplacement.make(disciplines: [.cardio], layout: layout(PlanFixtures.hybrid), sessions: [far, beyond], cards: [])
        #expect(replacement.sessions == [far])
    }

    @Test func strengthReplacesTheBoardButKeepsCardsThePlanTakesOver() {
        // Hybrid fixture with a Monday week start: "sq" (back-squat) lands on Monday (lane 1).
        let adopted = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", weekdayIndex: 1)
        let wrongDay = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", weekdayIndex: 3)
        let other = StrengthExercise(name: "Curl", libraryExerciseID: "barbell-curl", weekdayIndex: 1)
        let offloaded = StrengthExercise(name: "Plank", libraryExerciseID: "plank", weekdayIndex: 1, isOffloaded: true)
        let otherPlans = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", weekdayIndex: 1)
        otherPlans.planID = UUID()
        let replacement = ScheduleReplacement.make(
            disciplines: [.strength], layout: layout(PlanFixtures.hybrid),
            sessions: [run(2)], cards: [adopted, wrongDay, other, offloaded, otherPlans]
        )
        #expect(Set(replacement.cards.map(\.id)) == [wrongDay.id, other.id, otherPlans.id])
        #expect(replacement.sessions.isEmpty, "a strength-only replacement leaves cardio alone")

        let stopping = ScheduleReplacement.make(
            disciplines: [.strength], layout: layout(PlanFixtures.hybrid),
            sessions: [], cards: [otherPlans], stoppingPlanIDs: [otherPlans.planID!]
        )
        #expect(stopping.cards.isEmpty, "a stopping plan's matching card is taken over like the athlete's own")
    }

    @Test func emptyReplacementMakesNoBackup() {
        let replacement = ScheduleReplacement.make(disciplines: [.cardio, .strength], layout: layout(cardioPlan), sessions: [], cards: [])
        #expect(replacement.isEmpty)
        #expect(ScheduleBackup.preset(from: replacement, name: "x", firstWeekday: 2, metric: { _ in .weight }) == nil)
        #expect(ScheduleBackup.save(replacement, firstWeekday: 2, in: context()) == nil)
    }

    @Test func backupNamesAvoidCollisions() {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 3))!
        #expect(ScheduleBackup.name(on: date, existing: []) == "Schedule backup Dec 3, 2026")
        #expect(ScheduleBackup.name(on: date, existing: ["Schedule backup Dec 3, 2026"]) == "Schedule backup Dec 3, 2026 (2)")
        #expect(ScheduleBackup.name(on: date, existing: ["Schedule backup Dec 3, 2026", "Schedule backup Dec 3, 2026 (2)"]) == "Schedule backup Dec 3, 2026 (3)")
    }

    @Test func backupPresetCapturesSessionsAndCards() throws {
        let tempo = Exercise(name: "Tempo", type: .tempoRun, durationSeconds: 1_800, distanceMiles: 0, notes: "20 min steady", date: PlanFixtures.day(9), isKeyWorkout: true)
        let card = StrengthExercise(name: "Pull-Up", libraryExerciseID: "pull-up", muscleGroup: .back, weekdayIndex: 0, notes: "slow", plannedSets: 3, plannedReps: 8)
        card.targetValue = 10
        let replacement = ScheduleReplacement(disciplines: [.cardio, .strength], spanStart: PlanFixtures.day(2), spanEnd: PlanFixtures.day(30),
                                              sessions: [run(2), tempo], cards: [card])
        let preset = try #require(ScheduleBackup.preset(from: replacement, name: "Backup", firstWeekday: 2, metric: { _ in .reps }))
        #expect(preset.isCustom && preset.name == "Backup")
        #expect(preset.disciplines == [PlanDiscipline.cardio, .strength])
        #expect(preset.lengthWeeks == 2 && preset.anchor == .start)
        #expect(preset.cardio?.weeks.map(\.week) == [1, 2])
        let first = try #require(preset.cardio?.weeks[0].sessions.first)
        #expect(first.day == 2 && first.distance == 5 && first.type == ExerciseType.easyRun.rawValue)
        let second = try #require(preset.cardio?.weeks[1].sessions.first)
        #expect(second.day == 2 && second.duration == 30 && second.key == true && second.notes == "20 min steady")
        let item = try #require(preset.strength?.base.first)
        #expect(item.day == 6, "Sunday is day 6 of a Monday week")
        #expect(item.lift == "pull-up" && item.sets == 3 && item.reps == 8 && item.target == 10 && item.metric == .reps && item.notes == "slow")
        #expect(PresetValidator.problems(preset, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs, mode: .custom).isEmpty)

        let strengthOnly = ScheduleReplacement(disciplines: [.strength], spanStart: monday, spanEnd: monday, sessions: [], cards: [card])
        let steady = try #require(ScheduleBackup.preset(from: strengthOnly, name: "B", firstWeekday: 2, metric: { _ in .reps }))
        #expect(steady.isSteady && steady.disciplines == [PlanDiscipline.strength] && steady.cardio == nil)
    }

    @Test func swapBacksUpReplacesAndRestoreRoundTrips() throws {
        let context = context()
        let own = run(3)
        let recorded = run(4, recorded: true)
        let card = StrengthExercise(name: "Pull-Up", libraryExerciseID: "pull-up", muscleGroup: .back, weekdayIndex: 2, plannedSets: 3, plannedReps: 8)
        context.insert(own)
        context.insert(recorded)
        context.insert(card)
        StrengthLiftRegistry.findOrCreate(for: card, metric: .reps, in: context)
        StrengthTargetEditor.setTarget(12, on: card, metric: .reps, in: context)
        context.insert(StrengthRecord(liftKey: card.liftKey, slotID: card.id, value: 10, metric: .reps))

        let preset = PlanFixtures.hybrid
        let backup = try #require(ScheduleSwap.clear(for: Set(preset.disciplines), layout: layout(preset), firstWeekday: 2,
                                                     useMetricUnits: false, in: context, now: monday).backup)
        #expect(backup.isBackup && backup.name.hasPrefix("Schedule backup"))
        #expect(backup.anchorDate == monday)
        var sessions = try context.fetch(FetchDescriptor<Exercise>())
        #expect(sessions.map(\.name) == ["Run 4"], "only the recorded session survives")
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<StrengthRecord>()).count == 1, "records are never touched")

        let outcome = ScheduleBackup.restore(try #require(backup.preset), startDate: try #require(backup.anchorDate), firstWeekday: 2, in: context, now: monday)
        #expect(outcome.sessionsAdded == 1 && outcome.cardsAdded == ["Pull-Up"])
        sessions = try context.fetch(FetchDescriptor<Exercise>())
        let back = try #require(sessions.first { $0.name == "Run 3" })
        #expect(back.date == own.date && back.distanceMiles == 5 && back.planID == nil, "restored as the athlete's own")
        let restored = try #require(try context.fetch(FetchDescriptor<StrengthExercise>()).first)
        #expect(restored.weekdayIndex == 2 && restored.plannedSets == 3 && restored.targetValue == 12 && restored.planID == nil)
    }

    @Test func swapStopsTheRunningPlanAndKeepsItsLaterSessions() throws {
        let context = context()
        let running = try PlanApplier.apply(cardioPlan, parameters: params(PlanFixtures.day(-14)), in: context).plan
        #expect(ScheduleSwap.plansToStop(for: [.cardio], in: [running]) == [running])
        #expect(ScheduleSwap.plansToStop(for: [.strength], in: [running]).isEmpty)

        // A one-week plan starting next Monday replaces only that week.
        var short = cardioPlan
        short.lengthWeeks = 1
        short.cardio?.weeks = [cardioPlan.cardio!.weeks[0]]
        short.phases = [PlanPhase(name: .base, weeks: [1, 1])]
        let shortLayout = PlanMaterializer.layout(short, parameters: params(PlanFixtures.day(-7)), library: PlanFixtures.library, groups: PlanFixtures.groups)
        let backup = ScheduleSwap.clear(for: [.cardio], layout: shortLayout, firstWeekday: 2, useMetricUnits: false, in: context, now: monday).backup
        #expect(running.status == .stopped)
        #expect(backup?.preset?.cardio?.weeks.count == 1)
        let left = try context.fetch(FetchDescriptor<Exercise>()).filter { $0.date >= PlanFixtures.day(0) }
        #expect(!left.isEmpty && left.allSatisfy { $0.planID == nil || $0.planID != running.id }, "its sessions after the span stay, unlinked")
    }

    @Test func confirmationNamesWhatIsReplacedAndTheBackup() {
        let empty = ScheduleReplacement(disciplines: [.cardio], spanStart: monday, spanEnd: monday, sessions: [], cards: [])
        #expect(!ScheduleSwap.needsConfirmation(empty, stopping: []))
        #expect(ScheduleSwap.needsConfirmation(empty, stopping: ["Fixture 10K"]))
        #expect(ScheduleSwap.confirmationMessage(empty, stopping: ["Fixture 10K"], backupName: "B") == "Fixture 10K will stop; what you've recorded stays.")

        let replacement = ScheduleReplacement(disciplines: [.cardio, .strength], spanStart: monday, spanEnd: monday,
                                              sessions: [run(0), run(9)], cards: [StrengthExercise(name: "Squat")])
        let message = ScheduleSwap.confirmationMessage(replacement, stopping: [], backupName: "Schedule backup Dec 3, 2026")
        #expect(message.hasPrefix("2 cardio sessions ("))
        #expect(message.contains(") and 1 strength card will be replaced."))
        #expect(message.hasSuffix("Back up first to keep them as \u{201C}Schedule backup Dec 3, 2026\u{201D} in My Plans."))
    }

    @Test func applyingWithoutABackupSavesNothingButCanStillPutItBack() throws {
        let context = context()
        let own = run(3)
        context.insert(own)
        let preset = PlanFixtures.hybrid
        let result = ScheduleSwap.clear(for: Set(preset.disciplines), layout: layout(preset), firstWeekday: 2,
                                        useMetricUnits: false, keepBackup: false, in: context, now: monday)
        #expect(result.backup == nil)
        #expect(try context.fetch(FetchDescriptor<CustomPlan>()).isEmpty, "no backup in My Plans")
        #expect(try context.fetch(FetchDescriptor<Exercise>()).isEmpty)

        let replaced = try #require(result.replaced)
        ScheduleBackup.restore(replaced.preset, startDate: replaced.anchorDate, firstWeekday: 2, in: context, now: monday)
        let back = try #require(try context.fetch(FetchDescriptor<Exercise>()).first)
        #expect(back.name == "Run 3" && back.date == own.date, "Undo still has what was replaced")
    }

    @Test func nothingReplacedMeansNothingKept() throws {
        let context = context()
        let result = ScheduleSwap.clear(for: [.cardio], layout: layout(PlanFixtures.hybrid), firstWeekday: 2,
                                        useMetricUnits: false, in: context, now: monday)
        #expect(result.backup == nil && result.replaced == nil)
    }

    // MARK: A plan that starts later

    private func boardCard() -> StrengthExercise {
        StrengthExercise(name: "Pull-Up", libraryExerciseID: "pull-up", muscleGroup: .back, weekdayIndex: 2, plannedSets: 3, plannedReps: 8)
    }

    private func laterLayout(_ preset: PlanPreset) -> PlanLayout {
        PlanMaterializer.layout(preset, parameters: params(PlanFixtures.day(14)), library: PlanFixtures.library, groups: PlanFixtures.groups)
    }

    @Test func aLayoutKnowsWhetherItStartsLater() {
        let later = laterLayout(PlanFixtures.hybrid)
        #expect(later.firstWeekStart == PlanFixtures.day(14))
        #expect(later.startsAfter(monday) && later.startsAfter(PlanFixtures.day(13)))
        #expect(!later.startsAfter(PlanFixtures.day(14)), "not on its first day")
        #expect(!layout(PlanFixtures.hybrid).startsAfter(monday))
    }

    @Test func aPlanThatStartsLaterKeepsTheBoardUntilThen() throws {
        let context = context()
        let card = boardCard()
        context.insert(card)
        context.insert(run(16))
        let preset = PlanFixtures.hybrid
        let result = ScheduleSwap.clear(for: Set(preset.disciplines), layout: laterLayout(preset), firstWeekday: 2,
                                        useMetricUnits: false, keepCardsUntilStart: true, in: context, now: monday)
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()) == [card], "the card stays in the week")
        #expect(result.retiring == [card])
        #expect(try context.fetch(FetchDescriptor<Exercise>()).isEmpty, "future cardio is replaced now")
        let backup = try #require(result.backup?.preset)
        #expect(backup.strength?.base.count == 1, "the backup still holds the card")
        let replaced = try #require(result.replaced)
        #expect((replaced.preset.strength?.base ?? []).isEmpty, "Undo puts back only what is gone")
    }

    @Test func aPlanStartingThisWeekStillReplacesTheBoardNow() throws {
        let context = context()
        context.insert(boardCard())
        let preset = PlanFixtures.hybrid
        let result = ScheduleSwap.clear(for: Set(preset.disciplines), layout: layout(preset), firstWeekday: 2,
                                        useMetricUnits: false, keepCardsUntilStart: true, in: context, now: monday)
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).isEmpty)
        #expect(result.retiring.isEmpty)
    }

    @Test func restoringABackupThatStartsLaterReplacesTheBoardNow() throws {
        let context = context()
        context.insert(boardCard())
        let preset = PlanFixtures.hybrid
        let result = ScheduleSwap.clear(for: Set(preset.disciplines), layout: laterLayout(preset), firstWeekday: 2,
                                        useMetricUnits: false, in: context, now: monday)
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).isEmpty, "a backup's cards go on the board now")
        #expect(result.retiring.isEmpty)
    }

    @Test func confirmationSaysWhenCardsAreReplacedForALaterPlan() {
        let replacement = ScheduleReplacement(disciplines: [.cardio, .strength], spanStart: monday, spanEnd: monday,
                                              sessions: [run(14)], cards: [StrengthExercise(name: "Squat"), StrengthExercise(name: "Row")])
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("MMM d")
        let start = formatter.string(from: PlanFixtures.day(14))
        let message = ScheduleSwap.confirmationMessage(replacement, stopping: [], backupName: "B", cardsReplacedOn: PlanFixtures.day(14))
        #expect(message == "1 cardio session (\(start)) will be replaced. 2 strength cards will be replaced when the plan starts \(start). "
                + "Back up first to keep them as \u{201C}B\u{201D} in My Plans.")
        let strengthOnly = ScheduleReplacement(disciplines: [.strength], spanStart: monday, spanEnd: monday,
                                               sessions: [], cards: [StrengthExercise(name: "Squat")])
        #expect(ScheduleSwap.confirmationMessage(strengthOnly, stopping: [], backupName: "B", cardsReplacedOn: PlanFixtures.day(14))
                .hasPrefix("1 strength card will be replaced when the plan starts \(start)."))
    }
}
