//
//  WeekEditSummaryTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

@MainActor
struct WeekEditSummaryTests {
    private typealias F = WeekEditFixtures

    private func review(_ draft: WeekEditDraft, cards: [StrengthExercise] = [], sessions: [Exercise] = [],
                        planWeek: StrengthPlanWeek? = nil) -> WeekEditReview {
        WeekEditSummary.review(draft, cards: cards, sessions: sessions, boardWeek: .template, planWeek: planWeek,
                               metric: false) { _, value in "\(Int(value)) lb" }
    }

    @Test func emptyDraftHasNoSections() {
        let result = review(WeekEditDraft(weekStart: F.monday))
        #expect(result.sections.isEmpty)
        #expect(result.backToNormal == F.day(7))
    }

    @Test func linesByDayInDateOrder() {
        let squat = F.card("Squat", day: 4)   // Thursday
        let press = F.card("Press", day: 2)   // Tuesday
        let tempo = F.run("Tempo", on: F.day(2))  // Wednesday
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.moveCard(squat.id, toDay: 6, usualDay: 4)
        draft.skipCard(press.id)
        draft.editSession(SessionChange(exerciseID: tempo.id, distanceMiles: 4))
        let result = review(draft, cards: [squat, press], sessions: [tempo])

        #expect(result.sections.count == 3)
        #expect(result.sections.map { $0.lines.first?.text } == ["Press: skipped this week", "Tempo", "Squat"])
        let move = result.sections[2].lines[0]
        #expect(move.kind == .move && move.isDiff)
        let edit = result.sections[1].lines[0]
        #expect(edit.kind == .edit)
        #expect(edit.before == "Tempo Run · \(6.0.formattedDistance(metric: false))")
        #expect(edit.after == "Tempo Run · \(4.0.formattedDistance(metric: false))")
    }

    @Test func aSessionMoveAndEditAreTwoLines() {
        let tempo = F.run("Tempo", on: F.day(1))
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.editSession(SessionChange(exerciseID: tempo.id, date: F.day(3), type: .easyRun))
        let lines = review(draft, sessions: [tempo]).sections.flatMap(\.lines)
        #expect(lines.map(\.kind) == [.move, .edit])
        #expect(lines[1].after?.hasPrefix("Easy Run") == true)
    }

    @Test func skippedSessionLine() {
        let long = F.run("Long", on: F.day(5))
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.skipSession(long.id)
        let lines = review(draft, sessions: [long]).sections.flatMap(\.lines)
        #expect(lines == [ChangeLine("Long: skipped this week", kind: .skip)])
    }

    @Test func prescriptionShowsBeforeAndAfter() {
        let preset = PlanFixtures.hybrid
        let planID = UUID()
        let squat = F.card("Back Squat", day: 1)
        squat.planID = planID
        squat.planItemID = "sq"
        squat.targetValue = 200
        let planWeek = StrengthPlanWeek(planID: planID, preset: preset, week: 0, lengthWeeks: 0)
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.prescribeCard(squat.id, CardPrescription(sets: 2, reps: 5, target: 180))
        let line = review(draft, cards: [squat], planWeek: planWeek).sections.flatMap(\.lines).first
        #expect(line?.kind == .edit)
        #expect(line?.before == "3×5 · 200 lb")
        #expect(line?.after == "2×5 · 180 lb")
    }

