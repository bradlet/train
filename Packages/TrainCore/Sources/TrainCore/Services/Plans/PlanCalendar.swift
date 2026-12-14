//
//  PlanCalendar.swift
//  TrainCore
//
//  Pure week math for an applied plan (#33). A plan week's position is
//  `startDate + 7·week + Σ shifts that apply to it`. A session remembers its
//  plan week and day, so its *expected* date is always computable, and a
//  session whose actual date differs was moved by the athlete. A plan-wide
//  nudge appends a shift and adds the same delta to the remaining sessions'
//  actual dates, so a moved session keeps its own move.
//

import Foundation

/// Where a date falls relative to a plan's weeks.
public enum PlanWeekPosition: Equatable {
    /// Before the plan's first week.
    case before
    /// Inside plan week `n` (0-based).
    case week(Int)
    /// In a calendar gap opened by a nudge: the plan resumes later.
    case gap
    /// After the plan's last week.
    case after
}

public struct PlanCalendar: Equatable {
    /// The first day of plan week 0, as originally laid out.
    public let startDate: Date
    /// Number of weeks, or 0 (or less) for a plan that repeats forever.
    public let lengthWeeks: Int
    /// Plan-wide nudges, oldest first.
    public let shifts: [PlanShift]
    /// The week the athlete joined at (`TrainingPlan.joinedWeek`): dates
    /// before it count as before the plan, never as a skipped week (#40).
    public let firstWeek: Int

    /// Creates a calendar; `startDate` is normalised to the start of its day.
    public init(startDate: Date, lengthWeeks: Int, shifts: [PlanShift] = [], firstWeek: Int = 0) {
        self.startDate = startDate.startOfDay
        self.lengthWeeks = lengthWeeks
        self.shifts = shifts
        self.firstWeek = max(0, firstWeek)
    }

    /// Upper bound on weeks searched for a plan that repeats forever (~10 years).
    public static let steadySearchLimit = 520

    /// Whether the plan repeats forever.
    public var isSteady: Bool { lengthWeeks <= 0 }

    /// Total days plan week `week` has been moved by nudges.
    public func shiftDays(forWeek week: Int) -> Int {
        shifts.filter { $0.fromWeek <= week }.reduce(0) { $0 + $1.days }
    }

    /// The first day of plan week `week`, after nudges.
    public func weekStart(_ week: Int) -> Date {
        Self.adding(days: 7 * week + shiftDays(forWeek: week), to: startDate)
    }

    /// The date a session on plan week `week`, day `dayOffset` (0–6) belongs on.
    public func expectedDate(week: Int, dayOffset: Int) -> Date {
        Self.adding(days: dayOffset, to: weekStart(week))
    }

    /// Whether a session dated `date` sits somewhere other than its plan slot.
    public func isMoved(date: Date, week: Int, dayOffset: Int) -> Bool {
        date.startOfDay != expectedDate(week: week, dayOffset: dayOffset)
    }

    /// The plan week containing `date`, or where it falls outside the weeks.
    public func position(of date: Date) -> PlanWeekPosition {
        let day = date.startOfDay
        guard day >= weekStart(firstWeek) else { return .before }
        let limit = isSteady ? Self.steadySearchLimit : lengthWeeks
        var week = firstWeek
        while week + 1 < limit, weekStart(week + 1) <= day {
            week += 1
        }
        if day < Self.adding(days: 7, to: weekStart(week)) { return .week(week) }
        return week + 1 >= limit ? (isSteady ? .gap : .after) : .gap
    }

    /// The latest plan week that has started by `date` (the current week,
    /// the week before a gap, or the last week once the plan is over), or
    /// `nil` before the plan starts (its joined week).
    public func lastWeekReached(now date: Date) -> Int? {
        let limit = isSteady ? Self.steadySearchLimit : lengthWeeks
        guard firstWeek < max(1, limit) else { return nil }
        return (firstWeek..<max(1, limit)).last { weekStart($0) <= date.startOfDay }
    }

    /// The plan week containing `date`, or `nil` outside the plan's weeks.
    public func weekIndex(containing date: Date) -> Int? {
        if case .week(let week) = position(of: date) { return week }
        return nil
    }

    /// The plan week whose work a date repeats (#48), if any: inside the
    /// gap a start-dated plan's Repeat a Week opened, or inside a race
    /// plan's week that a repeat replaced.
    public func replayedWeek(at date: Date) -> Int? {
        switch position(of: date) {
        case .week(let week):
            return replayedWeek(inSlot: week)
        case .gap:
            let day = date.startOfDay
            for shift in shifts.reversed() where shift.days == 7 && shift.fromWeek > 0 {
                guard let replay = shift.replayWeek else { continue }
                let gapStart = replayGapStart(shift)
                if day >= gapStart && day < Self.adding(days: 7, to: gapStart) { return replay }
            }
            return nil
        case .before, .after:
            return nil
        }
    }

    /// The week a race plan's week `week` repeats instead of its own, if a
    /// repeat replaced it.
    public func replayedWeek(inSlot week: Int) -> Int? {
        shifts.last { $0.days == 0 && $0.fromWeek == week }?.replayWeek
    }

    /// The first day of the gap a start-dated repeat opened: the day
    /// after the week before it ends.
    public func replayGapStart(_ shift: PlanShift) -> Date {
        Self.adding(days: 7, to: weekStart(shift.fromWeek - 1))
    }

    /// Whether nudging weeks `fromWeek…` by `days` keeps every week in order
    /// (no week would start before the previous one has ended).
    public func canShift(fromWeek: Int, byDays days: Int) -> Bool {
        guard fromWeek >= 0, days != 0 else { return false }
        guard days < 0, fromWeek > 0 else { return true }
        let previousEnd = Self.adding(days: 7, to: weekStart(fromWeek - 1))
        return Self.adding(days: days, to: weekStart(fromWeek)) >= previousEnd
    }

    /// A copy with one more nudge.
    public func shifted(fromWeek: Int, byDays days: Int, replayWeek: Int? = nil) -> PlanCalendar {
        PlanCalendar(startDate: startDate, lengthWeeks: lengthWeeks,
                     shifts: shifts + [PlanShift(fromWeek: fromWeek, days: days, replayWeek: replayWeek)],
                     firstWeek: firstWeek)
    }

    /// The last day of the plan (inclusive), or `nil` for a steady plan.
    public var endDate: Date? {
        guard !isSteady else { return nil }
        return Self.adding(days: 6, to: weekStart(lengthWeeks - 1))
    }

    /// Calendar-day arithmetic that stays on day boundaries across DST.
    public static func adding(days: Int, to date: Date) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: date.startOfDay) ?? date
    }

    /// Whole days from `from` to `to`, by calendar day.
    public static func days(from: Date, to: Date) -> Int {
        Calendar.current.dateComponents([.day], from: from.startOfDay, to: to.startOfDay).day ?? 0
    }
}
