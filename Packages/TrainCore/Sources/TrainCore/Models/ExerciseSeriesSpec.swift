//
//  ExerciseSeriesSpec.swift
//  TrainCore
//
//  Pure value types describing a planned exercise series: how often it
//  recurs, when it ends, and how it progresses over time. These are Codable
//  so a future AI-coach tool layer can emit them as JSON and drive
//  ExercisePlanner directly.
//

import Foundation

/// How often occurrences of a planned series recur.
public enum SeriesCadence: String, Codable, CaseIterable, Identifiable {
    case oneOff
    case weekly
    case biweekly
    case monthly

    public var id: String { rawValue }

    /// Human-readable label for pickers.
    public var displayName: String {
        switch self {
        case .oneOff: return "Never"
        case .weekly: return "Weekly"
        case .biweekly: return "Every 2 Weeks"
        case .monthly: return "Monthly"
        }
    }
}

/// Linear progression applied every `everyN` occurrences of a series.
public struct SeriesProgression: Codable, Equatable {
    /// Apply the deltas once per this many occurrences (1 = every occurrence,
    /// 2 = every other, 4 ≈ monthly for a weekly series). Values below 1 are
    /// treated as 1 by the generator.
    public var everyN: Int = 1
    /// Distance added at each progression step, in miles (may be negative to taper).
    public var distanceDeltaMiles: Double = 0
    /// Duration added at each progression step, in seconds (may be negative to taper).
    public var durationDeltaSeconds: Int = 0

    /// Creates a progression.
    /// - Parameters:
    ///   - everyN: Apply the deltas once per this many occurrences.
    ///   - distanceDeltaMiles: Miles added per step (negative tapers).
    ///   - durationDeltaSeconds: Seconds added per step (negative tapers).
    public init(everyN: Int = 1, distanceDeltaMiles: Double = 0, durationDeltaSeconds: Int = 0) {
        self.everyN = everyN
        self.distanceDeltaMiles = distanceDeltaMiles
        self.durationDeltaSeconds = durationDeltaSeconds
    }
}

/// Full specification for creating a series of concrete exercises.
public struct ExerciseSeriesSpec: Codable, Equatable {
    public var name: String
    public var type: ExerciseType
    /// Date of the first occurrence.
    public var startDate: Date
    public var cadence: SeriesCadence
    /// Last day an occurrence may land on (inclusive). Ignored for `.oneOff`.
    public var endDate: Date
    /// Planned distance of the first occurrence, in miles.
    public var baseDistanceMiles: Double
    /// Planned duration of the first occurrence, in seconds.
    public var baseDurationSeconds: Int
    public var notes: String = ""
    public var countsTowardTraining: Bool = true
    /// Whether it's a key workout (#25).
    public var isKeyWorkout: Bool = false
    /// Optional linear progression; nil keeps every occurrence at the base values.
    public var progression: SeriesProgression? = nil

    /// Creates a series spec.
    /// - Parameters:
    ///   - name: Name given to every occurrence.
    ///   - type: Exercise type of every occurrence.
    ///   - startDate: Date of the first occurrence.
    ///   - cadence: How often occurrences repeat.
    ///   - endDate: Last day an occurrence may land on (inclusive).
    ///   - baseDistanceMiles: Planned distance of the first occurrence, in miles.
    ///   - baseDurationSeconds: Planned duration of the first occurrence, in seconds.
    ///   - notes: Notes copied to every occurrence.
    ///   - countsTowardTraining: Whether occurrences count toward training.
    ///   - isKeyWorkout: Whether occurrences are key workouts.
    ///   - progression: Optional linear progression.
    public init(
        name: String,
        type: ExerciseType,
        startDate: Date,
        cadence: SeriesCadence,
        endDate: Date,
        baseDistanceMiles: Double,
        baseDurationSeconds: Int,
        notes: String = "",
        countsTowardTraining: Bool = true,
        isKeyWorkout: Bool = false,
        progression: SeriesProgression? = nil
    ) {
        self.name = name
        self.type = type
        self.startDate = startDate
        self.cadence = cadence
        self.endDate = endDate
        self.baseDistanceMiles = baseDistanceMiles
        self.baseDurationSeconds = baseDurationSeconds
        self.notes = notes
        self.countsTowardTraining = countsTowardTraining
        self.isKeyWorkout = isKeyWorkout
        self.progression = progression
    }
}

/// One computed occurrence of a series (pure value, pre-Exercise).
public struct SeriesOccurrence: Equatable {
    public let date: Date
    public let distanceMiles: Double
    public let durationSeconds: Int

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        date: Date,
        distanceMiles: Double,
        durationSeconds: Int
    ) {
        self.date = date
        self.distanceMiles = distanceMiles
        self.durationSeconds = durationSeconds
    }
}
