//
//  TrainTests.swift
//  TrainTests
//
//  Unit tests for models, extensions, and business logic.
//

import Testing
import CoreData
import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers
import AICoachCore
@testable import Train

// MARK: - ModelContainerFactory Tests

struct ModelContainerFactoryTests {

    /// Sync is Debug-only until #30 deploys the production schema; tests
    /// run a Debug build, so this pins that Debug keeps syncing.
    @Test func cloudKitSyncIsOnInDebugBuilds() {
        #if DEBUG
        #expect(ModelContainerFactory.isCloudKitSyncEnabled)
        #endif
    }

    @Test func schemaCoversEveryModel() {
        let names = Set(ModelContainerFactory.modelTypes.map { String(describing: $0) })
        #expect(names == [
            "Exercise", "StrengthExercise", "StrengthLift", "StrengthRecord",
            "UserLibraryExercise", "UserMovementGroup", "StrengthTargetChange", "FavoriteWorkout", "ImportBatch", "HiddenImport", "TrainingPlan", "PlanWeekOverride", "StrengthWeekOverride", "WeekAdjustment", "CustomPlan", "AppConfiguration",
        ])
    }

    /// CloudKit's production schema accepts only optional or defaulted
    /// attributes, no uniqueness constraints and optional relationships.
    @Test func schemaMeetsCloudKitRules() throws {
        let model = try #require(NSManagedObjectModel.makeManagedObjectModel(for: ModelContainerFactory.modelTypes))
        #expect(model.entities.count == ModelContainerFactory.modelTypes.count)
        for entity in model.entities {
            let name = entity.name ?? "?"
            #expect(entity.uniquenessConstraints.isEmpty, "\(name) has a uniqueness constraint")
            for attribute in entity.attributesByName.values {
                #expect(
                    attribute.isOptional || attribute.defaultValue != nil,
                    "\(name).\(attribute.name) needs a default or must be optional"
                )
            }
            for relationship in entity.relationshipsByName.values {
                #expect(relationship.isOptional, "\(name).\(relationship.name) must be optional")
            }
        }
    }


    @Test func previewContainerIsInMemoryAndNeverSyncs() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let config = try #require(container.configurations.first)
        #expect(config.isStoredInMemoryOnly)
        // Fixture data must never mirror to the athlete's iCloud database.
        #expect(config.cloudKitContainerIdentifier == nil)
    }
}

// MARK: - ExerciseDragItem Tests

struct ExerciseDragItemTests {

    @Test func codableRoundTrip() throws {
        let id = UUID()
        let item = ExerciseDragItem(exerciseID: id)
        let data = try JSONEncoder().encode(item)
        let decoded = try JSONDecoder().decode(ExerciseDragItem.self, from: data)
        #expect(decoded.exerciseID == id)
    }
}

// MARK: - Coach Type Conversion Tests

struct CoachTypeConversionTests {

    @Test func workoutConversionPreservesAllFields() {
        // CoachWorkout(from:) now takes a completed Exercise: date/type come
        // from the exercise, metrics/RPE/notes from its nested workout.
        let date = Date()
        let exercise = Exercise(
            name: "Morning Run",
            type: .tempoRun,
            durationSeconds: 2400,
            distanceMiles: 5.0,
            date: date,
            workout: Workout(
                durationSeconds: 2400,
                distanceMiles: 5.0,
                notes: "felt great",
                perceivedExertion: 7
            )
        )
        let coachWorkout = CoachWorkout(from: exercise)
        #expect(coachWorkout.date == date)
        #expect(coachWorkout.type == .tempoRun)
        #expect(coachWorkout.distanceMiles == 5.0)
        #expect(coachWorkout.durationSeconds == 2400)
        #expect(coachWorkout.perceivedExertion == 7)
        #expect(coachWorkout.notes == "felt great")
    }

    @Test func workoutConversionLeavesExertionNilWhenUnrated() {
        let exercise = Exercise(
            name: "Morning Run",
            type: .easyRun,
            durationSeconds: 2400,
            distanceMiles: 5.0,
            date: Date(),
            workout: Workout(durationSeconds: 2400, distanceMiles: 5.0)
        )
        let coachWorkout = CoachWorkout(from: exercise)
        #expect(coachWorkout.perceivedExertion == nil)
        #expect(coachWorkout.feeling == nil)
    }

    @Test func exerciseConversionPreservesAllFields() {
        let date = Date()
        let exercise = Exercise(
            name: "Long Run",
            type: .longRun,
            durationSeconds: 3600,
            distanceMiles: 10.0,
            date: date
        )
        let coachExercise = CoachExercise(from: exercise)
        #expect(coachExercise.scheduledDate == date)
        #expect(coachExercise.type == .longRun)
        #expect(coachExercise.distanceMiles == 10.0)
        #expect(coachExercise.durationSeconds == 3600)
    }

    @Test func exerciseTypeConversionAllCases() {
        for appType in ExerciseType.allCases {
            let coachType = CoachExerciseType(from: appType)
            #expect(coachType.rawValue == appType.rawValue)
        }
    }

    @Test func muscleGroupConversionRoundTripsAllCases() {
        for appGroup in MuscleGroup.allCases {
            let coachGroup = CoachMuscleGroup(from: appGroup)
            #expect(coachGroup.rawValue == appGroup.rawValue)
            #expect(MuscleGroup(from: coachGroup) == appGroup)
        }
    }
}

// MARK: - Stub AI Coach Service Tests

struct StubAICoachServiceTests {

    @Test func stubReturnsNonEmptyNarrative() async throws {
        let service = StubAICoachService()
        let request = CoachingRequest(
            recentWorkouts: [],
            upcomingExercises: [],
            useMetricUnits: false
        )
        let response = try await service.suggestAdaptations(request)
        #expect(!response.narrative.isEmpty)
    }

    @Test func stubStreamsAllChunks() async throws {
        let service = StubAICoachService(narrative: "hello coach")
        let request = CoachingRequest(
            recentWorkouts: [],
            upcomingExercises: [],
            useMetricUnits: false
        )
        var assembled = ""
        for try await chunk in service.streamSuggestion(request) {
            assembled += chunk
        }
        #expect(assembled == "hello coach")
    }
}

// MARK: - HealthKit Import Tests

import HealthKit

struct HealthKitImportTests {

    // MARK: Activity type mapping

    @Test func mapsRunningActivityTypeToRun() {
        #expect(HealthKitWorkoutMapper.exerciseType(for: .running) == .run)
    }

    @Test func mapsWalkingActivityTypeToWalk() {
        #expect(HealthKitWorkoutMapper.exerciseType(for: .walking) == .walk)
    }

    @Test func mapsCyclingActivityTypeToBike() {
        #expect(HealthKitWorkoutMapper.exerciseType(for: .cycling) == .bike)
    }

    @Test func mapsSwimmingActivityTypeToSwim() {
        #expect(HealthKitWorkoutMapper.exerciseType(for: .swimming) == .swim)
    }

    @Test func mapsHikingActivityTypeToHike() {
        #expect(HealthKitWorkoutMapper.exerciseType(for: .hiking) == .hike)
    }

    @Test func mapsEllipticalActivityTypeToElliptical() {
        #expect(HealthKitWorkoutMapper.exerciseType(for: .elliptical) == .elliptical)
    }

    @Test func mapsUnknownActivityTypeToOther() {
        #expect(HealthKitWorkoutMapper.exerciseType(for: .americanFootball) == .other)
        #expect(HealthKitWorkoutMapper.exerciseType(for: .yoga) == .other)
        #expect(HealthKitWorkoutMapper.exerciseType(for: .traditionalStrengthTraining) == .other)
    }

    // MARK: DTO → Exercise

    /// Builds a canonical DTO for the mapping tests so assertions aren't
    /// polluted with boilerplate.
    private func makeDTO(
        id: String = "dto-1",
        activityType: HKWorkoutActivityType = .running,
        startDate: Date = Date(timeIntervalSince1970: 1_700_000_000),
        duration: TimeInterval = 1800,
        distanceMiles: Double? = 3.1
    ) -> HealthKitWorkout {
        HealthKitWorkout(
            id: id,
            activityType: activityType,
            startDate: startDate,
            duration: duration,
            distanceMiles: distanceMiles
        )
    }

    @Test func toExerciseSetsAppleHealthSource() {
        let exercise = HealthKitWorkoutMapper.toExercise(makeDTO())
        #expect(exercise.isCompleted == true)
        #expect(exercise.workout?.source == "Apple Exercise App")
        #expect(exercise.workout?.workoutSource == .appleHealth)
    }

    @Test func importedWorkoutIsUnrated() {
        // Health carries no subjective ratings — both stay nil until the
        // athlete rates the workout in the app.
        let exercise = HealthKitWorkoutMapper.toExercise(makeDTO())
        #expect(exercise.workout?.feeling == nil)
        #expect(exercise.workout?.perceivedExertion == nil)
    }

    @Test func toExercisePreservesExternalID() {
        let exercise = HealthKitWorkoutMapper.toExercise(makeDTO(id: "hk-uuid-xyz"))
        #expect(exercise.workout?.externalID == "hk-uuid-xyz")
    }

    @Test func toExerciseHandlesNilDistance() {
        let exercise = HealthKitWorkoutMapper.toExercise(
            makeDTO(activityType: .elliptical, distanceMiles: nil)
        )
        #expect(exercise.workout?.distanceMiles == 0.0)
        #expect(exercise.type == .elliptical)
    }

    @Test func toExerciseCopiesDateAndDuration() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let exercise = HealthKitWorkoutMapper.toExercise(
            makeDTO(startDate: start, duration: 2700.5)
        )
        #expect(exercise.date == start)
        #expect(exercise.workout?.durationSeconds == 2700)
    }

    @Test func toExerciseNamesExerciseAfterExerciseType() {
        let exercise = HealthKitWorkoutMapper.toExercise(makeDTO(activityType: .cycling))
        #expect(exercise.name == ExerciseType.bike.rawValue)
    }

    @Test func toExerciseCopiesDistanceFromDTO() {
        let exercise = HealthKitWorkoutMapper.toExercise(makeDTO(distanceMiles: 5.25))
        #expect(exercise.workout?.distanceMiles == 5.25)
    }

    // MARK: Stub service

    @Test func stubServiceReturnsFixtures() async throws {
        let stub = StubHealthKitImportService()
        try await stub.requestAuthorization()
        let fetched = try await stub.fetchRecentWorkouts(
            since: Date.distantPast,
            limit: 100
        )
        #expect(fetched.count == stub.fixtures.count)
        #expect(!fetched.isEmpty)
    }

    @Test func stubServiceRespectsLimit() async throws {
        let stub = StubHealthKitImportService()
        let fetched = try await stub.fetchRecentWorkouts(
            since: Date.distantPast,
            limit: 2
        )
        #expect(fetched.count == 2)
    }

    @Test func stubServiceFiltersBySinceDate() async throws {
        let stub = StubHealthKitImportService()
        // Fixtures span roughly the last 10 days; filter to last 2 days.
        let fetched = try await stub.fetchRecentWorkouts(
            since: Date().addingTimeInterval(-2 * 86400),
            limit: 100
        )
        // At least the -1 day run fixture should survive; the 10-day elliptical should not.
        #expect(fetched.contains(where: { $0.id == "stub-run-1" }))
        #expect(!fetched.contains(where: { $0.id == "stub-elliptical-1" }))
    }

    @Test func stubServiceReturnsNewestFirst() async throws {
        let stub = StubHealthKitImportService()
        let fetched = try await stub.fetchRecentWorkouts(
            since: Date.distantPast,
            limit: 100
        )
        let dates = fetched.map { $0.startDate }
        #expect(dates == dates.sorted(by: >))
    }
}

// MARK: - Workout Detail Edit Tests

struct WorkoutDetailEditTests {

    /// Creates a fresh in-memory context for each test. Follows the same
    /// pattern as `ExerciseModelTests` — a detached `ModelContext` so tests
    /// don't touch `container.mainContext` (which is `@MainActor`-isolated
    /// and incompatible with Swift Testing's parallel execution).
    private func makeContext() -> ModelContext {
        let container = ModelContainerFactory.makePreviewContainer()
        return ModelContext(container)
    }

    @Test func applyRewritesAllMutableFields() throws {
        let context = makeContext()
        let exercise = Exercise(
            name: "Original",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            notes: "planned notes",
            date: Date(timeIntervalSince1970: 1_700_000_000),
            workout: Workout(
                durationSeconds: 1800,
                distanceMiles: 3.0,
                notes: "original notes",
                perceivedExertion: 4
            )
        )
        context.insert(exercise)

        let newDate = Date(timeIntervalSince1970: 1_710_000_000)
        let edits = WorkoutEditor.EditedValues(
            name: "Edited Name",
            type: .tempoRun,
            durationSeconds: 2700,
            distanceMiles: 6.2,
            plannedDurationSeconds: 2400,
            plannedDistanceMiles: 5.0,
            date: newDate,
            notes: "edited notes",
            perceivedExertion: 9
        )
        WorkoutEditor.apply(edits, to: exercise)

        // Identity fields rewritten on the exercise.
        #expect(exercise.name == "Edited Name")
        #expect(exercise.type == .tempoRun)
        #expect(exercise.date == newDate)
        // Recorded actuals rebuilt on the nested workout.
        #expect(exercise.workout?.durationSeconds == 2700)
        #expect(exercise.workout?.distanceMiles == 6.2)
        #expect(exercise.workout?.notes == "edited notes")
        #expect(exercise.workout?.perceivedExertion == 9)
        // Planned target metrics rewritten on the exercise (unified editor).
        #expect(exercise.durationSeconds == 2400)
        #expect(exercise.distanceMiles == 5.0)
    }

    @Test func applyWritesPlannedTargetsIndependentlyOfActuals() throws {
        let context = makeContext()
        let exercise = Exercise(
            name: "Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date(timeIntervalSince1970: 1_700_000_000),
            workout: Workout(durationSeconds: 1750, distanceMiles: 3.4, notes: "n", perceivedExertion: 5)
        )
        context.insert(exercise)

        // Only the planned targets change; actuals repeat their current values.
        let edits = WorkoutEditor.EditedValues(
            name: exercise.name,
            type: exercise.type,
            durationSeconds: 1750,
            distanceMiles: 3.4,
            plannedDurationSeconds: 3600,
            plannedDistanceMiles: 6.0,
            date: exercise.date,
            notes: "n",
            perceivedExertion: 5
        )
        WorkoutEditor.apply(edits, to: exercise)

        #expect(exercise.durationSeconds == 3600)
        #expect(exercise.distanceMiles == 6.0)
        #expect(exercise.workout?.durationSeconds == 1750)
        #expect(exercise.workout?.distanceMiles == 3.4)
        #expect(exercise.workout?.notes == "n")
        #expect(exercise.workout?.perceivedExertion == 5)
    }

    @Test func applyWritesCountsTowardMileage() throws {
        let context = makeContext()
        let exercise = Exercise(
            name: "Walk",
            type: .other,
            durationSeconds: 1800,
            distanceMiles: 1.5,
            date: Date(timeIntervalSince1970: 1_700_000_000),
            workout: Workout(durationSeconds: 1800, distanceMiles: 1.5)
        )
        context.insert(exercise)
        #expect(exercise.countsTowardTraining == true)

        var edits = WorkoutEditor.EditedValues(
            name: exercise.name,
            type: exercise.type,
            durationSeconds: 1800,
            distanceMiles: 1.5,
            plannedDurationSeconds: 1800,
            plannedDistanceMiles: 1.5,
            date: exercise.date,
            notes: "",
            perceivedExertion: nil,
            countsTowardTraining: false
        )
        WorkoutEditor.apply(edits, to: exercise)
        #expect(exercise.countsTowardTraining == false)

        // Toggling back on through another edit restores counting.
        edits.countsTowardTraining = true
        WorkoutEditor.apply(edits, to: exercise)
        #expect(exercise.countsTowardTraining == true)
    }

    @Test func applyWritesBothRatings() throws {
        let context = makeContext()
        let exercise = Exercise(
            name: "Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date(),
            workout: Workout(durationSeconds: 1800, distanceMiles: 3.0)
        )
        context.insert(exercise)

        WorkoutEditor.apply(
            WorkoutEditor.EditedValues(
                name: "Run",
                type: .run,
                durationSeconds: 1800,
                distanceMiles: 3.0,
                plannedDurationSeconds: 1800,
                plannedDistanceMiles: 3.0,
                date: exercise.date,
                notes: "",
                feeling: 2,
                perceivedExertion: 9
            ),
            to: exercise
        )

        #expect(exercise.workout?.feeling == 2)
        #expect(exercise.workout?.perceivedExertion == 9)
    }

    @Test func applyClearsRatingsWhenNil() throws {
        let context = makeContext()
        let exercise = Exercise(
            name: "Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date(),
            workout: Workout(
                durationSeconds: 1800,
                distanceMiles: 3.0,
                feeling: 5,
                perceivedExertion: 3
            )
        )
        context.insert(exercise)

        WorkoutEditor.apply(
            WorkoutEditor.EditedValues(
                name: "Run",
                type: .run,
                durationSeconds: 1800,
                distanceMiles: 3.0,
                plannedDurationSeconds: 1800,
                plannedDistanceMiles: 3.0,
                date: exercise.date,
                notes: "",
                feeling: nil,
                perceivedExertion: nil
            ),
            to: exercise
        )

        #expect(exercise.workout?.feeling == nil)
        #expect(exercise.workout?.perceivedExertion == nil)
    }

    @Test func applyPreservesProvenanceAcrossRatingEdit() throws {
        let context = makeContext()
        let exercise = Exercise(
            name: "Imported",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date(),
            workout: Workout(
                durationSeconds: 1800,
                distanceMiles: 3.0,
                source: WorkoutSource.appleHealth.rawValue,
                externalID: "hk-rating-edit"
            )
        )
        context.insert(exercise)

        WorkoutEditor.apply(
            WorkoutEditor.EditedValues(
                name: "Imported",
                type: .run,
                durationSeconds: 1800,
                distanceMiles: 3.0,
                plannedDurationSeconds: 1800,
                plannedDistanceMiles: 3.0,
                date: exercise.date,
                notes: "",
                feeling: 4,
                perceivedExertion: 6
            ),
            to: exercise
        )

        #expect(exercise.workout?.feeling == 4)
        #expect(exercise.workout?.source == WorkoutSource.appleHealth.rawValue)
        #expect(exercise.workout?.externalID == "hk-rating-edit")
    }

