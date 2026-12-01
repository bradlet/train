//
//  TodayTrainingTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Today Training Tests

struct TodayTrainingTests {

    private func makeDate(
        year: Int = 2026, month: Int = 4, day: Int, hour: Int = 7, minute: Int = 0
    ) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        return Calendar.current.date(from: components)!
    }

    private func makeExercise(
        on date: Date,
        name: String = "Run",
        recorded: Bool = false
    ) -> Exercise {
        Exercise(
            name: name,
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: date,
            workout: recorded
                ? Workout(durationSeconds: 1800, distanceMiles: 3.0)
                : nil
        )
    }

    private func makeStrength(
        name: String,
        weekdayIndex: Int,
        sortOrder: Int = 0,
        offloaded: Bool = false
    ) -> StrengthExercise {
        StrengthExercise(
            name: name,
            weekdayIndex: weekdayIndex,
            isOffloaded: offloaded,
            sortOrder: sortOrder
        )
    }

    // MARK: aerobic

    @Test func aerobicReturnsOnlyTheGivenDay() {
        let today = makeDate(day: 8)
        let all = [
            makeExercise(on: makeDate(day: 7), name: "Yesterday"),
            makeExercise(on: today, name: "Today"),
            makeExercise(on: makeDate(day: 9), name: "Tomorrow"),
        ]
        #expect(TodayTraining.aerobic(all, on: today).map(\.name) == ["Today"])
    }

    @Test func aerobicMatchesAcrossTheWholeCalendarDay() {
        // A session at 23:59 is still today; midnight tomorrow is not.
        let lateToday = makeDate(day: 8, hour: 23, minute: 59)
        let midnightTomorrow = makeDate(day: 9, hour: 0, minute: 0)
        let all = [
            makeExercise(on: makeDate(day: 8, hour: 0), name: "Midnight"),
            makeExercise(on: lateToday, name: "Late"),
            makeExercise(on: midnightTomorrow, name: "Tomorrow"),
        ]
        let names = TodayTraining.aerobic(all, on: makeDate(day: 8, hour: 12)).map(\.name)
        #expect(names == ["Midnight", "Late"])
    }

    @Test func aerobicPutsUnrecordedBeforeRecorded() {
        let morning = makeDate(day: 8, hour: 6)
        let evening = makeDate(day: 8, hour: 18)
        let all = [
            makeExercise(on: morning, name: "Recorded Morning", recorded: true),
            makeExercise(on: evening, name: "Planned Evening"),
        ]
        // The actionable one leads even though it is later in the day.
        #expect(TodayTraining.aerobic(all, on: morning).map(\.name)
            == ["Planned Evening", "Recorded Morning"])
    }

    @Test func aerobicOrdersWithinEachGroupByTimeOfDay() {
        let all = [
            makeExercise(on: makeDate(day: 8, hour: 18), name: "Planned Late"),
            makeExercise(on: makeDate(day: 8, hour: 6), name: "Planned Early"),
            makeExercise(on: makeDate(day: 8, hour: 20), name: "Recorded Late", recorded: true),
            makeExercise(on: makeDate(day: 8, hour: 8), name: "Recorded Early", recorded: true),
        ]
        #expect(TodayTraining.aerobic(all, on: makeDate(day: 8)).map(\.name) == [
            "Planned Early", "Planned Late", "Recorded Early", "Recorded Late",
        ])
    }

    @Test func aerobicIsEmptyForAnEmptyInput() {
        #expect(TodayTraining.aerobic([], on: makeDate(day: 8)).isEmpty)
    }

    @Test func aerobicIsEmptyWhenNothingFallsOnTheDay() {
        let all = [makeExercise(on: makeDate(day: 1))]
        #expect(TodayTraining.aerobic(all, on: makeDate(day: 8)).isEmpty)
    }

    // MARK: strength

    @Test func strengthReturnsTheDaysLaneInBoardOrder() {
        // 2026-04-08 is a Wednesday → weekdayIndex 3.
        let wednesday = makeDate(day: 8)
        #expect(wednesday.weekdayIndex == 3)
        let all = [
            makeStrength(name: "Second", weekdayIndex: 3, sortOrder: 1),
            makeStrength(name: "First", weekdayIndex: 3, sortOrder: 0),
            makeStrength(name: "Other Day", weekdayIndex: 4, sortOrder: 0),
        ]
        #expect(TodayTraining.strength(all, on: wednesday).map(\.name) == ["First", "Second"])
    }

    @Test func strengthExcludesOffloadedExercises() {
        let wednesday = makeDate(day: 8)
        let all = [
            makeStrength(name: "Active", weekdayIndex: 3, sortOrder: 0),
            makeStrength(name: "Offloaded", weekdayIndex: 3, sortOrder: 1, offloaded: true),
        ]
        #expect(TodayTraining.strength(all, on: wednesday).map(\.name) == ["Active"])
    }

    @Test func strengthIgnoresTimeOfDay() {
        let all = [makeStrength(name: "Bench", weekdayIndex: 3)]
        for hour in [0, 12, 23] {
            let day = makeDate(day: 8, hour: hour)
            #expect(TodayTraining.strength(all, on: day).map(\.name) == ["Bench"])
        }
    }

    @Test func strengthIsEmptyForAnEmptyInput() {
        #expect(TodayTraining.strength([], on: makeDate(day: 8)).isEmpty)
    }

    @Test func strengthIsEmptyWhenTheLaneIsAnotherDay() {
        let all = [makeStrength(name: "Monday Squat", weekdayIndex: 1)]
        #expect(TodayTraining.strength(all, on: makeDate(day: 8)).isEmpty)
    }

    // MARK: emptiness

    @Test func isEmptyOnlyWhenBothAreEmpty() {
        let exercise = makeExercise(on: makeDate(day: 8))
        let lift = makeStrength(name: "Bench", weekdayIndex: 3)
        #expect(TodayTraining.isEmpty(aerobic: [], strength: []))
        #expect(!TodayTraining.isEmpty(aerobic: [exercise], strength: []))
        #expect(!TodayTraining.isEmpty(aerobic: [], strength: [lift]))
        #expect(!TodayTraining.isEmpty(aerobic: [exercise], strength: [lift]))
        #expect(!TodayTraining.isEmpty(aerobic: [], strength: [], carryover: [lift]),
                "lifts still to do this week keep Today from looking empty")
    }
}
