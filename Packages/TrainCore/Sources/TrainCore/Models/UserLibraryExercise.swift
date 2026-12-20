//
//  UserLibraryExercise.swift
//  TrainCore
//
//  A user-created exercise library entry. Unlike the bundled catalog (plain
//  `LibraryExercise` values decoded from JSON), user entries are SwiftData
//  models so they persist and sync via CloudKit. The store is empty by
//  default and only written by explicit user actions. Entries surface in the
//  library UI through `UserLocalExerciseLibraryProvider`, mapped to
//  `LibraryExercise` via `libraryEntry`.
//

import Foundation
import SwiftData

@Model
public final class UserLibraryExercise {
    /// Prefix on every user-created entry id, guaranteeing no collision with
    /// bundled catalog slugs and letting the UI detect user entries.
    public static let idPrefix = "user-"

    /// Stable string identifier, "user-<uuid>". Referenced by
    /// `StrengthExercise.libraryExerciseID` like any bundled slug.
    public var id: String = UserLibraryExercise.idPrefix + UUID().uuidString
    /// Display name, e.g. "Weighted Dips".
    public var name: String = ""
    /// Short description of the movement and how to perform it.
    public var details: String = ""
    /// Raw value of the primary muscle group. Stored as String because
    /// `MuscleGroup`'s custom tolerant `init(from:)` makes SwiftData treat
    /// the enum as a composite Codable attribute, which crashes its encoder
    /// on save. Access through `muscleGroup`, never this.
    private var muscleGroupRaw: String = MuscleGroup.other.rawValue
    /// JSON-encoded raw values of the secondary muscle groups. SwiftData
    /// persists `Data?` reliably where a `[MuscleGroup]` attribute would
    /// crash (see `muscleGroupRaw`). Access through `secondaryMuscleGroups`,
    /// never this.
    private var secondaryMuscleGroupsData: Data? = nil
    /// Equipment needed, e.g. "Barbell", "Dumbbells", "Bodyweight".
    public var equipment: String = ""
    /// Level label matching the bundled catalog's values (an
    /// `ExerciseDifficulty` raw value). Rows saved before the rename may hold
    /// a legacy "Beginner"…"Advanced"; read through `difficultyLevel`.
    public var difficulty: String = ExerciseDifficulty.foundational.rawValue
    /// Raw value of the lift's primary metric. Stored as String (see
    /// `muscleGroupRaw`); access through `primaryMetric`, never this.
    private var primaryMetricRaw: String = LiftMetric.weight.rawValue
    /// Creation timestamp, used for stable load ordering.
    public var createdAt: Date = Date()
    /// JSON-encoded form-guide steps (#42). Access through `steps`, never this.
    private var stepsData: Data? = nil
    /// JSON-encoded form-guide cues. Access through `cues`, never this.
    private var cuesData: Data? = nil
    /// JSON-encoded common mistakes. Access through `commonMistakes`, never this.
    private var commonMistakesData: Data? = nil

    /// Primary muscle group targeted. Unknown stored raw values (e.g. synced
    /// from a newer app version) read as `.other`.
    public var muscleGroup: MuscleGroup {
        get { MuscleGroup(rawValue: muscleGroupRaw) ?? .other }
        set { muscleGroupRaw = newValue.rawValue }
    }

    /// The one number this lift is tracked by. Unknown stored raw values
    /// read as weight.
    public var primaryMetric: LiftMetric {
        get { LiftMetric(rawValue: primaryMetricRaw) ?? .weight }
        set { primaryMetricRaw = newValue.rawValue }
    }

    /// Secondary muscle groups also worked, encoded to/from
    /// `secondaryMuscleGroupsData` as a JSON array of raw values.
    public var secondaryMuscleGroups: [MuscleGroup] {
        get {
            guard let secondaryMuscleGroupsData,
                  let raws = try? JSONDecoder().decode([String].self, from: secondaryMuscleGroupsData)
            else { return [] }
            return raws.map { MuscleGroup(rawValue: $0) ?? .other }
        }
        set {
            secondaryMuscleGroupsData = newValue.isEmpty
                ? nil
                : try? JSONEncoder().encode(newValue.map(\.rawValue))
        }
    }

    /// The form guide's ordered how-to steps, in the athlete's own words.
    public var steps: [String] {
        get { Self.decodeLines(stepsData) }
        set { stepsData = Self.encodeLines(newValue) }
    }

    /// Coaching cues for the movement.
    public var cues: [String] {
        get { Self.decodeLines(cuesData) }
        set { cuesData = Self.encodeLines(newValue) }
    }

    /// Common faults to avoid.
    public var commonMistakes: [String] {
        get { Self.decodeLines(commonMistakesData) }
        set { commonMistakesData = Self.encodeLines(newValue) }
    }

    /// Decodes a stored JSON string array; missing or unreadable data is empty.
    private static func decodeLines(_ data: Data?) -> [String] {
        guard let data, let lines = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return lines
    }

    /// Encodes lines for storage; an empty list is stored as `nil`.
    private static func encodeLines(_ lines: [String]) -> Data? {
        lines.isEmpty ? nil : try? JSONEncoder().encode(lines)
    }

    /// The level as a typed value, mapping legacy labels.
    public var difficultyLevel: ExerciseDifficulty { ExerciseDifficulty(label: difficulty) }

    /// This entry mapped to the value type the library UI consumes.
    public var libraryEntry: LibraryExercise {
        LibraryExercise(
            id: id,
            name: name,
            details: details,
            muscleGroup: muscleGroup,
            secondaryMuscleGroups: secondaryMuscleGroups,
            equipment: equipment,
            difficulty: difficulty,
            primaryMetric: primaryMetric,
            steps: steps,
            cues: cues,
            commonMistakes: commonMistakes
        )
    }

    /// Creates a user library exercise. The id and creation timestamp are
    /// generated automatically.
    /// - Parameters:
    ///   - name: Display name.
    ///   - details: Short description of the movement.
    ///   - muscleGroup: Primary muscle group.
    ///   - secondaryMuscleGroups: Secondary muscle groups also worked.
    ///   - equipment: Equipment needed.
    ///   - difficulty: Difficulty label.
    ///   - primaryMetric: The one number this lift is tracked by.
    ///   - steps: Form-guide steps.
    ///   - cues: Form-guide cues.
    ///   - commonMistakes: Form-guide common mistakes.
    public init(
        name: String,
        details: String = "",
        muscleGroup: MuscleGroup = .other,
        secondaryMuscleGroups: [MuscleGroup] = [],
        equipment: String = "",
        difficulty: String = ExerciseDifficulty.foundational.rawValue,
        primaryMetric: LiftMetric = .weight,
        steps: [String] = [],
        cues: [String] = [],
        commonMistakes: [String] = []
    ) {
        self.id = UserLibraryExercise.idPrefix + UUID().uuidString
        self.name = name
        self.details = details
        self.muscleGroup = muscleGroup
        self.secondaryMuscleGroups = secondaryMuscleGroups
        self.equipment = equipment
        self.difficulty = difficulty
        self.primaryMetric = primaryMetric
        self.steps = steps
        self.cues = cues
        self.commonMistakes = commonMistakes
        self.createdAt = Date()
    }
}

// MARK: - User-Created Detection

extension LibraryExercise {
    /// Whether this entry was created by the user (and is therefore
    /// deletable) as opposed to shipping in the bundled catalog.
    public var isUserCreated: Bool { id.hasPrefix(UserLibraryExercise.idPrefix) }
}
