//
//  DayCompletion.swift
//  TrainCore
//
//  One rule for "is this day's training done?", shared by Home's Today
//  header, the Cardio and Strength Plan pages and the Today widget, so none
//  of them can drift. A day with nothing owed is a rest day — never
//  congratulated as 0/0, never discouraged. Partway has no label of its own:
//  only done and rest are ever called out.
//

import Foundation

/// Whether a day's planned training is all recorded.
public enum DayCompletion {

    /// One discipline's state for a day.
    public enum Track: Equatable, Sendable {
        /// Nothing owed (nothing planned, or only unrecorded optional work).
        case none
        /// Something still to record.
        case open(done: Int, total: Int)
        /// Everything owed is recorded.
        case done

        /// A track from counts.
        /// - Parameters:
        ///   - done: How many owed items are recorded.
        ///   - total: How many items are owed.
        public init(done: Int, total: Int) {
            if total <= 0 {
                self = .none
            } else if done >= total {
                self = .done
            } else {
                self = .open(done: max(done, 0), total: total)
            }
        }

        /// Whether anything is owed.
        public var isPlanned: Bool { self != .none }
    }

    /// The whole day, across both disciplines.
    public enum Status: Equatable, Sendable {
        /// Nothing owed in either discipline.
        case rest
        /// Something still to record.
        case open
        /// Everything owed is recorded.
        case done
    }

    /// The badge a Plan page shows on a day, which counts only its own
    /// discipline.
    public enum PageBadge: Equatable, Sendable {
        /// The page's discipline is all recorded.
        case done
        /// Neither discipline has anything that day.
        case rest
    }

    // MARK: - Owed work

    /// The cardio sessions a day owes: unrecorded optional work is never owed.
    /// - Parameter day: The day's cardio exercises.
    public static func owedCardio(_ day: [Exercise]) -> [Exercise] {
        day.filter(\.isRequired)
    }

    /// The strength cards a day owes: optional cards count only once recorded.
    /// - Parameters:
    ///   - lane: The day's active lane.
    ///   - weekRecords: This week's latest record per card (`StrengthWeek.recordsBySlot`).
    public static func owedLifts(_ lane: [StrengthExercise], weekRecords: [UUID: StrengthRecord]) -> [StrengthExercise] {
        lane.filter { !$0.isOptional || weekRecords[$0.id] != nil }
    }

    // MARK: - Tracks

    /// A day's cardio track.
    /// - Parameter day: The day's cardio exercises.
    public static func cardio(_ day: [Exercise]) -> Track {
        let owed = owedCardio(day)
        return Track(done: owed.filter(\.isCompleted).count, total: owed.count)
    }

    /// A day's strength track: a card is done when it has this week's ✓.
    /// - Parameters:
    ///   - lane: The day's active lane.
    ///   - weekRecords: This week's latest record per card.
    public static func strength(_ lane: [StrengthExercise], weekRecords: [UUID: StrengthRecord]) -> Track {
        let owed = owedLifts(lane, weekRecords: weekRecords)
        return Track(done: owed.filter { weekRecords[$0.id] != nil }.count, total: owed.count)
    }

    // MARK: - Verdicts

    /// The whole day: rest when nothing is owed, done when every owed
    /// track is done, else open.
    public static func status(cardio: Track, strength: Track) -> Status {
        if cardio == .none && strength == .none { return .rest }
        if isFinished(cardio) && isFinished(strength) { return .done }
        return .open
    }

    /// A Plan page's badge for one day.
    ///
    /// Done only when the page's own discipline is done on a day that has
    /// started (never a future ✓); rest only when the day has neither
    /// discipline, so a lift-only day never reads as rest on Cardio.
    /// - Parameters:
    ///   - own: The page's discipline.
    ///   - other: The other discipline (only planned vs none matters).
    ///   - date: Any time inside the day.
    ///   - now: The current time.
    public static func pageBadge(own: Track, other: Track, date: Date, now: Date) -> PageBadge? {
        if own == .none && other == .none { return .rest }
        let calendar = Calendar.current
        if own == .done, calendar.startOfDay(for: date) <= calendar.startOfDay(for: now) { return .done }
        return nil
    }

    /// Whether a track has nothing left to record.
    private static func isFinished(_ track: Track) -> Bool {
        track == .none || track == .done
    }
}
