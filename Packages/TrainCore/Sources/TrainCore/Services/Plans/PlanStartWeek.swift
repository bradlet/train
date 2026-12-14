//
//  PlanStartWeek.swift
//  TrainCore
//
//  The weeks a start-anchored fixed plan can start at (#40), each with what
//  it asks for, so the athlete can match the load they already carry: an
//  athlete moving between sibling plans joins at the week whose mileage
//  matches theirs instead of dropping back to week 1. Pure; the label copy
//  lives in `PlanCopy.startWeekLabel`.
//

import Foundation

/// One week a plan could start at, and its planned load.
public struct PlanStartWeekOption: Equatable, Identifiable {
    /// The 0-based plan week.
    public let week: Int
    /// Its phase, if any.
    public let phase: PlanPhaseName?
    /// Whether it's a planned light week.
    public let isLight: Bool
    /// Planned cardio distance, in miles.
    public let miles: Double
    /// Planned minutes of time-only sessions.
    public let minutes: Double
    /// The week's longest long run, in miles, if it has one.
    public let longRunMiles: Double?
    /// Planned working sets across the week's required lifts, or `nil` for
    /// a plan with no strength.
    public let liftSets: Int?

    public var id: Int { week }

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(week: Int, phase: PlanPhaseName?, isLight: Bool, miles: Double, minutes: Double,
                longRunMiles: Double?, liftSets: Int?) {
        self.week = week
        self.phase = phase
        self.isLight = isLight
        self.miles = miles
        self.minutes = minutes
        self.longRunMiles = longRunMiles
        self.liftSets = liftSets
    }
}

public enum PlanStartWeek {

    /// Every week a preset can start at, in order, or none when it can't
    /// choose: race plans count back from race day, steady plans repeat,
    /// and a one-week plan has nothing to choose between.
    /// - Parameter preset: The preset.
    public static func options(_ preset: PlanPreset) -> [PlanStartWeekOption] {
        guard preset.anchor != .race, !preset.isSteady, preset.lengthWeeks > 1 else { return [] }
        return (0..<preset.lengthWeeks).map { option(week: $0, in: preset) }
    }

    /// One week's option.
    /// - Parameters:
    ///   - week: The 0-based plan week.
    ///   - preset: The preset.
    public static func option(week: Int, in preset: PlanPreset) -> PlanStartWeekOption {
        let longRun = preset.cardioSessions(forWeek: week)
            .filter { $0.type == ExerciseType.longRun.rawValue }
            .compactMap(\.distance).max()
        return PlanStartWeekOption(
            week: week,
            phase: preset.phase(forWeek: week)?.name,
            isLight: preset.isLightWeek(week),
            miles: preset.cardioMiles(forWeek: week),
            minutes: preset.cardioMinutes(forWeek: week),
            longRunMiles: longRun.map { $0 * preset.milesPerUnit },
            liftSets: liftSets(week: week, in: preset)
        )
    }

    /// Working sets across a week's required lifts, after its phase rule,
    /// phase changes and light-week cut; `nil` with no strength. Optional
    /// lifts (#44) are never owed, so they don't count.
    /// - Parameters:
    ///   - week: The 0-based plan week.
    ///   - preset: The preset.
    public static func liftSets(week: Int, in preset: PlanPreset) -> Int? {
        guard let base = preset.strength?.base, !base.isEmpty else { return nil }
        return base.filter { $0.optional != true }.reduce(0) { total, item in
            let planned = StrengthPlanWeek.prescription(
                item: item, preset: preset, week: week, base: nil, sets: item.sets, reps: item.reps,
                step: 1, metric: item.metric ?? .weight, useMetricUnits: false, override: nil
            )
            guard !planned.skipped, !planned.isOutOfPhase else { return total }
            return total + (planned.sets ?? 0)
        }
    }
}
