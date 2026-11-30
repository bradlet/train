//
//  EditProgressPillsSheet.swift
//  Train
//
//  Chooses the pills in Cardio → Progress's scope row: pin any family or
//  single type, reorder them, or remove them. Training and All are always
//  shown. Every change goes through `ProgressPills`.
//

import SwiftUI

/// The pill editor, opened from the ✎ pill.
struct EditProgressPillsSheet: View {
    /// The pinned pills, in order; written on every change.
    @Binding var pills: [TrainingScope]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if pills.isEmpty {
                        Text("No pills yet — pick some below.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(pills) { pill in
                        PillLabel(scope: pill)
                    }
                    .onMove { pills = ProgressPills.moved(pills, from: $0, to: $1) }
                    .onDelete { offsets in
                        pills = pills.enumerated().filter { !offsets.contains($0.offset) }.map(\.element)
                    }
                } header: {
                    Text("Shown")
                } footer: {
                    Text("Training and All are always shown first.")
                }

                ForEach(ExerciseFamily.allCases) { family in
                    Section(family.rawValue) {
                        toggleRow(.family(family), title: "All \(family.rawValue)")
                        if family.types.count > 1 {
                            ForEach(family.types) { type in
                                toggleRow(.type(type), title: type.rawValue)
                                    .padding(.leading, 16)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Progress Pills")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("progressPills.done")
                }
            }
        }
    }

    /// A checkmark row that pins or unpins one pill.
    private func toggleRow(_ scope: TrainingScope, title: String) -> some View {
        let isPinned = pills.contains(scope)
        return Button {
            pills = ProgressPills.toggled(scope, in: pills)
        } label: {
            HStack {
                Text(title).foregroundStyle(.primary)
                Spacer()
                if isPinned {
                    Image(systemName: "checkmark").foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("progressPills.toggle.\(scope.rawValue)")
        .accessibilityAddTraits(isPinned ? .isSelected : [])
    }
}

/// A pinned pill's row: its symbol and name.
private struct PillLabel: View {
    let scope: TrainingScope

    var body: some View {
        switch scope {
        case .family(let family):
            Label(family.rawValue, systemImage: family.systemImage)
                .foregroundStyle(family.types.first?.color ?? .blue)
        case .type(let type):
            Label(type.rawValue, systemImage: type.systemImage)
                .foregroundStyle(type.color)
        case .training, .all:
            Text(scope.title)
        }
    }
}

#Preview {
    EditProgressPillsSheet(pills: .constant([.family(.running), .type(.tempoRun)]))
}
