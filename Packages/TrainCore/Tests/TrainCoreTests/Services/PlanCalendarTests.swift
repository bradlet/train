//
//  PlanCalendarTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - PlanCalendar Tests

struct PlanCalendarTests {

    /// Monday 2026-11-30.
    private let monday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 30))!

    private func day(_ offset: Int) -> Date { PlanCalendar.adding(days: offset, to: monday) }

    @Test func weeksAndExpectedDatesWithoutShifts() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 4)
        #expect(calendar.weekStart(0) == monday)
        #expect(calendar.weekStart(2) == day(14))
        #expect(calendar.expectedDate(week: 1, dayOffset: 6) == day(13))
        #expect(calendar.endDate == day(27))
    }

    @Test func positionsCoverBeforeInsideAndAfter() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 2)
        #expect(calendar.position(of: day(-1)) == .before)
        #expect(calendar.position(of: day(0)) == .week(0))
        #expect(calendar.position(of: day(6).addingTimeInterval(3600 * 20)) == .week(0))
        #expect(calendar.position(of: day(7)) == .week(1))
        #expect(calendar.position(of: day(14)) == .after)
        #expect(calendar.weekIndex(containing: day(9)) == 1)
        #expect(calendar.weekIndex(containing: day(20)) == nil)
    }

    @Test func weeksBeforeTheJoinedWeekCountAsBefore() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 6, firstWeek: 3)
        #expect(calendar.position(of: day(0)) == .before, "a skipped week is never a plan week")
        #expect(calendar.position(of: day(20)) == .before)
        #expect(calendar.position(of: day(21)) == .week(3))
        #expect(calendar.position(of: day(35)) == .week(5))
        #expect(calendar.position(of: day(42)) == .after)
        #expect(calendar.weekIndex(containing: day(10)) == nil)
    }

    @Test func lastWeekReachedNeverFallsBeforeTheJoinedWeek() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 6, firstWeek: 3)
        #expect(calendar.lastWeekReached(now: day(10)) == nil, "the athlete hasn't started yet")
        #expect(calendar.lastWeekReached(now: day(22)) == 3)
        #expect(calendar.lastWeekReached(now: day(100)) == 5)
    }

    @Test func aNudgeKeepsTheJoinedWeek() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 6, firstWeek: 2).shifted(fromWeek: 2, byDays: 7)
        #expect(calendar.firstWeek == 2)
        #expect(calendar.position(of: day(16)) == .before)
        #expect(calendar.position(of: day(21)) == .week(2))
    }

    @Test func aTrainingPlansCalendarStartsAtItsJoinedWeek() {
        let plan = TrainingPlan(name: "Base", presetID: "p", startDate: monday, lengthWeeks: 6, disciplines: [.cardio])
        plan.joinedWeek = 2
        #expect(plan.calendar.firstWeek == 2)
        #expect(plan.calendar.position(of: day(7)) == .before)
    }

    @Test func aNudgeMovesLaterWeeksAndOpensAGap() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 4).shifted(fromWeek: 2, byDays: 7)
        #expect(calendar.weekStart(1) == day(7), "earlier weeks stay")
        #expect(calendar.weekStart(2) == day(21))
        #expect(calendar.position(of: day(16)) == .gap)
        #expect(calendar.position(of: day(22)) == .week(2))
        #expect(calendar.endDate == day(34))
    }

    @Test func shiftsAccumulate() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 6, shifts: [PlanShift(fromWeek: 1, days: 7), PlanShift(fromWeek: 3, days: 7)])
        #expect(calendar.shiftDays(forWeek: 0) == 0)
        #expect(calendar.shiftDays(forWeek: 2) == 7)
        #expect(calendar.shiftDays(forWeek: 4) == 14)
        #expect(calendar.expectedDate(week: 3, dayOffset: 2) == day(21 + 14 + 2))
    }

    @Test func movedSessionsAreDetectedAndStayMovedAfterANudge() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 4)
        #expect(!calendar.isMoved(date: day(9).addingTimeInterval(3600), week: 1, dayOffset: 2))
        #expect(calendar.isMoved(date: day(10), week: 1, dayOffset: 2))
        let nudged = calendar.shifted(fromWeek: 1, byDays: 7)
        #expect(nudged.isMoved(date: day(17), week: 1, dayOffset: 2), "moved one day, nudged a week: still moved")
        #expect(!nudged.isMoved(date: day(16), week: 1, dayOffset: 2))
    }

    @Test func earlierNudgesNeverOverlapWeeks() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 4)
        #expect(calendar.canShift(fromWeek: 2, byDays: 7))
        #expect(!calendar.canShift(fromWeek: 2, byDays: -7), "week 2 would overlap week 1")
        #expect(calendar.canShift(fromWeek: 0, byDays: -7), "the whole plan can start earlier")
        #expect(!calendar.canShift(fromWeek: 1, byDays: 0))
        let later = calendar.shifted(fromWeek: 2, byDays: 7)
        #expect(later.canShift(fromWeek: 2, byDays: -7), "closing the gap again is fine")
    }

    @Test func steadyPlansRunForever() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 0)
        #expect(calendar.isSteady)
        #expect(calendar.endDate == nil)
        #expect(calendar.position(of: day(7 * 100 + 3)) == .week(100))
    }

    @Test func dayArithmeticIsByCalendarDay() {
        #expect(PlanCalendar.days(from: monday, to: day(10).addingTimeInterval(3600 * 5)) == 10)
        #expect(PlanCalendar.adding(days: 0, to: monday.addingTimeInterval(3600 * 7)) == monday)
    }
}
