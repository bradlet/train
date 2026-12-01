//
//  StrengthSlotResolver.swift
//  TrainCore
//
//  What a board card records (#24). A single-lift card records its own lift;
//  a group card records its group's up-next member (`GroupRotation`). Every
//  save path — the record sheet, the whole-day sheet, "Log lifts as
//  planned" — resolves a `LiftTarget` here instead of reading
//  `StrengthExercise.liftKey`, which is meaningless for a group card.
//  `MovementGroupStore` is the one write path for groups (copy-on-write).
//

import Foundation
import SwiftData

/// The lift a record is written against.
public struct LiftTarget: Equatable, Hashable {
    /// The lift key the record gets.
    public let liftKey: String
    /// The lift's display name.
    public let name: String
    /// Library provenance, for creating the lift.
    public let libraryExerciseID: String?
    /// Muscle group, for creating the lift and tinting rows.
    public let muscleGroup: MuscleGroup
    /// The metric a newly created lift gets (an existing lift keeps its own).
    public let defaultMetric: LiftMetric

    /// Creates a target.
    public init(liftKey: String, name: String, libraryExerciseID: String?, muscleGroup: MuscleGroup, defaultMetric: LiftMetric) {
        self.liftKey = liftKey
        self.name = name
        self.libraryExerciseID = libraryExerciseID
        self.muscleGroup = muscleGroup
        self.defaultMetric = defaultMetric
    }

    /// A single-lift card's own lift.
    public init(slot: StrengthExercise) {
        liftKey = slot.liftKey
        name = slot.name
        libraryExerciseID = slot.libraryExerciseID
        muscleGroup = slot.muscleGroup
        defaultMetric = .weight
    }

    /// A group member.
    public init(member: GroupMember) {
        liftKey = member.liftKey
        name = member.name
        libraryExerciseID = member.libraryID
        muscleGroup = member.muscleGroup
        defaultMetric = member.primaryMetric
    }
}

/// Resolves cards to the lifts they record, reading from a context.
public enum StrengthSlotResolver {

    /// Every group, built-in and the athlete's, by id. Deleted defaults are
    /// left out.
    /// - Parameter context: The context to read `UserMovementGroup` rows from.
    public static func groups(in context: ModelContext) -> [String: MovementGroup] {
        byID(orderedGroups(in: context))
    }

