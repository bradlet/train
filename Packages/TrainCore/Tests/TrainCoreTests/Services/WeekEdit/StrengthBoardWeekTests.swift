//
//  StrengthBoardWeekTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

struct StrengthBoardWeekTests {
    private let squat = WeekEditFixtures.card("Squat", day: 2, order: 0)
    private let press = WeekEditFixtures.card("Press", day: 4, order: 0)
    private let row = WeekEditFixtures.card("Row", day: 4, order: 1)
    private var all: [StrengthExercise] { [squat, press, row] }

    private func week(_ rows: [StrengthWeekOverride], now: Date = WeekEditFixtures.wednesday) -> StrengthBoardWeek {
        StrengthBoardWeek(overrides: rows, now: now, firstWeekday: WeekEditFixtures.firstWeekday)
    }

    @Test func templateMatchesThePlanner() {
        #expect(StrengthBoardWeek.template.lane(all, day: 4, offloaded: false).map(\.name) == ["Press", "Row"])
        #expect(!StrengthBoardWeek.template.isAdjusted)
    }

    @Test func aMovedCardSitsOnItsNewDayAfterTheLanesOwn() {
        let board = week([StrengthWeekOverride(cardID: squat.id, weekStart: WeekEditFixtures.monday, weekdayIndex: 4)])
        #expect(board.lane(all, day: 4, offloaded: false).map(\.name) == ["Press", "Row", "Squat"])
        #expect(board.lane(all, day: 2, offloaded: false).isEmpty)
        #expect(board.day(of: squat) == 4 && board.usualDay(of: squat) == 2)
        #expect(board.usualDay(of: press) == nil)
        #expect(board.isAdjusted(squat) && !board.isAdjusted(press))
    }

    @Test func aSkippedCardRestsInOffloaded() {
        let board = week([StrengthWeekOverride(cardID: press.id, weekStart: WeekEditFixtures.monday, skipped: true)])
        #expect(board.isSkipped(press) && board.isOffloaded(press))
        #expect(board.lane(all, day: 4, offloaded: false).map(\.name) == ["Row"])
        #expect(board.lane(all, day: 4, offloaded: true).map(\.name) == ["Press"])
    }

    @Test func otherWeeksRowsLapse() {
        let rows = [StrengthWeekOverride(cardID: squat.id, weekStart: WeekEditFixtures.monday, weekdayIndex: 4)]
        let nextWeek = week(rows, now: WeekEditFixtures.day(8))
        #expect(!nextWeek.isAdjusted)
        #expect(nextWeek.day(of: squat) == 2)
    }

    @Test func templateOffloadStillCounts() {
        let parked = StrengthExercise(name: "Curl", weekdayIndex: 4, isOffloaded: true)
        #expect(StrengthBoardWeek.template.isOffloaded(parked))
    }

    @Test func todayAndCarryoverFollowTheWeek() {
        let board = week([StrengthWeekOverride(cardID: squat.id, weekStart: WeekEditFixtures.monday, weekdayIndex: 4)])
        let thursday = WeekEditFixtures.day(3)
        #expect(TodayTraining.strength(all, on: thursday, week: board).map(\.name) == ["Press", "Row", "Squat"])
        #expect(TodayTraining.strength(all, on: WeekEditFixtures.day(1), week: board).isEmpty)
        // Friday: Tuesday's squat moved to Thursday, so it's owed from Thursday.
        let friday = WeekEditFixtures.day(4)
        let owed = StrengthWeek.carryover(all, records: [], now: friday, firstWeekday: 2, week: board)
        #expect(owed.map(\.name).contains("Squat"))
        // Wednesday: Tuesday's squat isn't owed any more; it's moved ahead.
        let owedWednesday = StrengthWeek.carryover(all, records: [], now: WeekEditFixtures.wednesday, firstWeekday: 2, week: board)
        #expect(!owedWednesday.map(\.name).contains("Squat"))
        #expect(StrengthWeek.carryover(all, records: [], now: WeekEditFixtures.wednesday, firstWeekday: 2).map(\.name) == ["Squat"])
    }

    @Test func skippedCardIsNeverOwed() {
        let board = week([StrengthWeekOverride(cardID: squat.id, weekStart: WeekEditFixtures.monday, skipped: true)])
        #expect(StrengthWeek.carryover(all, records: [], now: WeekEditFixtures.wednesday, firstWeekday: 2, week: board).isEmpty)
    }

    @Test func hybridWeekCountsThisWeeksLanes() {
        let board = week([StrengthWeekOverride(cardID: squat.id, weekStart: WeekEditFixtures.monday, weekdayIndex: 4)])
        let days = HybridWeek.days(cardio: [], cards: all, records: [], groups: [:],
                                   now: WeekEditFixtures.wednesday, firstWeekday: 2, boardWeek: board)
        #expect(days.first { $0.weekday == 2 }?.liftCount == 0)
        #expect(days.first { $0.weekday == 4 }?.liftCount == 3)
    }
}
