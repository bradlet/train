//
//  EditStrengthPlanSheet.swift
//  Train
//
//  Small sheet for setting an exercise's planned set structure (e.g. 3 sets
//  of 8 reps). This is plan-only data the user keeps in mind through the
//  week — it never touches the recorded `StrengthWorkout` history.
//
//  The fields come from `StrengthPlanFields`, shared with the add-from-library
//  flow so both surfaces stay identical. A single-lift card also takes an
//  optional target (#20): blank keeps the lift trend-only; changes go through
//  `StrengthTargetEditor`, which logs them for the chart.
//

import SwiftUI
import SwiftData

/// Sheet for editing a `StrengthExercise`'s planned sets × reps.
struct EditStrengthPlanSheet: View {
    /// The exercise whose plan is being edited.
    let exercise: StrengthExercise
    /// This Week Only: set, Save stages this week's sets × reps and
    /// target here instead of writing anything, and nothing else is offered.
    var onStageThisWeek: ((CardPrescription) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.useMetricUnits) private var useMetricUnits
    @Environment(\.strengthPlanWeek) private var planWeek
    /// Asks whether a program card's edit is for this week or every week (#33).
    @State private var showPlanScope = false
    /// This week's computed prescription when the card belongs to a program.
    @State private var weekPrescription: PlanPrescription?

    /// The program week this card is planned by, if any.
    private var programWeek: StrengthPlanWeek? {
        guard let planWeek, planWeek.isProgram, planWeek.owns(exercise) else { return nil }
        return planWeek
    }

    /// The plan week whose prescription the sheet starts from: the program
    /// week, or, staging This Week Only, any plan week that owns the card.
    private var prescriptionWeek: StrengthPlanWeek? {
        if onStageThisWeek != nil, let planWeek, planWeek.owns(exercise), !planWeek.isHeld { return planWeek }
        return programWeek
    }

    @State private var draft: StrengthPlanDraft
    /// The target, edited with the same value editor as recording.
    @State private var targetDraft = StrengthRecordDraft(metric: .weight)
    @State private var didLoadTarget = false
    /// The lift's metric, resolved on appear; `nil` for a group card.
    @State private var metric: LiftMetric?
    /// Whether the card is optional (#44).
    @State private var isOptional: Bool

    /// Creates the sheet, seeding the draft from the existing plan (or a
    /// switched-off 3×8 when the exercise has no plan yet).
    /// - Parameter exercise: The exercise whose plan is being edited.
    init(exercise: StrengthExercise, onStageThisWeek: ((CardPrescription) -> Void)? = nil) {
        self.exercise = exercise
        self.onStageThisWeek = onStageThisWeek
        _draft = State(
            initialValue: StrengthPlanDraft(
                plannedSets: exercise.plannedSets,
                plannedReps: exercise.plannedReps
            )
        )
        _isOptional = State(initialValue: exercise.isOptional)
    }

