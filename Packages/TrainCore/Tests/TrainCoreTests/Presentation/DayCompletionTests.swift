//
//  DayCompletionTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

@Suite("DayCompletion")
struct DayCompletionTests {
    private let now = WeekEditFixtures.wednesday

    private func run(done: Bool = false, optional: Bool = false) -> Exercise {
        let exercise = WeekEditFixtures.run("Run", on: now)
        exercise.isOptional = optional
        if done { exercise.workout = Workout(durationSeconds: 1_800, distanceMiles: 3) }
        return exercise
    }

    private func card(optional: Bool = false) -> StrengthExercise {
        let card = WeekEditFixtures.card("Squat", day: 3)
        card.isOptional = optional
        return card
    }

    private func record(_ card: StrengthExercise) -> StrengthRecord {
        StrengthRecord(liftKey: card.liftKey, slotID: card.id, date: now, value: 100)
    }

    // MARK: - Track

    @Test("Track from counts: none, open, done")
    func trackCounts() {
        #expect(DayCompletion.Track(done: 0, total: 0) == .none)
        #expect(DayCompletion.Track(done: 1, total: 3) == .open(done: 1, total: 3))
        #expect(DayCompletion.Track(done: 3, total: 3) == .done)
        #expect(DayCompletion.Track(done: 0, total: 2).isPlanned)
        #expect(!DayCompletion.Track.none.isPlanned)
    }

    // MARK: - Cardio

    @Test("Cardio: empty is none, partial is open, all recorded is done")
    func cardio() {
        #expect(DayCompletion.cardio([]) == .none)
        #expect(DayCompletion.cardio([run(), run(done: true)]) == .open(done: 1, total: 2))
        #expect(DayCompletion.cardio([run(done: true)]) == .done)
    }

    @Test("Cardio: unrecorded optional work is never owed; recorded counts")
    func cardioOptional() {
        #expect(DayCompletion.cardio([run(optional: true)]) == .none)
        #expect(DayCompletion.cardio([run(done: true), run(optional: true)]) == .done)
        #expect(DayCompletion.cardio([run(), run(done: true, optional: true)]) == .open(done: 1, total: 2))
        #expect(DayCompletion.owedCardio([run(optional: true), run()]).count == 1)
    }

    // MARK: - Strength

    @Test("Strength: a card is done by its own week record")
    func strength() {
        let squat = card(), bench = card()
        #expect(DayCompletion.strength([], weekRecords: [:]) == .none)
        #expect(DayCompletion.strength([squat, bench], weekRecords: [squat.id: record(squat)]) == .open(done: 1, total: 2))
        #expect(DayCompletion.strength([squat], weekRecords: [squat.id: record(squat)]) == .done)
    }

    @Test("Strength: another card's record doesn't count")
    func strengthOtherCard() {
        let squat = card(), other = card()
        #expect(DayCompletion.strength([squat], weekRecords: [other.id: record(other)]) == .open(done: 0, total: 1))
    }

    @Test("Strength: optional cards count only once recorded")
    func strengthOptional() {
        let optional = card(optional: true), squat = card()
        #expect(DayCompletion.strength([optional], weekRecords: [:]) == .none)
        #expect(DayCompletion.strength([squat, optional], weekRecords: [squat.id: record(squat)]) == .done)
        #expect(DayCompletion.strength([squat, optional], weekRecords: [optional.id: record(optional)]) == .open(done: 1, total: 2))
    }

    // MARK: - Status

    @Test("Status: nothing owed is rest, never done")
    func statusRest() {
        #expect(DayCompletion.status(cardio: .none, strength: .none) == .rest)
        // Only unrecorded optional work: still a rest day.
        #expect(DayCompletion.status(cardio: DayCompletion.cardio([run(optional: true)]), strength: .none) == .rest)
    }

    @Test("Status: done when every owed track is done")
    func statusDone() {
        #expect(DayCompletion.status(cardio: .done, strength: .none) == .done)
        #expect(DayCompletion.status(cardio: .none, strength: .done) == .done)
        #expect(DayCompletion.status(cardio: .done, strength: .done) == .done)
    }

    @Test("Status: open while either track is open")
    func statusOpen() {
        #expect(DayCompletion.status(cardio: .done, strength: .open(done: 1, total: 2)) == .open)
        #expect(DayCompletion.status(cardio: .open(done: 0, total: 1), strength: .none) == .open)
    }

    // MARK: - Page badge

    @Test("Page badge: done today and in the past, never in the future")
    func pageBadgeDone() {
        let yesterday = WeekEditFixtures.day(1)
        let tomorrow = WeekEditFixtures.day(3)
        #expect(DayCompletion.pageBadge(own: .done, other: .none, date: now, now: now) == .done)
        #expect(DayCompletion.pageBadge(own: .done, other: .open(done: 0, total: 2), date: yesterday, now: now) == .done)
        #expect(DayCompletion.pageBadge(own: .done, other: .none, date: tomorrow, now: now) == nil)
    }

    @Test("Page badge: rest only when both disciplines are empty")
    func pageBadgeRest() {
        let tomorrow = WeekEditFixtures.day(3)
        #expect(DayCompletion.pageBadge(own: .none, other: .none, date: now, now: now) == .rest)
        #expect(DayCompletion.pageBadge(own: .none, other: .none, date: tomorrow, now: now) == .rest)
        #expect(DayCompletion.pageBadge(own: .none, other: .open(done: 0, total: 3), date: now, now: now) == nil)
        #expect(DayCompletion.pageBadge(own: .open(done: 1, total: 2), other: .none, date: now, now: now) == nil)
    }
}
