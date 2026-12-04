//
//  PlanProgress.swift
//  TrainCore
//
//  The pure rules behind a running plan's surfaces (#33): the "Week 3 of 8
//  · Build" header and its phase timeline, the nudge menu, the missed-week
//  banner, edit scope for a plan session, and the end-of-plan transitions.
//

import Foundation
import SwiftData

// MARK: - Header

/// One stretch of the phase timeline.
public struct PlanTimelineSegment: Equatable {
    public let phase: PlanPhaseName
    /// 0-based plan weeks in this segment.
    public let weeks: Range<Int>

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        phase: PlanPhaseName,
        weeks: Range<Int>
    ) {
        self.phase = phase
        self.weeks = weeks
    }
}

/// What a plan's header shows and offers.
public struct PlanHeaderState: Equatable {
    public let title: String
    public let detail: String
    public let position: PlanWeekPosition
    /// The current plan week, if inside one.
    public let currentWeek: Int?
    public let lengthWeeks: Int
    public let segments: [PlanTimelineSegment]
    /// The first plan week a nudge moves (the current or next week).
    public let nudgeFromWeek: Int
    public let canNudgeEarlier: Bool
    public let canUndoNudge: Bool
    /// Whether the plan is past its last week (or in it): offer "What next?".
    public let offersWhatNext: Bool

    /// Builds the header for a plan.
    /// - Parameters:
    ///   - name: The plan's name.
    ///   - preset: The applied preset, if any.
    ///   - calendar: The plan's calendar.
    ///   - now: The current moment.
    public init(name: String, preset: PlanPreset?, calendar: PlanCalendar, now: Date) {
        title = name
        lengthWeeks = calendar.lengthWeeks
        position = calendar.position(of: now)
        segments = Self.segments(preset: preset, lengthWeeks: calendar.lengthWeeks)
        let next = Self.nextWeek(calendar: calendar, now: now)
        switch position {
        case .week(let week):
            currentWeek = week
            nudgeFromWeek = week
            if calendar.isSteady {
                detail = "Steady plan"
            } else {
                let phase = preset?.phase(forWeek: week).map { " · \($0.name.displayName)" } ?? ""
                let light = preset?.isLightWeek(week) == true ? " · Light week" : ""
                detail = "Week \(week + 1) of \(calendar.lengthWeeks)\(phase)\(light)"
            }
        case .before:
            currentWeek = nil
            nudgeFromWeek = 0
            detail = "Starts \(Self.dayFormatter.string(from: calendar.weekStart(0)))"
        case .gap:
            currentWeek = nil
            nudgeFromWeek = next
            detail = "Resumes \(Self.dayFormatter.string(from: calendar.weekStart(next)))"
        case .after:
            currentWeek = nil
            nudgeFromWeek = max(0, calendar.lengthWeeks - 1)
            detail = "Finished"
        }
        canNudgeEarlier = position != .after && calendar.canShift(fromWeek: nudgeFromWeek, byDays: -7)
        canUndoNudge = !calendar.shifts.isEmpty
        offersWhatNext = !calendar.isSteady && (position == .after || currentWeek == calendar.lengthWeeks - 1)
    }

    /// Contiguous phase stretches over the plan's weeks.
    public static func segments(preset: PlanPreset?, lengthWeeks: Int) -> [PlanTimelineSegment] {
        guard let preset, lengthWeeks > 0 else { return [] }
        return preset.phases.map { PlanTimelineSegment(phase: $0.name, weeks: ($0.from - 1)..<$0.to) }
    }

    /// The first plan week starting after `now` (for a gap).
    public static func nextWeek(calendar: PlanCalendar, now: Date) -> Int {
        let limit = calendar.isSteady ? PlanCalendar.steadySearchLimit : calendar.lengthWeeks
        return (0..<max(1, limit)).first { calendar.weekStart($0) > now.startOfDay } ?? max(0, limit - 1)
    }

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEE MMM d")
        return f
    }()
}

// MARK: - Missed weeks

/// A plan week that went mostly undone.
public struct MissedPlanWeek: Equatable {
    public let planID: UUID
    /// 0-based plan week.
    public let week: Int
    public let planned: Int
    public let done: Int

    /// The dismissal token for this week's banner.
    public var token: String { "\(planID.uuidString)#\(week)" }

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        planID: UUID,
        week: Int,
        planned: Int,
        done: Int
    ) {
        self.planID = planID
        self.week = week
        self.planned = planned
        self.done = done
    }
}

