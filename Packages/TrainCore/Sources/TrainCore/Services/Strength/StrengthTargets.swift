//
//  StrengthTargets.swift
//  TrainCore
//
//  Steady-mode plans (#20): an optional target per card, gentle nudges and
//  a changelog. Nudges are suggestions only — the target changes when the
//  athlete taps one. Defaults (decided in
//  TRAINING_PLANS §9):
//
//  - ↑ after the target is met 2 sessions in a row: +5 lb upper / +10 lb
//    lower (2.5 / 5 kg), +1 rep, +15 s, or the distance stepper's increment.
//  - A stall after 3 misses in a row offers one step down.
//  - "Not yet" snoozes a nudge for 2 weeks.
//
//  Only sessions since the target was last set count, so a new target never
//  nudges off old history, and light sessions (the athlete's own, or a
//  plan's light week) never count. A plan's light week cuts a set, never
//  the target (`StrengthPlanWeek`). Pure and unit-tested; `StrengthTargetEditor` is
//  the one write path.
//

import Foundation
import SwiftData

/// A suggested target change.
public enum TargetNudge: Equatable {
    /// Met twice in a row: try this next.
    case up(Double)
    /// Missed three times in a row: drop to this.
    case stall(Double)

    /// The suggested target.
    public var value: Double {
        switch self {
        case .up(let value), .stall(let value): return value
        }
    }
}

/// What a card shows about its target.
public struct CardTarget: Equatable {
    /// The target this week, in internal units.
    public let value: Double
    /// The lift's metric.
    public let metric: LiftMetric
    /// Whether the plan makes this week light for the card.
    public let isLight: Bool
    /// A nudge to offer, if any (never in a light week).
    public let nudge: TargetNudge?

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        value: Double,
        metric: LiftMetric,
        isLight: Bool,
        nudge: TargetNudge?
    ) {
        self.value = value
        self.metric = metric
        self.isLight = isLight
        self.nudge = nudge
    }
}

/// Pure target rules.
public enum StrengthTargets {

    /// Met sessions in a row before an ↑ nudge.
    public static let sessionsToNudgeUp = 2
    /// Missed sessions in a row before a stall nudge.
    public static let missesToStall = 3
    /// How long "Not yet" snoozes a nudge.
    public static let snoozeDays = 14

    /// One nudge step in the metric's internal unit.
    /// - Parameters:
    ///   - metric: The lift's metric.
    ///   - lowerBody: Whether the lift loads the legs (bigger weight jumps).
    ///   - useMetricUnits: Whether the athlete uses kg.
    public static func step(metric: LiftMetric, lowerBody: Bool, useMetricUnits: Bool) -> Double {
        switch metric {
        case .weight:
            let display = useMetricUnits ? (lowerBody ? 5.0 : 2.5) : (lowerBody ? 10.0 : 5.0)
            return metric.storedValue(fromDisplay: display, metric: useMetricUnits)
        case .reps, .time, .distance:
            return metric.storedValue(fromDisplay: metric.stepIncrement(metric: useMetricUnits), metric: useMetricUnits)
        }
    }

    /// The nudge for a target, if any.
    /// - Parameters:
    ///   - target: The current target (internal units).
    ///   - records: The lift's records in the target's metric and
    ///     measurement, any order; only valued ones since `since` count.
    ///   - since: When the target was last set (`nil` = all history).
    ///   - step: One step (internal units).
    ///   - snoozedUntil: A "Not yet" snooze.
    ///   - now: The current moment.
    public static func nudge(
        target: Double,
        records: [StrengthRecord],
        since: Date?,
        step: Double,
        snoozedUntil: Date?,
        now: Date
    ) -> TargetNudge? {
        if let snoozedUntil, snoozedUntil > now { return nil }
        var dated: [(date: Date, value: Double)] = []
        for record in records where !record.isLight {
            guard let value = record.value else { continue }
            if let since, record.date < since { continue }
            dated.append((record.date, value))
        }
        let recent = dated.sorted { $0.date > $1.date }.map(\.value)
        if recent.count >= sessionsToNudgeUp, recent.prefix(sessionsToNudgeUp).allSatisfy({ $0 >= target }) {
            return .up(target + step)
        }
        if recent.count >= missesToStall, recent.prefix(missesToStall).allSatisfy({ $0 < target }) {
            return .stall(max(target - step, step))
        }
        return nil
    }


