//
//  StrengthDayLog.swift
//  TrainCore
//
//  Whole-day strength logging: a lane's rows → records (#14).
//

import Foundation
import SwiftData

/// One lift in the whole-day sheet.
public struct StrengthDayLogRow: Identifiable, Equatable {
    /// The card (`StrengthExercise.id`) the record is logged from.
    public let slotID: UUID
    /// The lift the record belongs to.
    public let liftKey: String
    /// Display name.
    public let name: String
    /// Primary muscle group, for the row's tint.
    public let muscleGroup: MuscleGroup
    /// The value being recorded, prefilled from the lift's last session.
    public var draft: StrengthRecordDraft
    /// Whether this lift is ticked as done.
    public var isDone: Bool = false
    /// The group the card plans (#24), when the row is its up-next member.
    public var groupName: String? = nil
    /// Library provenance, for creating the lift on save.
    public var libraryExerciseID: String? = nil

    /// The lift this row records.
    public var target: LiftTarget {
        LiftTarget(liftKey: liftKey, name: name, libraryExerciseID: libraryExerciseID, muscleGroup: muscleGroup, defaultMetric: draft.metric)
    }

    public var id: UUID { slotID }

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        slotID: UUID,
        liftKey: String,
        name: String,
        muscleGroup: MuscleGroup,
        draft: StrengthRecordDraft,
        isDone: Bool = false,
        groupName: String? = nil,
        libraryExerciseID: String? = nil
    ) {
        self.slotID = slotID
        self.liftKey = liftKey
        self.name = name
        self.muscleGroup = muscleGroup
        self.draft = draft
        self.isDone = isDone
        self.groupName = groupName
        self.libraryExerciseID = libraryExerciseID
    }
}

/// Pure rules for the whole-day sheet: building rows, when Save is allowed,
/// and which records Save writes.
public enum StrengthDayLog {

    /// One prefilled, unticked row per card, in the given order. A group
    /// card's row is its up-next member (#24).
    /// - Parameters:
    ///   - slots: The lane's active cards, in board order.
    ///   - context: The context to resolve lifts and records from.
    ///   - useMetricUnits: Whether values show in metric units.
    ///   - date: The day being logged.
    ///   - firstWeekday: The week start, for group rotation.
    public static func rows(
        for slots: [StrengthExercise],
        in context: ModelContext,
        useMetricUnits: Bool,
        date: Date,
        firstWeekday: Int = AppConfiguration.defaultWeekStartDay,
        planWeek: StrengthPlanWeek? = nil
    ) -> [StrengthDayLogRow] {
        let targets = StrengthSlotResolver.targets(for: slots, in: context, firstWeekday: firstWeekday)
        return slots.map { slot in
            let target = targets[slot.id] ?? LiftTarget(slot: slot)
            let metric = StrengthPrefill.resolve(for: target, in: context).metric
            let goal = target.liftKey == slot.liftKey
                ? StrengthTargets.weekTarget(for: slot, metric: metric, useMetricUnits: useMetricUnits, planWeek: planWeek)
                : nil
            let resolved = StrengthPrefill.resolve(for: target, in: context, slotTarget: goal, planned: PlannedVolume.of(slot, planWeek: planWeek),
                                                   freshBaseline: slot.awaitsBaseline)
            return StrengthDayLogRow(
                slotID: slot.id,
                liftKey: target.liftKey,
                name: target.name,
                muscleGroup: target.muscleGroup,
                draft: StrengthRecordDraft(
                    metric: resolved.metric,
                    prefill: resolved.prefill,
                    useMetricUnits: useMetricUnits,
                    date: date
                ),
                groupName: slot.isGroup ? slot.name : nil,
                libraryExerciseID: target.libraryExerciseID
            )
        }
    }

    /// The rows with every lift ticked — the sheet's *Tick all*, and how
    /// the as-planned paths open it.
    public static func allTicked(_ rows: [StrengthDayLogRow]) -> [StrengthDayLogRow] {
        rows.map { row in
            var ticked = row
            ticked.isDone = true
            return ticked
        }
    }

    /// Save needs at least one ticked row, and every ticked row valid
    /// (blank is valid: it logs "done").
    public static func canSave(_ rows: [StrengthDayLogRow], useMetricUnits: Bool) -> Bool {
        let ticked = rows.filter(\.isDone)
        return !ticked.isEmpty && ticked.allSatisfy { $0.draft.canSave(useMetricUnits: useMetricUnits) }
    }

    /// The records Save writes: one per ticked row, dated `date`, carrying
    /// its card's `slotID`. Unticked rows write nothing.
    /// - Parameters:
    ///   - rows: The sheet's rows.
    ///   - date: The day being logged.
    ///   - isLight: The sheet's "Light day": marks every record light.
    ///   - useMetricUnits: Whether values were entered in metric units.
    public static func makeRecords(_ rows: [StrengthDayLogRow], date: Date, isLight: Bool = false, useMetricUnits: Bool) -> [StrengthRecord] {
        rows.filter(\.isDone).compactMap { row in
            var draft = row.draft
            draft.date = date
            draft.isLight = isLight
            return draft.makeRecord(liftKey: row.liftKey, slotID: row.slotID, useMetricUnits: useMetricUnits)
        }
    }
}
