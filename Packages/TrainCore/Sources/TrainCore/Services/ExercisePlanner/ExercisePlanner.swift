//
//  ExercisePlanner.swift
//  TrainCore
//
//  Stateless bulk-CRUD surface for exercise series. All methods take a
//  ModelContext so callers (UI today, an AI-coach tool layer later) can
//  drive plan changes through one small, tested interface.
//

import Foundation
import SwiftData

/// Which members of a series a bulk mutation targets.
public enum SeriesScope: Equatable {
    /// Every member of the series.
    case all
    /// Members whose date falls on or after the given day (inclusive by calendar day).
    case from(Date)

    /// Whether the given date is inside this scope.
    public func contains(_ date: Date) -> Bool {
        switch self {
        case .all:
            return true
        case .from(let boundary):
            return date.startOfDay >= boundary.startOfDay
        }
    }
}

/// Per-field bulk mutations; nil = leave unchanged. An absolute set wins
/// over the corresponding scale if both are given.
public struct SeriesMutations: Equatable {
    public var name: String? = nil
    public var type: ExerciseType? = nil
    public var notes: String? = nil
    public var countsTowardTraining: Bool? = nil
    public var isKeyWorkout: Bool? = nil
    /// Move each occurrence by this many days (negative = earlier).
    public var shiftDays: Int? = nil
    /// Set the absolute planned distance in miles.
    public var distanceMiles: Double? = nil
    /// Set the absolute planned duration in seconds.
    public var durationSeconds: Int? = nil
    /// Multiply the planned distance (0.8 = 20% deload).
    public var scaleDistance: Double? = nil
    /// Multiply the planned duration.
    public var scaleDuration: Double? = nil

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        name: String? = nil,
        type: ExerciseType? = nil,
        notes: String? = nil,
        countsTowardTraining: Bool? = nil,
        isKeyWorkout: Bool? = nil,
        shiftDays: Int? = nil,
        distanceMiles: Double? = nil,
        durationSeconds: Int? = nil,
        scaleDistance: Double? = nil,
        scaleDuration: Double? = nil
    ) {
        self.name = name
        self.type = type
        self.notes = notes
        self.countsTowardTraining = countsTowardTraining
        self.isKeyWorkout = isKeyWorkout
        self.shiftDays = shiftDays
        self.distanceMiles = distanceMiles
        self.durationSeconds = durationSeconds
        self.scaleDistance = scaleDistance
        self.scaleDuration = scaleDuration
    }
}

/// Bulk create/read/update/delete for exercise series.
public enum ExercisePlanner {
    /// Generates occurrences for the spec and inserts one concrete Exercise
    /// per occurrence, all tagged with a fresh shared seriesID. A `.oneOff`
    /// spec inserts a single untagged exercise — a lone exercise is not a
    /// series. Returns the inserted exercises sorted by date.
    @discardableResult
    public static func createSeries(_ spec: ExerciseSeriesSpec, in context: ModelContext) -> [Exercise] {
        let occurrences = SeriesGenerator.occurrences(for: spec)
        let seriesID: UUID? = spec.cadence == .oneOff ? nil : UUID()
        let exercises = occurrences.map { occurrence in
            Exercise(
                name: spec.name,
                type: spec.type,
                durationSeconds: occurrence.durationSeconds,
                distanceMiles: occurrence.distanceMiles,
                notes: spec.notes,
                date: occurrence.date,
                seriesID: seriesID,
                countsTowardTraining: spec.countsTowardTraining,
                isKeyWorkout: spec.isKeyWorkout
            )
        }
        for exercise in exercises {
            context.insert(exercise)
        }
        return exercises
    }

    /// Fetches members of the series in date order, optionally scoped.
    public static func members(of seriesID: UUID, scope: SeriesScope = .all, in context: ModelContext) -> [Exercise] {
        let descriptor = FetchDescriptor<Exercise>(
            predicate: #Predicate { $0.seriesID == seriesID },
            sortBy: [SortDescriptor(\.date)]
        )
        let fetched = (try? context.fetch(descriptor)) ?? []
        return fetched.filter { scope.contains($0.date) }
    }

    /// Applies mutations to scoped members. Only planned fields are touched —
    /// a completed member keeps its recorded `workout` untouched.
    public static func updateSeries(_ seriesID: UUID, scope: SeriesScope, mutations: SeriesMutations, in context: ModelContext) {
        for exercise in members(of: seriesID, scope: scope, in: context) {
            if let name = mutations.name { exercise.name = name }
            if let type = mutations.type { exercise.type = type }
            if let notes = mutations.notes { exercise.notes = notes }
            if let counts = mutations.countsTowardTraining { exercise.countsTowardTraining = counts }
            if let key = mutations.isKeyWorkout { exercise.isKeyWorkout = key }
            if let shiftDays = mutations.shiftDays,
               let shifted = Calendar.current.date(byAdding: .day, value: shiftDays, to: exercise.date) {
                exercise.date = shifted
            }
            if let distance = mutations.distanceMiles {
                exercise.distanceMiles = distance
            } else if let scale = mutations.scaleDistance {
                exercise.distanceMiles = max(0, exercise.distanceMiles * scale)
            }
            if let duration = mutations.durationSeconds {
                exercise.durationSeconds = duration
            } else if let scale = mutations.scaleDuration {
                exercise.durationSeconds = max(0, Int((Double(exercise.durationSeconds) * scale).rounded()))
            }
        }
    }

    /// Deletes scoped members. Completed members are preserved unless
    /// `includeCompleted` is true — recorded history is kept by default.
    /// Truncating a series ("end it in June") is `deleteSeries(scope: .from(july1))`.
    public static func deleteSeries(_ seriesID: UUID, scope: SeriesScope, includeCompleted: Bool = false, in context: ModelContext) {
        for exercise in members(of: seriesID, scope: scope, in: context) {
            guard includeCompleted || !exercise.isCompleted else { continue }
            context.delete(exercise)
        }
    }

    /// Removes an exercise from its series without deleting it
    /// ("apply to this one only" edits).
    public static func detach(_ exercise: Exercise) {
        exercise.seriesID = nil
    }
}
