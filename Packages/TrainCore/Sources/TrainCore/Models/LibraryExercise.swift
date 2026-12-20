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
    /// The form guide's ordered how-to steps (#42): setup → movement →
    /// return, in our own words. Empty when the entry has no guide yet.
    public let steps: [String]
    /// Short coaching cues to keep in mind during the movement, including
    /// when to stop for movements with a safety-relevant setup.
    public let cues: [String]
    /// Common faults to avoid.
    public let commonMistakes: [String]

    private enum CodingKeys: String, CodingKey {
        case id, name
        case details = "description"
        case muscleGroup, secondaryMuscleGroups, equipment, difficulty, primaryMetric, pattern
        case steps, cues, commonMistakes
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
        pattern: MovementPattern? = nil,
        steps: [String] = [],
        cues: [String] = [],
        commonMistakes: [String] = []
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
        self.steps = steps
        self.cues = cues
        self.commonMistakes = commonMistakes
    }

    /// Whether the entry carries a step-by-step form guide.
    public var hasGuide: Bool { !steps.isEmpty }

    /// The level as a typed value.
    public var difficultyLevel: ExerciseDifficulty { ExerciseDifficulty(label: difficulty) }

    /// Tolerant decoding: `secondaryMuscleGroups` may be omitted in source
    /// JSON, defaulting to empty, and `primaryMetric` may be omitted or
    /// unknown, defaulting to weight; `pattern` may be omitted or unknown,
    /// reading as `nil`. The form guide's `steps`, `cues` and
    /// `commonMistakes` may each be omitted, defaulting to empty.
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
        self.steps = try container.decodeIfPresent([String].self, forKey: .steps) ?? []
        self.cues = try container.decodeIfPresent([String].self, forKey: .cues) ?? []
        self.commonMistakes = try container.decodeIfPresent([String].self, forKey: .commonMistakes) ?? []
    }

    /// Encodes the entry, leaving out an absent pattern and empty guide
    /// lists so files stay lean and readable by older versions.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(details, forKey: .details)
        try container.encode(muscleGroup, forKey: .muscleGroup)
        try container.encode(secondaryMuscleGroups, forKey: .secondaryMuscleGroups)
        try container.encode(equipment, forKey: .equipment)
        try container.encode(difficulty, forKey: .difficulty)
        try container.encode(primaryMetric, forKey: .primaryMetric)
        try container.encodeIfPresent(pattern, forKey: .pattern)
        if !steps.isEmpty { try container.encode(steps, forKey: .steps) }
        if !cues.isEmpty { try container.encode(cues, forKey: .cues) }
        if !commonMistakes.isEmpty { try container.encode(commonMistakes, forKey: .commonMistakes) }
    }
}
