//
//  WeekEditEnvironment.swift
//  Train
//
//  Environment keys for This Week Only: the app-scope lever and
//  draft (`WeekEditSession`, made in `TrainApp`), and this week's strength
//  placements (`StrengthBoardWeek`, built in `ContentView`).
//

import SwiftUI

private struct WeekEditSessionKey: EnvironmentKey {
    @MainActor
    static let defaultValue = WeekEditSession(defaults: UserDefaults(suiteName: "preview.weekEdit") ?? .standard)
}

private struct StrengthBoardWeekKey: EnvironmentKey {
    static let defaultValue = StrengthBoardWeek.template
}

extension EnvironmentValues {
    /// The This Week Only lever and its draft. Defaults to a preview instance.
    var weekEdit: WeekEditSession {
        get { self[WeekEditSessionKey.self] }
        set { self[WeekEditSessionKey.self] = newValue }
    }

    /// This week's strength placements over the board template.
    var strengthBoardWeek: StrengthBoardWeek {
        get { self[StrengthBoardWeekKey.self] }
        set { self[StrengthBoardWeekKey.self] = newValue }
    }
}

extension Color {
    /// This Week Only's own accent, used for nothing else, so the mode is
    /// unmistakable. Never a pressure colour.
    static let weekEdit = Color.indigo
}
