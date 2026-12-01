//
//  CalendarDayDot.swift
//  TrainCore
//
//  Decides how a monthly-calendar day cell draws its activity dot. Extracted
//  from `MonthlyCalendarView` so the "did anything that day count as
//  training?" rule can be unit-tested without spinning up SwiftUI.
//

import Foundation

/// How a day's activity dot should be drawn.
public enum CalendarDotStyle: Equatable {
    /// No activity on this day.
    case none
    /// Activity that counts toward training progress.
    case solid(ExerciseType)
    /// Activity that was explicitly opted out of training progress.
    case hollow(ExerciseType)
    /// Only previewed plan sessions (#38): a dashed ring.
    case proposed(ExerciseType)
}

/// Stateless dot-style resolution for the monthly calendar.
public enum CalendarDayDot {

    /// Resolves the dot style for one day's items.
    ///
    /// The dot takes its colour from the first item, matching the pre-existing
    /// single-dot-per-day display. It draws hollow only when *nothing* that
    /// day counted toward training — a day holding a real run alongside an
    /// opted-out walk still reads as a training day.
    /// - Parameter items: Items falling on the day, in display order.
    /// - Returns: `.none` when the day is empty, a dashed ring when it holds
    ///   only previewed plan sessions, otherwise a solid or hollow dot in the
    ///   first actual item's type colour.
    public static func style(for items: [any CalendarDisplayable]) -> CalendarDotStyle {
        guard let first = items.first else { return .none }
        let actual = items.filter { !$0.isProposed }
        guard let firstActual = actual.first else { return .proposed(first.type) }
        let countsAsTraining = actual.contains { $0.countsTowardTraining }
        return countsAsTraining ? .solid(firstActual.type) : .hollow(firstActual.type)
    }
}
