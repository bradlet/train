//
//  KeyWorkoutDefaults.swift
//  TrainCore
//
//  The athlete's own "key workouts by default" (#25): which exercise types
//  start marked ⚡ key. Nothing is ticked out of the box — the app never
//  decides what is hard. Mirrors `TrainingInclusion`'s form rule. Plus the
//  key-day strategy for lower-body strength. Pure and unit-tested.
//

import Foundation
import SwiftData

/// How lower-body strength relates to key days.
public enum KeyDayStrategy: String, CaseIterable, Identifiable, Codable {
    /// "Hard days hard": lift on key days, after the key workout.
    case stack
    /// Keep key days free of lifting.
    case liftFree

    public var id: String { rawValue }

    /// Display name for the setting.
    public var displayName: String {
        switch self {
        case .stack: return "Stack strength with key days"
        case .liftFree: return "Keep key days lift-free"
        }
    }
}

/// Per-type key-workout defaults.
public enum KeyWorkoutDefaults {

    /// Whether a new session of `type` starts marked key.
    public static func isKey(_ type: ExerciseType, keyTypes: Set<ExerciseType>) -> Bool {
        keyTypes.contains(type)
    }

    /// The form's ⚡ toggle after the type changes: it follows the new
    /// type's default unless the athlete had overridden the old one.
    public static func toggle(_ current: Bool, afterChangingFrom old: ExerciseType, to new: ExerciseType, keyTypes: Set<ExerciseType>) -> Bool {
        current == isKey(old, keyTypes: keyTypes) ? isKey(new, keyTypes: keyTypes) : current
    }

    /// The athlete's key types from the stored configuration, without
    /// creating one.
    public static func keyTypes(in context: ModelContext) -> Set<ExerciseType> {
        (try? context.fetch(FetchDescriptor<AppConfiguration>()).first?.keyWorkoutTypes) ?? []
    }
}
