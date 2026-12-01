//
//  PlanTypes.swift
//  TrainCore
//
//  Value types shared by applied training plans and their calendar math:
//  which track a plan fills, and a plan-wide nudge (#33, #38).
//

import Foundation

/// A track a plan fills. A hybrid plan fills both.
public enum PlanDiscipline: String, Codable, CaseIterable, Comparable {
    case cardio
    case strength

    /// Cardio sorts before strength.
    public static func < (lhs: PlanDiscipline, rhs: PlanDiscipline) -> Bool {
        lhs == .cardio && rhs == .strength
    }
}

/// One plan-wide nudge: every plan week from `fromWeek` on moves `days`
/// later (negative = earlier).
public struct PlanShift: Codable, Equatable {
    /// The first plan week (0-based) the shift applies to.
    public var fromWeek: Int
    /// Days the weeks move; ±7 for a whole-week nudge.
    public var days: Int

    /// Creates a shift.
    /// - Parameters:
    ///   - fromWeek: The first plan week (0-based) it applies to.
    ///   - days: Days the weeks move; negative moves them earlier.
    public init(fromWeek: Int, days: Int) {
        self.fromWeek = fromWeek
        self.days = days
    }
}
