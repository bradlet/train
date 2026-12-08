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

private struct StrengthPhaseWeekKey: EnvironmentKey {
    static let defaultValue: StrengthPlanWeek? = nil
}

extension EnvironmentValues {
    /// The active strength plan's current week, or `nil`.
    var strengthPlanWeek: StrengthPlanWeek? {
        get { self[StrengthPlanWeekKey.self] }
        set { self[StrengthPlanWeekKey.self] = newValue }
    }

    /// The week that places phase-scoped lifts: the current week, or an
    /// upcoming plan's first week (`StrengthPlanWeek.phaseWeek`). Only for
    /// the "Joins wk N" badge and `PlanPhaseBoard`, never prescriptions.
    var strengthPhaseWeek: StrengthPlanWeek? {
        get { self[StrengthPhaseWeekKey.self] }
        set { self[StrengthPhaseWeekKey.self] = newValue }
    }
}
