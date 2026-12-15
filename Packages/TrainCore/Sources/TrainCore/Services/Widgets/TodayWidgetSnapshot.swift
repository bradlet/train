//
//  TodayWidgetSnapshot.swift
//  TrainCore
//
//  What the Today widget shows, computed by the app with Home's own rules and
//  handed to the widget extension as a small JSON file. The widget never
//  opens the SwiftData store: plan weeks, This Week Only overrides and
//  optional work are all resolved here, once.
//

import Foundation

/// A week of "what's on today", as the app saw it at `generatedAt`.
///
/// It covers today and the following days so the widget can roll over at
/// midnight without the app running. Completion can only change in the app,
/// which writes a fresh snapshot whenever it does.
public struct TodayWidgetSnapshot: Codable, Equatable, Sendable {

    /// How many days a snapshot covers, today included.
    public static let dayCount = 7

    /// The Today widget's WidgetKit `kind`, shared so the app reloads the
    /// exact widget the extension declares. Never change it once shipped:
    /// placed widgets are keyed by it.
    public static let widgetKind = "TodayWidget"

    /// When the app built it.
    public var generatedAt: Date
    /// Whether distances show in kilometres.
    public var metric: Bool
    /// Today first, then each following day, at midnight.
    public var days: [Day]

    /// A snapshot.
    public init(generatedAt: Date, metric: Bool, days: [Day]) {
        self.generatedAt = generatedAt
        self.metric = metric
        self.days = days
    }

    /// One day's training.
    public struct Day: Codable, Equatable, Sendable {
        /// Midnight at the day's start.
        public var date: Date
        /// The day's cardio sessions, unrecorded first (Home's order).
        public var cardio: [Cardio]
        /// Cards on the day's strength lane (a group card counts once).
        public var liftsPlanned: Int
        /// Of those, how many have this week's ✓ (the board's rule).
        public var liftsDone: Int

        /// A day.
        public init(date: Date, cardio: [Cardio], liftsPlanned: Int, liftsDone: Int) {
            self.date = date
            self.cardio = cardio
            self.liftsPlanned = liftsPlanned
            self.liftsDone = liftsDone
        }
    }

    /// One cardio session.
    public struct Cardio: Codable, Equatable, Sendable {
        /// The session's type.
        public var type: ExerciseType
        /// Planned distance in miles (0 = none).
        public var plannedMiles: Double
        /// Planned duration in seconds (0 = none).
        public var plannedSeconds: Int
        /// Recorded distance in miles, once recorded.
        public var doneMiles: Double?
        /// Recorded duration in seconds, once recorded.
        public var doneSeconds: Int?

        /// A session.
        public init(type: ExerciseType, plannedMiles: Double, plannedSeconds: Int, doneMiles: Double? = nil, doneSeconds: Int? = nil) {
            self.type = type
            self.plannedMiles = plannedMiles
            self.plannedSeconds = plannedSeconds
            self.doneMiles = doneMiles
            self.doneSeconds = doneSeconds
        }

        /// Whether it's recorded. Doing less than planned still counts:
        /// recorded is done, never "short".
        public var isDone: Bool { doneMiles != nil || doneSeconds != nil }
    }

    /// The day containing `date`, if the snapshot covers it.
    /// - Parameter date: Any time inside the day.
    public func day(containing date: Date) -> Day? {
        days.first { Calendar.current.isDate($0.date, inSameDayAs: date) }
    }

    /// Builds a snapshot from the store's rows with Home's rules.
    ///
    /// - Cardio is `TodayTraining.aerobic` without unrecorded optional
    ///   sessions (optional work is never owed).
    /// - Strength is each day's lane through that day's `StrengthBoardWeek`,
    ///   so This Week Only moves and skips apply and a week-only card shows
    ///   in its own week alone. Unrecorded optional cards are left out; a
    ///   card is done when `StrengthWeek.recordsBySlot` gives it a record,
    ///   exactly like the board's ✓.
    ///
    /// - Parameters:
    ///   - exercises: Every cardio `Exercise`.
    ///   - cards: Every `StrengthExercise`.
    ///   - records: Every `StrengthRecord`.
    ///   - overrides: Every `StrengthWeekOverride`.
    ///   - now: The current time; the snapshot starts on its day.
    ///   - firstWeekday: The athlete's week start (1=Sun…7=Sat).
    ///   - metric: Whether distances show in kilometres.
    /// - Returns: `dayCount` days from today.
    public static func build(
        exercises: [Exercise],
        cards: [StrengthExercise],
        records: [StrengthRecord],
        overrides: [StrengthWeekOverride],
        now: Date,
        firstWeekday: Int,
        metric: Bool
    ) -> TodayWidgetSnapshot {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        var recordsByWeek: [Date: [UUID: StrengthRecord]] = [:]

        let days = (0..<dayCount).compactMap { offset -> Day? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }

            let cardio = TodayTraining.aerobic(exercises, on: date)
                .filter(\.isRequired)
                .map { exercise in
                    let workout = exercise.workout
                    return Cardio(
                        type: exercise.type,
                        plannedMiles: exercise.distanceMiles,
                        plannedSeconds: exercise.durationSeconds,
                        doneMiles: workout?.distanceMiles,
                        doneSeconds: workout?.durationSeconds
                    )
                }

            let week = StrengthBoardWeek(overrides: overrides, now: date, firstWeekday: firstWeekday)
            let weekKey = date.startOfWeek(firstWeekday: firstWeekday)
            let done: [UUID: StrengthRecord]
            if let cached = recordsByWeek[weekKey] {
                done = cached
            } else {
                done = StrengthWeek.recordsBySlot(records, now: date, firstWeekday: firstWeekday)
                recordsByWeek[weekKey] = done
            }
            let lane = TodayTraining.strength(cards, on: date, week: week)
                .filter { !$0.isOptional || done[$0.id] != nil }

            return Day(
                date: date,
                cardio: cardio,
                liftsPlanned: lane.count,
                liftsDone: lane.filter { done[$0.id] != nil }.count
            )
        }
        return TodayWidgetSnapshot(generatedAt: now, metric: metric, days: days)
    }
}