    @Test func removeRecordingClearsWorkoutAndKeepsPlan() throws {
        let context = makeContext()
        let exercise = Exercise(
            name: "Recorded Run",
            type: .tempoRun,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date(timeIntervalSince1970: 1_700_000_000),
            workout: Workout(durationSeconds: 2000, distanceMiles: 4.0, perceivedExertion: 7)
        )
        context.insert(exercise)
        let originalID = exercise.id
        let originalDate = exercise.date

        WorkoutEditor.removeRecording(from: exercise)

        #expect(exercise.workout == nil)
        #expect(exercise.isCompleted == false)
        // Identity and planned targets untouched.
        #expect(exercise.id == originalID)
        #expect(exercise.name == "Recorded Run")
        #expect(exercise.type == .tempoRun)
        #expect(exercise.date == originalDate)
        #expect(exercise.durationSeconds == 1800)
        #expect(exercise.distanceMiles == 3.0)
    }

    @Test func applyPreservesIdAndImportMetadata() throws {
        let context = makeContext()
        let exercise = Exercise(
            name: "Imported",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date(),
            workout: Workout(
                durationSeconds: 1800,
                distanceMiles: 3.0,
                source: WorkoutSource.appleHealth.rawValue,
                externalID: "hk-abc-123"
            )
        )
        context.insert(exercise)
        let originalID = exercise.id

        let edits = WorkoutEditor.EditedValues(
            name: "Renamed",
            type: .easyRun,
            durationSeconds: 2400,
            distanceMiles: 4.0,
            plannedDurationSeconds: 1800,
            plannedDistanceMiles: 3.0,
            date: Date(),
            notes: "",
            perceivedExertion: 6
        )
        WorkoutEditor.apply(edits, to: exercise)

        #expect(exercise.id == originalID)
        // source / externalID survive the edit (import provenance preserved).
        #expect(exercise.workout?.source == WorkoutSource.appleHealth.rawValue)
        #expect(exercise.workout?.externalID == "hk-abc-123")
    }

    @Test func applyPreservesCsvSourceAndExternalID() throws {
        let context = makeContext()
        let exercise = Exercise(
            name: "From CSV",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date(),
            workout: Workout(
                durationSeconds: 1800,
                distanceMiles: 3.0,
                source: WorkoutSource.csv.rawValue,
                externalID: "csv-row-42"
            )
        )
        context.insert(exercise)

        let edits = WorkoutEditor.EditedValues(
            name: "Edited",
            type: .tempoRun,
            durationSeconds: 2400,
            distanceMiles: 4.0,
            plannedDurationSeconds: 1800,
            plannedDistanceMiles: 3.0,
            date: Date(),
            notes: "edited",
            perceivedExertion: 7
        )
        WorkoutEditor.apply(edits, to: exercise)

        #expect(exercise.workout?.source == WorkoutSource.csv.rawValue)
        #expect(exercise.workout?.externalID == "csv-row-42")
    }

    @Test func deleteRemovesExerciseFromContext() throws {
        let context = makeContext()
        let exercise = Exercise(
            name: "Doomed",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date(),
            workout: Workout(durationSeconds: 1800, distanceMiles: 3.0)
        )
        context.insert(exercise)
        try context.save()

        context.delete(exercise)
        try context.save()

        let remaining = try context.fetch(FetchDescriptor<Exercise>())
        #expect(remaining.isEmpty)
    }

    @Test func deleteLeavesOtherExercisesIntact() throws {
        let context = makeContext()
        let keep = Exercise(name: "Keep me", type: .run, durationSeconds: 1800, distanceMiles: 3.0, date: Date(),
                            workout: Workout(durationSeconds: 1800, distanceMiles: 3.0))
        let remove = Exercise(name: "Remove me", type: .bike, durationSeconds: 3600, distanceMiles: 10.0, date: Date(),
                              workout: Workout(durationSeconds: 3600, distanceMiles: 10.0))
        context.insert(keep)
        context.insert(remove)
        try context.save()

        context.delete(remove)
        try context.save()

        let remaining = try context.fetch(FetchDescriptor<Exercise>())
        #expect(remaining.count == 1)
        #expect(remaining.first?.name == "Keep me")
    }

    @Test func metricDistanceConversionRoundTrip() {
        // Simulate what WorkoutDetailSheet.save() does: user entered 10.0 km,
        // we convert to miles for storage, and reading it back via
        // `toDisplayDistance(metric: true)` should give us back ~10.0 km.
        let kmInput = 10.0
        let milesStored = kmInput / 1.60934
        let kmDisplayed = milesStored.toDisplayDistance(metric: true)
        #expect(abs(kmDisplayed - kmInput) < 0.0001)
    }

    @Test func plannedMetricDistanceConversionRoundTrip() throws {
        // The planned distance follows the same display↔storage conversion as
        // the completed distance; verify a km entry round-trips through
        // WorkoutEditor.apply's plannedDistanceMiles path.
        let context = makeContext()
        let exercise = Exercise(
            name: "Metric Plan",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date(),
            workout: Workout(durationSeconds: 1800, distanceMiles: 3.0)
        )
        context.insert(exercise)

        let kmInput = 8.0
        let edits = WorkoutEditor.EditedValues(
            name: exercise.name,
            type: exercise.type,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            plannedDurationSeconds: 1800,
            plannedDistanceMiles: kmInput / 1.60934,
            date: exercise.date,
            notes: "",
            perceivedExertion: nil
        )
        WorkoutEditor.apply(edits, to: exercise)

        let kmDisplayed = exercise.distanceMiles.toDisplayDistance(metric: true)
        #expect(abs(kmDisplayed - kmInput) < 0.0001)
    }
}

// MARK: - Rating Visuals Tests

struct RatingVisualsTests {

    // MARK: Feeling

    @Test func feelingDisplayNamesCoverEveryLevel() {
        #expect(FeelingVisuals.displayName(for: 1) == "Very Weak")
        #expect(FeelingVisuals.displayName(for: 2) == "Weak")
        #expect(FeelingVisuals.displayName(for: 3) == "Normal")
        #expect(FeelingVisuals.displayName(for: 4) == "Strong")
        #expect(FeelingVisuals.displayName(for: 5) == "Very Strong")
    }

    @Test func feelingDisplayNameIsNotSetForNilAndOutOfRange() {
        #expect(FeelingVisuals.displayName(for: nil) == "Not set")
        #expect(FeelingVisuals.displayName(for: 0) == "Not set")
        #expect(FeelingVisuals.displayName(for: 6) == "Not set")
    }

    @Test func feelingSymbolsAreDistinctPerLevel() {
        let symbols = (1...5).map { FeelingVisuals.symbolName(for: $0) }
        #expect(Set(symbols).count == 5)
    }

    @Test func feelingSymbolIsNeutralSmileyWhenUnset() {
        #expect(FeelingVisuals.symbolName(for: nil) == "smiley")
        #expect(FeelingVisuals.symbolName(for: 9) == "smiley")
    }

    @Test func feelingTintIsSecondaryWhenUnset() {
        #expect(FeelingVisuals.tint(for: nil) == Color.secondary)
    }

    @Test func feelingTintClampsOutOfRange() {
        #expect(FeelingVisuals.tint(for: -3) == FeelingVisuals.tint(for: 1))
        #expect(FeelingVisuals.tint(for: 99) == FeelingVisuals.tint(for: 5))
    }

    // MARK: Perceived exertion

    @Test func exertionDisplayNameBuckets() {
        #expect(ExertionVisuals.displayName(for: 1) == "Very Light")
        #expect(ExertionVisuals.displayName(for: 2) == "Light")
        #expect(ExertionVisuals.displayName(for: 3) == "Moderate")
        #expect(ExertionVisuals.displayName(for: 4) == "Somewhat Hard")
        #expect(ExertionVisuals.displayName(for: 5) == "Hard")
        #expect(ExertionVisuals.displayName(for: 6) == "Hard")
        #expect(ExertionVisuals.displayName(for: 7) == "Very Hard")
        #expect(ExertionVisuals.displayName(for: 8) == "Very Hard")
        #expect(ExertionVisuals.displayName(for: 9) == "Extremely Hard")
        #expect(ExertionVisuals.displayName(for: 10) == "Maximum")
    }

    @Test func exertionDisplayNameIsNotSetForNilAndOutOfRange() {
        #expect(ExertionVisuals.displayName(for: nil) == "Not set")
        #expect(ExertionVisuals.displayName(for: 0) == "Not set")
        #expect(ExertionVisuals.displayName(for: 11) == "Not set")
    }

    @Test func exertionTintIsSecondaryWhenUnset() {
        #expect(ExertionVisuals.tint(for: nil) == Color.secondary)
    }

    @Test func exertionTintClampsOutOfRange() {
        #expect(ExertionVisuals.tint(for: -3) == ExertionVisuals.tint(for: 1))
        #expect(ExertionVisuals.tint(for: 99) == ExertionVisuals.tint(for: 10))
    }

    /// Feeling runs red (weak) → green (strong); exertion runs the other way,
    /// so a low feeling and a high exertion both read "hot".
    @Test func feelingAndExertionTintRampsRunOppositeDirections() {
        #expect(FeelingVisuals.tint(for: 1) == ExertionVisuals.tint(for: 10))
        #expect(FeelingVisuals.tint(for: 5) == ExertionVisuals.tint(for: 1))
    }
}

// MARK: - ExerciseNavigationRequest Tests

struct ExerciseNavigationRequestTests {

    @Test func twoRequestsWithSameDateHaveDifferentIDs() {
        let date = Date()
        let r1 = ExerciseNavigationRequest(targetDate: date)
        let r2 = ExerciseNavigationRequest(targetDate: date)
        #expect(r1.id != r2.id)
    }

    @Test func equatableComparesAllFields() {
        let date = Date()
        let r1 = ExerciseNavigationRequest(targetDate: date)
        let r2 = ExerciseNavigationRequest(targetDate: date)
        #expect(r1 != r2, "Different ids should make requests not equal")
        #expect(r1 == r1, "Same instance should be equal to itself")
    }
}

// MARK: - SyncEngine + GoogleSheetsTarget Tests

@MainActor
struct SyncEngineSheetsTests {

    private func makeContainerWithConfig(
        enabled: Bool = false,
        spreadsheetID: String = ""
    ) -> ModelContainer {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let config = AppConfiguration(
            useMetricUnits: false,
            googleSheetsSyncEnabled: enabled,
            googleSheetsSpreadsheetID: spreadsheetID
        )
        context.insert(config)
        try? context.save()
        return container
    }

    /// Inserts a single completed exercise so the Cardio tab has one data row.
    private func insertWorkout(in container: ModelContainer, name: String = "Run") {
        let context = ModelContext(container)
        context.insert(Exercise(
            name: name,
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date(),
            workout: Workout(durationSeconds: 1800, distanceMiles: 3.0, perceivedExertion: 6)
        ))
        try? context.save()
    }

    /// Inserts one strength session so the Strength tab has one data row.
    private func insertLift(in container: ModelContainer) {
        let context = ModelContext(container)
        context.insert(StrengthLift(liftKey: "name:squat", name: "Squat", muscleGroup: .quads, primaryMetric: .weight))
        context.insert(StrengthRecord(liftKey: "name:squat", value: 225, metric: .weight, measurement: .max))
        try? context.save()
    }

    /// A target + engine attached to `container`, not watching saves.
    private func makeEngine(
        _ container: ModelContainer,
        api: StubGoogleSheetsAPI,
        debounce: UInt64 = 1
    ) async -> (SyncEngine, GoogleSheetsTarget) {
        let target = GoogleSheetsTarget(api: api)
        let engine = SyncEngine(targets: [target], debounceSeconds: debounce)
        await engine.attach(modelContainer: container, observesSaves: false)
        return (engine, target)
    }

    private func isConnectedWithSync(_ status: ConnectionStatus) -> Bool {
        if case .connected(let lastSync) = status { return lastSync != nil }
        return false
    }

    @Test func attachReadsDisabledStateAsDisconnected() async {
        let container = makeContainerWithConfig(enabled: false)
        let (_, target) = await makeEngine(container, api: StubGoogleSheetsAPI(isAuthorized: false))

        #expect(target.isConnected == false)
        #expect(target.spreadsheetID == nil)
        #expect(target.status == .disconnected)
    }

    @Test func attachWithEnabledAndAuthorizedIsConnected() async {
        let container = makeContainerWithConfig(enabled: true, spreadsheetID: "sheet-A")
        let (_, target) = await makeEngine(container, api: StubGoogleSheetsAPI(isAuthorized: true))

        #expect(target.isConnected == true)
        #expect(target.spreadsheetID == "sheet-A")
        #expect(target.status == .connected(lastSync: nil))
    }

    @Test func attachWithEnabledButUnauthorizedNeedsSignIn() async {
        let container = makeContainerWithConfig(enabled: true, spreadsheetID: "sheet-A")
        let (_, target) = await makeEngine(container, api: StubGoogleSheetsAPI(isAuthorized: false))

        #expect(target.status == .needsAttention(reason: GoogleSheetsTarget.signedOutReason, action: .signIn))
    }

    @Test func connectCreatesTabbedSpreadsheetAndSyncsBothTabs() async throws {
        let container = makeContainerWithConfig(enabled: false)
        insertWorkout(in: container, name: "Initial")
        insertLift(in: container)
        let api = StubGoogleSheetsAPI(isAuthorized: false)
        let (engine, target) = await makeEngine(container, api: api)

        try await engine.connect(target)

        #expect(target.isConnected)
        #expect(api.createdSpreadsheetIDs.count == 1)
        #expect(api.createdTabs.first == [GoogleSheetsTarget.cardioTab, GoogleSheetsTarget.strengthTab])
        #expect(api.syncCount == 1)
        #expect(api.rowsByTab["Cardio"]?.count == 2, "header + one workout")
        #expect(api.rowsByTab["Cardio"]?.first == WorkoutCSV.headerColumns)
        #expect(api.rowsByTab["Strength"]?.count == 2, "header + one session")
        #expect(api.rowsByTab["Strength"]?.first == StrengthCSV.headerColumns)
        #expect(api.prepareCount == 0, "a spreadsheet created with its tabs needs no preparing")
        #expect(isConnectedWithSync(target.status))

        let context = ModelContext(container)
        let config = try context.fetch(FetchDescriptor<AppConfiguration>()).first
        #expect(config?.googleSheetsSyncEnabled == true)
        #expect(config?.googleSheetsSpreadsheetID == target.spreadsheetID)
    }

    @Test func existingSpreadsheetIsPreparedOncePerSession() async {
        let container = makeContainerWithConfig(enabled: true, spreadsheetID: "sheet-old")
        insertWorkout(in: container)
        let api = StubGoogleSheetsAPI(isAuthorized: true)
        let (engine, _) = await makeEngine(container, api: api)

        await engine.syncNow()
        await engine.syncNow()

        #expect(api.prepareCount == 1, "the tab check runs once, not on every sync")
        #expect(api.syncCount == 2)
    }

    @Test func reauthorizeThenSyncReusesExistingSpreadsheet() async throws {
        // A CloudKit-restored device: sync on and a spreadsheet ID, but no
        // Google session here. "Sign in to resume" must reuse the sheet.
        let container = makeContainerWithConfig(enabled: true, spreadsheetID: "sheet-restored")
        insertWorkout(in: container)
        let api = StubGoogleSheetsAPI(isAuthorized: false)
        let (engine, target) = await makeEngine(container, api: api)
        #expect(target.status.needsAttention)

        try await target.reauthorize()
        await engine.syncNow()

        #expect(api.isAuthorized == true)
        #expect(api.syncCount == 1)
        #expect(api.lastSpreadsheetID == "sheet-restored")
        #expect(api.createdSpreadsheetIDs.isEmpty, "reauthorize must not create a new spreadsheet")
        #expect(isConnectedWithSync(target.status))
    }

    @Test func reauthorizeThrowsWhenNotConnected() async {
        let container = makeContainerWithConfig(enabled: false)
        let (_, target) = await makeEngine(container, api: StubGoogleSheetsAPI(isAuthorized: false))

        await #expect(throws: (any Error).self) { try await target.reauthorize() }
    }

    @Test func reauthorizeForcesInteractiveEvenWhenSessionLooksAuthorized() async throws {
        // A server-side revoke can still look authorized locally; reconnect
        // must force a fresh interactive sign-in.
        let container = makeContainerWithConfig(enabled: true, spreadsheetID: "sheet-A")
        let api = StubGoogleSheetsAPI(isAuthorized: true)
        let (_, target) = await makeEngine(container, api: api)

        try await target.reauthorize()

        #expect(api.reauthorizeInteractivelyCount == 1)
        #expect(api.createdSpreadsheetIDs.isEmpty)
    }

    @Test func disconnectClearsStateAndSignsOut() async throws {
        let container = makeContainerWithConfig(enabled: true, spreadsheetID: "sheet-A")
        let api = StubGoogleSheetsAPI(isAuthorized: true)
        let (_, target) = await makeEngine(container, api: api)

        target.disconnect()

        #expect(target.isConnected == false)
        #expect(target.spreadsheetID == nil)
        #expect(target.status == .disconnected)
        #expect(api.isAuthorized == false)
        let config = try ModelContext(container).fetch(FetchDescriptor<AppConfiguration>()).first
        #expect(config?.googleSheetsSyncEnabled == false)
        #expect(config?.googleSheetsSpreadsheetID == "")
    }

    @Test func requestSyncIsNoOpWhenNothingIsConnected() async {
        let container = makeContainerWithConfig(enabled: false)
        let api = StubGoogleSheetsAPI(isAuthorized: true)
        let (engine, target) = await makeEngine(container, api: api)

        engine.requestSync()
        try? await Task.sleep(nanoseconds: 1_500_000_000)

        #expect(api.overwriteCount == 0)
        #expect(target.status == .disconnected)
    }

    @Test func requestSyncShowsSyncingImmediatelyThenConnected() async {
        let container = makeContainerWithConfig(enabled: true, spreadsheetID: "sheet-A")
        insertWorkout(in: container)
        let api = StubGoogleSheetsAPI(isAuthorized: true)
        let (engine, target) = await makeEngine(container, api: api)

        engine.requestSync()
        #expect(target.status == .syncing, "pending state shows during the debounce")

        try? await Task.sleep(nanoseconds: 1_400_000_000)
        #expect(isConnectedWithSync(target.status))
        #expect(api.syncCount == 1)
    }

