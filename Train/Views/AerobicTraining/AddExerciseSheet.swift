//
//  AddExerciseSheet.swift
//  Train
//
//  Form sheet for creating or editing a planned exercise.
//  Supports both create (nil exercise) and edit (existing exercise) modes.
//

import SwiftUI
import SwiftData

/// A form for creating a new exercise or editing an existing one.
struct AddExerciseSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.useMetricUnits) private var useMetricUnits
    @Environment(\.trainingExcludedTypes) private var trainingExcludedTypes
    @Environment(\.keyWorkoutTypes) private var keyWorkoutTypes
    /// The type the form was filled with, whose `onChange` is not the
    /// athlete's doing.
    @State private var populatedType: ExerciseType?

    /// The exercise to edit, or nil for create mode.
    let exercise: Exercise?
    /// The default date when creating a new exercise.
    let defaultDate: Date
    /// Favorites offered by the "Start from Favorite" menu in create mode.
    let favorites: [FavoriteWorkout]

    @State private var name = ""
    @State private var type: ExerciseType = .run
    @State private var hours = 0
    @State private var minutes = 0
    @State private var seconds = 0
    @State private var distance: Double?
    @State private var notes = ""
    @State private var scheduledDate: Date
    @State private var countsTowardTraining = true
    @State private var isKeyWorkout = false
    /// Whether the edited session is optional (#44); shown when editing.
    @State private var isOptional = false

    // Recurrence (create mode only).
    @State private var cadence: SeriesCadence = .oneOff
    @State private var seriesEndDate: Date
    @State private var addProgression = false
    @State private var progressionEveryN = 1
    @State private var progressionDistanceDelta: Double?
    @State private var progressionDurationMinutes: Int?

    /// Whether the series-scope save dialog is showing (edit mode, series member).
    @State private var showSeriesSaveDialog = false
    /// Asks how far an edit to a plan session reaches (#33).
    @State private var showPlanScopeDialog = false
    /// Whether the new-favorite form seeded from this plan is showing (edit mode).
    @State private var isSavingFavorite = false
    /// This Week Only: set, Save stages the edit here and writes
    /// nothing; only the type, name, targets and day (this week) are offered.
    var onStageThisWeek: ((SessionChange) -> Void)? = nil
    /// The edit already staged for this session, which the form starts from.
    var staged: SessionChange? = nil
    /// The days a staged edit can move to: today through the week's end.
    var stageDays: ClosedRange<Date>? = nil
    /// This Week Only: set, Save stages a new session for this week only.
    var onStageNew: ((SessionAddition) -> Void)? = nil

    init(exercise: Exercise?, defaultDate: Date, favorites: [FavoriteWorkout] = [],
         onStageThisWeek: ((SessionChange) -> Void)? = nil, staged: SessionChange? = nil,
         stageDays: ClosedRange<Date>? = nil, onStageNew: ((SessionAddition) -> Void)? = nil) {
        self.exercise = exercise
        self.onStageThisWeek = onStageThisWeek
        self.onStageNew = onStageNew
        self.staged = staged
        self.stageDays = stageDays
        self.defaultDate = defaultDate
        self.favorites = favorites
        _scheduledDate = State(initialValue: defaultDate)
        let threeMonthsOut = Calendar.current.date(byAdding: .month, value: 3, to: defaultDate) ?? defaultDate
        _seriesEndDate = State(initialValue: threeMonthsOut)
    }

    /// Whether the form has enough data to save.
    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
        && (distance ?? 0) > 0
    }

    var body: some View {
        NavigationStack {
            Form {
                if isStaging {
                    if exercise == nil {
                        FavoriteMenuSection(favorites: favorites) { apply($0) }
                    }
                    Section {
                        Label("This week only. Nothing changes until you review and apply.", systemImage: "calendar.badge.clock")
                            .font(.footnote)
                            .foregroundStyle(Color.weekEdit)
                            .accessibilityIdentifier("addExercise.thisWeekNote")
                    }
                    nameAndTypeSection
                    durationSection
                    Section("Distance") {
                        HStack {
                            TextField("0.0", value: $distance, format: Double.distanceEntryFormat)
                                .keyboardType(.decimalPad)
                            Text(useMetricUnits ? "km" : "mi")
                                .foregroundStyle(.secondary)
                        }
                    }
                    if let stageDays {
                        Section("Day") {
                            DatePicker("Date", selection: $scheduledDate, in: stageDays, displayedComponents: .date)
                        }
                    }
                } else {
                if exercise == nil {
                    FavoriteMenuSection(favorites: favorites) { apply($0) }
                }
                nameAndTypeSection
                durationSection
                distanceSection
                dateSection
                if exercise == nil {
                    recurrenceSection
                }
                notesSection
                if exercise != nil {
                    saveAsFavoriteSection
                }
                }
            }
            .navigationTitle(exercise == nil ? (onStageNew != nil ? "Add This Week" : "Schedule Exercise") : "Edit Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if isStaging && exercise == nil {
                            stageNew()
                        } else if isStaging {
                            stageEdit()
                        } else if exercise?.planID != nil {
                            showPlanScopeDialog = true
                        } else if exercise?.seriesID != nil {
                            showSeriesSaveDialog = true
                        } else {
                            save()
                        }
                    }
                    .disabled(!canSave)
                }
            }
            .confirmationDialog(
                "This exercise is part of a series.",
                isPresented: $showSeriesSaveDialog,
                titleVisibility: .visible
            ) {
                Button("Save This Exercise Only") { save() }
                Button("Save This + Future") { saveThisAndFuture() }
                Button("Cancel", role: .cancel) {}
            }
            .confirmationDialog(
                "This session is part of your plan.",
                isPresented: $showPlanScopeDialog,
                titleVisibility: .visible
            ) {
                ForEach(PlanEditScope.allCases) { scope in
                    Button(scope.title) { savePlanSession(scope: scope) }
                        .accessibilityIdentifier("planScope.\(scope.rawValue)")
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Later weeks keep their own distances, scaled by the same amount.")
            }
            .onAppear { populateFields() }
            .onChange(of: type) { oldType, newType in
                if name == oldType.rawValue {
                    name = newType.rawValue
                }
                // Filling the form from an exercise, favorite or proposal
                // also changes `type`; only the athlete's own change should
                // move the toggle to the new type's default.
                if newType == populatedType {
                    populatedType = nil
                } else {
                    countsTowardTraining = TrainingInclusion.toggle(
                        countsTowardTraining, afterChangingFrom: oldType, to: newType, excluded: trainingExcludedTypes
                    )
                    isKeyWorkout = KeyWorkoutDefaults.toggle(
                        isKeyWorkout, afterChangingFrom: oldType, to: newType, keyTypes: keyWorkoutTypes
                    )
                }
            }
            .sheet(isPresented: $isSavingFavorite) {
                FavoriteWorkoutFormSheet(
                    favorite: nil,
                    initialValues: FavoriteFormValues(
                        name: name,
                        type: type,
                        durationSeconds: enteredDurationSeconds,
                        displayDistance: distance,
                        countsTowardTraining: countsTowardTraining,
                        isKeyWorkout: isKeyWorkout
                    )
                )
            }
        }
    }

    // MARK: - Form Sections

    /// Saves the plan as it stands in the form as a new favorite (edit mode).
    private var saveAsFavoriteSection: some View {
        Section {
            Button {
                isSavingFavorite = true
            } label: {
                Label("Save as Favorite", systemImage: "star")
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .accessibilityIdentifier("addExercise.saveAsFavorite")
        }
    }

    /// Exercise type picker and name field (type first, name secondary).
    private var nameAndTypeSection: some View {
        Section {
            Picker("Type", selection: $type) {
                ForEach(ExerciseType.allCases) { exerciseType in
                    Label(exerciseType.rawValue, systemImage: exerciseType.systemImage)
                        .tag(exerciseType)
                }
            }
            TextField("Exercise name", text: $name)
                .foregroundStyle(name == type.rawValue ? .secondary : .primary)
        }
    }

    /// Duration pickers for hours, minutes, seconds.
    private var durationSection: some View {
        Section("Duration") {
            DurationWheelPickers(hours: $hours, minutes: $minutes, seconds: $seconds)
        }
    }

    /// Distance input field and mileage-counting toggle.
    private var distanceSection: some View {
        Section {
            HStack {
                TextField("0.0", value: $distance, format: Double.distanceEntryFormat)
                    .keyboardType(.decimalPad)
                Text(useMetricUnits ? "km" : "mi")
                    .foregroundStyle(.secondary)
            }
            Toggle("Counts Toward Training", isOn: $countsTowardTraining)
                .accessibilityIdentifier("workoutForm.countsTowardTrainingToggle")
            Toggle(isOn: $isKeyWorkout) {
                Label("Key workout", systemImage: "bolt.fill")
            }
            .tint(.orange)
            .accessibilityIdentifier("workoutForm.keyWorkoutToggle")
            if exercise != nil {
                Toggle("Optional", isOn: $isOptional)
                    .accessibilityIdentifier("workoutForm.optionalToggle")
            }
        } header: {
            Text("Distance")
        } footer: {
            if !countsTowardTraining {
                Text("Distance is tracked but excluded from mileage totals.")
            }
        }
    }

    /// Date picker for scheduling.
    private var dateSection: some View {
        Section("Scheduled Date") {
            DatePicker("Date", selection: $scheduledDate, displayedComponents: .date)
        }
    }

    /// Recurrence controls: cadence, end date, and optional progression.
    /// Creating a recurring exercise bulk-inserts one concrete exercise per
    /// occurrence — there is no template to maintain afterward.
    private var recurrenceSection: some View {
        Section {
            Picker("Repeat", selection: $cadence) {
                ForEach(SeriesCadence.allCases) { cadence in
                    Text(cadence.displayName).tag(cadence)
                }
            }
            .accessibilityIdentifier("addExercise.cadencePicker")
            if cadence != .oneOff {
                DatePicker(
                    "End Date",
                    selection: $seriesEndDate,
                    in: scheduledDate...,
                    displayedComponents: .date
                )
                Toggle("Add Progression", isOn: $addProgression)
                if addProgression {
                    Stepper(
                        "Every \(progressionEveryN) occurrence\(progressionEveryN == 1 ? "" : "s")",
                        value: $progressionEveryN,
                        in: 1...12
                    )
                    HStack {
                        Text("Distance change")
                        Spacer()
                        TextField("0.0", value: $progressionDistanceDelta, format: Double.distanceEntryFormat)
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text(useMetricUnits ? "km" : "mi")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Duration change")
                        Spacer()
                        TextField("0", value: $progressionDurationMinutes, format: .number)
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text("min")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } footer: {
            if cadence != .oneOff {
                Text("\(plannedOccurrenceCount) exercises will be created.")
            }
        }
    }

    /// How many exercises the current recurrence settings would create.
    private var plannedOccurrenceCount: Int {
        SeriesGenerator.occurrences(for: currentSeriesSpec).count
    }

    /// Notes text field.
    private var notesSection: some View {
        Section("Notes") {
            TextField("Optional notes...", text: $notes, axis: .vertical)
                .lineLimit(3...6)
        }
    }

    // MARK: - Actions

    /// Pre-fills form fields from the exercise (edit mode) or defaults (create mode).
    private func populateFields() {
        defer { populatedType = type == .run ? nil : type }
        if let exercise {
            name = exercise.name
            type = exercise.type
            let total = exercise.durationSeconds
            hours = total / 3600
            minutes = (total % 3600) / 60
            seconds = total % 60
            // Leave the field empty (placeholder) when there is no target
            // distance rather than pre-filling a literal 0.0.
            if exercise.distanceMiles > 0 {
                distance = useMetricUnits ? exercise.distanceMiles.toDisplayDistance(metric: true) : exercise.distanceMiles
            }
            notes = exercise.notes
            scheduledDate = exercise.date
            countsTowardTraining = exercise.countsTowardTraining
            isKeyWorkout = exercise.isKeyWorkout
            isOptional = exercise.isOptional
            if let staged {
                // Start from what's already staged for this week.
                if let stagedName = staged.name { name = stagedName }
                if let stagedType = staged.type { type = stagedType }
                if let total = staged.durationSeconds {
                    hours = total / 3600
                    minutes = (total % 3600) / 60
                    seconds = total % 60
                }
                if let miles = staged.distanceMiles {
                    distance = useMetricUnits ? miles.toDisplayDistance(metric: true) : miles
                }
                if let date = staged.date { scheduledDate = date }
            }
        } else {
            name = type.rawValue
            countsTowardTraining = TrainingInclusion.counts(type, excluded: trainingExcludedTypes)
            isKeyWorkout = KeyWorkoutDefaults.isKey(type, keyTypes: keyWorkoutTypes)
            scheduledDate = defaultDate
        }
    }

    /// Fills the plan's identity and targets from a favorite, leaving the
    /// date, recurrence and notes as the athlete set them.
    private func apply(_ favorite: FavoriteWorkout) {
        let values = FavoriteFormValues(favorite, metric: useMetricUnits)
        name = values.name
        if values.type != type { populatedType = values.type }
        type = values.type
        hours = values.hours
        minutes = values.minutes
        seconds = values.seconds
        distance = values.displayDistance
        countsTowardTraining = values.countsTowardTraining
        isKeyWorkout = values.isKeyWorkout
    }

    /// Planned duration from the wheel pickers, in seconds.
    private var enteredDurationSeconds: Int {
        hours * 3600 + minutes * 60 + seconds
    }

    /// Planned distance converted from display units to internal miles.
    private var enteredDistanceMiles: Double {
        useMetricUnits ? (distance ?? 0) / 1.60934 : (distance ?? 0)
    }

    /// The series spec described by the current form fields (create mode).
    private var currentSeriesSpec: ExerciseSeriesSpec {
        var progression: SeriesProgression?
        if addProgression {
            let deltaDisplay = progressionDistanceDelta ?? 0
            progression = SeriesProgression(
                everyN: progressionEveryN,
                distanceDeltaMiles: useMetricUnits ? deltaDisplay / 1.60934 : deltaDisplay,
                durationDeltaSeconds: (progressionDurationMinutes ?? 0) * 60
            )
        }
        return ExerciseSeriesSpec(
            name: name,
            type: type,
            startDate: scheduledDate,
            cadence: cadence,
            endDate: seriesEndDate,
            baseDistanceMiles: enteredDistanceMiles,
            baseDurationSeconds: enteredDurationSeconds,
            notes: notes,
            countsTowardTraining: countsTowardTraining,
            isKeyWorkout: isKeyWorkout,
            progression: progression
        )
    }

    /// Saves the exercise: updates the existing one in edit mode, otherwise
    /// creates a single exercise or a whole series depending on cadence.
    private func save() {
        if let exercise {
            applyFields(to: exercise)
        } else if cadence == .oneOff {
            let newExercise = Exercise(
                name: name,
                type: type,
                durationSeconds: enteredDurationSeconds,
                distanceMiles: enteredDistanceMiles,
                notes: notes,
                date: scheduledDate,
                countsTowardTraining: countsTowardTraining,
                isKeyWorkout: isKeyWorkout
            )
            modelContext.insert(newExercise)
        } else {
            ExercisePlanner.createSeries(currentSeriesSpec, in: modelContext)
        }
        dismiss()
    }

    /// Saves the edited exercise, then applies the same planned-field values
    /// to every later member of its series. Date changes stay on this
    /// exercise only.
    private func saveThisAndFuture() {
        guard let exercise, let seriesID = exercise.seriesID else {
            save()
            return
        }
        // Capture the scope boundary before the date edit can move it.
        let scopeStart = exercise.date
        applyFields(to: exercise)
        ExercisePlanner.updateSeries(
            seriesID,
            scope: .from(scopeStart),
            mutations: SeriesMutations(
                name: name,
                type: type,
                notes: notes,
                countsTowardTraining: countsTowardTraining,
                isKeyWorkout: isKeyWorkout,
                distanceMiles: enteredDistanceMiles,
                durationSeconds: enteredDurationSeconds
            ),
            in: modelContext
        )
        dismiss()
    }

    /// Saves an edited plan session and carries the change to the same
    /// session in later weeks or the whole plan. Moving it to another day
    /// keeps it in the plan (it shows as moved).
    private func savePlanSession(scope: PlanEditScope) {
        guard let exercise else { return }
        let before = PlanSessionFields(exercise)
        let oldDate = exercise.date
        applyFields(to: exercise)
        if scope != .thisSession, let planID = exercise.planID {
            let all = (try? modelContext.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.planID == planID }))) ?? []
            let siblings = PlanSessionEditor.siblings(of: exercise, originalType: before.type, in: all, scope: scope)
            let after = PlanSessionFields(exercise)
            let dayDelta = PlanCalendar.days(from: oldDate, to: exercise.date)
            PlanSessionEditor.carry(from: before, to: after, dayDelta: dayDelta, siblings: siblings)
            // The plan's own snapshot learns the edit too, so weeks laid out
            // later (a steady top-up, Run It Again) keep it (#50).
            let plans = (try? modelContext.fetch(FetchDescriptor<TrainingPlan>(predicate: #Predicate { $0.id == planID }))) ?? []
            if let plan = plans.first, let week = exercise.planWeekIndex, let dayOffset = exercise.planDayOffset {
                plan.carryCardioEdit(week: week, dayOffset: dayOffset, scope: scope, before: before, after: after, dayDelta: dayDelta)
            }
        }
        dismiss()
    }

    /// Whether Save stages a This Week Only edit.
    private var isStaging: Bool { (onStageThisWeek != nil && exercise != nil) || (onStageNew != nil && exercise == nil) }

    /// Stages a new session for this week only, then closes.
    private func stageNew() {
        guard let onStageNew else { return }
        onStageNew(SessionAddition(
            name: name.trimmingCharacters(in: .whitespaces), type: type,
            distanceMiles: enteredDistanceMiles, durationSeconds: enteredDurationSeconds,
            date: scheduledDate, isKeyWorkout: isKeyWorkout, countsTowardTraining: countsTowardTraining
        ))
        dismiss()
    }

    /// Stages what differs from the session, then closes.
    private func stageEdit() {
        guard let exercise, let onStageThisWeek else { return }
        let seconds = enteredDurationSeconds
        let miles = enteredDistanceMiles
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        onStageThisWeek(SessionChange(
            exerciseID: exercise.id,
            date: Calendar.current.isDate(scheduledDate, inSameDayAs: exercise.date) ? nil : scheduledDate.startOfDay,
            name: trimmed == exercise.name ? nil : trimmed,
            type: type == exercise.type ? nil : type,
            distanceMiles: abs(miles - exercise.distanceMiles) < 0.005 ? nil : miles,
            durationSeconds: seconds == exercise.durationSeconds ? nil : seconds
        ))
        dismiss()
    }

    /// Writes the form fields onto the given exercise.
    private func applyFields(to exercise: Exercise) {
        exercise.name = name
        exercise.type = type
        exercise.durationSeconds = enteredDurationSeconds
        exercise.distanceMiles = enteredDistanceMiles
        exercise.notes = notes
        exercise.date = scheduledDate.startOfDay
        exercise.countsTowardTraining = countsTowardTraining
        exercise.isKeyWorkout = isKeyWorkout
        exercise.isOptional = isOptional
    }
}

#Preview {
    AddExerciseSheet(exercise: nil, defaultDate: Date())
        .modelContainer(ModelContainerFactory.makePreviewContainer())
}