/// What the missed-week banner offers.
public enum MissedWeekChoice: Equatable, CaseIterable {
    /// Shift the rest of the plan a week later and do the week again.
    case repeatWeek
    /// Keep the dates.
    case carryOn
    /// Make this week light.
    case makeLight
}

public enum MissedWeekDetector {

    /// Share of a week's planned work below which it counts as missed.
    public static let threshold = 0.5

    /// The plan week just finished, if `now` is in the week right after it
    /// (or in a nudge gap following it).
    public static func previousWeek(calendar: PlanCalendar, now: Date) -> Int? {
        let last = calendar.isSteady ? PlanCalendar.steadySearchLimit : calendar.lengthWeeks
        let ended = (0..<last).last { PlanCalendar.adding(days: 7, to: calendar.weekStart($0)) <= now.startOfDay }
        guard let ended else { return nil }
        // Only the week that ended most recently, and only for a week.
        let endedOn = PlanCalendar.adding(days: 7, to: calendar.weekStart(ended))
        return PlanCalendar.days(from: endedOn, to: now) < 7 ? ended : nil
    }

    /// The previous plan week, when less than half its planned work was done.
    /// - Parameters:
    ///   - plan: The plan's id and calendar.
    ///   - preset: The applied preset, for strength cards resting that week.
    ///   - sessions: The plan's cardio sessions.
    ///   - cards: The plan's board cards.
    ///   - records: Strength records (any).
    ///   - firstWeek: The week the athlete joined at (`TrainingPlan.joinedWeek`);
    ///     weeks before it were skipped, never missed.
    ///   - now: The current moment.
    public static func check(
        planID: UUID,
        calendar: PlanCalendar,
        preset: PlanPreset?,
        sessions: [Exercise],
        cards: [StrengthExercise],
        records: [StrengthRecord],
        firstWeek: Int = 0,
        now: Date
    ) -> MissedPlanWeek? {
        guard let week = previousWeek(calendar: calendar, now: now), week >= firstWeek else { return nil }
        let weekSessions = sessions.filter { $0.planID == planID && $0.planWeekIndex == week }
        var planned = weekSessions.count
        var done = weekSessions.filter(\.isCompleted).count
        if let preset {
            let planCards = cards.filter { $0.planID == planID }
            let context = StrengthPlanWeek(planID: planID, preset: preset, week: week, lengthWeeks: calendar.lengthWeeks)
            let active = planCards.filter { context.prescription(for: $0, metric: .weight, lowerBody: false, useMetricUnits: false)?.skipped != true }
            let logged = Set(records.filter { $0.planID == planID && $0.planWeekIndex == week }.compactMap(\.slotID))
            planned += active.count
            done += active.filter { logged.contains($0.id) }.count
        }
        guard planned > 0, Double(done) / Double(planned) < threshold else { return nil }
        return MissedPlanWeek(planID: planID, week: week, planned: planned, done: done)
    }

    /// The banner's choices, default first: a race plan keeps its dates; a
    /// start-anchored plan repeats the week.
    public static func choices(raceAnchored: Bool) -> [MissedWeekChoice] {
        raceAnchored ? [.carryOn, .repeatWeek, .makeLight] : [.repeatWeek, .carryOn, .makeLight]
    }

    /// Whether a banner was dismissed (tokens joined by newlines).
    public static func isDismissed(_ missed: MissedPlanWeek, in raw: String) -> Bool {
        raw.split(separator: "\n").contains { $0 == missed.token }
    }

    /// Adds a dismissal, keeping the last 20.
    public static func dismiss(_ missed: MissedPlanWeek, in raw: String) -> String {
        (raw.split(separator: "\n").map(String.init).suffix(19) + [missed.token]).joined(separator: "\n")
    }
}

// MARK: - Edit scope

/// How far an edit to one plan session reaches.
public enum PlanEditScope: String, CaseIterable, Identifiable {
    case thisSession
    case thisAndLater
    case wholePlan

    public var id: String { rawValue }

    /// Dialog button title.
    public var title: String {
        switch self {
        case .thisSession: return "This Session Only"
        case .thisAndLater: return "This + Later Weeks"
        case .wholePlan: return "Whole Plan"
        }
    }
}