    @Test func multipleRequestsCollapseToOneSync() async {
        let container = makeContainerWithConfig(enabled: true, spreadsheetID: "sheet-A")
        insertWorkout(in: container)
        let api = StubGoogleSheetsAPI(isAuthorized: true)
        let (engine, _) = await makeEngine(container, api: api)

        engine.requestSync()
        engine.requestSync()
        engine.requestSync()
        try? await Task.sleep(nanoseconds: 1_400_000_000)

        #expect(api.syncCount == 1, "3 rapid requests should produce 1 sync")
    }

    @Test func syncNowBypassesDebounce() async {
        let container = makeContainerWithConfig(enabled: true, spreadsheetID: "sheet-A")
        insertWorkout(in: container)
        let api = StubGoogleSheetsAPI(isAuthorized: true)
        let (engine, target) = await makeEngine(container, api: api, debounce: 30)

        await engine.syncNow()

        #expect(api.syncCount == 1)
        #expect(isConnectedWithSync(target.status))
    }

    @Test func failureNeedsAttentionWithRetry() async {
        let container = makeContainerWithConfig(enabled: true, spreadsheetID: "sheet-A")
        insertWorkout(in: container)
        let api = StubGoogleSheetsAPI(isAuthorized: true)
        api.nextOverwriteError = GoogleSheetsSyncError.invalidResponse("test failure")
        let (engine, target) = await makeEngine(container, api: api)

        await engine.syncNow()

        guard case .needsAttention(_, .retry) = target.status else {
            Issue.record("expected a retryable failure, got \(target.status)")
            return
        }
    }

    @Test func signedOutDeviceNeedsSignInWithoutUploading() async {
        let container = makeContainerWithConfig(enabled: true, spreadsheetID: "sheet-A")
        let api = StubGoogleSheetsAPI(isAuthorized: false)
        let (engine, target) = await makeEngine(container, api: api)

        await engine.syncNow()

        #expect(target.status == .needsAttention(reason: GoogleSheetsTarget.signedOutReason, action: .signIn))
        #expect(api.overwriteCount == 0)
    }

    @Test func notAuthorizedMidSyncNeedsSignIn() async {
        // The token expired after `isAuthorized` passed: a retry would fail
        // again, so it must ask for a sign-in.
        let container = makeContainerWithConfig(enabled: true, spreadsheetID: "sheet-A")
        insertWorkout(in: container)
        let api = StubGoogleSheetsAPI(isAuthorized: true)
        api.nextOverwriteError = GoogleSheetsSyncError.notAuthorized
        let (engine, target) = await makeEngine(container, api: api)

        await engine.syncNow()

        #expect(target.status == .needsAttention(reason: GoogleSheetsTarget.signedOutReason, action: .signIn))
    }

    @Test func http401And403NeedSignInButServerErrorsRetry() {
        let target = GoogleSheetsTarget(api: StubGoogleSheetsAPI())
        for status in [401, 403] {
            let error = GoogleSheetsSyncError.httpError(status: status, body: "unauthorized")
            #expect(target.status(afterFailure: error).needsAttention)
            guard case .needsAttention(_, .signIn) = target.status(afterFailure: error) else {
                Issue.record("HTTP \(status) should need sign-in")
                continue
            }
        }
        guard case .needsAttention(_, .retry) = target.status(afterFailure: GoogleSheetsSyncError.httpError(status: 500, body: "")) else {
            Issue.record("HTTP 500 should be retryable")
            return
        }
    }

    @Test func reconnectAfterMidSyncExpiryReusesExistingSheet() async throws {
        let container = makeContainerWithConfig(enabled: true, spreadsheetID: "sheet-existing")
        insertWorkout(in: container)
        let api = StubGoogleSheetsAPI(isAuthorized: true)
        api.nextOverwriteError = GoogleSheetsSyncError.notAuthorized
        let (engine, target) = await makeEngine(container, api: api)

        await engine.syncNow()
        #expect(target.status.needsAttention)

        try await target.reauthorize()
        await engine.syncNow()

        #expect(api.lastSpreadsheetID == "sheet-existing")
        #expect(api.createdSpreadsheetIDs.isEmpty)
        #expect(isConnectedWithSync(target.status))
    }

    @Test func savingTrainingThroughAContextTriggersADebouncedSync() async {
        let container = makeContainerWithConfig(enabled: true, spreadsheetID: "sheet-A")
        let api = StubGoogleSheetsAPI(isAuthorized: true)
        let target = GoogleSheetsTarget(api: api)
        let engine = SyncEngine(targets: [target], debounceSeconds: 1)
        await engine.attach(modelContainer: container)

        insertLift(in: container)
        try? await Task.sleep(nanoseconds: 1_600_000_000)

        #expect(api.syncCount == 1, "a strength save syncs with no hook at the call site")
    }

    @Test func touchesTrainingIgnoresEmptyPayloads() {
        #expect(SyncEngine.touchesTraining(nil) == false)
        #expect(SyncEngine.touchesTraining([:]) == false)
        #expect(SyncEngine.trainingEntityNames == ["Exercise", "StrengthRecord", "StrengthLift"])
    }

    @Test func connectionStatusFlags() {
        #expect(ConnectionStatus.syncing.isSyncing)
        #expect(!ConnectionStatus.syncing.needsAttention)
        #expect(ConnectionStatus.needsAttention(reason: "x", action: .retry).needsAttention)
        #expect(!ConnectionStatus.connected(lastSync: nil).needsAttention)
        #expect(!ConnectionStatus.disconnected.isSyncing)
    }

    @Test func googleSheetsTargetIdentity() {
        let target = GoogleSheetsTarget(api: StubGoogleSheetsAPI())
        #expect(target.id == .googleSheets)
        #expect(target.displayName == "Google Sheets")
        #expect(target.capabilities == [.export, .autoExport])
        #expect(!target.capabilities.contains(.import))
    }
}

// MARK: - Google Sheets tab plan

struct GoogleSheetsTabPlanTests {

    @Test func nothingToDoWhenEveryTabExists() {
        let steps = GoogleSheetsTabPlan.steps(existing: [(0, "Cardio"), (7, "Strength")], wanted: ["Cardio", "Strength"])
        #expect(steps.isEmpty)
    }

    @Test func legacySheet1BecomesCardioAndStrengthIsAdded() {
        let steps = GoogleSheetsTabPlan.steps(existing: [(0, "Sheet1")], wanted: ["Cardio", "Strength"])
        #expect(steps == [.rename(sheetID: 0, to: "Cardio"), .add("Strength")])
    }

    @Test func onlyMissingTabsAreAdded() {
        let steps = GoogleSheetsTabPlan.steps(existing: [(3, "Cardio"), (4, "Notes")], wanted: ["Cardio", "Strength"])
        #expect(steps == [.add("Strength")])
    }
}

// MARK: - TrainingSegment Tests

struct TrainingSegmentTests {

    @Test func planComesBeforeProgress() {
        #expect(TrainingSegment.allCases == [.plan, .progress])
        #expect(TrainingSegment.plan.title == "Plan")
        #expect(TrainingSegment.progress.title == "Progress")
    }
}

// MARK: - SettingsBadge Tests

struct SettingsBadgeTests {

    @Test func nothingWhenEveryTargetIsQuiet() {
        #expect(SettingsBadge.forConnections([]) == nil)
        #expect(SettingsBadge.forConnections([.disconnected, .connected(lastSync: Date())]) == nil)
    }

    @Test func syncingShowsTheSyncingDot() {
        #expect(SettingsBadge.forConnections([.syncing]) == .syncing)
    }

    @Test func anyAttentionShowsTheAttentionDot() {
        #expect(SettingsBadge.forConnections([.needsAttention(reason: "offline", action: .retry)]) == .attention)
        #expect(SettingsBadge.forConnections([.needsAttention(reason: "signed out", action: .signIn)]) == .attention)
    }

    @Test func attentionOutranksSyncing() {
        #expect(SettingsBadge.forConnections([.syncing, .needsAttention(reason: "x", action: .retry)]) == .attention)
    }
}

// MARK: - NewBestAnnouncement Tests

struct NewBestAnnouncementTests {

    @Test func namesOneOrTwoLiftsAndCountsMore() {
        #expect(NewBestAnnouncement.message(for: []) == "New best")
        #expect(NewBestAnnouncement.message(for: ["Bench"]) == "New best · Bench")
        #expect(NewBestAnnouncement.message(for: ["Squat", "Row"]) == "New bests · Squat, Row")
        #expect(NewBestAnnouncement.message(for: ["A", "B", "C"]) == "New bests on 3 lifts")
    }

    @Test func eachAnnouncementIsDistinct() {
        // A fresh id per save re-triggers the banner and haptic for repeat bests.
        let first = NewBestAnnouncement(liftNames: ["Bench"])
        let second = NewBestAnnouncement(liftNames: ["Bench"])
        #expect(first != second)
        #expect(first.message == second.message)
    }
}

// MARK: - PerformanceTimeWindow Tests

struct PerformanceTimeWindowTests {

    private let now = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 12))!

    @Test func fixedScalesCoverTheirWeeks() {
        #expect(PerformanceTimeWindow.oneMonth.weekCount(earliest: nil, now: now, firstWeekday: 2) == 4)
        #expect(PerformanceTimeWindow.sixMonth.weekCount(earliest: nil, now: now, firstWeekday: 2) == 26)
        #expect(PerformanceTimeWindow.oneYear.weekCount(earliest: nil, now: now, firstWeekday: 2) == 52)
    }

    @Test func allTimeReachesTheEarliestWeek() {
        let earliest = Calendar.current.date(byAdding: .day, value: -70, to: now)!
        #expect(PerformanceTimeWindow.allTime.weekCount(earliest: earliest, now: now, firstWeekday: 2) == 11)
        #expect(PerformanceTimeWindow.allTime.weekCount(earliest: nil, now: now, firstWeekday: 2) == 4)
        #expect(PerformanceTimeWindow.allTime.weekCount(earliest: now, now: now, firstWeekday: 2) == 4)
    }

    @Test func longScalesDownsampleAndLabelMonths() {
        #expect(PerformanceTimeWindow.oneYear.bucketSize == .twoWeeks)
        #expect(PerformanceTimeWindow.allTime.bucketSize == .month)
        #expect(PerformanceTimeWindow.sixMonth.bucketSize == .week)
        #expect(PerformanceTimeWindow.sixMonth.monthlyLabels)
        #expect(!PerformanceTimeWindow.threeMonth.monthlyLabels)
        #expect(PerformanceTimeWindow.allCases.map(\.label) == ["1M", "3M", "6M", "1Y", "All"])
    }

    @Test func chartConfigurationsPickTheirGapStyle() {
        #expect(WeeklyChartConfiguration.mileage.gapStyle == .zero)
        #expect(WeeklyChartConfiguration.feeling.gapStyle == .bridge)
    }
}

// MARK: - TrainingInclusion Tests

struct TrainingInclusionTests {

    private func exercise(_ type: ExerciseType, counts: Bool = true) -> Exercise {
        Exercise(name: type.rawValue, type: type, durationSeconds: 1800, distanceMiles: 3, date: Date(), countsTowardTraining: counts)
    }

    @Test func walksAndHikesStartExcluded() {
        #expect(TrainingInclusion.defaultExcluded == [.walk, .hike])
        #expect(!TrainingInclusion.counts(.walk, excluded: TrainingInclusion.defaultExcluded))
        #expect(TrainingInclusion.counts(.tempoRun, excluded: TrainingInclusion.defaultExcluded))
        #expect(TrainingInclusion.counts(.walk, excluded: []))
    }

    @Test func storageRoundTripsAndIgnoresUnknownValues() {
        let raw = TrainingInclusion.encode([.hike, .bike])
        #expect(raw == "Bike,Hike", "allCases order")
        #expect(TrainingInclusion.decode(raw) == [.bike, .hike])
        #expect(TrainingInclusion.decode("Walk,Teleport,") == [.walk])
        #expect(TrainingInclusion.decode("").isEmpty)
    }

    @Test func theToggleFollowsTheTypeUnlessOverridden() {
        let excluded = TrainingInclusion.defaultExcluded
        #expect(!TrainingInclusion.toggle(true, afterChangingFrom: .run, to: .walk, excluded: excluded), "the run default followed to walk's")
        #expect(TrainingInclusion.toggle(false, afterChangingFrom: .walk, to: .bike, excluded: excluded))
        #expect(!TrainingInclusion.toggle(false, afterChangingFrom: .run, to: .bike, excluded: excluded), "an override sticks")
    }

    @Test func applyToPastRewritesOnlyThatType() {
        let walks = [exercise(.walk), exercise(.walk, counts: false)]
        let run = exercise(.run)
        let changed = TrainingInclusion.applyToPast(.walk, counts: false, exercises: walks + [run])
        #expect(changed == 1)
        #expect(walks.allSatisfy { !$0.countsTowardTraining })
        #expect(run.countsTowardTraining)
    }

    @Test func configurationDefaultsAndPersists() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        #expect(TrainingInclusion.excludedTypes(in: context) == TrainingInclusion.defaultExcluded, "no configuration yet")
        let config = AppConfiguration()
        #expect(config.trainingExcludedTypes == TrainingInclusion.defaultExcluded)
        config.trainingExcludedTypes = [.elliptical]
        context.insert(config)
        try context.save()
        #expect(TrainingInclusion.excludedTypes(in: ModelContext(container)) == [.elliptical])
    }

    @Test func healthImportsFollowTheTypeDefault() {
        let walk = HealthKitWorkout(id: "w", activityType: .walking, startDate: Date(), duration: 1800, distanceMiles: 2)
        #expect(!HealthKitWorkoutMapper.toExercise(walk).countsTowardTraining)
        #expect(HealthKitWorkoutMapper.toExercise(walk, excludedTypes: []).countsTowardTraining)
    }

    @Test func renamedFlagStillDefaultsToCounting() {
        #expect(Exercise(name: "Run", type: .run, durationSeconds: 0, distanceMiles: 0, date: Date()).countsTowardTraining)
        #expect(FavoriteWorkout(name: "Fav", type: .run).countsTowardTraining)
    }
}

// MARK: - Key workout Tests

struct KeyWorkoutTests {

    @Test func keyFlagDefaultsOffAndPersists() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let run = Exercise(name: "Tempo", type: .tempoRun, durationSeconds: 1800, distanceMiles: 4, date: Date())
        #expect(!run.isKeyWorkout)
        run.isKeyWorkout = true
        context.insert(run)
        try context.save()
        #expect(try ModelContext(container).fetch(FetchDescriptor<Exercise>()).first?.isKeyWorkout == true)
        #expect(!FavoriteWorkout(name: "Fav").isKeyWorkout)
        #expect(FavoriteWorkout(name: "Fav", isKeyWorkout: true).isKeyWorkout)
    }

    @Test func nothingIsKeyUntilTheAthleteSaysSo() {
        #expect(AppConfiguration().keyWorkoutTypes.isEmpty)
        #expect(!KeyWorkoutDefaults.isKey(.intervalRun, keyTypes: []), "never inferred from type")
        #expect(KeyWorkoutDefaults.isKey(.longRun, keyTypes: [.longRun]))
    }

    @Test func theToggleFollowsTheTypeUnlessOverridden() {
        let keys: Set<ExerciseType> = [.tempoRun]
        #expect(KeyWorkoutDefaults.toggle(false, afterChangingFrom: .easyRun, to: .tempoRun, keyTypes: keys))
        #expect(!KeyWorkoutDefaults.toggle(true, afterChangingFrom: .tempoRun, to: .easyRun, keyTypes: keys))
        #expect(KeyWorkoutDefaults.toggle(true, afterChangingFrom: .easyRun, to: .bike, keyTypes: keys), "an override sticks")
    }

    @Test func configurationStoresStrategyAndPins() {
        let config = AppConfiguration()
        #expect(config.keyDayStrategy == .stack)
        config.keyDayStrategy = .liftFree
        #expect(config.keyDayStrategyRaw == "liftFree")
        config.pinnedWeekdays = [4, 1, 9]
        #expect(config.pinnedWeekdays == [1, 4], "out-of-range days are dropped")
        config.keyWorkoutTypes = [.longRun, .intervalRun]
        #expect(config.keyWorkoutTypes == [.longRun, .intervalRun])
    }

    @Test func favoritesAndCSVCarryTheFlag() throws {
        let favorite = FavoriteWorkout(name: "Long", type: .longRun, isKeyWorkout: true)
        #expect(FavoriteFormValues(favorite, metric: false).isKeyWorkout)
        let key = Exercise(name: "Long", type: .longRun, durationSeconds: 3600, distanceMiles: 10, date: Date(),
                           isKeyWorkout: true, workout: Workout(durationSeconds: 3600, distanceMiles: 10))
        let csv = WorkoutCSV.encode(exercises: [key], unit: .miles)
        #expect(WorkoutCSV.headerColumns.contains("key_workout"))
        #expect(try WorkoutCSV.parse(csv).rows.first?.isKeyWorkout == true)
        #expect(try WorkoutCSV.parse("h\n1/2/2026,Run,run,30m,3\n").rows.first?.isKeyWorkout == false)
    }

    @Test func healthImportsUseTheAthletesKeyTypes() {
        let long = HealthKitWorkout(id: "l", activityType: .running, startDate: Date(), duration: 3600, distanceMiles: 8)
        #expect(!HealthKitWorkoutMapper.toExercise(long).isKeyWorkout)
        #expect(HealthKitWorkoutMapper.toExercise(long, keyTypes: [.run]).isKeyWorkout)
    }
}

// MARK: - PlanRouter Tests

@MainActor
struct PlanRouterTests {

    @Test func openingADaySelectsTheTabAndHandsOverTheDay() {
        let router = PlanRouter()
        #expect(router.tab == .home)
        let day = Date(timeIntervalSince1970: 1_000_000)
        router.openCardio(on: day)
        #expect(router.tab == .cardio && router.cardioDay == day)
        router.openStrength(on: 3)
        #expect(router.tab == .strength && router.strengthWeekday == 3)
    }

