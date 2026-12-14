//
//  WeekEditFixtures.swift
//  TrainCoreTests
//

import Foundation
@testable import TrainCore

/// Dates and builders shared by the This Week Only suites.
enum WeekEditFixtures {
    /// Monday 2026-12-14; weeks start Monday (`firstWeekday` 2).
    static let monday = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 14))!
    static let firstWeekday = 2
    /// Wednesday of that week, noon.
    static let wednesday = Calendar.current.date(byAdding: .hour, value: 2 * 24 + 12, to: monday)!

    /// A day of the week by offset from Monday.
    static func day(_ offset: Int) -> Date { Calendar.current.date(byAdding: .day, value: offset, to: monday)! }

    /// A card on a weekday (Sunday=0).
    static func card(_ name: String, day: Int, order: Int = 0) -> StrengthExercise {
        StrengthExercise(name: name, weekdayIndex: day, sortOrder: order, plannedSets: 3, plannedReps: 5)
    }

    /// A planned run on a day.
    static func run(_ name: String, on date: Date, miles: Double = 6) -> Exercise {
        Exercise(name: name, type: .tempoRun, durationSeconds: 0, distanceMiles: miles, date: date)
    }
}