    /// When a card's target was last set, from the changelog.
    public static func lastSet(_ changes: [StrengthTargetChange], slotID: UUID) -> Date? {
        changes.filter { $0.slotID == slotID }.map(\.date).max()
    }

    /// The target step line for a lift's chart: each change in `metric`,
    /// oldest first (a `nil` value ends the line).
    public static func history(_ changes: [StrengthTargetChange], liftKey: String, metric: LiftMetric) -> [(date: Date, value: Double?)] {
        changes.filter { $0.liftKey == liftKey && $0.metric == metric }
            .sorted { $0.date < $1.date }
            .map { ($0.date, $0.value) }
    }

    /// What a card shows: its target this week and any nudge.
    /// - Parameters:
    ///   - card: The card (group cards carry no target).
    ///   - lift: The card's lift, for its metric and measurement.
    ///   - records: The lift's records.
    ///   - changes: The target changelog.
    ///   - lowerBody: Whether the lift loads the legs.
    ///   - useMetricUnits: Whether the athlete uses kg.
    ///   - now: The current moment.
    ///   - planWeek: The active strength plan's week, if any.
    public static func cardTarget(
        _ card: StrengthExercise,
        lift: StrengthLift?,
        records: [StrengthRecord],
        changes: [StrengthTargetChange],
        lowerBody: Bool,
        useMetricUnits: Bool,
        now: Date,
        planWeek: StrengthPlanWeek? = nil
    ) -> CardTarget? {
        guard let target = card.targetValue, !card.isGroup else { return nil }
        let metric = lift?.primaryMetric ?? .weight
        // A program decides its progression in advance (#33): show the
        // computed week, and no nudges.
        if let planWeek, planWeek.isProgram,
           let planned = planWeek.prescription(for: card, metric: metric, lowerBody: lowerBody, useMetricUnits: useMetricUnits) {
            guard let value = planned.target else { return nil }
            return CardTarget(value: value, metric: metric, isLight: planned.isLight, nudge: nil)
        }
        let measurement = lift?.defaultMeasurement ?? .starting
        let comparable = records.filter {
            $0.liftKey == card.liftKey && $0.metric == metric
                && (!metric.usesMeasurement || $0.measurement == measurement)
        }
        let nudge = nudge(
            target: target,
            records: comparable,
            since: lastSet(changes, slotID: card.id),
            step: step(metric: metric, lowerBody: lowerBody, useMetricUnits: useMetricUnits),
            snoozedUntil: card.nudgeSnoozedUntil,
            now: now
        )
        return CardTarget(value: target, metric: metric, isLight: false, nudge: nudge)
    }
}

// MARK: - This week's target

extension StrengthTargets {
    /// A card's target as recorded this week: its target; `nil` for group
    /// cards and trend-only lifts.
    /// A program plan card (#33) records against its computed week instead.
    public static func weekTarget(
        for card: StrengthExercise,
        metric: LiftMetric,
        useMetricUnits: Bool,
        planWeek: StrengthPlanWeek? = nil
    ) -> Double? {
        guard !card.isGroup else { return nil }
        if let planned = planWeek?.prescription(for: card, metric: metric, useMetricUnits: useMetricUnits) {
            return planned.target
        }
        return card.targetValue
    }
}

// MARK: - Editing

/// The one write path for targets: sets the card's target and logs it.
public enum StrengthTargetEditor {

    /// Sets (or clears) a card's target, logging the change when it differs
    /// and clearing any snooze.
    /// - Parameters:
    ///   - value: The new target (internal units), or `nil` to clear.
    ///   - card: The card.
    ///   - metric: The lift's metric.
    ///   - context: The context to log into.
    ///   - now: When it changed.
    public static func setTarget(_ value: Double?, on card: StrengthExercise, metric: LiftMetric, in context: ModelContext, now: Date = Date()) {
        if value != nil { card.awaitsBaseline = false }
        guard card.targetValue != value else { return }
        card.targetValue = value
        card.nudgeSnoozedUntil = nil
        context.insert(StrengthTargetChange(liftKey: card.liftKey, slotID: card.id, date: now, value: value, metric: metric))
    }

    /// "Not yet": hides the card's nudge for two weeks.
    public static func snooze(_ card: StrengthExercise, now: Date = Date()) {
        card.nudgeSnoozedUntil = Calendar.current.date(byAdding: .day, value: StrengthTargets.snoozeDays, to: now)
    }
}
