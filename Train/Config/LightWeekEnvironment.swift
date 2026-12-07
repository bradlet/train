//
//  LightWeekEnvironment.swift
//  Train
//
//  Environment key for whether the active strength plan makes this week
//  light (`StrengthPlanWeek.isLightWeek`): one fewer set, same targets.
//

import SwiftUI

// MARK: - Environment

private struct LightWeekKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Whether the active strength plan makes this week light.
    var isLightWeek: Bool {
        get { self[LightWeekKey.self] }
        set { self[LightWeekKey.self] = newValue }
    }
}
