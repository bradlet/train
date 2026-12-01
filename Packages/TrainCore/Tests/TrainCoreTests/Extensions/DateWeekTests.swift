//
//  DateWeekTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - Date+Week Tests

struct DateWeekTests {

    /// Helper to create a date from components.
    private func makeDate(year: Int, month: Int, day: Int, hour: Int = 0, minute: Int = 0) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        return Calendar.current.date(from: components)!
    }

    @Test func startOfDayNormalization() {
        let date = makeDate(year: 2026, month: 4, day: 4, hour: 14, minute: 30)
        let start = date.startOfDay
        let cal = Calendar.current
        #expect(cal.component(.hour, from: start) == 0)
        #expect(cal.component(.minute, from: start) == 0)
        #expect(cal.component(.second, from: start) == 0)
    }

    @Test func startOfWeekIsSunday() {
        // April 4, 2026 is a Saturday
        let saturday = makeDate(year: 2026, month: 4, day: 4)
        let startOfWeek = saturday.startOfWeek
        #expect(startOfWeek.weekdayName == "Sunday")
    }

    @Test func startOfWeekFirstWeekdaySundayMatchesDefault() {
        // Wednesday April 8, 2026
        let wednesday = makeDate(year: 2026, month: 4, day: 8)
        #expect(wednesday.startOfWeek(firstWeekday: 1) == wednesday.startOfWeek)
    }

    @Test func startOfWeekFirstWeekdayMondayReturnsMonday() {
        // Wednesday April 8, 2026 -> Monday April 6, 2026
        let wednesday = makeDate(year: 2026, month: 4, day: 8)
        let start = wednesday.startOfWeek(firstWeekday: 2)
        #expect(start == makeDate(year: 2026, month: 4, day: 6))
        #expect(start.weekdayName == "Monday")
    }

    @Test func startOfWeekMondayStartPutsSundayInPreviousWeek() {
        // Sunday April 5, 2026 belongs to the Monday-start week of Mar 30.
        let sunday = makeDate(year: 2026, month: 4, day: 5)
        let start = sunday.startOfWeek(firstWeekday: 2)
        #expect(start == makeDate(year: 2026, month: 3, day: 30))
    }

    @Test func daysInWeekReturnsSevenDays() {
        let date = makeDate(year: 2026, month: 4, day: 4)
        let days = date.daysInWeek()
        #expect(days.count == 7)
        #expect(days.first!.weekdayName == "Sunday")
        // Last day should be Saturday
        #expect(days.last!.shortWeekdayName == "Sat")
    }

    @Test func daysInWeekFirstWeekdaySundayMatchesDefault() {
        let date = makeDate(year: 2026, month: 4, day: 8)
        #expect(date.daysInWeek(firstWeekday: 1) == date.daysInWeek())
    }

    @Test func daysInWeekFirstWeekdayMondayOrdersMondayFirst() {
        // Wednesday April 8, 2026 -> Mon Apr 6 through Sun Apr 12
        let wednesday = makeDate(year: 2026, month: 4, day: 8)
        let days = wednesday.daysInWeek(firstWeekday: 2)
        #expect(days.count == 7)
        #expect(days.first == makeDate(year: 2026, month: 4, day: 6))
        #expect(days.first!.weekdayName == "Monday")
        #expect(days.last == makeDate(year: 2026, month: 4, day: 12))
        #expect(days.last!.weekdayName == "Sunday")
    }

    @Test func daysInWeekFirstWeekdaySaturdayOrdersSaturdayFirst() {
        // Wednesday April 8, 2026 -> Sat Apr 4 through Fri Apr 10
        let wednesday = makeDate(year: 2026, month: 4, day: 8)
        let days = wednesday.daysInWeek(firstWeekday: 7)
        #expect(days.first == makeDate(year: 2026, month: 4, day: 4))
        #expect(days.last == makeDate(year: 2026, month: 4, day: 10))
    }

    @Test func endOfWeekFirstWeekdaySundayMatchesDefault() {
        let date = makeDate(year: 2026, month: 4, day: 8)
        #expect(date.endOfWeek(firstWeekday: 1) == date.endOfWeek)
    }

    @Test func endOfWeekFirstWeekdayMondayEndsOnSunday() {
        // Wednesday April 8, 2026 -> Sunday April 12, 23:59:59
        let wednesday = makeDate(year: 2026, month: 4, day: 8)
        let end = wednesday.endOfWeek(firstWeekday: 2)
        let cal = Calendar.current
        #expect(end.weekdayName == "Sunday")
        #expect(cal.component(.day, from: end) == 12)
        #expect(cal.component(.hour, from: end) == 23)
        #expect(cal.component(.minute, from: end) == 59)
        #expect(cal.component(.second, from: end) == 59)
    }

    @Test func daysInMonthCorrectCount() {
        // April 2026 has 30 days
        let april = makeDate(year: 2026, month: 4, day: 15)
        #expect(april.daysInMonth().count == 30)
        // February 2026 (non-leap) has 28 days
        let feb = makeDate(year: 2026, month: 2, day: 10)
        #expect(feb.daysInMonth().count == 28)
    }

    @Test func isSameDayComparison() {
        let morning = makeDate(year: 2026, month: 4, day: 4, hour: 8)
        let evening = makeDate(year: 2026, month: 4, day: 4, hour: 20)
        let nextDay = makeDate(year: 2026, month: 4, day: 5, hour: 8)
        #expect(morning.isSameDay(as: evening))
        #expect(!morning.isSameDay(as: nextDay))
    }

    @Test func isSameWeekComparison() {
        // Sun Mar 29 and Sat Apr 4 are in the same week (Sun-Sat)
        let sunday = makeDate(year: 2026, month: 3, day: 29)
        let saturday = makeDate(year: 2026, month: 4, day: 4)
        #expect(sunday.isSameWeek(as: saturday))
        // The next Sunday is a different week
        let nextSunday = makeDate(year: 2026, month: 4, day: 5)
        #expect(!sunday.isSameWeek(as: nextSunday))
    }

    @Test func isSameMonthComparison() {
        let early = makeDate(year: 2026, month: 4, day: 1)
        let late = makeDate(year: 2026, month: 4, day: 30)
        let nextMonth = makeDate(year: 2026, month: 5, day: 1)
        #expect(early.isSameMonth(as: late))
        #expect(!early.isSameMonth(as: nextMonth))
    }

    @Test func weekdayIndex() {
        // Create a known Sunday
        let sunday = makeDate(year: 2026, month: 4, day: 5)
        #expect(sunday.weekdayIndex == 0)
        // Monday
        let monday = makeDate(year: 2026, month: 3, day: 30)
        #expect(monday.weekdayIndex == 1)
        // Saturday
        let saturday = makeDate(year: 2026, month: 4, day: 4)
        #expect(saturday.weekdayIndex == 6)
    }

    @Test func startOfYearIsJanuaryFirst() {
        let date = makeDate(year: 2026, month: 7, day: 15)
        let startOfYear = date.startOfYear
        let cal = Calendar.current
        #expect(cal.component(.month, from: startOfYear) == 1)
        #expect(cal.component(.day, from: startOfYear) == 1)
        #expect(cal.component(.year, from: startOfYear) == 2026)
    }
}
