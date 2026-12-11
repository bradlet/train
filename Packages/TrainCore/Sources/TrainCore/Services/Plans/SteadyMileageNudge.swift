//
//  SteadyMileageNudge.swift
//  TrainCore
//
//  A steady plan repeats one week forever, so its runs never grow on their
//  own (#49). Once the athlete has run every planned mile for three weeks,
//  the plan offers a little more: +5 % or +10 % on the runs they pick,
//  shown as a before → after diff and applied only when they confirm.
//  Plans nudge, never change, and nothing nudges an athlete who is short.
//

import Foundation

/// One run slot of a steady plan's week: its preset day and type.
public struct MileageNudgeSlot: Hashable {
    /// Day in the preset (before rotation).
    public let day: Int
    /// `ExerciseType` raw value.
    public let type: String

    /// Memberwise.
    public init(day: Int, type: String) {
        self.day = day
        self.type = type
    }
}

/// One run in the proposed diff.
public struct MileageNudgeLine: Identifiable, Equatable {
    public var id: MileageNudgeSlot { slot }
    public let slot: MileageNudgeSlot
    /// Day in the athlete's week (0 = their week start).
    public let dayOffset: Int
    public let name: String
    public let beforeMiles: Double
    /// Equal to `beforeMiles` when the run is left out.
    public let afterMiles: Double
    public let isIncluded: Bool
}

/// The proposed change to a steady plan's week.
public struct MileageNudgeProposal: Equatable {
    /// The week's distance runs, in day order.
    public let lines: [MileageNudgeLine]

    /// The week's planned miles before the nudge.
    public var beforeMiles: Double { lines.reduce(0) { $0 + $1.beforeMiles } }
    /// The week's planned miles after it.
    public var afterMiles: Double { lines.reduce(0) { $0 + $1.afterMiles } }
    /// Whether confirming would change anything.
    public var changesAnything: Bool { lines.contains(where: \.isIncluded) }
}

public enum SteadyMileageNudge {

    /// Full weeks of every planned mile done before the nudge is offered.
    public static let weeksAtPlan = 3
    /// How long Not Yet (or accepting) keeps it quiet.
    public static let quietDays = 21
    /// The growth choices, in percent.
    public static let percents = [5, 10]

    /// Whether to offer a steady plan more miles now: it's running, not
    /// snoozed, and each of the last three full weeks had every planned
    /// run recorded at or past plan.
    /// - Parameters:
    ///   - plan: The plan.
    ///   - sessions: Cardio sessions (any; the plan's are picked out).
    ///   - now: The current date.
    public static func isOffered(_ plan: TrainingPlan, sessions: [Exercise], now: Date) -> Bool {
        guard plan.isSteady, plan.status == .active,
              let preset = plan.preset, preset.cardio?.weeks.isEmpty == false,
              (plan.mileageNudgeSnoozedUntil ?? .distantPast) <= now,
              let week = plan.calendar.weekIndex(containing: now), week >= weeksAtPlan else { return false }
        let runs = sessions.filter { $0.planID == plan.id && $0.distanceMiles > 0 }
        for past in (week - weeksAtPlan)..<week {
            let planned = runs.filter { $0.planWeekIndex == past }
            guard !planned.isEmpty else { return false }
            let allDone = planned.allSatisfy { session in
                let done = PlanPerformance.classify(completedMiles: session.workout?.distanceMiles, plannedMiles: session.distanceMiles)
                return done == .atPlan || done == .abovePlan
            }
            guard allDone else { return false }
        }
        return true
    }

    /// How much one run grows: `percent` of it in the athlete's unit,
    /// rounded to the nearest half unit, and never less than half a unit.
    /// - Parameters:
    ///   - miles: The run's planned distance, in miles.
    ///   - percent: 5 or 10.
    ///   - metric: Whether the athlete reads kilometres.
    /// - Returns: The increase, in miles.
    public static func step(forMiles miles: Double, percent: Int, metric: Bool) -> Double {
        let milesPerUnit = metric ? 1 / 1.609344 : 1
        let units = miles / milesPerUnit * Double(percent) / 100
        return max(0.5, (units / 0.5).rounded() * 0.5) * milesPerUnit
    }

