//
//  StrengthPlanWeekEnvironment.swift
//  Train
//
//  Environment key for the active strength plan's current week (#33), built
//  in ContentView. The prescription logic lives in TrainCore's StrengthPlanWeek.
//

import SwiftUI

private struct StrengthPlanWeekKey: EnvironmentKey {
    static let defaultValue: StrengthPlanWeek? = nil
}

extension EnvironmentValues {
    /// The active strength plan's current week, or `nil`.
    var strengthPlanWeek: StrengthPlanWeek? {
        get { self[StrengthPlanWeekKey.self] }
        set { self[StrengthPlanWeekKey.self] = newValue }
    }
}
