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
                if let replay = calendar.replayedWeek(inSlot: week) {
                    detail = "Week \(week + 1) of \(calendar.lengthWeeks) · Repeating week \(replay + 1)"
                } else {
                    detail = "Week \(week + 1) of \(calendar.lengthWeeks)\(phase)\(light)"
                }
            }
        case .before:
            currentWeek = nil
            nudgeFromWeek = calendar.firstWeek
            detail = "Starts \(Self.dayFormatter.string(from: calendar.weekStart(calendar.firstWeek)))"
        case .gap:
            currentWeek = nil
            nudgeFromWeek = next
            let day = Self.dayFormatter.string(from: calendar.weekStart(next))
            detail = calendar.replayedWeek(at: now).map { "Repeating week \($0 + 1) · resumes \(day)" } ?? "Resumes \(day)"
        case .after:
            currentWeek = nil
            nudgeFromWeek = max(0, calendar.lengthWeeks - 1)
            detail = "Finished · choose what’s next"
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
        let weekSessions = sessions.filter { $0.planID == planID && $0.planWeekIndex == week && $0.isRequired }
        var planned = weekSessions.count
        var done = weekSessions.filter(\.isCompleted).count
        if let preset {
            let planCards = cards.filter { $0.planID == planID }
            let context = StrengthPlanWeek(planID: planID, preset: preset, week: week, lengthWeeks: calendar.lengthWeeks)
            let active = planCards.filter { context.prescription(for: $0, metric: .weight, lowerBody: false, useMetricUnits: false).map { !$0.skipped && !$0.isOutOfPhase } ?? true }
            let logged = Set(records.filter { $0.planID == planID && $0.planWeekIndex == week }.compactMap(\.slotID))
            // Optional lifts (#44) count only once they're done.
            let required = active.filter { !$0.isOptional || logged.contains($0.id) }
            planned += required.count
            done += required.filter { logged.contains($0.id) }.count
        }
        guard planned > 0, Double(done) / Double(planned) < threshold else { return nil }
        return MissedPlanWeek(planID: planID, week: week, planned: planned, done: done)
    }

    /// The banner's choices, default first: a race plan keeps its dates; a
    /// start-anchored plan repeats the week.
    public static func choices(raceAnchored: Bool) -> [MissedWeekChoice] {
        raceAnchored ? [.carryOn, .repeatWeek] : [.repeatWeek, .carryOn]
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
    public var isOptional: Bool

    /// The fields of an exercise.
    public init(_ exercise: Exercise) {
        name = exercise.name
        type = exercise.type
        distanceMiles = exercise.distanceMiles
        durationSeconds = exercise.durationSeconds
        notes = exercise.notes
        isKeyWorkout = exercise.isKeyWorkout
        countsTowardTraining = exercise.countsTowardTraining
        isOptional = exercise.isOptional
    }

    /// Memberwise.
    public init(name: String, type: ExerciseType, distanceMiles: Double, durationSeconds: Int, notes: String, isKeyWorkout: Bool, countsTowardTraining: Bool, isOptional: Bool = false) {
        self.isOptional = isOptional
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
            if after.isOptional != before.isOptional { sibling.isOptional = after.isOptional }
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

/// What stopping a plan would do, worded for its confirmation dialog.
public struct PlanStopSummary: Equatable {
    public let planName: String
    /// Unrecorded sessions from today on.
    public let upcomingSessions: Int
    /// Unrecorded sessions before today.
    public let missedSessions: Int
    /// Lifts parked in Offloaded that were never added (removed on stop).
    public let parkedLifts: Int
    /// Whether the plan has board cards.
    public let hasLifts: Bool
    /// Whether the plan hasn't started yet: its parked lifts are the ones
    /// waiting for its start, and the athlete's own lifts stay as they are.
    public let beforeStart: Bool

    public init(planName: String, upcomingSessions: Int, missedSessions: Int, parkedLifts: Int, hasLifts: Bool,
                beforeStart: Bool = false) {
        self.beforeStart = beforeStart
        self.planName = planName
        self.upcomingSessions = upcomingSessions
        self.missedSessions = missedSessions
        self.parkedLifts = parkedLifts
        self.hasLifts = hasLifts
    }

    /// Whether there are unrecorded sessions to keep or remove; without
    /// any, the dialog offers a single Stop.
    public var offersSessionChoice: Bool { upcomingSessions + missedSessions > 0 }

    /// "Keep 6 Upcoming Sessions" (or "Keep Unrecorded Sessions" when
    /// only missed ones remain).
    public var keepTitle: String {
        upcomingSessions > 0 ? "Keep \(Self.sessions(upcomingSessions, "Upcoming"))" : "Keep Unrecorded Sessions"
    }

    /// "Remove 8 Unrecorded Sessions".
    public var removeTitle: String {
        "Remove \(Self.sessions(upcomingSessions + missedSessions, "Unrecorded"))"
    }

    /// The dialog's explanation, one line per thing that happens.
    public var message: String {
        var lines: [String] = []
        if offersSessionChoice {
            var sessions = "Keep turns the plan's unrecorded sessions into your own."
            sessions += missedSessions > 0
                ? " Remove deletes them, including \(missedSessions) missed one\(missedSessions == 1 ? "" : "s") from past weeks."
                : " Remove deletes them."
            lines.append(sessions)
        }
        if beforeStart {
            // Nothing on the board changed yet: the athlete's lifts stay.
            lines.append("Your lifts stay as they are.")
            if parkedLifts > 0 {
                lines.append("The plan's \(parkedLifts) lift\(parkedLifts == 1 ? "" : "s") waiting in Offloaded for its start \(parkedLifts == 1 ? "is" : "are") removed.")
            }
        } else if hasLifts {
            lines.append("Your lifts stay on the board with this week's targets and sets.")
        }
        if parkedLifts > 0, !beforeStart {
            lines.append("\(parkedLifts) lift\(parkedLifts == 1 ? "" : "s") waiting in Offloaded for a phase you won't reach \(parkedLifts == 1 ? "is" : "are") removed.")
        }
        lines.append("Recorded workouts and lifts are never removed.")
        return lines.joined(separator: " ")
    }

    private static func sessions(_ count: Int, _ kind: String) -> String {
        "\(count) \(kind) Session\(count == 1 ? "" : "s")"
    }
}

/// What "Settle into it" would do, worded for its confirmation.
public struct PlanSettleSummary: Equatable {
    public let planName: String
    /// The 1-based week whose targets and sets the lifts keep.
    public let keptWeek: Int
    /// Lifts that stay, as the athlete's own.
    public let keptLifts: Int
    /// Names of parked lifts that are removed.
    public let removedLifts: [String]
    /// Unrecorded sessions that stay, as the athlete's own.
    public let unrecordedSessions: Int

    public init(planName: String, keptWeek: Int, keptLifts: Int, removedLifts: [String], unrecordedSessions: Int) {
        self.planName = planName
        self.keptWeek = keptWeek
        self.keptLifts = keptLifts
        self.removedLifts = removedLifts
        self.unrecordedSessions = unrecordedSessions
    }

    /// One line per thing that happens, for the confirmation sheet.
    public var lines: [String] {
        var lines: [String] = []
        if keptLifts > 0 {
            lines.append(keptLifts == 1
                ? "Your 1 lift becomes your own steady week, keeping week \(keptWeek)'s target and sets."
                : "Your \(keptLifts) lifts become your own steady week, keeping week \(keptWeek)'s targets and sets.")
        }
        if !removedLifts.isEmpty {
            lines.append("\(PlanCopy.count(removedLifts.count, "unused lift")) waiting in Offloaded \(removedLifts.count == 1 ? "is" : "are") removed: \(PlanCopy.listed(removedLifts)).")
        }
        if unrecordedSessions > 0 {
            lines.append("\(PlanCopy.count(unrecordedSessions, "unrecorded session")) \(unrecordedSessions == 1 ? "stays" : "stay") on your calendar as your own.")
        }
        lines.append("The plan ends. Recorded workouts and lifts are never removed.")
        return lines
    }

    /// The lines as one text.
    public var message: String { lines.joined(separator: "\n\n") }
}

/// What "Run it again" would do, worded for its confirmation.
public struct PlanRunAgainSummary: Equatable {
    /// A lift whose target restarts from the athlete's latest record.
    public struct TargetChange: Equatable {
        public let name: String
        /// "230 lb → 250 lb", or "250 lb" when there was no target.
        public let text: String

        public init(name: String, text: String) {
            self.name = name
            self.text = text
        }
    }

    public let planName: String
    /// "Mon, Dec 14".
    public let startText: String
    public let lengthWeeks: Int
    /// Cardio sessions the new run adds.
    public let sessionsAdded: Int
    /// Plan lifts reused where they sit.
    public let reusedLifts: Int
    /// Lifts going from Offloaded back into the week.
    public let backToWeek: Int
    /// Lifts that start in Offloaded again, for a later phase.
    public let parkedAgain: Int
    /// Targets that restart from the athlete's records.
    public let targetChanges: [TargetChange]
    /// This run's unrecorded sessions, which stay as the athlete's own.
    public let unrecordedSessions: Int

    public init(planName: String, startText: String, lengthWeeks: Int, sessionsAdded: Int, reusedLifts: Int,
                backToWeek: Int, parkedAgain: Int, targetChanges: [TargetChange], unrecordedSessions: Int) {
        self.planName = planName
        self.startText = startText
        self.lengthWeeks = lengthWeeks
        self.sessionsAdded = sessionsAdded
        self.reusedLifts = reusedLifts
        self.backToWeek = backToWeek
        self.parkedAgain = parkedAgain
        self.targetChanges = targetChanges
        self.unrecordedSessions = unrecordedSessions
    }

    /// How many target changes the message lists before "and N more".
    public static let listedTargets = 4

    /// One line per thing that happens, for the confirmation sheet.
    public var lines: [String] {
        var lines: [String] = []
        var start = "Starts again \(startText) for \(PlanCopy.count(lengthWeeks, "week"))"
        start += sessionsAdded > 0 ? ", adding \(PlanCopy.count(sessionsAdded, "cardio session"))." : "."
        lines.append(start)
        if reusedLifts > 0 {
            lines.append("Your \(PlanCopy.count(reusedLifts, "lift")) \(reusedLifts == 1 ? "is" : "are") reused, keeping their days and notes.")
        }
        if !targetChanges.isEmpty {
            var targets = targetChanges.prefix(Self.listedTargets).map { "\($0.name) \($0.text)" }
            if targetChanges.count > Self.listedTargets { targets.append("and \(targetChanges.count - Self.listedTargets) more") }
            lines.append("Targets restart from your latest lifts: " + targets.joined(separator: "; ") + ".")
        }
        if backToWeek > 0 {
            lines.append("\(PlanCopy.count(backToWeek, "lift")) in Offloaded \(backToWeek == 1 ? "goes" : "go") back into your week, including any you moved there yourself.")
        }
        if parkedAgain > 0 {
            lines.append("\(PlanCopy.count(parkedAgain, "lift")) for later phases \(parkedAgain == 1 ? "waits" : "wait") in Offloaded again.")
        }
        if unrecordedSessions > 0 {
            lines.append("\(PlanCopy.count(unrecordedSessions, "unrecorded session")) from this run \(unrecordedSessions == 1 ? "stays" : "stay") as your own.")
        }
        lines.append("Recorded workouts and lifts are never removed.")
        return lines
    }

    /// The lines as one text.
    public var message: String { lines.joined(separator: "\n\n") }
}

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
        let fullWeek = StrengthPlanWeek.lastFullWeek(atOrBefore: week, in: preset)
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

    /// Stops a plan where the athlete is. Lifts the plan parked in
    /// Offloaded and the athlete never added are removed; every other card
    /// keeps this week's computed values (the last full week's, in a light
    /// week) and stays on the board as the athlete's own. Unrecorded cardio
    /// sessions are kept or removed (`PlanStopSummary` words the choice).
    public static func stop(_ plan: TrainingPlan, keepSessions: Bool, now: Date, useMetricUnits: Bool, in context: ModelContext) {
        removeParkedCards(of: plan, now: now, in: context)
        freezeCards(of: plan, now: now, useMetricUnits: useMetricUnits, in: context)
        PlanRemover.end(plan, sessions: keepSessions ? .keepAsOwn : .removeUnrecorded, cards: .keepAsOwn, in: context)
    }

    /// "Settle into it": the last full week becomes the athlete's steady
    /// week (what the board already holds past the end), without the lifts
    /// the plan parked and the athlete never added.
    public static func settle(_ plan: TrainingPlan, now: Date = Date(), useMetricUnits: Bool, in context: ModelContext) {
        removeParkedCards(of: plan, now: now, in: context)
        if let preset = plan.preset {
            freeze(cards(of: plan, in: context), preset: preset, planID: plan.id, atWeek: max(0, plan.lengthWeeks - 1),
                   lengthWeeks: plan.lengthWeeks, metric: { metric(for: $0, in: context) }, useMetricUnits: useMetricUnits, in: context)
        }
        PlanRemover.end(plan, sessions: .keepAsOwn, cards: .keepAsOwn, status: .finished, in: context)
    }

    /// "Run it again": finishes this plan and applies the same preset from
    /// `startDate`, reusing the plan's cards (their days, order and notes
    /// stay the athlete's) with targets rebased on what they actually lifted.
    public static func runAgain(_ plan: TrainingPlan, startDate: Date, firstWeekday: Int, useMetricUnits: Bool = false,
                                in context: ModelContext) throws -> PlanApplyOutcome? {
        guard let preset = plan.preset else { return nil }
        let raceDate = plan.raceDate.map { _ in PlanCalendar.adding(days: 7 * preset.lengthWeeks - 1, to: startDate.startOfWeek(firstWeekday: firstWeekday)) }
        let reusable = Dictionary(cards(of: plan, in: context).compactMap { card in card.planItemID.map { ($0, card) } },
                                  uniquingKeysWith: { first, _ in first })
        PlanRemover.end(plan, sessions: .keepAsOwn, cards: .keepAsOwn, status: .finished, in: context)
        let parameters = PlanParameters(startDate: startDate, raceDate: raceDate, longRunWeekday: nil, firstWeekday: firstWeekday)
        return try PlanApplier.apply(preset, parameters: parameters, in: context, now: startDate,
                                     useMetricUnits: useMetricUnits, reusing: reusable)
    }

    /// Freezes a plan's cards at the latest week it reached by `now` (week
    /// 0 before it starts).
    public static func freezeCards(of plan: TrainingPlan, now: Date, useMetricUnits: Bool, in context: ModelContext) {
        guard let preset = plan.preset, preset.strength != nil else { return }
        freeze(cards(of: plan, in: context), preset: preset, planID: plan.id, atWeek: plan.calendar.lastWeekReached(now: now) ?? plan.joinedWeek,
               lengthWeeks: plan.lengthWeeks, metric: { metric(for: $0, in: context) }, useMetricUnits: useMetricUnits, in: context)
    }

    /// Deletes the lifts the plan parked in Offloaded that the athlete
    /// never added (`PlanPhaseBoard.isParked`). Their records stay.
    /// - Returns: The removed lifts' names.
    @discardableResult
    public static func removeParkedCards(of plan: TrainingPlan, now: Date, in context: ModelContext) -> [String] {
        let planWeek = StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: now)
        let parked = cards(of: plan, in: context).filter { PlanPhaseBoard.isParked($0, planWeek: planWeek) }
        parked.forEach(context.delete)
        return parked.map(\.name)
    }

    /// What settling a plan now would do, for its confirmation (the same
    /// steps as `settle`).
    public static func settleSummary(_ plan: TrainingPlan, now: Date, in context: ModelContext) -> PlanSettleSummary {
        let planWeek = StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: now)
        let cards = cards(of: plan, in: context)
        let removed = cards.filter { PlanPhaseBoard.isParked($0, planWeek: planWeek) }
        let kept = plan.preset.map { StrengthPlanWeek.lastFullWeek(atOrBefore: max(0, plan.lengthWeeks - 1), in: $0) } ?? 0
        return PlanSettleSummary(
            planName: plan.name,
            keptWeek: kept + 1,
            keptLifts: cards.count - removed.count,
            removedLifts: removed.map(\.name),
            unrecordedSessions: unrecordedSessions(of: plan, in: context).count
        )
    }

    /// What running a plan again from `startDate` would do, for its
    /// confirmation (the same steps as `runAgain`).
    public static func runAgainSummary(_ plan: TrainingPlan, startDate: Date, useMetricUnits: Bool, now: Date = Date(),
                                       in context: ModelContext) -> PlanRunAgainSummary? {
        guard let preset = plan.preset else { return nil }
        let cards = cards(of: plan, in: context)
        let shown = StrengthPlanWeek(plan: plan, overrides: [], now: now)
        let firstPhase = preset.phaseIndex(forWeek: 0)
        var backToWeek = 0, parkedAgain = 0
        var changes: [PlanRunAgainSummary.TargetChange] = []
        for card in cards {
            let item = preset.strength?.base.first { $0.id == card.planItemID }
            let runsFirst = item?.runs(inPhase: firstPhase) ?? true
            if !runsFirst { parkedAgain += 1 } else if card.isOffloaded { backToWeek += 1 }
            guard !card.isGroup else { continue }
            if preset.freshStart == true {
                // A fresh start clears the target; the first session sets it.
                let metric = StrengthLiftRegistry.metric(for: card, in: context)
                let current = shown?.prescription(for: card, metric: metric, useMetricUnits: useMetricUnits)?.target ?? card.targetValue
                if let current {
                    changes.append(.init(name: card.name, text: "\(metric.formatted(current, metric: useMetricUnits)) → set by your first session"))
                }
                continue
            }
            let resolved = StrengthPrefill.resolve(for: card, in: context, ignoringLight: true)
            guard let value = resolved.prefill.value else { continue }
            let new = StrengthPlanWeek.baseTarget(asking: value, for: card, preset: preset, week: 0,
                                                  metric: resolved.metric, useMetricUnits: useMetricUnits)
            let current = shown?.prescription(for: card, metric: resolved.metric, useMetricUnits: useMetricUnits)?.target ?? card.targetValue
            guard current != new else { continue }
            let to = resolved.metric.formatted(new, metric: useMetricUnits)
            changes.append(.init(name: card.name, text: current.map { "\(resolved.metric.formatted($0, metric: useMetricUnits)) → \(to)" } ?? to))
        }
        let sessions = preset.isSteady ? 0 : (preset.cardio?.weeks.reduce(0) { $0 + $1.sessions.count } ?? 0)
        return PlanRunAgainSummary(
            planName: plan.name,
            startText: PlanCopy.dayText(startDate),
            lengthWeeks: preset.lengthWeeks,
            sessionsAdded: sessions,
            reusedLifts: cards.count,
            backToWeek: backToWeek,
            parkedAgain: parkedAgain,
            targetChanges: changes,
            unrecordedSessions: unrecordedSessions(of: plan, in: context).count
        )
    }

    private static func unrecordedSessions(of plan: TrainingPlan, in context: ModelContext) -> [Exercise] {
        let planID = plan.id
        return ((try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.planID == planID }))) ?? [])
            .filter { !$0.isCompleted }
    }

    /// What stopping a plan now would do, for its confirmation.
    public static func stopSummary(_ plan: TrainingPlan, now: Date, in context: ModelContext) -> PlanStopSummary {
        let unrecorded = unrecordedSessions(of: plan, in: context)
        let today = now.startOfDay
        let planWeek = StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: now)
        return PlanStopSummary(
            planName: plan.name,
            upcomingSessions: unrecorded.filter { $0.date >= today }.count,
            missedSessions: unrecorded.filter { $0.date < today && !$0.isOptional }.count,
            parkedLifts: cards(of: plan, in: context).filter { PlanPhaseBoard.isParked($0, planWeek: planWeek) }.count,
            hasLifts: !cards(of: plan, in: context).isEmpty,
            beforeStart: planWeek?.isBeforeStart == true
        )
    }

    private static func cards(of plan: TrainingPlan, in context: ModelContext) -> [StrengthExercise] {
        let planID = plan.id
        return (try? context.fetch(FetchDescriptor<StrengthExercise>(predicate: #Predicate { $0.planID == planID }))) ?? []
    }

    private static func metric(for card: StrengthExercise, in context: ModelContext) -> LiftMetric {
        StrengthPrefill.resolve(for: card, in: context).metric
    }
}
