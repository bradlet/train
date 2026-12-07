//
//  ShareScheduleSheet.swift
//  Train
//
//  "Share My Schedule…": pick the tracks and the weeks, save that stretch
//  of the athlete's schedule as one of their own plans
//  (`ScheduleSnapshot.save`, which removes nothing), then share it as a
//  `.trainplan` file — with another athlete, or with an agent to tune.
//

import SwiftUI
import SwiftData

struct ShareScheduleSheet: View {
    /// Called with the saved plan when the athlete is done.
    let onSaved: (CustomPlan) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.weekStartDay) private var weekStartDay

    @State private var includeCardio = true
    @State private var includeStrength = true
    @State private var startDate = Date()
    @State private var weeks = 4
    @State private var saved: CustomPlan?
    @State private var nothingToSave = false

    private var disciplines: Set<PlanDiscipline> {
        var set: Set<PlanDiscipline> = []
        if includeCardio { set.insert(.cardio) }
        if includeStrength { set.insert(.strength) }
        return set
    }

    var body: some View {
        NavigationStack {
            Form {
                if let saved, let preset = saved.preset {
                    savedSection(saved, preset: preset)
                } else {
                    choices
                }
            }
            .navigationTitle("Share My Schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let saved {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") {
                            dismiss()
                            onSaved(saved)
                        }
                        .accessibilityIdentifier("plans.shareSchedule.done")
                    }
                } else {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { save() }
                            .disabled(disciplines.isEmpty)
                            .accessibilityIdentifier("plans.shareSchedule.save")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var choices: some View {
        Section {
            Toggle("Cardio sessions", isOn: $includeCardio)
                .accessibilityIdentifier("plans.shareSchedule.cardio")
            Toggle("Strength board", isOn: $includeStrength)
                .accessibilityIdentifier("plans.shareSchedule.strength")
        } footer: {
            Text("Recorded workouts and lift history are never included.")
        }
        if includeCardio {
            Section {
                DatePicker("Starting week of", selection: $startDate, displayedComponents: .date)
                Stepper("\(weeks) week\(weeks == 1 ? "" : "s")", value: $weeks, in: 1...26)
                    .accessibilityIdentifier("plans.shareSchedule.weeks")
            } footer: {
                Text("The strength board is a weekly template, so it's shared as one week.")
            }
        }
        if nothingToSave {
            Section {
                Text("Nothing is scheduled there yet.")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("plans.shareSchedule.empty")
            }
        }
    }

    private func savedSection(_ plan: CustomPlan, preset: PlanPreset) -> some View {
        Section {
            Label("Saved as \u{201C}\(plan.name)\u{201D} in My Plans.", systemImage: "checkmark.circle")
                .accessibilityIdentifier("plans.shareSchedule.saved")
            ShareLink(item: SharedPlanFile(file: PlanFile.make(preset, in: modelContext)),
                      preview: SharePreview(preset.name)) {
                Label("Share Plan File", systemImage: "square.and.arrow.up")
            }
            .accessibilityIdentifier("plans.shareSchedule.share")
        } footer: {
            Text("Anyone with the file can add it to their own plans. It includes session names and notes.")
        }
    }

    private func save() {
        nothingToSave = false
        guard let plan = ScheduleSnapshot.save(
            disciplines: disciplines, spanStart: startDate, weeks: includeCardio ? weeks : 1,
            firstWeekday: weekStartDay, in: modelContext
        ) else {
            nothingToSave = true
            return
        }
        saved = plan
    }
}