    @Test func footerNamesTheWeekAndTheDayItEnds() {
        let footer = WeekEditSummary.footer(weekStart: F.monday, backToNormal: F.day(7))
        #expect(footer.contains(WeekEditSummary.weekRange(F.monday)))
        #expect(footer.contains("goes back to normal"))
        #expect(WeekEditSummary.weekRange(F.monday).contains("14"))
        #expect(WeekEditSummary.weekRange(F.monday).contains("20"))
        // Across a month boundary both months show.
        let dec28 = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 28))!
        #expect(WeekEditSummary.weekRange(dec28).contains("Jan"))
    }

    @Test func backToNormalFollowsTheWeekStart() {
        let sunday = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 13))!
        let draft = WeekEditDraft(now: F.wednesday, firstWeekday: 1)
        #expect(draft.weekStart == sunday)
        #expect(review(draft).backToNormal == Calendar.current.date(byAdding: .day, value: 7, to: sunday))
    }

    /// The review describes exactly what commit does: every staged change
    /// has a line, and commit writes every one of them.
    @Test func reviewMatchesCommit() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let squat = F.card("Squat", day: 2)
        let tempo = F.run("Tempo", on: F.day(1))
        context.insert(squat)
        context.insert(tempo)
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.moveCard(squat.id, toDay: 4, usualDay: 2)
        draft.moveSession(tempo.id, to: F.day(3), currentDate: tempo.date)
        let lines = review(draft, cards: [squat], sessions: [tempo]).sections.flatMap(\.lines)
        #expect(lines.count == draft.count)
        WeekEditCommitter.commit(draft, cards: [squat], sessions: [tempo], planWeek: nil, in: context)
        let rows = (try? context.fetch(FetchDescriptor<StrengthWeekOverride>())) ?? []
        #expect(rows.first?.weekdayIndex == 4)
        #expect(tempo.date == F.day(3))
    }
}

@MainActor
struct WeekRestoreLinesTests {
    private typealias F = WeekEditFixtures

    @Test func restoreSaysWhereEverythingGoesBack() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let squat = F.card("Squat", day: 2)
        let tempo = F.run("Tempo", on: F.day(1))
        let long = F.run("Long", on: F.day(5))
        context.insert(squat)
        [tempo, long].forEach(context.insert)
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.moveCard(squat.id, toDay: 4, usualDay: 2)
        draft.moveSession(tempo.id, to: F.day(3), currentDate: tempo.date)
        draft.skipSession(long.id)
        let batch = WeekEditCommitter.commit(draft, cards: [squat], sessions: [tempo, long], planWeek: nil, in: context)
        let remaining = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        let lines = WeekEditSummary.restoreLines([batch], cards: [squat], sessions: remaining)
        #expect(lines.count == 3)
        #expect(lines[0].text == "Squat: back on \(Calendar.current.weekdaySymbols[2])")
        #expect(lines[1].kind == .move && lines[1].text.hasPrefix("Tempo: back on"))
        #expect(lines[2].kind == .add && lines[2].text.hasPrefix("Long comes back on"))
    }

    @Test func aRecordedSessionStays() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let tempo = F.run("Tempo", on: F.day(1))
        context.insert(tempo)
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.moveSession(tempo.id, to: F.day(3), currentDate: tempo.date)
        let batch = WeekEditCommitter.commit(draft, cards: [], sessions: [tempo], planWeek: nil, in: context)
        tempo.workout = Workout()
        let lines = WeekEditSummary.restoreLines([batch], cards: [], sessions: [tempo])
        #expect(lines == [ChangeLine("Tempo: recorded, so it stays", kind: .keep)])
    }

    @Test func twoBatchesOnOneCardListItOnce() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let squat = F.card("Squat", day: 2)
        context.insert(squat)
        var first = WeekEditDraft(weekStart: F.monday)
        first.moveCard(squat.id, toDay: 4, usualDay: 2)
        let a = WeekEditCommitter.commit(first, cards: [squat], sessions: [], planWeek: nil, in: context)
        var second = WeekEditDraft(weekStart: F.monday)
        second.moveCard(squat.id, toDay: 5, usualDay: 4)
        let b = WeekEditCommitter.commit(second, cards: [squat], sessions: [], planWeek: nil, in: context)
        b.createdAt = a.createdAt.addingTimeInterval(1)
        let lines = WeekEditSummary.restoreLines([b, a], cards: [squat], sessions: [])
        #expect(lines.map(\.text) == ["Squat: back on \(Calendar.current.weekdaySymbols[2])"])
    }
}
