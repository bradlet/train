//
//  MovementGroupsView.swift
//  Train
//
//  The athlete's movement groups, all in one place: the defaults Train ships
//  with and their own, side by side and sorted by name — a default is just a
//  group they start with. Create, edit, reset an edited default, delete (a
//  board card planning a deleted group becomes the lift that was up next),
//  and bring deleted defaults back. Opened from the Strength board's More
//  menu. Every write goes through `MovementGroupStore`.
//

import SwiftUI
import SwiftData

/// Manage movement groups.
struct MovementGroupsView: View {
    @Query(sort: \UserMovementGroup.createdAt) private var rows: [UserMovementGroup]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.weekStartDay) private var weekStartDay
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var editing: GroupEditRequest?
    @State private var pendingDelete: MovementGroup?

    /// Every group, by name, narrowed by the search (name or member).
    private var groups: [MovementGroup] {
        let all = StrengthSlotResolver.orderedGroups(rows: rows)
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return all }
        return all.filter { group in
            group.name.localizedCaseInsensitiveContains(query)
                || group.members.contains { $0.name.localizedCaseInsensitiveContains(query) }
        }
    }

    /// Ids of defaults the athlete has edited (so Reset to Default applies).
    private var editedDefaultIDs: Set<String> {
        Set(rows.filter { !$0.isTombstone && $0.groupID.hasPrefix(MovementGroup.builtInPrefix) }.map(\.groupID))
    }

    /// Whether any default has been deleted.
    private var hasDeletedDefaults: Bool { rows.contains(where: \.isTombstone) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(groups) { group in
                        Button { edit(group) } label: { row(group) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("movementGroups.group.\(group.name)")
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    pendingDelete = group
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                    }
                } footer: {
                    Text("A group plans a movement instead of one lift, and the board rotates which exercise comes up. Put any exercises you like in a group.")
                }
                if hasDeletedDefaults && searchText.isEmpty {
                    Section {
                        Button("Restore Deleted Default Groups") {
                            MovementGroupStore.restoreDefaults(in: modelContext)
                        }
                        .accessibilityIdentifier("movementGroups.restoreDefaults")
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search groups or exercises")
            .overlay {
                if groups.isEmpty {
                    ContentUnavailableView(
                        searchText.isEmpty ? "No Groups" : "No Matches",
                        systemImage: "arrow.triangle.2.circlepath",
                        description: Text(searchText.isEmpty ? "Tap + to make a group." : "No group matches the search.")
                    )
                }
            }
            .navigationTitle("Movement Groups")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("movementGroups.done")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        editing = GroupEditRequest(
                            group: MovementGroup(id: MovementGroup.userPrefix + UUID().uuidString, name: "", members: []),
                            title: "New Group"
                        )
                    } label: {
                        Label("New Group", systemImage: "plus")
                    }
                    .accessibilityIdentifier("movementGroups.new")
                }
            }
            .sheet(item: $editing) { request in
                editor(for: request)
            }
            .confirmationDialog(
                "Delete \(pendingDelete?.name ?? "group")?",
                isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                titleVisibility: .visible,
                presenting: pendingDelete
            ) { group in
                Button("Delete Group", role: .destructive) { delete(group.id) }
                    .accessibilityIdentifier("movementGroups.confirmDelete")
            } message: { group in
                Text(impact(of: group.id) ?? "Your lifts keep their history.")
            }
        }
    }

    // MARK: Rows

    private func row(_ group: MovementGroup) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(group.name).font(.subheadline.bold())
            Text(group.members.map(\.name).joined(separator: ", "))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    // MARK: Editing

    private func edit(_ group: MovementGroup) {
        editing = GroupEditRequest(group: group, title: "Edit Group")
    }

    /// The editor for a request: Delete for an existing group, Reset for an
    /// edited default.
    private func editor(for request: GroupEditRequest) -> some View {
        let id = request.group.id
        let exists = rows.contains { $0.groupID == id && !$0.isTombstone }
            || MovementGroupCatalog.bundled.contains { $0.id == id }
        return MovementGroupEditorSheet(
            group: request.group,
            title: request.title,
            provider: .withUserLibrary(container: modelContext.container),
            deleteImpact: impact(of: id),
            onReset: editedDefaultIDs.contains(id) ? { MovementGroupStore.revert(id, in: modelContext) } : nil,
            onDelete: exists ? { delete(id) } : nil
        ) { edited in
            MovementGroupStore.save(edited, in: modelContext)
        }
    }

    private func impact(of groupID: String) -> String? {
        MovementGroupDraft.deleteImpact(cards: MovementGroupStore.cardsPlanning(groupID, in: modelContext))
    }

    private func delete(_ groupID: String) {
        withAnimation {
            MovementGroupStore.delete(groupID, in: modelContext, firstWeekday: weekStartDay)
        }
        pendingDelete = nil
    }
}

#Preview {
    MovementGroupsView()
        .modelContainer(ModelContainerFactory.makePreviewContainer())
}
