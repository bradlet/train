//
//  ExerciseDifficulty.swift
//  TrainCore
//
//  How demanding a library movement is to learn, in words that describe the
//  movement, never rank the athlete. Replaces Beginner / Intermediate /
//  Advanced; those legacy labels still read (older catalogs and user rows)
//  and map onto the new ones.
//

import Foundation

/// A library exercise's level. Stored as its raw `String` label (the
/// `difficulty` field on `LibraryExercise` / `UserLibraryExercise`).
public enum ExerciseDifficulty: String, CaseIterable, Identifiable {
    case foundational = "Foundational"
    case building = "Building"
    case challenging = "Challenging"

    public var id: String { rawValue }

    /// Reads any stored label: a current one, a legacy Beginner /
    /// Intermediate / Advanced, in any case. Anything unknown is treated as
    /// foundational, the welcoming default.
    /// - Parameter label: The stored difficulty label.
    public init(label: String) {
        switch label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "building", "intermediate": self = .building
        case "challenging", "advanced": self = .challenging
        default: self = .foundational
        }
    }

    /// One encouraging line for the library's detail sheet.
    public var summary: String {
        switch self {
        case .foundational: "A great place to start — simple to learn."
        case .building: "Builds on the basics with a little more coordination or load."
        case .challenging: "More technical — worth working up to with good form."
        }
    }
}
