//
//  ExerciseLibraryFilter.swift
//  TrainCore
//
//  Exercise library filtering and grouping: muscle-group chips + search.
//

import Foundation

/// Pure filtering/grouping helpers for the exercise library list. Kept out of
/// the view so the search + muscle-group filter math is unit-testable (same
/// pattern as `StrengthBoardPlanner`).
public enum ExerciseLibraryFilter {

    /// Whether an entry survives the current search text and group filter.
    /// - Parameters:
    ///   - entry: The library entry to test.
    ///   - searchText: Free-text search; empty matches everything. Matched
    ///     against name, muscle group, and equipment.
    ///   - group: Primary muscle group to restrict to, or `nil` for all.
    public static func matches(_ entry: LibraryExercise, searchText: String, group: MuscleGroup?) -> Bool {
        if let group, entry.muscleGroup != group { return false }
        guard !searchText.isEmpty else { return true }
        return entry.name.localizedCaseInsensitiveContains(searchText)
            || entry.muscleGroup.rawValue.localizedCaseInsensitiveContains(searchText)
            || entry.equipment.localizedCaseInsensitiveContains(searchText)
    }

    /// Filters entries and groups the survivors by primary muscle group,
    /// dropping empty groups. Groups follow `MuscleGroup.allCases` order;
    /// entries within a group are sorted by name.
    /// - Parameters:
    ///   - entries: All library entries.
    ///   - searchText: Free-text search; empty matches everything.
    ///   - group: Primary muscle group to restrict to, or `nil` for all.
    public static func grouped(
        _ entries: [LibraryExercise],
        searchText: String,
        group: MuscleGroup?
    ) -> [(group: MuscleGroup, entries: [LibraryExercise])] {
        let filtered = entries.filter { matches($0, searchText: searchText, group: group) }
        return MuscleGroup.allCases.compactMap { candidate in
            let members = filtered
                .filter { $0.muscleGroup == candidate }
                .sorted { $0.name < $1.name }
            return members.isEmpty ? nil : (candidate, members)
        }
    }

    /// The muscle groups actually represented in the library, in
    /// `MuscleGroup.allCases` order. Drives the filter chip row, so chips stay
    /// stable while the user types in the search field.
    /// - Parameter entries: All library entries.
    public static func availableGroups(_ entries: [LibraryExercise]) -> [MuscleGroup] {
        let present = Set(entries.map(\.muscleGroup))
        return MuscleGroup.allCases.filter { present.contains($0) }
    }
}