    /// The proposed diff for the plan's next week.
    /// - Parameters:
    ///   - plan: A steady plan.
    ///   - percent: 5 or 10.
    ///   - excluded: Runs the athlete left out.
    ///   - now: The current date (the diff shows the week after it).
    ///   - metric: Whether the athlete reads kilometres.
    public static func proposal(_ plan: TrainingPlan, percent: Int, excluded: Set<MileageNudgeSlot>,
                                now: Date, metric: Bool) -> MileageNudgeProposal {
        guard let preset = plan.preset else { return MileageNudgeProposal(lines: []) }
        let next = (plan.calendar.weekIndex(containing: now) ?? 0) + 1
        let lines = preset.cardioSessions(forWeek: next).compactMap { session -> MileageNudgeLine? in
            guard let distance = session.distance, distance > 0 else { return nil }
            let slot = MileageNudgeSlot(day: session.day, type: session.type)
            let before = distance * preset.milesPerUnit
            let included = !excluded.contains(slot)
            return MileageNudgeLine(
                slot: slot,
                dayOffset: mod7(session.day + plan.rotation),
                name: session.name ?? session.type,
                beforeMiles: before,
                afterMiles: included ? before + step(forMiles: before, percent: percent, metric: metric) : before,
                isIncluded: included
            )
        }
        return MileageNudgeProposal(lines: lines.sorted { $0.dayOffset < $1.dayOffset })
    }

    /// Grows the chosen runs: in the plan's snapshot (so every week topped
    /// up later has them) and in every unrecorded run already laid out
    /// after this week. Each run grows by its own rounded step. Then the
    /// nudge stays quiet for three weeks.
    /// - Parameters:
    ///   - plan: A steady plan.
    ///   - percent: 5 or 10.
    ///   - excluded: Runs the athlete left out.
    ///   - sessions: Cardio sessions (any; the plan's are picked out).
    ///   - now: The current date.
    ///   - metric: Whether the athlete reads kilometres.
    public static func accept(_ plan: TrainingPlan, percent: Int, excluded: Set<MileageNudgeSlot>,
                              sessions: [Exercise], now: Date, metric: Bool) {
        guard var preset = plan.preset, let weeks = preset.cardio?.weeks else { return }
        for w in weeks.indices {
            for s in weeks[w].sessions.indices {
                let session = weeks[w].sessions[s]
                guard let distance = session.distance, distance > 0,
                      !excluded.contains(MileageNudgeSlot(day: session.day, type: session.type)) else { continue }
                let miles = distance * preset.milesPerUnit
                let grown = (miles + step(forMiles: miles, percent: percent, metric: metric)) / preset.milesPerUnit
                preset.cardio!.weeks[w].sessions[s].distance = (grown * 100).rounded() / 100
            }
        }
        plan.specData = try? JSONEncoder().encode(preset)

        let thisWeek = plan.calendar.weekIndex(containing: now) ?? 0
        for session in sessions where session.planID == plan.id && !session.isCompleted && session.distanceMiles > 0 {
            guard let week = session.planWeekIndex, week > thisWeek, let dayOffset = session.planDayOffset,
                  !excluded.contains(MileageNudgeSlot(day: mod7(dayOffset - plan.rotation), type: session.type.rawValue)) else { continue }
            session.distanceMiles += step(forMiles: session.distanceMiles, percent: percent, metric: metric)
        }
        snooze(plan, now: now)
    }

    /// Keeps the nudge quiet for three weeks (Not Yet).
    public static func snooze(_ plan: TrainingPlan, now: Date) {
        plan.mileageNudgeSnoozedUntil = PlanCalendar.adding(days: quietDays, to: now)
    }

    private static func mod7(_ value: Int) -> Int { ((value % 7) + 7) % 7 }
}