    /// Every group, built-in and the athlete's, sorted by name (deleted
    /// defaults left out) — the order lists show them in.
    /// - Parameter context: The context to read `UserMovementGroup` rows from.
    public static func orderedGroups(in context: ModelContext) -> [MovementGroup] {
        let rows = (try? context.fetch(FetchDescriptor<UserMovementGroup>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        return orderedGroups(rows: rows)
    }

    /// Every group from already-fetched rows (for views that `@Query` them),
    /// sorted by name. Duplicate rows from sync resolve to the oldest, so a
    /// tombstone applies only when the oldest row for its id carries it.
    /// - Parameter rows: The athlete's rows, oldest first.
    public static func orderedGroups(rows: [UserMovementGroup]) -> [MovementGroup] {
        var seen = Set<String>()
        var user: [MovementGroup] = []
        var deleted = Set<String>()
        for row in rows where seen.insert(row.groupID).inserted {
            if row.isTombstone { deleted.insert(row.groupID) } else { user.append(row.group) }
        }
        return MovementGroupCatalog.merged(builtIns: MovementGroupCatalog.bundled, user: user, deletedIDs: deleted)
    }

    /// Groups keyed by id.
    public static func byID(_ groups: [MovementGroup]) -> [String: MovementGroup] {
        Dictionary(groups.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// The target for each card: its own lift, or its group's assignment.
    /// A group card whose group is gone falls back to its own name.
    /// - Parameters:
    ///   - slots: The cards to resolve.
    ///   - context: The context to read groups, cards and records from.
    ///   - now: The current moment.
    ///   - firstWeekday: Calendar weekday convention (1=Sunday ... 7=Saturday).
    public static func targets(
        for slots: [StrengthExercise],
        in context: ModelContext,
        now: Date = Date(),
        firstWeekday: Int
    ) -> [UUID: LiftTarget] {
        guard slots.contains(where: \.isGroup) else {
            return Dictionary(slots.map { ($0.id, LiftTarget(slot: $0)) }, uniquingKeysWith: { first, _ in first })
        }
        let allSlots = (try? context.fetch(FetchDescriptor<StrengthExercise>())) ?? slots
        let records = (try? context.fetch(FetchDescriptor<StrengthRecord>())) ?? []
        let assignments = GroupRotation.assignments(
            slots: allSlots, groups: groups(in: context), records: records, now: now, firstWeekday: firstWeekday
        )
        var result: [UUID: LiftTarget] = [:]
        for slot in slots {
            result[slot.id] = assignments[slot.id].map { LiftTarget(member: $0.member) } ?? LiftTarget(slot: slot)
        }
        return result
    }

    /// One card's target.
    public static func target(
        for slot: StrengthExercise,
        in context: ModelContext,
        now: Date = Date(),
        firstWeekday: Int
    ) -> LiftTarget {
        targets(for: [slot], in: context, now: now, firstWeekday: firstWeekday)[slot.id] ?? LiftTarget(slot: slot)
    }
}

/// The one write path for movement groups.
public enum MovementGroupStore {

    /// Saves a group: updates the athlete's row for its id (the oldest, if
    /// sync made duplicates), or inserts one — which is how editing a
    /// built-in copies it. Cards planning the group take its name and tint.
    /// - Parameters:
    ///   - group: The edited group.
    ///   - context: The context to write to.
    public static func save(_ group: MovementGroup, in context: ModelContext) {
        let id = group.id
        let descriptor = FetchDescriptor<UserMovementGroup>(
            predicate: #Predicate { $0.groupID == id },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        if let existing = (try? context.fetch(descriptor))?.first {
            existing.update(from: group)
            existing.isTombstone = false
        } else {
            context.insert(UserMovementGroup(group))
        }
        let slots = (try? context.fetch(FetchDescriptor<StrengthExercise>(predicate: #Predicate { $0.groupID == id }))) ?? []
        for slot in slots {
            slot.name = group.name
            slot.muscleGroup = group.muscleGroup
        }
    }

    /// Saves a group and makes `slot` plan it ("Make This a Group").
    /// - Parameters:
    ///   - group: The new group.
    ///   - slot: The card that becomes a group card.
    ///   - context: The context to write to.
    public static func assign(_ group: MovementGroup, to slot: StrengthExercise, in context: ModelContext) {
        slot.groupID = group.id
        slot.libraryExerciseID = nil
        save(group, in: context)
        slot.name = group.name
        slot.muscleGroup = group.muscleGroup
    }

    /// Restores a built-in to the bundled version by deleting the athlete's
    /// copy. Does nothing for the athlete's own groups.
    public static func revert(_ groupID: String, in context: ModelContext) {
        guard groupID.hasPrefix(MovementGroup.builtInPrefix) else { return }
        let descriptor = FetchDescriptor<UserMovementGroup>(predicate: #Predicate { $0.groupID == groupID })
        for row in (try? context.fetch(descriptor)) ?? [] { context.delete(row) }
    }

    /// The board cards that plan a group.
    /// - Parameters:
    ///   - groupID: The group's id.
    ///   - context: The context to read cards from.
    public static func cardsPlanning(_ groupID: String, in context: ModelContext) -> [StrengthExercise] {
        let descriptor = FetchDescriptor<StrengthExercise>(
            predicate: #Predicate { $0.groupID == groupID },
            sortBy: [SortDescriptor(\.weekdayIndex), SortDescriptor(\.sortOrder)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Deletes a group. Every card planning it becomes a plain card for the
    /// member that was up next, keeping its plan and target; records are
    /// untouched (history belongs to the lift). The athlete's own group's
    /// rows are deleted; a default gets a tombstone so the bundled catalog
    /// doesn't bring it back.
    /// - Parameters:
    ///   - groupID: The group to delete.
    ///   - context: The context to write to.
    ///   - now: The current moment, for the up-next member.
    ///   - firstWeekday: Calendar weekday convention (1=Sunday ... 7=Saturday).
    /// - Returns: How many cards were converted.
    @discardableResult
    public static func delete(_ groupID: String, in context: ModelContext, now: Date = Date(), firstWeekday: Int) -> Int {
        let cards = cardsPlanning(groupID, in: context)
        let targets = StrengthSlotResolver.targets(for: cards, in: context, now: now, firstWeekday: firstWeekday)
        for card in cards {
            let target = targets[card.id] ?? LiftTarget(slot: card)
            card.groupID = nil
            card.libraryExerciseID = target.libraryExerciseID.flatMap { $0.isEmpty ? nil : $0 }
            card.name = target.name
            card.muscleGroup = target.muscleGroup
            StrengthLiftRegistry.findOrCreate(for: target, metric: target.defaultMetric, in: context)
        }

        let descriptor = FetchDescriptor<UserMovementGroup>(
            predicate: #Predicate { $0.groupID == groupID },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        let rows = (try? context.fetch(descriptor)) ?? []
        if groupID.hasPrefix(MovementGroup.builtInPrefix) {
            if let tombstone = rows.first {
                tombstone.isTombstone = true
                rows.dropFirst().forEach(context.delete)
            } else if let builtIn = MovementGroupCatalog.bundled.first(where: { $0.id == groupID }) {
                let tombstone = UserMovementGroup(builtIn)
                tombstone.isTombstone = true
                context.insert(tombstone)
            }
        } else {
            rows.forEach(context.delete)
        }
        return cards.count
    }

    /// Whether any default group has been deleted (so "Restore" has work).
    public static func hasDeletedDefaults(in context: ModelContext) -> Bool {
        let descriptor = FetchDescriptor<UserMovementGroup>(predicate: #Predicate { $0.isTombstone == true })
        return ((try? context.fetchCount(descriptor)) ?? 0) > 0
    }

    /// Brings back every deleted default by removing its tombstone. Edits to
    /// defaults and the athlete's own groups are left alone.
    public static func restoreDefaults(in context: ModelContext) {
        let descriptor = FetchDescriptor<UserMovementGroup>(predicate: #Predicate { $0.isTombstone == true })
        for row in (try? context.fetch(descriptor)) ?? [] { context.delete(row) }
    }
}
