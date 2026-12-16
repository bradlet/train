//
//  StrengthExercise.swift
//  TrainCore
//
//  A strength exercise on the weekly kanban board — a *slot* for a lift.
//  Unlike aerobic `Exercise`, it has NO date: it lives permanently in a
//  day-of-week lane (or that lane's "offloaded" section). Recorded history
//  belongs to the lift (`StrengthLift`, via `liftKey`), not the card, so the
//  same lift on two days shares one history and deleting a card keeps it.
//

import Foundation
import SwiftData

@Model
public final class StrengthExercise {
    /// Stable identifier used for drag-and-drop transfer and list identity.
    public var id: UUID = UUID()
    /// Display name, e.g. "Barbell Bench Press".
    public var name: String = ""
    /// Identifier of the library entry this exercise was added from, or `nil`
    /// for an exercise with no library provenance. Lets us re-resolve library
    /// metadata (description, equipment) without denormalizing all of it.
    public var libraryExerciseID: String? = nil
    /// Raw value of the primary muscle group. Stored as String because
    /// `MuscleGroup`'s custom tolerant `init(from:)` makes SwiftData treat
    /// the enum as a composite Codable attribute, which crashes its encoder
    /// on save. Access through `muscleGroup`, never this.
    private var muscleGroupRaw: String = MuscleGroup.other.rawValue
    /// The day-of-week lane this exercise lives in (Sunday=0 ... Saturday=6).
    public var weekdayIndex: Int = 0
    /// Whether the exercise sits in the lane's lower "offloaded" section —
    /// kept in mind but dragged out of the active plan for the week.
    public var isOffloaded: Bool = false
    /// Position within its lane section (active or offloaded). Lower = higher
    /// on the board. Order matters per swimlane.
    public var sortOrder: Int = 0
    /// Optional user notes for the exercise.
    public var notes: String = ""
    /// Planned number of sets, or `nil` when no plan is set. Plan-only data
    /// for the user's weekly set structure — never part of the recorded
    /// `StrengthWorkout` history.
    public var plannedSets: Int? = nil
    /// Planned reps per set, or `nil` when no plan is set.
    public var plannedReps: Int? = nil
    /// The movement group (#24) this card plans instead of a single lift,
    /// or `nil` for a single-lift card. A group card's `name` and
    /// `muscleGroup` mirror the group; the lift it records is the group's
    /// up-next member (`GroupRotation`), never `liftKey`.
    public var groupID: String? = nil
    /// The card's target (#20, steady plans), in its lift's metric and
    /// internal unit (lb, reps, seconds, miles), or `nil` for a trend-only
    /// lift. Changes are logged as `StrengthTargetChange`s.
    public var targetValue: Double? = nil
    /// "Not yet" on a target nudge hides it until this date.
    public var nudgeSnoozedUntil: Date? = nil
    /// Whether this card is optional (#44): until it's recorded this week
    /// it's left out of what the week asks for (never "still to do").
    public var isOptional: Bool = false
    /// Whether the card waits for its first full session to set its target
    /// (#47, a fresh-start plan). Cleared once a target is set.
    public var awaitsBaseline: Bool = false
    /// The superset this card belongs to (#41): a key shared with its
    /// partners in the same lane, `nil` for a straight-sets card. Shown as
    /// A1/A2… by `Superset.labels`; change it only through `Superset`.
    public var supersetGroup: String? = nil
    /// The applied `TrainingPlan` this card came from (#33), or `nil` for
    /// a card the athlete added (an "extra": a plan doesn't own the board).
    public var planID: UUID? = nil
    /// The preset item this card plans, so its week-by-week prescription
    /// can be computed (`PlanWeekPrescription`).
    public var planItemID: String? = nil
    /// The plan phase (an index into its preset's phases) whose placement
    /// the card last took, or `nil` before the first. `PlanPhaseBoard`
    /// moves a phase-scoped lift only when this changes, so the athlete's
    /// moves inside a phase stand.
    public var planPhaseIndex: Int? = nil
    /// Set on the athlete's own card that a plan starting later replaces:
    /// the plan's id. The card stays in the week until the plan starts,
    /// then `PlanPhaseBoard.retiring` removes it (its records stay with the
    /// lift). Cleared if the plan ends before it starts.
    public var retiresWithPlanID: UUID? = nil
    /// Set on a card added through This Week Only: midnight on the first
    /// day of the only week it belongs to. `StrengthBoardWeek` shows it in
    /// that week alone, and it's removed once the week is over (its records
    /// stay with the lift). `nil` for a template card.
    public var weekOnlyStart: Date? = nil

    /// Primary muscle group, denormalized from the library for card display.
    /// Unknown stored raw values (e.g. synced from a newer app version) read
    /// as `.other`.
    public var muscleGroup: MuscleGroup {
        get { MuscleGroup(rawValue: muscleGroupRaw) ?? .other }
        set { muscleGroupRaw = newValue.rawValue }
    }

    /// The lift this card is a slot for: its history, metric and records
    /// live on the lift under this key, so they outlive the card.
    /// Meaningless for a group card — resolve its member instead.
    public var liftKey: String {
        StrengthLiftKey.make(libraryID: libraryExerciseID, name: name)
    }

    /// Compact plan badge text, e.g. "3×8". `nil` unless both sets and reps
    /// are set.
    public var plannedSummary: String? {
        guard let plannedSets, let plannedReps else { return nil }
        return "\(plannedSets)×\(plannedReps)"
    }

    /// Creates a strength exercise.
    /// - Parameters:
    ///   - name: Display name.
    ///   - libraryExerciseID: Library entry this was added from, if any.
    ///   - muscleGroup: Primary muscle group.
    ///   - weekdayIndex: Day-of-week lane (Sunday=0 ... Saturday=6).
    ///   - isOffloaded: Whether it starts in the offloaded section.
    ///   - sortOrder: Position within the lane section.
    ///   - notes: Optional notes.
    ///   - plannedSets: Planned number of sets, if any.
    ///   - plannedReps: Planned reps per set, if any.
    ///   - groupID: The movement group this card plans, if any.
    public init(
        name: String,
        libraryExerciseID: String? = nil,
        muscleGroup: MuscleGroup = .other,
        weekdayIndex: Int = 0,
        isOffloaded: Bool = false,
        sortOrder: Int = 0,
        notes: String = "",
        plannedSets: Int? = nil,
        plannedReps: Int? = nil,
        groupID: String? = nil
    ) {
        self.id = UUID()
        self.name = name
        self.libraryExerciseID = libraryExerciseID
        self.muscleGroup = muscleGroup
        self.weekdayIndex = weekdayIndex
        self.isOffloaded = isOffloaded
        self.sortOrder = sortOrder
        self.notes = notes
        self.plannedSets = plannedSets
        self.plannedReps = plannedReps
        self.groupID = groupID
    }

    /// Whether this card plans a movement group rather than one lift.
    public var isGroup: Bool { groupID != nil }
}
