//
//  KeyWorkoutEnvironment.swift
//  Train
//
//  Environment keys for the athlete's key-workout defaults and key-day strategy (#25). The logic lives in TrainCore's KeyWorkoutDefaults.
//

import SwiftUI

private struct KeyWorkoutTypesKey: EnvironmentKey {
    static let defaultValue: Set<ExerciseType> = []
}

private struct KeyDayStrategyKey: EnvironmentKey {
    static let defaultValue: KeyDayStrategy = .stack
}

extension EnvironmentValues {
    /// Types whose new sessions start marked key (#25), from `AppConfiguration`.
    var keyWorkoutTypes: Set<ExerciseType> {
        get { self[KeyWorkoutTypesKey.self] }
        set { self[KeyWorkoutTypesKey.self] = newValue }
    }

    /// The athlete's key-day strategy (#25), from `AppConfiguration`.
    var keyDayStrategy: KeyDayStrategy {
        get { self[KeyDayStrategyKey.self] }
        set { self[KeyDayStrategyKey.self] = newValue }
    }
}