    @Test func openingAPlanFileShowsTheLibraryOnItsImportPreview() {
        let router = PlanRouter()
        router.openStrength(on: 2)
        let url = URL(fileURLWithPath: "/tmp/Spring Half.trainplan")
        router.openPlanFile(url)
        #expect(router.tab == .home)
        #expect(router.library?.importURL == url)
        #expect(router.library?.query.isEmpty == true && router.library?.presetID == nil)
    }

    @Test func openingHomeSelectsTheHomeTab() {
        let router = PlanRouter()
        router.openStrength(on: 2)
        router.openHome()
        #expect(router.tab == .home)
    }

    @Test func planFileTypeMatchesTheDeclaredExtension() {
        #expect(UTType.trainPlan.identifier == PlanFile.typeIdentifier)
        #expect(UTType.trainPlan.conforms(to: .json))
        #expect(UTType(filenameExtension: PlanFile.fileExtension) == .trainPlan, "Info.plist declares the extension")
    }
}

// MARK: - UserLibraryEditor Tests

struct UserLibraryEditorTests {

    @Test func makeExerciseTrimsAndPreservesFields() throws {
        let exercise = try #require(UserLibraryEditor.makeExercise(
            name: "  Landmine Press  ",
            details: " Press the barbell end. ",
            muscleGroup: .shoulders,
            secondaryMuscleGroups: [.triceps, .core],
            equipment: " Barbell ",
            difficulty: "Building",
            primaryMetric: .reps
        ))
        #expect(exercise.primaryMetric == .reps)
        #expect(exercise.name == "Landmine Press")
        #expect(exercise.details == "Press the barbell end.")
        #expect(exercise.muscleGroup == .shoulders)
        #expect(exercise.secondaryMuscleGroups == [.triceps, .core])
        #expect(exercise.equipment == "Barbell")
        #expect(exercise.difficulty == "Building")
    }

    @Test func makeExerciseTidiesTheFormGuide() throws {
        let exercise = try #require(UserLibraryEditor.makeExercise(
            name: "Sandbag Carry", details: "", muscleGroup: .fullBody, secondaryMuscleGroups: [],
            equipment: "Sandbag", difficulty: "Building",
            steps: [" Hug the bag ", "", "Walk tall"], cues: ["  "], commonMistakes: ["Leaning back\n"]
        ))
        #expect(exercise.steps == ["Hug the bag", "Walk tall"])
        #expect(exercise.cues.isEmpty)
        #expect(exercise.commonMistakes == ["Leaning back"])
    }

    @Test func setGuideReplacesTheGuideWithTidiedLines() {
        let exercise = UserLibraryExercise(name: "Custom", steps: ["Old"], cues: ["Old cue"])
        UserLibraryEditor.setGuide(steps: ["One ", " ", "Two"], cues: [], commonMistakes: ["Rushing"], on: exercise)
        #expect(exercise.steps == ["One", "Two"])
        #expect(exercise.cues.isEmpty)
        #expect(exercise.commonMistakes == ["Rushing"])
        #expect(exercise.libraryEntry.hasGuide)
    }

    @Test func makeExerciseRejectsBlankName() {
        let exercise = UserLibraryEditor.makeExercise(
            name: "   \n ",
            details: "d",
            muscleGroup: .chest,
            secondaryMuscleGroups: [],
            equipment: "",
            difficulty: "Beginner"
        )
        #expect(exercise == nil)
    }

    @Test func deleteRemovesOnlyMatchingUserEntry() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let keep = UserLibraryExercise(name: "Keep Me")
        let remove = UserLibraryExercise(name: "Remove Me")
        context.insert(keep)
        context.insert(remove)
        try context.save()

        try UserLibraryEditor.delete(entryID: remove.id, in: context)

        let fetched = try context.fetch(FetchDescriptor<UserLibraryExercise>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.name == "Keep Me")
    }

    @Test func deleteIgnoresBundledIDs() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        context.insert(UserLibraryExercise(name: "Untouched"))
        try context.save()

        try UserLibraryEditor.delete(entryID: "barbell-bench-press", in: context)

        let fetched = try context.fetch(FetchDescriptor<UserLibraryExercise>())
        #expect(fetched.count == 1)
    }

    @Test func madeExerciseSurfacesThroughProviderAfterSave() async throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let exercise = try #require(UserLibraryEditor.makeExercise(
            name: "Sled Push",
            details: "Drive forward.",
            muscleGroup: .quads,
            secondaryMuscleGroups: [.glutes],
            equipment: "Sled",
            difficulty: "Intermediate"
        ))
        context.insert(exercise)
        try context.save()

        let provider = UserLocalExerciseLibraryProvider(container: container)
        let loaded = try await provider.loadExercises()
        #expect(loaded.count == 1)
        #expect(loaded.first?.name == "Sled Push")
        #expect(loaded.first?.secondaryMuscleGroups == [.glutes])
        #expect(loaded.first?.isUserCreated == true)
    }
}

// MARK: - Coach Strength Conversion Tests

struct CoachStrengthConversionTests {

    @Test func snapshotCapturesExerciseFieldsAndLiftHistory() {
        let exercise = StrengthExercise(
            name: "Back Squat",
            libraryExerciseID: "back-squat",
            muscleGroup: .quads,
            weekdayIndex: 2,
            isOffloaded: true,
            notes: "belt on top sets"
        )
        let records = [
            StrengthRecord(liftKey: "back-squat", value: 315, metric: .weight, measurement: .max),
            StrengthRecord(liftKey: "deadlift", value: 405, metric: .weight, measurement: .max),
        ]
        let snapshot = CoachStrengthExercise(from: exercise, records: records)
        #expect(snapshot.name == "Back Squat")
        #expect(snapshot.muscleGroup == "Quads")
        #expect(snapshot.weekdayIndex == 2)
        #expect(snapshot.isOffloaded == true)
        #expect(snapshot.notes == "belt on top sets")
        #expect(snapshot.workouts.count == 1, "only this lift's records")
        #expect(snapshot.workouts.first?.weightPounds == 315)
        #expect(snapshot.workouts.first?.recordingType == "Max")
    }

    @Test func emptyNotesAreOmitted() {
        let exercise = StrengthExercise(name: "Curl", muscleGroup: .biceps)
        let records = [StrengthRecord(liftKey: exercise.liftKey, value: 30)]
        let snapshot = CoachStrengthExercise(from: exercise, records: records)
        #expect(snapshot.notes == nil)
        #expect(snapshot.workouts.first?.notes == nil)
    }

    @Test func onlyWeightRecordsWithAValueReachTheCoach() {
        let exercise = StrengthExercise(name: "Mixed")
        let key = exercise.liftKey
        let records = [
            StrengthRecord(liftKey: key, value: 100, metric: .weight),
            StrengthRecord(liftKey: key, metric: .weight),
            StrengthRecord(liftKey: key, value: 12, metric: .reps),
            StrengthRecord(liftKey: key, value: 60, metric: .time),
        ]
        let snapshot = CoachStrengthExercise(from: exercise, records: records)
        #expect(snapshot.workouts.map(\.weightPounds) == [100])
    }

    @Test func snapshotCapturesPlannedSetsAndReps() {
        let exercise = StrengthExercise(name: "Bench", plannedSets: 3, plannedReps: 8)
        let snapshot = CoachStrengthExercise(from: exercise, records: [])
        #expect(snapshot.plannedSets == 3)
        #expect(snapshot.plannedReps == 8)
    }

    @Test func workoutsAreSortedOldestFirst() {
        let exercise = StrengthExercise(name: "Press")
        let newer = StrengthRecord(liftKey: exercise.liftKey, date: Date(timeIntervalSince1970: 2_000), value: 110)
        let older = StrengthRecord(liftKey: exercise.liftKey, date: Date(timeIntervalSince1970: 1_000), value: 100)
        let snapshot = CoachStrengthExercise(from: exercise, records: [newer, older])
        #expect(snapshot.workouts.map(\.weightPounds) == [100, 110])
    }

    @Test func snapshotsFollowBoardOrder() {
        let mondayFirst = StrengthExercise(name: "Mon-0", weekdayIndex: 1, sortOrder: 0)
        let mondaySecond = StrengthExercise(name: "Mon-1", weekdayIndex: 1, sortOrder: 1)
        let mondayOffloaded = StrengthExercise(name: "Mon-Off", weekdayIndex: 1, isOffloaded: true, sortOrder: 0)
        let sunday = StrengthExercise(name: "Sun-0", weekdayIndex: 0, sortOrder: 0)
        let snapshots = CoachStrengthExercise.snapshots(
            from: [mondayOffloaded, mondaySecond, sunday, mondayFirst]
        )
        #expect(snapshots.map(\.name) == ["Sun-0", "Mon-0", "Mon-1", "Mon-Off"])
    }
}

// MARK: - PlanPerformance Tests

struct PlanPerformanceTests {

    @Test func exactMatchIsAtPlan() {
        #expect(PlanPerformance.classify(completedMiles: 3.0, plannedMiles: 3.0) == .atPlan)
    }

    @Test func nilCompletedReturnsNil() {
        #expect(PlanPerformance.classify(completedMiles: nil, plannedMiles: 3.0) == nil)
    }

    @Test func clearlyUnderIsBelowPlan() {
        #expect(PlanPerformance.classify(completedMiles: 2.0, plannedMiles: 3.0) == .belowPlan)
    }

    @Test func clearlyOverIsAbovePlan() {
        #expect(PlanPerformance.classify(completedMiles: 4.0, plannedMiles: 3.0) == .abovePlan)
    }

    @Test func toleranceBoundaryIsInclusive() {
        #expect(PlanPerformance.classify(completedMiles: 3.005, plannedMiles: 3.0) == .atPlan)
        #expect(PlanPerformance.classify(completedMiles: 2.995, plannedMiles: 3.0) == .atPlan)
    }

    @Test func justOutsideToleranceClassifies() {
        #expect(PlanPerformance.classify(completedMiles: 3.0051, plannedMiles: 3.0) == .abovePlan)
        #expect(PlanPerformance.classify(completedMiles: 2.9949, plannedMiles: 3.0) == .belowPlan)
    }

    @Test func quarterMileShortIsBelowPlan() {
        #expect(PlanPerformance.classify(completedMiles: 3.0, plannedMiles: 3.25) == .belowPlan)
        #expect(PlanPerformance.classify(completedMiles: 3.2, plannedMiles: 3.25) == .belowPlan)
        #expect(PlanPerformance.classify(completedMiles: 3.25, plannedMiles: 3.25) == .atPlan)
    }

    @Test func metricRoundTripDriftIsAtPlan() {
        // Simulates RecordWorkoutSheet pre-filling km then converting back to miles.
        let planned = 5.0 / 1.60934
        let completed = (planned * 1.60934) / 1.60934
        #expect(PlanPerformance.classify(completedMiles: completed, plannedMiles: planned) == .atPlan)
    }

    @Test func zeroPlannedDistance() {
        #expect(PlanPerformance.classify(completedMiles: 0, plannedMiles: 0) == .atPlan)
        #expect(PlanPerformance.classify(completedMiles: 3.0, plannedMiles: 0) == .abovePlan)
        #expect(PlanPerformance.classify(completedMiles: 0, plannedMiles: 3.0) == .belowPlan)
    }

    @Test func customToleranceIsRespected() {
        #expect(PlanPerformance.classify(completedMiles: 3.4, plannedMiles: 3.0, toleranceMiles: 0.5) == .atPlan)
        #expect(PlanPerformance.classify(completedMiles: 3.4, plannedMiles: 3.0, toleranceMiles: 0.1) == .abovePlan)
    }

    @Test func defaultToleranceValue() {
        #expect(PlanPerformance.defaultToleranceMiles == 0.005)
    }

    @Test func doneOrMoreIsCompleteAndPartwayIsPartial() {
        #expect(PlanPerformance.atPlan.completion == .complete)
        #expect(PlanPerformance.abovePlan.completion == .complete)
        #expect(PlanPerformance.belowPlan.completion == .partial)
    }

    @Test func colorMappingIsGreenNeverAWarning() {
        #expect(PlanPerformance.atPlan.color == .green)
        #expect(PlanPerformance.abovePlan.color == .green)
        #expect(PlanPerformance.belowPlan.color == .partialGreen)
        for performance in [PlanPerformance.belowPlan, .atPlan, .abovePlan] {
            #expect(![Color.red, .orange, .yellow].contains(performance.color))
        }
    }
}

// MARK: - CompletionStyle Tests

struct CompletionStyleTests {

    @Test func meetingOrBeatingThePlanIsComplete() {
        #expect(CompletionStyle(completed: 5, planned: 5) == .complete)
        #expect(CompletionStyle(completed: 6, planned: 5) == .complete)
    }

    @Test func fallingShortIsPartial() {
        #expect(CompletionStyle(completed: 3, planned: 5) == .partial)
        #expect(CompletionStyle(completed: 0, planned: 5) == .partial)
    }

    @Test func withinPlanToleranceIsComplete() {
        #expect(CompletionStyle(completed: 4.996, planned: 5) == .complete)
        #expect(CompletionStyle(completed: 4.99, planned: 5) == .partial)
        #expect(CompletionStyle(completed: 5, planned: 5.25) == .partial)
    }

    @Test func onlyPartialIsHatched() {
        #expect(CompletionStyle.partial.showsHatch)
        #expect(!CompletionStyle.complete.showsHatch)
    }

    @Test func colorsAreGreenAndDulledGreen() {
        #expect(CompletionStyle.complete.color == .green)
        #expect(CompletionStyle.partial.color == .partialGreen)
    }
}

// MARK: - Coach Proposal Applier Tests

struct CoachProposalApplierTests {

    private func makeContext() throws -> ModelContext {
        let container = ModelContainerFactory.makePreviewContainer()
        return ModelContext(container)
    }

    private func makeDate(year: Int = 2026, month: Int = 4, day: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = 7
        return Calendar.current.date(from: components)!
    }

    @discardableResult
    private func insertExercise(
        on date: Date,
        type: ExerciseType = .run,
        name: String? = nil,
        distanceMiles: Double = 5.0,
        durationSeconds: Int = 2400,
        seriesID: UUID? = nil,
        workout: Workout? = nil,
        in context: ModelContext
    ) -> Exercise {
        let exercise = Exercise(
            name: name ?? type.rawValue,
            type: type,
            durationSeconds: durationSeconds,
            distanceMiles: distanceMiles,
            date: date,
            seriesID: seriesID,
            workout: workout
        )
        context.insert(exercise)
        return exercise
    }

    private func proposal(
        on date: Date,
        kind: ScheduleChangeKind,
        distanceMiles: Double? = nil,
        durationSeconds: Int? = nil,
        exerciseType: CoachExerciseType? = nil
    ) -> ScheduleChangeProposal {
        ScheduleChangeProposal(
            date: date,
            kind: kind,
            distanceMiles: distanceMiles,
            durationSeconds: durationSeconds,
            exerciseType: exerciseType,
            rationale: "because the coach said so"
        )
    }

    // MARK: adjust_distance

    @Test func adjustDistanceUpdatesThePlannedDistance() throws {
        let context = try makeContext()
        let day = makeDate(day: 8)
        let exercise = insertExercise(on: day, distanceMiles: 6.0, in: context)

        let result = try CoachProposalApplier.apply(
            proposal(on: day, kind: .adjustDistance, distanceMiles: 4.0),
            in: context
        )

        #expect(result?.id == exercise.id)
        #expect(exercise.distanceMiles == 4.0)
        #expect(exercise.durationSeconds == 2400, "duration should be untouched")
    }

    @Test func adjustDistanceMatchesByCalendarDayNotTimestamp() throws {
        let context = try makeContext()
        let scheduled = makeDate(day: 8)
        let exercise = insertExercise(on: scheduled, in: context)
        // Model-emitted dates land at midnight; the session is at 07:00.
        let midnight = Calendar.current.startOfDay(for: scheduled)

        try CoachProposalApplier.apply(
            proposal(on: midnight, kind: .adjustDistance, distanceMiles: 3.0),
            in: context
        )

        #expect(exercise.distanceMiles == 3.0)
    }

    // MARK: adjust_duration

    @Test func adjustDurationUpdatesThePlannedDuration() throws {
        let context = try makeContext()
        let day = makeDate(day: 9)
        let exercise = insertExercise(on: day, in: context)

        try CoachProposalApplier.apply(
            proposal(on: day, kind: .adjustDuration, durationSeconds: 1800),
            in: context
        )

        #expect(exercise.durationSeconds == 1800)
        #expect(exercise.distanceMiles == 5.0, "distance should be untouched")
    }

    // MARK: change_type

    @Test func changeTypeUpdatesTheType() throws {
        let context = try makeContext()
        let day = makeDate(day: 10)
        let exercise = insertExercise(on: day, type: .tempoRun, in: context)

        try CoachProposalApplier.apply(
            proposal(on: day, kind: .changeType, exerciseType: .recoveryRun),
            in: context
        )

        #expect(exercise.type == .recoveryRun)
    }

    @Test func changeTypeRenamesOnlyADefaultName() throws {
        let context = try makeContext()
        let defaultNamed = insertExercise(on: makeDate(day: 11), type: .tempoRun, in: context)
        let customNamed = insertExercise(
            on: makeDate(day: 12), type: .tempoRun, name: "Race Simulation", in: context
        )

        try CoachProposalApplier.apply(
            proposal(on: makeDate(day: 11), kind: .changeType, exerciseType: .easyRun),
            in: context
        )
        try CoachProposalApplier.apply(
            proposal(on: makeDate(day: 12), kind: .changeType, exerciseType: .easyRun),
            in: context
        )

        #expect(defaultNamed.name == "Easy Run")
        #expect(customNamed.name == "Race Simulation", "a deliberate name survives")
    }

    // MARK: remove

    @Test func removeDeletesTheSession() throws {
        let context = try makeContext()
        let day = makeDate(day: 13)
        insertExercise(on: day, in: context)

        let result = try CoachProposalApplier.apply(
            proposal(on: day, kind: .remove), in: context
        )

        #expect(result == nil)
        let remaining = try context.fetch(FetchDescriptor<Exercise>())
        #expect(remaining.isEmpty)
    }

    @Test func removeDetachesASeriesMemberFirst() throws {
        let context = try makeContext()
        let seriesID = UUID()
        let day = makeDate(day: 14)
        insertExercise(on: day, seriesID: seriesID, in: context)
        let sibling = insertExercise(on: makeDate(day: 21), seriesID: seriesID, in: context)

        try CoachProposalApplier.apply(proposal(on: day, kind: .remove), in: context)

        // Removing one session must not read as a statement about the series.
        #expect(sibling.seriesID == seriesID)
        let remaining = try context.fetch(FetchDescriptor<Exercise>())
        #expect(remaining.count == 1)
        #expect(remaining.first?.id == sibling.id)
    }

