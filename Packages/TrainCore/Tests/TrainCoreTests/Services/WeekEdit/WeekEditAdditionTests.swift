//
//  WeekEditAdditionTests.swift
//  TrainCoreTests
//
//  This Week Only additions: lifts and sessions added for one week.
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

@MainActor
struct WeekEditAdditionTests {
    private typealias F = WeekEditFixtures

    private func context() -> ModelContext { ModelContext(TrainSchema.makeInMemoryContainer()) }

    private func bench(day: Int = 4) -> CardAddition {
        CardAddition(name: "Bench Press", libraryExerciseID: "barbell-bench-press", muscleGroup: .chest,
                     metric: .weight, day: day, sets: 3, reps: 8)
    }

    private func easyRun() -> SessionAddition {
        SessionAddition(name: "Shakeout", type: .easyRun, distanceMiles: 3, durationSeconds: 1800, date: F.day(4))
    }

    // MARK: Draft

    @Test func additionsCountAndRemove() {
        var draft = WeekEditDraft(weekStart: F.monday)
        let card = bench()
        let session = easyRun()
        draft.addCard(card)
        draft.addSession(session)
        #expect(draft.count == 2)
        #expect(draft.addedCards(onDay: 4).map(\.name) == ["Bench Press"])
        #expect(draft.addedCards(onDay: 2).isEmpty)
        #expect(draft.addedSessions(on: F.day(4).addingTimeInterval(3600)).map(\.name) == ["Shakeout"])
        draft.removeAddition(card.id)
        draft.removeAddition(session.id)
        #expect(draft.isEmpty)
    }

