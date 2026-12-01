//
//  PlanWeekOverride.swift
//  TrainCore
//
//  A one-week change to a strength plan item (#33, "This week only"). A
//  program's weeks are computed from the base week and rules, never copied,
//  so a single-week edit is stored as an override row instead. Cardio needs
//  none: its weeks are concrete `Exercise` rows that are edited directly.
//  CloudKit-safe defaults.
//

import Foundation
import SwiftData

@Model
public final class PlanWeekOverride {
    public var id: UUID = UUID()
    /// The plan the override belongs to.
    public var planID: UUID = UUID()
    /// The plan item (`StrengthExercise.planItemID`) it changes.
    public var itemID: String = ""
    /// The plan week (0-based) it applies to.
    public var weekIndex: Int = 0
    /// Sets for that week, or `nil` to keep the computed value.
    public var sets: Int? = nil
    /// Reps for that week, or `nil` to keep the computed value.
    public var reps: Int? = nil
    /// Target for that week in the lift's internal unit, or `nil` to keep the computed value.
    public var target: Double? = nil
    /// Whether the item is skipped that week.
    public var skipped: Bool = false

    /// Creates an override.
    public init(planID: UUID, itemID: String, weekIndex: Int, sets: Int? = nil, reps: Int? = nil, target: Double? = nil, skipped: Bool = false) {
        self.id = UUID()
        self.planID = planID
        self.itemID = itemID
        self.weekIndex = weekIndex
        self.sets = sets
        self.reps = reps
        self.target = target
        self.skipped = skipped
    }
}