    // MARK: add

    @Test func addInsertsANewSession() throws {
        let context = try makeContext()
        let day = makeDate(day: 15)

        let result = try CoachProposalApplier.apply(
            proposal(
                on: day,
                kind: .add,
                distanceMiles: 3.0,
                durationSeconds: 1500,
                exerciseType: .easyRun
            ),
            in: context
        )

        #expect(result != nil)
        #expect(result?.type == .easyRun)
        #expect(result?.name == "Easy Run")
        #expect(result?.distanceMiles == 3.0)
        #expect(result?.durationSeconds == 1500)
        #expect(result?.isCompleted == false)
        #expect(try context.fetch(FetchDescriptor<Exercise>()).count == 1)
    }

    @Test func addCarriesTheRationaleIntoNotes() throws {
        let context = try makeContext()
        let result = try CoachProposalApplier.apply(
            proposal(on: makeDate(day: 16), kind: .add, exerciseType: .run),
            in: context
        )
        #expect(result?.notes == "because the coach said so")
    }

    @Test func addRefusesADayThatIsAlreadyScheduled() throws {
        let context = try makeContext()
        let day = makeDate(day: 17)
        insertExercise(on: day, in: context)

        #expect(throws: CoachProposalApplier.Failure.dateAlreadyScheduled(day)) {
            try CoachProposalApplier.apply(
                proposal(on: day, kind: .add, exerciseType: .run), in: context
            )
        }
        #expect(try context.fetch(FetchDescriptor<Exercise>()).count == 1)
    }

    // MARK: failures

    @Test func missingSessionFailsAndMutatesNothing() throws {
        let context = try makeContext()
        insertExercise(on: makeDate(day: 8), in: context)
        let emptyDay = makeDate(day: 20)

        #expect(throws: CoachProposalApplier.Failure.noSessionOnDate(emptyDay)) {
            try CoachProposalApplier.apply(
                proposal(on: emptyDay, kind: .adjustDistance, distanceMiles: 2.0),
                in: context
            )
        }
        // Nothing invented, nothing touched.
        let all = try context.fetch(FetchDescriptor<Exercise>())
        #expect(all.count == 1)
        #expect(all.first?.distanceMiles == 5.0)
    }

    @Test func ambiguousDayFailsRatherThanGuessing() throws {
        let context = try makeContext()
        let day = makeDate(day: 22)
        insertExercise(on: day, distanceMiles: 5.0, in: context)
        insertExercise(on: day, distanceMiles: 8.0, in: context)

        #expect(throws: CoachProposalApplier.Failure.ambiguousDate(day, count: 2)) {
            try CoachProposalApplier.apply(
                proposal(on: day, kind: .adjustDistance, distanceMiles: 2.0),
                in: context
            )
        }
        let all = try context.fetch(FetchDescriptor<Exercise>())
        #expect(all.allSatisfy { $0.distanceMiles != 2.0 })
    }

    @Test func recordedSessionIsNotReplanned() throws {
        let context = try makeContext()
        let day = makeDate(day: 23)
        insertExercise(
            on: day,
            workout: Workout(durationSeconds: 2400, distanceMiles: 5.0),
            in: context
        )

        #expect(throws: CoachProposalApplier.Failure.alreadyRecorded(day)) {
            try CoachProposalApplier.apply(
                proposal(on: day, kind: .adjustDistance, distanceMiles: 2.0),
                in: context
            )
        }
    }

    @Test func removeKeepsRecordedHistory() throws {
        let context = try makeContext()
        let day = makeDate(day: 24)
        insertExercise(
            on: day,
            workout: Workout(durationSeconds: 2400, distanceMiles: 5.0),
            in: context
        )

        #expect(throws: CoachProposalApplier.Failure.alreadyRecorded(day)) {
            try CoachProposalApplier.apply(proposal(on: day, kind: .remove), in: context)
        }
        #expect(try context.fetch(FetchDescriptor<Exercise>()).count == 1)
    }

    // MARK: workout prefill

    @Test func prefillCarriesEveryStatedField() {
        let day = makeDate(day: 25)
        let prefill = CoachProposalApplier.prefill(from: WorkoutProposal(
            date: day,
            exerciseType: .tempoRun,
            distanceMiles: 6.2,
            durationSeconds: 2700,
            perceivedExertion: 8,
            feeling: 4,
            notes: "held pace"
        ))

        #expect(prefill.name == "Tempo Run")
        #expect(prefill.type == .tempoRun)
        #expect(prefill.date == day)
        #expect(prefill.distanceMiles == 6.2)
        #expect(prefill.durationSeconds == 2700)
        #expect(prefill.perceivedExertion == 8)
        #expect(prefill.feeling == 4)
        #expect(prefill.notes == "held pace")
    }

    @Test func prefillLeavesUnstatedRatingsUnset() {
        let prefill = CoachProposalApplier.prefill(from: WorkoutProposal(
            date: makeDate(day: 26),
            exerciseType: .run
        ))

        // nil must survive to the form as "not recorded", never as a number
        // the athlete did not give.
        #expect(prefill.perceivedExertion == nil)
        #expect(prefill.feeling == nil)
        #expect(prefill.distanceMiles == nil)
        #expect(prefill.durationSeconds == 0)
        #expect(prefill.notes == "")
    }

    @Test func prefillKeepsRatingsIndependent() {
        let exertionOnly = CoachProposalApplier.prefill(from: WorkoutProposal(
            date: makeDate(day: 27), exerciseType: .run, perceivedExertion: 9
        ))
        let feelingOnly = CoachProposalApplier.prefill(from: WorkoutProposal(
            date: makeDate(day: 27), exerciseType: .run, feeling: 2
        ))

        #expect(exertionOnly.perceivedExertion == 9)
        #expect(exertionOnly.feeling == nil, "exertion must not imply a feeling")
        #expect(feelingOnly.feeling == 2)
        #expect(feelingOnly.perceivedExertion == nil, "feeling must not imply an exertion")
    }

    // MARK: strength day

    private func strengthProposal(
        weekdayIndex: Int = 5,
        exercises: [PlannedStrengthExercise]
    ) -> StrengthDayProposal {
        StrengthDayProposal(
            weekdayIndex: weekdayIndex,
            exercises: exercises,
            rationale: "test rationale"
        )
    }

    private func fetchStrength(in context: ModelContext) throws -> [StrengthExercise] {
        try context.fetch(FetchDescriptor<StrengthExercise>())
    }

    @Test func strengthDayInsertsTheBatchInOrderAtTheLaneEnd() throws {
        let context = try makeContext()
        let existing = StrengthExercise(
            name: "Plank", muscleGroup: .core, weekdayIndex: 5, sortOrder: 0
        )
        context.insert(existing)
        let otherDay = StrengthExercise(
            name: "Tuesday Curl", muscleGroup: .biceps, weekdayIndex: 2, sortOrder: 0
        )
        context.insert(otherDay)

        let outcome = CoachProposalApplier.apply(
            strengthProposal(exercises: [
                PlannedStrengthExercise(name: "Squat", muscleGroup: .quads),
                PlannedStrengthExercise(name: "Bench Press", muscleGroup: .chest),
            ]),
            library: [],
            in: context
        )

        #expect(outcome.inserted == ["Squat", "Bench Press"])
        #expect(outcome.skipped.isEmpty)
        let friday = try fetchStrength(in: context)
            .filter { $0.weekdayIndex == 5 }
            .sorted { $0.sortOrder < $1.sortOrder }
        #expect(friday.map(\.name) == ["Plank", "Squat", "Bench Press"])
        #expect(friday.map(\.sortOrder) == [0, 1, 2], "dense order appended after existing")
        #expect(friday.allSatisfy { !$0.isOffloaded })
        #expect(otherDay.sortOrder == 0, "other lanes untouched")
    }

    @Test func strengthDayCarriesTheProposedPlan() throws {
        let context = try makeContext()

        CoachProposalApplier.apply(
            strengthProposal(exercises: [
                PlannedStrengthExercise(
                    name: "Squat", muscleGroup: .quads, plannedSets: 3, plannedReps: 5
                ),
            ]),
            library: [],
            in: context
        )

        let inserted = try #require(try fetchStrength(in: context).first)
        #expect(inserted.plannedSets == 3)
        #expect(inserted.plannedReps == 5)
        #expect(inserted.muscleGroup == .quads)
        #expect(inserted.libraryExerciseID == nil, "no library match, no provenance")
    }

    @Test func strengthDayMatchesLibraryNamesForProvenance() throws {
        let context = try makeContext()
        let library = [
            LibraryExercise(
                id: "barbell-bench-press",
                name: "Barbell Bench Press",
                details: "details",
                muscleGroup: .chest,
                equipment: "Barbell",
                difficulty: "Intermediate"
            ),
        ]

        let outcome = CoachProposalApplier.apply(
            strengthProposal(exercises: [
                // Different case + trailing space: still the library entry.
                PlannedStrengthExercise(name: "barbell bench press ", muscleGroup: .other),
            ]),
            library: library,
            in: context
        )

        #expect(outcome.inserted == ["Barbell Bench Press"], "canonical library name")
        let inserted = try #require(try fetchStrength(in: context).first)
        #expect(inserted.libraryExerciseID == "barbell-bench-press")
        #expect(inserted.muscleGroup == .chest, "library group wins over the proposal's")
    }

    @Test func strengthDayCreatesLiftsWithTheLibraryMetric() throws {
        let context = try makeContext()
        let library = [
            LibraryExercise(
                id: "plank", name: "Plank", details: "", muscleGroup: .core,
                equipment: "Bodyweight", difficulty: "Beginner", primaryMetric: .time
            ),
        ]
        _ = CoachProposalApplier.apply(
            strengthProposal(exercises: [
                PlannedStrengthExercise(name: "Plank", muscleGroup: .core),
                PlannedStrengthExercise(name: "Made-Up Move", muscleGroup: .other),
            ]),
            library: library,
            in: context
        )
        let lifts = try context.fetch(FetchDescriptor<StrengthLift>())
        #expect(lifts.first { $0.liftKey == "plank" }?.primaryMetric == .time)
        #expect(lifts.first { $0.liftKey == "name:made-up move" }?.primaryMetric == .weight)
        #expect(lifts.count == 2)
    }

    @Test func strengthDaySkipsNamesAlreadyInTheActiveLane() throws {
        let context = try makeContext()
        context.insert(StrengthExercise(
            name: "Bench Press", muscleGroup: .chest, weekdayIndex: 5, sortOrder: 0
        ))

        let outcome = CoachProposalApplier.apply(
            strengthProposal(exercises: [
                PlannedStrengthExercise(name: "bench press", muscleGroup: .chest),
                PlannedStrengthExercise(name: "Row", muscleGroup: .back),
            ]),
            library: [],
            in: context
        )

        #expect(outcome.skipped == ["bench press"])
        #expect(outcome.inserted == ["Row"])
        let friday = try fetchStrength(in: context)
        #expect(friday.count == 2, "the duplicate was not inserted")
        #expect(friday.contains { $0.name == "Bench Press" && $0.sortOrder == 0 })
    }

    @Test func strengthDaySkipsDuplicatesInsideTheProposalItself() throws {
        let context = try makeContext()

        let outcome = CoachProposalApplier.apply(
            strengthProposal(exercises: [
                PlannedStrengthExercise(name: "Squat", muscleGroup: .quads),
                PlannedStrengthExercise(name: "Squat ", muscleGroup: .quads),
            ]),
            library: [],
            in: context
        )

        #expect(outcome.inserted == ["Squat"])
        #expect(outcome.skipped == ["Squat "])
        #expect(try fetchStrength(in: context).count == 1)
    }

    @Test func strengthDayIgnoresAnOffloadedSameName() throws {
        let context = try makeContext()
        context.insert(StrengthExercise(
            name: "Bench Press", muscleGroup: .chest, weekdayIndex: 5,
            isOffloaded: true, sortOrder: 0
        ))

        let outcome = CoachProposalApplier.apply(
            strengthProposal(exercises: [
                PlannedStrengthExercise(name: "Bench Press", muscleGroup: .chest),
            ]),
            library: [],
            in: context
        )

        // Offloaded is deliberately out of the plan; re-planning the lift is
        // the point of accepting the proposal, not a duplicate.
        #expect(outcome.inserted == ["Bench Press"])
        #expect(outcome.skipped.isEmpty)
        let friday = try fetchStrength(in: context)
        #expect(friday.count == 2)
        #expect(friday.contains { !$0.isOffloaded && $0.name == "Bench Press" })
    }

    // MARK: strength exercise updates

    private func updateProposal(
        weekdayIndex: Int = 5,
        name: String = "Bench Press",
        kind: StrengthExerciseChangeKind = .remove,
        newWeekdayIndex: Int? = nil
    ) -> StrengthExerciseUpdateProposal {
        StrengthExerciseUpdateProposal(
            weekdayIndex: weekdayIndex,
            exerciseName: name,
            kind: kind,
            newWeekdayIndex: newWeekdayIndex,
            rationale: "test rationale"
        )
    }

    @Test func updateRemovesFromTheActiveLane() throws {
        let context = try makeContext()
        context.insert(StrengthExercise(name: "Bench Press", weekdayIndex: 5, sortOrder: 0))
        context.insert(StrengthExercise(name: "Row", weekdayIndex: 5, sortOrder: 1))

        try CoachProposalApplier.apply(updateProposal(), in: context)

        let friday = try fetchStrength(in: context)
        #expect(friday.map(\.name) == ["Row"])
        #expect(friday.first?.sortOrder == 1, "survivors keep their order, like the board's swipe-delete")
    }

    @Test func updateRemoveFallsBackToTheOffloadedSection() throws {
        let context = try makeContext()
        context.insert(StrengthExercise(
            name: "Bench Press", weekdayIndex: 5, isOffloaded: true, sortOrder: 0
        ))

        try CoachProposalApplier.apply(updateProposal(), in: context)

        #expect(try fetchStrength(in: context).isEmpty)
    }

    @Test func updateRemovePrefersTheActiveEntryOnANameTie() throws {
        let context = try makeContext()
        let active = StrengthExercise(name: "Bench Press", weekdayIndex: 5, sortOrder: 0)
        let shelved = StrengthExercise(
            name: "bench press", weekdayIndex: 5, isOffloaded: true, sortOrder: 0
        )
        context.insert(active)
        context.insert(shelved)

        try CoachProposalApplier.apply(updateProposal(name: "BENCH PRESS"), in: context)

        let remaining = try fetchStrength(in: context)
        #expect(remaining.count == 1)
        #expect(remaining.first?.isOffloaded == true, "the offloaded entry survives")
    }

    @Test func updateOffloadAppendsToTheOffloadedSection() throws {
        let context = try makeContext()
        context.insert(StrengthExercise(name: "Bench Press", weekdayIndex: 5, sortOrder: 1))
        context.insert(StrengthExercise(
            name: "Old Squat", weekdayIndex: 5, isOffloaded: true, sortOrder: 0
        ))

        try CoachProposalApplier.apply(updateProposal(kind: .offload), in: context)

        let offloaded = StrengthBoardPlanner.lane(
            try fetchStrength(in: context), day: 5, offloaded: true
        )
        #expect(offloaded.map(\.name) == ["Old Squat", "Bench Press"])
        #expect(offloaded.map(\.sortOrder) == [0, 1], "destination lane renumbered dense")
    }

    @Test func updateOnboardAppendsToTheActiveLane() throws {
        let context = try makeContext()
        context.insert(StrengthExercise(name: "Row", weekdayIndex: 5, sortOrder: 0))
        context.insert(StrengthExercise(
            name: "Bench Press", weekdayIndex: 5, isOffloaded: true, sortOrder: 0
        ))

        try CoachProposalApplier.apply(updateProposal(kind: .onboard), in: context)

        let active = StrengthBoardPlanner.lane(
            try fetchStrength(in: context), day: 5, offloaded: false
        )
        #expect(active.map(\.name) == ["Row", "Bench Press"])
        #expect(active.map(\.sortOrder) == [0, 1])
    }

    @Test func updateMoveToDayAppendsAndKeepsTheSection() throws {
        let context = try makeContext()
        context.insert(StrengthExercise(
            name: "Bench Press", weekdayIndex: 5, isOffloaded: true, sortOrder: 0
        ))
        context.insert(StrengthExercise(name: "Saturday Curl", weekdayIndex: 6, sortOrder: 0))

        try CoachProposalApplier.apply(
            updateProposal(kind: .moveToDay, newWeekdayIndex: 6), in: context
        )

        let saturdayOffloaded = StrengthBoardPlanner.lane(
            try fetchStrength(in: context), day: 6, offloaded: true
        )
        #expect(saturdayOffloaded.map(\.name) == ["Bench Press"],
                "offloaded stays offloaded across the move")
        #expect(saturdayOffloaded.first?.sortOrder == 0)
    }

    @Test func updateMoveToDayRejectsANameTheDestinationAlreadyHas() throws {
        let context = try makeContext()
        context.insert(StrengthExercise(name: "Bench Press", weekdayIndex: 5, sortOrder: 0))
        context.insert(StrengthExercise(name: "bench press", weekdayIndex: 6, sortOrder: 0))

        #expect(throws: CoachProposalApplier.Failure.strengthExerciseAlreadyInLane(
            name: "Bench Press", weekdayName: "Saturday"
        )) {
            try CoachProposalApplier.apply(
                updateProposal(kind: .moveToDay, newWeekdayIndex: 6), in: context
            )
        }
        #expect(try fetchStrength(in: context).count == 2, "nothing moved")
    }

    @Test func updateFailsLoudlyWhenTheNameIsNotOnTheBoard() throws {
        let context = try makeContext()
        context.insert(StrengthExercise(name: "Row", weekdayIndex: 5, sortOrder: 0))

        #expect(throws: CoachProposalApplier.Failure.strengthExerciseNotFound(
            name: "Bench Press", weekdayName: "Friday"
        )) {
            try CoachProposalApplier.apply(updateProposal(), in: context)
        }
    }

    @Test func updateOffloadFailsWhenTheExerciseIsAlreadyOffloaded() throws {
        let context = try makeContext()
        context.insert(StrengthExercise(
            name: "Bench Press", weekdayIndex: 5, isOffloaded: true, sortOrder: 0
        ))

        // Offloading reads the active lane; an already-offloaded exercise
        // isn't there to offload again.
        #expect(throws: CoachProposalApplier.Failure.strengthExerciseNotFound(
            name: "Bench Press", weekdayName: "Friday"
        )) {
            try CoachProposalApplier.apply(updateProposal(kind: .offload), in: context)
        }
    }
}

