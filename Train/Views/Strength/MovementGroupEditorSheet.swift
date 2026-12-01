//
//  MovementGroupEditorSheet.swift
//  Train
//
//  Create or edit a movement group (#24): name, members (add from the
//  library with same-pattern lifts suggested first, reorder, pause, remove),
//  and the rotation toggle (shuffle within a block / one member per block,
//  with the block length in weeks), plus Reset to Default and Delete Group.
//  Defaults are ordinary groups the athlete owns; editing one saves their
//  own copy. The caller does the writing through `MovementGroupStore`.
//

import SwiftUI

/// Form for one movement group.
struct MovementGroupEditorSheet: View {
    /// Where library entries come from, for adding members.
    var provider: any ExerciseLibraryProvider = .default
    /// The title, e.g. "New Group" or "Edit Group".
    let title: String
    /// Called with the edited group on Save.
    let onSave: (MovementGroup) -> Void
    /// Called when the athlete deletes the group; `nil` hides Delete (a new
    /// group has nothing to delete).
    var onDelete: (() -> Void)? = nil
    /// Called to restore an edited default to the shipped version; `nil`
    /// hides Reset to Default.
    var onReset: (() -> Void)? = nil
    /// What deleting does to the board, for the confirmation, e.g. "Used on
    /// Mon and Thu …". `nil` when no card plans the group.
    var deleteImpact: String? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var group: MovementGroup
    @State private var library: [LibraryExercise] = []
    @State private var isAddingMembers = false
    @State private var confirmDelete = false

    /// Creates the editor.
    /// - Parameters:
    ///   - group: The group to start from.
    ///   - title: The navigation title.
    ///   - provider: Library source for adding members.
    ///   - deleteImpact: What deleting does to the board, if anything.
    ///   - onReset: Restores an edited default; `nil` hides the button.
    ///   - onDelete: Deletes the group; `nil` hides the button.
    ///   - onSave: Called with the edited group.
    init(
        group: MovementGroup,
        title: String,
        provider: any ExerciseLibraryProvider = .default,
        deleteImpact: String? = nil,
        onReset: (() -> Void)? = nil,
        onDelete: (() -> Void)? = nil,
        onSave: @escaping (MovementGroup) -> Void
    ) {
        self._group = State(initialValue: group)
        self.title = title
        self.provider = provider
        self.deleteImpact = deleteImpact
        self.onReset = onReset
        self.onDelete = onDelete
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("e.g. Chest Press", text: $group.name)
                        .accessibilityIdentifier("groupEditor.name")
                }
                membersSection
                rotationSection
                if onReset != nil || onDelete != nil {
                    Section {
                        if let onReset {
                            Button("Reset to Default") {
                                onReset()
                                dismiss()
                            }
                            .accessibilityIdentifier("groupEditor.reset")
                        }
                        if onDelete != nil {
                            Button("Delete Group", role: .destructive) { confirmDelete = true }
                                .accessibilityIdentifier("groupEditor.delete")
                        }
                    }
                }
            }
            .confirmationDialog(
                "Delete \(group.name.isEmpty ? "this group" : group.name)?",
                isPresented: $confirmDelete,
                titleVisibility: .visible
            ) {
                Button("Delete Group", role: .destructive) {
                    onDelete?()
                    dismiss()
                }
                .accessibilityIdentifier("groupEditor.confirmDelete")
            } message: {
                Text(deleteImpact ?? "Your lifts keep their history.")
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        group.name = group.name.trimmingCharacters(in: .whitespaces)
                        onSave(group)
                        dismiss()
                    }
                    .disabled(!MovementGroupDraft.canSave(group))
                    .accessibilityIdentifier("groupEditor.save")
                }
            }
            .sheet(isPresented: $isAddingMembers) {
                addMembersSheet
            }
            .task {
                library = (try? await provider.loadExercises()) ?? []
            }
        }
    }

    // MARK: Members

    private var membersSection: some View {
        Section {
            ForEach(Array(group.members.enumerated()), id: \.element.id) { index, member in
                let paused = group.pausedLiftKeys.contains(member.liftKey)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(member.name)
                            .foregroundStyle(paused ? .secondary : .primary)
                        if paused {
                            Text("Paused — out of rotation, history kept")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button {
                        MovementGroupDraft.togglePaused(member.liftKey, in: &group)
                    } label: {
                        Image(systemName: paused ? "play.circle" : "pause.circle")
                            .font(.title3)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(paused ? "Resume \(member.name)" : "Pause \(member.name)")
                    .accessibilityIdentifier("groupEditor.pause.\(index)")
                }
            }
            .onDelete { group.members.remove(atOffsets: $0) }
            .onMove { group.members.move(fromOffsets: $0, toOffset: $1) }
            Button {
                isAddingMembers = true
            } label: {
                Label("Add Exercises", systemImage: "plus.circle")
            }
            .accessibilityIdentifier("groupEditor.addMembers")
        } header: {
            Text("Members")
        } footer: {
            Text("The least-recently-done member comes up next, so the group cycles predictably. Ties go to the higher member.")
        }
    }

    /// The library list for adding members, same-pattern lifts first.
    private var addMembersSheet: some View {
        NavigationStack {
            AddGroupMembersList(library: library, group: $group)
                .navigationTitle("Add Exercises")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { isAddingMembers = false }
                            .accessibilityIdentifier("groupEditor.doneAdding")
                    }
                }
        }
    }

    // MARK: Rotation

    private var rotationSection: some View {
        Section {
            Picker("Rotation", selection: Binding(
                get: { group.rotationMode },
                set: { MovementGroupDraft.setRotation($0, on: &group) }
            )) {
                ForEach(GroupRotationMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .accessibilityIdentifier("groupEditor.rotation")
            if group.rotationMode == .onePerBlock {
                Stepper(value: $group.blockWeeks, in: 1...12) {
                    LabeledContent("Block length", value: group.blockWeeks == 1 ? "1 week" : "\(group.blockWeeks) weeks")
                }
                .accessibilityIdentifier("groupEditor.blockWeeks")
            }
        } header: {
            Text("Rotation")
        } footer: {
            Text(group.rotationMode == .onePerBlock
                 ? "Holds one member for the whole block so it can progress, then rotates to the least-recently-done member."
                 : "Rotates every workout. The same group on two days gets a different member each day.")
        }
    }
}

/// Searchable library list that adds tapped entries to a group.
private struct AddGroupMembersList: View {
    let library: [LibraryExercise]
    @Binding var group: MovementGroup
    @State private var searchText = ""

    var body: some View {
        let candidates = MovementGroupDraft.candidates(library, for: group, searchText: searchText)
        List(candidates) { entry in
            Button {
                group.members.append(GroupMember(entry))
                if group.pattern == nil { group.pattern = entry.pattern }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.name).foregroundStyle(.primary)
                        Text(entry.pattern?.displayName ?? entry.muscleGroup.rawValue)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if group.pattern != nil && entry.pattern == group.pattern {
                        Text("Suggested")
                            .font(.caption2.bold())
                            .foregroundStyle(.tint)
                    }
                }
            }
            .accessibilityIdentifier("groupEditor.candidate.\(entry.id)")
        }
        .searchable(text: $searchText, prompt: "Search exercises")
        .overlay {
            if library.isEmpty { ProgressView() }
        }
    }
}