    @Test func additionsRoundTripAndOldDraftsStillDecode() throws {
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.addCard(bench())
        draft.addSession(easyRun())
        let decoded = try JSONDecoder().decode(WeekEditDraft.self, from: JSONEncoder().encode(draft))
        #expect(decoded == draft)

        // A draft saved before additions existed has no addition keys.
        let old = try JSONEncoder().encode(WeekEditDraft(weekStart: F.monday))
        var object = try #require(JSONSerialization.jsonObject(with: old) as? [String: Any])
        object.removeValue(forKey: "addedCards")
        object.removeValue(forKey: "addedSessions")
        let legacy = try JSONDecoder().decode(WeekEditDraft.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(legacy.isEmpty && legacy.weekStart == F.monday)
    }

    @Test func planSummary() {
        #expect(bench().planSummary == "3×8")
        #expect(CardAddition(name: "Plank", muscleGroup: .core, day: 1).planSummary == nil)
    }

    // MARK: Review

    @Test func reviewListsAdditionsOnTheirDays() {
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.addCard(bench(day: 4))   // Thursday
        draft.addSession(easyRun())   // Friday
        let review = WeekEditSummary.review(draft, cards: [], sessions: [], boardWeek: .template, planWeek: nil,
                                            metric: false) { _, _ in "" }
        let lines = review.sections.flatMap(\.lines)
        #expect(lines.count == 2)
        #expect(lines.allSatisfy { $0.kind == .add })
        #expect(lines[0].text == "Bench Press, 3×8: added for this week only")
        #expect(lines[1].text.hasPrefix("Shakeout (Easy Run"))
        #expect(review.sections.count == 2)
    }

    // MARK: Commit and revert

    @Test func commitAddsAWeekOnlyCardAndASession() throws {
        let context = context()
        var draft = WeekEditDraft(weekStart: F.monday)
        let card = bench()
        let session = easyRun()
        draft.addCard(card)
        draft.addSession(session)
        let batch = WeekEditCommitter.commit(draft, cards: [], sessions: [], planWeek: nil, in: context)

        let cards = try context.fetch(FetchDescriptor<StrengthExercise>())
        let added = try #require(cards.first)
        #expect(added.id == card.id && added.weekOnlyStart == F.monday && added.weekdayIndex == 4)
        #expect(added.plannedSets == 3 && added.libraryExerciseID == "barbell-bench-press")
        let lifts = try context.fetch(FetchDescriptor<StrengthLift>())
        #expect(lifts.first?.primaryMetric == .weight, "its lift exists with the entry's metric")

        let sessions = try context.fetch(FetchDescriptor<Exercise>())
        #expect(sessions.first?.id == session.id && sessions.first?.date == F.day(4) && sessions.first?.distanceMiles == 3)
        #expect(batch.snapshot.addedCardIDs == [card.id] && batch.snapshot.addedSessionIDs == [session.id])
    }

    @Test func aGroupAdditionMakesNoLift() throws {
        let context = context()
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.addCard(CardAddition(name: "Chest Press", groupID: "group-chest-press", muscleGroup: .chest, day: 2))
        WeekEditCommitter.commit(draft, cards: [], sessions: [], planWeek: nil, in: context)
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).first?.groupID == "group-chest-press")
        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).isEmpty)
    }

    @Test func revertRemovesAdditionsButKeepsARecordedSession() throws {
        let context = context()
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.addCard(bench())
        draft.addSession(easyRun())
        let batch = WeekEditCommitter.commit(draft, cards: [], sessions: [], planWeek: nil, in: context)
        WeekEditCommitter.revert(batch, sessions: try context.fetch(FetchDescriptor<Exercise>()), in: context)
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<Exercise>()).isEmpty)

        var again = WeekEditDraft(weekStart: F.monday)
        again.addSession(easyRun())
        let second = WeekEditCommitter.commit(again, cards: [], sessions: [], planWeek: nil, in: context)
        let session = try #require(try context.fetch(FetchDescriptor<Exercise>()).first)
        session.workout = Workout()
        let outcome = WeekEditCommitter.revert(second, sessions: [session], in: context)
        #expect(outcome.keptRecorded == ["Shakeout"])
        #expect(try context.fetch(FetchDescriptor<Exercise>()).count == 1)
    }

    @Test func restoreSaysAdditionsComeOff() throws {
        let context = context()
        var draft = WeekEditDraft(weekStart: F.monday)
        draft.addCard(bench())
        draft.addSession(easyRun())
        let batch = WeekEditCommitter.commit(draft, cards: [], sessions: [], planWeek: nil, in: context)
        let lines = WeekEditSummary.restoreLines([batch], cards: try context.fetch(FetchDescriptor<StrengthExercise>()),
                                                 sessions: try context.fetch(FetchDescriptor<Exercise>()))
        #expect(lines.map(\.text) == ["Bench Press: added this week, comes off", "Shakeout: added this week, comes off"])
        #expect(lines.allSatisfy { $0.kind == .remove })
    }

    @Test func oldSnapshotsStillDecode() throws {
        let data = try JSONSerialization.data(withJSONObject: ["sessions": [], "placements": [], "prescriptions": []])
        let snapshot = try JSONDecoder().decode(WeekAdjustmentSnapshot.self, from: data)
        #expect(snapshot.addedCardIDs.isEmpty && snapshot.addedSessionIDs.isEmpty)
    }

    // MARK: The board

    @Test func aWeekOnlyCardShowsInItsWeekAlone() {
        let squat = F.card("Squat", day: 4)
        let extra = F.card("Bench", day: 4, order: 1)
        extra.weekOnlyStart = F.monday
        let thisWeek = StrengthBoardWeek(overrides: [], now: F.wednesday, firstWeekday: 2)
        let nextWeek = StrengthBoardWeek(overrides: [], now: F.day(8), firstWeekday: 2)
        #expect(thisWeek.lane([squat, extra], day: 4, offloaded: false).map(\.name) == ["Squat", "Bench"])
        #expect(nextWeek.lane([squat, extra], day: 4, offloaded: false).map(\.name) == ["Squat"])
        #expect(StrengthBoardWeek.template.includes(extra))
        #expect(StrengthWeek.carryover([extra], records: [], now: F.day(12), firstWeekday: 2, week: nextWeek).isEmpty,
                "last week's extra is never owed")
    }

    @Test func expiredWeekOnlyCardsAreRemovedNotThisWeeks() throws {
        let context = context()
        let old = F.card("Old", day: 1)
        old.weekOnlyStart = F.day(-7)
        let current = F.card("Current", day: 1)
        current.weekOnlyStart = F.monday
        let template = F.card("Template", day: 1)
        [old, current, template].forEach(context.insert)
        let removed = WeekEditCommitter.removeExpiredWeekOnlyCards([old, current, template], now: F.wednesday,
                                                                   firstWeekday: 2, in: context)
        #expect(removed == 1)
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).map(\.name).sorted() == ["Current", "Template"])
    }
}