    var body: some View {
        NavigationStack {
            Form {
                if onStageThisWeek != nil {
                    Section {
                        Label("This week only. Nothing changes until you review and apply.", systemImage: "calendar.badge.clock")
                            .font(.footnote)
                            .foregroundStyle(Color.weekEdit)
                            .accessibilityIdentifier("editPlan.thisWeekNote")
                    }
                }
                if didLoadTarget {
                    StrengthPlanFields(draft: $draft, metric: metric)
                }
                if !exercise.isGroup {
                    Section {
                        StrengthValueEditor(draft: $targetDraft, identifierPrefix: "editPlan.target")
                    } header: {
                        Text(targetHeader)
                    } footer: {
                        Text("Optional. Recording starts on it, and after two sessions at or above it you'll be offered a small step up. Leave blank to just track the trend.")
                    }
                }
                if onStageThisWeek == nil {
                Section {
                    Toggle("Optional", isOn: $isOptional)
                        .accessibilityIdentifier("editPlan.optional")
                } footer: {
                    Text("Skipping an optional lift never counts as missing your week.")
                }
                }
            }
            .onAppear {
                guard !didLoadTarget else { return }
                didLoadTarget = true
                let metric = StrengthPrefill.resolve(for: exercise, in: modelContext).metric
                self.metric = exercise.isGroup ? nil : metric
                targetDraft = StrengthRecordDraft(metric: metric)
                if let programWeek = prescriptionWeek,
                   let planned = programWeek.prescription(for: exercise, metric: metric, useMetricUnits: useMetricUnits) {
                    // A program card edits what this week asks for.
                    weekPrescription = planned
                    draft = StrengthPlanDraft(plannedSets: planned.sets, plannedReps: planned.reps)
                    if let target = planned.target {
                        targetDraft.setValue(stored: target, useMetricUnits: useMetricUnits)
                    }
                } else if let target = exercise.targetValue {
                    targetDraft.setValue(stored: target, useMetricUnits: useMetricUnits)
                }
            }
            .navigationTitle(exercise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let onStageThisWeek {
                            if let entered = enteredTarget {
                                onStageThisWeek(CardPrescription(
                                    sets: draft.plannedSets, reps: draft.plannedReps,
                                    target: exercise.isGroup ? nil : entered
                                ))
                            }
                            dismiss()
                        } else if programWeek != nil {
                            showPlanScope = true
                        } else {
                            exercise.isOptional = isOptional
                            draft.apply(to: exercise, metric: metric)
                            saveTarget()
                            dismiss()
                        }
                    }
                    .disabled(!targetDraft.canSave(useMetricUnits: useMetricUnits))
                    .accessibilityIdentifier("editPlan.save")
                }
            }
        }
        .confirmationDialog("This lift is part of your plan.", isPresented: $showPlanScope, titleVisibility: .visible) {
            Button("This Week Only") { saveThisWeekOnly() }
                .accessibilityIdentifier("editPlan.scope.week")
            Button("Every Week") { saveEveryWeek() }
                .accessibilityIdentifier("editPlan.scope.every")
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Every week keeps the plan's progression, starting from what you entered.")
        }
        .presentationDetents([.medium, .large])
    }

    /// "Target", or "Target time" / "Target distance" when that is the plan.
    private var targetHeader: String {
        switch metric {
        case .time: return "Target time"
        case .distance: return "Target distance"
        default: return "Target"
        }
    }

    /// The entered target, `nil` when blank, or `.none` when invalid.
    private var enteredTarget: Double?? {
        switch targetDraft.entry(useMetricUnits: useMetricUnits) {
        case .value(let parsed): return .some(parsed)
        case .done: return .some(nil)
        case .invalid: return .none
        }
    }

    /// Stores the edit as a one-week override of the program.
    private func saveThisWeekOnly() {
        guard let programWeek, let itemID = exercise.planItemID, let entered = enteredTarget else { return }
        exercise.isOptional = isOptional
        let planID = programWeek.planID
        let week = programWeek.week
        let existing = (try? modelContext.fetch(FetchDescriptor<PlanWeekOverride>(predicate: #Predicate {
            $0.planID == planID && $0.weekIndex == week
        })))?.first { $0.itemID == itemID }
        let override = existing ?? PlanWeekOverride(planID: planID, itemID: itemID, weekIndex: week)
        override.sets = draft.plannedSets
        override.reps = draft.plannedReps
        override.target = exercise.isGroup ? nil : entered
        if existing == nil { modelContext.insert(override) }
        dismiss()
    }

    /// Changes the program's base so this week asks for what was entered and
    /// the progression carries on from there.
    private func saveEveryWeek() {
        guard let entered = enteredTarget else { return }
        exercise.isOptional = isOptional
        draft.apply(to: exercise, metric: metric)
        if !exercise.isGroup {
            let base: Double?
            if let entered, let computed = weekPrescription?.target, let oldBase = exercise.targetValue {
                base = entered - (computed - oldBase)
            } else {
                base = entered
            }
            StrengthTargetEditor.setTarget(base, on: exercise, metric: targetDraft.metric, in: modelContext)
        }
        dismiss()
    }

    /// Writes the target (blank clears it) through the editor, which logs it.
    private func saveTarget() {
        guard !exercise.isGroup else { return }
        let value: Double?
        switch targetDraft.entry(useMetricUnits: useMetricUnits) {
        case .value(let parsed): value = parsed
        case .done: value = nil
        case .invalid: return
        }
        StrengthTargetEditor.setTarget(value, on: exercise, metric: targetDraft.metric, in: modelContext)
    }
}

#Preview {
    EditStrengthPlanSheet(
        exercise: StrengthExercise(name: "Back Squat", muscleGroup: .quads, plannedSets: 3, plannedReps: 8)
    )
    .modelContainer(ModelContainerFactory.makePreviewContainer())
}
