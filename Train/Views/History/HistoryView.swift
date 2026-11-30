//
//  HistoryView.swift
//  Train
//
//  Cardio → Progress (formerly the History tab, #12). Shows summary stats,
//  a monthly calendar, and a paginated list of all recorded workouts, all
//  narrowed by one sticky `TrainingScope` chip row (#17).
//  Hosted by `CardioView`, which owns the navigation bar; import/export
//  lives in Settings → Data.
//

import SwiftUI
import SwiftData

/// Cardio → Progress: summary statistics, a monthly calendar, and a workout log.
struct HistoryView: View {
    @Query private var allExercises: [Exercise]
    @State private var selectedMonth: Date = Date()
    /// The scope every component shows; sticky between visits.
    @AppStorage("cardioProgressScope") private var scope: TrainingScope = .training
    /// The athlete's pinned pills, encoded (`""` until they edit the row).
    @AppStorage(ProgressPills.storageKey) private var pillsRaw: String = ""
    @State private var isEditingPills = false

    /// Recorded exercises (those with a `workout`), most recent first.
    /// `workout != nil` cannot be expressed in a `#Predicate` over a Codable
    /// composite attribute, so the filter + sort run in memory here.
    private var completedExercises: [Exercise] {
        allExercises
            .filter(\.isCompleted)
            .sorted { $0.date > $1.date }
    }

    /// The pinned family/type pills shown after Training and All.
    private var pills: [TrainingScope] {
        ProgressPills.pinned(raw: pillsRaw, exercises: completedExercises)
    }

    /// The editor's view of the pills. Writing stores them and drops the
    /// selection back to Training if its pill was unpinned.
    private var pillsBinding: Binding<[TrainingScope]> {
        Binding(
            get: { pills },
            set: { newPills in
                pillsRaw = ProgressPills.encoded(newPills)
                scope = ProgressPills.selection(keeping: scope, pinned: newPills)
            }
        )
    }

    /// Recorded exercises in the selected scope.
    private var scopedExercises: [Exercise] {
        scope.filter(completedExercises)
    }

    /// Drives `WorkoutListView` to jump to a specific workout's page and
    /// highlight it briefly. A new request (fresh `id`) is constructed on
    /// every calendar day tap so repeat taps still fire the observer.
    @State private var navigationRequest: WorkoutNavigationRequest?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 20) {
                TrainingScopeChips(
                    scope: $scope,
                    pills: pills,
                    exercises: completedExercises,
                    onEdit: { isEditingPills = true }
                )
                PerformanceHubView(exercises: scopedExercises)
                MonthlyCalendarView(
                    selectedMonth: $selectedMonth,
                    items: scopedExercises,
                    onDayTap: handleCalendarDayTap
                )
                workoutListSection
            }
            .padding(.vertical)
        }
        .progressCSVExport(.cardio)
        .sheet(isPresented: $isEditingPills) {
            EditProgressPillsSheet(pills: pillsBinding)
        }
        .onAppear {
            // A sticky scope whose pill is gone (unpinned, or a default family
            // with no history left) falls back to Training.
            scope = ProgressPills.selection(keeping: scope, pinned: pills)
        }
    }

    /// Section header and workout list.
    private var workoutListSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Recent Workouts")
                .font(.headline)
                .padding(.horizontal)
            WorkoutListView(
                exercises: scopedExercises,
                navigationRequest: navigationRequest
            )
        }
    }

    // MARK: Calendar navigation

    /// Translates a calendar day tap into a navigation request for the
    /// workout list. Since `allWorkouts` is sorted descending by date, the
    /// first match on a day is the most recent workout for that day.
    private func handleCalendarDayTap(_ day: Date) {
        guard let match = scopedExercises.first(where: { $0.date.isSameDay(as: day) }) else {
            return
        }
        navigationRequest = WorkoutNavigationRequest(workoutID: match.id)
    }
}

#Preview {
    NavigationStack { HistoryView() }
        .modelContainer(ModelContainerFactory.makePreviewContainer())
}
