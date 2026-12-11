//
//  PlanPreferencesSheet.swift
//  Train
//
//  Shown when applying a plan whose suggested settings differ from the
//  athlete's (#46): only the differing ones, yours → the plan's. Apply with
//  them, apply without changing anything, or cancel and nothing happens.
//

import SwiftUI

struct PlanPreferencesSheet: View {
    let changes: [PlanPreferenceChange]
    let onApplyWith: () -> Void
    let onApplyWithout: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(changes) { change in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(change.title)
                            HStack(spacing: 4) {
                                Text(change.current).foregroundStyle(.secondary)
                                Image(systemName: "arrow.right").font(.caption).foregroundStyle(.secondary)
                                Text(change.suggested).bold()
                            }
                            .font(.subheadline)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("planPrefs.change")
                    }
                } header: {
                    Text("This plan works best with")
                } footer: {
                    Text("Past workouts keep their own settings. You can change these any time in Settings.")
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    Button(action: onApplyWith) {
                        Text("Apply with These Settings").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("planPrefs.applyWith")
                    Button(action: onApplyWithout) {
                        Text("Keep My Settings").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .accessibilityIdentifier("planPrefs.applyWithout")
                }
                .padding()
                .background(.bar)
            }
            .navigationTitle("Suggested Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .accessibilityIdentifier("planPrefs.cancel")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview {
    PlanPreferencesSheet(
        changes: [PlanPreferenceChange(kind: .training(.walk, counts: true), title: "Walk counts toward training", current: "No", suggested: "Yes")],
        onApplyWith: {}, onApplyWithout: {}
    )
}
