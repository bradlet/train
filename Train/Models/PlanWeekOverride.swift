//
//  PlanWeekOverride.swift
//  Train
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
final class PlanWeekOverride {
    var id: UUID = UUID()
    /// The plan the override belongs to.
    var planID: UUID = UUID()
    /// The plan item (`StrengthExercise.planItemID`) it changes.
    var itemID: String = ""
    /// The plan week (0-based) it applies to.
    var weekIndex: Int = 0
    /// Sets for that week, or `nil` to keep the computed value.
    var sets: Int? = nil
    /// Reps for that week, or `nil` to keep the computed value.
    var reps: Int? = nil
    /// Target for that week in the lift's internal unit, or `nil` to keep the computed value.
    var target: Double? = nil
    /// Whether the item is skipped that week.
    var skipped: Bool = false

    /// Creates an override.
    init(planID: UUID, itemID: String, weekIndex: Int, sets: Int? = nil, reps: Int? = nil, target: Double? = nil, skipped: Bool = false) {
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
