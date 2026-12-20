//
//  FormGuideFields.swift
//  Train
//
//  Editing a custom lift's form guide (#42): steps, cues and common
//  mistakes as lists of lines, shared by the New Exercise form and the
//  Edit Form Guide sheet. Lines are tidied with `FormGuide.normalized`
//  on save.
//

import SwiftUI
import SwiftData

/// Three form sections editing a guide's lines.
struct FormGuideFields: View {
    @Binding var steps: [String]
    @Binding var cues: [String]
    @Binding var mistakes: [String]

    var body: some View {
        lines("Steps", $steps, add: "Add Step", numbered: true, id: "steps",
              footer: "How to do it, in order: setup, the movement, and the way back. Optional.")
        lines("Cues", $cues, add: "Add Cue", numbered: false, id: "cues", footer: nil)
        lines("Common Mistakes", $mistakes, add: "Add Mistake", numbered: false, id: "mistakes", footer: nil)
    }

    /// An editable list of lines with an add button; swipe to delete,
    /// drag to reorder.
    private func lines(
        _ title: String, _ lines: Binding<[String]>, add: String, numbered: Bool, id: String, footer: String?
    ) -> some View {
        Section {
            ForEach(lines.wrappedValue.indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline) {
                    if numbered {
                        Text("\(index + 1).").foregroundStyle(.secondary).monospacedDigit()
                    }
                    TextField(title, text: Binding(
                        get: { lines.wrappedValue.indices.contains(index) ? lines.wrappedValue[index] : "" },
                        set: { if lines.wrappedValue.indices.contains(index) { lines.wrappedValue[index] = $0 } }
                    ), axis: .vertical)
                    .accessibilityIdentifier("formGuideFields.\(id).\(index)")
                }
            }
            .onDelete { lines.wrappedValue.remove(atOffsets: $0) }
            .onMove { lines.wrappedValue.move(fromOffsets: $0, toOffset: $1) }
            Button {
                lines.wrappedValue.append("")
            } label: {
                Label(add, systemImage: "plus")
            }
            .accessibilityIdentifier("formGuideFields.\(id).add")
        } header: {
            Text(title)
        } footer: {
            if let footer { Text(footer) }
        }
    }
}

/// Edits an existing custom lift's form guide.
struct EditFormGuideSheet: View {
    let exercise: UserLibraryExercise
    /// Called with the updated entry after saving.
    let onSave: (LibraryExercise) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var steps: [String]
    @State private var cues: [String]
    @State private var mistakes: [String]

    /// Creates the sheet, starting from the lift's current guide.
    init(exercise: UserLibraryExercise, onSave: @escaping (LibraryExercise) -> Void) {
        self.exercise = exercise
        self.onSave = onSave
        _steps = State(initialValue: exercise.steps)
        _cues = State(initialValue: exercise.cues)
        _mistakes = State(initialValue: exercise.commonMistakes)
    }

    var body: some View {
        NavigationStack {
            Form {
                FormGuideFields(steps: $steps, cues: $cues, mistakes: $mistakes)
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle(exercise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        UserLibraryEditor.setGuide(steps: steps, cues: cues, commonMistakes: mistakes, on: exercise)
                        try? modelContext.save()
                        onSave(exercise.libraryEntry)
                        dismiss()
                    }
                    .accessibilityIdentifier("editFormGuide.save")
                }
            }
        }
    }
}
