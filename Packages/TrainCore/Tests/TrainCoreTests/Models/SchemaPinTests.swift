//
//  SchemaPinTests.swift
//  TrainCoreTests
//

import CoreData
import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Schema Pin Tests

/// Pins the Core Data model CloudKit mirrors: every entity (record type) and
/// stored property (field). A failure means a rename or removal, and a
/// CloudKit-backed store refuses to open after one, crashing the app at
/// launch on every synced install. Adding a property is fine: update the
/// pin. Never rename or remove one (see CLAUDE.md, CloudKit rules).
struct SchemaPinTests {

    /// Entity name → its stored attribute and relationship names.
    static let pinned: [String: [String]] = [
        "AppConfiguration": ["googleSheetsSpreadsheetID", "googleSheetsSyncEnabled", "keyDayStrategyRaw", "keyWorkoutTypesRaw", "pinnedWeekdaysRaw", "trainingExcludedTypesRaw", "useMetricUnits", "weekStartDay"],
        "CustomPlan": ["anchorDate", "createdAt", "id", "kindRaw", "name", "sourcePresetID", "specData", "updatedAt"],
        "Exercise": ["countsTowardMileage", "date", "distanceMiles", "durationSeconds", "id", "importBatchID", "isKeyWorkout", "isOptional", "name", "notes", "planDayOffset", "planID", "planWeekIndex", "seriesID", "type", "workoutData"],
        "FavoriteWorkout": ["countsTowardMileage", "createdAt", "distanceMiles", "durationSeconds", "id", "isKeyWorkout", "name", "sortOrder", "type"],
        "HiddenImport": ["externalID", "hiddenAt", "sourceRaw"],
        "ImportBatch": ["cardioCount", "date", "duplicateCount", "id", "plannedFilledCount", "sourceRaw", "strengthCount"],
        "PlanWeekOverride": ["id", "itemID", "planID", "reps", "sets", "skipped", "target", "weekIndex"],
        "StrengthExercise": ["awaitsBaseline", "groupID", "id", "isOffloaded", "isOptional", "libraryExerciseID", "muscleGroupRaw", "name", "notes", "nudgeSnoozedUntil", "planID", "planItemID", "planPhaseIndex", "plannedReps", "plannedSets", "retiresWithPlanID", "sortOrder", "supersetGroup", "targetValue", "weekOnlyStart", "weekdayIndex"],
        "StrengthLift": ["countsTowardTraining", "createdAt", "defaultMeasurementRaw", "libraryExerciseID", "liftKey", "muscleGroupRaw", "name", "primaryMetricRaw"],
        "StrengthRecord": ["date", "externalID", "id", "importBatchID", "isLight", "liftKey", "measurementRaw", "metricRaw", "notes", "planID", "planWeekIndex", "sets", "slotID", "value"],
        "StrengthTargetChange": ["date", "id", "liftKey", "metricRaw", "slotID", "value"],
        "StrengthWeekOverride": ["cardID", "id", "skipped", "weekStart", "weekdayIndex"],
        "TrainingPlan": ["appliedAt", "appliedSpecData", "disciplinesRaw", "id", "joinedWeek", "lengthWeeks", "mileageNudgeSnoozedUntil", "name", "parentPlanID", "presetID", "raceDate", "rotation", "shiftsData", "specData", "startDate", "statusRaw"],
        "UserLibraryExercise": ["commonMistakesData", "createdAt", "cuesData", "details", "difficulty", "equipment", "id", "muscleGroupRaw", "name", "primaryMetricRaw", "secondaryMuscleGroupsData", "stepsData"],
        "WeekAdjustment": ["createdAt", "id", "isReverted", "snapshotData", "weekStart"],
        "UserMovementGroup": ["blockAnchor", "blockWeeks", "createdAt", "groupID", "heldBlockIndex", "heldLiftKey", "isTombstone", "membersData", "name", "patternRaw", "pausedLiftKeysData", "rotationModeRaw"],
    ]

    @Test func entitiesAndPropertiesMatchThePin() throws {
        let model = try #require(NSManagedObjectModel.makeManagedObjectModel(for: TrainSchema.modelTypes))
        var actual: [String: [String]] = [:]
        for entity in model.entities {
            actual[entity.name ?? ""] = entity.propertiesByName.keys.sorted()
        }
        #expect(actual == Self.pinned)
    }
}
