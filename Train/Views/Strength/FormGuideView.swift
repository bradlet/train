//
//  FormGuideView.swift
//  Train
//
//  A library entry's step-by-step form guide (#42): numbered steps, cues
//  and common mistakes, shown from the library, lift detail, board cards,
//  the record sheet and plan pages.
//

import SwiftUI

/// One lift's form guide as a list. Push it inside an existing
/// `NavigationStack`, or present it through `FormGuideSheet`.
struct FormGuideView: View {
    let entry: LibraryExercise

    var body: some View {
        List {
            Section {
                Text(entry.details)
                LabeledContent("Equipment", value: entry.equipment)
            }
            if entry.hasGuide {
                Section("How to do it") {
                    ForEach(Array(entry.steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text("\(index + 1)")
                                .font(.subheadline.monospacedDigit().weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(minWidth: 18, alignment: .trailing)
                            Text(step)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                lines("Cues", entry.cues, systemImage: "checkmark.circle")
                lines("Common mistakes", entry.commonMistakes, systemImage: "exclamationmark.circle")
            } else {
                Section {
                    Text("No step-by-step guide for this movement yet.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(entry.name)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("formGuide")
    }

    /// A section of bulleted lines, left out when there are none. Mistakes
    /// use a neutral secondary tint, never a pressure colour.
    @ViewBuilder
    private func lines(_ title: String, _ lines: [String], systemImage: String) -> some View {
        if !lines.isEmpty {
            Section(title) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Label {
                        Text(line)
                    } icon: {
                        Image(systemName: systemImage).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

/// A "Form Guide" row that pushes the guide; shown only when the entry has one.
struct FormGuideLink: View {
    let entry: LibraryExercise?

    var body: some View {
        if let entry, entry.hasGuide {
            NavigationLink {
                FormGuideView(entry: entry)
            } label: {
                Label("Form Guide", systemImage: "text.book.closed")
            }
            .accessibilityIdentifier("formGuide.link")
        }
    }
}

/// The guide in its own navigation stack with a Done button, for surfaces
/// with no stack to push onto (card menu, plan page).
struct FormGuideSheet: View {
    let entry: LibraryExercise
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            FormGuideView(entry: entry)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}

#Preview {
    NavigationStack {
        FormGuideView(entry: LibraryExercise(
            id: "goblet-squat", name: "Goblet Squat", details: "Hold a dumbbell at the chest and squat.",
            muscleGroup: .quads, equipment: "Dumbbell", difficulty: "Foundational",
            steps: ["Hold the dumbbell at your chest", "Sit down between your heels", "Stand up tall"],
            cues: ["Elbows inside the knees"], commonMistakes: ["Heels lifting"]
        ))
    }
}
