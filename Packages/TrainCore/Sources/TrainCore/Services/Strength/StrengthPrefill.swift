//
//  StrengthPrefill.swift
//  TrainCore
//
//  What a new strength record starts as, so recording is a nudge rather than
//  typing: the lift's usual measurement and the last value logged for it.
//  Pure and unit-tested; `resolve(for:in:)` is the one context-reading entry.
//

import Foundation
import SwiftData

/// The starting measurement and value for a new record of a lift.
public struct StrengthPrefill: Equatable {
    /// The measurement to start on (weight and reps only; ignored otherwise).
    public var measurement: LiftMeasurement
    /// The value to start from, in the metric's internal unit, or `nil` for
    /// a blank field.
    public var value: Double?
    /// Sets to start from, for a reps lift: the card's planned sets, else
    /// the last session's.
    public var sets: Int? = nil

    /// Nothing to go on: the starting measurement and a blank value.
    public static let empty = StrengthPrefill(measurement: .starting, value: nil)

    /// Builds the prefill from a lift and its history.
    ///
    /// - Measurement: the lift's remembered default, else the latest
    ///   record's measurement, else `LiftMeasurement.starting` (Average).
    /// - Value: the most recent valued record in this metric *with that
    ///   measurement*, else the most recent valued record in this metric,
    ///   else blank. Records in another metric never prefill.
    /// - Parameters:
    ///   - metric: The metric being recorded.
    ///   - lift: The lift, if it exists yet.
    ///   - records: The lift's records, in any order.
    ///   - target: The card's target this week (#20); when set, the value
    ///     starts on it instead of the last session.
    ///   - planned: The card's planned sets × reps this week. For a reps
    ///     lift the planned reps beat the last session (but not a target),
    ///     and the planned sets seed the sets.
    ///   - ignoringLight: Leave out light sessions (seeding a plan's
    ///     target, which a light day would understate).
    ///   - freshBaseline: The card waits for a fresh baseline (#47): old
    ///     sessions never prefill the value (the measurement still does).
    public static func make(
        metric: LiftMetric,
        lift: StrengthLift?,
        records: [StrengthRecord],
        target: Double? = nil,
        planned: PlannedVolume = .none,
        ignoringLight: Bool = false,
        freshBaseline: Bool = false
    ) -> StrengthPrefill {
        let newestFirst = records.filter { !ignoringLight || !$0.isLight }.sorted { $0.date > $1.date }
        let measurement = lift?.defaultMeasurement
            ?? newestFirst.first(where: { $0.measurement != nil })?.measurement
            ?? .starting
        let valued = freshBaseline ? [] : newestFirst.filter { $0.metric == metric && $0.value != nil }
        let match = metric.usesMeasurement
            ? valued.first(where: { $0.measurement == measurement }) ?? valued.first
            : valued.first
        guard metric == .reps else {
            return StrengthPrefill(measurement: measurement, value: target ?? match?.value)
        }
        let lastSets = newestFirst.first(where: { $0.metric == .reps && $0.sets != nil })?.sets
        return StrengthPrefill(
            measurement: measurement,
            value: target ?? planned.reps.map(Double.init) ?? match?.value,
            sets: planned.sets ?? lastSets
        )
    }

    /// Resolves a card's metric and prefill from a context — includes lifts
    /// and records inserted but not yet saved.
    /// - Parameters:
    ///   - slot: The board card being recorded from.
    ///   - context: The context to fetch from.
    /// - Returns: The lift's metric and the prefill for a new record.
    ///   - ignoringLight: Leave out light sessions (seeding a target).
    public static func resolve(for slot: StrengthExercise, in context: ModelContext,
                               ignoringLight: Bool = false) -> (metric: LiftMetric, prefill: StrengthPrefill) {
        resolve(for: LiftTarget(slot: slot), in: context, ignoringLight: ignoringLight)
    }

    /// Resolves a target lift's metric and prefill from a context. A lift
    /// that doesn't exist yet uses the target's default metric (a group
    /// member's library metric).
    /// - Parameters:
    ///   - target: The lift being recorded.
    ///   - context: The context to fetch from.
    ///   - slotTarget: The card's target this week, if any (#20).
    ///   - metricOverride: A "Track by" choice not yet saved to the lift;
    ///     wins over the lift's own metric.
    ///   - planned: The card's planned sets × reps this week.
    public static func resolve(
        for target: LiftTarget,
        in context: ModelContext,
        slotTarget: Double? = nil,
        metricOverride: LiftMetric? = nil,
        planned: PlannedVolume = .none,
        ignoringLight: Bool = false,
        freshBaseline: Bool = false
    ) -> (metric: LiftMetric, prefill: StrengthPrefill) {
        let key = target.liftKey
        let lifts = (try? context.fetch(FetchDescriptor<StrengthLift>(predicate: #Predicate { $0.liftKey == key }))) ?? []
        let records = (try? context.fetch(FetchDescriptor<StrengthRecord>(predicate: #Predicate { $0.liftKey == key }))) ?? []
        let lift = StrengthLiftRegistry.lift(forKey: key, in: lifts)
        let metric = metricOverride ?? lift?.primaryMetric ?? target.defaultMetric
        return (metric, make(metric: metric, lift: lift, records: records, target: slotTarget, planned: planned,
                             ignoringLight: ignoringLight, freshBaseline: freshBaseline))
    }

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        measurement: LiftMeasurement,
        value: Double? = nil,
        sets: Int? = nil
    ) {
        self.measurement = measurement
        self.value = value
        self.sets = sets
    }
}

/// A card's planned sets × reps for this week: the active plan's computed
/// week for a plan card, else the card's own plan.
public struct PlannedVolume: Equatable {
    public var sets: Int?
    public var reps: Int?

    /// No plan.
    public static let none = PlannedVolume(sets: nil, reps: nil)

    /// Creates a planned volume.
    public init(sets: Int?, reps: Int?) {
        self.sets = sets
        self.reps = reps
    }

    /// The card's planned sets × reps this week. A plan card resting this
    /// week has none.
    /// - Parameters:
    ///   - card: The board card.
    ///   - planWeek: The active strength plan's week, if any.
    public static func of(_ card: StrengthExercise, planWeek: StrengthPlanWeek?) -> PlannedVolume {
        if let planned = planWeek?.prescription(for: card, metric: .reps, lowerBody: false, useMetricUnits: false) {
            return planned.skipped ? .none : PlannedVolume(sets: planned.sets, reps: planned.reps)
        }
        return PlannedVolume(sets: card.plannedSets, reps: card.plannedReps)
    }
}
