//
//  PlannedSessionMatcher.swift
//  TrainCore
//
//  Suggests which planned session an imported cardio workout could fill
//  (#55): an unrecorded session on the same day, in the same family of
//  types. It only suggests; the athlete confirms each fill in the import
//  sheet, and `TrainingImporter` writes it.
//

import Foundation

/// Matches imported cardio workouts to unrecorded planned sessions.
public enum PlannedSessionMatcher {

    /// The sessions an import could fill, best first: unrecorded, on the
    /// import's calendar day, in the same `ExerciseFamily`. An exact type
    /// comes first, then the closest planned distance, then the closest
    /// planned duration.
    /// - Parameters:
    ///   - workout: The imported workout.
    ///   - sessions: Exercises to choose from (any, recorded ones are skipped).
    ///   - calendar: The calendar that decides what "the same day" is.
    public static func candidates(
        for workout: TrainingRecord.Cardio,
        in sessions: [Exercise],
        calendar: Calendar = .current
    ) -> [Exercise] {
        sessions
            .filter { !$0.isCompleted }
            .filter { calendar.isDate($0.date, inSameDayAs: workout.date) }
            .filter { $0.type.family == workout.type.family }
            .sorted { lhs, rhs in
                let lhsExact = lhs.type == workout.type
                let rhsExact = rhs.type == workout.type
                if lhsExact != rhsExact { return lhsExact }
                let lhsDistance = abs(lhs.distanceMiles - workout.distanceMiles)
                let rhsDistance = abs(rhs.distanceMiles - workout.distanceMiles)
                if lhsDistance != rhsDistance { return lhsDistance < rhsDistance }
                let lhsDuration = abs(lhs.durationSeconds - workout.durationSeconds)
                let rhsDuration = abs(rhs.durationSeconds - workout.durationSeconds)
                if lhsDuration != rhsDuration { return lhsDuration < rhsDuration }
                return lhs.date < rhs.date
            }
    }

    /// One suggested fill per import that has a candidate, keyed by the
    /// import's external ID. Imports are taken in start-time order, and a
    /// session is suggested to one import at most.
    /// - Parameters:
    ///   - imports: The imported workouts (those without an ID are skipped).
    ///   - sessions: Exercises to choose from.
    ///   - calendar: The calendar that decides what "the same day" is.
    /// - Returns: External ID → the session's `id`.
    public static func suggest(
        _ imports: [TrainingRecord.Cardio],
        sessions: [Exercise],
        calendar: Calendar = .current
    ) -> [String: UUID] {
        var taken = Set<UUID>()
        var fills: [String: UUID] = [:]
        for workout in imports.sorted(by: { $0.date < $1.date }) {
            guard let id = workout.externalID else { continue }
            let open = sessions.filter { !taken.contains($0.id) }
            guard let best = candidates(for: workout, in: open, calendar: calendar).first else { continue }
            fills[id] = best.id
            taken.insert(best.id)
        }
        return fills
    }
}
