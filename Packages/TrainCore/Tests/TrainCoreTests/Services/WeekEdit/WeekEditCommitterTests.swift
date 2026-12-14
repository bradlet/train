//
//  WeekEditCommitterTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

@MainActor
struct WeekEditCommitterTests {
    private typealias F = WeekEditFixtures

    private func context() -> ModelContext { ModelContext(TrainSchema.makeInMemoryContainer()) }

    private func overrides(_ context: ModelContext) -> [StrengthWeekOverride] {
        (try? context.fetch(FetchDescriptor<StrengthWeekOverride>())) ?? []
    }

    private func sessions(_ context: ModelContext) -> [Exercise] {
        (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
    }

    @Test func commitPlacesCardsForThisWeekOnly() {
        let context = context()
        let squat = F.card("Squat", day: 2)
        let press = F.card("Press", day: 4)
        context.insert(squat)
        context.insert(press)
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.moveCard(squat.id, toDay: 5, usualDay: 2)
        draft.skipCard(press.id)
        WeekEditCommitter.commit(draft, cards: [squat, press], sessions: [], planWeek: nil, in: context)

        #expect(squat.weekdayIndex == 2 && !press.isOffloaded, "the template never changes")
        let board = StrengthBoardWeek(overrides: overrides(context), now: F.wednesday, firstWeekday: F.firstWeekday)
        #expect(board.day(of: squat) == 5 && board.isSkipped(press))
        let next = StrengthBoardWeek(overrides: overrides(context), now: F.day(7), firstWeekday: F.firstWeekday)
        #expect(!next.isAdjusted, "next week is back to normal")
    }

    @Test func commitEditsMovesAndRemovesSessions() {
        let context = context()
        let tempo = F.run("Tempo", on: F.day(1))
        let long = F.run("Long", on: F.day(5), miles: 12)
        context.insert(tempo)
        context.insert(long)
        tempo.planID = UUID()
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.editSession(SessionChange(exerciseID: tempo.id, date: F.day(3), distanceMiles: 4))
        draft.skipSession(long.id)
        let adjustment = WeekEditCommitter.commit(draft, cards: [], sessions: [tempo, long], planWeek: nil, in: context)

        #expect(tempo.date == F.day(3) && tempo.distanceMiles == 4 && tempo.planID != nil, "keeps its plan link")
        #expect(sessions(context).map(\.name) == ["Tempo"])
        #expect(adjustment.snapshot.sessions.count == 2)
    }

    @Test func revertPutsEverythingBack() {
        let context = context()
        let squat = F.card("Squat", day: 2)
        let tempo = F.run("Tempo", on: F.day(1))
        let long = F.run("Long", on: F.day(5), miles: 12)
        let planID = UUID()
        long.planID = planID
        long.planWeekIndex = 3
        [tempo, long].forEach(context.insert)
        context.insert(squat)
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.moveCard(squat.id, toDay: 5, usualDay: 2)
        draft.moveSession(tempo.id, to: F.day(2), currentDate: tempo.date)
        draft.skipSession(long.id)
        let adjustment = WeekEditCommitter.commit(draft, cards: [squat], sessions: [tempo, long], planWeek: nil, in: context)

        let outcome = WeekEditCommitter.revert(adjustment, sessions: sessions(context), in: context)
        #expect(outcome.keptRecorded.isEmpty)
        #expect(adjustment.isReverted)
        #expect(overrides(context).isEmpty)
        #expect(tempo.date == F.day(1))
        let restored = sessions(context).first { $0.id == long.id }
        #expect(restored?.distanceMiles == 12 && restored?.planID == planID && restored?.planWeekIndex == 3)
        #expect(WeekEditCommitter.revert(adjustment, sessions: sessions(context), in: context) == WeekRevertOutcome(), "twice is a no-op")
    }

    @Test func revertLeavesARecordedSessionAlone() {
        let context = context()
        let tempo = F.run("Tempo", on: F.day(1))
        context.insert(tempo)
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.moveSession(tempo.id, to: F.day(2), currentDate: tempo.date)
        let adjustment = WeekEditCommitter.commit(draft, cards: [], sessions: [tempo], planWeek: nil, in: context)
        tempo.workout = Workout()
        let outcome = WeekEditCommitter.revert(adjustment, sessions: [tempo], in: context)
        #expect(outcome.keptRecorded == ["Tempo"])
        #expect(tempo.date == F.day(2))
    }

    @Test func commitSkipsARecordedSession() {
        let context = context()
        let tempo = F.run("Tempo", on: F.day(1))
        tempo.workout = Workout()
        context.insert(tempo)
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.skipSession(tempo.id)
        WeekEditCommitter.commit(draft, cards: [], sessions: [tempo], planWeek: nil, in: context)
        #expect(sessions(context).count == 1)
    }

    @Test func aSecondBatchRevertsToTheFirst() {
        let context = context()
        let squat = F.card("Squat", day: 2)
        context.insert(squat)
        var first = WeekEditDraft(weekStart: F.monday)
        first.moveCard(squat.id, toDay: 4, usualDay: 2)
        WeekEditCommitter.commit(first, cards: [squat], sessions: [], planWeek: nil, in: context)
        var second = WeekEditDraft(weekStart: F.monday)
        second.skipCard(squat.id)
        let batch = WeekEditCommitter.commit(second, cards: [squat], sessions: [], planWeek: nil, in: context)
        WeekEditCommitter.revert(batch, sessions: [], in: context)
        let board = StrengthBoardWeek(overrides: overrides(context), now: F.wednesday, firstWeekday: F.firstWeekday)
        #expect(board.day(of: squat) == 4 && !board.isSkipped(squat))
    }

    @Test func planCardPrescriptionIsAPlanWeekOverride() {
        let context = context()
        let preset = PlanFixtures.hybrid
        let planID = UUID()
        let squat = F.card("Back Squat", day: 1)
        squat.planID = planID
        squat.planItemID = "sq"
        squat.targetValue = 200
        context.insert(squat)
        let planWeek = StrengthPlanWeek(planID: planID, preset: preset, week: 2, lengthWeeks: 0)
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.prescribeCard(squat.id, CardPrescription(sets: 2, reps: 5, target: 180))
        let batch = WeekEditCommitter.commit(draft, cards: [squat], sessions: [], planWeek: planWeek, in: context)

        let rows = (try? context.fetch(FetchDescriptor<PlanWeekOverride>())) ?? []
        #expect(rows.count == 1 && rows.first?.sets == 2 && rows.first?.target == 180 && rows.first?.weekIndex == 2)
        #expect(squat.plannedSets == 3 && squat.targetValue == 200, "the card keeps its plan")
        WeekEditCommitter.revert(batch, sessions: [], in: context)
        #expect(((try? context.fetch(FetchDescriptor<PlanWeekOverride>())) ?? []).isEmpty)
    }

    @Test func nonPlanPrescriptionIsIgnored() {
        let context = context()
        let curl = F.card("Curl", day: 1)
        context.insert(curl)
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.prescribeCard(curl.id, CardPrescription(sets: 2, reps: 5, target: nil))
        WeekEditCommitter.commit(draft, cards: [curl], sessions: [], planWeek: nil, in: context)
        #expect(((try? context.fetch(FetchDescriptor<PlanWeekOverride>())) ?? []).isEmpty)
        #expect(curl.plannedSets == 3)
    }

    @Test func activeAdjustmentsAreThisWeeksUnreverted() {
        let a = WeekAdjustment(weekStart: F.monday, snapshot: .init(), createdAt: F.day(0))
        let b = WeekAdjustment(weekStart: F.monday, snapshot: .init(), createdAt: F.day(1))
        let old = WeekAdjustment(weekStart: F.day(-7), snapshot: .init())
        let reverted = WeekAdjustment(weekStart: F.monday, snapshot: .init())
        reverted.isReverted = true
        let active = WeekEditCommitter.activeAdjustments([a, b, old, reverted], now: F.wednesday, firstWeekday: 2)
        #expect(active.map(\.id) == [b.id, a.id])
    }

    @Test func clearPlacementDropsThisWeeksRow() {
        let context = context()
        let squat = F.card("Squat", day: 2)
        context.insert(squat)
        context.insert(StrengthWeekOverride(cardID: squat.id, weekStart: F.monday, weekdayIndex: 4))
        WeekEditCommitter.clearPlacement(of: squat, now: F.wednesday, firstWeekday: 2, in: context)
        #expect(overrides(context).isEmpty)
    }

    @Test func snapshotSurvivesStorage() {
        let snapshot = WeekAdjustmentSnapshot(placements: [PlacementSnapshot(cardID: UUID(), existed: true, weekdayIndex: 3)])
        let adjustment = WeekAdjustment(weekStart: F.monday, snapshot: snapshot)
        #expect(adjustment.snapshot == snapshot)
        #expect(WeekAdjustment(weekStart: F.monday, snapshot: .init()).snapshot == WeekAdjustmentSnapshot())
    }
}
