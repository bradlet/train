//
//  LibraryExercise.swift
//  TrainCore
//
//  A strength exercise definition in the exercise library. Plain Codable
//  value type decoded from the bundled JSON catalog (and, in the future,
//  merged with entries from a server-based library). NOT a SwiftData model —
//  the library is reference data, not user data. Users add a library entry
//  to their board, which creates a `StrengthExercise` linked back here via
//  `StrengthExercise.libraryExerciseID`.
//

import Foundation

/// A catalog entry describing a strength exercise the user can add to
/// their weekly board.
public struct LibraryExercise: Codable, Hashable, Sendable, Identifiable {
    /// Stable string identifier (slug), e.g. "barbell-bench-press". Server
    /// entries with the same id override bundled ones on merge.
    public let id: String
    /// Display name, e.g. "Barbell Bench Press".
    public let name: String
    /// Short description of the movement and how to perform it.
    public let details: String
    /// Primary muscle group targeted.
    public let muscleGroup: MuscleGroup
    /// Secondary muscle groups also worked.
    public let secondaryMuscleGroups: [MuscleGroup]
    /// Equipment needed, e.g. "Barbell", "Dumbbells", "Bodyweight".
    public let equipment: String
    /// Level label — always one of `ExerciseDifficulty`'s ("Foundational",
    /// "Building", "Challenging"); legacy labels are normalised on the way in.
    /// Kept as a string for forward compatibility with server data.
    public let difficulty: String
    /// The one number this lift is tracked by. Optional in source JSON,
    /// defaulting to weight; an unknown value (e.g. from a newer server
    /// catalog) also reads as weight.
    public let primaryMetric: LiftMetric
    /// The movement pattern (#24), e.g. horizontal push — what makes two
    /// lifts interchangeable in a movement group. `nil` for isolation work
    /// and entries without one; an unknown value also reads as `nil`.
    public let pattern: MovementPattern?

    private enum CodingKeys: String, CodingKey {
        case id, name
        case details = "description"
        case muscleGroup, secondaryMuscleGroups, equipment, difficulty, primaryMetric, pattern
    }

    /// Creates a library exercise entry.
    public init(
        id: String,
        name: String,
        details: String,
        muscleGroup: MuscleGroup,
        secondaryMuscleGroups: [MuscleGroup] = [],
        equipment: String,
        difficulty: String,
        primaryMetric: LiftMetric = .weight,
        pattern: MovementPattern? = nil
    ) {
        self.id = id
        self.name = name
        self.details = details
        self.muscleGroup = muscleGroup
        self.secondaryMuscleGroups = secondaryMuscleGroups
        self.equipment = equipment
        self.difficulty = ExerciseDifficulty(label: difficulty).rawValue
        self.primaryMetric = primaryMetric
        self.pattern = pattern
    }

    /// The level as a typed value.
    public var difficultyLevel: ExerciseDifficulty { ExerciseDifficulty(label: difficulty) }

    /// Tolerant decoding: `secondaryMuscleGroups` may be omitted in source
    /// JSON, defaulting to empty, and `primaryMetric` may be omitted or
    /// unknown, defaulting to weight; `pattern` may be omitted or unknown,
    /// reading as `nil`.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.details = try container.decode(String.self, forKey: .details)
        self.muscleGroup = try container.decode(MuscleGroup.self, forKey: .muscleGroup)
        self.secondaryMuscleGroups = try container.decodeIfPresent([MuscleGroup].self, forKey: .secondaryMuscleGroups) ?? []
        self.equipment = try container.decode(String.self, forKey: .equipment)
        self.difficulty = ExerciseDifficulty(label: try container.decode(String.self, forKey: .difficulty)).rawValue
        let metricRaw = try container.decodeIfPresent(String.self, forKey: .primaryMetric)
        self.primaryMetric = metricRaw.flatMap(LiftMetric.init(rawValue:)) ?? .weight
        let patternRaw = try container.decodeIfPresent(String.self, forKey: .pattern)
        self.pattern = patternRaw.flatMap(MovementPattern.init(rawValue:))
    }
}
