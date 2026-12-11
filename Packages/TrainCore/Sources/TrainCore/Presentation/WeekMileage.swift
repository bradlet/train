//
//  WeekMileage.swift
//  TrainCore
//
//  Pure aggregation helpers for the weekly training header's mileage stats.
//  Kept free of SwiftUI/ModelContext so the math is unit-testable.
//

import Foundation

/// Sums planned and completed distances for a week's exercises.
///
/// The tracked totals (default) exclude exercises opted out of mileage via
/// `Exercise.countsTowardTraining`; pass `includeNonTracked: true` for the
/// "All Mileage" totals that count every exercise regardless of the opt-out.
public enum WeekMileage {

    /// Sum of planned exercise distances in miles.
    /// - Parameters:
    ///   - exercises: The exercises scheduled for the week.
    ///   - includeNonTracked: When true, exercises with
    ///     `countsTowardTraining == false` are included in the total.
    /// Optional sessions (#44) count only once recorded.
    public static func planned(_ exercises: [Exercise], includeNonTracked: Bool = false) -> Double {
        exercises
            .filter(\.isRequired)
            .filter { includeNonTracked || $0.countsTowardTraining }
            .reduce(0) { $0 + $1.distanceMiles }
    }

    /// Sum of recorded (actual) workout distances in miles for completed exercises.
    /// - Parameters:
    ///   - exercises: The exercises scheduled for the week (completed or not).
    ///   - includeNonTracked: When true, exercises with
    ///     `countsTowardTraining == false` are included in the total.
    public static func completed(_ exercises: [Exercise], includeNonTracked: Bool = false) -> Double {
        exercises
            .filter(\.isCompleted)
            .filter { includeNonTracked || $0.countsTowardTraining }
            .reduce(0) { $0 + ($1.workout?.distanceMiles ?? 0) }
    }

    /// How much of the week's plan is done, for the header rings: `completed /
    /// planned`, clamped to `0...1` (running past the plan is simply "done").
    /// Returns `nil` when nothing is planned, so the ring shows only its track.
    /// Within `PlanPerformance.defaultToleranceMiles` of the plan counts as
    /// done (`1`), so floating-point drift in summed distances can't leave a
    /// finished week one hair short of full.
    public static func fraction(completed: Double, planned: Double) -> Double? {
        guard planned > 0 else { return nil }
        if completed >= planned - PlanPerformance.defaultToleranceMiles { return 1 }
        return min(max(completed / planned, 0), 1)
    }
}
