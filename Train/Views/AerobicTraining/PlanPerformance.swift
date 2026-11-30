//
//  PlanPerformance.swift
//  Train
//
//  Classifies a recorded workout's distance against its planned distance
//  so exercise cards can tint their completed half: green when done,
//  dulled and hatched green when partway (`CompletionStyle`).
//

import SwiftUI

/// Classification of a recorded workout's distance against its plan.
/// Extracted from `ExerciseCardView` so tint selection is unit-testable.
enum PlanPerformance: Hashable {
    case belowPlan
    case atPlan
    case abovePlan

    /// Distances within this many miles of plan count as at-plan.
    /// Absorbs km↔mi round-trip drift from metric entry and the
    /// 2-decimal display precision of `formattedDistance(metric:)`, while
    /// still telling a quarter mile short (3.0 of 3.25) from done.
    static let defaultToleranceMiles = 0.005

    /// Classifies a completed distance against a planned distance (both in miles).
    /// Returns `nil` when `completedMiles` is `nil` (nothing recorded → no split shown).
    static func classify(
        completedMiles: Double?,
        plannedMiles: Double,
        toleranceMiles: Double = defaultToleranceMiles
    ) -> PlanPerformance? {
        guard let completedMiles else { return nil }
        let delta = completedMiles - plannedMiles
        if abs(delta) <= toleranceMiles { return .atPlan }
        return delta < 0 ? .belowPlan : .abovePlan
    }

    /// Done or partway. Above plan is simply done: extra work isn't
    /// rewarded, so nothing nudges the athlete to overdo it.
    var completion: CompletionStyle {
        self == .belowPlan ? .partial : .complete
    }

    /// Tint for the completed (left) half of the split card. Never a warning
    /// colour: done is green, partway is a dulled green.
    var color: Color { completion.color }
}
