//
//  PlanJoin.swift
//  TrainCore
//
//  What joining a plan mid-way means, for the plan page's note. When a race
//  is closer than its plan is long, the athlete joins at the week the race
//  date implies; a start-anchored plan joins at the week the athlete chose
//  (#40). Either way the weeks before are skipped (`PlanLayout.firstWeek`).
//  Pure; the copy lives in `PlanCopy.joinNote`.
//

import Foundation

/// A summary of a plan joined mid-way.
public struct PlanJoin: Equatable {
    /// The 0-based plan week the athlete joins at.
    public let firstWeek: Int
    /// The plan's length in weeks.
    public let lengthWeeks: Int
    /// The phases skipped in full or in part, in plan order.
    public let skippedPhases: [PlanPhaseName]
    /// The phase of the joined week, if any.
    public let joinedPhase: PlanPhaseName?
    /// Planned cardio distance of the joined week, in miles.
    public let joinedWeekMiles: Double
    /// Planned minutes of time-only sessions in the joined week.
    public let joinedWeekMinutes: Double
    /// The joined week's longest long run, in miles, if it has one.
    public let joinedLongRunMiles: Double?
    /// Whether a race date set the join (else the athlete chose the week).
    public let isRace: Bool

    /// How many weeks are skipped.
    public var skippedWeeks: Int { firstWeek }

    /// Whole weeks left from the joined week through race week.
    public var weeksLeft: Int { max(0, lengthWeeks - firstWeek) }

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        firstWeek: Int,
        lengthWeeks: Int,
        skippedPhases: [PlanPhaseName],
        joinedPhase: PlanPhaseName?,
        joinedWeekMiles: Double,
        joinedWeekMinutes: Double,
        joinedLongRunMiles: Double?,
        isRace: Bool = true
    ) {
        self.isRace = isRace
        self.firstWeek = firstWeek
        self.lengthWeeks = lengthWeeks
        self.skippedPhases = skippedPhases
        self.joinedPhase = joinedPhase
        self.joinedWeekMiles = joinedWeekMiles
        self.joinedWeekMinutes = joinedWeekMinutes
        self.joinedLongRunMiles = joinedLongRunMiles
    }

    /// The join a layout implies, or `nil` when the plan starts from its
    /// first week (or is steady, or already over).
    /// - Parameters:
    ///   - preset: The preset laid out.
    ///   - layout: Its layout.
    public static func make(preset: PlanPreset, layout: PlanLayout) -> PlanJoin? {
        let week = layout.firstWeek
        guard !preset.isSteady, week > 0, week < preset.lengthWeeks else { return nil }
        var skipped: [PlanPhaseName] = []
        for w in 0..<week {
            if let name = preset.phase(forWeek: w)?.name, !skipped.contains(name) { skipped.append(name) }
        }
        let longRun = preset.cardioSessions(forWeek: week)
            .filter { $0.type == ExerciseType.longRun.rawValue }
            .compactMap(\.distance).max()
        return PlanJoin(
            firstWeek: week,
            lengthWeeks: preset.lengthWeeks,
            skippedPhases: skipped,
            joinedPhase: preset.phase(forWeek: week)?.name,
            joinedWeekMiles: preset.cardioMiles(forWeek: week),
            joinedWeekMinutes: preset.cardioMinutes(forWeek: week),
            joinedLongRunMiles: longRun.map { $0 * preset.milesPerUnit },
            isRace: preset.anchor == .race
        )
    }
}
