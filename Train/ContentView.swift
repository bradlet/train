//
//  ContentView.swift
//  Train
//
//  Root view: Home · Cardio (Plan | Progress) · Strength (Plan | Progress).
//  Reads the unit configuration and injects it into the environment.
//

import SwiftUI
import SwiftData

/// The root view that provides tab-based navigation across the app's main sections.
struct ContentView: View {
    @Query private var configurations: [AppConfiguration]
    /// Applied plans and their one-week overrides (#33), for the active
    /// strength plan's computed week.
    @Query private var plans: [TrainingPlan]
    @Query private var planOverrides: [PlanWeekOverride]
    /// This week's strength placements.
    @Query private var weekOverrides: [StrengthWeekOverride]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.coachLauncher) private var coachLauncher
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.weekEdit) private var weekEdit

    /// The selected tab, owned by the plan router so Home's week strip can
    /// open a day in Cardio or Strength (#19). Switches to Home when the
    /// widget or Siri opens the coach, since Home owns the chat.
    @State private var planRouter = PlanRouter.shared

    /// Carries a tapped new-workout notification (#37) to the import sheet.
    /// The sheet is presented here, inside every injected environment value;
    /// presented from `TrainApp` it sat outside them and fell back to the
    /// stub import service and default preferences.
    @State private var healthImportRouter = HealthImportRouter.shared

    /// Reactively reads the metric preference without fetching in body.
    private var useMetric: Bool { configurations.first?.useMetricUnits ?? false }

    /// Reactively reads the week-start preference, clamped to a valid
    /// Calendar weekday (1=Sunday ... 7=Saturday) in case a bad value
    /// arrives via CloudKit sync.
    private var weekStartDay: Int { min(max(configurations.first?.weekStartDay ?? AppConfiguration.defaultWeekStartDay, 1), 7) }

    /// The active strength plan's current week, if one is running.
    private var strengthPlanWeek: StrengthPlanWeek? {
        PlanApplier.activePlan(for: .strength, in: plans)
            .flatMap { StrengthPlanWeek(plan: $0, overrides: planOverrides, now: Date()) }
    }

    /// The week that places the strength plan's phase-scoped lifts, even
    /// before the plan starts.
    private var strengthPhaseWeek: StrengthPlanWeek? {
        PlanApplier.activePlan(for: .strength, in: plans)
            .flatMap { StrengthPlanWeek.phaseWeek(plan: $0, overrides: planOverrides, now: Date()) }
    }

    /// The strength board as it is this week: the template plus This Week
    /// Only's moves and skips.
    private var strengthBoardWeek: StrengthBoardWeek {
        StrengthBoardWeek(overrides: weekOverrides, now: Date(), firstWeekday: weekStartDay)
    }

    var body: some View {
        TabView(selection: $planRouter.tab) {
            HomeView()
                .tabItem { Label("Home", systemImage: "house") }
                .tag(AppTab.home)
            CardioView()
                .tabItem { Label("Cardio", systemImage: "figure.run") }
                .tag(AppTab.cardio)
            StrengthView()
                .tabItem { Label("Strength", systemImage: "dumbbell") }
                .tag(AppTab.strength)
        }
        .onChange(of: coachLauncher.pending, initial: true) { _, pending in
            if pending != nil { planRouter.tab = .home }
        }
        .onChange(of: planPhaseKey, initial: true) {
            reconcilePlanPhase()
        }
        .sheet(item: $planRouter.library) { request in
            PlanLibraryView(request: request)
        }
        .sheet(item: $healthImportRouter.pending) { request in
            ImportHealthKitSheet(preselected: request.workoutIDs)
        }
        .environment(\.planRouter, planRouter)
        .environment(\.useMetricUnits, useMetric)
        .environment(\.weekStartDay, weekStartDay)
        .environment(\.trainingExcludedTypes, configurations.first?.trainingExcludedTypes ?? TrainingInclusion.defaultExcluded)
        .environment(\.keyWorkoutTypes, configurations.first?.keyWorkoutTypes ?? [])
        .environment(\.keyDayStrategy, configurations.first?.keyDayStrategy ?? .stack)
        .environment(\.isLightWeek, strengthPlanWeek?.isLightWeek == true)
        .environment(\.strengthPlanWeek, strengthPlanWeek)
        .environment(\.strengthPhaseWeek, strengthPhaseWeek)
        .environment(\.strengthBoardWeek, strengthBoardWeek)
        .onChange(of: scenePhase, initial: true) { _, phase in
            // A repeating plan's cardio is scheduled a few weeks ahead;
            // keep it topped up as weeks pass.
            if phase == .active {
                PlanApplier.topUpSteadyPlans(in: modelContext)
                weekEdit.dropIfStale(now: Date(), firstWeekday: weekStartDay)
                // Cards added for a week that's over come off the board.
                if let cards = try? modelContext.fetch(FetchDescriptor<StrengthExercise>()) {
                    WeekEditCommitter.removeExpiredWeekOnlyCards(cards, now: Date(), firstWeekday: weekStartDay, in: modelContext)
                }
            }
        }
        .onAppear {
            ensureConfigurationExists()
            UITestFixtures.routeHealthNotificationIfRequested()
            UITestFixtures.openPlanFileIfRequested()
        }
    }

    /// The active strength plan and its phase this week ("pre" before it
    /// starts): when it changes, plan lifts move between the active and
    /// offloaded sections.
    private var planPhaseKey: String? {
        guard let week = strengthPhaseWeek else { return nil }
        if week.isBeforeStart { return "\(week.planID)#pre" }
        return week.phaseIndex.map { "\(week.planID)#\($0)" }
    }

    /// Parks lifts outside this week's phase in the offloaded section, lets
    /// a plan's lifts join on its start date and removes the cards it
    /// replaces then (`PlanPhaseBoard`).
    private func reconcilePlanPhase() {
        guard let strengthPhaseWeek,
              let cards = try? modelContext.fetch(FetchDescriptor<StrengthExercise>()) else { return }
        PlanPhaseBoard.reconcile(cards, planWeek: strengthPhaseWeek)
        PlanPhaseBoard.retiring(cards, planWeek: strengthPhaseWeek).forEach(modelContext.delete)
    }

    /// Creates the singleton AppConfiguration if it doesn't exist yet.
    private func ensureConfigurationExists() {
        if configurations.isEmpty {
            modelContext.insert(AppConfiguration())
        }
    }
}

/// The app's top-level tabs.
enum AppTab: Hashable {
    case home, cardio, strength
}

#Preview {
    ContentView()
        .modelContainer(ModelContainerFactory.makePreviewContainer())
}
