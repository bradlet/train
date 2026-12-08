//
//  PlanPhaseBoard.swift
//  TrainCore
//
//  A custom plan's phase-scoped lifts on the board. A lift that isn't in
//  this week's phase waits in its day's offloaded section, badged with when
//  it joins (`StrengthPlanWeek.joinsLabel`). When its phase ends it moves
//  there by itself (dropping work never needs a go-ahead). When its phase
//  starts it stays offloaded, flagged as **waiting**, until the athlete
//  adds it: the plan never puts work into the week on its own. The plan
//  only acts at a phase boundary, and only on cards whose membership
//  changed; any move the athlete makes settles the card for the phase
//  (`settle`), so their choices stand. Every board consumer already ignores
//  offloaded cards, so none of them needs to know about phases. Pure.
//

import Foundation

public enum PlanPhaseBoard {

    /// Moves the plan's cards out of the week when their phase ended, and
    /// records the phase each card was placed for
    /// (`StrengthExercise.planPhaseIndex`). A lift whose phase started is
    /// left offloaded and unsettled: it is waiting (`isWaiting`).
    /// - Parameters:
    ///   - cards: Every board card (lanes are renumbered across all of them).
    ///   - planWeek: The week that places phase-scoped lifts, if any.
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
            if wasIn && !isIn {
                if !card.isOffloaded {
                    StrengthBoardPlanner.move(card, toDay: card.weekdayIndex, offloaded: true, before: nil, in: cards)
                }
            } else if !wasIn && isIn && card.isOffloaded {
                continue  // waiting for the athlete
            }
            card.planPhaseIndex = current
            changed = true
        }
        return changed
    }

    /// Whether a plan card's phase has started but the athlete hasn't added
    /// it to the week yet.
    public static func isWaiting(_ card: StrengthExercise, planWeek: StrengthPlanWeek?) -> Bool {
        guard let planWeek, planWeek.owns(card), card.isOffloaded,
              let current = planWeek.phaseIndex, card.planPhaseIndex != current,
              let item = planWeek.preset.strength?.base.first(where: { $0.id == card.planItemID }),
              item.runs(inPhase: current) else { return false }
        return !(card.planPhaseIndex.map { item.runs(inPhase: $0) } ?? true)
    }

    /// Whether the plan parked a card in Offloaded and the athlete never
    /// added it: it's out of this phase, or waiting. Removed when the plan
    /// is stopped or settled. A lift the athlete offloaded themselves, in
    /// its phase, isn't parked.
    public static func isParked(_ card: StrengthExercise, planWeek: StrengthPlanWeek?) -> Bool {
        guard let planWeek, planWeek.owns(card), card.isOffloaded, let current = planWeek.phaseIndex,
              let item = planWeek.preset.strength?.base.first(where: { $0.id == card.planItemID }) else { return false }
        return !item.runs(inPhase: current) || isWaiting(card, planWeek: planWeek)
    }

    /// The waiting cards to invite in, in board order (day, then
    /// position). None once the plan is past its end or in a gap
    /// (`isHeld`): there's no phase to join, and Settle removes them.
    public static func waiting(_ cards: [StrengthExercise], planWeek: StrengthPlanWeek?) -> [StrengthExercise] {
        guard planWeek?.isHeld != true else { return [] }
        return cards.filter { isWaiting($0, planWeek: planWeek) }
            .sorted { ($0.weekdayIndex, $0.sortOrder) < ($1.weekdayIndex, $1.sortOrder) }
    }

    /// "Build starts: 2 lifts are ready to add", or `nil` with none waiting.
    public static func waitingMessage(count: Int, planWeek: StrengthPlanWeek?) -> String? {
        guard count > 0, let planWeek, let current = planWeek.phaseIndex,
              let phase = PlanPhase.label(at: current, in: planWeek.preset.phases) else { return nil }
        return "\(phase) starts: \(count) lift\(count == 1 ? " is" : "s are") ready to add"
    }

    /// The waiting card's badge: "New in Build".
    public static func waitingLabel(planWeek: StrengthPlanWeek?) -> String? {
        guard let planWeek, let current = planWeek.phaseIndex,
              let phase = PlanPhase.label(at: current, in: planWeek.preset.phases) else { return nil }
        return "New in \(phase)"
    }

    /// Adds a waiting card to the end of its day's active lane.
    public static func add(_ card: StrengthExercise, in cards: [StrengthExercise], planWeek: StrengthPlanWeek?) {
        StrengthBoardPlanner.move(card, toDay: card.weekdayIndex, offloaded: false, before: nil, in: cards)
        settle(card, planWeek: planWeek)
    }

    /// Records that the athlete placed a plan card for this phase (any
    /// move, add or offload), so the plan leaves it alone until the next
    /// boundary.
    public static func settle(_ card: StrengthExercise, planWeek: StrengthPlanWeek?) {
        guard let planWeek, planWeek.owns(card), let current = planWeek.phaseIndex else { return }
        card.planPhaseIndex = current
    }
}
