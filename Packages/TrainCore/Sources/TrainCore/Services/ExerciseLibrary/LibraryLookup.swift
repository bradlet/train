//
//  LibraryLookup.swift
//  TrainCore
//
//  A synchronous library lookup by id across the bundled catalog and the
//  athlete's own entries, for surfaces that open one lift's form guide (#42).
//

import Foundation
import SwiftData

/// Finds one library entry by id, bundled or the athlete's own.
public enum LibraryLookup {
    /// The entry with `id`: a bundled entry, else (for a `user-` id) the
    /// athlete's `UserLibraryExercise` row; `nil` when neither exists.
    /// - Parameters:
    ///   - id: A library id (bundled slug or `user-` id).
    ///   - context: The context holding the athlete's library entries.
    public static func entry(id: String, in context: ModelContext) -> LibraryExercise? {
        if let bundled = MuscleBalance.bundledLibraryByID[id] { return bundled }
        guard id.hasPrefix(UserLibraryExercise.idPrefix) else { return nil }
        var descriptor = FetchDescriptor<UserLibraryExercise>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first?.libraryEntry
    }

    /// The library id a lift key points at: the key itself unless it names a
    /// lift outside the library (`StrengthLiftKey`'s `name:` form).
    /// - Parameter liftKey: A `StrengthLift.liftKey`.
    public static func libraryID(forLiftKey liftKey: String) -> String? {
        liftKey.hasPrefix(StrengthLiftKey.namePrefix) ? nil : liftKey
    }
}
