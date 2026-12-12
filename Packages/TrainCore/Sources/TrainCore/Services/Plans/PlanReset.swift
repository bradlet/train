//
//  PlanReset.swift
//  TrainCore
//
//  Reset to Plan Default (#51): undoes the athlete's edits to a running
//  plan and keeps their place. The plan week, its dates, nudges and
//  repeats stay; the snapshot goes back to the plan as first applied;
//  upcoming unrecorded runs are laid out again from it; swapped lifts,
//  sets × reps and the optional flag go back; one-week changes still to
//  come are cleared. Recorded work and targets stay (a lift swapped back
//  starts this week on its own last value, as Replace Lift does). It does
//  exactly what `PlanEdits.summary` lists.
//

import Foundation
import SwiftData

public enum PlanReset {

    /// Resets a plan to its default.
    /// - Parameters:
    ///   - plan: The plan.
    ///   - sessions: Every cardio session.
    ///   - cards: Every board card.
    ///   - overrides: Every one-week override.
    ///   - library: Library lifts by id.
    ///   - groups: Movement groups by id.
    ///   - useMetricUnits: Whether the athlete uses kg (target rebasing).
    ///   - context: The context to write to.
    ///   - now: Today.
    /// - Returns: `false` when there was nothing to reset.
    @discardableResult
    public static func apply(
        _ plan: TrainingPlan,
        sessions: [Exercise],
        cards: [StrengthExercise],
        overrides: [PlanWeekOverride],
        library: [String: LibraryExercise] = MuscleBalance.bundledLibraryByID,
        groups: [String: MovementGroup] = PlanApplier.bundledGroups,
        useMetricUnits: Bool = false,
        in context: ModelContext,
        now: Date = Date()
    ) -> Bool {
        guard plan.status == .active, let applied = plan.appliedPreset, let current = plan.preset,
              !PlanEdits.summary(plan: plan, sessions: sessions, cards: cards, overrides: overrides,
                                 library: library, groups: groups, now: now).isEmpty else { return false }
        let cardioChanged = current.cardio != applied.cardio
        plan.specData = try? JSONEncoder().encode(applied)

        if cardioChanged { relayCardio(plan, preset: applied, sessions: sessions, in: context, now: now) }

        PlanEdits.upcomingOverrides(of: plan, in: overrides, now: now).forEach(context.delete)
        let planWeek = StrengthPlanWeek(plan: plan, overrides: [], now: now)
            ?? StrengthPlanWeek(planID: plan.id, preset: applied, week: plan.joinedWeek, lengthWeeks: plan.lengthWeeks)
        let items = Dictionary((applied.strength?.base ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for card in PlanEdits.planCards(of: plan, in: cards) {
            guard let item = items[card.planItemID ?? ""] else { continue }
            if let replacement = PlanEdits.replacement(for: item, library: library, groups: groups) {
                PlanCardReplacer.replace(card, with: replacement, plan: plan, planWeek: planWeek, board: cards,
                                         useMetricUnits: useMetricUnits, in: context, now: now)
            }
            if let sets = item.sets, let reps = item.reps {
                card.plannedSets = sets
                card.plannedReps = reps
            }
            card.isOptional = item.optional == true
        }
        return true
    }

    /// The plan's unrecorded runs from today on: what a reset lays out again.
    public static func upcomingSessions(of plan: TrainingPlan, in sessions: [Exercise], now: Date) -> [Exercise] {
        let today = now.startOfDay
        return sessions.filter { $0.planID == plan.id && !$0.isCompleted && $0.date >= today }
    }

    // MARK: Private

    /// Lays the plan's upcoming runs out again from `preset`, on the plan's
    /// own calendar: each week where its nudges put it, a repeated week as
    /// the week it repeats, never before today, and never over a run
    /// already recorded in its place.
    private static func relayCardio(_ plan: TrainingPlan, preset: PlanPreset, sessions: [Exercise], in context: ModelContext, now: Date) {
        let today = now.startOfDay
        let mine = sessions.filter { $0.planID == plan.id }
        let recorded = mine.filter(\.isCompleted)
        let end = plan.isSteady ? (mine.compactMap(\.planWeekIndex).max() ?? -1) + 1 : plan.lengthWeeks
        upcomingSessions(of: plan, in: sessions, now: now).forEach(context.delete)

        let calendar = plan.calendar
        let from = PlanEdits.currentWeek(of: plan, now: now)
        // (proposed run, the plan week it's stored under — nil in a repeat's gap)
        var laid: [(ProposedSession, Int?)] = []
        if from < end {
            for week in from..<end {
                if let replay = calendar.replayedWeek(inSlot: week) {
                    laid += replaySessions(replay, of: plan, preset: preset, from: calendar.weekStart(week)).map { ($0, week) }
                } else {
                    laid += PlanMaterializer.sessions(preset, weeks: week..<(week + 1), rotation: plan.rotation, calendar: calendar).map { ($0, week) }
                }
            }
        }
        for shift in plan.shifts where shift.days != 0 {
            guard let replay = shift.replayWeek else { continue }
            laid += replaySessions(replay, of: plan, preset: preset, from: calendar.replayGapStart(shift)).map { ($0, nil) }
        }
        let wanted = laid.filter { proposed, week in
            proposed.date >= today && !recorded.contains {
                $0.planWeekIndex == week && $0.planDayOffset == proposed.dayOffset && $0.type == proposed.type
                    && (week != nil || $0.date.startOfDay == proposed.date.startOfDay)
            }
        }
        let inserted = PlanApplier.insert(wanted.map(\.0), plan: plan, in: context)
        for (exercise, entry) in zip(inserted, wanted) { exercise.planWeekIndex = entry.1 }
    }

    /// Week `replay`'s runs laid from `start` (as `PlanRepeat` lays them).
    private static func replaySessions(_ replay: Int, of plan: TrainingPlan, preset: PlanPreset, from start: Date) -> [ProposedSession] {
        let slot = PlanCalendar(startDate: PlanCalendar.adding(days: -7 * replay, to: start), lengthWeeks: replay + 1)
        return PlanMaterializer.sessions(preset, weeks: replay..<(replay + 1), rotation: plan.rotation, calendar: slot)
    }
}
