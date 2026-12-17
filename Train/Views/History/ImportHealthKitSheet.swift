//
//  ImportHealthKitSheet.swift
//  Train
//
//  Sheet presented from Settings → Data to import workouts from Apple
//  Health. Requests read authorization on appear, loads recent workouts via
//  `AppleHealthTarget`, and lets the athlete multi-select with SwiftUI's
//  native `EditMode`. Workouts already in the app (by HealthKit UUID) are
//  shown as imported and can't be picked again. The selection is committed
//  through `TrainingImporter`, which logs it for Undo.
//
//  A tapped new-workout notification (#37) opens it with those workouts
//  ticked (`preselected`). The first time it gets Health access, it starts
//  `HealthWorkoutWatcher`, which then asks for notification permission.
//
//  A ticked workout on a day with an unrecorded planned session offers to
//  fill it (#55, `PlannedSessionMatcher`); the row's menu picks another
//  session or a new workout. Workouts left unticked are hidden when the
//  athlete confirms (`HiddenImports`), never on Cancel, and Show Hidden
//  lists them again. Whenever a commit fills or hides anything, a
//  `HealthImportReview` spells it out first.
//

import SwiftUI
import SwiftData

/// How many days of history to pull from HealthKit by default.
private let importLookbackDays: TimeInterval = 30

/// Sheet that lists recent Apple Health workouts and lets the user import
/// selected ones into the app's SwiftData store.
struct ImportHealthKitSheet: View {
    /// HealthKit UUIDs to tick on load, from a notification.
    var preselected: Set<String> = []

    @Environment(\.healthKitImport) private var service
    @Environment(\.modelContext) private var modelContext
    @Environment(\.trainingExcludedTypes) private var trainingExcludedTypes
    @Environment(\.keyWorkoutTypes) private var keyWorkoutTypes
    @Environment(\.useMetricUnits) private var useMetricUnits
    @Environment(\.dismiss) private var dismiss
    @Environment(\.syncEngine) private var syncEngine
    @Environment(\.healthWatcher) private var healthWatcher

    @State private var loadState: LoadState = .loading
    @State private var selection = Set<String>()
    @State private var importBanner: String?
    /// HealthKit UUIDs already in the app, read when the list loads.
    @State private var alreadyImported = Set<String>()
    /// HealthKit UUIDs the athlete hid earlier.
    @State private var hidden = Set<String>()
    /// Lists hidden workouts too.
    @State private var showHidden = false
    /// Unrecorded sessions in the lookback window, for fills.
    @State private var sessions: [Exercise] = []
    /// HealthKit UUID → the planned session it fills, if ticked.
    @State private var fills: [String: UUID] = [:]
    /// The review shown before a commit that fills or hides anything.
    @State private var review: ChangeReview?
    /// Set once the review's confirm committed, so the sheet closes after it.
    @State private var didCommit = false

