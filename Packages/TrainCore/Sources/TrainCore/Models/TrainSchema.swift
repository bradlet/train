//
//  TrainSchema.swift
//  TrainCore
//
//  The SwiftData schema: every persisted model type. The app's
//  ModelContainerFactory builds its CloudKit-backed container from this
//  list; tests and previews use the in-memory container below.
//

import Foundation
import SwiftData

/// The app's SwiftData schema.
public enum TrainSchema {

    /// Every persisted model type — the schema, and what CloudKit mirrors.
    public static let modelTypes: [any PersistentModel.Type] = [
        Exercise.self,
        StrengthExercise.self,
        StrengthLift.self,
        StrengthRecord.self,
        UserLibraryExercise.self,
        UserMovementGroup.self,
        StrengthTargetChange.self,
        FavoriteWorkout.self,
        ImportBatch.self,
        HiddenImport.self,
        TrainingPlan.self,
        PlanWeekOverride.self,
        StrengthWeekOverride.self,
        WeekAdjustment.self,
        CustomPlan.self,
        AppConfiguration.self,
    ]

    /// The full schema.
    public static var schema: Schema {
        Schema(modelTypes)
    }

    /// Creates an in-memory container for tests, previews and `-uiTestSeed`.
    ///
    /// CloudKit is explicitly off: the app target carries an iCloud
    /// entitlement, and a configuration left at the default `.automatic`
    /// would try to mirror throwaway fixture data to the athlete's private
    /// database.
    /// - Returns: An in-memory ModelContainer with no persistence and no sync.
    public static func makeInMemoryContainer() -> ModelContainer {
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Could not create in-memory ModelContainer: \(error)")
        }
    }
}
