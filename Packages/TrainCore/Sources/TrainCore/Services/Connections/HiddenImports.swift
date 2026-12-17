//
//  HiddenImports.swift
//  TrainCore
//
//  The one write path for `HiddenImport` rows. When the athlete taps Import
//  (or Hide) in the Apple Health sheet, every listed workout left unticked
//  and not already in Train is hidden. Cancel hides nothing. Importing a
//  workout, from any source, unhides it (`TrainingImporter`).
//

import Foundation
import SwiftData

/// Reads and writes the list of hidden imports.
public enum HiddenImports {

    /// The hidden external IDs from one source. Rows duplicated by sync
    /// collapse into the set.
    /// - Parameters:
    ///   - context: The context to read.
    ///   - source: The source to read.
    public static func ids(in context: ModelContext, source: ConnectionID) -> Set<String> {
        let rows = (try? context.fetch(FetchDescriptor<HiddenImport>())) ?? []
        return Set(rows.filter { $0.source == source }.map(\.externalID))
    }

    /// The listed workouts that confirming will hide: not ticked, and not
    /// already in Train.
    /// - Parameters:
    ///   - listed: External IDs the athlete could see.
    ///   - selected: External IDs ticked for import.
    ///   - known: Anchors already in Train (`TrainingImporter.knownIDs`).
    public static func toHide(listed: [String], selected: Set<String>, known: Set<String>) -> Set<String> {
        Set(listed).subtracting(selected).subtracting(known)
    }

    /// Hides workouts, skipping any already hidden. Doesn't save; the
    /// caller saves once for the whole commit.
    /// - Parameters:
    ///   - externalIDs: The workouts to hide.
    ///   - source: Where they came from.
    ///   - context: The context to write to.
    ///   - now: When they were hidden.
    public static func hide(_ externalIDs: Set<String>, source: ConnectionID, in context: ModelContext, now: Date = Date()) {
        let already = ids(in: context, source: source)
        for id in externalIDs.subtracting(already).sorted() {
            context.insert(HiddenImport(externalID: id, source: source, hiddenAt: now))
        }
    }

    /// Unhides workouts: removes every row for these IDs, sync duplicates
    /// included, whatever their source. Doesn't save.
    /// - Parameters:
    ///   - externalIDs: The workouts to unhide.
    ///   - context: The context to write to.
    public static func unhide(_ externalIDs: Set<String>, in context: ModelContext) {
        guard !externalIDs.isEmpty else { return }
        let rows = (try? context.fetch(FetchDescriptor<HiddenImport>())) ?? []
        rows.filter { externalIDs.contains($0.externalID) }.forEach(context.delete)
    }
}