// MARK: - Coach Chat Store Tests

/// A coach whose chat stream is scripted by the test.
private struct ScriptedCoachService: AICoachService {
    /// Events yielded in order before the stream finishes.
    var events: [CoachEvent] = []
    /// Thrown after `events` have been yielded, when non-nil.
    var failure: Error?
    /// Thrown from `loadModel()`, when non-nil.
    var loadFailure: Error?
    /// Whether the stub reports its weights as already on disk.
    var isModelCached: Bool = true
    /// Byte progress emitted from `loadModel()` before it returns.
    var emittedProgress: [AICoachDownloadProgress] = []
    /// Simulated download size for the call to action.
    var approximateDownloadBytes: Int64 = 4_000_000_000
    /// Counts `loadModel()` calls, so a test can prove nothing loaded.
    final class LoadCounter: @unchecked Sendable { var count = 0 }
    let loadCounter = LoadCounter()
    /// Captures the request the store actually sent.
    final class Captured: @unchecked Sendable {
        var request: CoachChatRequest?
    }
    let captured = Captured()

    /// Holds the progress callback the store installs, since a struct's
    /// setter cannot store it directly.
    final class ProgressBox: @unchecked Sendable {
        var handler: (@Sendable (AICoachDownloadProgress) -> Void)?
    }
    let progressBox = ProgressBox()

    var onDownloadProgress: (@Sendable (AICoachDownloadProgress) -> Void)? {
        get { progressBox.handler }
        nonmutating set { progressBox.handler = newValue }
    }

    func loadModel() async throws {
        loadCounter.count += 1
        for progress in emittedProgress {
            progressBox.handler?(progress)
            await Task.yield()
        }
        if let loadFailure { throw loadFailure }
    }

    func suggestAdaptations(_ request: CoachingRequest) async throws -> CoachingResponse {
        CoachingResponse(narrative: "")
    }

    func streamSuggestion(_ request: CoachingRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish() }
    }

    func streamChat(_ request: CoachChatRequest) -> AsyncThrowingStream<CoachEvent, Error> {
        captured.request = request
        let events = events
        let failure = failure
        return AsyncThrowingStream { continuation in
            for event in events { continuation.yield(event) }
            continuation.finish(throwing: failure)
        }
    }
}

@MainActor
struct CoachChatStoreTests {

    private func makeStore(ready: Bool = true) async -> CoachChatStore {
        let store = CoachChatStore()
        if ready {
            await store.prepareModel(coach: ScriptedCoachService())
        }
        return store
    }

    private func context() -> CoachingRequest {
        CoachingRequest(
            recentWorkouts: [
                CoachWorkout(
                    date: Date(),
                    type: .easyRun,
                    distanceMiles: 4.0,
                    durationSeconds: 2100,
                    feeling: nil,
                    perceivedExertion: nil,
                    notes: ""
                )
            ],
            upcomingExercises: [],
            useMetricUnits: false
        )
    }

    // MARK: model lifecycle

    @Test func cachedModelLoadsStraightToReady() async {
        let store = CoachChatStore()
        #expect(store.modelPhase == .unknown)
        await store.prepareModel(coach: ScriptedCoachService())
        #expect(store.modelPhase == .ready)
        #expect(store.canSend)
    }

    @Test func uncachedModelStopsAtNotDownloaded() async {
        // A multi-gigabyte download is never started implicitly.
        let store = CoachChatStore()
        var coach = ScriptedCoachService()
        coach.isModelCached = false
        await store.prepareModel(coach: coach)

        #expect(store.modelPhase == .notDownloaded)
        #expect(store.modelPhase.needsDownload)
        #expect(!store.canSend, "chat must be gated until the model exists")
    }

    @Test func checkAvailabilityNeverLoadsTheModel() {
        // Home calls this on every launch. Loading 4.3 GB of weights there for
        // a feature the athlete may not open would spike memory for nothing.
        let store = CoachChatStore()
        let coach = ScriptedCoachService()
        store.checkAvailability(coach: coach)

        #expect(store.modelPhase == .downloaded)
        #expect(coach.loadCounter.count == 0, "checkAvailability must not load")
        #expect(!store.canSend, "downloaded is not yet ready to generate")
    }

    @Test func checkAvailabilityReportsAMissingModel() {
        let store = CoachChatStore()
        var coach = ScriptedCoachService()
        coach.isModelCached = false
        store.checkAvailability(coach: coach)

        #expect(store.modelPhase == .notDownloaded)
        #expect(coach.loadCounter.count == 0)
    }

    @Test func downloadedPhaseReadsAsUsableButNotReady() {
        // The Home card should present a downloaded-but-unloaded coach as live,
        // because tapping it works — it just needs a moment.
        #expect(CoachModelPhase.downloaded.isUsable)
        #expect(!CoachModelPhase.downloaded.isReady)
        #expect(!CoachModelPhase.downloaded.needsDownload)
        #expect(!CoachModelPhase.downloaded.isBusy)
        #expect(!CoachModelPhase.notDownloaded.isUsable)
        #expect(!CoachModelPhase.downloading(
            AICoachDownloadProgress(completedBytes: 1, totalBytes: 2)
        ).isUsable)
        #expect(!CoachModelPhase.failed("x").isUsable)
    }

    @Test func checkAvailabilityThenPrepareReachesReady() async {
        let store = CoachChatStore()
        let coach = ScriptedCoachService()
        store.checkAvailability(coach: coach)
        #expect(store.modelPhase == .downloaded)

        await store.prepareModel(coach: coach)
        #expect(store.modelPhase == .ready)
        #expect(coach.loadCounter.count == 1)
    }

    @Test func downloadModelIsWhatActuallyStartsTheDownload() async {
        let store = CoachChatStore()
        var coach = ScriptedCoachService()
        coach.isModelCached = false
        await store.prepareModel(coach: coach)
        #expect(store.modelPhase == .notDownloaded)

        await store.downloadModel(coach: coach)
        #expect(store.modelPhase == .ready)
        #expect(store.canSend)
    }

    @Test func downloadReportsIncrementalByteProgress() async {
        let store = CoachChatStore()
        var coach = ScriptedCoachService()
        coach.isModelCached = false
        coach.emittedProgress = [
            AICoachDownloadProgress(completedBytes: 1_000_000_000, totalBytes: 4_000_000_000),
            AICoachDownloadProgress(completedBytes: 3_000_000_000, totalBytes: 4_000_000_000),
        ]

        var seen: [Double] = []
        await withTaskGroup(of: Void.self) { group in
            group.addTask { @MainActor in
                await store.downloadModel(coach: coach)
            }
            group.addTask { @MainActor in
                for _ in 0..<200 {
                    if case .downloading(let progress) = store.modelPhase,
                       let fraction = progress.fraction,
                       seen.last != fraction {
                        seen.append(fraction)
                    }
                    await Task.yield()
                }
            }
        }

        // The point of the byte weighting: the bar moves through the middle,
        // not from 0 straight to done.
        #expect(seen.contains { $0 > 0.1 && $0 < 0.9 }, "saw fractions: \(seen)")
        #expect(store.modelPhase == .ready)
    }

    @Test func failedDownloadOffersARetry() async {
        let store = CoachChatStore()
        var coach = ScriptedCoachService()
        coach.isModelCached = false
        coach.loadFailure = AICoachError.modelNotLoaded
        await store.downloadModel(coach: coach)

        guard case .failed(let reason) = store.modelPhase else {
            Issue.record("expected a failed phase, got \(store.modelPhase)")
            return
        }
        #expect(!reason.isEmpty)
        #expect(store.modelPhase.needsDownload, "a failure must be retryable")
        #expect(!store.canSend)
    }

    @Test func refreshDoesNotClobberAnUnseenFailure() async {
        let store = CoachChatStore()
        var coach = ScriptedCoachService()
        coach.isModelCached = false
        coach.loadFailure = AICoachError.modelNotLoaded
        await store.downloadModel(coach: coach)

        store.checkAvailability(coach: coach)
        await store.prepareModel(coach: coach)
        guard case .failed = store.modelPhase else {
            Issue.record("the failure should survive a refresh")
            return
        }
    }

    @Test func phaseFlagsAreConsistent() {
        let progress = AICoachDownloadProgress(completedBytes: 1, totalBytes: 2)
        #expect(CoachModelPhase.ready.isReady)
        #expect(!CoachModelPhase.ready.isBusy)
        #expect(!CoachModelPhase.ready.needsDownload)
        #expect(CoachModelPhase.notDownloaded.needsDownload)
        #expect(!CoachModelPhase.notDownloaded.isBusy)
        #expect(CoachModelPhase.downloading(progress).isBusy)
        #expect(!CoachModelPhase.downloading(progress).needsDownload)
        #expect(CoachModelPhase.loadingIntoMemory.isBusy)
        #expect(!CoachModelPhase.downloaded.isBusy)
        #expect(CoachModelPhase.failed("x").needsDownload)
        #expect(!CoachModelPhase.unknown.isBusy)
        #expect(!CoachModelPhase.unknown.needsDownload)
    }

    @Test func downloadIsIgnoredWhileAlreadyBusyOrReady() async {
        let store = await makeStore()
        #expect(store.modelPhase == .ready)
        // Re-entry must not knock a ready model back into downloading.
        await store.downloadModel(coach: ScriptedCoachService())
        #expect(store.modelPhase == .ready)
    }

    // MARK: sending

    @Test func sendAppendsUserThenCoachAndAccumulatesText() async {
        let store = await makeStore()
        var coach = ScriptedCoachService()
        coach.events = [.textChunk("Nice "), .textChunk("work."), .textChunk(" Keep going.")]

        await store.send("How am I doing?", coach: coach, context: context())

        #expect(store.messages.count == 2)
        #expect(store.messages[0].role == .user)
        #expect(store.messages[0].text == "How am I doing?")
        #expect(store.messages[1].role == .coach)
        #expect(store.messages[1].text == "Nice work. Keep going.")
        #expect(!store.isGenerating)
    }

    @Test func sendTrimsWhitespaceAndIgnoresBlankInput() async {
        let store = await makeStore()
        var coach = ScriptedCoachService()
        coach.events = [.textChunk("hi")]

        await store.send("   \n  ", coach: coach, context: context())
        #expect(store.messages.isEmpty)

        await store.send("  hello  ", coach: coach, context: context())
        #expect(store.messages.first?.text == "hello")
    }

    @Test func replyActionIsTreatedAsText() async {
        let store = await makeStore()
        var coach = ScriptedCoachService()
        coach.events = [.action(.reply("Straight from the chat tool."))]

        await store.send("hi", coach: coach, context: context())

        #expect(store.messages.last?.text == "Straight from the chat tool.")
        #expect(store.pendingProposals.isEmpty)
    }

    // MARK: context attachment

    @Test func firstSendAttachesContextAndSecondDoesNot() async {
        let store = await makeStore()
        var coach = ScriptedCoachService()
        coach.events = [.textChunk("ok")]

        #expect(!store.hasAttachedContext)
        await store.send("first", coach: coach, context: context())
        #expect(coach.captured.request?.context != nil)
        #expect(store.hasAttachedContext)

        await store.send("second", coach: coach, context: context())
        #expect(coach.captured.request?.context == nil)
    }

    @Test func aFailedFirstTurnDoesNotConsumeTheContext() async {
        let store = await makeStore()
        var failing = ScriptedCoachService()
        failing.failure = AICoachError.modelNotLoaded
        await store.send("first", coach: failing, context: context())

        // The snapshot never reached a transcript the model kept, so the next
        // turn must still carry it.
        #expect(!store.hasAttachedContext)
        #expect(store.errorMessage != nil)

        var succeeding = ScriptedCoachService()
        succeeding.events = [.textChunk("ok")]
        await store.send("again", coach: succeeding, context: context())
        #expect(succeeding.captured.request?.context != nil)
    }

    @Test func sentRequestExcludesThePlaceholderCoachTurn() async {
        let store = await makeStore()
        var coach = ScriptedCoachService()
        coach.events = [.textChunk("ok")]

        await store.send("hi", coach: coach, context: context())

        let sent = coach.captured.request?.messages ?? []
        #expect(sent.count == 1)
        #expect(sent.last?.role == .user)
    }

    // MARK: proposals

    @Test func proposalLandsPendingKeyedByItsCoachTurn() async {
        let store = await makeStore()
        let proposal = WorkoutProposal(date: Date(), exerciseType: .easyRun, distanceMiles: 5)
        var coach = ScriptedCoachService()
        coach.events = [.textChunk("Logging that."), .action(.recordWorkout(proposal))]

        await store.send("I ran 5 miles", coach: coach, context: context())

        let coachTurn = store.messages.last { $0.role == .coach }
        #expect(coachTurn != nil)
        #expect(store.proposal(for: coachTurn!.id) == .recordWorkout(proposal))
        #expect(store.pendingProposals.count == 1)
    }

    @Test func onlyTheFirstProposalOfATurnIsKept() async {
        // A small model routinely emits the same call two or three times in one
        // pass, each slightly different. Overwriting made the proposal card
        // rewrite itself and left the athlete approving whichever landed last.
        let store = await makeStore()
        let first = WorkoutProposal(date: Date(), exerciseType: .easyRun, distanceMiles: 5)
        let second = WorkoutProposal(date: Date(), exerciseType: .tempoRun, distanceMiles: 8)
        var coach = ScriptedCoachService()
        coach.events = [
            .action(.recordWorkout(first)),
            .action(.recordWorkout(second)),
            .action(.suggestScheduleChange(ScheduleChangeProposal(
                date: Date(), kind: .remove, rationale: "and this too"
            ))),
        ]

        await store.send("I ran 5 miles", coach: coach, context: context())

        let id = store.messages.last { $0.role == .coach }!.id
        #expect(store.proposal(for: id) == .recordWorkout(first))
        #expect(store.pendingProposals.count == 1)
    }

    @Test func textAfterADuplicateCallStillReachesTheBubble() async {
        // Dropping the extra call must not drop the turn's prose with it.
        let store = await makeStore()
        let proposal = WorkoutProposal(date: Date(), exerciseType: .run, distanceMiles: 3)
        var coach = ScriptedCoachService()
        coach.events = [
            .action(.recordWorkout(proposal)),
            .action(.recordWorkout(proposal)),
            .action(.reply("Nice work.")),
        ]

        await store.send("I ran 3 miles", coach: coach, context: context())

        let coachTurn = store.messages.last { $0.role == .coach }!
        #expect(coachTurn.text.contains("Nice work."))
        #expect(store.proposal(for: coachTurn.id) == .recordWorkout(proposal))
    }

    @Test func resolvingAProposalClearsIt() async {
        let store = await makeStore()
        var coach = ScriptedCoachService()
        coach.events = [.action(.suggestScheduleChange(ScheduleChangeProposal(
            date: Date(), kind: .remove, rationale: "too much"
        )))]
        await store.send("change my plan", coach: coach, context: context())

        let id = store.messages.last { $0.role == .coach }!.id
        store.resolveProposal(for: id)
        #expect(store.proposal(for: id) == nil)
    }

    @Test func confirmingAProposalAppendsANote() async {
        let store = await makeStore()
        var coach = ScriptedCoachService()
        coach.events = [.action(.recordWorkout(WorkoutProposal(date: Date(), exerciseType: .run)))]
        await store.send("record it", coach: coach, context: context())

        let id = store.messages.last { $0.role == .coach }!.id
        store.confirmProposal(for: id, note: "Saved.")

        #expect(store.proposal(for: id) == nil)
        #expect(store.messages.last?.text == "Saved.")
        #expect(store.messages.last?.role == .coach)
    }

    @Test func aProposalOnlyTurnKeepsItsBubble() async {
        let store = await makeStore()
        var coach = ScriptedCoachService()
        coach.events = [.action(.recordWorkout(WorkoutProposal(date: Date(), exerciseType: .run)))]

        await store.send("record it", coach: coach, context: context())

        // No text arrived, but the bubble must survive to host the proposal.
        #expect(store.messages.count == 2)
        #expect(store.messages.last?.role == .coach)
    }

    // MARK: rejected tool calls

    @Test func rejectedToolCallIsSurfacedNotSwallowed() async {
        let store = await makeStore()
        var coach = ScriptedCoachService()
        coach.events = [.rejectedToolCall(reason: "malformed_syntax")]

        await store.send("garble it", coach: coach, context: context())

        let text = store.messages.last?.text ?? ""
        #expect(text.contains("malformed_syntax"))
        #expect(store.pendingProposals.isEmpty)
    }

    // MARK: errors

    @Test func failureSurfacesAndLeavesNoBlankBubble() async {
        let store = await makeStore()
        var coach = ScriptedCoachService()
        coach.failure = AICoachError.modelNotLoaded

        await store.send("hi", coach: coach, context: context())

        #expect(store.errorMessage != nil)
        #expect(!store.isGenerating, "a failure must not wedge the composer")
        #expect(store.messages.count == 1, "the empty coach turn is pruned")
        #expect(store.messages[0].role == .user)
    }

    @Test func partialTextIsKeptWhenGenerationThenFails() async {
        let store = await makeStore()
        var coach = ScriptedCoachService()
        coach.events = [.textChunk("Here is what I think")]
        coach.failure = AICoachError.modelNotLoaded

        await store.send("hi", coach: coach, context: context())

        #expect(store.messages.last?.text == "Here is what I think")
        #expect(store.errorMessage != nil)
    }

    @Test func aNewSendClearsThePreviousError() async {
        let store = await makeStore()
        var failing = ScriptedCoachService()
        failing.failure = AICoachError.modelNotLoaded
        await store.send("hi", coach: failing, context: context())
        #expect(store.errorMessage != nil)

        var succeeding = ScriptedCoachService()
        succeeding.events = [.textChunk("better")]
        await store.send("again", coach: succeeding, context: context())
        #expect(store.errorMessage == nil)
    }

    // MARK: lifecycle

    @Test func cancelStopsGenerating() async {
        let store = await makeStore()
        store.cancel()
        #expect(!store.isGenerating)
    }

    @Test func clearResetsEverythingAndReArmsContext() async {
        let store = await makeStore()
        var coach = ScriptedCoachService()
        coach.events = [
            .textChunk("ok"),
            .action(.recordWorkout(WorkoutProposal(date: Date(), exerciseType: .run))),
        ]
        await store.send("record it", coach: coach, context: context())
        #expect(!store.messages.isEmpty)
        #expect(store.hasAttachedContext)

        store.clear()

        #expect(store.messages.isEmpty)
        #expect(store.pendingProposals.isEmpty)
        #expect(store.errorMessage == nil)
        #expect(!store.hasAttachedContext, "the next question needs a fresh snapshot")
        // Clearing the transcript is not unloading the model.
        #expect(store.modelPhase == .ready)
    }

    @Test func clearedConversationReattachesContextOnNextSend() async {
        let store = await makeStore()
        var coach = ScriptedCoachService()
        coach.events = [.textChunk("ok")]
        await store.send("first", coach: coach, context: context())
        store.clear()

        await store.send("fresh start", coach: coach, context: context())
        #expect(coach.captured.request?.context != nil)
    }

    // MARK: entry-card preview

    @Test func lastCoachReplyIsNilUntilTheCoachSpeaks() async {
        let store = await makeStore()
        #expect(store.lastCoachReply == nil)

        var coach = ScriptedCoachService()
        coach.events = [.textChunk("Looking strong.")]
        await store.send("hi", coach: coach, context: context())
        #expect(store.lastCoachReply == "Looking strong.")
    }
}

