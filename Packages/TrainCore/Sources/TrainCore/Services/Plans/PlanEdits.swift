//
//  PlanEdits.swift
//  TrainCore
//
//  What the athlete has changed in a running plan (#51), measured against
//  the plan as first applied (`TrainingPlan.appliedPreset`): plan-wide
//  cardio edits (scoped edits, more miles), a lift swapped (Replace Lift),
//  sets × reps changed for every week, the optional flag, and one-week
//  changes still to come. The plan page badges an edited plan and offers
//  Reset to Plan Default; these lines are its confirmation, and
//  `PlanReset` does exactly what they say.
//

import Foundation

public enum PlanEdits {

    /// Plain lines describing what a reset would put back, one per change.
    /// Empty when the plan is as applied.
    /// - Parameters:
    ///   - plan: The plan.
    ///   - sessions: Every cardio session (filtered to the plan here).
    ///   - cards: Every board card (filtered to the plan here).
    ///   - overrides: Every one-week override (filtered to the plan here).
    ///   - library: Library lifts by id, for names.
    ///   - groups: Movement groups by id, for names.
    ///   - now: Today.
    public static func summary(
        plan: TrainingPlan,
        sessions: [Exercise],
        cards: [StrengthExercise],
        overrides: [PlanWeekOverride],
        library: [String: LibraryExercise] = MuscleBalance.bundledLibraryByID,
        groups: [String: MovementGroup] = PlanApplier.bundledGroups,
        now: Date = Date()
    ) -> [String] {
        guard let applied = plan.appliedPreset, let current = plan.preset else { return [] }
        var lines: [String] = []

        if current.cardio != applied.cardio {
            let upcoming = PlanReset.upcomingSessions(of: plan, in: sessions, now: now).count
            lines.append("Upcoming runs go back to the plan\u{2019}s distances, times and days (\(upcoming) session\(upcoming == 1 ? "" : "s")).")
        }

        let items = Dictionary((applied.strength?.base ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for card in planCards(of: plan, in: cards) {
            guard let item = items[card.planItemID ?? ""] else { continue }
            if let replacement = replacement(for: item, library: library, groups: groups),
               !PlanCardReplacer.isCurrent(replacement, for: card) {
                lines.append("\(card.name) goes back to \(replacement.name).")
            }
            let name = replacement(for: item, library: library, groups: groups)?.name ?? card.name
            if let sets = item.sets, let reps = item.reps, card.plannedSets != sets || card.plannedReps != reps {
                lines.append("\(name) goes back to \(sets) \u{00D7} \(reps).")
            }
            if card.isOptional != (item.optional == true) {
                lines.append(item.optional == true ? "\(name) is optional again." : "\(name) is required again.")
            }
        }

        let weeks = Set(upcomingOverrides(of: plan, in: overrides, now: now).map(\.weekIndex)).count
        if weeks > 0 {
            lines.append("One-week changes in \(weeks) upcoming week\(weeks == 1 ? "" : "s") are cleared.")
        }
        return lines
    }

    /// Whether the athlete has changed the plan since applying it.
    public static func isEdited(
        plan: TrainingPlan,
        sessions: [Exercise],
        cards: [StrengthExercise],
        overrides: [PlanWeekOverride],
        now: Date = Date()
    ) -> Bool {
        !summary(plan: plan, sessions: sessions, cards: cards, overrides: overrides, now: now).isEmpty
    }

    // MARK: Shared with PlanReset

    /// The plan's cards.
    static func planCards(of plan: TrainingPlan, in cards: [StrengthExercise]) -> [StrengthExercise] {
        cards.filter { $0.planID == plan.id && $0.planItemID != nil }
    }

    /// The lift or group an item plans, when it can be named from the
    /// library (an athlete's custom lift by name can't be swapped back).
    static func replacement(for item: PresetStrengthItem, library: [String: LibraryExercise],
                            groups: [String: MovementGroup]) -> PlanReplacement? {
        if let id = item.group, let group = groups[id] { return .group(group) }
        if let id = item.lift, let entry = library[id] { return .lift(entry) }
        return nil
    }

    /// The plan week one-week changes count from: this week (the first
    /// week the athlete joins at before the plan starts).
    static func currentWeek(of plan: TrainingPlan, now: Date) -> Int {
        plan.calendar.lastWeekReached(now: now) ?? plan.joinedWeek
    }

    /// One-week changes for this week and later.
    static func upcomingOverrides(of plan: TrainingPlan, in overrides: [PlanWeekOverride], now: Date) -> [PlanWeekOverride] {
        let week = currentWeek(of: plan, now: now)
        return overrides.filter { $0.planID == plan.id && $0.weekIndex >= week }
    }
}
