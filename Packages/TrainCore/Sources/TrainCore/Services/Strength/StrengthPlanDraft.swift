//
//  StrengthPlanDraft.swift
//  TrainCore
//
//  Sets × reps plan form state, shared by add-from-library and edit-plan (#14).
//

import Foundation

/// Editable state for an exercise's planned set structure.
///
/// A plan exists only when *both* sets and reps are set; `isPlanned == false`
/// maps back to `nil` for both stored fields. The steppers keep their last
/// values while the plan is switched off so toggling doesn't lose them.
public struct StrengthPlanDraft: Equatable, Sendable {
    /// Sets a newly planned exercise starts on.
    public static let defaultSets = 3
    /// Reps a newly planned exercise starts on.
    public static let defaultReps = 8
    /// Allowed stepper range for sets.
    public static let setsRange = 1...20
    /// Allowed stepper range for reps.
    public static let repsRange = 1...100

    /// Whether the exercise should carry a planned sets × reps at all.
    public var isPlanned: Bool
    /// Planned number of sets (meaningful only when `isPlanned`).
    public var sets: Int
    /// Planned reps per set (meaningful only when `isPlanned`).
    public var reps: Int

    /// Creates a draft with the plan switched on.
    /// - Parameters:
    ///   - sets: Starting sets value.
    ///   - reps: Starting reps value.
    public init(sets: Int = StrengthPlanDraft.defaultSets, reps: Int = StrengthPlanDraft.defaultReps) {
        self.isPlanned = true
        self.sets = sets
        self.reps = reps
    }

    /// Seeds a draft from an exercise's stored plan. The plan reads as absent
    /// unless both values are stored, in which case the steppers start on the
    /// shared defaults.
    /// - Parameters:
    ///   - plannedSets: Stored planned sets, if any.
    ///   - plannedReps: Stored planned reps, if any.
    public init(plannedSets: Int?, plannedReps: Int?) {
        self.isPlanned = plannedSets != nil && plannedReps != nil
        self.sets = plannedSets ?? Self.defaultSets
        self.reps = plannedReps ?? Self.defaultReps
    }

    /// A draft for a lift tracked by `metric`: sets × reps start switched on
    /// for weight and reps, and off for time and distance, which plan a
    /// single target (a 20:00 ab routine) instead.
    /// - Parameter metric: The lift's metric.
    public init(metric: LiftMetric) {
        self.init()
        isPlanned = Self.usesSetsAndReps(metric)
    }

    /// Whether a lift tracked by `metric` is planned as sets × reps. Time
    /// and distance are one continuous effort, planned by their target.
    /// - Parameter metric: The lift's metric.
    public static func usesSetsAndReps(_ metric: LiftMetric) -> Bool {
        metric == .weight || metric == .reps
    }

    /// The value to store in `StrengthExercise.plannedSets`.
    public var plannedSets: Int? { isPlanned ? sets : nil }

    /// The value to store in `StrengthExercise.plannedReps`.
    public var plannedReps: Int? { isPlanned ? reps : nil }

    /// Compact badge text for the drafted plan, e.g. "3×8", or `nil` when the
    /// plan is switched off. Mirrors `StrengthExercise.plannedSummary`.
    public var summary: String? {
        guard isPlanned else { return nil }
        return "\(sets)×\(reps)"
    }

    /// Writes the draft onto an exercise's plan fields. A time or distance
    /// lift never keeps a sets × reps plan.
    /// - Parameters:
    ///   - exercise: The exercise to update.
    ///   - metric: The lift's metric; `nil` (a group card) keeps the draft.
    public func apply(to exercise: StrengthExercise, metric: LiftMetric? = nil) {
        let keeps = metric.map(Self.usesSetsAndReps) ?? true
        exercise.plannedSets = keeps ? plannedSets : nil
        exercise.plannedReps = keeps ? plannedReps : nil
    }
}
