//
//  LightWeekEnvironment.swift
//  Train
//
//  Environment key for whether this is a light week (#20). The logic lives in TrainCore's StrengthTargets.
//

import SwiftUI

// MARK: - Environment

private struct LightWeekKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Whether this week is a light week (#20), from `AppConfiguration`.
    var isLightWeek: Bool {
        get { self[LightWeekKey.self] }
        set { self[LightWeekKey.self] = newValue }
    }
}