    /// Loading lifecycle for the HealthKit fetch.
    private enum LoadState {
        case loading
        case loaded([TrainingRecord.Cardio])
        case empty
        case error(String)
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Import from Apple Health")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button {
                            confirm()
                        } label: {
                            Label(confirmTitle, systemImage: selection.isEmpty ? "eye.slash" : "checkmark.circle.fill")
                                .foregroundStyle(isConfirmDisabled ? Color.secondary : Color.green)
                        }
                        .disabled(isConfirmDisabled)
                        .accessibilityIdentifier("healthImport.confirm")
                    }
                }
                .task { await load() }
                .changeReview($review)
                .onChange(of: review == nil) { _, closed in
                    if closed && didCommit { dismiss() }
                }
        }
    }

    // MARK: - Content switch

    @ViewBuilder
    private var content: some View {
        switch loadState {
        case .loading:
            ProgressView("Loading workouts from Apple Health")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .loaded(let workouts):
            loadedList(workouts: workouts)
        case .empty:
            ContentUnavailableView(
                "No recent workouts",
                systemImage: "heart.slash",
                description: Text("No workouts found in the last \(Int(importLookbackDays)) days. If this is unexpected, check Settings → Health → Data Access & Devices to confirm Train has read access.")
            )
        case .error(let message):
            VStack(spacing: 16) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.orange)
                Text("Could not load workouts")
                    .font(.headline)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Try Again") {
                    Task { await load() }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func loadedList(workouts: [TrainingRecord.Cardio]) -> some View {
        let visible = Self.visibleWorkouts(workouts, hidden: hidden, showHidden: showHidden, preselected: preselected)
        let hiddenCount = workouts.filter { hidden.contains($0.healthID) && !alreadyImported.contains($0.healthID) }.count
        return List(selection: $selection) {
            Section {
                ForEach(visible, id: \.healthID) { workout in
                    let imported = alreadyImported.contains(workout.healthID)
                    VStack(alignment: .leading, spacing: 6) {
                        ImportHealthKitRow(
                            workout: workout,
                            isImported: imported,
                            isHidden: !imported && hidden.contains(workout.healthID),
                            useMetricUnits: useMetricUnits
                        )
                        if selection.contains(workout.healthID) {
                            fillMenu(for: workout)
                        }
                    }
                    .tag(workout.healthID)
                    .selectionDisabled(imported)
                }
            } header: {
                if hiddenCount > 0 {
                    Toggle("Show Hidden (\(hiddenCount))", isOn: $showHidden)
                        .textCase(nil)
                        .font(.subheadline)
                        .accessibilityIdentifier("healthImport.showHidden")
                }
            } footer: {
                Text("Workouts you leave unticked are hidden when you tap Import or Hide. Show Hidden brings them back.")
            }
        }
        .environment(\.editMode, .constant(.active))
        .onChange(of: showHidden) {
            // Untick hidden workouts that are no longer listed.
            let listed = Set(Self.visibleWorkouts(workouts, hidden: hidden, showHidden: showHidden, preselected: preselected).map(\.healthID))
            selection.formIntersection(listed)
        }
        .overlay(alignment: .bottom) {
            if let banner = importBanner {
                Text(banner)
                    .font(.footnote)
                    .padding(8)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
                    .padding()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    /// Under a ticked workout with same-day planned sessions: the session it
    /// fills, or "new workout", as a menu to change it.
    @ViewBuilder
    private func fillMenu(for workout: TrainingRecord.Cardio) -> some View {
        let id = workout.healthID
        let takenElsewhere = Set(fills.filter { $0.key != id && selection.contains($0.key) }.values)
        let candidates = PlannedSessionMatcher.candidates(for: workout, in: sessions.filter { !takenElsewhere.contains($0.id) })
        let chosen = fills[id].flatMap { sessionID in candidates.first { $0.id == sessionID } }
        if !candidates.isEmpty {
            Menu {
                ForEach(candidates, id: \.id) { session in
                    Button {
                        choose(session.id, for: id)
                    } label: {
                        Label(planLabel(session), systemImage: chosen?.id == session.id ? "checkmark" : "calendar")
                    }
                }
                Button {
                    choose(nil, for: id)
                } label: {
                    Label("Add as a New Workout", systemImage: chosen == nil ? "checkmark" : "plus")
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: chosen == nil ? "plus.circle" : "calendar.badge.checkmark")
                    Text(chosen.map { "Fills planned \(planLabel($0))" } ?? "Adds a new workout")
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                }
                .font(.caption)
            }
            .buttonStyle(.borderless)
            .padding(.leading, 44)
            .accessibilityIdentifier("healthImport.fillMenu")
        }
    }

    /// "Easy Run · 6.0 mi".
    private func planLabel(_ session: Exercise) -> String {
        "\(session.name) · \(HealthImportReview.plannedSummary(session, metric: useMetricUnits))"
    }

    /// Points a workout at a session (or none), taking the session from any
    /// other workout that had it.
    private func choose(_ sessionID: UUID?, for workoutID: String) {
        if let sessionID {
            for (key, value) in fills where value == sessionID { fills[key] = nil }
        }
        fills[workoutID] = sessionID
    }

    private var isLoaded: Bool {
        if case .loaded = loadState { return true }
        return false
    }

    /// The loaded workouts, or none.
    private var loadedWorkouts: [TrainingRecord.Cardio] {
        if case .loaded(let workouts) = loadState { return workouts }
        return []
    }

    /// The workouts the athlete can see right now.
    private var visibleWorkouts: [TrainingRecord.Cardio] {
        Self.visibleWorkouts(loadedWorkouts, hidden: hidden, showHidden: showHidden, preselected: preselected)
    }

    /// The listed workouts confirming will hide: unticked, not in Train and
    /// not hidden already.
    private var workoutsToHide: [TrainingRecord.Cardio] {
        let ids = HiddenImports.toHide(
            listed: visibleWorkouts.map(\.healthID),
            selected: selection,
            known: alreadyImported.union(hidden)
        )
        return visibleWorkouts.filter { ids.contains($0.healthID) }
    }

    /// The fills for ticked workouts only.
    private var committedFills: [String: UUID] {
        fills.filter { selection.contains($0.key) }
    }

    /// "Import N", or "Hide N" when nothing is ticked.
    private var confirmTitle: String {
        selection.isEmpty ? "Hide \(workoutsToHide.count)" : "Import \(selection.count)"
    }

    /// Nothing to import or hide, or still loading.
    private var isConfirmDisabled: Bool {
        !isLoaded || (selection.isEmpty && workoutsToHide.isEmpty)
    }

    // MARK: - Actions

    /// Requests authorization and fetches the most recent workouts.
    private func load() async {
        loadState = .loading
        do {
            let target = AppleHealthTarget(service: service)
            let since = Date().addingTimeInterval(-importLookbackDays * 86400)
            let records = try await target.fetchImports(
                since: since,
                defaults: ImportDefaults(trainingExcludedTypes: trainingExcludedTypes, keyWorkoutTypes: keyWorkoutTypes)
            )
            let workouts = records.compactMap { record -> TrainingRecord.Cardio? in
                if case .cardio(let cardio) = record { return cardio }
                return nil
            }
            alreadyImported = TrainingImporter.knownIDs(in: modelContext)
            hidden = HiddenImports.ids(in: modelContext, source: .appleHealth)
            let windowStart = Calendar.current.startOfDay(for: since)
            sessions = ((try? modelContext.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.date >= windowStart }))) ?? [])
                .filter { !$0.isCompleted }
            fills = PlannedSessionMatcher.suggest(workouts.filter { !alreadyImported.contains($0.healthID) }, sessions: sessions)
            selection = Self.initialSelection(preselected, available: workouts.compactMap(\.externalID), imported: alreadyImported)
            loadState = workouts.isEmpty ? .empty : .loaded(workouts)
            // Health is connected now; start new-workout notifications.
            await healthWatcher.start(container: modelContext.container)
        } catch {
            loadState = .error(error.localizedDescription)
        }
    }

    /// The workouts ticked on load: the notified ones that are listed and
    /// not already in Train.
    /// - Parameters:
    ///   - preselected: HealthKit UUIDs from the notification.
    ///   - available: UUIDs in the loaded list.
    ///   - imported: Anchors already in Train.
    static func initialSelection(_ preselected: Set<String>, available: [String], imported: Set<String>) -> Set<String> {
        preselected.intersection(available).subtracting(imported)
    }

    /// The workouts the list shows: everything when Show Hidden is on,
    /// otherwise all but the hidden ones, keeping a hidden one the
    /// notification named (the athlete just asked for it).
    /// - Parameters:
    ///   - workouts: The loaded workouts.
    ///   - hidden: HealthKit UUIDs the athlete hid.
    ///   - showHidden: Whether Show Hidden is on.
    ///   - preselected: HealthKit UUIDs from the notification.
    static func visibleWorkouts(
        _ workouts: [TrainingRecord.Cardio],
        hidden: Set<String>,
        showHidden: Bool,
        preselected: Set<String>
    ) -> [TrainingRecord.Cardio] {
        guard !showHidden else { return workouts }
        return workouts.filter { workout in
            let id = workout.externalID ?? ""
            return !hidden.contains(id) || preselected.contains(id)
        }
    }

    /// Imports straight away, or first shows what will be filled and
    /// hidden when there is any.
    private func confirm() {
        let selected = visibleWorkouts.filter { selection.contains($0.healthID) }
        guard let summary = HealthImportReview.make(
            importing: selected,
            fills: committedFills,
            hiding: workoutsToHide,
            sessions: sessions,
            metric: useMetricUnits
        ) else {
            commitImport()
            return
        }
        review = ChangeReview(
            title: HealthImportReview.title,
            sections: summary.sections,
            footer: summary.footer,
            confirmTitle: summary.confirmTitle,
            identifier: "healthImport.review",
            perform: { commitImport() }
        )
    }

    /// Hides the unticked workouts, then imports the ticked ones through
    /// `TrainingImporter` (filling the chosen planned sessions), which skips
    /// anything already present and logs the batch for Undo. Exactly what
    /// `HealthImportReview` described.
    private func commitImport() {
        let selected = visibleWorkouts.filter { selection.contains($0.healthID) }
        HiddenImports.hide(Set(workoutsToHide.map(\.healthID)), source: .appleHealth, in: modelContext)
        do {
            if selected.isEmpty {
                try modelContext.save()
            } else {
                let outcome = try TrainingImporter.importRecords(
                    selected.map(TrainingRecord.cardio),
                    from: .appleHealth,
                    into: modelContext,
                    filling: committedFills
                )
                // A batch syncs once, straight away, rather than after the debounce.
                if outcome.added > 0 { Task { await syncEngine.syncNow() } }
            }
        } catch {
            importBanner = "Import failed: \(error.localizedDescription)"
            return
        }
        didCommit = true
        if review == nil { dismiss() }
    }
}