/// The planned fields of a session, before or after an edit.
public struct PlanSessionFields: Equatable {
    public var name: String
    public var type: ExerciseType
    public var distanceMiles: Double
    public var durationSeconds: Int
    public var notes: String
    public var isKeyWorkout: Bool
    public var countsTowardTraining: Bool

    /// The fields of an exercise.
    public init(_ exercise: Exercise) {
        name = exercise.name
        type = exercise.type
        distanceMiles = exercise.distanceMiles
        durationSeconds = exercise.durationSeconds
        notes = exercise.notes
        isKeyWorkout = exercise.isKeyWorkout
        countsTowardTraining = exercise.countsTowardTraining
    }

    /// Memberwise.
    public init(name: String, type: ExerciseType, distanceMiles: Double, durationSeconds: Int, notes: String, isKeyWorkout: Bool, countsTowardTraining: Bool) {
        self.name = name
        self.type = type
        self.distanceMiles = distanceMiles
        self.durationSeconds = durationSeconds
        self.notes = notes
        self.isKeyWorkout = isKeyWorkout
        self.countsTowardTraining = countsTowardTraining
    }
}

public enum PlanSessionEditor {

    /// The plan's other unrecorded sessions an edit reaches: the same
    /// slot (plan day and type) in later weeks, or in every week.
    /// - Parameters:
    ///   - session: The edited session (its plan fields as before the edit).
    ///   - originalType: Its type before the edit.
    ///   - sessions: The plan's sessions.
    ///   - scope: The chosen scope.
    public static func siblings(of session: Exercise, originalType: ExerciseType, in sessions: [Exercise], scope: PlanEditScope) -> [Exercise] {
        guard scope != .thisSession, let planID = session.planID, let week = session.planWeekIndex else { return [] }
        return sessions.filter {
            $0.id != session.id && $0.planID == planID && !$0.isCompleted
                && $0.planDayOffset == session.planDayOffset && $0.type == originalType
                && (scope == .wholePlan || ($0.planWeekIndex ?? -1) > week)
        }
    }

    /// Carries an edit to siblings: only the fields that changed, with
    /// distance and duration scaled by the same ratio (so a progression
    /// keeps its shape) and a day move applied as the same delta.
    /// - Parameters:
    ///   - before: The edited session's fields before the edit.
    ///   - after: Its fields after.
    ///   - dayDelta: Days the edited session moved.
    ///   - siblings: The sessions to carry it to.
    public static func carry(from before: PlanSessionFields, to after: PlanSessionFields, dayDelta: Int, siblings: [Exercise]) {
        for sibling in siblings {
            if after.name != before.name { sibling.name = after.name }
            if after.type != before.type { sibling.type = after.type }
            if after.notes != before.notes { sibling.notes = after.notes }
            if after.isKeyWorkout != before.isKeyWorkout { sibling.isKeyWorkout = after.isKeyWorkout }
            if after.countsTowardTraining != before.countsTowardTraining { sibling.countsTowardTraining = after.countsTowardTraining }
            if after.distanceMiles != before.distanceMiles {
                sibling.distanceMiles = before.distanceMiles > 0
                    ? sibling.distanceMiles * after.distanceMiles / before.distanceMiles
                    : after.distanceMiles
            }
            if after.durationSeconds != before.durationSeconds {
                sibling.durationSeconds = before.durationSeconds > 0
                    ? Int((Double(sibling.durationSeconds) * Double(after.durationSeconds) / Double(before.durationSeconds)).rounded())
                    : after.durationSeconds
            }
            if dayDelta != 0 {
                sibling.date = PlanCalendar.adding(days: dayDelta, to: sibling.date)
            }
        }
    }
}

// MARK: - Transitions

public enum PlanTransitions {

