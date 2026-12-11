//
//  HybridPlanCoupling.swift
//  TrainCore
//
//  Hybrid plans (#34): cardio and strength on one week axis with one set of
//  phases. Strength follows the opinionated coupling in TRAINING_PLANS.md §7
//  (maintenance at peak, one light day in the taper, a primer in race week)
//  unless a preset says otherwise; light weeks are shared. A strength plan
//  can attach to a running cardio plan: it adopts that plan's weeks and
//  phases, and its lift days are arranged around the plan's key sessions
//  with the #25 placement rules.
//

import Foundation

public enum HybridPlanCoupling {

    /// Strength's default rule per phase when a plan has cardio too.
    public static let defaultRules: [PlanPhaseName: PhaseStrengthRule] = [
        .peak: .maintain,
        .taper: .lightOnce,
        .race: .primerOnly,
    ]

    /// A strength preset re-cast onto a cardio preset's arc: the cardio
    /// plan's length, phases and light weeks; the strength preset's own
    /// phase rules over the hybrid defaults.
    public static func attach(strength: PlanPreset, to cardio: PlanPreset) -> PlanPreset {
        var merged = strength
        merged.lengthWeeks = cardio.lengthWeeks
        merged.phases = cardio.phases
        merged.lightWeeks = cardio.lightWeeks
        merged.anchor = .start
        var rules = Dictionary(uniqueKeysWithValues: defaultRules.map { ($0.key.rawValue, $0.value) })
        for (phase, rule) in strength.strength?.phaseRules ?? [:] { rules[phase] = rule }
        merged.strength?.phaseRules = rules
        return merged
    }

    /// Each weekday's cardio class (index = weekday, Sunday=0) in a plan's
    /// representative week: the first full (non-light) week of its build
    /// phase, else its first week.
    public static func representativeClasses(_ preset: PlanPreset, rotation: Int, firstWeekday: Int) -> [CardioDayClass] {
        let weeks = preset.isSteady ? 1 : preset.lengthWeeks
        let build = (0..<weeks).first { preset.phase(forWeek: $0)?.name == .build && !preset.isLightWeek($0) } ?? 0
        var classes = Array(repeating: CardioDayClass.rest, count: 7)
        for session in preset.cardioSessions(forWeek: build) {
            let day = PlanMaterializer.weekdayIndex(dayOffset: ((session.day + rotation) % 7 + 7) % 7, firstWeekday: firstWeekday)
            if session.key == true { classes[day] = .key } else if classes[day] == .rest { classes[day] = .easy }
        }
        return classes
    }

    /// Moves a layout's lift days (whole lanes) so lower-body days avoid
    /// the plan's key sessions, keeping pinned weekdays fixed. Unchanged
    /// when nothing beats the authored layout.
    public static func arranged(
        _ cards: [ProposedCard],
        cardio: [CardioDayClass],
        strategy: KeyDayStrategy,
        pinned: Set<Int>,
        groups: [String: MovementGroup],
        library: [String: LibraryExercise]
    ) -> [ProposedCard] {
        let loads = PlacementRules.laneLoads(cards.map(PlanPreview.transientCard), groups: groups, library: library)
        guard let proposal = WeekArranger.propose(loads: loads, cardio: cardio, pinned: pinned, strategy: strategy) else { return cards }
        return cards.map { card in
            ProposedCard(
                id: card.id, weekdayIndex: proposal.destination[card.weekdayIndex], name: card.name,
                libraryExerciseID: card.libraryExerciseID, groupID: card.groupID, muscleGroup: card.muscleGroup,
                metric: card.metric, sets: card.sets, reps: card.reps,
                target: card.target, notes: card.notes, isOptional: card.isOptional, superset: card.superset
            )
        }
    }

    /// The preset and layout of a strength preset attached to a running
    /// cardio plan, or `nil` when either side can't take part.
    public static func attachedLayout(
        strength: PlanPreset,
        parent: TrainingPlan,
        firstWeekday: Int,
        strategy: KeyDayStrategy,
        pinned: Set<Int>,
        groups: [String: MovementGroup],
        library: [String: LibraryExercise]
    ) -> (preset: PlanPreset, layout: PlanLayout)? {
        // A plan with phase-scoped lifts keeps its own phases: re-cast onto
        // the cardio plan's, its phase indices would point at the wrong weeks.
        guard strength.disciplines == [.strength], !strength.hasPhaseChanges,
              let cardio = parent.preset, cardio.cardio != nil,
              parent.disciplines == [.cardio] else { return nil }
        let merged = attach(strength: strength, to: cardio)
        let cards = PlanMaterializer.cards(merged, rotation: 0, firstWeekday: firstWeekday, library: library, groups: groups)
        let classes = representativeClasses(cardio, rotation: parent.rotation, firstWeekday: firstWeekday)
        let layout = PlanLayout(
            startDate: parent.startDate,
            lengthWeeks: parent.lengthWeeks,
            rotation: 0,
            sessions: [],
            cards: arranged(cards, cardio: classes, strategy: strategy, pinned: pinned, groups: groups, library: library),
            firstWeek: parent.joinedWeek
        )
        return (merged, layout)
    }
}
