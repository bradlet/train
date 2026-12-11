//
//  PlanCardReplacer.swift
//  TrainCore
//
//  "Replace Lift…" on a plan card (#33): swap the movement a plan slot
//  trains without leaving the plan. The card keeps its link (`planID` +
//  `planItemID`), day, order and sets × reps, so the plan's progression,
//  phase rules and light weeks carry on. The target restarts from the new
//  lift's own records (presets never invent weights), and the plan's
//  snapshot learns the swap so "Run it again" keeps it. Records are never
//  touched: the old lift's history stays on the old lift.
//

import Foundation
import SwiftData

/// What a plan slot is switched to.
public enum PlanReplacement {
    case lift(LibraryExercise)
    case group(MovementGroup)

    /// The board's plan key (`StrengthBoardCopier.planKey`) it would have.
    public var planKey: String {
        switch self {
        case .lift(let entry): return "lift:" + StrengthLiftKey.make(libraryID: entry.id, name: entry.name)
        case .group(let group): return "group:" + group.id
        }
    }

    /// Display name.
    public var name: String {
        switch self {
        case .lift(let entry): return entry.name
        case .group(let group): return group.name
        }
    }
}

/// How a replacement went.
public enum PlanReplaceResult: Equatable {
    case replaced
    /// The card already plans it; nothing changed.
    case unchanged
    /// Another active card on the same day plans it; nothing changed.
    case alreadyInLane(day: Int, name: String)
}

public enum PlanCardReplacer {

    /// Whether a replacement is what the card already plans.
    public static func isCurrent(_ replacement: PlanReplacement, for card: StrengthExercise) -> Bool {
        replacement.planKey == StrengthBoardCopier.planKey(card)
    }

    /// Swaps a plan card's lift or group in place.
    /// - Parameters:
    ///   - card: A plan card (`planWeek.owns(card)`).
    ///   - replacement: The lift or group to plan instead.
    ///   - plan: The card's plan; its snapshot learns the swap.
    ///   - planWeek: The plan's current week, for rebasing the target.
    ///   - board: Every card on the board (the lane is found from it).
    ///   - useMetricUnits: Whether the athlete uses kg (step size).
    ///   - context: The context to write to.
    ///   - now: When the target changes.
    @discardableResult
    public static func replace(
        _ card: StrengthExercise,
        with replacement: PlanReplacement,
        plan: TrainingPlan,
        planWeek: StrengthPlanWeek,
        board: [StrengthExercise],
        useMetricUnits: Bool,
        in context: ModelContext,
        now: Date = Date()
    ) -> PlanReplaceResult {
        if isCurrent(replacement, for: card) { return .unchanged }
        let clash = board.contains { other in
            other.id != card.id && other.weekdayIndex == card.weekdayIndex && !other.isOffloaded
                && StrengthBoardCopier.planKey(other) == replacement.planKey
        }
        if clash { return .alreadyInLane(day: card.weekdayIndex, name: replacement.name) }

        // The new identity; everything plan-shaped stays.
        switch replacement {
        case .lift(let entry):
            card.name = entry.name
            card.libraryExerciseID = entry.id
            card.muscleGroup = entry.muscleGroup
            card.groupID = nil
            StrengthLiftRegistry.findOrCreate(for: card, metric: entry.primaryMetric, in: context)
        case .group(let group):
            card.name = group.name
            card.libraryExerciseID = nil
            card.muscleGroup = group.muscleGroup
            card.groupID = group.id
        }
        card.nudgeSnoozedUntil = nil

        rebaseTarget(card, planWeek: planWeek, useMetricUnits: useMetricUnits, in: context, now: now)
        clearFutureOverrideTargets(card, planWeek: planWeek, in: context)
        if let itemID = card.planItemID {
            switch replacement {
            case .lift(let entry): plan.replaceItem(id: itemID, lift: entry.id, group: nil)
            case .group(let group): plan.replaceItem(id: itemID, lift: nil, group: group.id)
            }
        }
        return .replaced
    }

    /// Sets the week-0 target so this week asks for the new lift's last
    /// value (before any light-week trim); trend-only without history or
    /// for a group.
    private static func rebaseTarget(
        _ card: StrengthExercise,
        planWeek: StrengthPlanWeek,
        useMetricUnits: Bool,
        in context: ModelContext,
        now: Date
    ) {
        if planWeek.preset.freshStart == true, !card.isGroup {
            StrengthBaseline.awaitFirstSession(card, in: context, now: now)
            return
        }
        let resolved = StrengthPrefill.resolve(for: card, in: context, ignoringLight: true)
        guard !card.isGroup, let value = resolved.prefill.value,
              planWeek.preset.strength?.base.contains(where: { $0.id == card.planItemID }) == true
        else {
            StrengthTargetEditor.setTarget(nil, on: card, metric: resolved.metric, in: context, now: now)
            return
        }
        let base = StrengthPlanWeek.baseTarget(asking: value, for: card, preset: planWeek.preset, week: planWeek.week,
                                               metric: resolved.metric, useMetricUnits: useMetricUnits)
        StrengthTargetEditor.setTarget(base, on: card, metric: resolved.metric, in: context, now: now)
    }

    /// One-week target overrides from this week on were in the old lift's
    /// units: drop them, keeping their sets, reps and skips.
    private static func clearFutureOverrideTargets(_ card: StrengthExercise, planWeek: StrengthPlanWeek, in context: ModelContext) {
        guard let itemID = card.planItemID else { return }
        let planID = planWeek.planID
        let week = planWeek.week
        let rows = (try? context.fetch(FetchDescriptor<PlanWeekOverride>(predicate: #Predicate {
            $0.planID == planID && $0.weekIndex >= week
        }))) ?? []
        for row in rows where row.itemID == itemID {
            row.target = nil
        }
    }
}

extension TrainingPlan {
    /// Points a strength item in the plan's snapshot at a different lift or
    /// group (exactly one of them), so "Run it again" lays out the swap.
    /// The bundled preset is never touched.
    /// - Parameters:
    ///   - id: The preset item id.
    ///   - lift: The library id, for a single-lift item.
    ///   - group: The movement-group id, for a group item.
    public func replaceItem(id: String, lift: String?, group: String?) {
        guard var preset, let index = preset.strength?.base.firstIndex(where: { $0.id == id }) else { return }
        preset.strength?.base[index].lift = lift
        preset.strength?.base[index].group = group
        specData = try? JSONEncoder().encode(preset)
    }
}
