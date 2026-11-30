//
//  Exercise.swift
//  Train
//
//  A single training activity — planned, recorded, or both. The planning
//  fields (type, target duration/distance, notes, date) always apply. Once
//  the activity has actually been performed, the recorded-only data lives in
//  the nested `workout` value object. `workout == nil` means planned only;
//  a non-nil `workout` means it was recorded.
//

import Foundation
import SwiftData

@Model
final class Exercise {
    /// Stable identifier used for drag-and-drop transfer and list identity.
    var id: UUID = UUID()
    /// Display name of the exercise, e.g. "Morning 5K".
    var name: String = ""
    /// The activity category.
    var type: ExerciseType = ExerciseType.run
    /// Planned (target) duration in seconds.
    var durationSeconds: Int = 0
    /// Planned (target) distance in miles (internal storage unit).
    var distanceMiles: Double = 0.0
    /// Optional user notes for the planned exercise.
    var notes: String = ""
    /// The single date for this activity — the day it is planned and/or
    /// performed. Keeps the full timestamp so the History tab can display
    /// time-of-day. Day/week grouping flows through `Date+Week` helpers.
    var date: Date = Date()
    /// Groups exercises that were bulk-created as one recurring series.
    /// `nil` means a standalone one-off exercise.
    var seriesID: UUID? = nil
    /// Whether this exercise counts toward "my training" (#17): mileage
    /// totals, stat cards and charts. A new exercise copies its type's
    /// default (`TrainingInclusion`, edited in Settings → Training); turn it
    /// off for casual activity (e.g. walks) that should be tracked but not
    /// treated as training volume.
    var countsTowardTraining: Bool {
        get { countsTowardMileage }
        set { countsTowardMileage = newValue }
    }

    /// Whether the athlete marked this session as a **key** (hard) workout
    /// (#25). Entirely the athlete's call: the app never infers hardness from
    /// type, distance, pace or RPE. New sessions start from the athlete's
    /// per-type defaults (`KeyWorkoutDefaults`); placement rules and hybrid
    /// hints read only this flag.
    var isKeyWorkout: Bool = false

    /// The import that created this exercise (#21), so "Undo last import"
    /// can remove exactly that batch. `nil` for anything entered in the app.
    var importBatchID: UUID? = nil

    /// The applied `TrainingPlan` this session belongs to (#33), or `nil`.
    /// Moving the session never clears it: a moved session stays in its
    /// plan and still follows plan-wide nudges (`PlanShifter`).
    var planID: UUID? = nil
    /// The plan week (0-based) this session was laid out in.
    var planWeekIndex: Int? = nil
    /// The day within its plan week (0–6) this session was laid out on.
    /// With `planWeekIndex` it gives the session's expected date, so a
    /// session the athlete moved can be told apart (`PlanCalendar.isMoved`).
    var planDayOffset: Int? = nil

    /// Stored backing for `countsTowardTraining`. Keeps its original name on
    /// purpose: a CloudKit-backed store refuses to migrate a renamed
    /// property, even with `@Attribute(originalName:)` (it fails to load).
    /// Access through `countsTowardTraining`, never this.
    private var countsTowardMileage: Bool = true

    /// JSON-encoded backing store for the nested recorded workout. SwiftData
    /// persists `Data?` reliably and CloudKit mirrors it as a blob. We do NOT
    /// store `Workout?` directly as a Codable composite attribute: SwiftData's
    /// composite decoder (`ModelCoders`) `fatalError`s on *fetch* of an
    /// optional value struct. Access the workout through `workout`, never this.
    private var workoutData: Data? = nil

    /// Recorded-instance data, present once the activity has been performed.
    /// `nil` means the exercise is planned only. Encoded to/from `workoutData`
    /// as JSON so it rides along inside this single record (no second table).
    var workout: Workout? {
        get {
            guard let workoutData else { return nil }
            return try? JSONDecoder().decode(Workout.self, from: workoutData)
        }
        set {
            if let newValue {
                workoutData = try? JSONEncoder().encode(newValue)
            } else {
                workoutData = nil
            }
        }
    }

    /// Whether this exercise has been recorded. Cheap — checks the backing
    /// `Data?` directly without decoding.
    var isCompleted: Bool { workoutData != nil }

    /// Creates an exercise.
    /// - Parameters:
    ///   - name: Display name.
    ///   - type: Activity type.
    ///   - durationSeconds: Planned duration in seconds.
    ///   - distanceMiles: Planned distance in miles.
    ///   - notes: Optional notes.
    ///   - date: The day this activity is planned and/or performed.
    ///   - seriesID: Identifier shared by exercises bulk-created as one series.
    ///   - countsTowardTraining: Whether the distance counts toward mileage aggregates.
    ///   - isKeyWorkout: Whether the athlete marked it as a key workout.
    ///   - workout: Recorded data, if the activity has been performed.
    init(
        name: String,
        type: ExerciseType,
        durationSeconds: Int,
        distanceMiles: Double,
        notes: String = "",
        date: Date,
        seriesID: UUID? = nil,
        countsTowardTraining: Bool = true,
        isKeyWorkout: Bool = false,
        workout: Workout? = nil
    ) {
        self.id = UUID()
        self.name = name
        self.type = type
        self.durationSeconds = durationSeconds
        self.distanceMiles = distanceMiles
        self.notes = notes
        self.date = date
        self.seriesID = seriesID
        self.countsTowardMileage = countsTowardTraining
        self.isKeyWorkout = isKeyWorkout
        self.workout = workout
    }
}