    /// Writes a strength plan's computed week into its cards — targets,
    /// sets and reps — so leaving the plan never jumps backwards. Light
    /// weeks are skipped back to the most recent full week.
    /// - Parameters:
    ///   - cards: The plan's cards.
    ///   - preset: The applied preset.
    ///   - planID: The plan.
    ///   - week: The week to freeze at.
    ///   - lengthWeeks: The plan's length.
    ///   - metric: Each card's lift metric.
    ///   - useMetricUnits: Whether the athlete uses kg.
    ///   - context: For the target changelog.
    public static func freeze(
        _ cards: [StrengthExercise],
        preset: PlanPreset,
        planID: UUID,
        atWeek week: Int,
        lengthWeeks: Int,
        metric: (StrengthExercise) -> LiftMetric,
        useMetricUnits: Bool,
        in context: ModelContext
    ) {
        let fullWeek = (0...max(0, week)).last { w in
            !preset.isLightWeek(w) && preset.strengthRule(for: preset.phase(forWeek: w)?.name) == .full
        } ?? 0
        let planWeek = StrengthPlanWeek(planID: planID, preset: preset, week: fullWeek, lengthWeeks: lengthWeeks)
        for card in cards {
            let liftMetric = metric(card)
            guard let planned = planWeek.prescription(for: card, metric: liftMetric, useMetricUnits: useMetricUnits) else { continue }
            card.plannedSets = planned.sets
            card.plannedReps = planned.reps
            if !card.isGroup, let target = planned.target {
                StrengthTargetEditor.setTarget(target, on: card, metric: liftMetric, in: context)
            }
        }
    }

    /// Stops a plan where the athlete is: strength cards keep this week's
    /// computed targets and stay on the board as the athlete's own; cardio
    /// sessions still to come are kept or removed.
    public static func stop(_ plan: TrainingPlan, keepSessions: Bool, now: Date, useMetricUnits: Bool, in context: ModelContext) {
        freezeCards(of: plan, now: now, useMetricUnits: useMetricUnits, in: context)
        PlanRemover.end(plan, sessions: keepSessions ? .keepAsOwn : .removeUnrecorded, cards: .keepAsOwn, in: context)
    }

    /// "Settle into it": the final week becomes the athlete's steady week.
    public static func settle(_ plan: TrainingPlan, useMetricUnits: Bool, in context: ModelContext) {
        if let preset = plan.preset {
            freeze(cards(of: plan, in: context), preset: preset, planID: plan.id, atWeek: max(0, plan.lengthWeeks - 1),
                   lengthWeeks: plan.lengthWeeks, metric: { metric(for: $0, in: context) }, useMetricUnits: useMetricUnits, in: context)
        }
        PlanRemover.end(plan, sessions: .keepAsOwn, cards: .keepAsOwn, status: .finished, in: context)
    }

    /// "Run it again": finishes this plan and applies the same preset from
    /// `startDate`, with targets rebased on what the athlete actually lifted.
    public static func runAgain(_ plan: TrainingPlan, startDate: Date, firstWeekday: Int, in context: ModelContext) throws -> PlanApplyOutcome? {
        guard let preset = plan.preset else { return nil }
        let raceDate = plan.raceDate.map { _ in PlanCalendar.adding(days: 7 * preset.lengthWeeks - 1, to: startDate.startOfWeek(firstWeekday: firstWeekday)) }
        PlanRemover.end(plan, sessions: .keepAsOwn, cards: .removeUnrecorded, status: .finished, in: context)
        let parameters = PlanParameters(startDate: startDate, raceDate: raceDate, longRunWeekday: nil, firstWeekday: firstWeekday)
        return try PlanApplier.apply(preset, parameters: parameters, in: context, now: startDate)
    }

    /// Freezes a plan's cards at the week containing `now` (or its last week).
    public static func freezeCards(of plan: TrainingPlan, now: Date, useMetricUnits: Bool, in context: ModelContext) {
        guard let preset = plan.preset, preset.strength != nil else { return }
        let week: Int
        switch plan.calendar.position(of: now) {
        case .week(let w): week = w
        case .before: week = 0
        case .gap: week = max(0, PlanHeaderState.nextWeek(calendar: plan.calendar, now: now) - 1)
        case .after: week = max(0, plan.lengthWeeks - 1)
        }
        freeze(cards(of: plan, in: context), preset: preset, planID: plan.id, atWeek: week, lengthWeeks: plan.lengthWeeks,
               metric: { metric(for: $0, in: context) }, useMetricUnits: useMetricUnits, in: context)
    }

    private static func cards(of plan: TrainingPlan, in context: ModelContext) -> [StrengthExercise] {
        let planID = plan.id
        return (try? context.fetch(FetchDescriptor<StrengthExercise>(predicate: #Predicate { $0.planID == planID }))) ?? []
    }

    private static func metric(for card: StrengthExercise, in context: ModelContext) -> LiftMetric {
        StrengthPrefill.resolve(for: card, in: context).metric
    }
}
