//
//  CalendarDisplayable.swift
//  Train
//
//  Protocol for items that can appear as dots on a monthly calendar grid.
//  Exercise conforms (via its single `date`), enabling the shared
//  MonthlyCalendarView to display planned or recorded activity uniformly.
//

import Foundation

/// A type that can be displayed as a dot on the monthly calendar.
protocol CalendarDisplayable {
    /// The date used for calendar placement.
    var displayDate: Date { get }
    /// The exercise type, used for dot coloring.
    var type: ExerciseType { get }
    /// Whether this item counts toward training progress. Days holding only
    /// non-counting activity draw a hollow dot. Defaults to `true`.
    var countsTowardTraining: Bool { get }
    /// Whether this is a plan session being previewed, not yet on the
    /// calendar (#38). A day holding only proposals draws a dashed ring.
    var isProposed: Bool { get }
}

extension CalendarDisplayable {
    var countsTowardTraining: Bool { true }
    var isProposed: Bool { false }
}

// MARK: - Model Conformances

extension Exercise: CalendarDisplayable {
    var displayDate: Date { date }
}
