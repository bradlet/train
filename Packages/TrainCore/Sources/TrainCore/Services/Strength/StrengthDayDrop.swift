//
//  StrengthDayDrop.swift
//  TrainCore
//
//  A card dragged onto another day's chip on the strength board. The drop
//  asks first, and the athlete chooses Move (the card, with any superset
//  partners, goes to the end of that day's plan) or Duplicate (a copy lands
//  there and the card stays put). Dropped on its own day's chip, it just
//  moves to the end of the plan, with nothing to ask. Pure.
//

import Foundation

/// What dropping a card on a day chip does, and the words its dialog uses.
public enum StrengthDayDrop {

    /// Whether dropping `card` on `day`'s chip asks Move or Duplicate first.
    /// Only a drop on another day asks. On its own day the card just moves
    /// to the end of the plan, which is easy to undo by dragging it back.
    /// - Parameters:
    ///   - card: The card being dropped.
    ///   - day: The chip's weekday (Sunday=0 ... Saturday=6).
    public static func asks(_ card: StrengthExercise, toDay day: Int) -> Bool {
        card.weekdayIndex != day
    }

    /// Whether Duplicate is offered: never when the day already plans the
    /// card's lift or group, because the copier would skip it.
    /// - Parameters:
    ///   - card: The card being dropped.
    ///   - day: The chip's weekday.
    ///   - all: Every card on the board.
    public static func canDuplicate(_ card: StrengthExercise, toDay day: Int, in all: [StrengthExercise]) -> Bool {
        guard card.weekdayIndex != day else { return false }
        let key = StrengthBoardCopier.planKey(card)
        return !StrengthBoardPlanner.lane(all, day: day, offloaded: false)
            .contains { StrengthBoardCopier.planKey($0) == key }
    }

    /// The dialog's title, e.g. "Bench Press to Friday".
    /// - Parameters:
    ///   - card: The card being dropped.
    ///   - dayName: The chip's weekday name.
    public static func title(_ card: StrengthExercise, dayName: String) -> String {
        "\(card.name) to \(dayName)"
    }

    /// The dialog's message: what Move takes along, and why Duplicate is
    /// missing when it is.
    /// - Parameters:
    ///   - card: The card being dropped.
    ///   - day: The chip's weekday.
    ///   - dayName: The chip's weekday name.
    ///   - all: Every card on the board.
    public static func message(_ card: StrengthExercise, toDay day: Int, dayName: String,
                               in all: [StrengthExercise]) -> String {
        let partners = Superset.partners(of: card, in: all).map(\.name)
        var lines: [String] = []
        if canDuplicate(card, toDay: day, in: all) {
            lines.append("Move it, or keep it here and add a copy to \(dayName).")
        } else {
            lines.append("\(dayName) already plans \(card.name), so it can only move.")
        }
        if !partners.isEmpty {
            lines.append("Moving takes its superset with it (\(ListFormatter.localizedString(byJoining: partners))).")
        }
        return lines.joined(separator: " ")
    }
}
