//
//  TodayWidgetSnapshotTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

@Suite("TodayWidgetSnapshot")
struct TodayWidgetSnapshotTests {
    /// Wednesday 2026-12-16, noon; weeks start Monday.
    private let now = WeekEditFixtures.wednesday
    private let firstWeekday = WeekEditFixtures.firstWeekday
    /// Wednesday's weekday index (Sunday=0).
    private let wednesdayIndex = 3

    private func build(
        exercises: [Exercise] = [],
        cards: [StrengthExercise] = [],
        records: [StrengthRecord] = [],
        overrides: [StrengthWeekOverride] = [],
        metric: Bool = false
    ) -> TodayWidgetSnapshot {
        TodayWidgetSnapshot.build(
            exercises: exercises, cards: cards, records: records, overrides: overrides,
            now: now, firstWeekday: firstWeekday, metric: metric
        )
    }

    private func record(_ card: StrengthExercise, on date: Date) -> StrengthRecord {
        StrengthRecord(liftKey: card.liftKey, slotID: card.id, date: date, value: 100)
    }

    @Test("Covers seven days from today, at midnight")
    func coversSevenDays() {
        let snapshot = build(metric: true)
        #expect(snapshot.days.count == TodayWidgetSnapshot.dayCount)
        #expect(snapshot.days[0].date == Calendar.current.startOfDay(for: now))
        #expect(snapshot.days[6].date == Calendar.current.startOfDay(for: WeekEditFixtures.day(8)))
        #expect(snapshot.metric)
        #expect(snapshot.generatedAt == now)
    }

    @Test("Cardio lands on its own day with planned and recorded figures")
    func cardioByDay() {
        let today = WeekEditFixtures.run("Tempo", on: now, miles: 5)
        today.durationSeconds = 2_700
        let tomorrow = WeekEditFixtures.run("Easy", on: WeekEditFixtures.day(3), miles: 3)
        let done = WeekEditFixtures.run("Done", on: now, miles: 4)
        done.workout = Workout(durationSeconds: 1_800, distanceMiles: 3.5)

        let snapshot = build(exercises: [today, tomorrow, done])
        let todayCardio = snapshot.days[0].cardio
        #expect(todayCardio.count == 2)
        // Unrecorded first (Home's order).
        #expect(todayCardio[0] == .init(type: .tempoRun, plannedMiles: 5, plannedSeconds: 2_700))
        #expect(!todayCardio[0].isDone)
        #expect(todayCardio[1].doneMiles == 3.5 && todayCardio[1].doneSeconds == 1_800)
        #expect(todayCardio[1].isDone)
        #expect(snapshot.days[1].cardio.map(\.plannedMiles) == [3])
    }

    @Test("Unrecorded optional cardio isn't owed; recorded optional counts")
    func optionalCardio() {
        let optional = WeekEditFixtures.run("Shakeout", on: now)
        optional.isOptional = true
        #expect(build(exercises: [optional]).days[0].cardio.isEmpty)

        optional.workout = Workout(distanceMiles: 2)
        #expect(build(exercises: [optional]).days[0].cardio.count == 1)
    }

    @Test("Lifts count today's lane; done follows the week's records per card")
    func liftsDone() {
        let squat = WeekEditFixtures.card("Squat", day: wednesdayIndex, order: 0)
        let press = WeekEditFixtures.card("Press", day: wednesdayIndex, order: 1)
        let group = StrengthExercise(name: "Hinge", weekdayIndex: wednesdayIndex, sortOrder: 2, groupID: "hinge")
        let parked = StrengthExercise(name: "Curl", weekdayIndex: wednesdayIndex, isOffloaded: true)

        let day = build(cards: [squat, press, group, parked], records: [record(squat, on: now)]).days[0]
        #expect(day.liftsPlanned == 3)
        #expect(day.liftsDone == 1)
    }

    @Test("Unrecorded optional cards aren't owed; recorded ones count")
    func optionalLifts() {
        let squat = WeekEditFixtures.card("Squat", day: wednesdayIndex)
        let extra = WeekEditFixtures.card("Calf Raise", day: wednesdayIndex, order: 1)
        extra.isOptional = true
        var day = build(cards: [squat, extra]).days[0]
        #expect(day.liftsPlanned == 1)

        day = build(cards: [squat, extra], records: [record(extra, on: now)]).days[0]
        #expect(day.liftsPlanned == 2 && day.liftsDone == 1)
    }

    @Test("This Week Only moves and skips apply, then lapse next week")
    func weekOverrides() {
        // Snapshot days: 0 Wed, 1 Thu, 2 Fri, 3 Sat, 4 Sun, 5 next Mon, 6 next Tue.
        let squat = WeekEditFixtures.card("Squat", day: wednesdayIndex)
        let press = WeekEditFixtures.card("Press", day: wednesdayIndex, order: 1)
        let deadlift = WeekEditFixtures.card("Deadlift", day: 1)  // Monday
        let overrides = [
            StrengthWeekOverride(cardID: squat.id, weekStart: WeekEditFixtures.monday, weekdayIndex: 4),
            StrengthWeekOverride(cardID: press.id, weekStart: WeekEditFixtures.monday, skipped: true),
            StrengthWeekOverride(cardID: deadlift.id, weekStart: WeekEditFixtures.monday, weekdayIndex: 5),
        ]
        let snapshot = build(cards: [squat, press, deadlift], overrides: overrides)
        #expect(snapshot.days[0].liftsPlanned == 0)  // Wednesday: one moved away, one skipped
        #expect(snapshot.days[1].liftsPlanned == 1)  // Thursday: the moved squat
        #expect(snapshot.days[2].liftsPlanned == 1)  // Friday: Monday's deadlift, moved this week
        #expect(snapshot.days[5].liftsPlanned == 1)  // next Monday: the move has lapsed
    }

    @Test("A week-only card shows in its own week alone")
    func weekOnlyCard() {
        // Tuesday-lane card added for this week only; next Tuesday is day 6.
        let extra = WeekEditFixtures.card("Lunge", day: 2)
        extra.weekOnlyStart = WeekEditFixtures.monday
        let template = WeekEditFixtures.card("Row", day: 2, order: 1)
        let snapshot = build(cards: [extra, template])
        #expect(snapshot.days[6].liftsPlanned == 1)
    }

    @Test("Next week's days start with nothing done")
    func nextWeekNothingDone() {
        // A Monday card recorded this Monday is done this week, not next.
        let card = WeekEditFixtures.card("Squat", day: 1)
        let snapshot = build(cards: [card], records: [record(card, on: WeekEditFixtures.monday)])
        let nextMonday = snapshot.days[5]
        #expect(nextMonday.liftsPlanned == 1 && nextMonday.liftsDone == 0)
    }

    @Test("day(containing:) finds a covered day and nothing past the end")
    func dayContaining() {
        let snapshot = build()
        #expect(snapshot.day(containing: WeekEditFixtures.day(4))?.date == Calendar.current.startOfDay(for: WeekEditFixtures.day(4)))
        #expect(snapshot.day(containing: WeekEditFixtures.day(12)) == nil)
        #expect(snapshot.day(containing: WeekEditFixtures.day(0)) == nil)
    }
}