private extension TrainingRecord.Cardio {
    /// The HealthKit UUID every Health record carries as its anchor.
    var healthID: String { externalID ?? "" }
}

/// Single row in the HealthKit import list.
private struct ImportHealthKitRow: View {
    let workout: TrainingRecord.Cardio
    /// Already in the app: shown dimmed with an "Imported" label.
    let isImported: Bool
    /// Hidden earlier: shown with a "Hidden" label, still tickable.
    let isHidden: Bool
    let useMetricUnits: Bool

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        let exerciseType = workout.type
        HStack(spacing: 12) {
            Image(systemName: exerciseType.systemImage)
                .font(.title2)
                .foregroundStyle(exerciseType.color)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(exerciseType.rawValue)
                    .font(.headline)
                Text(Self.dateFormatter.string(from: workout.date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Text(workout.durationSeconds.formattedDuration)
                    if workout.distanceMiles > 0 {
                        Text("•")
                        Text(workout.distanceMiles.formattedDistance(metric: useMetricUnits))
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            if isImported {
                Spacer()
                Label("Imported", systemImage: "checkmark.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if isHidden {
                Spacer()
                Label("Hidden", systemImage: "eye.slash")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("healthImport.hiddenLabel")
            }
        }
        .padding(.vertical, 2)
        .opacity(isImported ? 0.5 : 1)
    }
}

#Preview {
    ImportHealthKitSheet()
        .modelContainer(ModelContainerFactory.makePreviewContainer())
}
