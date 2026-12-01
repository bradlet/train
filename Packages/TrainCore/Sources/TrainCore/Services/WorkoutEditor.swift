//
//  WorkoutEditor.swift
//  TrainCore
//
//  The edit/delete path for a recorded workout.
//

import Foundation

/// Stateless helper that applies a set of edited values to a recorded
/// `Exercise`. Extracted from `WorkoutDetailSheet.save()` so the mutation
/// logic can be unit-tested without instantiating a SwiftUI view hierarchy.
public enum WorkoutEditor {
    /// The full set of user-editable fields for a recorded exercise.
    /// Intentionally excludes `source` and `externalID` (import-pipeline
    /// provenance), which are preserved across edits.
    public struct EditedValues: Equatable {
        public var name: String
        public var type: ExerciseType
        public var durationSeconds: Int
        /// Distance in miles — the caller is responsible for converting any
        /// km display values back to miles before constructing this struct.
        public var distanceMiles: Double
        /// Planned target duration in seconds (the exercise's own metric).
        public var plannedDurationSeconds: Int
        /// Planned target distance in miles — caller converts from km display.
        public var plannedDistanceMiles: Double
        public var date: Date
        public var notes: String
        /// Subjective 1-5 feeling; `nil` when unrated.
        public var feeling: Int?
        /// Subjective 1-10 perceived exertion; `nil` when unrated.
        public var perceivedExertion: Int?
        /// Whether the exercise's distance counts toward mileage aggregates.
        public var countsTowardTraining: Bool = true
        /// Whether it's a key workout (#25).
        public var isKeyWorkout: Bool = false

        /// Creates a value from each stored property (the memberwise initializer,
        /// made public for the app).
        public init(
            name: String,
            type: ExerciseType,
            durationSeconds: Int,
            distanceMiles: Double,
            plannedDurationSeconds: Int,
            plannedDistanceMiles: Double,
            date: Date,
            notes: String,
            feeling: Int? = nil,
            perceivedExertion: Int? = nil,
            countsTowardTraining: Bool = true,
            isKeyWorkout: Bool = false
        ) {
            self.name = name
            self.type = type
            self.durationSeconds = durationSeconds
            self.distanceMiles = distanceMiles
            self.plannedDurationSeconds = plannedDurationSeconds
            self.plannedDistanceMiles = plannedDistanceMiles
            self.date = date
            self.notes = notes
            self.feeling = feeling
            self.perceivedExertion = perceivedExertion
            self.countsTowardTraining = countsTowardTraining
            self.isKeyWorkout = isKeyWorkout
        }
    }

    /// Writes the edited identity fields (`name`, `type`, `date`) and planned
    /// targets onto the exercise, and rebuilds its nested `workout` from the
    /// edited actuals, preserving the existing `source` / `externalID`.
    /// Does not touch the exercise `id`.
    public static func apply(_ edits: EditedValues, to exercise: Exercise) {
        exercise.name = edits.name
        exercise.type = edits.type
        exercise.date = edits.date
        exercise.durationSeconds = edits.plannedDurationSeconds
        exercise.distanceMiles = edits.plannedDistanceMiles
        exercise.countsTowardTraining = edits.countsTowardTraining
        exercise.isKeyWorkout = edits.isKeyWorkout
        let existing = exercise.workout
        exercise.workout = Workout(
            durationSeconds: edits.durationSeconds,
            distanceMiles: edits.distanceMiles,
            notes: edits.notes,
            feeling: edits.feeling,
            perceivedExertion: edits.perceivedExertion,
            source: existing?.source ?? WorkoutSource.manual.rawValue,
            externalID: existing?.externalID
        )
    }

    /// Clears the exercise's recorded workout, reverting it to a planned
    /// (uncompleted) state. Identity and planned targets are untouched.
    public static func removeRecording(from exercise: Exercise) {
        exercise.workout = nil
    }
}