// MARK: - Coach Download Progress Tests

struct AICoachDownloadProgressTests {

    @Test func fractionIsBytesCompletedOverTotal() {
        let progress = AICoachDownloadProgress(
            completedBytes: 1_000_000, totalBytes: 4_000_000
        )
        #expect(progress.fraction == 0.25)
    }

    @Test func fractionIsNilWithoutAKnownTotal() {
        // An unknown total must render as indeterminate, not as 0%.
        #expect(AICoachDownloadProgress(completedBytes: 500, totalBytes: 0).fraction == nil)
    }

    @Test func fractionIsClampedToZeroAndOne() {
        // A directory scan can briefly overshoot while a completed file is
        // moved out of the .incomplete staging area.
        let over = AICoachDownloadProgress(completedBytes: 9_000, totalBytes: 4_000)
        #expect(over.fraction == 1.0)
        let under = AICoachDownloadProgress(completedBytes: -10, totalBytes: 4_000)
        #expect(under.fraction == 0.0)
    }

    @Test func descriptionNamesBothAmounts() {
        let progress = AICoachDownloadProgress(
            completedBytes: 1_200_000_000, totalBytes: 4_372_000_000
        )
        let text = CoachChatView.byteProgressDescription(progress)
        #expect(text.contains("of"))
        #expect(text.contains("GB"))
    }

    @Test func descriptionOmitsTheTotalWhenUnknown() {
        let progress = AICoachDownloadProgress(completedBytes: 1_200_000, totalBytes: 0)
        #expect(!CoachChatView.byteProgressDescription(progress).contains("of"))
    }

    @Test func rateIsAbsentUntilOneHasBeenMeasured() {
        let progress = AICoachDownloadProgress(
            completedBytes: 1_000, totalBytes: 4_000
        )
        #expect(progress.bytesPerSecond == nil)
        #expect(progress.estimatedSecondsRemaining == nil)
        #expect(CoachChatView.rateDescription(progress) == nil)
    }

    @Test func remainingTimeIsRemainingBytesOverTheRate() {
        let progress = AICoachDownloadProgress(
            completedBytes: 1_000_000_000,
            totalBytes: 5_000_000_000,
            bytesPerSecond: 4_000_000
        )
        // 4 GB left at 4 MB/s = 1000 s.
        #expect(progress.estimatedSecondsRemaining == 1_000)
    }

    @Test func remainingTimeIsSuppressedAtACollapsedRate() {
        // At a few hundred bytes a second the estimate would read as days,
        // which is noise rather than information.
        let progress = AICoachDownloadProgress(
            completedBytes: 1_000, totalBytes: 4_000_000_000, bytesPerSecond: 200
        )
        #expect(progress.estimatedSecondsRemaining == nil)
    }

    @Test func rateDescriptionNamesSpeedAndTimeRemaining() throws {
        let progress = AICoachDownloadProgress(
            completedBytes: 1_000_000_000,
            totalBytes: 5_000_000_000,
            bytesPerSecond: 4_000_000
        )
        let text = try #require(CoachChatView.rateDescription(progress))
        #expect(text.contains("/s"))
        #expect(text.contains("left"))
    }

    @Test func rateDescriptionOmitsTimeRemainingWithoutATotal() throws {
        let progress = AICoachDownloadProgress(
            completedBytes: 1_000_000, totalBytes: 0, bytesPerSecond: 4_000_000
        )
        let text = try #require(CoachChatView.rateDescription(progress))
        #expect(text.contains("/s"))
        #expect(!text.contains("left"))
    }
}

// MARK: - Stub speech service

@MainActor
struct StubCoachSpeechServiceTests {

    @Test func startEmitsTheCannedTranscriptAndRecords() async {
        let speech = StubCoachSpeechService()
        await speech.start()
        #expect(speech.isRecording)
        #expect(speech.transcript == StubCoachSpeechService.defaultTranscript)
        #expect(speech.errorMessage == nil)
    }

    @Test func stopKeepsTheTranscriptForReview() async {
        let speech = StubCoachSpeechService()
        await speech.start()
        speech.stop()
        #expect(!speech.isRecording)
        #expect(speech.transcript == StubCoachSpeechService.defaultTranscript)
    }

    @Test func resetArmsTheNextSession() async {
        let speech = StubCoachSpeechService()
        await speech.start()
        speech.stop()
        speech.reset()
        #expect(speech.transcript.isEmpty)
        #expect(speech.errorMessage == nil)
    }

    @Test func startingTwiceIsIdempotent() async {
        let speech = StubCoachSpeechService(transcript: "first")
        await speech.start()
        await speech.start()
        #expect(speech.transcript == "first")
        #expect(speech.isRecording)
    }

    @Test func cannedErrorSurfacesWithoutRecording() async {
        let speech = StubCoachSpeechService()
        speech.cannedError = "denied"
        await speech.start()
        #expect(!speech.isRecording)
        #expect(speech.transcript.isEmpty)
        #expect(speech.errorMessage == "denied")
    }
}

// MARK: - Coach App Intents

/// Serialized: both intents route through the process-wide
/// `CoachLaunchRouter.shared`.
@MainActor
@Suite(.serialized)
struct CoachIntentTests {

    @Test func askCoachRoutesTrimmedMessage() async throws {
        CoachLaunchRouter.shared.consume()
        _ = try await AskCoachIntent(message: "  I ran 5 miles this morning  ").perform()
        #expect(CoachLaunchRouter.shared.consume() == .message("I ran 5 miles this morning"))
    }

    @Test func askCoachWithBlankMessageJustOpensChat() async throws {
        CoachLaunchRouter.shared.consume()
        _ = try await AskCoachIntent(message: "   ").perform()
        #expect(CoachLaunchRouter.shared.consume() == .standard)
    }

    @Test func talkToCoachRoutesHandsFreeVoice() async throws {
        CoachLaunchRouter.shared.consume()
        _ = try await TalkToCoachIntent().perform()
        #expect(CoachLaunchRouter.shared.consume() == .voice(autoSend: true))
    }

    @Test func bothIntentsOpenTheApp() {
        #expect(AskCoachIntent.openAppWhenRun)
        #expect(TalkToCoachIntent.openAppWhenRun)
    }
}

// MARK: - CSV bundle (manual export/import)

struct TrainingCSVBundleTests {

    private let day = Date(timeIntervalSince1970: 1_767_225_600) // 2026-01-01

    @Test func exportWritesBothFilesWithHeadersEvenWhenEmpty() {
        let files = TrainingCSVBundle.files(for: TrainingSnapshot(cardio: [], strength: [], useMetricUnits: false), on: day)
        #expect(files.map(\.name).allSatisfy { $0.hasSuffix(".csv") })
        #expect(files[0].name.hasPrefix("train-cardio-"))
        #expect(files[1].name.hasPrefix("train-strength-"))
        #expect(files[0].text == WorkoutCSV.header + "\n")
        #expect(files[1].text == StrengthCSV.headerColumns.joined(separator: ",") + "\n")
        #expect(TrainingCSVBundle.folderName(on: day).hasPrefix("train-export-"))
    }

    @Test func exportRoundTripsThroughParse() {
        let snapshot = TrainingSnapshot(
            cardio: [TrainingRecord.Cardio(externalID: "c1", date: day, name: "Run", type: .run, durationSeconds: 1800, distanceMiles: 3)],
            strength: [TrainingRecord.Strength(externalID: "s1", date: day, liftKey: "name:squat", liftName: "Squat", value: 100)],
            useMetricUnits: true
        )
        let parsed = TrainingCSVBundle.parse(TrainingCSVBundle.files(for: snapshot, on: day))
        #expect(parsed.fileNames.count == 2)
        #expect(parsed.failures.isEmpty)
        let records = parsed.records(cardioUnit: .kilometers)
        #expect(records.map(\.externalID) == ["c1", "s1"])
        if case .cardio(let cardio) = records[0] {
            #expect(abs(cardio.distanceMiles - 3) < 0.01)
        }
        #expect(parsed.duplicateCount(known: ["s1"]) == 1)
        #expect(!parsed.isEmpty)
    }

    @Test func parseReportsUnreadableFilesAndSkippedRows() {
        let parsed = TrainingCSVBundle.parse([
            .init(name: "blank.csv", text: "\n"),
            .init(name: "lifts.csv", text: "date,lift\nnope,Squat\n"),
            .init(name: "bad.csv", text: "date,lift_id\n")
        ])
        #expect(parsed.failures == ["blank.csv is empty."])
        #expect(parsed.skippedCount == 1)
        #expect(parsed.isEmpty)
    }

    @Test func exportDocumentWritesAFolderOfFiles() throws {
        let doc = TrainingExportDocument(files: [.init(name: "a.csv", text: "x"), .init(name: "b.csv", text: "y")])
        #expect(TrainingExportDocument.writableContentTypes == [.folder])
        #expect(doc.files.count == 2)
    }
}

// MARK: - Apple Health records

struct HealthKitRecordTests {

    @Test func toRecordKeysByHealthUUIDAndAppliesDefaults() {
        let dto = HealthKitWorkout(id: "HK-9", activityType: .walking, startDate: Date(), duration: 1200, distanceMiles: 1)
        let record = HealthKitWorkoutMapper.toRecord(dto, excludedTypes: [.walk], keyTypes: [.walk])
        #expect(record.externalID == "HK-9")
        #expect(record.source == WorkoutSource.appleHealth.rawValue)
        #expect(record.type == .walk)
        #expect(!record.countsTowardTraining)
        #expect(record.isKeyWorkout)
        #expect(record.feeling == nil)
        #expect(record.durationSeconds == 1200)
    }

    @Test @MainActor func targetFetchesRecords() async throws {
        let target = AppleHealthTarget(service: StubHealthKitImportService())
        #expect(target.id == .appleHealth)
        #expect(target.capabilities == [.import])
        let records = try await target.fetchImports(since: .distantPast, defaults: ImportDefaults())
        #expect(records.allSatisfy { if case .cardio = $0 { return true } else { return false } })
    }
}

// MARK: - CSV auto-export

@MainActor
struct CSVAutoExportTargetTests {

    private func makeDefaults() -> UserDefaults {
        let name = "test.csvAutoExport.\(UUID().uuidString)"
        return UserDefaults(suiteName: name)!
    }

    private func makeFolder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("csv-auto-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func identityAndDefaults() async {
        let target = CSVAutoExportTarget(defaults: makeDefaults())
        #expect(target.id == .csvFile)
        #expect(target.capabilities == [.import, .export, .autoExport])
        await target.restore(from: ModelContainerFactory.makePreviewContainer())
        #expect(!target.isConnected)
        #expect(target.status == .disconnected)
    }

    @Test func connectWithoutAFolderThrows() async {
        let target = CSVAutoExportTarget(defaults: makeDefaults())
        await #expect(throws: CSVAutoExportError.noFolder) { try await target.connect() }
    }

    @Test func connectRemembersTheFolderAcrossRestores() async throws {
        let defaults = makeDefaults()
        let folder = try makeFolder()
        let target = CSVAutoExportTarget(defaults: defaults)
        target.choose(folder: folder)
        try await target.connect()
        #expect(target.isConnected)
        #expect(target.folderName == folder.lastPathComponent)
        #expect(target.readinessProblem() == nil)

        let restored = CSVAutoExportTarget(defaults: defaults)
        await restored.restore(from: ModelContainerFactory.makePreviewContainer())
        #expect(restored.folderName == folder.lastPathComponent)
        #expect(restored.status == .connected(lastSync: nil))
    }

    @Test func engineWritesBothFilesIntoTheFolder() async throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        context.insert(Exercise(name: "Run", type: .run, durationSeconds: 60, distanceMiles: 1, date: Date(), workout: Workout()))
        context.insert(StrengthRecord(liftKey: "name:squat", value: 100))
        try context.save()
        let folder = try makeFolder()
        let target = CSVAutoExportTarget(defaults: makeDefaults())
        let engine = SyncEngine(targets: [target], debounceSeconds: 30)
        await engine.attach(modelContainer: container, observesSaves: false)
        target.choose(folder: folder)

        try await engine.connect(target)

        let cardio = try String(contentsOf: folder.appendingPathComponent(CSVAutoExportTarget.cardioFileName), encoding: .utf8)
        let strength = try String(contentsOf: folder.appendingPathComponent(CSVAutoExportTarget.strengthFileName), encoding: .utf8)
        #expect(try WorkoutCSV.parse(cardio).rows.count == 1)
        #expect(try StrengthCSV.parse(strength).records.count == 1)
        if case .connected(let lastSync) = target.status { #expect(lastSync != nil) } else { Issue.record("expected connected") }
    }

    @Test func lostFolderNeedsChoosingAgain() async throws {
        let defaults = makeDefaults()
        let folder = try makeFolder()
        let target = CSVAutoExportTarget(defaults: defaults)
        target.choose(folder: folder)
        try await target.connect()
        try FileManager.default.removeItem(at: folder)

        #expect(target.status(afterFailure: CSVAutoExportError.folderUnavailable)
                == .needsAttention(reason: CSVAutoExportTarget.folderLostReason, action: .chooseFolder))
        guard case .needsAttention(_, .retry) = target.status(afterFailure: CocoaError(.fileWriteNoPermission)) else {
            Issue.record("other failures retry")
            return
        }
    }

    @Test func disconnectForgetsTheFolder() async throws {
        let defaults = makeDefaults()
        let target = CSVAutoExportTarget(defaults: defaults)
        target.choose(folder: try makeFolder())
        try await target.connect()
        target.disconnect()
        #expect(!target.isConnected)
        #expect(target.status == .disconnected)
        #expect(defaults.data(forKey: CSVAutoExportTarget.bookmarkKey) == nil)
    }

    @Test func filesHaveFixedNames() {
        let files = CSVAutoExportTarget.files(for: TrainingSnapshot(cardio: [], strength: [], useMetricUnits: false))
        #expect(files.map(\.name) == ["train-cardio.csv", "train-strength.csv"])
    }
}

// MARK: - Single-kind CSV (Progress export)

struct TrainingCSVSingleFileTests {

    @Test func eachKindWritesItsOwnFile() {
        let day = Date(timeIntervalSince1970: 1_767_225_600)
        let snapshot = TrainingSnapshot(
            cardio: [TrainingRecord.Cardio(externalID: "c", date: day, name: "Run", type: .run)],
            strength: [TrainingRecord.Strength(externalID: "s", date: day, liftKey: "name:squat", liftName: "Squat")],
            useMetricUnits: false
        )
        let cardio = TrainingCSVBundle.file(.cardio, for: snapshot, on: day)
        let strength = TrainingCSVBundle.file(.strength, for: snapshot, on: day)
        #expect(cardio.name.hasPrefix("train-cardio-"))
        #expect(TrainingCSVKind.detect(cardio.text) == .cardio)
        #expect(strength.name.hasPrefix("train-strength-"))
        #expect(TrainingCSVKind.detect(strength.text) == .strength)
        #expect(TrainingCSVBundle.files(for: snapshot, on: day) == [cardio, strength])
    }
}

// MARK: - New-workout notifications (#37)

struct HealthWorkoutSourceTests {

    @Test func garminBundleIDsAreRecognised() {
        #expect(HealthKitWorkout.isGarmin(bundleID: "com.garmin.connect.mobile"))
        #expect(HealthKitWorkout.isGarmin(bundleID: "com.Garmin.Connect"))
        #expect(!HealthKitWorkout.isGarmin(bundleID: "com.apple.health.ABC"))
        #expect(!HealthKitWorkout.isGarmin(bundleID: nil))
    }

    @Test func sourceDefaultsToUnknown() {
        let workout = HealthKitWorkout(id: "a", activityType: .running, startDate: Date(), duration: 60, distanceMiles: 1)
        #expect(workout.sourceBundleID == nil)
        #expect(!workout.isFromGarmin)
    }

    @Test func strengthAndMobilityAreNotCardio() {
        #expect(!HealthKitWorkoutMapper.isCardio(.traditionalStrengthTraining))
        #expect(!HealthKitWorkoutMapper.isCardio(.functionalStrengthTraining))
        #expect(!HealthKitWorkoutMapper.isCardio(.coreTraining))
        #expect(!HealthKitWorkoutMapper.isCardio(.yoga))
        #expect(HealthKitWorkoutMapper.isCardio(.running))
        #expect(HealthKitWorkoutMapper.isCardio(.cycling))
        #expect(HealthKitWorkoutMapper.isCardio(.rowing))
    }

    @Test func garminWorkoutsKeepTheirOrigin() {
        let garmin = HealthKitWorkout(id: "g", activityType: .running, startDate: Date(), duration: 60, distanceMiles: 1, sourceBundleID: "com.garmin.connect.mobile")
        let watch = HealthKitWorkout(id: "w", activityType: .running, startDate: Date(), duration: 60, distanceMiles: 1, sourceBundleID: "com.apple.health")
        #expect(HealthKitWorkoutMapper.toRecord(garmin).source == WorkoutSource.garmin.rawValue)
        #expect(HealthKitWorkoutMapper.toRecord(watch).source == WorkoutSource.appleHealth.rawValue)
        #expect(HealthKitWorkoutMapper.toRecord(garmin).externalID == "g")
    }
}

