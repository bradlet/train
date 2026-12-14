//
//  WeekEditDraftTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

struct WeekEditDraftTests {
    private let id = UUID()

    @Test func startsEmptyForTheWeek() {
        let draft = WeekEditDraft(now: WeekEditFixtures.wednesday, firstWeekday: 2)
        #expect(draft.isEmpty && draft.count == 0)
        #expect(draft.weekStart == WeekEditFixtures.monday)
    }

    @Test func staleOnceTheWeekRollsOver() {
        let draft = WeekEditDraft(weekStart: WeekEditFixtures.monday)
        #expect(!draft.isStale(now: WeekEditFixtures.wednesday, firstWeekday: 2))
        #expect(draft.isStale(now: WeekEditFixtures.day(7), firstWeekday: 2))
    }

    @Test func moveThenSkipReplaces() {
        var draft = WeekEditDraft(weekStart: WeekEditFixtures.monday)
        draft.moveCard(id, toDay: 4, usualDay: 2)
        #expect(draft.change(forCard: id)?.toDay == 4)
        draft.skipCard(id)
        #expect(draft.change(forCard: id)?.skip == true)
        #expect(draft.change(forCard: id)?.toDay == nil)
        draft.moveCard(id, toDay: 5, usualDay: 2)
        #expect(draft.change(forCard: id)?.skip == false)
        #expect(draft.count == 1, "one change per card")
    }

    @Test func movingBackToTheUsualDayDropsTheChange() {
        var draft = WeekEditDraft(weekStart: WeekEditFixtures.monday)
        draft.moveCard(id, toDay: 4, usualDay: 2)
        draft.moveCard(id, toDay: 2, usualDay: 2)
        #expect(draft.isEmpty)
    }

    @Test func unskipDropsAnEmptyChange() {
        var draft = WeekEditDraft(weekStart: WeekEditFixtures.monday)
        draft.skipCard(id)
        draft.skipCard(id, false)
        #expect(draft.isEmpty)
    }

    @Test func prescriptionMergesWithAMove() {
        var draft = WeekEditDraft(weekStart: WeekEditFixtures.monday)
        draft.moveCard(id, toDay: 4, usualDay: 2)
        draft.prescribeCard(id, CardPrescription(sets: 2, reps: 5, target: 100))
        let change = draft.change(forCard: id)
        #expect(change?.toDay == 4 && change?.prescription?.sets == 2)
    }

    @Test func sessionMoveToItsOwnDayDrops() {
        var draft = WeekEditDraft(weekStart: WeekEditFixtures.monday)
        draft.moveSession(id, to: WeekEditFixtures.day(1), currentDate: WeekEditFixtures.day(1))
        #expect(draft.isEmpty)
        draft.moveSession(id, to: WeekEditFixtures.day(3), currentDate: WeekEditFixtures.day(1))
        #expect(draft.change(forSession: id)?.date == WeekEditFixtures.day(3))
    }

    @Test func sessionEditReplacesValues() {
        var draft = WeekEditDraft(weekStart: WeekEditFixtures.monday)
        draft.skipSession(id)
        draft.editSession(SessionChange(exerciseID: id, distanceMiles: 4))
        let change = draft.change(forSession: id)
        #expect(change?.skip == false && change?.distanceMiles == 4 && change?.editsValues == true)
        draft.editSession(SessionChange(exerciseID: id))
        #expect(draft.isEmpty, "an edit back to the session's own values stages nothing")
    }

    @Test func discardRemovesOnlyThatItem() {
        var draft = WeekEditDraft(weekStart: WeekEditFixtures.monday)
        let other = UUID()
        draft.skipCard(id)
        draft.skipSession(other)
        draft.discardCard(id)
        #expect(draft.change(forCard: id) == nil && draft.count == 1)
        draft.discardSession(other)
        #expect(draft.isEmpty)
    }

    @Test func roundTripsThroughJSON() throws {
        var draft = WeekEditDraft(weekStart: WeekEditFixtures.monday)
        draft.moveCard(id, toDay: 4, usualDay: 2)
        draft.editSession(SessionChange(exerciseID: UUID(), type: .easyRun, distanceMiles: 3))
        let decoded = try JSONDecoder().decode(WeekEditDraft.self, from: JSONEncoder().encode(draft))
        #expect(decoded == draft)
        #expect(decoded.sessions.first?.type == .easyRun)
    }

    @Test func badges() {
        let thu = Calendar.current.shortWeekdaySymbols[4]
        #expect(CardChange(cardID: id, toDay: 4).badge == "→ \(thu)")
        #expect(CardChange(cardID: id, skip: true).badge == "Skip")
        #expect(CardChange(cardID: id, prescription: CardPrescription(sets: 2, reps: 5, target: nil)).badge == "2×5")
        #expect(CardChange(cardID: id, toDay: 4, prescription: CardPrescription(sets: nil, reps: nil, target: 9)).badge == "→ \(thu) · Edited")
        #expect(SessionChange(exerciseID: id, skip: true).badge == "Skip")
        #expect(SessionChange(exerciseID: id, distanceMiles: 3).badge == "Edited")
    }
}

struct WeekEditMenuTests {
    @Test func lockedOffersNothingToChange() {
        #expect(WeekEditMenu.items(canEdit: true, isSkipStaged: false, hasStagedChange: true, isLocked: true) == [.alreadyDone])
    }

    @Test func freshCard() {
        #expect(WeekEditMenu.items(canEdit: true, isSkipStaged: false, hasStagedChange: false, isLocked: false) == [.editThisWeek, .skip])
        #expect(WeekEditMenu.items(canEdit: false, isSkipStaged: false, hasStagedChange: false, isLocked: false) == [.skip])
    }

    @Test func stagedChangeOffersUndo() {
        #expect(WeekEditMenu.items(canEdit: true, isSkipStaged: false, hasStagedChange: true, isLocked: false) == [.editThisWeek, .skip, .undoPending])
    }

    @Test func stagedSkipOffersOnlyUnskip() {
        #expect(WeekEditMenu.items(canEdit: true, isSkipStaged: true, hasStagedChange: true, isLocked: false) == [.unskip])
    }

    @Test func everyItemHasATitleAndIcon() {
        for item in WeekEditMenuItem.allCases {
            #expect(!item.title.isEmpty && !item.symbolName.isEmpty)
        }
    }
}

struct WeekEditLockTests {
    private typealias F = WeekEditFixtures

    @Test func recordedIsLocked() {
        #expect(WeekEditMenu.isLocked(day: F.day(4), isRecorded: true, now: F.wednesday, weekStart: F.monday))
    }

    @Test func pastDaysAreLockedTodayIsNot() {
        #expect(WeekEditMenu.isLocked(day: F.day(1), isRecorded: false, now: F.wednesday, weekStart: F.monday))
        #expect(!WeekEditMenu.isLocked(day: F.day(2), isRecorded: false, now: F.wednesday, weekStart: F.monday))
        #expect(!WeekEditMenu.isLocked(day: F.day(6), isRecorded: false, now: F.wednesday, weekStart: F.monday))
    }

    @Test func otherWeeksAreLocked() {
        #expect(WeekEditMenu.isLocked(day: F.day(7), isRecorded: false, now: F.wednesday, weekStart: F.monday))
        #expect(!WeekEditMenu.acceptsMove(to: F.day(9), now: F.wednesday, weekStart: F.monday))
        #expect(WeekEditMenu.acceptsMove(to: F.day(5), now: F.wednesday, weekStart: F.monday))
    }
}
