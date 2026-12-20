//
//  CustomPlanStore.swift
//  TrainCore
//
//  The one write path for the athlete's own plans (`CustomPlan`): duplicate
//  a built-in, save an edit, rename, delete, file a schedule backup, and
//  import a shared plan file.
//  Built-in presets are bundled JSON and never pass through here, which is
//  what keeps them immutable. Unit-tested.
//

import Foundation
import SwiftData

public enum CustomPlanStore {

    /// Copies a plan (built-in or custom) into a new custom plan the athlete
    /// can edit: same content, a fresh `custom-` id, "(copy)" on the name.
    /// - Parameters:
    ///   - preset: The plan to copy.
    ///   - context: The context to insert into.
    ///   - now: Creation time.
    @discardableResult
    public static func duplicate(_ preset: PlanPreset, in context: ModelContext, now: Date = Date()) -> CustomPlan {
        var copy = preset
        copy.name = "\(preset.name) (copy)"
        return insert(copy, kind: .custom, sourcePresetID: preset.isCustom ? nil : preset.id, in: context, now: now)
    }

    /// Inserts a plan as a new custom plan, giving it the row's `custom-` id.
    /// - Parameters:
    ///   - preset: The plan's content.
    ///   - kind: Custom or backup.
    ///   - sourcePresetID: The built-in it came from, if any.
    ///   - anchorDate: A backup's original first week.
    ///   - context: The context to insert into.
    ///   - now: Creation time.
    @discardableResult
    public static func insert(
        _ preset: PlanPreset,
        kind: CustomPlanKind,
        sourcePresetID: String? = nil,
        anchorDate: Date? = nil,
        in context: ModelContext,
        now: Date = Date()
    ) -> CustomPlan {
        let plan = CustomPlan(name: preset.name, kind: kind, sourcePresetID: sourcePresetID, anchorDate: anchorDate, createdAt: now)
        var stored = preset
        stored.id = plan.presetID
        plan.specData = try? JSONEncoder().encode(stored)
        context.insert(plan)
        return plan
    }

    /// Adds a plan file's plan to the athlete's plans (never applying it),
    /// along with the groups and custom lifts it needs. A group or lift the
    /// athlete already has — by id, else by name — is used as it is, and
    /// the plan is pointed at it; anything missing is created with the
    /// file's id, so re-importing never duplicates.
    /// - Parameters:
    ///   - file: A decoded plan file (`PlanFile.decode`).
    ///   - context: The context to write to.
    ///   - now: Import time.
    @discardableResult
    public static func importPlan(_ file: PlanFile, in context: ModelContext, now: Date = Date()) -> CustomPlan {
        let liftIDs = importLifts(file.customLifts, in: context)
        let groupIDs = importGroups(file.groups, liftIDs: liftIDs, in: context)
        var preset = file.plan
        if var strength = preset.strength {
            strength.base = strength.base.map { item in
                var item = item
                item.lift = item.lift.map { liftIDs[$0] ?? $0 }
                item.group = item.group.map { groupIDs[$0] ?? $0 }
                return item
            }
            preset.strength = strength
        }
        return insert(preset, kind: .custom, sourcePresetID: preset.isCustom ? nil : preset.id, in: context, now: now)
    }

    /// Finds or creates each custom lift; returns file id → local id.
    private static func importLifts(_ lifts: [LibraryExercise], in context: ModelContext) -> [String: String] {
        let existing = (try? context.fetch(FetchDescriptor<UserLibraryExercise>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        var byID = Dictionary(existing.map { ($0.id, $0.id) }, uniquingKeysWith: { first, _ in first })
        var byName = Dictionary(existing.map { (normalized($0.name), $0.id) }, uniquingKeysWith: { first, _ in first })
        var map: [String: String] = [:]
        for lift in lifts {
            if let id = byID[lift.id] ?? byName[normalized(lift.name)] {
                map[lift.id] = id
                continue
            }
            let row = UserLibraryExercise(
                name: lift.name, details: lift.details, muscleGroup: lift.muscleGroup,
                secondaryMuscleGroups: lift.secondaryMuscleGroups, equipment: lift.equipment,
                difficulty: lift.difficulty, primaryMetric: lift.primaryMetric,
                steps: lift.steps, cues: lift.cues, commonMistakes: lift.commonMistakes
            )
            // Keep the file's id so the plan (and any re-import) still matches.
            if lift.id.hasPrefix(UserLibraryExercise.idPrefix) { row.id = lift.id }
            context.insert(row)
            byID[lift.id] = row.id
            byName[normalized(lift.name)] = row.id
            map[lift.id] = row.id
        }
        return map
    }

    /// Finds or creates each group (members pointed at local lifts);
    /// returns file id → local id.
    private static func importGroups(_ groups: [PlanFileGroup], liftIDs: [String: String], in context: ModelContext) -> [String: String] {
        let existing = StrengthSlotResolver.orderedGroups(in: context)
        let byID = Set(existing.map(\.id))
        var byName = Dictionary(existing.map { (normalized($0.name), $0.id) }, uniquingKeysWith: { first, _ in first })
        var map: [String: String] = [:]
        for group in groups {
            if byID.contains(group.id) {
                map[group.id] = group.id
            } else if let id = byName[normalized(group.name)] {
                map[group.id] = id
            } else {
                var local = group
                local.members = group.members.map { member in
                    GroupMember(libraryID: liftIDs[member.libraryID] ?? member.libraryID, name: member.name,
                                muscleGroup: member.muscleGroup, primaryMetric: member.primaryMetric)
                }
                MovementGroupStore.save(local.movementGroup, in: context)
                byName[normalized(group.name)] = group.id
                map[group.id] = group.id
            }
        }
        return map
    }

    /// Case- and whitespace-insensitive name for matching.
    private static func normalized(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Saves edited content onto a custom plan, keeping its id.
    /// - Parameters:
    ///   - preset: The edited plan.
    ///   - plan: The custom plan to update.
    ///   - now: Edit time.
    public static func save(_ preset: PlanPreset, to plan: CustomPlan, now: Date = Date()) {
        var stored = preset
        stored.id = plan.presetID
        plan.name = stored.name
        plan.specData = try? JSONEncoder().encode(stored)
        plan.updatedAt = now
    }

    /// Renames a custom plan (row and snapshot). A blank name is ignored.
    /// - Parameters:
    ///   - plan: The custom plan.
    ///   - name: The new name.
    ///   - now: Edit time.
    public static func rename(_ plan: CustomPlan, to name: String, now: Date = Date()) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, var preset = plan.preset else { return }
        preset.name = trimmed
        save(preset, to: plan, now: now)
    }

    /// Deletes a custom plan. An applied copy keeps running: a
    /// `TrainingPlan` holds its own snapshot.
    public static func delete(_ plan: CustomPlan, in context: ModelContext) {
        context.delete(plan)
    }

    /// Custom plans in library order: the athlete's own first, then
    /// backups, newest first within each.
    /// - Parameter plans: The custom plan rows.
    public static func ordered(_ plans: [CustomPlan]) -> [CustomPlan] {
        plans.sorted { lhs, rhs in
            if lhs.isBackup != rhs.isBackup { return !lhs.isBackup }
            return lhs.updatedAt > rhs.updatedAt
        }
    }

    /// The custom plan carrying a preset id, if any.
    /// - Parameters:
    ///   - presetID: A `custom-` preset id.
    ///   - plans: The custom plan rows.
    public static func plan(forPresetID presetID: String, in plans: [CustomPlan]) -> CustomPlan? {
        plans.first { $0.presetID == presetID }
    }
}
