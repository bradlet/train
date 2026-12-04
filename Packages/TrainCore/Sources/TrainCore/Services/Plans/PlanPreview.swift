//
//  PlanPreview.swift
//  TrainCore
//
//  What a plan would look like over the athlete's own calendar (#38): for
//  each day of a previewed week, what's already there, what the plan would
//  add, and neutral notes where they meet (a session already on that day,
//  or a placement rule from #25 the combined week would trip). Pure.
//

import Foundation

/// One previewed day.
public struct PlanPreviewDay: Identifiable {
    public var id: Date { date }
    public let date: Date
    /// Cardio already on the calendar.
    public let existing: [Exercise]
    /// The athlete's active strength cards on that weekday.
    public let existingLifts: [StrengthExercise]
    /// Sessions the plan would add.
    public let proposed: [ProposedSession]
    /// Board cards the plan would add (or take over) on that weekday.
    public let proposedLifts: [ProposedCard]
    /// Neutral notes, e.g. "You already have a session".
    public let notes: [String]

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        date: Date,
        existing: [Exercise],
        existingLifts: [StrengthExercise],
        proposed: [ProposedSession],
        proposedLifts: [ProposedCard],
        notes: [String]
    ) {
        self.date = date
        self.existing = existing
        self.existingLifts = existingLifts
        self.proposed = proposed
        self.proposedLifts = proposedLifts
        self.notes = notes
    }
}

/// A proposed session placed on the monthly calendar as a ghost dot.
extension ProposedSession: CalendarDisplayable {
    public var displayDate: Date { date }
    public var isProposed: Bool { true }
}

public enum PlanPreview {

    /// Note for a day where the plan adds cardio beside the athlete's own.
    public static let alreadyBusy = "You already have a session this day"

    /// The plan's week starts to page through, from the week the athlete
    /// joins at (a steady plan: its horizon).
    public static func weekStarts(_ layout: PlanLayout) -> [Date] {
        let count = layout.lengthWeeks > 0 ? layout.lengthWeeks : PlanMaterializer.steadyHorizonWeeks
        return (min(layout.firstWeek, count)..<count).map { PlanCalendar.adding(days: 7 * $0, to: layout.startDate) }
    }

    /// Previews one week of a plan over the athlete's calendar and board.
    /// - Parameters:
    ///   - weekStart: The first day of the week to show.
    ///   - layout: The plan's layout.
    ///   - existing: The athlete's cardio exercises.
    ///   - board: The athlete's strength cards.
    ///   - strategy: The athlete's key-day strategy.
    ///   - groups: Movement groups by id.
    ///   - library: Library entries by id.
    public static func week(
        starting weekStart: Date,
        layout: PlanLayout,
        existing: [Exercise],
        board: [StrengthExercise],
        strategy: KeyDayStrategy,
        groups: [String: MovementGroup],
        library: [String: LibraryExercise]
    ) -> [PlanPreviewDay] {
        let days = (0..<7).map { PlanCalendar.adding(days: $0, to: weekStart.startOfDay) }
        let calendar = PlanCalendar(startDate: layout.startDate, lengthWeeks: layout.lengthWeeks)
        let inPlan = calendar.weekIndex(containing: weekStart) != nil || layout.lengthWeeks <= 0 && weekStart >= layout.startDate
        let liftsThisWeek = inPlan ? layout.cards : []
        let ownLanes = board.filter { !$0.isOffloaded }

        // The combined week, for the placement rules (index = weekday, Sunday=0).
        var cardio = Array(repeating: CardioDayClass.rest, count: 7)
        for day in days {
            let index = day.weekdayIndex
            let sessions = existing.filter { $0.date.isSameDay(as: day) }.map(\.isKeyWorkout)
                + layout.sessions.filter { $0.date.isSameDay(as: day) }.map(\.isKey)
            if sessions.contains(true) { cardio[index] = .key } else if !sessions.isEmpty { cardio[index] = .easy }
        }
        let combinedCards = ownLanes + liftsThisWeek.map(transientCard)
        let loads = PlacementRules.laneLoads(combinedCards, groups: groups, library: library)
        let conflicts = PlacementRules.conflicts(loads, cardio: cardio, strategy: strategy)

        return days.map { day in
            let index = day.weekdayIndex
            let own = existing.filter { $0.date.isSameDay(as: day) }
            let proposed = layout.sessions.filter { $0.date.isSameDay(as: day) }
            let proposedLifts = liftsThisWeek.filter { $0.weekdayIndex == index }
            var notes: [String] = []
            if !own.isEmpty && !proposed.isEmpty { notes.append(alreadyBusy) }
            if !proposedLifts.isEmpty || !proposed.isEmpty, let conflict = conflicts[index] { notes.append(conflict) }
            return PlanPreviewDay(
                date: day,
                existing: own,
                existingLifts: ownLanes.filter { $0.weekdayIndex == index }.sorted { $0.sortOrder < $1.sortOrder },
                proposed: proposed,
                proposedLifts: proposedLifts,
                notes: notes
            )
        }
    }

    /// How many plan days land where the athlete already has cardio.
    public static func busyDays(_ layout: PlanLayout, existing: [Exercise]) -> Int {
        Set(layout.sessions.map { $0.date.startOfDay }).filter { day in
            existing.contains { $0.date.isSameDay(as: day) }
        }.count
    }

    /// A throwaway card for running the placement rules on a proposed card.
    public static func transientCard(_ proposed: ProposedCard) -> StrengthExercise {
        StrengthExercise(
            name: proposed.name,
            libraryExerciseID: proposed.libraryExerciseID,
            muscleGroup: proposed.muscleGroup,
            weekdayIndex: proposed.weekdayIndex,
            groupID: proposed.groupID
        )
    }
}
