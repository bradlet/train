//
//  PlanPhaseBoard.swift
//  TrainCore
//
//  A custom plan's phase-scoped lifts on the board. A lift that isn't in
//  this week's phase waits in its day's offloaded section, badged with when
//  it joins (`StrengthPlanWeek.joinsLabel`), and comes back to the active
//  lane when its phase starts. The plan only moves cards at a phase
//  boundary, and only those whose membership changed there; inside a phase
//  the athlete's own moves stand, so they can pull a lift in early or
//  offload one on purpose. Every board consumer already ignores offloaded
//  cards, so none of them needs to know about phases. Pure.
//

import Foundation

public enum PlanPhaseBoard {

    /// Moves the plan's cards whose phase membership changed since they
    /// were last placed, and records the phase each card was placed for
    /// (`StrengthExercise.planPhaseIndex`).
    /// - Parameters:
    ///   - cards: Every board card (lanes are renumbered across all of them).
    ///   - planWeek: The active strength plan's week, if any.
    /// - Returns: Whether any card changed.
    @discardableResult
    public static func reconcile(_ cards: [StrengthExercise], planWeek: StrengthPlanWeek?) -> Bool {
        guard let planWeek, let current = planWeek.phaseIndex,
              let items = planWeek.preset.strength?.base else { return false }
        let byID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var changed = false
        for card in cards where planWeek.owns(card) && card.planPhaseIndex != current {
            guard let item = byID[card.planItemID ?? ""] else { continue }
            // A card never placed before was inserted active.
            let wasIn = card.planPhaseIndex.map { item.runs(inPhase: $0) } ?? true
            let isIn = item.runs(inPhase: current)
            if wasIn != isIn {
                StrengthBoardPlanner.move(card, toDay: card.weekdayIndex, offloaded: !isIn, before: nil, in: cards)
            }
            card.planPhaseIndex = current
            changed = true
        }
        return changed
    }
}
