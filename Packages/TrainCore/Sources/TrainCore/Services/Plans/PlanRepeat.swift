//
//  PlanRepeat.swift
//  TrainCore
//
//  Repeat a Week (#48): a progression pause. When a week went badly, the
//  athlete does it again, or goes back to last week's easier load, before
//  the plan moves on. Runs and strength both replay that week. Nothing
//  recorded changes, and Undo Last Nudge reverts it.
//
//  - A start-dated plan moves its remaining weeks (and its end) a week
//    later; the week-long gap that opens replays the chosen week.
//  - A race plan can't move its race, so next week is replaced by the
//    replay and one build week is dropped. Only a base, build or peak week
//    that isn't a light week can be given up; the taper never is.
//

import Foundation
import SwiftData

/// Which week a repeat does again.
public enum PlanRepeatChoice: String, CaseIterable, Identifiable {
    /// This week, again.
    case thisWeek
    /// Last week's (easier) load.
    case lastWeek

    public var id: String { rawValue }

    /// Dialog button title.
    public var title: String {
        switch self {
        case .thisWeek: return "Repeat This Week"
        case .lastWeek: return "Go Back to Last Week"
        }
    }
}

/// What Repeat a Week can do for a plan right now.
public struct PlanRepeatOptions: Equatable {
    /// The current plan week (0-based).
    public let week: Int
    /// The choices on offer (last week needs a week before this one).
    public let choices: [PlanRepeatChoice]
    /// Whether the repeat replaces next week (a race plan) rather than
    /// moving the rest of the plan later.
    public let replacesNextWeek: Bool

    /// The plan week a choice replays.
    public func replayWeek(for choice: PlanRepeatChoice) -> Int {
        choice == .thisWeek ? week : week - 1
    }

    /// The confirmation dialog's message, saying exactly what happens.
    public var message: String {
        replacesNextWeek
            ? "Next week becomes a repeat, so race day stays put and week \(week + 2)'s step up is skipped. Nothing you've recorded changes."
            : "Next week becomes a repeat and the rest of the plan moves a week later. Nothing you've recorded changes."
    }
}

public enum PlanRepeat {

    /// What Repeat a Week offers a plan now, or `nil` when it doesn't: a
    /// steady or attached plan, outside a plan week, in a repeat already,
    /// in the last week, or (race plans) when next week is a light, taper
    /// or race week.
    /// - Parameters:
    ///   - plan: The plan.
    ///   - now: The current moment.
    public static func options(for plan: TrainingPlan, now: Date) -> PlanRepeatOptions? {
        guard plan.status == .active, !plan.isSteady, plan.parentPlanID == nil, let preset = plan.preset else { return nil }
        let calendar = plan.calendar
        guard case .week(let week) = calendar.position(of: now), calendar.replayedWeek(inSlot: week) == nil,
              week + 1 < plan.lengthWeeks else { return nil }
        let isRace = plan.raceDate != nil
        if isRace {
            let next = week + 1
            guard calendar.replayedWeek(inSlot: next) == nil, !preset.isLightWeek(next),
                  let phase = preset.phase(forWeek: next)?.name, [.base, .build, .peak].contains(phase) else { return nil }
        }
        let choices: [PlanRepeatChoice] = week - 1 >= plan.joinedWeek ? [.thisWeek, .lastWeek] : [.thisWeek]
        return PlanRepeatOptions(week: week, choices: choices, replacesNextWeek: isRace)
    }

    /// Repeats a week: records the shift, lays the replayed week's runs into
    /// next week's dates, and lets strength prescribe that week there (via
    /// `PlanCalendar.replayedWeek`). Attached plans follow (#34).
    /// - Returns: `false` when the plan doesn't offer it now.
    @discardableResult
    public static func apply(_ choice: PlanRepeatChoice, to plan: TrainingPlan, now: Date, in context: ModelContext) -> Bool {
        guard let options = options(for: plan, now: now), options.choices.contains(choice) else { return false }
        let replay = plan.calendar.replayedWeek(inSlot: options.replayWeek(for: choice)) ?? options.replayWeek(for: choice)
        let next = options.week + 1
        for target in [plan] + PlanShifter.attached(to: plan, in: context) {
            let sessions = PlanShifter.sessions(of: target, in: context)
            if options.replacesNextWeek {
                target.shifts.append(PlanShift(fromWeek: next, days: 0, replayWeek: replay))
                for session in sessions where session.planWeekIndex == next && !session.isCompleted {
                    context.delete(session)
                }
                lay(replay, of: target, from: target.calendar.weekStart(next), asWeek: next, in: context)
            } else {
                guard PlanShifter.shift(target, fromWeek: next, byDays: 7, sessions: sessions) else { continue }
                target.shifts[target.shifts.count - 1].replayWeek = replay
                let gap = target.calendar.replayGapStart(target.shifts[target.shifts.count - 1])
                lay(replay, of: target, from: gap, asWeek: nil, in: context)
            }
        }
        return true
    }

    /// Undoes a repeat's sessions before its shift is removed: the replayed
    /// runs nobody has recorded go, and a race plan's replaced week gets its
    /// own runs back (except any already recorded in their place).
    /// - Parameters:
    ///   - shift: The repeat's shift: still the plan's last for a gap
    ///     repeat, already removed for a race plan's replaced week.
    ///   - plan: The plan.
    ///   - sessions: The plan's sessions.
    ///   - context: Where to insert restored sessions.
    static func undo(_ shift: PlanShift, of plan: TrainingPlan, sessions: [Exercise], in context: ModelContext?) {
        let context = context ?? plan.modelContext
        if shift.days == 0 {
            let week = shift.fromWeek
            let recorded = sessions.filter { $0.planWeekIndex == week && $0.isCompleted }
            for session in sessions where session.planWeekIndex == week && !session.isCompleted {
                context?.delete(session)
            }
            guard let context, let preset = plan.preset else { return }
            // The repeat's shift is already gone, so the calendar is as before it.
            let own = PlanMaterializer.sessions(preset, weeks: week..<(week + 1), rotation: plan.rotation, calendar: plan.calendar)
                .filter { proposed in !recorded.contains { $0.planDayOffset == proposed.dayOffset && $0.type == proposed.type } }
            PlanApplier.insert(own, plan: plan, in: context)
        } else {
            let start = plan.calendar.replayGapStart(shift)
            let end = PlanCalendar.adding(days: 7, to: start)
            for session in sessions where session.planWeekIndex == nil && !session.isCompleted
                && session.date >= start && session.date < end {
                context?.delete(session)
            }
        }
    }

    /// Lays week `replay`'s runs from `start`, linked to the plan. A gap
    /// replay has no plan week of its own (`asWeek` nil), so it never
    /// counts toward a week being missed and never reads as moved.
    private static func lay(_ replay: Int, of plan: TrainingPlan, from start: Date, asWeek week: Int?, in context: ModelContext) {
        guard let preset = plan.preset else { return }
        // A calendar whose week `replay` starts on `start`.
        let slot = PlanCalendar(startDate: PlanCalendar.adding(days: -7 * replay, to: start), lengthWeeks: replay + 1)
        let sessions = PlanMaterializer.sessions(preset, weeks: replay..<(replay + 1), rotation: plan.rotation, calendar: slot)
        for session in PlanApplier.insert(sessions, plan: plan, in: context) {
            session.planWeekIndex = week
        }
    }
}
