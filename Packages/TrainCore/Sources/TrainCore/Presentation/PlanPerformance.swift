//
//  PlanPerformance.swift
//  TrainCore
//
//  Classifies a recorded workout's distance against its planned distance
//  so exercise cards can tint their completed half. The tint itself
//  (`completion`, `color`) lives in the app's PlanPerformance+Style.
//

import Foundation

/// Classification of a recorded workout's distance against its plan.
/// Extracted from `ExerciseCardView` so tint selection is unit-testable.
public enum PlanPerformance: Hashable {
    case belowPlan
    case atPlan
    case abovePlan

    /// Distances within this many miles of plan count as at-plan.
    /// Absorbs km↔mi round-trip drift from metric entry and the
    /// 2-decimal display precision of `formattedDistance(metric:)`, while
    /// still telling a quarter mile short (3.0 of 3.25) from done.
    public static let defaultToleranceMiles = 0.005

    /// Classifies a completed distance against a planned distance (both in miles).
    /// Returns `nil` when `completedMiles` is `nil` (nothing recorded → no split shown).
    public static func classify(
        completedMiles: Double?,
        plannedMiles: Double,
        toleranceMiles: Double = defaultToleranceMiles
    ) -> PlanPerformance? {
        guard let completedMiles else { return nil }
        let delta = completedMiles - plannedMiles
        if abs(delta) <= toleranceMiles { return .atPlan }
        return delta < 0 ? .belowPlan : .abovePlan
    }
}
