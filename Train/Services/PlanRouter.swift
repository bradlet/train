//
//  PlanRouter.swift
//  Train
//
//  Cross-tab navigation into a Plan for a given day (#19): a tap on the Home
//  week strip's run cell opens Cardio → Plan on that week, a lift cell opens
//  Strength → Plan on that weekday. App-scope observable state (not a
//  ViewModel), injected through the environment like `CoachLaunchRouter`.
//  It also opens the plan library on a shared `.trainplan` file.
//

import SwiftUI

/// Selects a tab and hands a target day to the Plan it opens.
@MainActor
@Observable
final class PlanRouter {
    /// The app's router: `ContentView` owns it as state and `TrainApp`'s
    /// URL handler reaches it for incoming plan files.
    static let shared = PlanRouter()

    /// The selected tab.
    var tab: AppTab = .home
    /// A day for Cardio → Plan to show, consumed once it has.
    var cardioDay: Date?
    /// A weekday for Strength → Plan to show, consumed once it has.
    var strengthWeekday: Int?
    /// The training-plan library to show (#38), or `nil` when closed.
    var library: PlanLibraryRequest?

    /// Opens the plan library, filtered to a discipline's plans plus
    /// hybrids (all plans for `nil`), optionally on one plan's page.
    func openLibrary(for discipline: PlanDiscipline?, presetID: String? = nil) {
        library = PlanLibraryRequest(
            categories: discipline.map(PlanCatalog.categories(for:)) ?? [],
            presetID: presetID
        )
    }

    /// Opens the plan library on a shared `.trainplan` file's import
    /// preview (from Files, AirDrop or Messages). Importing never applies.
    func openPlanFile(_ url: URL) {
        tab = .home
        library = PlanLibraryRequest(categories: [], presetID: nil, importURL: url)
    }

    /// Opens Cardio → Plan on the week containing `day`.
    func openCardio(on day: Date) {
        cardioDay = day
        tab = .cardio
    }

    /// Opens Strength → Plan on `weekday` (Sunday=0 ... Saturday=6).
    func openStrength(on weekday: Int) {
        strengthWeekday = weekday
        tab = .strength
    }
}

/// A request to show the plan library.
struct PlanLibraryRequest: Identifiable, Equatable {
    let id = UUID()
    /// The categories to filter to; empty shows every plan.
    let categories: Set<PlanCategory>
    /// A plan to open straight away.
    let presetID: String?
    /// A plan file to preview for import straight away.
    var importURL: URL? = nil
}

private struct PlanRouterKey: EnvironmentKey {
    @MainActor static let defaultValue = PlanRouter.shared
}

extension EnvironmentValues {
    /// The app's plan router.
    var planRouter: PlanRouter {
        get { self[PlanRouterKey.self] }
        set { self[PlanRouterKey.self] = newValue }
    }
}
