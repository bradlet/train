//
//  StrengthPlanFields.swift
//  Train
//
//  The planned sets × reps editor, shared by the two flows that can set a
//  plan: adding an exercise from the library (`LibraryExerciseDetailView`)
//  and editing an existing card's plan (`EditStrengthPlanSheet`). Keeping one
//  component means the add flow always has parity with the edit flow.
//
//  `StrengthPlanDraft` holds the in-flight form state and owns the mapping
//  back onto `StrengthExercise.plannedSets` / `plannedReps`, so the mutation
//  path is unit-testable without a view (same pattern as `WorkoutEditor`).
//

import SwiftUI

// MARK: - Fields

/// Form section with the plan toggle and the sets/reps steppers. Must be used
/// inside a `Form` or `List`. A time or distance lift shows nothing: it is
/// planned by its target duration or distance, never sets × reps.
struct StrengthPlanFields: View {
    /// The draft being edited.
    @Binding var draft: StrengthPlanDraft
    /// The lift's metric; `nil` for a group card (always sets × reps).
    var metric: LiftMetric? = nil

    var body: some View {
        if metric.map(StrengthPlanDraft.usesSetsAndReps) ?? true {
            setsAndReps
        }
    }

    /// The toggle and steppers.
    private var setsAndReps: some View {
        Section {
            Toggle("Plan Sets × Reps", isOn: $draft.isPlanned)
                .accessibilityIdentifier("planFields.toggle")
            if draft.isPlanned {
                Stepper("Sets: \(draft.sets)", value: $draft.sets, in: StrengthPlanDraft.setsRange)
                    .accessibilityIdentifier("planFields.setsStepper")
                Stepper("Reps: \(draft.reps)", value: $draft.reps, in: StrengthPlanDraft.repsRange)
                    .accessibilityIdentifier("planFields.repsStepper")
            }
        } header: {
            Text("Planned Sets × Reps")
        } footer: {
            Text("A reminder of your set structure for the week. Recording a reps lift starts on it.")
        }
    }
}

#Preview {
    @Previewable @State var draft = StrengthPlanDraft()
    Form {
        StrengthPlanFields(draft: $draft)
    }
}
