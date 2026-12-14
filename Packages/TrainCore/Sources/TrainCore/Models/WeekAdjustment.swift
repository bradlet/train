//
//  WeekAdjustment.swift
//  TrainCore
//
//  One confirmed This Week Only batch: the week it changed and
//  everything as it was before, so Undo and Restore can put it back exactly.
//  The changes themselves live where they always do: cardio on its
//  `Exercise` rows, strength in `StrengthWeekOverride` and
//  `PlanWeekOverride` rows. CloudKit-safe defaults.
//

import Foundation
import SwiftData

@Model
public final class WeekAdjustment {
    public var id: UUID = UUID()
    /// Midnight on the first day of the week it changed.
    public var weekStart: Date = Date()
    /// When it was confirmed.
    public var createdAt: Date = Date()
    /// JSON of `WeekAdjustmentSnapshot`. Read through `snapshot`.
    public var snapshotData: Data? = nil
    /// Whether Undo or Restore has put it back.
    public var isReverted: Bool = false

    /// Creates an adjustment.
    public init(weekStart: Date, snapshot: WeekAdjustmentSnapshot, createdAt: Date = Date()) {
        self.id = UUID()
        self.weekStart = weekStart
        self.createdAt = createdAt
        self.snapshotData = try? JSONEncoder().encode(snapshot)
    }

    /// Everything as it was before the batch.
    public var snapshot: WeekAdjustmentSnapshot {
        guard let snapshotData, let decoded = try? JSONDecoder().decode(WeekAdjustmentSnapshot.self, from: snapshotData) else {
            return WeekAdjustmentSnapshot()
        }
        return decoded
    }
}

/// What a batch changed, as it was before.
public struct WeekAdjustmentSnapshot: Codable, Equatable, Sendable {
    /// Cardio sessions the batch edited, moved or removed.
    public var sessions: [CardioSessionSnapshot] = []
    /// Card placements this week before the batch (`nil` fields: no override).
    public var placements: [PlacementSnapshot] = []
    /// Plan-card week overrides before the batch.
    public var prescriptions: [PrescriptionSnapshot] = []
    /// Week-only cards the batch added, which a revert removes.
    public var addedCardIDs: [UUID] = []
    /// Sessions the batch added, which a revert removes unless recorded.
    public var addedSessionIDs: [UUID] = []

    /// An empty snapshot.
    public init(sessions: [CardioSessionSnapshot] = [], placements: [PlacementSnapshot] = [], prescriptions: [PrescriptionSnapshot] = [],
                addedCardIDs: [UUID] = [], addedSessionIDs: [UUID] = []) {
        self.sessions = sessions
        self.placements = placements
        self.prescriptions = prescriptions
        self.addedCardIDs = addedCardIDs
        self.addedSessionIDs = addedSessionIDs
    }

    private enum CodingKeys: String, CodingKey {
        case sessions, placements, prescriptions, addedCardIDs, addedSessionIDs
    }

    /// Decodes a snapshot; one stored before additions existed has none.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        sessions = try container.decodeIfPresent([CardioSessionSnapshot].self, forKey: .sessions) ?? []
        placements = try container.decodeIfPresent([PlacementSnapshot].self, forKey: .placements) ?? []
        prescriptions = try container.decodeIfPresent([PrescriptionSnapshot].self, forKey: .prescriptions) ?? []
        addedCardIDs = try container.decodeIfPresent([UUID].self, forKey: .addedCardIDs) ?? []
        addedSessionIDs = try container.decodeIfPresent([UUID].self, forKey: .addedSessionIDs) ?? []
    }
}

/// A cardio session as it was, enough to put it back or recreate it.
public struct CardioSessionSnapshot: Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var typeRaw: String
    public var durationSeconds: Int
    public var distanceMiles: Double
    public var notes: String
    public var date: Date
    public var isKeyWorkout: Bool
    public var isOptional: Bool
    public var countsTowardTraining: Bool
    public var seriesID: UUID?
    public var planID: UUID?
    public var planWeekIndex: Int?
    public var planDayOffset: Int?

    /// Snapshots a session.
    public init(_ exercise: Exercise) {
        id = exercise.id
        name = exercise.name
        typeRaw = exercise.type.rawValue
        durationSeconds = exercise.durationSeconds
        distanceMiles = exercise.distanceMiles
        notes = exercise.notes
        date = exercise.date
        isKeyWorkout = exercise.isKeyWorkout
        isOptional = exercise.isOptional
        countsTowardTraining = exercise.countsTowardTraining
        seriesID = exercise.seriesID
        planID = exercise.planID
        planWeekIndex = exercise.planWeekIndex
        planDayOffset = exercise.planDayOffset
    }

    /// Writes these values back onto a session.
    public func restore(onto exercise: Exercise) {
        exercise.name = name
        exercise.type = ExerciseType(rawValue: typeRaw) ?? exercise.type
        exercise.durationSeconds = durationSeconds
        exercise.distanceMiles = distanceMiles
        exercise.notes = notes
        exercise.date = date
        exercise.isKeyWorkout = isKeyWorkout
        exercise.isOptional = isOptional
        exercise.countsTowardTraining = countsTowardTraining
        exercise.seriesID = seriesID
        exercise.planID = planID
        exercise.planWeekIndex = planWeekIndex
        exercise.planDayOffset = planDayOffset
    }
}

/// A card's this-week placement before a batch; both `nil`/false = none.
public struct PlacementSnapshot: Codable, Equatable, Sendable {
    public var cardID: UUID
    /// Whether an override row existed.
    public var existed: Bool
    public var weekdayIndex: Int?
    public var skipped: Bool

    /// A snapshot.
    public init(cardID: UUID, existed: Bool, weekdayIndex: Int? = nil, skipped: Bool = false) {
        self.cardID = cardID
        self.existed = existed
        self.weekdayIndex = weekdayIndex
        self.skipped = skipped
    }
}

/// A plan card's one-week override before a batch.
public struct PrescriptionSnapshot: Codable, Equatable, Sendable {
    public var planID: UUID
    public var itemID: String
    public var weekIndex: Int
    /// Whether an override row existed.
    public var existed: Bool
    public var sets: Int?
    public var reps: Int?
    public var target: Double?
    public var skipped: Bool

    /// A snapshot.
    public init(planID: UUID, itemID: String, weekIndex: Int, existed: Bool,
                sets: Int? = nil, reps: Int? = nil, target: Double? = nil, skipped: Bool = false) {
        self.planID = planID
        self.itemID = itemID
        self.weekIndex = weekIndex
        self.existed = existed
        self.sets = sets
        self.reps = reps
        self.target = target
        self.skipped = skipped
    }
}
