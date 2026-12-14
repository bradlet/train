//
//  StrengthWeekOverride.swift
//  TrainCore
//
//  Where one strength card sits for one calendar week, set by This Week Only
// . The board is a weekly template, so a one-week move or skip can't
//  touch the card itself: it's this row, keyed by the card and the week's
//  start. Next week nothing matches, so the card is back on its usual day
//  without anything having to run at the rollover. `StrengthBoardWeek`
//  reads these. CloudKit-safe defaults.
//

import Foundation
import SwiftData

@Model
public final class StrengthWeekOverride {
    public var id: UUID = UUID()
    /// The card it places (`StrengthExercise.id`).
    public var cardID: UUID = UUID()
    /// Midnight on the first day of the week it applies to.
    public var weekStart: Date = Date()
    /// The day (Sunday=0 ... Saturday=6) the card sits on that week, or
    /// `nil` to keep its usual day.
    public var weekdayIndex: Int? = nil
    /// Whether the card is skipped that week.
    public var skipped: Bool = false

    /// Creates an override.
    public init(cardID: UUID, weekStart: Date, weekdayIndex: Int? = nil, skipped: Bool = false) {
        self.id = UUID()
        self.cardID = cardID
        self.weekStart = weekStart
        self.weekdayIndex = weekdayIndex
        self.skipped = skipped
    }
}
