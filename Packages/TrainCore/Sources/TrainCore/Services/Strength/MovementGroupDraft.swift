//
//  MovementGroupDraft.swift
//  TrainCore
//
//  Movement-group editor rules (#24).
//

import Foundation

/// Pure editing rules for the group form, kept out of the view for tests.
public enum MovementGroupDraft {

    /// Whether the group can be saved: a name and at least one member.
    public static func canSave(_ group: MovementGroup) -> Bool {
        !group.name.trimmingCharacters(in: .whitespaces).isEmpty && !group.members.isEmpty
    }

    /// Library entries to offer when adding members: not already in the
    /// group, same-pattern entries first (in name order), then the rest.
    /// - Parameters:
    ///   - library: All library entries.
    ///   - group: The group being edited.
    ///   - searchText: Optional name filter.
    public static func candidates(_ library: [LibraryExercise], for group: MovementGroup, searchText: String = "") -> [LibraryExercise] {
        let existing = Set(group.members.map(\.libraryID))
        let query = searchText.trimmingCharacters(in: .whitespaces)
        var same: [LibraryExercise] = []
        var rest: [LibraryExercise] = []
        for entry in library where !existing.contains(entry.id) {
            if !query.isEmpty && !entry.name.localizedCaseInsensitiveContains(query) { continue }
            if let pattern = group.pattern, entry.pattern == pattern {
                same.append(entry)
            } else {
                rest.append(entry)
            }
        }
        let byName: (LibraryExercise, LibraryExercise) -> Bool = { $0.name < $1.name }
        return same.sorted(by: byName) + rest.sorted(by: byName)
    }

    /// Switches the rotation mode, anchoring blocks to now the first time
    /// one-member-per-block is chosen and dropping a stale override.
    public static func setRotation(_ mode: GroupRotationMode, on group: inout MovementGroup, now: Date = Date()) {
        guard group.rotationMode != mode else { return }
        group.rotationMode = mode
        if mode == .onePerBlock {
            group.blockAnchor = now
            group.heldLiftKey = nil
            group.heldBlockIndex = nil
        }
    }

    /// The delete confirmation's message: which days plan the group and that
    /// those cards become their up-next lift. `nil` when no card plans it.
    /// - Parameter cards: The cards planning the group.
    public static func deleteImpact(cards: [StrengthExercise]) -> String? {
        let days = Array(Set(cards.map(\.weekdayIndex))).sorted()
            .filter { Calendar.current.shortWeekdaySymbols.indices.contains($0) }
            .map { Calendar.current.shortWeekdaySymbols[$0] }
        guard !days.isEmpty else { return nil }
        let list = days.count == 1 ? days[0] : days.dropLast().joined(separator: ", ") + " and " + days[days.count - 1]
        return "It's planned on \(list). Those cards become the lift that's up next, and every lift keeps its history."
    }

    /// Pauses or resumes a member.
    public static func togglePaused(_ liftKey: String, in group: inout MovementGroup) {
        if group.pausedLiftKeys.contains(liftKey) {
            group.pausedLiftKeys.remove(liftKey)
        } else {
            group.pausedLiftKeys.insert(liftKey)
        }
    }

    /// A new group seeded from a single-lift card: its lift as the first
    /// member, named after the built-in for its pattern when there is one.
    /// - Parameters:
    ///   - slot: The card being turned into a group.
    ///   - entry: The card's library entry, if known.
    public static func seed(from slot: StrengthExercise, entry: LibraryExercise?) -> MovementGroup {
        let member = entry.map(GroupMember.init) ?? GroupMember(
            libraryID: slot.libraryExerciseID ?? "",
            name: slot.name,
            muscleGroup: slot.muscleGroup,
            primaryMetric: .weight
        )
        let pattern = entry?.pattern
        let builtInName = MovementGroupCatalog.bundled.first { pattern != nil && $0.pattern == pattern }?.name
        return MovementGroup(
            id: MovementGroup.userPrefix + UUID().uuidString,
            name: builtInName ?? slot.name,
            pattern: pattern,
            members: [member]
        )
    }
}