struct NewWorkoutNotificationTests {

    private func workout(_ id: String, elliptical: Bool = false, miles: Double? = 3.1, garmin: Bool = false) -> HealthKitWorkout {
        HealthKitWorkout(
            id: id,
            activityType: elliptical ? .elliptical : .running,
            startDate: Date(),
            duration: 1800,
            distanceMiles: miles,
            sourceBundleID: garmin ? "com.garmin.connect.mobile" : "com.apple.health"
        )
    }

    @Test func noWorkoutsNoNotification() {
        #expect(NewWorkoutNotification.make(for: [], metric: false) == nil)
    }

    @Test func oneGarminRunNamesTypeDistanceAndTime() throws {
        let note = try #require(NewWorkoutNotification.make(for: [workout("g1", garmin: true)], metric: false))
        #expect(note.title == "New run from Garmin")
        #expect(note.body.contains(3.1.formattedDistance(metric: false)))
        #expect(note.body.contains(1800.formattedDuration))
        #expect(note.body.hasSuffix("Tap to review and import."))
        #expect(note.workoutIDs == ["g1"])
        #expect(note.identifier == "health.g1")
    }

    @Test func oneWatchWorkoutWithoutDistance() throws {
        let note = try #require(NewWorkoutNotification.make(for: [workout("e1", elliptical: true, miles: nil)], metric: true))
        #expect(note.title == "New elliptical from Apple Health")
        #expect(note.body == "\(1800.formattedDuration). Tap to review and import.")
    }

    @Test func severalAreCountedBySource() throws {
        let garmin = try #require(NewWorkoutNotification.make(for: [workout("a", garmin: true), workout("b", garmin: true)], metric: false))
        #expect(garmin.title == "2 new workouts from Garmin")
        #expect(garmin.workoutIDs == ["a", "b"])
        let mixed = try #require(NewWorkoutNotification.make(for: [workout("a", garmin: true), workout("b")], metric: false))
        #expect(mixed.title == "2 new workouts in Apple Health")
        #expect(mixed.identifier == "health.batch.a.2")
    }

    @Test func tappedUserInfoRoundTrips() {
        #expect(NewWorkoutNotification.workoutIDs(from: [NewWorkoutNotification.workoutIDsKey: ["x", "y"]]) == ["x", "y"])
        #expect(NewWorkoutNotification.workoutIDs(from: [NewWorkoutNotification.workoutIDsKey: [String]()]) == nil)
        #expect(NewWorkoutNotification.workoutIDs(from: ["other": 1]) == nil)
    }
}

@MainActor
struct HealthWorkoutWatcherTests {

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func defaults() -> UserDefaults {
        UserDefaults(suiteName: "test.healthWatcher.\(UUID().uuidString)")!
    }

    private func run(_ id: String, hoursAgo: Double = 1, garmin: Bool = false, strength: Bool = false) -> HealthKitWorkout {
        HealthKitWorkout(
            id: id,
            activityType: strength ? .traditionalStrengthTraining : .running,
            startDate: now.addingTimeInterval(-hoursAgo * 3600),
            duration: 1800,
            distanceMiles: strength ? nil : 3,
            sourceBundleID: garmin ? "com.garmin.connect.mobile" : "com.apple.health"
        )
    }

    private func makeWatcher(
        observer: StubHealthWorkoutObserver,
        notifier: StubNewWorkoutNotifier = StubNewWorkoutNotifier(),
        defaults: UserDefaults? = nil
    ) -> HealthWorkoutWatcher {
        let now = self.now
        return HealthWorkoutWatcher(observer: observer, notifier: notifier, defaults: defaults ?? self.defaults(), now: { now })
    }

    // MARK: Filter

    @Test func filterKeepsRecentNewCardioFromAnySource() {
        let workouts = [
            run("old", hoursAgo: 49),
            run("lift", strength: true),
            run("known"),
            run("garmin", hoursAgo: 2, garmin: true),
            run("watch", hoursAgo: 3)
        ]
        let worth = HealthWorkoutWatcher.workoutsToNotify(workouts, known: ["known"], now: now)
        #expect(worth.map(\.id) == ["watch", "garmin"])
        #expect(HealthWorkoutWatcher.workoutsToNotify([], known: [], now: now).isEmpty)
    }

    @Test func filterSkipsHiddenWorkouts() {
        let workouts = [run("hidden", hoursAgo: 1), run("watch", hoursAgo: 2)]
        let worth = HealthWorkoutWatcher.workoutsToNotify(workouts, known: [], hidden: ["hidden"], now: now)
        #expect(worth.map(\.id) == ["watch"])
    }

    // MARK: Lifecycle

    @Test func switchDefaultsOnAndPersists() {
        let store = defaults()
        let watcher = makeWatcher(observer: StubHealthWorkoutObserver(), defaults: store)
        #expect(watcher.notifiesHealth)
        watcher.notifiesHealth = false
        #expect(!makeWatcher(observer: StubHealthWorkoutObserver(), defaults: store).notifiesHealth)
    }

    @Test func doesNothingUntilHealthIsConnected() async {
        let observer = StubHealthWorkoutObserver(authorized: false)
        let notifier = StubNewWorkoutNotifier()
        let watcher = makeWatcher(observer: observer, notifier: notifier)
        await watcher.start(container: ModelContainerFactory.makePreviewContainer())
        #expect(!watcher.isHealthConnected)
        #expect(!watcher.isObserving)
        #expect(await notifier.requestCount == 0)
        #expect(await !observer.isObserving)
    }

    @Test func connectedHealthAsksForPermissionAndObserves() async {
        let observer = StubHealthWorkoutObserver()
        let notifier = StubNewWorkoutNotifier(grant: .denied)
        let watcher = makeWatcher(observer: observer, notifier: notifier)
        await watcher.start(container: ModelContainerFactory.makePreviewContainer())
        #expect(watcher.isHealthConnected)
        #expect(watcher.isObserving)
        #expect(watcher.notificationPermission == .denied)
        #expect(await observer.isObserving)
    }

    @Test func historyNeverNotifiesButNewWorkoutsDo() async {
        let observer = StubHealthWorkoutObserver(workouts: [run("history")])
        let notifier = StubNewWorkoutNotifier()
        let watcher = makeWatcher(observer: observer, notifier: notifier)
        await watcher.start(container: ModelContainerFactory.makePreviewContainer())
        #expect(await notifier.posted.isEmpty)

        await observer.save([run("fresh")])
        let posted = await notifier.posted
        #expect(posted.count == 1)
        #expect(posted.first?.workoutIDs == ["fresh"])
    }

    @Test func alreadyImportedAndStrengthStaySilent() async throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let imported = run("imported")
        context.insert(HealthKitWorkoutMapper.toExercise(imported))
        try context.save()

        let observer = StubHealthWorkoutObserver()
        let notifier = StubNewWorkoutNotifier()
        let watcher = makeWatcher(observer: observer, notifier: notifier)
        await watcher.start(container: container)
        await observer.save([imported, run("lift", strength: true)])
        #expect(await notifier.posted.isEmpty)
    }

    @Test func aHiddenWorkoutStaysSilent() async throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        HiddenImports.hide(["hidden"], source: .appleHealth, in: context)
        try context.save()

        let observer = StubHealthWorkoutObserver()
        let notifier = StubNewWorkoutNotifier()
        let watcher = makeWatcher(observer: observer, notifier: notifier)
        await watcher.start(container: container)
        await observer.save([run("hidden")])
        #expect(await notifier.posted.isEmpty)
    }

    @Test func aGarminActivityIsNamedInTheNotification() async {
        let observer = StubHealthWorkoutObserver()
        let notifier = StubNewWorkoutNotifier()
        let watcher = makeWatcher(observer: observer, notifier: notifier)
        await watcher.start(container: ModelContainerFactory.makePreviewContainer())
        await observer.save([run("g", garmin: true)])
        #expect(await notifier.posted.first?.title == "New run from Garmin")
    }

    @Test func switchOffStopsObservingAndStaysSilent() async {
        let observer = StubHealthWorkoutObserver()
        let notifier = StubNewWorkoutNotifier()
        let watcher = makeWatcher(observer: observer, notifier: notifier)
        await watcher.start(container: ModelContainerFactory.makePreviewContainer())
        #expect(watcher.isObserving)
        watcher.notifiesHealth = false
        await watcher.syncObserving()
        #expect(!watcher.isObserving)
        #expect(await !observer.isObserving)
        await watcher.checkForNewWorkouts()
        #expect(await notifier.posted.isEmpty)
    }

    // MARK: Routing

    @Test func routerOpensAnImportWithTheNotifiedWorkouts() {
        let router = HealthImportRouter()
        router.route(workoutIDs: ["a", "b", "a"])
        #expect(router.pending?.workoutIDs == ["a", "b"])
    }

    @Test func sheetTicksOnlyListedWorkoutsNotYetImported() {
        let selection = ImportHealthKitSheet.initialSelection(["a", "b", "gone"], available: ["a", "b", "c"], imported: ["b"])
        #expect(selection == ["a"])
        #expect(ImportHealthKitSheet.initialSelection([], available: ["a"], imported: []).isEmpty)
    }

    private func cardio(_ id: String) -> TrainingRecord.Cardio {
        TrainingRecord.Cardio(externalID: id, date: Date(), name: "Run", type: .run)
    }

    @Test func sheetListsHiddenWorkoutsOnlyWhenAskedOrNotified() {
        let workouts = ["a", "hidden", "notified"].map(cardio)
        let hidden: Set<String> = ["hidden", "notified"]
        let off = ImportHealthKitSheet.visibleWorkouts(workouts, hidden: hidden, showHidden: false, preselected: ["notified"])
        #expect(off.compactMap(\.externalID) == ["a", "notified"])
        let on = ImportHealthKitSheet.visibleWorkouts(workouts, hidden: hidden, showHidden: true, preselected: [])
        #expect(on.compactMap(\.externalID) == ["a", "hidden", "notified"])
        #expect(ImportHealthKitSheet.visibleWorkouts([], hidden: hidden, showHidden: false, preselected: []).isEmpty)
    }
}

// MARK: - Plan Library Routing Tests

struct PlanLibraryRoutingTests {

    @Test func openLibrarySetsCategoriesAndPreset() async {
        await MainActor.run {
            let router = PlanRouter()
            router.openLibrary(for: .strength, presetID: "x")
            #expect(router.library?.query.categories == [.strength, .hybrid])
            #expect(router.library?.presetID == "x")
            router.openLibrary(for: nil)
            #expect(router.library?.query.isEmpty == true)
        }
    }
}

// MARK: - Bundled Resources In App Tests

/// TrainCore loads its JSON from its own resource bundle (`Bundle.module`),
/// not `Bundle.main`. `swift test` proves the files decode; this proves the
/// bundle ships inside the app, where an empty catalog would silently hide
/// every preset, library exercise and movement group.
struct BundledResourcesInAppTests {

    @Test func presetsLibraryAndGroupsLoadInsideTheApp() {
        #expect(!PlanCatalog.bundled.isEmpty)
        #expect(!MovementGroupCatalog.bundledLibrary.isEmpty)
        #expect(!MovementGroupCatalog.bundled.isEmpty)
    }

    @Test func bundledProviderLoadsTheLibrary() async throws {
        let exercises = try await BundledExerciseLibraryProvider().loadExercises()
        #expect(!exercises.isEmpty)
    }
}

// MARK: - Binding Presence Tests

struct BindingPresenceTests {
    /// Reads `true` while the optional holds a value, `false` when it's nil.
    @Test func readsPresence() {
        var value: String? = "x"
        let binding = Binding(get: { value }, set: { value = $0 }).isPresent()
        #expect(binding.wrappedValue)
        value = nil
        #expect(!binding.wrappedValue)
    }

    /// Setting `false` (a dismissal) clears the optional; `true` leaves it.
    @Test func dismissClears() {
        var value: Int? = 3
        let binding = Binding(get: { value }, set: { value = $0 }).isPresent()
        binding.wrappedValue = true
        #expect(value == 3)
        binding.wrappedValue = false
        #expect(value == nil)
    }
}

// MARK: - Week Edit Session Tests

@MainActor
struct WeekEditSessionTests {
    /// A throwaway defaults suite per test.
    private func defaults() -> UserDefaults {
        let name = "test.weekEdit.\(UUID().uuidString)"
        return UserDefaults(suiteName: name)!
    }

    private let monday = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 14))!

    @Test func startsOffWithNoDraft() {
        let session = WeekEditSession(defaults: defaults())
        #expect(!session.isOn && session.draft == nil && session.pendingCount == 0)
    }

    @Test func turnOnStartsAThisWeekDraft() {
        let session = WeekEditSession(defaults: defaults())
        session.turnOn(now: monday.addingTimeInterval(3600 * 30), firstWeekday: 2)
        #expect(session.isOn)
        #expect(session.draft?.weekStart == monday)
    }

    @Test func stagesOnlyWhileOn() {
        let session = WeekEditSession(defaults: defaults())
        let id = UUID()
        session.stage { $0.skipCard(id) }
        #expect(session.pendingCount == 0)
        session.turnOn(now: monday, firstWeekday: 2)
        session.stage { $0.skipCard(id) }
        #expect(session.pendingCount == 1)
    }

    @Test func draftSurvivesARestart() {
        let store = defaults()
        let id = UUID()
        let first = WeekEditSession(defaults: store)
        first.turnOn(now: monday, firstWeekday: 2)
        first.stage { $0.moveCard(id, toDay: 4, usualDay: 2) }
        let second = WeekEditSession(defaults: store)
        #expect(second.isOn)
        #expect(second.draft?.change(forCard: id)?.toDay == 4)
    }

    @Test func discardAndFinishClearEverything() {
        let store = defaults()
        let session = WeekEditSession(defaults: store)
        session.turnOn(now: monday, firstWeekday: 2)
        session.stage { $0.skipCard(UUID()) }
        session.finish()
        #expect(!session.isOn && session.draft == nil)
        #expect(!WeekEditSession(defaults: store).isOn)
    }

    @Test func aStaleDraftIsDroppedAndReported() {
        let session = WeekEditSession(defaults: defaults())
        session.turnOn(now: monday, firstWeekday: 2)
        session.stage { $0.skipCard(UUID()) }
        session.dropIfStale(now: monday.addingTimeInterval(3600 * 24 * 8), firstWeekday: 2)
        #expect(!session.isOn && session.draft == nil && session.droppedStaleDraft)
    }

    @Test func anEmptyStaleDraftIsDroppedQuietly() {
        let session = WeekEditSession(defaults: defaults())
        session.turnOn(now: monday, firstWeekday: 2)
        session.dropIfStale(now: monday.addingTimeInterval(3600 * 24 * 8), firstWeekday: 2)
        #expect(!session.isOn && !session.droppedStaleDraft)
    }

    @Test func thisWeeksDraftIsKept() {
        let session = WeekEditSession(defaults: defaults())
        session.turnOn(now: monday, firstWeekday: 2)
        session.dropIfStale(now: monday.addingTimeInterval(3600 * 24 * 3), firstWeekday: 2)
        #expect(session.isOn)
    }
}

// MARK: - TodayWidgetPublisher Tests

@MainActor
struct TodayWidgetPublisherTests {

    /// A publisher writing to a temp file, counting reloads.
    private final class Reloads { var count = 0 }

    private func makePublisher(_ container: ModelContainer, url: URL?, reloads: Reloads) -> TodayWidgetPublisher {
        let publisher = TodayWidgetPublisher(fileURL: url, debounce: .milliseconds(10)) { reloads.count += 1 }
        publisher.attach(modelContainer: container, observesChanges: false)
        return publisher
    }

    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("today-\(UUID().uuidString).json")
    }

    @Test func attachWritesTodayAndReloadsTheWidget() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        context.insert(AppConfiguration(useMetricUnits: true))
        context.insert(Exercise(name: "Tempo", type: .tempoRun, durationSeconds: 2_700, distanceMiles: 5, date: Date()))
        context.insert(StrengthExercise(name: "Squat", weekdayIndex: Date().weekdayIndex))
        try context.save()
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let reloads = Reloads()

        _ = makePublisher(container, url: url, reloads: reloads)

        let snapshot = try #require(TodayWidgetStore.read(from: url))
        #expect(reloads.count == 1)
        #expect(snapshot.metric)
        let today = try #require(snapshot.day(containing: Date()))
        #expect(today.cardio.map(\.type) == [.tempoRun])
        #expect(today.liftsPlanned == 1 && today.liftsDone == 0)
    }

    @Test func anUnchangedDayDoesNotReload() {
        let container = ModelContainerFactory.makePreviewContainer()
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let reloads = Reloads()
        let publisher = makePublisher(container, url: url, reloads: reloads)
        #expect(publisher.publish() == false)
        #expect(reloads.count == 1)
    }

    @Test func aRecordedLiftChangesTheSnapshot() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let card = StrengthExercise(name: "Squat", weekdayIndex: Date().weekdayIndex)
        context.insert(card)
        try context.save()
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let reloads = Reloads()
        let publisher = makePublisher(container, url: url, reloads: reloads)

        context.insert(StrengthRecord(liftKey: card.liftKey, slotID: card.id, date: Date(), value: 100))
        try context.save()

        #expect(publisher.publish())
        #expect(reloads.count == 2)
        #expect(TodayWidgetStore.read(from: url)?.day(containing: Date())?.liftsDone == 1)
    }

    @Test func noFilePublishesNothing() {
        let reloads = Reloads()
        let publisher = makePublisher(ModelContainerFactory.makePreviewContainer(), url: nil, reloads: reloads)
        #expect(publisher.publish() == false)
        #expect(reloads.count == 0)
    }

    @Test func onlyTodaysModelsTriggerAPublish() {
        #expect(TodayWidgetPublisher.touchesToday(nil) == false)
        #expect(TodayWidgetPublisher.touchesToday([:]) == false)
        #expect(TodayWidgetPublisher.entityNames == [
            "Exercise", "StrengthExercise", "StrengthRecord", "StrengthWeekOverride", "AppConfiguration",
        ])
    }
}
