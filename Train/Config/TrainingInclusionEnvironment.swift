//
//  TrainingInclusionEnvironment.swift
//  Train
//
//  Environment key for the per-type training defaults (#17). The logic lives in TrainCore's TrainingInclusion.
//

import SwiftUI

// MARK: - Environment

private struct TrainingExcludedTypesKey: EnvironmentKey {
    static let defaultValue: Set<ExerciseType> = TrainingInclusion.defaultExcluded
}

extension EnvironmentValues {
    /// Exercise types that don't count toward training by default, from
    /// `AppConfiguration`. New-exercise forms seed their toggle from this.
    var trainingExcludedTypes: Set<ExerciseType> {
        get { self[TrainingExcludedTypesKey.self] }
        set { self[TrainingExcludedTypesKey.self] = newValue }
    }
}
