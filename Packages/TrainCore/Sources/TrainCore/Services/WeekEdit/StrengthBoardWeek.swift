//
//  StrengthBoardWeek.swift
//  TrainCore
//
//  The board as it is *this week*: the template plus this week's
//  `StrengthWeekOverride`s. A moved card sits on its new day and a skipped
//  one rests in Offloaded, for this calendar week only. Everything that
//  shows or counts this week's strength (the board, Today, the hybrid week,
//  "Still to do", one-tap logging) reads lanes through here; template edits
//  still use `StrengthBoardPlanner` on the cards themselves.
//

import Foundation

/// This week's placements over the board template.
public struct StrengthBoardWeek: Equatable, Sendable {
    /// Midnight on the week's first day, or `nil` for the bare template.
    public let weekStart: Date?
    /// Placements by card id.
    public let placements: [UUID: Placement]

    /// One card's placement this week.
    public struct Placement: Equatable, Sendable {
        /// The day it sits on, or `nil` for its usual day.
        public var weekdayIndex: Int?
        /// Whether it's skipped.
        public var skipped: Bool

        /// A placement.
        public init(weekdayIndex: Int? = nil, skipped: Bool = false) {
            self.weekdayIndex = weekdayIndex
            self.skipped = skipped
        }
    }

    /// The bare template: no overrides.
    public static let template = StrengthBoardWeek(weekStart: nil, placements: [:])

    /// A week with explicit placements.
    public init(weekStart: Date?, placements: [UUID: Placement]) {
        self.weekStart = weekStart
        self.placements = placements
    }

    /// The week containing `now`, from every override row (other weeks' rows
    /// are ignored, which is how a week's changes lapse on their own).
    public init(overrides: [StrengthWeekOverride], now: Date, firstWeekday: Int) {
        let start = now.startOfWeek(firstWeekday: firstWeekday)
        var placements: [UUID: Placement] = [:]
        for row in overrides where Calendar.current.isDate(row.weekStart, inSameDayAs: start) {
            placements[row.cardID] = Placement(weekdayIndex: row.weekdayIndex, skipped: row.skipped)
        }
        self.init(weekStart: start, placements: placements)
    }

    /// Whether anything differs from the template this week.
    public var isAdjusted: Bool { !placements.isEmpty }

    /// Whether a card is on the board this week: every template card, and
    /// a week-only card in its own week. The bare template shows them all.
    public func includes(_ card: StrengthExercise) -> Bool {
        guard let only = card.weekOnlyStart, let weekStart else { return true }
        return Calendar.current.isDate(only, inSameDayAs: weekStart)
    }

    /// The day a card sits on this week.
    public func day(of card: StrengthExercise) -> Int {
        placements[card.id]?.weekdayIndex ?? card.weekdayIndex
    }

    /// Whether a card is skipped this week.
    public func isSkipped(_ card: StrengthExercise) -> Bool {
        placements[card.id]?.skipped ?? false
    }

    /// Whether a card is out of this week's plan: offloaded, or skipped.
    public func isOffloaded(_ card: StrengthExercise) -> Bool {
        card.isOffloaded || isSkipped(card)
    }

    /// The card's usual day when it sits elsewhere this week, else `nil`.
    public func usualDay(of card: StrengthExercise) -> Int? {
        day(of: card) == card.weekdayIndex ? nil : card.weekdayIndex
    }

    /// Whether this week changes the card's placement.
    public func isAdjusted(_ card: StrengthExercise) -> Bool {
        placements[card.id] != nil
    }

    /// One lane this week, in board order. A card moved in from another
    /// day comes after the lane's own cards.
    /// - Parameters:
    ///   - all: Every card.
    ///   - day: The lane's day (Sunday=0 ... Saturday=6).
    ///   - offloaded: Whether to return the Offloaded section.
    public func lane(_ all: [StrengthExercise], day: Int, offloaded: Bool) -> [StrengthExercise] {
        guard !placements.isEmpty || all.contains(where: { $0.weekOnlyStart != nil }) else {
            return StrengthBoardPlanner.lane(all, day: day, offloaded: offloaded)
        }
        return all
            .filter { includes($0) && self.day(of: $0) == day && isOffloaded($0) == offloaded }
            .sorted { lhs, rhs in
                let lhsMoved = usualDay(of: lhs) != nil
                let rhsMoved = usualDay(of: rhs) != nil
                if lhsMoved != rhsMoved { return !lhsMoved }
                return lhs.sortOrder < rhs.sortOrder
            }
    }
}
