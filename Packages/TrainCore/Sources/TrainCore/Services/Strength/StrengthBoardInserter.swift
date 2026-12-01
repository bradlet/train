//
//  StrengthBoardInserter.swift
//  TrainCore
//
//  The one way new cards join a lane's active plan when several arrive at
//  once (copying a day, applying a training plan). Cards append at the lane
//  end in order; a card whose lift or movement group the lane already plans
//  is skipped, never doubled (`StrengthBoardCopier.planKey`).
//

import Foundation
import SwiftData

/// Appends new board cards, skipping duplicates per lane.
public enum StrengthBoardInserter {

    /// What an insert did.
    public struct Outcome {
        /// The cards inserted, in order.
        public var inserted: [StrengthExercise] = []
        /// Names skipped because their lane already plans them.
        public var skipped: [String] = []

        /// Creates a value from each stored property (the memberwise initializer,
        /// made public for the app).
        public init(
            inserted: [StrengthExercise] = [],
            skipped: [String] = []
        ) {
            self.inserted = inserted
            self.skipped = skipped
        }
    }

    /// Inserts new, not-yet-inserted cards into their lanes' active plans.
    /// Each card keeps its `weekdayIndex`; `sortOrder` and `isOffloaded` are
    /// set here.
    /// - Parameters:
    ///   - cards: The new cards, in the order they should appear.
    ///   - all: Every card already on the board.
    ///   - liftMetric: The metric for a single-lift card's lift, which is
    ///     created when missing; return `nil` to leave lifts alone.
    ///   - context: The context to insert into.
    @discardableResult
    public static func append(
        _ cards: [StrengthExercise],
        all: [StrengthExercise],
        liftMetric: (StrengthExercise) -> LiftMetric? = { _ in nil },
        in context: ModelContext
    ) -> Outcome {
        var outcome = Outcome()
        var planned: [Int: Set<String>] = [:]
        var nextOrder: [Int: Int] = [:]
        for card in cards {
            let day = card.weekdayIndex
            var keys = planned[day] ?? Set(StrengthBoardPlanner.lane(all, day: day, offloaded: false).map(StrengthBoardCopier.planKey))
            guard keys.insert(StrengthBoardCopier.planKey(card)).inserted else {
                outcome.skipped.append(card.name)
                planned[day] = keys
                continue
            }
            planned[day] = keys
            let order = nextOrder[day] ?? StrengthBoardPlanner.nextSortOrder(all, day: day, offloaded: false)
            card.isOffloaded = false
            card.sortOrder = order
            nextOrder[day] = order + 1
            context.insert(card)
            if !card.isGroup, let metric = liftMetric(card) {
                StrengthLiftRegistry.findOrCreate(for: card, metric: metric, in: context)
            }
            outcome.inserted.append(card)
        }
        return outcome
    }
}
