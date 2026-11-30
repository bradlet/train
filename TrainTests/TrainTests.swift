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
import AICoachCore
@testable import Train

// MARK: - ExerciseType Tests

struct ExerciseTypeTests {

    @Test func allCasesHaveRawValues() {
        for type in ExerciseType.allCases {
            #expect(!type.rawValue.isEmpty, "ExerciseType \(type) should have a non-empty rawValue")
        }
    }

    @Test func allCasesHaveSystemImages() {
        for type in ExerciseType.allCases {
            #expect(!type.systemImage.isEmpty, "ExerciseType \(type) should have a systemImage")
        }
    }

    @Test func identifiableConformance() {
        let type = ExerciseType.run
        #expect(type.id == type.rawValue)
    }

    @Test func codableRoundTrip() throws {
        let original = ExerciseType.tempoRun
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(ExerciseType.self, from: data)
        #expect(decoded == original)
    }
}

// MARK: - Date+Week Tests

struct DateWeekTests {

    /// Helper to create a date from components.
    private func makeDate(year: Int, month: Int, day: Int, hour: Int = 0, minute: Int = 0) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        return Calendar.current.date(from: components)!
    }

    @Test func startOfDayNormalization() {
        let date = makeDate(year: 2026, month: 4, day: 4, hour: 14, minute: 30)
        let start = date.startOfDay
        let cal = Calendar.current
        #expect(cal.component(.hour, from: start) == 0)
        #expect(cal.component(.minute, from: start) == 0)
        #expect(cal.component(.second, from: start) == 0)
    }

    @Test func startOfWeekIsSunday() {
        // April 4, 2026 is a Saturday
        let saturday = makeDate(year: 2026, month: 4, day: 4)
        let startOfWeek = saturday.startOfWeek
        #expect(startOfWeek.weekdayName == "Sunday")
    }

    @Test func startOfWeekFirstWeekdaySundayMatchesDefault() {
        // Wednesday April 8, 2026
        let wednesday = makeDate(year: 2026, month: 4, day: 8)
        #expect(wednesday.startOfWeek(firstWeekday: 1) == wednesday.startOfWeek)
    }

    @Test func startOfWeekFirstWeekdayMondayReturnsMonday() {
        // Wednesday April 8, 2026 -> Monday April 6, 2026
        let wednesday = makeDate(year: 2026, month: 4, day: 8)
        let start = wednesday.startOfWeek(firstWeekday: 2)
        #expect(start == makeDate(year: 2026, month: 4, day: 6))
        #expect(start.weekdayName == "Monday")
    }

    @Test func startOfWeekMondayStartPutsSundayInPreviousWeek() {
        // Sunday April 5, 2026 belongs to the Monday-start week of Mar 30.
        let sunday = makeDate(year: 2026, month: 4, day: 5)
        let start = sunday.startOfWeek(firstWeekday: 2)
        #expect(start == makeDate(year: 2026, month: 3, day: 30))
    }

    @Test func daysInWeekReturnsSevenDays() {
        let date = makeDate(year: 2026, month: 4, day: 4)
        let days = date.daysInWeek()
        #expect(days.count == 7)
        #expect(days.first!.weekdayName == "Sunday")
        // Last day should be Saturday
        #expect(days.last!.shortWeekdayName == "Sat")
    }

    @Test func daysInWeekFirstWeekdaySundayMatchesDefault() {
        let date = makeDate(year: 2026, month: 4, day: 8)
        #expect(date.daysInWeek(firstWeekday: 1) == date.daysInWeek())
    }

    @Test func daysInWeekFirstWeekdayMondayOrdersMondayFirst() {
        // Wednesday April 8, 2026 -> Mon Apr 6 through Sun Apr 12
        let wednesday = makeDate(year: 2026, month: 4, day: 8)
        let days = wednesday.daysInWeek(firstWeekday: 2)
        #expect(days.count == 7)
        #expect(days.first == makeDate(year: 2026, month: 4, day: 6))
        #expect(days.first!.weekdayName == "Monday")
        #expect(days.last == makeDate(year: 2026, month: 4, day: 12))
        #expect(days.last!.weekdayName == "Sunday")
    }

    @Test func daysInWeekFirstWeekdaySaturdayOrdersSaturdayFirst() {
        // Wednesday April 8, 2026 -> Sat Apr 4 through Fri Apr 10
        let wednesday = makeDate(year: 2026, month: 4, day: 8)
        let days = wednesday.daysInWeek(firstWeekday: 7)
        #expect(days.first == makeDate(year: 2026, month: 4, day: 4))
        #expect(days.last == makeDate(year: 2026, month: 4, day: 10))
    }

    @Test func endOfWeekFirstWeekdaySundayMatchesDefault() {
        let date = makeDate(year: 2026, month: 4, day: 8)
        #expect(date.endOfWeek(firstWeekday: 1) == date.endOfWeek)
    }

    @Test func endOfWeekFirstWeekdayMondayEndsOnSunday() {
        // Wednesday April 8, 2026 -> Sunday April 12, 23:59:59
        let wednesday = makeDate(year: 2026, month: 4, day: 8)
        let end = wednesday.endOfWeek(firstWeekday: 2)
        let cal = Calendar.current
        #expect(end.weekdayName == "Sunday")
        #expect(cal.component(.day, from: end) == 12)
        #expect(cal.component(.hour, from: end) == 23)
        #expect(cal.component(.minute, from: end) == 59)
        #expect(cal.component(.second, from: end) == 59)
    }

    @Test func daysInMonthCorrectCount() {
        // April 2026 has 30 days
        let april = makeDate(year: 2026, month: 4, day: 15)
        #expect(april.daysInMonth().count == 30)
        // February 2026 (non-leap) has 28 days
        let feb = makeDate(year: 2026, month: 2, day: 10)
        #expect(feb.daysInMonth().count == 28)
    }

    @Test func isSameDayComparison() {
        let morning = makeDate(year: 2026, month: 4, day: 4, hour: 8)
        let evening = makeDate(year: 2026, month: 4, day: 4, hour: 20)
        let nextDay = makeDate(year: 2026, month: 4, day: 5, hour: 8)
        #expect(morning.isSameDay(as: evening))
        #expect(!morning.isSameDay(as: nextDay))
    }

    @Test func isSameWeekComparison() {
        // Sun Mar 29 and Sat Apr 4 are in the same week (Sun-Sat)
        let sunday = makeDate(year: 2026, month: 3, day: 29)
        let saturday = makeDate(year: 2026, month: 4, day: 4)
        #expect(sunday.isSameWeek(as: saturday))
        // The next Sunday is a different week
        let nextSunday = makeDate(year: 2026, month: 4, day: 5)
        #expect(!sunday.isSameWeek(as: nextSunday))
    }

    @Test func isSameMonthComparison() {
        let early = makeDate(year: 2026, month: 4, day: 1)
        let late = makeDate(year: 2026, month: 4, day: 30)
        let nextMonth = makeDate(year: 2026, month: 5, day: 1)
        #expect(early.isSameMonth(as: late))
        #expect(!early.isSameMonth(as: nextMonth))
    }

    @Test func weekdayIndex() {
        // Create a known Sunday
        let sunday = makeDate(year: 2026, month: 4, day: 5)
        #expect(sunday.weekdayIndex == 0)
        // Monday
        let monday = makeDate(year: 2026, month: 3, day: 30)
        #expect(monday.weekdayIndex == 1)
        // Saturday
        let saturday = makeDate(year: 2026, month: 4, day: 4)
        #expect(saturday.weekdayIndex == 6)
    }

    @Test func startOfYearIsJanuaryFirst() {
        let date = makeDate(year: 2026, month: 7, day: 15)
        let startOfYear = date.startOfYear
        let cal = Calendar.current
        #expect(cal.component(.month, from: startOfYear) == 1)
        #expect(cal.component(.day, from: startOfYear) == 1)
        #expect(cal.component(.year, from: startOfYear) == 2026)
    }
}

// MARK: - WeekMileage Tests

struct WeekMileageTests {

    /// A planned-only exercise (no recorded workout).
    private func makePlanned(miles: Double, counts: Bool = true) -> Exercise {
        Exercise(
            name: "planned",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: miles,
            date: Date(),
            countsTowardTraining: counts
        )
    }

    /// A completed exercise whose recorded distance may differ from the plan.
    private func makeCompleted(plannedMiles: Double, recordedMiles: Double, counts: Bool = true) -> Exercise {
        Exercise(
            name: "completed",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: plannedMiles,
            date: Date(),
            countsTowardTraining: counts,
            workout: Workout(durationSeconds: 1800, distanceMiles: recordedMiles)
        )
    }

    @Test func plannedEmptyInputIsZero() {
        #expect(WeekMileage.planned([]) == 0)
        #expect(WeekMileage.planned([], includeNonTracked: true) == 0)
    }

    @Test func plannedSumsScheduledDistances() {
        let exercises = [makePlanned(miles: 3.0), makePlanned(miles: 5.0)]
        #expect(WeekMileage.planned(exercises) == 8.0)
    }

    @Test func plannedExcludesOptedOutByDefault() {
        let exercises = [makePlanned(miles: 3.0), makePlanned(miles: 2.0, counts: false)]
        #expect(WeekMileage.planned(exercises) == 3.0)
    }

    @Test func plannedIncludesOptedOutWhenNonTrackedRequested() {
        let exercises = [makePlanned(miles: 3.0), makePlanned(miles: 2.0, counts: false)]
        #expect(WeekMileage.planned(exercises, includeNonTracked: true) == 5.0)
    }

    @Test func completedOnlySumsCompletedExercises() {
        let exercises = [
            makePlanned(miles: 10.0),
            makeCompleted(plannedMiles: 5.0, recordedMiles: 4.5)
        ]
        #expect(WeekMileage.completed(exercises) == 4.5)
    }

    @Test func completedUsesRecordedNotPlannedDistance() {
        let exercises = [makeCompleted(plannedMiles: 5.0, recordedMiles: 6.2)]
        #expect(WeekMileage.completed(exercises) == 6.2)
    }

    @Test func fractionIsNilWhenNothingPlanned() {
        #expect(WeekMileage.fraction(completed: 0, planned: 0) == nil)
        #expect(WeekMileage.fraction(completed: 3, planned: 0) == nil)
    }

    @Test func fractionCoversNoneThroughDone() {
        #expect(WeekMileage.fraction(completed: 0, planned: 10) == 0)
        #expect(WeekMileage.fraction(completed: 3, planned: 10) == 0.3)
        #expect(WeekMileage.fraction(completed: 10, planned: 10) == 1)
    }

    @Test func fractionClampsAbovePlanToOne() {
        #expect(WeekMileage.fraction(completed: 14, planned: 10) == 1)
    }

    @Test func fractionSnapsToDoneWithinPlanTolerance() {
        // 0.1 + 0.2 summed in a different order lands a hair under 0.3.
        #expect(WeekMileage.fraction(completed: 23.099999999, planned: 23.1) == 1)
        #expect(WeekMileage.fraction(completed: 23.096, planned: 23.1) == 1)
        #expect(WeekMileage.fraction(completed: 23.05, planned: 23.1)! < 1)
        #expect(WeekMileage.fraction(completed: 23.0, planned: 23.25)! < 1)
        #expect(WeekMileage.fraction(completed: 23.0, planned: 23.1)! < 1)
    }

    @Test func completedExcludesOptedOutByDefault() {
        let exercises = [
            makeCompleted(plannedMiles: 5.0, recordedMiles: 5.0),
            makeCompleted(plannedMiles: 2.0, recordedMiles: 2.0, counts: false)
        ]
        #expect(WeekMileage.completed(exercises) == 5.0)
    }

    @Test func completedIncludesOptedOutWhenNonTrackedRequested() {
        let exercises = [
            makeCompleted(plannedMiles: 5.0, recordedMiles: 5.0),
            makeCompleted(plannedMiles: 2.0, recordedMiles: 2.0, counts: false)
        ]
        #expect(WeekMileage.completed(exercises, includeNonTracked: true) == 7.0)
    }

    @Test func weekWithOnlyOptedOutTrackedTotalsAreZeroButAllTotalsAreNot() {
        let exercises = [
            makePlanned(miles: 3.0, counts: false),
            makeCompleted(plannedMiles: 2.0, recordedMiles: 2.5, counts: false)
        ]
        #expect(WeekMileage.planned(exercises) == 0)
        #expect(WeekMileage.completed(exercises) == 0)
        #expect(WeekMileage.planned(exercises, includeNonTracked: true) == 5.0)
        #expect(WeekMileage.completed(exercises, includeNonTracked: true) == 2.5)
    }
}

// MARK: - Double+Distance Tests

struct DoubleDistanceTests {

    @Test func formattedDistanceMiles() {
        let distance = 5.25
        let formatted = distance.formattedDistance(metric: false)
        #expect(formatted == "5.25 mi")
    }

    @Test func formattedDistanceKilometers() {
        let distance = 5.0 // 5 miles
        let formatted = distance.formattedDistance(metric: true)
        // 5 * 1.60934 = 8.0467
        #expect(formatted == "8.05 km")
    }

    @Test func formattedDistanceKeepsQuarterMiles() {
        #expect(0.25.formattedDistance(metric: false) == "0.25 mi")
        #expect(3.75.formattedDistance(metric: false) == "3.75 mi")
        #expect(13.1.formattedDistance(metric: false) == "13.1 mi")
    }

    @Test func formattedDistanceNumberShowsOneOrTwoDecimals() {
        #expect(5.0.formattedDistanceNumber == "5.0")
        #expect(0.0.formattedDistanceNumber == "0.0")
        #expect(3.1.formattedDistanceNumber == "3.1")
        #expect(3.25.formattedDistanceNumber == "3.25")
        // Imports with more precision round to the nearest hundredth…
        #expect(6.2137.formattedDistanceNumber == "6.21")
        // …and a value that rounds onto a tenth drops the trailing zero.
        #expect(3.104.formattedDistanceNumber == "3.1")
        #expect(4.996.formattedDistanceNumber == "5.0")
    }

    @Test func formattedDistanceTotalRoundsToOneDecimal() {
        #expect(79.45.formattedDistanceTotal(metric: false) == "79.5 mi")
        #expect(79.44.formattedDistanceTotal(metric: false) == "79.4 mi")
        #expect(0.25.formattedDistanceTotal(metric: false) == "0.3 mi")
        #expect(100.0.formattedDistanceTotal(metric: false) == "100.0 mi")
        // 5 mi = 8.0467 km
        #expect(5.0.formattedDistanceTotal(metric: true) == "8.0 km")
    }

    @Test func distanceEntryFormatShowsOneOrTwoDecimals() {
        let format = Double.distanceEntryFormat.locale(Locale(identifier: "en_US_POSIX"))
        #expect(3.0.formatted(format) == "3.0")
        #expect(3.25.formatted(format) == "3.25")
        #expect(3.5.formatted(format) == "3.5")
    }

    @Test func toDisplayDistanceMiles() {
        let miles = 3.5
        #expect(miles.toDisplayDistance(metric: false) == 3.5)
    }

    @Test func toDisplayDistanceMetric() {
        let miles = 1.0
        let km = miles.toDisplayDistance(metric: true)
        // Should be approximately 1.60934
        #expect(km > 1.609 && km < 1.610)
    }

    @Test func formattedDurationMinutesOnly() {
        let formatted = Double(2700).formattedDuration // 45 minutes
        #expect(formatted == "45:00")
    }

    @Test func formattedDurationWithHours() {
        let formatted = Double(5400).formattedDuration // 1h 30m
        #expect(formatted == "1:30:00")
    }

    @Test func formattedDurationWithSeconds() {
        let formatted = Double(125).formattedDuration // 2m 5s
        #expect(formatted == "2:05")
    }

    @Test func intFormattedDuration() {
        let formatted = 3661.formattedDuration // 1h 1m 1s
        #expect(formatted == "1:01:01")
    }
}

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
            "UserLibraryExercise", "UserMovementGroup", "StrengthTargetChange", "FavoriteWorkout", "ImportBatch", "TrainingPlan", "PlanWeekOverride", "AppConfiguration",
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

// MARK: - Exercise Model Tests

struct ExerciseModelTests {

    /// Creates a fresh in-memory container for each test.
    private func makeContext() throws -> ModelContext {
        let container = ModelContainerFactory.makePreviewContainer()
        return ModelContext(container)
    }

    @Test func exerciseInitPreservesDateTimeComponent() {
        // The merged Exercise no longer normalizes the date to midnight — it
        // stores the full timestamp it was given so the History tab can show
        // time-of-day.
        let date = Calendar.current.date(
            bySettingHour: 15, minute: 30, second: 45,
            of: Date()
        )!
        let exercise = Exercise(
            name: "Test Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: date
        )
        let cal = Calendar.current
        #expect(cal.component(.hour, from: exercise.date) == 15)
        #expect(cal.component(.minute, from: exercise.date) == 30)
        #expect(cal.component(.second, from: exercise.date) == 45)
    }

    @Test func exerciseDefaultValues() {
        let exercise = Exercise(
            name: "Morning 5K",
            type: .easyRun,
            durationSeconds: 1500,
            distanceMiles: 3.1,
            date: Date()
        )
        #expect(exercise.name == "Morning 5K")
        #expect(exercise.type == .easyRun)
        #expect(exercise.durationSeconds == 1500)
        #expect(exercise.distanceMiles == 3.1)
        #expect(exercise.notes == "")
        // A freshly planned exercise has no recorded workout and counts
        // toward mileage totals.
        #expect(exercise.workout == nil)
        #expect(exercise.isCompleted == false)
        #expect(exercise.countsTowardTraining == true)
    }

    @Test func settingWorkoutMarksExerciseCompleted() {
        let exercise = Exercise(
            name: "Morning 5K",
            type: .easyRun,
            durationSeconds: 1500,
            distanceMiles: 3.1,
            date: Date()
        )
        #expect(exercise.isCompleted == false)

        exercise.workout = Workout(durationSeconds: 1500, distanceMiles: 3.1, perceivedExertion: 7)
        #expect(exercise.isCompleted == true)
    }

    @Test func exercisePersistence() throws {
        let context = try makeContext()
        let exercise = Exercise(
            name: "Tempo Run",
            type: .tempoRun,
            durationSeconds: 2400,
            distanceMiles: 5.0,
            date: Date()
        )
        context.insert(exercise)
        try context.save()

        let descriptor = FetchDescriptor<Exercise>()
        let fetched = try context.fetch(descriptor)
        #expect(fetched.count == 1)
        #expect(fetched.first?.name == "Tempo Run")
        #expect(fetched.first?.type == .tempoRun)
    }

    @Test func nestedWorkoutRoundTripsThroughSwiftData() throws {
        // The recorded workout is stored inline as a Codable composite
        // attribute (no second table). Verify every nested field survives a
        // save + fetch cycle.
        let context = try makeContext()
        let exercise = Exercise(
            name: "Long Run",
            type: .longRun,
            durationSeconds: 3600,
            distanceMiles: 8.0,
            date: Date(),
            workout: Workout(
                durationSeconds: 3550,
                distanceMiles: 8.2,
                notes: "negative split",
                perceivedExertion: 9,
                source: WorkoutSource.appleHealth.rawValue,
                externalID: "hk-uuid-123"
            )
        )
        context.insert(exercise)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.count == 1)
        let workout = try #require(fetched.first?.workout)
        #expect(workout.durationSeconds == 3550)
        #expect(workout.distanceMiles == 8.2)
        #expect(workout.notes == "negative split")
        #expect(workout.perceivedExertion == 9)
        #expect(workout.source == WorkoutSource.appleHealth.rawValue)
        #expect(workout.externalID == "hk-uuid-123")
        #expect(fetched.first?.isCompleted == true)
    }

    @Test func completedVsPlannedFilteringInMemory() throws {
        let context = try makeContext()
        let planned1 = Exercise(name: "Planned A", type: .run, durationSeconds: 1800, distanceMiles: 3.0, date: Date())
        let planned2 = Exercise(name: "Planned B", type: .easyRun, durationSeconds: 2400, distanceMiles: 4.0, date: Date())
        let completed1 = Exercise(
            name: "Done A", type: .tempoRun, durationSeconds: 2400, distanceMiles: 5.0, date: Date(),
            workout: Workout(durationSeconds: 2400, distanceMiles: 5.0, perceivedExertion: 7)
        )
        let completed2 = Exercise(
            name: "Done B", type: .longRun, durationSeconds: 3600, distanceMiles: 8.0, date: Date(),
            workout: Workout(durationSeconds: 3600, distanceMiles: 8.0, perceivedExertion: 8)
        )
        for e in [planned1, completed1, planned2, completed2] { context.insert(e) }
        try context.save()

        let all = try context.fetch(FetchDescriptor<Exercise>())
        let completed = all.filter { $0.workout != nil }
        #expect(completed.count == 2)
        #expect(Set(completed.map(\.name)) == ["Done A", "Done B"])
    }
}

// MARK: - Exercise Mileage Counting Tests

struct ExerciseMileageCountingTests {

    private func makeContext() throws -> ModelContext {
        let container = ModelContainerFactory.makePreviewContainer()
        return ModelContext(container)
    }

    @Test func countsTowardTrainingDefaultsTrue() {
        let exercise = Exercise(
            name: "Morning Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date()
        )
        #expect(exercise.countsTowardTraining == true)
    }

    @Test func countsTowardTrainingCanBeSetFalse() {
        let exercise = Exercise(
            name: "Lunch Walk",
            type: .other,
            durationSeconds: 1200,
            distanceMiles: 1.0,
            date: Date(),
            countsTowardTraining: false
        )
        #expect(exercise.countsTowardTraining == false)
    }

    @Test func countsTowardTrainingPersistsThroughSwiftData() throws {
        let context = try makeContext()
        let walk = Exercise(
            name: "Evening Walk",
            type: .other,
            durationSeconds: 1800,
            distanceMiles: 1.5,
            date: Date(),
            countsTowardTraining: false,
            workout: Workout(durationSeconds: 1800, distanceMiles: 1.5)
        )
        let run = Exercise(
            name: "Tempo Run",
            type: .tempoRun,
            durationSeconds: 2400,
            distanceMiles: 5.0,
            date: Date(),
            workout: Workout(durationSeconds: 2400, distanceMiles: 5.0)
        )
        context.insert(walk)
        context.insert(run)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.count == 2)
        #expect(fetched.first { $0.name == "Evening Walk" }?.countsTowardTraining == false)
        #expect(fetched.first { $0.name == "Tempo Run" }?.countsTowardTraining == true)
    }
}

// MARK: - Workout Model Tests

struct WorkoutModelTests {

    private func makeContext() throws -> ModelContext {
        let container = ModelContainerFactory.makePreviewContainer()
        return ModelContext(container)
    }

    @Test func workoutDraftFromExercise() {
        // `Workout(draftFrom:)` copies the planned target metrics into the
        // actuals and starts unrated with empty notes (notes are NOT copied
        // from the planning notes) and a manual source.
        let exercise = Exercise(
            name: "5K Run",
            type: .run,
            durationSeconds: 1500,
            distanceMiles: 3.1,
            notes: "Easy pace",
            date: Date()
        )
        let workout = Workout(draftFrom: exercise)
        #expect(workout.durationSeconds == 1500)
        #expect(workout.distanceMiles == 3.1)
        #expect(workout.notes == "") // planning notes NOT copied
        #expect(workout.perceivedExertion == nil)
        #expect(workout.source == WorkoutSource.manual.rawValue)
        #expect(workout.externalID == nil)
    }

    @Test func workoutDefaultValues() {
        let workout = Workout()
        #expect(workout.durationSeconds == 0)
        #expect(workout.distanceMiles == 0.0)
        #expect(workout.notes == "")
        #expect(workout.perceivedExertion == nil)
        #expect(workout.source == WorkoutSource.manual.rawValue)
        #expect(workout.externalID == nil)
    }

    @Test func workoutCodableRoundTrip() throws {
        // Workout is a plain Codable value type; verify it round-trips
        // through JSON (the same machinery SwiftData uses for the inline
        // composite attribute).
        let original = Workout(
            durationSeconds: 1800,
            distanceMiles: 3.0,
            notes: "Felt great",
            perceivedExertion: 8,
            source: WorkoutSource.csv.rawValue,
            externalID: "abc"
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(Workout.self, from: data)
        #expect(decoded == original)
    }

    @Test func nestedWorkoutPersistsOnExercise() throws {
        // Workout is not a model — it persists only as part of an Exercise.
        let context = try makeContext()
        let exercise = Exercise(
            name: "Morning Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date(),
            workout: Workout(
                durationSeconds: 1800,
                distanceMiles: 3.0,
                notes: "Felt great"
            )
        )
        context.insert(exercise)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.name == "Morning Run")
        #expect(fetched.first?.workout?.notes == "Felt great")
    }
}

// MARK: - AppConfiguration Tests

struct AppConfigurationTests {

    private func makeContext() throws -> ModelContext {
        let container = ModelContainerFactory.makePreviewContainer()
        return ModelContext(container)
    }

    @Test func currentCreatesDefaultIfMissing() throws {
        let context = try makeContext()
        let config = AppConfiguration.current(in: context)
        #expect(config.useMetricUnits == false)
    }

    @Test func currentReturnsSameInstance() throws {
        let context = try makeContext()
        let config1 = AppConfiguration.current(in: context)
        config1.useMetricUnits = true
        let config2 = AppConfiguration.current(in: context)
        #expect(config2.useMetricUnits == true)
    }

    @Test func weekStartDayDefaultsToMonday() throws {
        let config = AppConfiguration()
        #expect(config.weekStartDay == 2)
        #expect(AppConfiguration.defaultWeekStartDay == 2)
    }

    @Test func weekStartDayAcceptsExplicitValue() throws {
        let config = AppConfiguration(weekStartDay: 1)
        #expect(config.weekStartDay == 1)
    }

    @Test func weekStartDayPersistsDefaultForNewConfiguration() throws {
        let context = try makeContext()
        _ = AppConfiguration.current(in: context)
        try context.save()
        let fetched = AppConfiguration.current(in: context)
        #expect(fetched.weekStartDay == 2)
    }

    @Test func weekStartDayPersists() throws {
        let context = try makeContext()
        let config = AppConfiguration.current(in: context)
        config.weekStartDay = 3
        try context.save()
        let fetched = AppConfiguration.current(in: context)
        #expect(fetched.weekStartDay == 3)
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

// MARK: - Exercise Series Membership Tests

struct ExerciseSeriesMembershipTests {

    private func makeContext() throws -> ModelContext {
        let container = ModelContainerFactory.makePreviewContainer()
        return ModelContext(container)
    }

    @Test func seriesIDDefaultsNil() {
        let exercise = Exercise(
            name: "Run", type: .run,
            durationSeconds: 1800, distanceMiles: 3.0,
            date: Date()
        )
        #expect(exercise.seriesID == nil)
    }

    @Test func seriesIDCanBeSet() {
        let seriesID = UUID()
        let exercise = Exercise(
            name: "Run", type: .run,
            durationSeconds: 1800, distanceMiles: 3.0,
            date: Date(), seriesID: seriesID
        )
        #expect(exercise.seriesID == seriesID)
    }

    @Test func seriesIDPersistence() throws {
        let context = try makeContext()
        let seriesID = UUID()
        let exercise = Exercise(
            name: "Weekly Tempo", type: .tempoRun,
            durationSeconds: 2400, distanceMiles: 5.0,
            date: Date(), seriesID: seriesID
        )
        context.insert(exercise)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.seriesID == seriesID)
    }

    @Test func fetchBySeriesIDPredicate() throws {
        let context = try makeContext()
        let seriesID = UUID()
        let member = Exercise(
            name: "Series Run", type: .run,
            durationSeconds: 1800, distanceMiles: 3.0,
            date: Date(), seriesID: seriesID
        )
        let standalone = Exercise(
            name: "One-off Run", type: .run,
            durationSeconds: 1800, distanceMiles: 3.0,
            date: Date()
        )
        context.insert(member)
        context.insert(standalone)
        try context.save()

        let descriptor = FetchDescriptor<Exercise>(
            predicate: #Predicate { $0.seriesID == seriesID }
        )
        let fetched = try context.fetch(descriptor)
        #expect(fetched.count == 1)
        #expect(fetched.first?.name == "Series Run")
    }
}

// MARK: - Series Generator Tests

struct SeriesGeneratorTests {

    /// Helper to create a date from components.
    private func makeDate(year: Int, month: Int, day: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        return Calendar.current.date(from: components)!
    }

    /// Convenience spec with sensible defaults for run-shaped tests.
    private func makeSpec(
        startDate: Date,
        cadence: SeriesCadence,
        endDate: Date,
        baseDistanceMiles: Double = 3.0,
        baseDurationSeconds: Int = 1800,
        progression: SeriesProgression? = nil
    ) -> ExerciseSeriesSpec {
        ExerciseSeriesSpec(
            name: "Run", type: .run,
            startDate: startDate, cadence: cadence, endDate: endDate,
            baseDistanceMiles: baseDistanceMiles,
            baseDurationSeconds: baseDurationSeconds,
            progression: progression
        )
    }

    @Test func oneOffYieldsSingleOccurrenceIgnoringEndDate() {
        let start = makeDate(year: 2026, month: 4, day: 5)
        // End date before start would empty any recurring cadence; oneOff ignores it.
        let spec = makeSpec(startDate: start, cadence: .oneOff, endDate: makeDate(year: 2026, month: 1, day: 1))
        let occurrences = SeriesGenerator.occurrences(for: spec)
        #expect(occurrences.count == 1)
        #expect(occurrences.first?.date == start)
        #expect(occurrences.first?.distanceMiles == 3.0)
        #expect(occurrences.first?.durationSeconds == 1800)
    }

    @Test func weeklyCountOverSixMonths() {
        // Jan 5 → Jul 5 2026 is 181 days: occurrences at 7k for k = 0...25.
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 1, day: 5),
            cadence: .weekly,
            endDate: makeDate(year: 2026, month: 7, day: 5)
        )
        #expect(SeriesGenerator.occurrences(for: spec).count == 26)
    }

    @Test func weeklyOccurrencesAreSevenDaysApart() {
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 1, day: 5),
            cadence: .weekly,
            endDate: makeDate(year: 2026, month: 2, day: 5)
        )
        let dates = SeriesGenerator.occurrences(for: spec).map(\.date)
        for (earlier, later) in zip(dates, dates.dropFirst()) {
            let days = Calendar.current.dateComponents([.day], from: earlier, to: later).day
            #expect(days == 7)
        }
    }

    @Test func endDateLandingOnOccurrenceIsIncluded() {
        // Jan 5 + 21 days = Jan 26: end date exactly on the 4th occurrence.
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 1, day: 5),
            cadence: .weekly,
            endDate: makeDate(year: 2026, month: 1, day: 26)
        )
        let occurrences = SeriesGenerator.occurrences(for: spec)
        #expect(occurrences.count == 4)
        #expect(occurrences.last?.date == makeDate(year: 2026, month: 1, day: 26))
    }

    @Test func endDateJustBeforeNextOccurrenceExcludesIt() {
        // Jan 25 is one day before the Jan 26 occurrence.
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 1, day: 5),
            cadence: .weekly,
            endDate: makeDate(year: 2026, month: 1, day: 25)
        )
        #expect(SeriesGenerator.occurrences(for: spec).count == 3)
    }

    @Test func biweeklyOccurrencesAreFourteenDaysApart() {
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 1, day: 5),
            cadence: .biweekly,
            endDate: makeDate(year: 2026, month: 3, day: 5)
        )
        let dates = SeriesGenerator.occurrences(for: spec).map(\.date)
        #expect(dates.count == 5)
        for (earlier, later) in zip(dates, dates.dropFirst()) {
            let days = Calendar.current.dateComponents([.day], from: earlier, to: later).day
            #expect(days == 14)
        }
    }

    @Test func monthlyPreservesDayOfMonth() {
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 1, day: 15),
            cadence: .monthly,
            endDate: makeDate(year: 2026, month: 6, day: 15)
        )
        let dates = SeriesGenerator.occurrences(for: spec).map(\.date)
        #expect(dates.count == 6)
        for date in dates {
            #expect(Calendar.current.component(.day, from: date) == 15)
        }
    }

    @Test func monthlyClampsFebruaryButRestoresMarch() {
        // Jan 31 anchored monthly: Feb clamps to 28 (2026), Mar restores to 31.
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 1, day: 31),
            cadence: .monthly,
            endDate: makeDate(year: 2026, month: 3, day: 31)
        )
        let dates = SeriesGenerator.occurrences(for: spec).map(\.date)
        #expect(dates == [
            makeDate(year: 2026, month: 1, day: 31),
            makeDate(year: 2026, month: 2, day: 28),
            makeDate(year: 2026, month: 3, day: 31)
        ])
    }

    @Test func monthlyClampsToLeapDayInLeapYear() {
        let spec = makeSpec(
            startDate: makeDate(year: 2028, month: 1, day: 31),
            cadence: .monthly,
            endDate: makeDate(year: 2028, month: 2, day: 29)
        )
        let dates = SeriesGenerator.occurrences(for: spec).map(\.date)
        #expect(dates.last == makeDate(year: 2028, month: 2, day: 29))
    }

    @Test func endDateBeforeStartYieldsEmpty() {
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 4, day: 5),
            cadence: .weekly,
            endDate: makeDate(year: 2026, month: 4, day: 4)
        )
        #expect(SeriesGenerator.occurrences(for: spec).isEmpty)
    }

    @Test func progressionEveryOccurrenceIsLinear() {
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 1, day: 5),
            cadence: .weekly,
            endDate: makeDate(year: 2026, month: 1, day: 26),
            progression: SeriesProgression(everyN: 1, distanceDeltaMiles: 0.5, durationDeltaSeconds: 300)
        )
        let occurrences = SeriesGenerator.occurrences(for: spec)
        #expect(occurrences.map(\.distanceMiles) == [3.0, 3.5, 4.0, 4.5])
        #expect(occurrences.map(\.durationSeconds) == [1800, 2100, 2400, 2700])
    }

    @Test func progressionEveryOtherOccurrenceStepsInPairs() {
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 1, day: 5),
            cadence: .weekly,
            endDate: makeDate(year: 2026, month: 2, day: 2),
            progression: SeriesProgression(everyN: 2, distanceDeltaMiles: 0.5, durationDeltaSeconds: 300)
        )
        let occurrences = SeriesGenerator.occurrences(for: spec)
        #expect(occurrences.map(\.distanceMiles) == [3.0, 3.0, 3.5, 3.5, 4.0])
    }

    @Test func progressionEveryFourthStepsAtIndexFour() {
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 1, day: 5),
            cadence: .weekly,
            endDate: makeDate(year: 2026, month: 2, day: 9),
            progression: SeriesProgression(everyN: 4, distanceDeltaMiles: 1.0, durationDeltaSeconds: 600)
        )
        let occurrences = SeriesGenerator.occurrences(for: spec)
        #expect(occurrences.map(\.distanceMiles) == [3.0, 3.0, 3.0, 3.0, 4.0, 4.0])
    }

    @Test func nilProgressionKeepsBaseValues() {
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 1, day: 5),
            cadence: .weekly,
            endDate: makeDate(year: 2026, month: 2, day: 2)
        )
        let occurrences = SeriesGenerator.occurrences(for: spec)
        #expect(occurrences.allSatisfy { $0.distanceMiles == 3.0 && $0.durationSeconds == 1800 })
    }

    @Test func negativeDeltaClampsAtZero() {
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 1, day: 5),
            cadence: .weekly,
            endDate: makeDate(year: 2026, month: 2, day: 2),
            baseDistanceMiles: 1.0,
            baseDurationSeconds: 600,
            progression: SeriesProgression(everyN: 1, distanceDeltaMiles: -0.5, durationDeltaSeconds: -300)
        )
        let occurrences = SeriesGenerator.occurrences(for: spec)
        #expect(occurrences.map(\.distanceMiles) == [1.0, 0.5, 0.0, 0.0, 0.0])
        #expect(occurrences.map(\.durationSeconds) == [600, 300, 0, 0, 0])
    }

    @Test func zeroEveryNIsTreatedAsOne() {
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 1, day: 5),
            cadence: .weekly,
            endDate: makeDate(year: 2026, month: 1, day: 19),
            progression: SeriesProgression(everyN: 0, distanceDeltaMiles: 0.5)
        )
        let occurrences = SeriesGenerator.occurrences(for: spec)
        #expect(occurrences.map(\.distanceMiles) == [3.0, 3.5, 4.0])
    }

    @Test func occurrenceCountIsCapped() {
        let spec = makeSpec(
            startDate: makeDate(year: 2026, month: 1, day: 1),
            cadence: .weekly,
            endDate: makeDate(year: 2046, month: 1, day: 1)
        )
        #expect(SeriesGenerator.occurrences(for: spec).count == SeriesGenerator.maxOccurrences)
    }
}

// MARK: - Exercise Planner Tests

struct ExercisePlannerTests {

    private func makeDate(year: Int, month: Int, day: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        return Calendar.current.date(from: components)!
    }

    private func makeContext() throws -> ModelContext {
        let container = ModelContainerFactory.makePreviewContainer()
        return ModelContext(container)
    }

    /// Weekly Jan 5 → Jan 26 2026 spec: 4 occurrences.
    private func makeWeeklySpec(progression: SeriesProgression? = nil) -> ExerciseSeriesSpec {
        ExerciseSeriesSpec(
            name: "Series Run", type: .run,
            startDate: makeDate(year: 2026, month: 1, day: 5),
            cadence: .weekly,
            endDate: makeDate(year: 2026, month: 1, day: 26),
            baseDistanceMiles: 3.0,
            baseDurationSeconds: 1800,
            progression: progression
        )
    }

    @Test func createSeriesInsertsAllOccurrencesWithSharedID() throws {
        let context = try makeContext()
        let created = ExercisePlanner.createSeries(makeWeeklySpec(), in: context)
        try context.save()

        #expect(created.count == 4)
        let seriesID = created.first?.seriesID
        #expect(seriesID != nil)
        #expect(created.allSatisfy { $0.seriesID == seriesID })
        #expect(created.map(\.date) == created.map(\.date).sorted())

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.count == 4)
    }

    @Test func createSeriesAppliesProgressionValues() throws {
        let context = try makeContext()
        let progression = SeriesProgression(everyN: 1, distanceDeltaMiles: 0.5, durationDeltaSeconds: 300)
        let created = ExercisePlanner.createSeries(makeWeeklySpec(progression: progression), in: context)
        #expect(created.map(\.distanceMiles) == [3.0, 3.5, 4.0, 4.5])
        #expect(created.map(\.durationSeconds) == [1800, 2100, 2400, 2700])
    }

    @Test func createOneOffInsertsSingleUntaggedExercise() throws {
        let context = try makeContext()
        let spec = ExerciseSeriesSpec(
            name: "One-off", type: .run,
            startDate: makeDate(year: 2026, month: 1, day: 5),
            cadence: .oneOff,
            endDate: makeDate(year: 2026, month: 1, day: 5),
            baseDistanceMiles: 3.0,
            baseDurationSeconds: 1800
        )
        let created = ExercisePlanner.createSeries(spec, in: context)
        #expect(created.count == 1)
        #expect(created.first?.seriesID == nil)
    }

    @Test func membersScopeFromIncludesBoundaryDay() throws {
        let context = try makeContext()
        let created = ExercisePlanner.createSeries(makeWeeklySpec(), in: context)
        try context.save()
        let seriesID = try #require(created.first?.seriesID)

        let all = ExercisePlanner.members(of: seriesID, in: context)
        #expect(all.count == 4)

        // Scope from the 3rd occurrence's exact day: includes it and the 4th.
        let scoped = ExercisePlanner.members(
            of: seriesID,
            scope: .from(makeDate(year: 2026, month: 1, day: 19)),
            in: context
        )
        #expect(scoped.count == 2)
        #expect(scoped.first?.date == makeDate(year: 2026, month: 1, day: 19))
    }

    @Test func updateSeriesSetsFieldsAcrossScope() throws {
        let context = try makeContext()
        let created = ExercisePlanner.createSeries(makeWeeklySpec(), in: context)
        try context.save()
        let seriesID = try #require(created.first?.seriesID)

        ExercisePlanner.updateSeries(
            seriesID, scope: .all,
            mutations: SeriesMutations(name: "Tempo", distanceMiles: 5.0),
            in: context
        )
        let members = ExercisePlanner.members(of: seriesID, in: context)
        #expect(members.allSatisfy { $0.name == "Tempo" && $0.distanceMiles == 5.0 })
    }

    @Test func updateSeriesScaleDistanceDeloads() throws {
        let context = try makeContext()
        let created = ExercisePlanner.createSeries(makeWeeklySpec(), in: context)
        try context.save()
        let seriesID = try #require(created.first?.seriesID)

        ExercisePlanner.updateSeries(
            seriesID, scope: .all,
            mutations: SeriesMutations(scaleDistance: 0.8),
            in: context
        )
        let members = ExercisePlanner.members(of: seriesID, in: context)
        #expect(members.allSatisfy { abs($0.distanceMiles - 2.4) < 0.0001 })
    }

    @Test func updateSeriesShiftDaysMovesDates() throws {
        let context = try makeContext()
        let created = ExercisePlanner.createSeries(makeWeeklySpec(), in: context)
        try context.save()
        let seriesID = try #require(created.first?.seriesID)

        ExercisePlanner.updateSeries(
            seriesID, scope: .all,
            mutations: SeriesMutations(shiftDays: 2),
            in: context
        )
        let members = ExercisePlanner.members(of: seriesID, in: context)
        #expect(members.first?.date == makeDate(year: 2026, month: 1, day: 7))
        #expect(members.last?.date == makeDate(year: 2026, month: 1, day: 28))
    }

    @Test func updateSeriesFromScopeLeavesEarlierMembersUntouched() throws {
        let context = try makeContext()
        let created = ExercisePlanner.createSeries(makeWeeklySpec(), in: context)
        try context.save()
        let seriesID = try #require(created.first?.seriesID)

        ExercisePlanner.updateSeries(
            seriesID,
            scope: .from(makeDate(year: 2026, month: 1, day: 19)),
            mutations: SeriesMutations(distanceMiles: 6.0),
            in: context
        )
        let members = ExercisePlanner.members(of: seriesID, in: context)
        #expect(members.map(\.distanceMiles) == [3.0, 3.0, 6.0, 6.0])
    }

    @Test func updateSeriesLeavesRecordedWorkoutUntouched() throws {
        let context = try makeContext()
        let created = ExercisePlanner.createSeries(makeWeeklySpec(), in: context)
        try context.save()
        let seriesID = try #require(created.first?.seriesID)

        let recorded = Workout(durationSeconds: 1750, distanceMiles: 3.1)
        created[0].workout = recorded

        ExercisePlanner.updateSeries(
            seriesID, scope: .all,
            mutations: SeriesMutations(distanceMiles: 5.0),
            in: context
        )
        #expect(created[0].distanceMiles == 5.0)
        #expect(created[0].workout == recorded)
    }

    @Test func deleteSeriesPreservesCompletedByDefault() throws {
        let context = try makeContext()
        let created = ExercisePlanner.createSeries(makeWeeklySpec(), in: context)
        try context.save()
        let seriesID = try #require(created.first?.seriesID)

        created[1].workout = Workout(durationSeconds: 1800, distanceMiles: 3.0)

        ExercisePlanner.deleteSeries(seriesID, scope: .all, in: context)
        try context.save()

        let remaining = try context.fetch(FetchDescriptor<Exercise>())
        #expect(remaining.count == 1)
        #expect(remaining.first?.isCompleted == true)
    }

    @Test func deleteSeriesIncludeCompletedRemovesEverything() throws {
        let context = try makeContext()
        let created = ExercisePlanner.createSeries(makeWeeklySpec(), in: context)
        try context.save()
        let seriesID = try #require(created.first?.seriesID)

        created[1].workout = Workout(durationSeconds: 1800, distanceMiles: 3.0)

        ExercisePlanner.deleteSeries(seriesID, scope: .all, includeCompleted: true, in: context)
        try context.save()

        let remaining = try context.fetch(FetchDescriptor<Exercise>())
        #expect(remaining.isEmpty)
    }

    @Test func deleteSeriesFromScopeTruncates() throws {
        let context = try makeContext()
        let created = ExercisePlanner.createSeries(makeWeeklySpec(), in: context)
        try context.save()
        let seriesID = try #require(created.first?.seriesID)

        ExercisePlanner.deleteSeries(
            seriesID,
            scope: .from(makeDate(year: 2026, month: 1, day: 19)),
            in: context
        )
        try context.save()

        let remaining = ExercisePlanner.members(of: seriesID, in: context)
        #expect(remaining.count == 2)
        #expect(remaining.last?.date == makeDate(year: 2026, month: 1, day: 12))
    }

    @Test func detachClearsSeriesIDAndKeepsExercise() throws {
        let context = try makeContext()
        let created = ExercisePlanner.createSeries(makeWeeklySpec(), in: context)
        try context.save()
        let seriesID = try #require(created.first?.seriesID)

        ExercisePlanner.detach(created[0])
        try context.save()

        #expect(created[0].seriesID == nil)
        #expect(ExercisePlanner.members(of: seriesID, in: context).count == 3)
        let all = try context.fetch(FetchDescriptor<Exercise>())
        #expect(all.count == 4)
    }
}

// MARK: - Workout Felt Rating Tests

struct WorkoutRatingTests {

    private func makeContext() throws -> ModelContext {
        let container = ModelContainerFactory.makePreviewContainer()
        return ModelContext(container)
    }

    @Test func ratingsDefaultToNil() {
        let workout = Workout(
            durationSeconds: 1800,
            distanceMiles: 3.0
        )
        #expect(workout.feeling == nil)
        #expect(workout.perceivedExertion == nil)
    }

    @Test func ratingsCanBeSetExplicitly() {
        let workout = Workout(
            durationSeconds: 2400,
            distanceMiles: 5.0,
            feeling: 4,
            perceivedExertion: 8
        )
        #expect(workout.feeling == 4)
        #expect(workout.perceivedExertion == 8)
    }

    @Test func ratingsAreIndependent() {
        // A hard session the athlete felt strong through, and the reverse —
        // both must be representable.
        let good = Workout(feeling: 5, perceivedExertion: 9)
        let overreaching = Workout(feeling: 1, perceivedExertion: 9)
        #expect(good.perceivedExertion == overreaching.perceivedExertion)
        #expect(good.feeling != overreaching.feeling)
    }

    @Test func oneRatingCanBeSetWithoutTheOther() {
        #expect(Workout(feeling: 3).perceivedExertion == nil)
        #expect(Workout(perceivedExertion: 6).feeling == nil)
    }

    @Test func ratingsPersistThroughSwiftData() throws {
        // The ratings live inside the nested workout; they persist as part of
        // the owning Exercise.
        let context = try makeContext()
        let exercise = Exercise(
            name: "Interval",
            type: .intervalRun,
            durationSeconds: 2700,
            distanceMiles: 4.0,
            date: Date(),
            workout: Workout(
                durationSeconds: 2700,
                distanceMiles: 4.0,
                feeling: 2,
                perceivedExertion: 9
            )
        )
        context.insert(exercise)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.first?.workout?.feeling == 2)
        #expect(fetched.first?.workout?.perceivedExertion == 9)
    }

    @Test func unratedWorkoutPersistsAsNil() throws {
        let context = try makeContext()
        let exercise = Exercise(
            name: "Easy",
            type: .easyRun,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date(),
            workout: Workout(durationSeconds: 1800, distanceMiles: 3.0)
        )
        context.insert(exercise)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.first?.workout?.feeling == nil)
        #expect(fetched.first?.workout?.perceivedExertion == nil)
    }

    @Test func draftFromExerciseStartsUnrated() {
        let exercise = Exercise(
            name: "Long Run",
            type: .longRun,
            durationSeconds: 3600,
            distanceMiles: 8.0,
            date: Date()
        )
        let draft = Workout(draftFrom: exercise)
        #expect(draft.feeling == nil)
        #expect(draft.perceivedExertion == nil)
        #expect(draft.notes == "")
    }

    /// `Workout` is stored as an inline Codable blob, and both new ratings are
    /// Optional — so synthesized decoding uses `decodeIfPresent` and a blob
    /// written before the split comes back unrated with everything else
    /// intact. This is what makes shipping without a migration safe.
    @Test func legacyFeltRatingBlobDecodesToUnrated() throws {
        let legacy = #"{"durationSeconds":1800,"distanceMiles":3.0,"notes":"old entry","feltRating":8,"source":"Manual"}"#
        let decoded = try JSONDecoder().decode(Workout.self, from: Data(legacy.utf8))
        #expect(decoded.feeling == nil)
        #expect(decoded.perceivedExertion == nil)
        #expect(decoded.durationSeconds == 1800)
        #expect(decoded.notes == "old entry")
        #expect(decoded.source == WorkoutSource.manual.rawValue)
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

// MARK: - WorkoutCSV Tests

struct WorkoutCSVTests {

    /// Fixed reference date: 2026-04-09T07:30:00Z
    private var referenceDate: Date {
        var components = DateComponents()
        components.year = 2026
        components.month = 4
        components.day = 9
        components.hour = 7
        components.minute = 30
        components.second = 0
        components.timeZone = TimeZone(identifier: "UTC")
        return Calendar(identifier: .gregorian).date(from: components)!
    }

    /// Builds a completed `Exercise` (planned targets + nested recorded
    /// `workout` actuals) for the encode/round-trip tests. The recorded
    /// metrics mirror the supplied values so the existing CSV assertions hold,
    /// and the date lives on the exercise.
    private func makeExercise(
        name: String = "Morning 5K",
        type: ExerciseType = .run,
        durationSeconds: Int = 1800,
        distanceMiles: Double = 3.1,
        notes: String = "",
        perceivedExertion: Int = 7,
        date: Date? = nil
    ) -> Exercise {
        Exercise(
            name: name,
            type: type,
            durationSeconds: durationSeconds,
            distanceMiles: distanceMiles,
            notes: notes,
            date: date ?? referenceDate,
            workout: Workout(
                durationSeconds: durationSeconds,
                distanceMiles: distanceMiles,
                notes: notes,
                perceivedExertion: perceivedExertion
            )
        )
    }

    // MARK: Encoding

    @Test func encodeProducesHeaderAndOneRowPerWorkout() {
        let exercises = [
            makeExercise(name: "A", distanceMiles: 1.0),
            makeExercise(name: "B", distanceMiles: 2.0),
            makeExercise(name: "C", distanceMiles: 3.0)
        ]
        let csv = WorkoutCSV.encode(exercises: exercises, unit: .miles)
        let lines = csv.split(separator: "\n", omittingEmptySubsequences: false)
        #expect(lines.first.map(String.init) == WorkoutCSV.header)
        // 1 header + 3 data + trailing empty from final newline
        #expect(lines.count == 5)
    }

    @Test func encodeQuotesFieldsContainingCommasQuotesAndNewlines() {
        let exercise = makeExercise(
            name: "5K, easy",
            notes: "He said \"go\"\nthen left"
        )
        let csv = WorkoutCSV.encode(exercises: [exercise], unit: .miles)
        #expect(csv.contains("\"5K, easy\""))
        // Embedded quote doubled.
        #expect(csv.contains("\"He said \"\"go\"\"\nthen left\""))
    }

    @Test func encodeUsesFixedTwoDecimalDistance() {
        let exercise = makeExercise(distanceMiles: 3.14159)
        let csv = WorkoutCSV.encode(exercises: [exercise], unit: .miles)
        #expect(csv.contains(",3.14,"))
    }

    @Test func encodeOnlyEmitsCompletedExercises() {
        // Planned-only exercises (workout == nil) are skipped on export.
        let completed = makeExercise(name: "Completed", distanceMiles: 3.0)
        let planned = Exercise(
            name: "Planned Only", type: .run,
            durationSeconds: 1800, distanceMiles: 3.0, date: referenceDate
        )
        let csv = WorkoutCSV.encode(exercises: [completed, planned], unit: .miles)
        #expect(csv.contains("Completed"))
        #expect(!csv.contains("Planned Only"))
    }

    @Test func encodeConvertsMilesToKilometersForKilometerUnit() {
        let exercise = makeExercise(distanceMiles: 1.0)
        let milesCSV = WorkoutCSV.encode(exercises: [exercise], unit: .miles)
        let kmCSV = WorkoutCSV.encode(exercises: [exercise], unit: .kilometers)
        #expect(milesCSV.contains(",1.00,"))
        // 1 mi ≈ 1.60934 km → formatted as 1.61
        #expect(kmCSV.contains(",1.61,"))
    }

    // MARK: Parsing

    @Test func parseEmptyFileThrows() {
        #expect(throws: WorkoutCSVError.empty) {
            _ = try WorkoutCSV.parse("")
        }
        #expect(throws: WorkoutCSVError.empty) {
            _ = try WorkoutCSV.parse("   \n  \n")
        }
    }

    @Test func parseHeaderOnlyReturnsZeroRows() throws {
        let result = try WorkoutCSV.parse(WorkoutCSV.header + "\n")
        #expect(result.rows.isEmpty)
        #expect(result.skipped.isEmpty)
    }

    @Test func parseRoundTripPreservesAllFields() throws {
        let original = makeExercise(
            name: "Tempo Day",
            type: .tempoRun,
            durationSeconds: 2400,
            distanceMiles: 6.25,
            notes: "Felt strong",
            perceivedExertion: 9
        )
        let csv = WorkoutCSV.encode(exercises: [original], unit: .miles)
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.count == 1)
        #expect(result.skipped.isEmpty)

        let row = result.rows[0]
        #expect(row.name == "Tempo Day")
        #expect(row.type == .tempoRun)
        #expect(row.durationSeconds == 2400)
        #expect(abs(row.distance - 6.25) < 0.01)
        #expect(row.notes == "Felt strong")
        #expect(row.perceivedExertion == 9)
        // Parsed dates are normalized to local midnight (CSV dates are calendar
        // days), so compare against start-of-day rather than the exact reference.
        let expectedDay = Calendar.current.startOfDay(for: referenceDate)
        #expect(abs(row.date.timeIntervalSince(expectedDay)) < 1.0)
    }

    @Test func parseHandlesQuotedFieldsAndEmbeddedNewlines() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,"5K, easy",Run,1800,3.10,"line one\nline two",7
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.skipped.isEmpty)
        #expect(result.rows.count == 1)
        #expect(result.rows[0].name == "5K, easy")
        #expect(result.rows[0].notes == "line one\nline two")
    }

    @Test func parseSkipsRowsWithInvalidDateOrDistance() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Good,Run,1800,3.10,ok,7
        not-a-date,Bad Date,Run,1800,3.10,nope,7
        2026-04-09T07:30:00Z,Bad Distance,Run,1800,abc,nope,7
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.count == 1)
        #expect(result.rows[0].name == "Good")
        #expect(result.skipped.count == 2)
    }

    @Test func parseUnknownExerciseTypeFallsBackToOther() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Martian Jog,Teleport,1800,3.10,,5
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.count == 1)
        #expect(result.rows[0].type == .other)
    }

    @Test func parseAppliesKilometersToMilesConversion() throws {
        // Row has distance=5.0 in km → 5 / 1.60934 ≈ 3.10686 mi.
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Metric Run,Run,1800,5.00,,6
        """
        let result = try WorkoutCSV.parse(csv)
        let exercise = WorkoutCSV.toExercise(result.rows[0], unit: .kilometers)
        #expect(abs(exercise.workout!.distanceMiles - 3.10686) < 0.001)
    }

    @Test func toExercisePreservesMilesWhenUnitIsMiles() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Imperial Run,Run,1800,4.25,,6
        """
        let result = try WorkoutCSV.parse(csv)
        let exercise = WorkoutCSV.toExercise(result.rows[0], unit: .miles)
        #expect(abs(exercise.workout!.distanceMiles - 4.25) < 0.001)
    }

    // MARK: Integration with SwiftData

    @Test func parsedRowsCanBeInsertedIntoModelContext() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        // Clear any seeded exercises so the assertion is exact.
        let existing = try context.fetch(FetchDescriptor<Exercise>())
        for exercise in existing { context.delete(exercise) }
        try context.save()

        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Alpha,Run,1800,3.00,,6
        2026-04-09T07:30:00Z,Bravo,Bike,3600,10.00,commute,5
        """
        let result = try WorkoutCSV.parse(csv)
        for row in result.rows {
            context.insert(WorkoutCSV.toExercise(row, unit: .miles))
        }
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.count == 2)
        #expect(fetched.contains(where: { $0.name == "Alpha" && $0.type == .run && $0.isCompleted }))
        #expect(fetched.contains(where: { $0.name == "Bravo" && $0.type == .bike && $0.isCompleted }))
    }

    @Test func csvImportsBuildCompletedExerciseTaggedWithCsvSource() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Alpha,Run,1800,3.00,,6
        """
        let result = try WorkoutCSV.parse(csv)
        let exercise = WorkoutCSV.toExercise(result.rows[0], unit: .miles)
        // toExercise builds a completed exercise dated to the row.
        #expect(exercise.isCompleted == true)
        #expect(exercise.date == result.rows[0].date)
        let workout = try #require(exercise.workout)
        #expect(workout.source == WorkoutSource.csv.rawValue)
        #expect(workout.workoutSource == .csv)
        // CSV imports don't populate externalID (no stable row identifier yet).
        #expect(workout.externalID == nil)
    }

    // MARK: Duration Parsing

    @Test func parseDurationPlainIntegerTreatedAsSeconds() {
        #expect(WorkoutCSV.parseDuration("1800") == 1800)
    }

    @Test func parseDurationOnlyMinutes() {
        #expect(WorkoutCSV.parseDuration("40m") == 2400)
    }

    @Test func parseDurationOnlySeconds() {
        #expect(WorkoutCSV.parseDuration("120s") == 120)
    }

    @Test func parseDurationOnlyHours() {
        #expect(WorkoutCSV.parseDuration("2h") == 7200)
    }

    @Test func parseDurationHoursAndMinutes() {
        #expect(WorkoutCSV.parseDuration("2h 30m") == 9000)
    }

    @Test func parseDurationAllUnits() {
        #expect(WorkoutCSV.parseDuration("1h 30m 45s") == 5445)
    }

    @Test func parseDurationMinutesAndSeconds() {
        #expect(WorkoutCSV.parseDuration("45m 30s") == 2730)
    }

    @Test func parseDurationUnitsOutOfOrder() {
        #expect(WorkoutCSV.parseDuration("30m 2h") == 9000)
    }

    @Test func parseDurationLargeValues() {
        #expect(WorkoutCSV.parseDuration("160m") == 9600)
    }

    @Test func parseDurationDecimalFloored() {
        // 40.5m → floor(40.5) = 40 minutes = 2400 seconds
        #expect(WorkoutCSV.parseDuration("40.5m") == 2400)
    }

    @Test func parseDurationInvalidReturnsNil() {
        #expect(WorkoutCSV.parseDuration("abc") == nil)
        #expect(WorkoutCSV.parseDuration("") == nil)
    }

    @Test func parseDurationMixedLargeUnbounded() {
        // "2h 160m 0s" = 2*3600 + 160*60 + 0 = 16800
        #expect(WorkoutCSV.parseDuration("2h 160m 0s") == 16800)
    }

    @Test func parseDurationDecimalSeconds() {
        // "60.5s" → floor(60.5) = 60 seconds
        #expect(WorkoutCSV.parseDuration("60.5s") == 60)
    }

    // MARK: Duration Formatting

    @Test func formatDurationHumanReadable() {
        #expect(WorkoutCSV.formatDuration(5400) == "1h 30m")
        #expect(WorkoutCSV.formatDuration(0) == "0s")
        #expect(WorkoutCSV.formatDuration(90) == "1m 30s")
        #expect(WorkoutCSV.formatDuration(3600) == "1h")
        #expect(WorkoutCSV.formatDuration(45) == "45s")
    }

    @Test func encodeHeaderUsesDurationNotDurationSeconds() {
        #expect(WorkoutCSV.header.contains("duration"))
        #expect(!WorkoutCSV.header.contains("duration_seconds"))
    }

    @Test func encodeDurationUsesHumanReadableFormat() {
        // 2400 seconds = 40 minutes → "40m" in output
        let exercise = makeExercise(durationSeconds: 2400)
        let csv = WorkoutCSV.encode(exercises: [exercise], unit: .miles)
        #expect(csv.contains(",40m,"))
    }

    @Test func encodeDateUsesSlashFormat() {
        let exercise = makeExercise()
        let csv = WorkoutCSV.encode(exercises: [exercise], unit: .miles)
        // referenceDate is April 9, 2026 — should appear as 4/9/2026
        #expect(csv.contains("4/9/2026"))
        #expect(!csv.contains("2026-04-09"))
    }

    @Test func encodeSortsRowsByDateAscending() {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let yesterday = cal.date(byAdding: .day, value: -1, to: today)!
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today)!

        // Create exercises in non-chronological order.
        let e1 = makeExercise(name: "Tomorrow", durationSeconds: 1800, distanceMiles: 3.0, perceivedExertion: 5, date: tomorrow)
        let e2 = makeExercise(name: "Yesterday", durationSeconds: 1800, distanceMiles: 3.0, perceivedExertion: 5, date: yesterday)
        let e3 = makeExercise(name: "Today", durationSeconds: 1800, distanceMiles: 3.0, perceivedExertion: 5, date: today)

        let csv = WorkoutCSV.encode(exercises: [e1, e2, e3], unit: .miles)
        let lines = csv.split(separator: "\n", omittingEmptySubsequences: true)
        // Header + 3 data rows.
        #expect(lines.count == 4)
        #expect(lines[1].contains("Yesterday"))
        #expect(lines[2].contains("Today"))
        #expect(lines[3].contains("Tomorrow"))
    }

    // MARK: Date Formats

    @Test func parseDateISO8601Format() throws {
        let csv = """
        \(WorkoutCSV.header)
        2025-08-04T07:30:00Z,Run,run,1800,4,,
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.count == 1)
    }

    @Test func parseDateYYYYMMDDFormat() throws {
        let csv = """
        \(WorkoutCSV.header)
        2025-08-04,Run,run,1800,4,,
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.count == 1)
        #expect(result.skipped.isEmpty)
    }

    @Test func parseDateMMDDYYYYFormat() throws {
        let csv = """
        \(WorkoutCSV.header)
        8/4/2025,Run,run,40m,4,,
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.count == 1)
        #expect(result.skipped.isEmpty)
    }

    @Test func parseDateMMDDYYYYDoubleDigits() throws {
        let csv = """
        \(WorkoutCSV.header)
        12/25/2025,Run,run,40m,4,,
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.count == 1)
        #expect(result.skipped.isEmpty)
    }

    // MARK: Optional Fields

    @Test func parseBlankFeelingIsNil() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Run,run,1800,3.00,,,
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.count == 1)
        #expect(result.rows[0].feeling == nil)
        #expect(result.rows[0].perceivedExertion == nil)
    }

    @Test func parseReadsBothRatingColumns() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Run,run,1800,3.00,,4,8
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows[0].feeling == 4)
        #expect(result.rows[0].perceivedExertion == 8)
    }

    /// `0` was the legacy `felt_rating` sentinel for "unrated", so old
    /// exports must re-import as unrated rather than as a literal zero.
    @Test func parseZeroRatingIsNil() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Run,run,1800,3.00,,0,0
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows[0].feeling == nil)
        #expect(result.rows[0].perceivedExertion == nil)
    }

    @Test func parseClampsOutOfRangeRatings() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Run,run,1800,3.00,,9,42
        2026-04-10T07:30:00Z,Run,run,1800,3.00,,-2,-7
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows[0].feeling == 5)
        #expect(result.rows[0].perceivedExertion == 10)
        #expect(result.rows[1].feeling == 1)
        #expect(result.rows[1].perceivedExertion == 1)
    }

    @Test func parseNonNumericFeelingSkipsRowWithReason() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Run,run,1800,3.00,,great,8
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.isEmpty)
        #expect(result.skipped.count == 1)
        #expect(result.skipped[0].reason.contains("feeling"))
    }

    @Test func parseNonNumericExertionSkipsRowWithReason() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Run,run,1800,3.00,,4,hard
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.isEmpty)
        #expect(result.skipped[0].reason.contains("perceived_exertion"))
    }

    @Test func parseSevenFieldRowLeavesExertionNil() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Run,run,1800,3.00,,4
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows[0].feeling == 4)
        #expect(result.rows[0].perceivedExertion == nil)
    }

    @Test func toExerciseCarriesBothRatings() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Run,run,1800,3.00,,2,9
        """
        let result = try WorkoutCSV.parse(csv)
        let exercise = WorkoutCSV.toExercise(result.rows[0], unit: .miles)
        #expect(exercise.workout?.feeling == 2)
        #expect(exercise.workout?.perceivedExertion == 9)
    }

    @Test func parseEmptyNotesDefaultsToEmptyString() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Run,run,1800,3.00,,6
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.count == 1)
        #expect(result.rows[0].notes == "")
    }

    @Test func parseRowWithFiveFields() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Run,run,1800,3.00
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.count == 1)
        #expect(result.rows[0].notes == "")
        #expect(result.rows[0].perceivedExertion == nil)
    }

    @Test func parseRowWithSixFields() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Run,run,1800,3.00,good effort
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.count == 1)
        #expect(result.rows[0].notes == "good effort")
        #expect(result.rows[0].perceivedExertion == nil)
    }

    // MARK: Type Parsing

    @Test func parseCSVKeyMatchesExerciseType() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Run,easy,1800,3.00,,
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows[0].type == .easyRun)
    }

    @Test func parseCSVKeyCaseInsensitive() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Run,Easy,1800,3.00,,
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows[0].type == .easyRun)
    }

    @Test func parseDisplayNameStillWorks() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Run,Easy Run,1800,3.00,,
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows[0].type == .easyRun)
    }

    @Test func parseCrossAliasMapsToOther() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,Incline Walk,cross,1800,3.00,,
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows[0].type == .other)
    }

    @Test func parseRaceType() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,5k,race,22m,3.5,,
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows[0].type == .race)
    }

    // MARK: Name Inference

    @Test func parseEmptyNameInferredFromType() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,,easy,1800,3.00,,
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows[0].name == "Easy Run")
    }

    @Test func parseNonEmptyNamePreserved() throws {
        let csv = """
        \(WorkoutCSV.header)
        2026-04-09T07:30:00Z,My Custom Name,easy,1800,3.00,,
        """
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows[0].name == "My Custom Name")
    }

    // MARK: Exercise Creation

    @Test func toExerciseCreatesCompletedExercise() {
        let row = WorkoutCSVRow(
            date: referenceDate,
            name: "Test Run",
            type: .easyRun,
            durationSeconds: 2400,
            distance: 4.0,
            notes: "good",
            perceivedExertion: 6
        )
        let exercise = WorkoutCSV.toExercise(row, unit: .miles)
        #expect(exercise.name == "Test Run")
        #expect(exercise.type == .easyRun)
        #expect(exercise.durationSeconds == 2400)
        #expect(abs(exercise.distanceMiles - 4.0) < 0.001)
        #expect(exercise.seriesID == nil)
        #expect(exercise.date == referenceDate)
        #expect(exercise.isCompleted == true)

        let workout = exercise.workout!
        #expect(workout.durationSeconds == 2400)
        #expect(abs(workout.distanceMiles - 4.0) < 0.001)
        #expect(workout.notes == "good")
        #expect(workout.perceivedExertion == 6)
        #expect(workout.source == WorkoutSource.csv.rawValue)
        #expect(workout.externalID == nil)
    }

    @Test func toExerciseCanBePersisted() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let existing = try context.fetch(FetchDescriptor<Exercise>())
        for e in existing { context.delete(e) }
        try context.save()

        let row = WorkoutCSVRow(
            date: referenceDate,
            name: "Persisted Run",
            type: .run,
            durationSeconds: 1800,
            distance: 3.0,
            notes: "",
            perceivedExertion: 5
        )
        context.insert(WorkoutCSV.toExercise(row, unit: .miles))
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.count == 1)
        #expect(fetched[0].name == "Persisted Run")
        #expect(fetched[0].workout?.source == WorkoutSource.csv.rawValue)
    }

    // MARK: ExerciseType CSV Key

    @Test func exerciseTypeFromCSVMatchesAllKeys() {
        for type in ExerciseType.allCases {
            let resolved = ExerciseType.fromCSV(type.csvKey)
            #expect(resolved == type, "csvKey '\(type.csvKey)' should resolve to \(type)")
        }
    }

    @Test func exerciseTypeFromCSVCrossAlias() {
        #expect(ExerciseType.fromCSV("cross") == .other)
    }

    @Test func exerciseTypeRaceHasExpectedProperties() {
        #expect(ExerciseType.race.rawValue == "Race")
        #expect(ExerciseType.race.csvKey == "race")
        #expect(ExerciseType.fromCSV("race") == .race)
    }

    // MARK: CRLF line endings

    @Test func parseCRLFLineEndings() throws {
        let csv = "date,name,type,duration,distance,notes,felt_rating\r\n" +
                  "8/4/2025,Easy Run,easy,40m,4,,\r\n" +
                  "8/5/2025,Tempo Run,tempo,45m,5,,\r\n"
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.count == 2)
        #expect(result.skipped.isEmpty)
        #expect(result.rows[0].name == "Easy Run")
        #expect(result.rows[1].name == "Tempo Run")
    }

    @Test func parseCRLFWithoutTrailingNewline() throws {
        let csv = "date,name,type,duration,distance,notes,felt_rating\r\n" +
                  "8/4/2025,Easy Run,easy,40m,4,,"
        let result = try WorkoutCSV.parse(csv)
        #expect(result.rows.count == 1)
        #expect(result.rows[0].name == "Easy Run")
    }

    // MARK: Example CSV integration

    @Test func parseExampleCSVFile() throws {
        let csv = """
            date,name,type,duration,distance,notes,felt_rating
            8/4/2025,Easy Run,easy,40m,4,,
            8/5/2025,Easy Run,easy,40m,4,,
            8/7/2025,Easy Run,easy,30m,3,,
            8/7/2025,Tempo Run,tempo,45m,5,,
            8/8/2025,Easy Run,easy,40m,4,,
            8/11/2025,Easy Run,easy,40m,4,,
            8/13/2025,Interval Run,interval,45m,5,,
            8/14/2025,Easy Run,easy,40m,4,,
            8/16/2025,Long Run,long,83m,9,,
            8/18/2025,Walking On Incline,cross,50m,2.5,,
            8/19/2025,Easy Run,easy,40m,4,,
            8/20/2025,Easy Run,easy,40m,4,,
            8/21/2025,Tempo Run,tempo,45m,5,,
            8/23/2025,Long Run,long,86m,9,,
            8/25/2025,Tempo Run,tempo,35m,4,,
            8/26/2025,Walking On Incline,cross,40m,2,,
            8/27/2025,Tempo Run,tempo,43m,5,,
            8/28/2025,Easy Run,easy,37m 20s,4,,
            8/29/2025,Hill Workout,interval,50m,5,,
            8/30/2025,Easy Run,easy,39m,4,,
            9/1/2025,Easy Run,easy,52m 45s,5,,
            9/2/2025,Walking On Incline,cross,40m,2,,
            9/3/2025,Tempo Run,tempo,42m 30s,5,,
            9/4/2025,Easy Run,easy,40m,4,,
            9/5/2025,Practice 5k,tempo,60.5m,6,,
            9/7/2025,Easy Run,easy,38m 40s,4,,
            9/8/2025,Walking On Incline,cross,90m,4.5,,
            9/9/2025,Hill Workout,interval,64m,6.5,,
            9/10/2025,Easy Run,easy,40m,4,,
            9/11/2025,Easy Run,easy,35m,3.5,,
            9/12/2025,Easy Run,easy,38m 30s,4,,
            9/14/2025,5k,race,22m,3.5,,
            9/16/2025,Easy Run,easy,50m,5,,
            9/17/2025,Easy Run,easy,40m,4,,
            9/18/2025,Easy Run,easy,42m,4,,
            9/19/2025,Medium-Long Run,run,74m,8,,
            9/21/2025,Easy Run,easy,40m,4,,
            9/22/2025,Walking On Incline,cross,30m,1.5,,
            9/22/2025,Easy Run,easy,22m 30s,2,,
            9/23/2025,Easy Run,easy,30m,3,,
            9/24/2025,Tempo Run,tempo,51m 20s,6,,
            9/25/2025,Easy Run,easy,40m,4,,
            9/26/2025,Easy Run,easy,42m 30s,4.25,,
            9/27/2025,Long Run,long,71m 15s,8,,
            9/29/2025,Walking On Incline,cross,50m,2.5,,
            9/30/2025,Easy Run,easy,40m 30s,5,,
            10/1/2025,Easy Run,easy,40m,4,,
            10/2/2025,Tempo Run,tempo,55m,6,,
            10/3/2025,Easy Run,easy,52m,5,,
            10/4/2025,Long Run,long,72m,8,,
            10/7/2025,Easy Run,easy,48m 30s,5,,
            10/8/2025,Tempo Run,tempo,49m,6,,
            10/9/2025,Easy Run,easy,40m,4,,
            10/10/2025,Easy Run,easy,50m,5,,
            10/12/2025,Long Run,long,90m,10,,
            10/13/2025,Hiking,cross,70m,2.5,,
            10/14/2025,Easy Run,easy,40m,4,,
            10/15/2025,Easy Run,easy,62m 30s,6,,
            10/16/2025,Easy Run,easy,60m,6,,
            10/17/2025,Easy Run,easy,40m,4,,
            10/18/2025,Easy Run,easy,50m,5,,
            10/20/2025,Walking On Incline,cross,40m,2,,
            10/21/2025,Easy Run,easy,48m,5,,
            10/22/2025,Tempo Run,tempo,52m,6,,
            10/23/2025,Easy Run,easy,45m,5,,
            10/24/2025,Easy Run,easy,50m,5,,
            10/25/2025,Long Run,long,90m,9,,
            10/28/2025,Easy Run,easy,50m,5,,
            10/29/2025,Easy Run,easy,50m,5,,
            10/30/2025,Tempo Run,tempo,54m,6,,
            10/31/2025,Easy Run,easy,45m,5,,
            11/1/2025,Long Run,long,90m,9,,
            11/4/2025,Walking On Incline,cross,40m,2,,
            11/4/2025,Easy Run,easy,50m,5,,
            11/5/2025,Tempo Run,tempo,50m,6,,
            11/6/2025,Easy Run,easy,50m,5,,
            11/8/2025,Long Run,long,90m,9,,
            11/9/2025,Easy Run,easy,42m 40s,5,,
            11/11/2025,Tempo Run,tempo,51m,6,,
            11/12/2025,Easy Run,easy,30m,3,,
            11/13/2025,Tempo Run,tempo,52m 40s,6,,
            11/14/2025,Easy Run,easy,50m,5,,
            11/15/2025,Long Run,long,87m,10,,
            11/17/2025,Easy Run,easy,60m,6,,
            11/18/2025,Easy Run,easy,56m 45s,6,,
            11/23/2025,Tempo Run,tempo,53m 40s,6,,
            11/24/2025,Hiking,cross,120m,4.3,,
            11/28/2025,Easy Run,easy,50m,5,,
            11/29/2025,Long Run,long,89m 20s,10,,
            12/2/2025,Easy Run,easy,50m,5,,
            12/4/2025,Easy Run,easy,60m,6,,
            12/5/2025,Easy Run,easy,50m,5,,
            12/6/2025,Long Run,long,82m,9.25,,
            12/9/2025,Easy Run,easy,50m,5,,
            12/10/2025,Tempo Run,tempo,50m,6,,
            12/11/2025,Easy Run,easy,50m,5,,
            12/12/2025,Easy Run,easy,50m,5,,
            12/13/2025,Long Run,long,84m,9,,
            12/16/2025,Easy Run,easy,50m,5,,
            12/17/2025,Easy Run,easy,50m,5,,
            12/18/2025,Tempo Run,tempo,51m,6,,
            12/19/2025,Easy Run,easy,50m,5,,
            12/20/2025,Long Run,long,90m,9,,
            12/22/2025,Easy Run,easy,50m,5,,
            12/23/2025,Easy Run,easy,50m,5,,
            12/24/2025,Tempo Run,tempo,52m 30s,6,,
            12/27/2025,Long Run,long,80m,9,,
            12/30/2025,Easy Run,easy,50m,5,,
            12/31/2025,Tempo Run,tempo,50m,6,,
            1/1/2026,Easy Run,easy,50m,5,,
            1/2/2026,Easy Run,easy,50m,5,,
            1/3/2026,Long Run,long,85m,9,,
            1/5/2026,Tempo Run,tempo,52m,6,,
            1/6/2026,Easy Run,easy,40m,4,,
            1/9/2026,Easy Run,easy,60m,6,,
            1/10/2026,Long Run,long,90m,10,,
            1/11/2026,Easy Run,easy,40m,4,,
            1/13/2026,Easy Run,easy,36m 40s,4,,
            1/14/2026,Tempo Run,tempo,42m 30s,5,,
            1/15/2026,Easy Run,easy,56m,6,,
            1/17/2026,Easy Run,easy,50m,5,,
            1/18/2026,Long Run,long,77m,9,,
            1/20/2026,Easy Run,easy,50m,5,,
            1/21/2026,Hill Workout,interval,55m 30s,6,,
            1/22/2026,Easy Run,easy,50m,5,,
            1/23/2026,Easy Run,easy,50m,5,,
            1/25/2026,Long Run,long,77m 30s,9,,
            1/27/2026,Tempo Run,tempo,50m,6,,
            1/28/2026,Easy Run,easy,50m,5,,
            1/29/2026,Easy Run,easy,40m,4,,
            1/30/2026,Easy Run,easy,60m,6,,
            2/1/2026,Long Run,long,88m 30s,9,,
            2/3/2026,Easy Run,easy,50m,5,,
            2/4/2026,Tempo Run,tempo,52m 30s,6,,
            2/6/2026,Easy Run,easy,50m,5,,
            2/7/2026,Long Run,long,90m,9,,
            2/8/2026,Easy Run,easy,49m,5,,
            2/10/2026,Easy Run,easy,47m,5,,
            2/11/2026,Easy Run,easy,46m,5,,
            2/14/2026,Long Run,long,111m 30s,13.1,,
            2/15/2026,Easy Run,easy,50m,5,,
            2/17/2026,Easy Run,easy,60m 30s,7,,
            2/18/2026,Easy Run,easy,36m 30s,4,,
            2/19/2026,Tempo Run,tempo,49m 30s,6,,
            2/21/2026,Long Run,long,2h 2m 30s,14,,
            2/22/2026,Easy Run,easy,40m,4,,
            2/24/2026,Easy Run,easy,56m,6,,
            2/25/2026,Easy Run,easy,50m,5,,
            2/26/2026,Easy Run,easy,74m 15s,8.1,,
            2/27/2026,Easy Run,easy,40m,4,,
            2/28/2026,Long Run,long,140m 20s,15.3,,
            3/3/2026,Tempo Run,tempo,60m,7,,
            3/4/2026,Easy Run,easy,46m,5,,
            3/5/2026,Easy Run,easy,74m,8,,
            3/6/2026,Easy Run,easy,50m,5,,
            3/8/2026,Long Run,long,141m 20s,16,,
            3/10/2026,Easy Run,easy,50m,5,,
            3/11/2026,Easy Run,easy,55m 45s,6,,
            3/12/2026,Easy Run,easy,74m 20s,8,,
            3/13/2026,Easy Run,easy,35m 20s,4,,
            3/16/2026,Tempo Run,tempo,71m 30s,8,,
            3/19/2026,Medium-Long Run,run,82m 15s,9,,
            3/19/2026,Easy Run,easy,40m,4,,
            3/20/2026,Easy Run,easy,60m,6,,
            3/21/2026,Long Run,long,167m 30s,18.07,,
            3/24/2026,Easy Run,easy,68m 30s,8,,
            3/25/2026,Easy Run,easy,54m,6,,
            3/26/2026,Medium-Long Run,run,97m,10,,
            3/27/2026,Easy Run,easy,47m,5,,
            3/29/2026,Long Run,long,3h 2m 30s,20,,
            4/3/2026,Medium-Long Run,run,106m,12,,
            4/5/2026,Medium-Long Run,run,80m,8,,
            4/7/2026,Interval Run,interval,61m,7,,
            4/8/2026,Easy Run,easy,75m 30s,8,,
            4/9/2026,Tempo Run,tempo,54m,6,,
            4/10/2026,Easy Run,easy,62m 15s,7,,
            4/11/2026,Long Run,long,192m,20,,
            4/21/2026,Easy Run,easy,64m 40s,7,,
            4/22/2026,Tempo Run,tempo,60m,7,,
            """
        let result = try WorkoutCSV.parse(csv)

        #expect(result.rows.count == 179, "All 179 data rows should parse")
        #expect(result.skipped.isEmpty, "No rows should be skipped")

        // Verify first row
        #expect(result.rows[0].name == "Easy Run")
        #expect(result.rows[0].type == .easyRun)
        #expect(result.rows[0].durationSeconds == 2400) // 40m
        #expect(result.rows[0].distance == 4.0)

        // Verify "cross" alias maps to .other
        let crossRows = result.rows.filter { $0.type == .other }
        #expect(crossRows.count == 10, "cross alias rows map to .other")
        #expect(crossRows[0].name == "Walking On Incline")

        // Verify race type
        let raceRows = result.rows.filter { $0.type == .race }
        #expect(raceRows.count == 1)
        #expect(raceRows[0].name == "5k")
        #expect(raceRows[0].durationSeconds == 1320) // 22m

        // Verify multi-unit durations
        let longRun2h = result.rows.first { $0.durationSeconds == 7350 } // 2h 2m 30s
        #expect(longRun2h != nil, "2h 2m 30s should parse to 7350s")
        #expect(longRun2h?.distance == 14.0)

        let longRun3h = result.rows.first { $0.durationSeconds == 10950 } // 3h 2m 30s
        #expect(longRun3h != nil, "3h 2m 30s should parse to 10950s")
        #expect(longRun3h?.distance == 20.0)

        // Verify decimal duration is floored
        let practice5k = result.rows.first { $0.name == "Practice 5k" }
        #expect(practice5k?.durationSeconds == 3600) // 60.5m → floor(60.5)*60 = 3600

        // Verify last row
        #expect(result.rows[178].name == "Tempo Run")
        #expect(result.rows[178].type == .tempoRun)
        #expect(result.rows[178].durationSeconds == 3600) // 60m
        #expect(result.rows[178].distance == 7.0)
    }
}

// MARK: - WorkoutSource Tests

struct WorkoutSourceTests {

    @Test func defaultWorkoutSourceIsManual() {
        let workout = Workout(
            durationSeconds: 1800,
            distanceMiles: 3.0
        )
        #expect(workout.source == "Manual")
        #expect(workout.workoutSource == .manual)
        #expect(workout.externalID == nil)
    }

    @Test func explicitSourceIsHonored() {
        let workout = Workout(
            durationSeconds: 1800,
            distanceMiles: 3.0,
            source: WorkoutSource.appleHealth.rawValue,
            externalID: "abc-123"
        )
        #expect(workout.source == "Apple Exercise App")
        #expect(workout.workoutSource == .appleHealth)
        #expect(workout.externalID == "abc-123")
    }

    @Test func unknownSourceStringMapsToUnknownCase() {
        let workout = Workout(
            durationSeconds: 1800,
            distanceMiles: 3.0,
            source: "SomeFutureIntegration"
        )
        #expect(workout.workoutSource == .unknown)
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

// MARK: - Pace Formatting Tests

struct PaceFormattingTests {

    @Test func imperialSixMinuteMile() {
        // 5 miles in 30 min → 6:00 /mi
        #expect(1800.formattedPace(distanceMiles: 5.0, metric: false) == "6:00 /mi")
    }

    @Test func metricConvertsCorrectly() {
        // 5 miles = 8.0467 km; 1800 / 8.0467 ≈ 223.69 s/km → 3:43 /km
        let result = 1800.formattedPace(distanceMiles: 5.0, metric: true)
        #expect(result == "3:43 /km")
    }

    @Test func zeroDistanceReturnsDash() {
        #expect(1800.formattedPace(distanceMiles: 0.0, metric: false) == "--")
        #expect(1800.formattedPace(distanceMiles: 0.0, metric: true) == "--")
    }

    @Test func negativeDistanceReturnsDash() {
        #expect(1800.formattedPace(distanceMiles: -1.0, metric: false) == "--")
    }

    @Test func slowPaceTwoDigitMinutes() {
        // 1 mile in 720 seconds → 12:00 /mi
        #expect(720.formattedPace(distanceMiles: 1.0, metric: false) == "12:00 /mi")
    }

    @Test func fractionalSecondsTruncateDownward() {
        // 1 mile in 365 seconds → 6:05 /mi (not 6:06 — floor, not round)
        #expect(365.formattedPace(distanceMiles: 1.0, metric: false) == "6:05 /mi")
    }

    @Test func paddingIsTwoDigits() {
        // 2 miles in 720 seconds → 6:00 /mi (zero padded seconds)
        #expect(720.formattedPace(distanceMiles: 2.0, metric: false) == "6:00 /mi")
        // 1 mile in 365s → 6:05 — validates leading zero on seconds
        #expect(365.formattedPace(distanceMiles: 1.0, metric: false) == "6:05 /mi")
    }
}

// MARK: - Workout List Pagination Tests

struct WorkoutListPaginationTests {

    @Test func pageIndexForFirstItemIsZero() {
        #expect(WorkoutListPagination.pageIndex(forItemAt: 0, pageSize: 10) == 0)
    }

    @Test func pageIndexBoundaryAtPageSize() {
        // Index 10 is the first item of the second page (zero-indexed: page 1).
        #expect(WorkoutListPagination.pageIndex(forItemAt: 10, pageSize: 10) == 1)
    }

    @Test func pageIndexLastItemOnFirstPage() {
        #expect(WorkoutListPagination.pageIndex(forItemAt: 9, pageSize: 10) == 0)
    }

    @Test func pageIndexDeepPage() {
        // Index 57, pageSize 10 → page 5 (items 50-59).
        #expect(WorkoutListPagination.pageIndex(forItemAt: 57, pageSize: 10) == 5)
    }

    @Test func pageIndexDefensiveNegative() {
        // Defensive: negative index floors to page 0.
        #expect(WorkoutListPagination.pageIndex(forItemAt: -3, pageSize: 10) == 0)
    }

    @Test func totalPagesEmpty() {
        // Empty state still renders as one page.
        #expect(WorkoutListPagination.totalPages(count: 0, pageSize: 10) == 1)
    }

    @Test func totalPagesExactMultiple() {
        #expect(WorkoutListPagination.totalPages(count: 20, pageSize: 10) == 2)
    }

    @Test func totalPagesRemainder() {
        #expect(WorkoutListPagination.totalPages(count: 23, pageSize: 10) == 3)
    }

    @Test func totalPagesSmallerThanPage() {
        #expect(WorkoutListPagination.totalPages(count: 3, pageSize: 10) == 1)
    }

    @Test func totalPagesSingleFullPage() {
        #expect(WorkoutListPagination.totalPages(count: 10, pageSize: 10) == 1)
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

// MARK: - Radial Dial Geometry Tests

struct RadialDialGeometryTests {

    /// Matches the feeling dial: 6 slots (unset + 1...5) at a 17° pitch.
    private let feelingSlots = 6
    private let radius: CGFloat = 260
    private let pitch: Double = 17

    // MARK: Slot ↔ value mapping

    @Test func slotIndexMapsNilToZero() {
        #expect(RadialDialGeometry.slotIndex(for: nil, lowerBound: 1) == 0)
    }

    @Test func slotIndexMapsLowerBoundToOne() {
        #expect(RadialDialGeometry.slotIndex(for: 1, lowerBound: 1) == 1)
    }

    @Test func valueAtSlotZeroIsNil() {
        #expect(RadialDialGeometry.value(atSlotIndex: 0, lowerBound: 1, itemCount: feelingSlots) == nil)
    }

    @Test func valueOutOfRangeSlotIsNil() {
        #expect(RadialDialGeometry.value(atSlotIndex: 6, lowerBound: 1, itemCount: feelingSlots) == nil)
        #expect(RadialDialGeometry.value(atSlotIndex: -1, lowerBound: 1, itemCount: feelingSlots) == nil)
    }

    @Test func valueRoundTripsThroughSlotIndexOnFeelingScale() {
        for value in 1...5 {
            let index = RadialDialGeometry.slotIndex(for: value, lowerBound: 1)
            #expect(RadialDialGeometry.value(atSlotIndex: index, lowerBound: 1, itemCount: feelingSlots) == value)
        }
    }

    @Test func valueRoundTripsThroughSlotIndexOnExertionScale() {
        for value in 1...10 {
            let index = RadialDialGeometry.slotIndex(for: value, lowerBound: 1)
            #expect(RadialDialGeometry.value(atSlotIndex: index, lowerBound: 1, itemCount: 11) == value)
        }
    }

    // MARK: Drag → position

    @Test func pointsPerItemScalesWithRadiusAndPitch() {
        let narrow = RadialDialGeometry.pointsPerItem(radius: radius, degreesPerItem: 13)
        let wide = RadialDialGeometry.pointsPerItem(radius: radius, degreesPerItem: 26)
        #expect(abs(Double(wide) - Double(narrow) * 2) < 0.0001)

        let bigger = RadialDialGeometry.pointsPerItem(radius: radius * 2, degreesPerItem: 13)
        #expect(abs(Double(bigger) - Double(narrow) * 2) < 0.0001)
    }

    @Test func oneArcLengthOfDragEqualsOneDetent() {
        let perItem = RadialDialGeometry.pointsPerItem(radius: radius, degreesPerItem: pitch)
        let result = RadialDialGeometry.position(
            basePosition: 2,
            translation: -perItem,
            radius: radius,
            degreesPerItem: pitch,
            itemCount: feelingSlots
        )
        #expect(abs(result - 3) < 0.000_000_001)
    }

    @Test func draggingLeftAdvancesPosition() {
        let result = RadialDialGeometry.position(
            basePosition: 2,
            translation: -20,
            radius: radius,
            degreesPerItem: pitch,
            itemCount: feelingSlots
        )
        #expect(result > 2)
    }

    @Test func draggingRightRetreatsPosition() {
        let result = RadialDialGeometry.position(
            basePosition: 3,
            translation: 20,
            radius: radius,
            degreesPerItem: pitch,
            itemCount: feelingSlots
        )
        #expect(result < 3)
    }

    @Test func positionIsExactInsideBounds() {
        let perItem = Double(RadialDialGeometry.pointsPerItem(radius: radius, degreesPerItem: pitch))
        let result = RadialDialGeometry.position(
            basePosition: 1,
            translation: CGFloat(-perItem * 1.5),
            radius: radius,
            degreesPerItem: pitch,
            itemCount: feelingSlots
        )
        #expect(abs(result - 2.5) < 0.000_000_001)
    }

    @Test func positionRubberBandsPastUpperBound() {
        let perItem = Double(RadialDialGeometry.pointsPerItem(radius: radius, degreesPerItem: pitch))
        // Raw position would be 8 on a dial whose last slot is 5.
        let result = RadialDialGeometry.position(
            basePosition: 5,
            translation: CGFloat(-perItem * 3),
            radius: radius,
            degreesPerItem: pitch,
            itemCount: feelingSlots
        )
        #expect(result > 5)
        #expect(result < 8)
    }

    @Test func positionRubberBandsPastLowerBound() {
        let perItem = Double(RadialDialGeometry.pointsPerItem(radius: radius, degreesPerItem: pitch))
        let result = RadialDialGeometry.position(
            basePosition: 0,
            translation: CGFloat(perItem * 3),
            radius: radius,
            degreesPerItem: pitch,
            itemCount: feelingSlots
        )
        #expect(result < 0)
        #expect(result > -3)
    }

    @Test func positionIsZeroForEmptyDial() {
        let result = RadialDialGeometry.position(
            basePosition: 3,
            translation: -50,
            radius: radius,
            degreesPerItem: pitch,
            itemCount: 0
        )
        #expect(result == 0)
    }

    @Test func positionHoldsBaseForDegeneratePitch() {
        let result = RadialDialGeometry.position(
            basePosition: 3,
            translation: -50,
            radius: radius,
            degreesPerItem: 0,
            itemCount: feelingSlots
        )
        #expect(result == 3)
    }

    // MARK: Snapping

    @Test func snappedIndexRoundsToNearest() {
        #expect(RadialDialGeometry.snappedIndex(position: 2.4, itemCount: feelingSlots) == 2)
        #expect(RadialDialGeometry.snappedIndex(position: 2.6, itemCount: feelingSlots) == 3)
    }

    @Test func snappedIndexClampsToBounds() {
        #expect(RadialDialGeometry.snappedIndex(position: -3, itemCount: feelingSlots) == 0)
        #expect(RadialDialGeometry.snappedIndex(position: 99, itemCount: feelingSlots) == feelingSlots - 1)
    }

    @Test func snappedIndexIsZeroForEmptyDial() {
        #expect(RadialDialGeometry.snappedIndex(position: 4, itemCount: 0) == 0)
    }

    // MARK: Placement

    @Test func angleDegreesIsZeroAtSelection() {
        #expect(RadialDialGeometry.angleDegrees(itemOffset: 0, degreesPerItem: pitch) == 0)
    }

    @Test func angleDegreesIsSymmetricAboutSelection() {
        let right = RadialDialGeometry.angleDegrees(itemOffset: 2, degreesPerItem: pitch)
        let left = RadialDialGeometry.angleDegrees(itemOffset: -2, degreesPerItem: pitch)
        #expect(right == -left)
        #expect(right > 0)
    }

    @Test func itemPointIsHorizontallyCenteredAtSelection() {
        let size = CGSize(width: 300, height: 104)
        let point = RadialDialGeometry.itemPoint(
            itemOffset: 0, degreesPerItem: pitch, radius: radius, size: size, topInset: 16
        )
        #expect(abs(point.x - 150) < 0.0001)
        #expect(abs(point.y - 16) < 0.0001)  // sits at the arc's apex
    }

    @Test func itemPointMovesRightForPositiveOffset() {
        let size = CGSize(width: 300, height: 104)
        let point = RadialDialGeometry.itemPoint(
            itemOffset: 1, degreesPerItem: pitch, radius: radius, size: size, topInset: 16
        )
        #expect(point.x > 150)
    }

    @Test func itemPointDropsBelowApexOffAxis() {
        let size = CGSize(width: 300, height: 104)
        let apex = RadialDialGeometry.itemPoint(
            itemOffset: 0, degreesPerItem: pitch, radius: radius, size: size, topInset: 16
        )
        let offAxis = RadialDialGeometry.itemPoint(
            itemOffset: 2, degreesPerItem: pitch, radius: radius, size: size, topInset: 16
        )
        #expect(offAxis.y > apex.y)
    }

    // MARK: Depth cues

    @Test func scaleIsMaximalAtSelection() {
        #expect(RadialDialGeometry.scale(itemOffset: 0) == 1.0)
        #expect(RadialDialGeometry.scale(itemOffset: 1) < 1.0)
    }

    @Test func scaleNeverDropsBelowFloor() {
        #expect(RadialDialGeometry.scale(itemOffset: 100, floor: 0.62) == 0.62)
        #expect(RadialDialGeometry.scale(itemOffset: -100, floor: 0.62) == 0.62)
    }

    @Test func opacityIsOneAtSelection() {
        #expect(RadialDialGeometry.opacity(itemOffset: 0, visibleSpan: 3.2) == 1.0)
    }

    @Test func opacityIsZeroBeyondVisibleSpan() {
        #expect(RadialDialGeometry.opacity(itemOffset: 3.2, visibleSpan: 3.2) == 0)
        #expect(RadialDialGeometry.opacity(itemOffset: -5, visibleSpan: 3.2) == 0)
    }

    @Test func opacityIsOpaqueForDegenerateSpan() {
        #expect(RadialDialGeometry.opacity(itemOffset: 4, visibleSpan: 0) == 1)
    }

    // MARK: Stepping

    @Test func steppedMovesOneDetent() {
        #expect(RadialDialGeometry.stepped(index: 2, by: 1, itemCount: feelingSlots) == 3)
        #expect(RadialDialGeometry.stepped(index: 2, by: -1, itemCount: feelingSlots) == 1)
    }

    @Test func steppedClampsAtBothEnds() {
        #expect(RadialDialGeometry.stepped(index: 0, by: -1, itemCount: feelingSlots) == 0)
        #expect(RadialDialGeometry.stepped(index: 5, by: 1, itemCount: feelingSlots) == 5)
    }

    @Test func steppedIsZeroForEmptyDial() {
        #expect(RadialDialGeometry.stepped(index: 0, by: 1, itemCount: 0) == 0)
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

// MARK: - Calendar Day Dot Tests

struct CalendarDayDotTests {

    /// Lightweight stand-in so the rule can be exercised without SwiftData.
    private struct Item: CalendarDisplayable {
        var displayDate: Date = Date()
        var type: ExerciseType = .run
        var countsTowardTraining: Bool = true
    }

    @Test func emptyDayHasNoDot() {
        #expect(CalendarDayDot.style(for: []) == .none)
    }

    @Test func trainingDayIsSolid() {
        let style = CalendarDayDot.style(for: [Item(type: .tempoRun)])
        #expect(style == .solid(.tempoRun))
    }

    @Test func nonTrainingDayIsHollow() {
        let style = CalendarDayDot.style(for: [Item(type: .walk, countsTowardTraining: false)])
        #expect(style == .hollow(.walk))
    }

    /// A day holding a real run alongside an opted-out walk is still a
    /// training day, whichever order they arrive in.
    @Test func mixedDayIsSolid() {
        let walk = Item(type: .walk, countsTowardTraining: false)
        let run = Item(type: .run)
        #expect(CalendarDayDot.style(for: [walk, run]) == .solid(.walk))
        #expect(CalendarDayDot.style(for: [run, walk]) == .solid(.run))
    }

    @Test func dotTakesColorFromFirstItem() {
        let style = CalendarDayDot.style(for: [Item(type: .swim), Item(type: .bike)])
        #expect(style == .solid(.swim))
    }

    @Test func allNonTrainingDayIsHollow() {
        let items = [
            Item(type: .walk, countsTowardTraining: false),
            Item(type: .hike, countsTowardTraining: false)
        ]
        #expect(CalendarDayDot.style(for: items) == .hollow(.walk))
    }

    /// Types that don't opt out default to counting, so conformances that
    /// never set the flag keep their solid dot.
    @Test func conformanceDefaultsToCountingAsTraining() {
        struct Bare: CalendarDisplayable {
            var displayDate: Date = Date()
            var type: ExerciseType = .run
        }
        #expect(CalendarDayDot.style(for: [Bare()]) == .solid(.run))
    }

    @Test func exerciseReportsItsMileageOptOut() {
        let counted = Exercise(
            name: "Run", type: .run, durationSeconds: 1800, distanceMiles: 3.0, date: Date()
        )
        let skipped = Exercise(
            name: "Walk", type: .walk, durationSeconds: 1800, distanceMiles: 1.0,
            date: Date(), countsTowardTraining: false
        )
        #expect(counted.countsTowardTraining)
        #expect(skipped.countsTowardTraining == false)
    }
}

// MARK: - Weekly Chart Series Tests

struct WeeklyChartSeriesTests {

    /// Builds points on consecutive Sundays so segmentation is driven purely
    /// by which values are present.
    private func makePoints(_ values: [Double?]) -> [WeeklyMetricPoint] {
        let base = Date(timeIntervalSince1970: 1_800_000_000)
        return values.enumerated().map { index, value in
            WeeklyMetricPoint(
                weekStart: base.addingTimeInterval(Double(index) * 604_800),
                value: value
            )
        }
    }

    @Test func emptyInputProducesNoSegments() {
        #expect(WeeklyChartSeries.segments([]).isEmpty)
    }

    @Test func allValuesPresentProducesSingleSegment() {
        let segments = WeeklyChartSeries.segments(makePoints([1, 2, 3, 4]))
        #expect(segments.count == 1)
        #expect(segments[0].points.count == 4)
        #expect(segments[0].isSingleton == false)
    }

    /// Mileage always yields non-nil values, so its rendering must be
    /// unaffected by segmentation.
    @Test func allZeroValuesStillProduceOneSegment() {
        let segments = WeeklyChartSeries.segments(makePoints([0, 0, 0]))
        #expect(segments.count == 1)
        #expect(segments[0].points.count == 3)
    }

    @Test func nilInMiddleSplitsIntoTwoSegments() {
        let segments = WeeklyChartSeries.segments(makePoints([1, 2, nil, 4, 5]))
        #expect(segments.count == 2)
        #expect(segments[0].points.count == 2)
        #expect(segments[1].points.count == 2)
    }

    @Test func leadingAndTrailingNilsAreDropped() {
        let segments = WeeklyChartSeries.segments(makePoints([nil, 1, 2, nil]))
        #expect(segments.count == 1)
        #expect(segments[0].points.count == 2)
        #expect(segments[0].points.map(\.value) == [1, 2])
    }

    @Test func isolatedValueBecomesSingletonSegment() {
        let segments = WeeklyChartSeries.segments(makePoints([nil, 3, nil]))
        #expect(segments.count == 1)
        #expect(segments[0].isSingleton)
        #expect(segments[0].points.first?.value == 3)
    }

    @Test func allNilProducesNoSegments() {
        #expect(WeeklyChartSeries.segments(makePoints([nil, nil, nil])).isEmpty)
    }

    @Test func consecutiveNilsDoNotProduceEmptySegments() {
        let segments = WeeklyChartSeries.segments(makePoints([1, nil, nil, 4]))
        #expect(segments.count == 2)
        #expect(segments.allSatisfy { !$0.points.isEmpty })
    }

    @Test func segmentIDsAreSequentialFromZero() {
        let segments = WeeklyChartSeries.segments(makePoints([1, nil, 3, nil, 5]))
        #expect(segments.map(\.id) == [0, 1, 2])
    }

    @Test func segmentsPreserveChronologicalOrder() {
        let points = makePoints([1, 2, nil, 4])
        let segments = WeeklyChartSeries.segments(points)
        #expect(segments[0].points.first?.weekStart == points[0].weekStart)
        #expect(segments[1].points.first?.weekStart == points[3].weekStart)
    }
}

// MARK: - WorkoutAggregations Tests

struct WorkoutAggregationsTests {

    /// Builds a deterministic date; hour defaults to midday so boundary
    /// tests that need a specific time-of-day can override it explicitly.
    private func makeDate(year: Int, month: Int, day: Int, hour: Int = 12, minute: Int = 0, second: Int = 0) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        components.second = second
        return Calendar.current.date(from: components)!
    }

    /// Constructs a completed `Exercise` (no ModelContext) for pure-logic
    /// aggregation tests. The placement date lives on the exercise; the
    /// recorded miles/feeling live in the nested workout.
    private func makeExercise(date: Date, miles: Double, feeling: Int? = nil, counts: Bool = true) -> Exercise {
        Exercise(
            name: "test",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: miles,
            date: date,
            countsTowardTraining: counts,
            workout: Workout(
                durationSeconds: 1800,
                distanceMiles: miles,
                feeling: feeling
            )
        )
    }

    // 2026-04-08 is a Wednesday; its week starts Sunday 2026-04-05.
    private var anchorWednesday: Date { makeDate(year: 2026, month: 4, day: 8) }

    @Test func weeklyMileageReturnsAllWeeksEvenWhenEmpty() {
        let points = WorkoutAggregations.weeklyMileage(
            exercises: [],
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(points.count == 4)
        #expect(points.allSatisfy { $0.value == 0 })
        // Chronological order: strictly increasing weekStart.
        let starts = points.map(\.weekStart)
        #expect(starts == starts.sorted())
    }

    @Test func weeklyMileageBucketsWorkoutsIntoCorrectWeek() {
        // Current week (Sun Apr 5 – Sat Apr 11): workout on Mon Apr 6 = 5.0 mi
        // Previous week (Mar 29 – Apr 4): workout on Sat Apr 4 = 3.0 mi
        let workouts = [
            makeExercise(date: makeDate(year: 2026, month: 4, day: 6), miles: 5.0),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 4), miles: 3.0)
        ]
        let points = WorkoutAggregations.weeklyMileage(
            exercises: workouts,
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(points.count == 4)
        #expect(points.last?.value == 5.0)
        #expect(points[points.count - 2].value == 3.0)
        #expect(points[0].value == 0)
        #expect(points[1].value == 0)
    }

    @Test func weeklyMileageSumsMultipleWorkoutsInSameWeek() {
        // Tue Apr 7 and Thu Apr 9 both in the week containing the Wednesday anchor.
        let workouts = [
            makeExercise(date: makeDate(year: 2026, month: 4, day: 7), miles: 4.0),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 9), miles: 6.5)
        ]
        let points = WorkoutAggregations.weeklyMileage(
            exercises: workouts,
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(points.last?.value == 10.5)
    }

    @Test func weeklyMileageIgnoresWorkoutsOutsideWindow() {
        // January workout should not land in April's 4-week window.
        let workouts = [
            makeExercise(date: makeDate(year: 2026, month: 1, day: 15), miles: 99.0)
        ]
        let points = WorkoutAggregations.weeklyMileage(
            exercises: workouts,
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(points.allSatisfy { $0.value == 0 })
    }

    @Test func weeklyMileageSumsOptedOutExercisesItIsGiven() {
        // The All scope hands over a 5-mile run and a 2-mile walk (opted
        // out) — both add up.
        let workouts = [
            makeExercise(date: makeDate(year: 2026, month: 4, day: 6), miles: 5.0),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 7), miles: 2.0, counts: false)
        ]
        let points = WorkoutAggregations.weeklyMileage(
            exercises: workouts,
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(points.last?.value == 7.0)
    }

    @Test func weeklyMileageUnderTheTrainingScopeExcludesOptedOut() {
        let workouts = [
            makeExercise(date: makeDate(year: 2026, month: 4, day: 6), miles: 5.0),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 7), miles: 2.0, counts: false)
        ]
        let points = WorkoutAggregations.weeklyMileage(
            exercises: TrainingScope.training.filter(workouts),
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(points.last?.value == 5.0)
    }

    @Test func weeklyMileageWeekWithOnlyOptedOutIsZeroUnderTraining() {
        let workouts = [
            makeExercise(date: makeDate(year: 2026, month: 4, day: 7), miles: 2.0, counts: false)
        ]
        let points = WorkoutAggregations.weeklyMileage(
            exercises: TrainingScope.training.filter(workouts),
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(points.allSatisfy { $0.value == 0 })
    }

    @Test func weeklyAverageFeelingIncludesOptedOutExercises() {
        // Opting out of mileage only affects distance totals; feelings
        // still contribute to the weekly average.
        let workouts = [
            makeExercise(date: makeDate(year: 2026, month: 4, day: 6), miles: 3.0, feeling: 3),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 7), miles: 2.0, feeling: 4, counts: false)
        ]
        let points = WorkoutAggregations.weeklyAverageFeeling(
            exercises: workouts,
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(points.last?.value == 3.5)
    }

    @Test func weeklyAverageFeelingExcludesUnratedWorkouts() {
        // Three workouts in the current week rated 3, 4, unrated → avg = 3.5.
        let workouts = [
            makeExercise(date: makeDate(year: 2026, month: 4, day: 6), miles: 3.0, feeling: 3),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 7), miles: 3.0, feeling: 4),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 8), miles: 3.0, feeling: nil)
        ]
        let points = WorkoutAggregations.weeklyAverageFeeling(
            exercises: workouts,
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(points.last?.value == 3.5)
    }

    @Test func weeklyAverageFeelingEmptyWeekIsNil() {
        let points = WorkoutAggregations.weeklyAverageFeeling(
            exercises: [],
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(points.count == 4)
        #expect(points.allSatisfy { $0.value == nil })
    }

    @Test func weeklyAverageFeelingWeekWithOnlyUnratedIsNil() {
        // Two workouts in the current week, both unrated — must not NaN or
        // collapse to a false zero.
        let workouts = [
            makeExercise(date: makeDate(year: 2026, month: 4, day: 7), miles: 3.0, feeling: nil),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 8), miles: 3.0, feeling: nil)
        ]
        let points = WorkoutAggregations.weeklyAverageFeeling(
            exercises: workouts,
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(points.last?.value == nil)
    }

    /// Mileage keeps its zero semantics — an empty week genuinely *is* zero
    /// miles, so the mileage line must not gain gaps.
    @Test func weeklyMileageEmptyWeekIsStillZeroNotNil() {
        let points = WorkoutAggregations.weeklyMileage(
            exercises: [],
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(points.count == 4)
        #expect(points.allSatisfy { $0.value == 0 })
    }

    /// Only the feeling drives this projection: a week whose workouts have an
    /// exertion but no feeling is still a gap.
    @Test func weeklyAverageFeelingIgnoresPerceivedExertion() {
        let exercise = Exercise(
            name: "rated effort only",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: makeDate(year: 2026, month: 4, day: 7),
            workout: Workout(
                durationSeconds: 1800,
                distanceMiles: 3.0,
                feeling: nil,
                perceivedExertion: 9
            )
        )
        let points = WorkoutAggregations.weeklyAverageFeeling(
            exercises: [exercise],
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(points.last?.value == nil)
    }

    /// The gap in the middle of a window must survive into the chart's
    /// segmentation as an actual break.
    @Test func weeklyAverageFeelingGapSplitsChartSegments() {
        let workouts = [
            makeExercise(date: makeDate(year: 2026, month: 3, day: 23), miles: 3.0, feeling: 4),
            // Nothing rated the following week.
            makeExercise(date: makeDate(year: 2026, month: 4, day: 6), miles: 3.0, feeling: 2)
        ]
        let points = WorkoutAggregations.weeklyAverageFeeling(
            exercises: workouts,
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(WeeklyChartSeries.segments(points).count == 2)
    }

    @Test func currentWeekMileageSumsWorkoutsInAnchorWeek() {
        // Mon + Tue + Wed of the current week plus a workout on prior Sat (must be excluded).
        let workouts = [
            makeExercise(date: makeDate(year: 2026, month: 4, day: 6), miles: 2.0),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 7), miles: 3.0),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 8), miles: 4.0),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 4), miles: 99.0) // previous Saturday
        ]
        let total = WorkoutAggregations.currentWeekMileage(
            exercises: workouts,
            anchor: anchorWednesday
        )
        #expect(total == 9.0)
    }

    @Test func currentWeekMileageCountsWhatTheScopeGives() {
        let workouts = [
            makeExercise(date: makeDate(year: 2026, month: 4, day: 6), miles: 4.0),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 7), miles: 2.5, counts: false)
        ]
        #expect(WorkoutAggregations.currentWeekMileage(exercises: workouts, anchor: anchorWednesday) == 6.5)
        #expect(WorkoutAggregations.currentWeekMileage(
            exercises: TrainingScope.training.filter(workouts),
            anchor: anchorWednesday
        ) == 4.0)
    }

    @Test func currentWeekMileageBoundarySundayStart() {
        // Anchor Sunday at 00:00:00, workout at same instant — must count.
        let sunday = makeDate(year: 2026, month: 4, day: 5, hour: 0, minute: 0, second: 0)
        let workouts = [makeExercise(date: sunday, miles: 5.0)]
        let total = WorkoutAggregations.currentWeekMileage(
            exercises: workouts,
            anchor: sunday
        )
        #expect(total == 5.0)
    }

    @Test func currentWeekMileageBoundarySaturdayEnd() {
        // Saturday 23:59:59 workout is in the same week; Sun 00:00 of next week is not.
        let saturdayNight = makeDate(year: 2026, month: 4, day: 11, hour: 23, minute: 59, second: 59)
        let nextSundayStart = makeDate(year: 2026, month: 4, day: 12, hour: 0, minute: 0, second: 0)
        let workouts = [
            makeExercise(date: saturdayNight, miles: 5.0),
            makeExercise(date: nextSundayStart, miles: 99.0)
        ]
        let total = WorkoutAggregations.currentWeekMileage(
            exercises: workouts,
            anchor: saturdayNight
        )
        #expect(total == 5.0)
    }

    @Test func currentWeekAverageFeelingReturnsNilWhenNoRated() {
        let workouts = [
            makeExercise(date: makeDate(year: 2026, month: 4, day: 7), miles: 3.0, feeling: nil),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 8), miles: 3.0, feeling: nil)
        ]
        let avg = WorkoutAggregations.currentWeekAverageFeeling(
            exercises: workouts,
            anchor: anchorWednesday
        )
        #expect(avg == nil)
    }

    @Test func currentWeekAverageFeelingAveragesOnlyRated() {
        // 3, 4, unrated → 3.5, not 2.33.
        let workouts = [
            makeExercise(date: makeDate(year: 2026, month: 4, day: 6), miles: 3.0, feeling: 3),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 7), miles: 3.0, feeling: 4),
            makeExercise(date: makeDate(year: 2026, month: 4, day: 8), miles: 3.0, feeling: nil)
        ]
        let avg = WorkoutAggregations.currentWeekAverageFeeling(
            exercises: workouts,
            anchor: anchorWednesday
        )
        #expect(avg == 3.5)
    }

    @Test func weeklyBucketsOrderingIsChronological() {
        let buckets = WorkoutAggregations.weeklyBuckets(
            exercises: [],
            weekCount: 6,
            anchor: anchorWednesday
        )
        #expect(buckets.count == 6)
        let starts = buckets.map(\.weekStart)
        for i in 1..<starts.count {
            #expect(starts[i] > starts[i - 1])
        }
    }

    // MARK: Configurable week start (firstWeekday)

    @Test func weeklyMileageMondayStartPutsSundayInPreviousWeek() {
        // Sunday Apr 5 belongs to the Monday-start week of Mar 30, i.e. the
        // bucket BEFORE the anchor's (Mon Apr 6 – Sun Apr 12) tail week.
        let workouts = [makeExercise(date: makeDate(year: 2026, month: 4, day: 5), miles: 5.0)]
        let points = WorkoutAggregations.weeklyMileage(
            exercises: workouts,
            weekCount: 4,
            anchor: anchorWednesday,
            firstWeekday: 2
        )
        #expect(points.last?.value == 0)
        #expect(points[points.count - 2].value == 5.0)
    }

    @Test func weeklyMileageMondayStartTailBucketStartsMonday() {
        let points = WorkoutAggregations.weeklyMileage(
            exercises: [],
            weekCount: 4,
            anchor: anchorWednesday,
            firstWeekday: 2
        )
        #expect(points.last?.weekStart == makeDate(year: 2026, month: 4, day: 6, hour: 0))
    }

    @Test func weeklyMileageDefaultRemainsSundayStart() {
        let points = WorkoutAggregations.weeklyMileage(
            exercises: [],
            weekCount: 4,
            anchor: anchorWednesday
        )
        #expect(points.last?.weekStart == makeDate(year: 2026, month: 4, day: 5, hour: 0))
    }

    @Test func currentWeekMileageMondayStartExcludesSunday() {
        // Sunday Apr 5 counts toward the anchor week with the default Sunday
        // start, but toward the previous week with a Monday start.
        let workouts = [makeExercise(date: makeDate(year: 2026, month: 4, day: 5), miles: 5.0)]
        let sundayStart = WorkoutAggregations.currentWeekMileage(
            exercises: workouts,
            anchor: anchorWednesday
        )
        #expect(sundayStart == 5.0)
        let mondayStart = WorkoutAggregations.currentWeekMileage(
            exercises: workouts,
            anchor: anchorWednesday,
            firstWeekday: 2
        )
        #expect(mondayStart == 0)
    }

    @Test func currentWeekAverageFeelingMondayStartExcludesSunday() {
        let workouts = [makeExercise(date: makeDate(year: 2026, month: 4, day: 5), miles: 5.0, feeling: 4)]
        let sundayStart = WorkoutAggregations.currentWeekAverageFeeling(
            exercises: workouts,
            anchor: anchorWednesday
        )
        #expect(sundayStart == 4.0)
        let mondayStart = WorkoutAggregations.currentWeekAverageFeeling(
            exercises: workouts,
            anchor: anchorWednesday,
            firstWeekday: 2
        )
        #expect(mondayStart == nil)
    }

    @Test func weeklyAverageFeelingHonorsFirstWeekday() {
        // Sunday-rated workout lands in the previous Monday-start bucket.
        let workouts = [makeExercise(date: makeDate(year: 2026, month: 4, day: 5), miles: 5.0, feeling: 3)]
        let points = WorkoutAggregations.weeklyAverageFeeling(
            exercises: workouts,
            weekCount: 4,
            anchor: anchorWednesday,
            firstWeekday: 2
        )
        #expect(points.last?.value == nil)
        #expect(points[points.count - 2].value == 3.0)
    }
}

// MARK: - CalendarDisplayable Tests

struct CalendarDisplayableTests {

    @Test func exerciseDisplayDateIsDate() {
        let date = Date()
        let exercise = Exercise(
            name: "Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: date
        )
        #expect(exercise.displayDate == exercise.date)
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

// MARK: - Exercise Reschedule Tests

struct ExerciseRescheduleTests {

    private func makeContext() throws -> ModelContext {
        let container = ModelContainerFactory.makePreviewContainer()
        return ModelContext(container)
    }

    @Test func rescheduleUpdatesExerciseDate() throws {
        // With the merged model the recorded data is inline, so rescheduling
        // is just a write to the exercise's single `date`.
        let context = try makeContext()
        let weekStart = Date().startOfWeek
        let exercise = Exercise(
            name: "Easy Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: weekStart,
            workout: Workout(durationSeconds: 1800, distanceMiles: 3.0, perceivedExertion: 6)
        )
        context.insert(exercise)
        try context.save()

        let wednesday = Calendar.current.date(byAdding: .day, value: 2, to: weekStart)!.startOfDay
        exercise.date = wednesday
        try context.save()

        #expect(exercise.date == wednesday)
        // The recorded workout rides along on the exercise — its single date
        // moved with it.
        #expect(exercise.workout != nil)
    }

    @Test func rescheduleKeepsSeriesMembership() throws {
        // Dragging a series member to another day moves its date but leaves
        // it in the series — date-keyed scopes handle the new position.
        let context = try makeContext()
        let weekStart = Date().startOfWeek
        let seriesID = UUID()
        let exercise = Exercise(
            name: "Series Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: weekStart,
            seriesID: seriesID
        )
        context.insert(exercise)
        try context.save()

        let thursday = Calendar.current.date(byAdding: .day, value: 3, to: weekStart)!.startOfDay
        exercise.date = thursday
        try context.save()

        #expect(exercise.date == thursday)
        #expect(exercise.seriesID == seriesID)
    }
}

// MARK: - Exercise Cascade Delete Tests

struct ExerciseCascadeDeleteTests {

    private func makeContext() throws -> ModelContext {
        let container = ModelContainerFactory.makePreviewContainer()
        return ModelContext(container)
    }

    @Test func deleteCompletedExerciseRemovesItAndItsInlineWorkout() throws {
        // The recorded workout is inline on the exercise (no second table), so
        // deleting the exercise removes its recorded data in one step.
        let context = try makeContext()
        let exercise = Exercise(
            name: "Tempo Run",
            type: .tempoRun,
            durationSeconds: 2400,
            distanceMiles: 5.0,
            date: Date(),
            workout: Workout(durationSeconds: 2400, distanceMiles: 5.0, perceivedExertion: 7)
        )
        context.insert(exercise)
        try context.save()

        #expect(exercise.isCompleted)

        context.delete(exercise)
        try context.save()

        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        #expect(exercises.isEmpty)
    }

    @Test func deletePlannedOnlyExercise() throws {
        let context = try makeContext()
        let exercise = Exercise(
            name: "Easy Run",
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date()
        )
        context.insert(exercise)
        try context.save()

        #expect(exercise.workout == nil)

        context.delete(exercise)
        try context.save()

        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        #expect(exercises.isEmpty)
    }

    @Test func clearingWorkoutRevertsToPlannedOnly() throws {
        // Equivalent of "un-recording" — drop the inline workout while keeping
        // the planned exercise.
        let context = try makeContext()
        let exercise = Exercise(
            name: "Long Run",
            type: .longRun,
            durationSeconds: 3600,
            distanceMiles: 8.0,
            date: Date(),
            workout: Workout(durationSeconds: 3600, distanceMiles: 8.0, perceivedExertion: 8)
        )
        context.insert(exercise)
        try context.save()
        #expect(exercise.isCompleted)

        exercise.workout = nil
        try context.save()

        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        #expect(exercises.count == 1, "Exercise itself is preserved")
        #expect(exercises.first?.isCompleted == false, "Recorded workout cleared")
    }

}

// MARK: - WorkoutCSV.rows Tests

struct WorkoutCSVRowsTests {

    /// Builds a completed `Exercise` whose recorded metrics mirror the
    /// supplied values, so the row-matrix assertions hold.
    private func makeExercise(
        name: String = "Easy Run",
        type: ExerciseType = .easyRun,
        durationSeconds: Int = 1800,
        distanceMiles: Double = 3.0,
        notes: String = "",
        feeling: Int? = 4,
        perceivedExertion: Int? = 7,
        date: Date = Date(timeIntervalSince1970: 1_700_000_000)
    ) -> Exercise {
        Exercise(
            name: name,
            type: type,
            durationSeconds: durationSeconds,
            distanceMiles: distanceMiles,
            notes: notes,
            date: date,
            workout: Workout(
                durationSeconds: durationSeconds,
                distanceMiles: distanceMiles,
                notes: notes,
                feeling: feeling,
                perceivedExertion: perceivedExertion
            )
        )
    }

    @Test func emptyListProducesHeaderOnly() {
        let rows = WorkoutCSV.rows(exercises: [], unit: .miles)
        #expect(rows.count == 1)
        #expect(rows[0] == WorkoutCSV.headerColumns)
    }

    @Test func headerColumnsMatchCSVHeaderString() {
        let joined = WorkoutCSV.headerColumns.joined(separator: ",")
        #expect(joined == WorkoutCSV.header)
    }

    @Test func singleWorkoutProducesHeaderPlusOneRow() {
        let exercise = makeExercise(distanceMiles: 3.0)
        let rows = WorkoutCSV.rows(exercises: [exercise], unit: .miles)
        #expect(rows.count == 2)
        #expect(rows[0] == WorkoutCSV.headerColumns)
        // date, name, type, duration, distance, notes, feeling,
        // perceived_exertion, counts_toward_training, key_workout, source, id
        #expect(rows[1].count == 12)
        #expect(rows[1][10] == WorkoutSource.manual.rawValue)
        #expect(rows[1][11] == exercise.id.uuidString)
        #expect(rows[1][8] == "true")
        #expect(rows[1][9] == "false")
        #expect(rows[1][1] == "Easy Run")
        #expect(rows[1][2] == ExerciseType.easyRun.rawValue)
        #expect(rows[1][4] == "3.00")
        #expect(rows[1][6] == "4")
        #expect(rows[1][7] == "7")
    }

    @Test func headerEndsWithRatingsThenFlagsThenProvenance() {
        #expect(WorkoutCSV.headerColumns.suffix(6) == [
            "feeling", "perceived_exertion", "counts_toward_training", "key_workout", "source", "id"
        ])
    }

    @Test func unratedWorkoutEmitsBlankRatingColumns() {
        let exercise = makeExercise(feeling: nil, perceivedExertion: nil)
        let rows = WorkoutCSV.rows(exercises: [exercise], unit: .miles)
        #expect(rows[1][6] == "")
        #expect(rows[1][7] == "")
    }

    @Test func distanceConvertedToKilometersWhenRequested() {
        let exercise = makeExercise(distanceMiles: 1.0)
        let rowsMiles = WorkoutCSV.rows(exercises: [exercise], unit: .miles)
        let rowsKm = WorkoutCSV.rows(exercises: [exercise], unit: .kilometers)
        #expect(rowsMiles[1][4] == "1.00")
        #expect(rowsKm[1][4] == "1.61")
    }

    @Test func plannedOnlyExercisesAreOmittedFromRows() {
        let completed = makeExercise(name: "Done")
        let planned = Exercise(
            name: "Planned", type: .run, durationSeconds: 1800,
            distanceMiles: 3.0, date: Date(timeIntervalSince1970: 1_700_000_000)
        )
        let rows = WorkoutCSV.rows(exercises: [completed, planned], unit: .miles)
        // Header + one completed row only.
        #expect(rows.count == 2)
        #expect(rows[1][1] == "Done")
    }

    @Test func sortedOldestFirstRegardlessOfInputOrder() {
        let cal = Calendar(identifier: .gregorian)
        let day1 = cal.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        let day2 = cal.date(from: DateComponents(year: 2026, month: 1, day: 2))!
        let day3 = cal.date(from: DateComponents(year: 2026, month: 1, day: 3))!
        let e1 = makeExercise(name: "first", date: day1)
        let e2 = makeExercise(name: "second", date: day2)
        let e3 = makeExercise(name: "third", date: day3)
        let rows = WorkoutCSV.rows(exercises: [e3, e1, e2], unit: .miles)
        #expect(rows[1][1] == "first")
        #expect(rows[2][1] == "second")
        #expect(rows[3][1] == "third")
    }

    @Test func notesAndCommasNotEscapedInRowsOutput() {
        // Sheets API takes raw strings — escaping is only for CSV. The
        // `rows` matrix must preserve original commas, quotes, newlines.
        let exercise = makeExercise(notes: "felt great, legs heavy\n\"interval 4\"")
        let rows = WorkoutCSV.rows(exercises: [exercise], unit: .miles)
        #expect(rows[1][5] == "felt great, legs heavy\n\"interval 4\"")
    }

    @Test func encodeStringStillProducesEscapedCSV() {
        // Refactor regression check: the CSV consumer still gets quoted
        // commas/quotes via `escape`, even though `rows` is now the
        // shared underlying producer.
        let exercise = makeExercise(notes: "comma, here")
        let csv = WorkoutCSV.encode(exercises: [exercise], unit: .miles)
        #expect(csv.contains("\"comma, here\""))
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

// MARK: - AppConfiguration Sheets Sync Defaults

struct AppConfigurationSheetsSyncDefaultsTests {

    @Test func defaultsHaveSyncDisabledAndEmptyID() {
        let config = AppConfiguration()
        #expect(config.googleSheetsSyncEnabled == false)
        #expect(config.googleSheetsSpreadsheetID == "")
    }

    @Test func explicitInitPreservesValues() {
        let config = AppConfiguration(
            useMetricUnits: true,
            googleSheetsSyncEnabled: true,
            googleSheetsSpreadsheetID: "abc-123"
        )
        #expect(config.useMetricUnits == true)
        #expect(config.googleSheetsSyncEnabled == true)
        #expect(config.googleSheetsSpreadsheetID == "abc-123")
    }
}

// MARK: - LiftMeasurement Tests

struct LiftMeasurementTests {

    @Test func hasAllFiveMeasurementsWithStableRawValues() {
        #expect(LiftMeasurement.allCases.map(\.rawValue) == ["max", "average", "firstSet", "lastSet", "min"])
    }

    @Test func labelsAreNeutralAcrossWeightAndReps() {
        for measurement in LiftMeasurement.allCases {
            #expect(!measurement.shortLabel.isEmpty)
            #expect(!measurement.displayName.lowercased().contains("weight"))
        }
        #expect(LiftMeasurement.average.shortLabel == "Avg")
        #expect(LiftMeasurement.firstSet.displayName == "First Set")
    }

    @Test func codableRoundTrip() throws {
        for measurement in LiftMeasurement.allCases {
            let data = try JSONEncoder().encode(measurement)
            #expect(try JSONDecoder().decode(LiftMeasurement.self, from: data) == measurement)
        }
    }
}

// MARK: - LiftMetric Tests

struct LiftMetricTests {

    @Test func hasFourMetricsWithStableRawValues() {
        #expect(LiftMetric.allCases.map(\.rawValue) == ["weight", "reps", "time", "distance"])
    }

    @Test func onlyWeightAndRepsUseAMeasurement() {
        #expect(LiftMetric.weight.usesMeasurement)
        #expect(LiftMetric.reps.usesMeasurement)
        #expect(!LiftMetric.time.usesMeasurement)
        #expect(!LiftMetric.distance.usesMeasurement)
    }

    @Test func unitLabelsFollowTheUnitPreference() {
        #expect(LiftMetric.weight.unitLabel(metric: false) == "lb")
        #expect(LiftMetric.weight.unitLabel(metric: true) == "kg")
        #expect(LiftMetric.reps.unitLabel(metric: true) == "reps")
        #expect(LiftMetric.time.unitLabel(metric: false) == "")
        #expect(LiftMetric.distance.unitLabel(metric: false) == "yd")
        #expect(LiftMetric.distance.unitLabel(metric: true) == "m")
    }

    @Test func displayAndStoredValuesRoundTrip() {
        for metric in LiftMetric.allCases {
            for useMetric in [false, true] {
                let stored = metric.storedValue(fromDisplay: 40, metric: useMetric)
                let display = metric.displayValue(fromStored: stored, metric: useMetric)
                #expect(abs(display - 40) < 0.0001, "\(metric) metric=\(useMetric)")
            }
        }
    }

    @Test func distanceIsStoredInMiles() {
        #expect(LiftMetric.distance.storedValue(fromDisplay: 1760, metric: false) == 1)
        #expect(abs(LiftMetric.distance.storedValue(fromDisplay: 1609.344, metric: true) - 1) < 0.0001)
    }

    @Test func weightIsStoredInPounds() {
        #expect(LiftMetric.weight.storedValue(fromDisplay: 185, metric: false) == 185)
        #expect(abs(LiftMetric.weight.storedValue(fromDisplay: 100, metric: true) - 220.462) < 0.001)
    }

    @Test func nilValueFormatsAsDone() {
        for metric in LiftMetric.allCases {
            #expect(metric.formatted(nil, metric: false) == "Done")
        }
    }

    @Test func formatsEachMetric() {
        #expect(LiftMetric.weight.formatted(185, metric: false) == "185 lb")
        #expect(LiftMetric.reps.formatted(12, metric: false) == "12 reps")
        #expect(LiftMetric.reps.formatted(1, metric: false) == "1 rep")
        #expect(LiftMetric.time.formatted(90, metric: false) == "1:30")
        #expect(LiftMetric.distance.formatted(40 / 1760, metric: false) == "40 yd")
        #expect(LiftMetric.distance.formatted(20 / 1609.344, metric: true) == "20 m")
    }

    @Test func clockFormattingEdgeCases() {
        #expect(LiftMetric.formattedClock(seconds: 0) == "0:00")
        #expect(LiftMetric.formattedClock(seconds: 5) == "0:05")
        #expect(LiftMetric.formattedClock(seconds: 59) == "0:59")
        #expect(LiftMetric.formattedClock(seconds: 60) == "1:00")
        #expect(LiftMetric.formattedClock(seconds: 3600) == "1:00:00")
        #expect(LiftMetric.formattedClock(seconds: 3725) == "1:02:05")
        #expect(LiftMetric.formattedClock(seconds: -3) == "0:00")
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

// MARK: - MuscleGroup Tests

struct MuscleGroupTests {

    @Test func codableRoundTrip() throws {
        for group in MuscleGroup.allCases {
            let data = try JSONEncoder().encode(group)
            let decoded = try JSONDecoder().decode(MuscleGroup.self, from: data)
            #expect(decoded == group)
        }
    }

    @Test func unknownRawValueDecodesAsOther() throws {
        let data = Data("\"Neck\"".utf8)
        let decoded = try JSONDecoder().decode(MuscleGroup.self, from: data)
        #expect(decoded == .other)
    }
}

// MARK: - StrengthRecord Tests

struct StrengthRecordTests {

    @Test func defaultValues() {
        let record = StrengthRecord(liftKey: "back-squat")
        #expect(record.liftKey == "back-squat")
        #expect(record.slotID == nil)
        #expect(record.value == nil)
        #expect(record.metric == .weight)
        #expect(record.measurement == nil)
        #expect(record.notes == "")
    }

    @Test func explicitInitPreservesValues() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let slot = UUID()
        let record = StrengthRecord(
            liftKey: "push-up", slotID: slot, date: date, value: 20,
            metric: .reps, measurement: .lastSet, notes: "slow eccentric"
        )
        #expect(record.slotID == slot)
        #expect(record.date == date)
        #expect(record.value == 20)
        #expect(record.metric == .reps)
        #expect(record.measurement == .lastSet)
        #expect(record.notes == "slow eccentric")
    }

    @Test func timeAndDistanceDropTheMeasurement() {
        #expect(StrengthRecord(liftKey: "plank", value: 60, metric: .time, measurement: .max).measurement == nil)
        #expect(StrengthRecord(liftKey: "sled-push", value: 0.01, metric: .distance, measurement: .max).measurement == nil)
    }

    @Test func summaryIncludesTheMeasurementOnlyWithAValue() {
        #expect(StrengthRecord(liftKey: "k", value: 185, metric: .weight, measurement: .max)
            .summary(useMetricUnits: false) == "185 lb · Max")
        #expect(StrengthRecord(liftKey: "k", value: 90, metric: .time).summary(useMetricUnits: false) == "1:30")
        #expect(StrengthRecord(liftKey: "k", metric: .weight, measurement: .max)
            .summary(useMetricUnits: false) == "Done")
    }

    @Test func persistsInModelContainer() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let slot = UUID()
        context.insert(StrengthRecord(liftKey: "barbell-row", slotID: slot, value: 185, metric: .weight, measurement: .average))
        context.insert(StrengthRecord(liftKey: "plank", metric: .time))
        try context.save()

        let fetched = try ModelContext(container).fetch(FetchDescriptor<StrengthRecord>())
        let row = try #require(fetched.first { $0.liftKey == "barbell-row" })
        #expect(row.slotID == slot)
        #expect(row.value == 185)
        #expect(row.measurement == .average)
        let done = try #require(fetched.first { $0.liftKey == "plank" })
        #expect(done.value == nil, "a done record persists with no value, never 0")
        #expect(done.metric == .time)
    }
}

// MARK: - StrengthLift Tests

struct StrengthLiftTests {

    @Test func defaultValues() {
        let lift = StrengthLift(liftKey: "name:l-sit", name: "L-Sit")
        #expect(lift.libraryExerciseID == nil)
        #expect(lift.muscleGroup == .other)
        #expect(lift.primaryMetric == .weight)
    }

    @Test func explicitInitAndPersistence() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        context.insert(StrengthLift(
            liftKey: "plank", name: "Plank", libraryExerciseID: "plank",
            muscleGroup: .core, primaryMetric: .time
        ))
        try context.save()
        let lift = try #require(try ModelContext(container).fetch(FetchDescriptor<StrengthLift>()).first)
        #expect(lift.liftKey == "plank")
        #expect(lift.name == "Plank")
        #expect(lift.libraryExerciseID == "plank")
        #expect(lift.muscleGroup == .core)
        #expect(lift.primaryMetric == .time)
    }
}

// MARK: - Lift Default Measurement Tests

struct LiftDefaultMeasurementTests {

    @Test func averageIsTheStartingMeasurement() {
        #expect(LiftMeasurement.starting == .average)
        #expect(StrengthRecordDraft(metric: .weight).measurement == .average)
    }

    @Test func defaultIsNilUntilRememberedAndPersists() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let lift = StrengthLift(liftKey: "k", name: "Bench")
        #expect(lift.defaultMeasurement == nil)
        lift.defaultMeasurement = .lastSet
        context.insert(lift)
        try context.save()
        let fetched = try #require(try ModelContext(container).fetch(FetchDescriptor<StrengthLift>()).first)
        #expect(fetched.defaultMeasurement == .lastSet)
    }

    @Test func savingAValuedRecordRemembersItsMeasurement() {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let lift = StrengthLift(liftKey: "k", name: "Bench")
        context.insert(lift)
        StrengthLiftRegistry.rememberDefaults(
            after: StrengthRecord(liftKey: "k", value: 185, metric: .weight, measurement: .firstSet), in: context
        )
        #expect(lift.defaultMeasurement == .firstSet)
    }

    @Test func doneAndTimeRecordsLeaveTheDefaultAlone() {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let lift = StrengthLift(liftKey: "k", name: "Bench")
        lift.defaultMeasurement = .max
        context.insert(lift)
        StrengthLiftRegistry.rememberDefaults(
            after: StrengthRecord(liftKey: "k", metric: .weight, measurement: .min), in: context
        )
        StrengthLiftRegistry.rememberDefaults(
            after: StrengthRecord(liftKey: "k", value: 60, metric: .time), in: context
        )
        #expect(lift.defaultMeasurement == .max)
    }

    @Test func recordsForAnotherLiftDontTouchThisOne() {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let lift = StrengthLift(liftKey: "k", name: "Bench")
        context.insert(lift)
        StrengthLiftRegistry.rememberDefaults(
            after: StrengthRecord(liftKey: "other", value: 5, metric: .reps, measurement: .max), in: context
        )
        #expect(lift.defaultMeasurement == nil)
    }
}

// MARK: - StrengthPrefill Tests

struct StrengthPrefillTests {

    private func record(_ value: Double?, _ metric: LiftMetric = .weight, _ measurement: LiftMeasurement? = .average, day: Double) -> StrengthRecord {
        StrengthRecord(liftKey: "k", date: Date(timeIntervalSince1970: day * 86_400), value: value, metric: metric, measurement: measurement)
    }

    @Test func noHistoryStartsOnAverageAndBlank() {
        #expect(StrengthPrefill.make(metric: .weight, lift: nil, records: []) == .empty)
        #expect(StrengthPrefill.empty.measurement == .average)
    }

    @Test func liftDefaultWinsOverTheLatestRecord() {
        let lift = StrengthLift(liftKey: "k", name: "Bench")
        lift.defaultMeasurement = .max
        let prefill = StrengthPrefill.make(metric: .weight, lift: lift, records: [
            record(185, .weight, .max, day: 1),
            record(155, .weight, .average, day: 2),
        ])
        #expect(prefill.measurement == .max)
        #expect(prefill.value == 185, "value matches the chosen measurement")
    }

    @Test func withoutADefaultTheLatestRecordsMeasurementIsUsed() {
        let prefill = StrengthPrefill.make(metric: .weight, lift: nil, records: [
            record(185, .weight, .max, day: 1),
            record(160, .weight, .lastSet, day: 3),
        ])
        #expect(prefill.measurement == .lastSet)
        #expect(prefill.value == 160)
    }

    @Test func fallsBackToTheLatestValueWhenNoneMatchesTheMeasurement() {
        let lift = StrengthLift(liftKey: "k", name: "Bench")
        lift.defaultMeasurement = .min
        let prefill = StrengthPrefill.make(metric: .weight, lift: lift, records: [
            record(185, .weight, .max, day: 1),
            record(175, .weight, .average, day: 2),
        ])
        #expect(prefill.value == 175)
    }

    @Test func doneRecordsAndOtherMetricsNeverPrefill() {
        let prefill = StrengthPrefill.make(metric: .reps, lift: nil, records: [
            record(12, .reps, .average, day: 1),
            record(nil, .reps, nil, day: 3),
            record(200, .weight, .average, day: 4),
        ])
        #expect(prefill.value == 12)
    }

    @Test func timeUsesTheLatestValueRegardlessOfMeasurement() {
        let prefill = StrengthPrefill.make(metric: .time, lift: nil, records: [
            record(60, .time, nil, day: 1),
            record(75, .time, nil, day: 2),
        ])
        #expect(prefill.value == 75)
    }

    @Test func resolveReadsTheLiftAndRecordsFromAContext() {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let slot = StrengthExercise(name: "Plank", libraryExerciseID: "plank")
        context.insert(slot)
        StrengthLiftRegistry.findOrCreate(for: slot, metric: .time, in: context)
        context.insert(StrengthRecord(liftKey: "plank", value: 90, metric: .time))
        let resolved = StrengthPrefill.resolve(for: slot, in: context)
        #expect(resolved.metric == .time)
        #expect(resolved.prefill.value == 90)
    }
}

// MARK: - Strength Stepper Tests

struct StrengthStepperTests {

    @Test func stepIncrementsPerMetricAndUnit() {
        #expect(LiftMetric.weight.stepIncrement(metric: false) == 5)
        #expect(LiftMetric.weight.stepIncrement(metric: true) == 2.5)
        #expect(LiftMetric.reps.stepIncrement(metric: false) == 1)
        #expect(LiftMetric.time.stepIncrement(metric: true) == 15)
        #expect(LiftMetric.distance.stepIncrement(metric: false) == 10)
        #expect(LiftMetric.distance.stepIncrement(metric: true) == 10)
    }

    @Test func prefillSeedsTheTextFields() {
        let weight = StrengthRecordDraft(metric: .weight, prefill: StrengthPrefill(measurement: .max, value: 185), useMetricUnits: false)
        #expect(weight.valueText == "185")
        #expect(weight.measurement == .max)
        let time = StrengthRecordDraft(metric: .time, prefill: StrengthPrefill(measurement: .average, value: 95), useMetricUnits: false)
        #expect(time.minutesText == "1")
        #expect(time.secondsText == "35")
        let blank = StrengthRecordDraft(metric: .reps, prefill: .empty, useMetricUnits: false)
        #expect(blank.valueText.isEmpty)
    }

    @Test func kilogramPrefillRoundsToOneDecimal() {
        let draft = StrengthRecordDraft(metric: .weight, prefill: StrengthPrefill(measurement: .average, value: 185), useMetricUnits: true)
        #expect(draft.valueText == "83.9")
    }

    @Test func nudgeStepsWeightInDisplayUnits() {
        var lb = StrengthRecordDraft(metric: .weight)
        lb.valueText = "185"
        lb.nudge(by: 1, useMetricUnits: false)
        #expect(lb.valueText == "190")
        lb.nudge(by: -2, useMetricUnits: false)
        #expect(lb.valueText == "180")

        var kg = StrengthRecordDraft(metric: .weight)
        kg.valueText = "80"
        kg.nudge(by: 1, useMetricUnits: true)
        #expect(kg.valueText == "82.5")
    }

    @Test func nudgeFromBlankStartsAtOneStepAndNeverDropsBelowIt() {
        var reps = StrengthRecordDraft(metric: .reps)
        reps.nudge(by: 1, useMetricUnits: false)
        #expect(reps.valueText == "1")
        reps.nudge(by: -5, useMetricUnits: false)
        #expect(reps.valueText == "1")

        var weight = StrengthRecordDraft(metric: .weight)
        weight.nudge(by: -1, useMetricUnits: false)
        #expect(weight.valueText == "5")
    }

    @Test func nudgeRollsTimeOverMinutes() {
        var draft = StrengthRecordDraft(metric: .time)
        draft.secondsText = "50"
        draft.nudge(by: 1, useMetricUnits: false)
        #expect(draft.minutesText == "1")
        #expect(draft.secondsText == "5")
    }

    @Test func nudgeStepsDistanceInYardsOrMetres() {
        var draft = StrengthRecordDraft(metric: .distance)
        draft.valueText = "40"
        draft.nudge(by: 1, useMetricUnits: true)
        #expect(draft.valueText == "50")
        #expect(draft.entry(useMetricUnits: true) != .invalid)
    }
}

// MARK: - StrengthDayLog Tests

struct StrengthDayLogTests {

    private func row(_ name: String, metric: LiftMetric = .weight, value: String = "", done: Bool) -> StrengthDayLogRow {
        var draft = StrengthRecordDraft(metric: metric)
        draft.valueText = value
        return StrengthDayLogRow(
            slotID: UUID(), liftKey: "name:\(name.lowercased())", name: name,
            muscleGroup: .other, draft: draft, isDone: done
        )
    }

    @Test func allTickedTicksEveryRowAndKeepsValues() {
        let rows = [row("Squat", value: "185", done: false), row("Row", done: true)]
        let ticked = StrengthDayLog.allTicked(rows)
        let allDone = ticked.allSatisfy { $0.isDone }
        let tickedDrafts = ticked.map { $0.draft }
        let originalDrafts = rows.map { $0.draft }
        #expect(allDone)
        #expect(tickedDrafts == originalDrafts)
        #expect(StrengthDayLog.allTicked([]).isEmpty)
    }

    @Test func saveNeedsATickedRow() {
        #expect(!StrengthDayLog.canSave([], useMetricUnits: false))
        #expect(!StrengthDayLog.canSave([row("A", value: "100", done: false)], useMetricUnits: false))
        #expect(StrengthDayLog.canSave([row("A", value: "100", done: true)], useMetricUnits: false))
    }

    @Test func anInvalidTickedRowBlocksSaveButAnUntickedOneDoesNot() {
        #expect(!StrengthDayLog.canSave([row("A", value: "abc", done: true)], useMetricUnits: false))
        #expect(StrengthDayLog.canSave([
            row("A", value: "100", done: true),
            row("B", value: "abc", done: false),
        ], useMetricUnits: false))
    }

    @Test func recordsOnlyTickedRowsWithTheirSlotAndDate() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let ticked = row("Squat", value: "225", done: true)
        let blank = row("Plank", metric: .time, done: true)
        let skipped = row("Curl", value: "30", done: false)
        let records = StrengthDayLog.makeRecords([ticked, blank, skipped], date: date, useMetricUnits: false)
        #expect(records.count == 2)
        #expect(records[0].slotID == ticked.slotID)
        #expect(records[0].liftKey == "name:squat")
        #expect(records[0].value == 225)
        #expect(records[0].date == date)
        #expect(records[1].value == nil, "a blank ticked row logs done")
        #expect(records[1].metric == .time)
    }

    @Test func rowsArePrefilledAndUnticked() {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let squat = StrengthExercise(name: "Squat", libraryExerciseID: "back-squat")
        let plank = StrengthExercise(name: "Plank", libraryExerciseID: "plank")
        context.insert(squat)
        context.insert(plank)
        StrengthLiftRegistry.findOrCreate(for: plank, metric: .time, in: context)
        context.insert(StrengthRecord(liftKey: "back-squat", value: 225, metric: .weight, measurement: .max))

        let rows = StrengthDayLog.rows(for: [squat, plank], in: context, useMetricUnits: false, date: Date())
        #expect(rows.map(\.name) == ["Squat", "Plank"])
        #expect(rows.allSatisfy { !$0.isDone })
        #expect(rows[0].draft.valueText == "225")
        #expect(rows[0].draft.measurement == .max)
        #expect(rows[1].draft.metric == .time)
        #expect(rows[1].slotID == plank.id)
    }
}

// MARK: - Date mostRecent Tests

struct DateMostRecentWeekdayTests {

    /// Thursday 2026-11-26.
    private let thursday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 15))!

    @Test func todayWhenTheWeekdayMatches() {
        #expect(thursday.mostRecent(weekdayIndex: 4) == thursday.startOfDay)
    }

    @Test func earlierThisWeek() {
        let tuesday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 24))!
        #expect(thursday.mostRecent(weekdayIndex: 2) == tuesday)
    }

    @Test func wrapsBackToLastWeek() {
        let lastFriday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 20))!
        #expect(thursday.mostRecent(weekdayIndex: 5) == lastFriday)
    }
}

// MARK: - StrengthWeek Tests

struct StrengthWeekTests {

    /// Thursday 2026-11-26, mid-afternoon.
    private let thursday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 15))!

    private func day(_ dayOfMonth: Int, hour: Int = 9) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: dayOfMonth, hour: hour))!
    }

    private func slot(_ name: String, lane: Int, order: Int = 0, offloaded: Bool = false) -> StrengthExercise {
        StrengthExercise(name: name, muscleGroup: .chest, weekdayIndex: lane, isOffloaded: offloaded, sortOrder: order)
    }

    private func record(_ slot: StrengthExercise?, on date: Date, value: Double? = 100) -> StrengthRecord {
        StrengthRecord(liftKey: slot?.liftKey ?? "k", slotID: slot?.id, date: date, value: value, metric: .weight, measurement: .average)
    }

    @Test func intervalFollowsTheWeekStartSetting() {
        let sunday = StrengthWeek.interval(containing: thursday, firstWeekday: 1)
        #expect(sunday.start == day(22, hour: 0))
        #expect(sunday.end == day(29, hour: 0))
        let monday = StrengthWeek.interval(containing: thursday, firstWeekday: 2)
        #expect(monday.start == day(23, hour: 0))
        #expect(monday.end == day(30, hour: 0))
    }

    @Test func laneDatesFollowTheWeekStartSetting() {
        // Sunday lane: Nov 22 in a Sunday week, Nov 29 in a Monday week.
        #expect(StrengthWeek.date(ofLane: 0, now: thursday, firstWeekday: 1) == day(22, hour: 0))
        #expect(StrengthWeek.date(ofLane: 0, now: thursday, firstWeekday: 2) == day(29, hour: 0))
        #expect(StrengthWeek.date(ofLane: 4, now: thursday, firstWeekday: 2) == day(26, hour: 0))
    }

    @Test func recordsBySlotKeepsTheLatestRecordThisWeek() {
        let bench = slot("Bench", lane: 1)
        let older = record(bench, on: day(23), value: 100)
        let newer = record(bench, on: day(25), value: 110)
        let result = StrengthWeek.recordsBySlot([newer, older], now: thursday, firstWeekday: 1)
        #expect(result[bench.id]?.value == 110)
    }

    @Test func recordsBySlotIgnoresLastWeekAndCardlessRecords() {
        let bench = slot("Bench", lane: 1)
        let lastWeek = record(bench, on: day(20))
        let cardless = record(nil, on: day(24))
        #expect(StrengthWeek.recordsBySlot([lastWeek, cardless], now: thursday, firstWeekday: 1).isEmpty)
    }

    @Test func recordsBySlotResetsAtTheConfiguredWeekStart() {
        // Sunday Nov 22 is this week for a Sunday start, last week for Monday.
        let bench = slot("Bench", lane: 0)
        let sundayRecord = record(bench, on: day(22))
        #expect(StrengthWeek.recordsBySlot([sundayRecord], now: thursday, firstWeekday: 1)[bench.id] != nil)
        #expect(StrengthWeek.recordsBySlot([sundayRecord], now: thursday, firstWeekday: 2).isEmpty)
    }

    @Test func carryoverListsUnrecordedActiveCardsFromEarlierDays() {
        let monday = slot("Squat", lane: 1)
        let tuesdayB = slot("Row", lane: 2, order: 1)
        let tuesdayA = slot("Press", lane: 2, order: 0)
        let today = slot("Deadlift", lane: 4)
        let friday = slot("Curl", lane: 5)
        let result = StrengthWeek.carryover(
            [friday, today, tuesdayB, monday, tuesdayA], records: [], now: thursday, firstWeekday: 1
        )
        #expect(result.map(\.name) == ["Squat", "Press", "Row"], "earlier days only, by day then board order")
    }

    @Test func carryoverDropsRecordedAndOffloadedCards() {
        let done = slot("Squat", lane: 1)
        let offloaded = slot("Row", lane: 2, offloaded: true)
        let missed = slot("Press", lane: 3)
        let result = StrengthWeek.carryover(
            [done, offloaded, missed],
            records: [record(done, on: day(23), value: nil)],
            now: thursday,
            firstWeekday: 1
        )
        #expect(result.map(\.name) == ["Press"], "a done-without-a-number record still counts")
    }

    @Test func carryoverIsPerCardNotPerLift() {
        // The same lift on Monday and Wednesday: recording Wednesday's card
        // leaves Monday's still to do.
        let mondayBench = slot("Bench", lane: 1)
        let wednesdayBench = slot("Bench", lane: 3)
        let result = StrengthWeek.carryover(
            [mondayBench, wednesdayBench],
            records: [record(wednesdayBench, on: day(25))],
            now: thursday,
            firstWeekday: 1
        )
        #expect(result.map(\.id) == [mondayBench.id])
    }

    @Test func carryoverNeverCrossesTheWeekBoundary() {
        // Last week's Friday card is not still to do; with a Monday start,
        // Sunday's lane is at the end of the week, not before Thursday.
        let sunday = slot("Squat", lane: 0)
        let lastRecord = record(sunday, on: day(15))
        #expect(StrengthWeek.carryover([sunday], records: [lastRecord], now: thursday, firstWeekday: 2).isEmpty)
        #expect(StrengthWeek.carryover([sunday], records: [lastRecord], now: thursday, firstWeekday: 1).count == 1)
    }

    @Test func carryoverIsEmptyOnTheFirstDayOfTheWeek() {
        let sundayMorning = day(22)
        let saturday = slot("Squat", lane: 6)
        #expect(StrengthWeek.carryover([saturday], records: [], now: sundayMorning, firstWeekday: 1).isEmpty)
    }
}

// MARK: - StrengthPersonalBest Tests

struct StrengthPersonalBestTests {

    private func record(
        _ value: Double?,
        _ metric: LiftMetric = .weight,
        _ measurement: LiftMeasurement? = .average,
        key: String = "bench"
    ) -> StrengthRecord {
        StrengthRecord(liftKey: key, value: value, metric: metric, measurement: measurement)
    }

    @Test func beatingThePreviousBestIsANewBest() {
        #expect(StrengthPersonalBest.isNewBest(record(190), previous: [record(185), record(150)]))
    }

    @Test func tyingOrFallingShortIsNot() {
        #expect(!StrengthPersonalBest.isNewBest(record(185), previous: [record(185)]))
        #expect(!StrengthPersonalBest.isNewBest(record(180), previous: [record(185)]))
    }

    @Test func aFirstValueIsNotABest() {
        #expect(!StrengthPersonalBest.isNewBest(record(185), previous: []))
        #expect(!StrengthPersonalBest.isNewBest(record(185), previous: [record(nil, .weight, nil)]),
                "done records have nothing to beat")
    }

    @Test func aDoneRecordIsNeverABest() {
        #expect(!StrengthPersonalBest.isNewBest(record(nil, .weight, nil), previous: [record(100)]))
    }

    @Test func onlyTheSameMeasurementCompetes() {
        let average = record(170, .weight, .average)
        #expect(StrengthPersonalBest.isNewBest(average, previous: [record(200, .weight, .max), record(160, .weight, .average)]))
        #expect(!StrengthPersonalBest.isNewBest(average, previous: [record(200, .weight, .max)]))
    }

    @Test func onlyTheSameLiftAndMetricCompete() {
        let bench = record(190)
        #expect(!StrengthPersonalBest.isNewBest(bench, previous: [record(100, key: "squat")]))
        #expect(!StrengthPersonalBest.isNewBest(bench, previous: [record(12, .reps, .average)]))
    }

    @Test func longerHoldsAreBestsForTime() {
        let plank = record(95, .time, nil, key: "plank")
        #expect(StrengthPersonalBest.isNewBest(plank, previous: [record(90, .time, nil, key: "plank")]))
    }

    @Test func theRecordItselfIsIgnored() {
        let saved = record(190)
        #expect(StrengthPersonalBest.isNewBest(saved, previous: [saved, record(185)]))
        #expect(!StrengthPersonalBest.isNewBest(saved, previous: [saved]))
    }

    @Test func registryFetchesALiftsRecordsIncludingUnsavedOnes() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let other = StrengthRecord(liftKey: "squat", value: 200)
        let newer = StrengthRecord(liftKey: "bench", date: Date(timeIntervalSince1970: 200), value: 185)
        let older = StrengthRecord(liftKey: "bench", date: Date(timeIntervalSince1970: 100), value: 175)
        [other, newer, older].forEach(context.insert)
        let fetched = StrengthLiftRegistry.records(forKey: "bench", in: context)
        #expect(fetched.map(\.value) == [175, 185], "only the lift's records, oldest first")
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

// MARK: - PlannedDayLogger Tests

struct PlannedDayLoggerTests {

    /// Thursday 2026-11-26, mid-afternoon.
    private let thursday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 15))!

    private func day(_ dayOfMonth: Int, hour: Int = 9) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: dayOfMonth, hour: hour))!
    }

    private func slot(_ name: String, order: Int = 0, offloaded: Bool = false) -> StrengthExercise {
        StrengthExercise(name: name, muscleGroup: .chest, weekdayIndex: 4, isOffloaded: offloaded, sortOrder: order)
    }

    @Test func pendingSkipsOffloadedAndAlreadyRecordedCardsInBoardOrder() {
        let second = slot("Row", order: 1)
        let first = slot("Squat", order: 0)
        let done = slot("Press", order: 2)
        let parked = slot("Curl", order: 3, offloaded: true)
        let recorded = StrengthRecord(liftKey: done.liftKey, slotID: done.id, date: day(26, hour: 7))
        let result = PlannedDayLogger.pending([second, done, parked, first], on: thursday, records: [recorded])
        #expect(result.map(\.name) == ["Squat", "Row"])
    }

    @Test func aRecordOnAnotherDayDoesNotCount() {
        let squat = slot("Squat")
        let yesterday = StrengthRecord(liftKey: squat.liftKey, slotID: squat.id, date: day(25))
        #expect(PlannedDayLogger.pending([squat], on: thursday, records: [yesterday]).count == 1)
    }

    @Test func recordsUseTheLastValueAndDefaultMeasurement() {
        let squat = slot("Squat")
        let lift = StrengthLift(liftKey: squat.liftKey, name: "Squat")
        lift.defaultMeasurement = .max
        let history = [
            StrengthRecord(liftKey: squat.liftKey, date: day(20), value: 225, metric: .weight, measurement: .max),
            StrengthRecord(liftKey: squat.liftKey, date: day(22), value: 185, metric: .weight, measurement: .average),
        ]
        let made = PlannedDayLogger.records(for: [squat], on: thursday, lifts: [lift], records: history)
        #expect(made.count == 1)
        #expect(made[0].value == 225)
        #expect(made[0].measurement == .max)
        #expect(made[0].slotID == squat.id)
        #expect(made[0].date == thursday)
    }

    @Test func aCardWithNoHistoryRecordsDone() {
        let plank = slot("Plank")
        let lift = StrengthLift(liftKey: plank.liftKey, name: "Plank", primaryMetric: .time)
        let made = PlannedDayLogger.records(for: [plank], on: thursday, lifts: [lift], records: [])
        #expect(made[0].value == nil)
        #expect(made[0].measurement == nil)
        #expect(made[0].metric == .time)
    }

    @Test func logDateIsNowTodayTheLaneDayEarlierAndHiddenLater() {
        // Monday week start: Thursday's lane is today, Tuesday's earlier,
        // Sunday's (end of the week) still to come.
        #expect(PlannedDayLogger.logDate(forLane: 4, now: thursday, firstWeekday: 2) == thursday)
        #expect(PlannedDayLogger.logDate(forLane: 2, now: thursday, firstWeekday: 2) == day(24, hour: 0))
        #expect(PlannedDayLogger.logDate(forLane: 0, now: thursday, firstWeekday: 2) == nil)
        #expect(PlannedDayLogger.logDate(forLane: 5, now: thursday, firstWeekday: 2) == nil)
        // A Sunday start puts Sunday's lane earlier in the week.
        #expect(PlannedDayLogger.logDate(forLane: 0, now: thursday, firstWeekday: 1) == day(22, hour: 0))
    }

    @Test func logInsertsPendingRecordsAndUndoRemovesExactlyThem() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let squat = slot("Squat", order: 0)
        let row = slot("Row", order: 1)
        context.insert(squat)
        context.insert(row)
        let earlier = StrengthRecord(liftKey: squat.liftKey, slotID: squat.id, date: day(19), value: 200, metric: .weight, measurement: .average)
        context.insert(earlier)

        let result = try #require(PlannedDayLogger.log([squat, row], on: thursday, in: context))
        #expect(result.count == 2)
        #expect(result.slotIDs == [squat.id, row.id])
        #expect(result.message == "Logged 2 lifts")
        #expect(result.newBests.isEmpty, "logging the last value ties it, never beats it")
        let afterLog = try context.fetch(FetchDescriptor<StrengthRecord>())
        #expect(afterLog.count == 3)
        #expect(afterLog.first { $0.slotID == squat.id && $0.date == thursday }?.value == 200)
        #expect(afterLog.first { $0.slotID == row.id }?.value == nil, "no history records done")

        #expect(PlannedDayLogger.log([squat, row], on: thursday, in: context) == nil, "a second tap has nothing left to log")

        PlannedDayLogger.undo(result, in: context)
        let afterUndo = try context.fetch(FetchDescriptor<StrengthRecord>())
        #expect(afterUndo.map(\.id) == [earlier.id], "undo keeps the earlier history")
    }

    @Test func messageIsSingularForOneLift() {
        let one = PlannedDayLogResult(recordIDs: [UUID()], slotIDs: [], date: thursday, newBests: [])
        #expect(one.message == "Logged 1 lift")
    }
}

// MARK: - MovementGroup Tests

struct MovementGroupTests {

    private func entry(_ id: String, _ pattern: MovementPattern? = .horizontalPush, metric: LiftMetric = .weight) -> LibraryExercise {
        LibraryExercise(id: id, name: id.capitalized, details: "", muscleGroup: .chest, equipment: "", difficulty: "Beginner", primaryMetric: metric, pattern: pattern)
    }

    @Test func libraryPatternDecodesTolerantly() throws {
        let json = #"[{"id":"a","name":"A","description":"","muscleGroup":"Chest","equipment":"","difficulty":"Beginner","pattern":"hinge"},"#
            + #"{"id":"b","name":"B","description":"","muscleGroup":"Chest","equipment":"","difficulty":"Beginner","pattern":"teleport"},"#
            + #"{"id":"c","name":"C","description":"","muscleGroup":"Chest","equipment":"","difficulty":"Beginner"}]"#
        let decoded = try JSONDecoder().decode([LibraryExercise].self, from: Data(json.utf8))
        #expect(decoded.map(\.pattern) == [.hinge, nil, nil])
    }

    @Test func catalogResolvesMembersAndDropsUnknownOnes() {
        let definitions = [
            BundledMovementGroup(id: "group-press", name: "Press", pattern: "horizontal push", memberIDs: ["bench", "ghost", "push-up"]),
            BundledMovementGroup(id: "group-empty", name: "Empty", pattern: "hinge", memberIDs: ["ghost"]),
        ]
        let groups = MovementGroupCatalog.groups(from: definitions, library: [entry("bench"), entry("push-up", metric: .reps)])
        #expect(groups.map(\.id) == ["group-press"], "a group with no known members is dropped")
        #expect(groups[0].members.map(\.libraryID) == ["bench", "push-up"])
        #expect(groups[0].members[1].primaryMetric == .reps)
        #expect(groups[0].pattern == .horizontalPush)
        #expect(groups[0].isBuiltIn)
    }

    @Test func bundledCatalogShipsTheDesignedGroups() {
        let groups = MovementGroupCatalog.bundled
        #expect(groups.count == 10)
        let chest = groups.first { $0.id == "group-chest-press" }
        #expect(chest?.members.count == 6, "every built-in member exists in the library")
        #expect(groups.allSatisfy { group in group.members.allSatisfy { _ in group.pattern != nil } })
        #expect(groups.first { $0.id == "group-power" }?.members.contains { $0.libraryID == "box-jump" } == true)
    }

    @Test func userRowsOverrideBuiltInsAndAddTheirOwn() {
        let builtIn = MovementGroup(id: "group-row", name: "Row", members: [GroupMember(entry("row"))])
        var edited = builtIn
        edited.name = "My Row"
        let own = MovementGroup(id: "user-group-1", name: "Arms", members: [GroupMember(entry("curl"))])
        let merged = MovementGroupCatalog.merged(builtIns: [builtIn], user: [own, edited])
        #expect(merged.map(\.name) == ["Arms", "My Row"], "defaults and own groups sort together by name")
    }

    @Test func mergedDropsDeletedDefaults() {
        let row = MovementGroup(id: "group-row", name: "Row", members: [GroupMember(entry("row"))])
        let squat = MovementGroup(id: "group-squat", name: "Squat", members: [GroupMember(entry("squat"))])
        let merged = MovementGroupCatalog.merged(builtIns: [row, squat], user: [], deletedIDs: ["group-row"])
        #expect(merged.map(\.id) == ["group-squat"])
    }

    @Test func userRowIsTombstoneDefaultsAndPersists() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let row = UserMovementGroup(MovementGroup(id: "group-row", name: "Row", members: []))
        #expect(!row.isTombstone)
        row.isTombstone = true
        context.insert(row)
        try context.save()
        #expect(try ModelContext(container).fetch(FetchDescriptor<UserMovementGroup>()).first?.isTombstone == true)
    }

    @Test func activeMembersSkipPausedButNeverEmpty() {
        var group = MovementGroup(id: "g", name: "G", members: [GroupMember(entry("a")), GroupMember(entry("b"))])
        group.pausedLiftKeys = ["a"]
        #expect(group.activeMembers.map(\.libraryID) == ["b"])
        group.pausedLiftKeys = ["a", "b"]
        #expect(group.activeMembers.count == 2)
    }

    @Test func userRowRoundTripsAndPersists() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        var group = MovementGroup(id: "user-group-x", name: "Press", pattern: .verticalPush,
                                  members: [GroupMember(entry("ohp")), GroupMember(entry("push-press"))])
        group.pausedLiftKeys = ["ohp"]
        group.rotationMode = .onePerBlock
        group.blockWeeks = 3
        group.heldLiftKey = "push-press"
        group.heldBlockIndex = 2
        context.insert(UserMovementGroup(group))
        try context.save()
        let fetched = try ModelContext(container).fetch(FetchDescriptor<UserMovementGroup>())
        #expect(fetched.count == 1)
        #expect(fetched[0].group == group)
    }

    @Test func userRowDefaults() {
        let row = UserMovementGroup(MovementGroup(id: "user-group-y", name: "", members: []))
        #expect(row.group.rotationMode == .shuffleWithinBlock)
        #expect(row.group.blockWeeks == 4)
        #expect(row.group.members.isEmpty)
        #expect(row.group.pausedLiftKeys.isEmpty)
    }

    @Test func slotGroupIDDefaultsToNil() {
        #expect(StrengthExercise(name: "Bench").groupID == nil)
        #expect(!StrengthExercise(name: "Bench").isGroup)
        #expect(StrengthExercise(name: "Press", groupID: "group-chest-press").isGroup)
    }
}

// MARK: - GroupRotation Tests

struct GroupRotationTests {

    /// Thursday 2026-11-26, mid-afternoon; Monday-start week Nov 23–29.
    private let thursday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 15))!

    private func day(_ dayOfMonth: Int, month: Int = 11) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: month, day: dayOfMonth, hour: 9))!
    }

    private func member(_ id: String) -> GroupMember {
        GroupMember(libraryID: id, name: id.capitalized, muscleGroup: .chest, primaryMetric: .weight)
    }

    private var press: MovementGroup {
        MovementGroup(id: "group-press", name: "Press", members: ["bench", "incline", "machine"].map(member))
    }

    private func card(lane: Int, order: Int = 0, offloaded: Bool = false, group: String = "group-press") -> StrengthExercise {
        StrengthExercise(name: "Press", weekdayIndex: lane, isOffloaded: offloaded, sortOrder: order, groupID: group)
    }

    private func done(_ key: String, on date: Date, slot: StrengthExercise? = nil) -> StrengthRecord {
        StrengthRecord(liftKey: key, slotID: slot?.id, date: date, value: 100, metric: .weight, measurement: .average)
    }

    private func assign(_ slots: [StrengthExercise], _ groups: [MovementGroup], _ records: [StrengthRecord]) -> [UUID: GroupAssignment] {
        GroupRotation.assignments(
            slots: slots,
            groups: Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0) }),
            records: records,
            now: thursday,
            firstWeekday: 2
        )
    }

    @Test func neverDoneMembersComeFirstInOrder() {
        let monday = card(lane: 1)
        #expect(assign([monday], [press], [])[monday.id]?.member.libraryID == "bench")
    }

    @Test func theLeastRecentlyDoneMemberIsUpNext() {
        let monday = card(lane: 5)
        let records = [done("bench", on: day(10)), done("incline", on: day(3)), done("machine", on: day(17))]
        #expect(assign([monday], [press], records)[monday.id]?.member.libraryID == "incline")
    }

    @Test func historyOutsideTheGroupCounts() {
        // A standalone bench last week (no slot) still makes bench recent.
        let friday = card(lane: 5)
        let records = [done("bench", on: day(20)), done("incline", on: day(10)), done("machine", on: day(12))]
        #expect(assign([friday], [press], records)[friday.id]?.member.libraryID == "incline")
    }

    @Test func eachDayOfTheWeekGetsADifferentMember() {
        let monday = card(lane: 1)
        let thursdayCard = card(lane: 4)
        let saturday = card(lane: 6)
        let result = assign([saturday, thursdayCard, monday], [press], [])
        #expect(result[monday.id]?.member.libraryID == "bench")
        #expect(result[thursdayCard.id]?.member.libraryID == "incline")
        #expect(result[saturday.id]?.member.libraryID == "machine")
    }

    @Test func aRecordedCardShowsWhatWasDoneAndClaimsIt() {
        // Monday's card recorded machine this week: Thursday's skips machine.
        let monday = card(lane: 1)
        let thursdayCard = card(lane: 4)
        let records = [done("machine", on: day(23), slot: monday)]
        let result = assign([monday, thursdayCard], [press], records)
        #expect(result[monday.id] == GroupAssignment(member: member("machine"), isRecorded: true, heldBlock: nil))
        #expect(result[thursdayCard.id]?.member.libraryID == "bench")
        #expect(result[thursdayCard.id]?.isRecorded == false)
    }

    @Test func pausedMembersDropOut() {
        var group = press
        group.pausedLiftKeys = ["bench"]
        let monday = card(lane: 1)
        #expect(assign([monday], [group], [])[monday.id]?.member.libraryID == "incline")
    }

    @Test func moreCardsThanMembersWrapAround() {
        let one = MovementGroup(id: "group-press", name: "Press", members: [member("bench")])
        let monday = card(lane: 1)
        let friday = card(lane: 5)
        let result = assign([monday, friday], [one], [])
        #expect(result[monday.id]?.member.libraryID == "bench")
        #expect(result[friday.id]?.member.libraryID == "bench", "a group of one behaves like a normal card")
    }

    @Test func offloadedCardsDoNotClaimMembers() {
        let parked = card(lane: 1, offloaded: true)
        let friday = card(lane: 5)
        let result = assign([parked, friday], [press], [])
        #expect(result[parked.id]?.member.libraryID == "bench")
        #expect(result[friday.id]?.member.libraryID == "bench")
    }

    @Test func singleLiftCardsAndUnknownGroupsAreSkipped() {
        let single = StrengthExercise(name: "Curl", weekdayIndex: 1)
        let orphan = card(lane: 2, group: "group-gone")
        #expect(assign([single, orphan], [press], []).isEmpty)
    }

    // MARK: One member per block

    private func blockGroup(anchor: Date, weeks: Int = 4) -> MovementGroup {
        var group = press
        group.rotationMode = .onePerBlock
        group.blockWeeks = weeks
        group.blockAnchor = anchor
        return group
    }

    @Test func blockIndexCountsWholeBlocksFromTheAnchorWeek() {
        // Anchored the week of Oct 26 (Mon); Nov 26 is 4 weeks + 3 days later.
        let group = blockGroup(anchor: day(29, month: 10))
        #expect(GroupRotation.blockIndex(for: group, now: thursday, firstWeekday: 2) == 1)
        #expect(GroupRotation.blockIndex(for: blockGroup(anchor: day(29, month: 10), weeks: 2), now: thursday, firstWeekday: 2) == 2)
        #expect(GroupRotation.blockIndex(for: press, now: thursday, firstWeekday: 2) == 0, "no anchor is block 0")
        #expect(GroupRotation.blockStart(1, for: group, now: thursday, firstWeekday: 2) == Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 23))!)
    }

    @Test func theBlockHoldsOneMemberOnEveryCard() {
        let group = blockGroup(anchor: day(23))
        let monday = card(lane: 1)
        let friday = card(lane: 5)
        let result = assign([monday, friday], [group], [])
        #expect(result[monday.id]?.member.libraryID == "bench")
        #expect(result[friday.id]?.member.libraryID == "bench", "within-week variety is off")
        #expect(result[friday.id]?.heldBlock == 1)
    }

    @Test func recordsInsideTheBlockDoNotMoveTheHold() {
        // Bench was done Monday of this block; it stays held all block.
        let group = blockGroup(anchor: day(23))
        let friday = card(lane: 5)
        let records = [done("incline", on: day(10)), done("machine", on: day(12)), done("bench", on: day(23))]
        #expect(assign([friday], [group], records)[friday.id]?.member.libraryID == "bench")
    }

    @Test func theNextBlockRotatesToTheLeastRecentlyDone() {
        // Block 2 starts Nov 23; before it, bench was most recent.
        let group = blockGroup(anchor: day(26, month: 10))
        let friday = card(lane: 5)
        let records = [done("bench", on: day(20)), done("incline", on: day(5)), done("machine", on: day(12))]
        #expect(assign([friday], [group], records)[friday.id]?.member.libraryID == "incline")
    }

    @Test func holdThisOneInsteadAppliesToItsBlockOnly() {
        var group = blockGroup(anchor: day(23))
        group.heldLiftKey = "machine"
        group.heldBlockIndex = 0
        let friday = card(lane: 5)
        #expect(assign([friday], [group], [])[friday.id]?.member.libraryID == "machine")
        group.heldBlockIndex = 1
        #expect(assign([friday], [group], [])[friday.id]?.member.libraryID == "bench", "a stale override is ignored")
    }
}

// MARK: - MovementGroupDraft Tests

struct MovementGroupDraftTests {

    private func entry(_ id: String, _ pattern: MovementPattern?) -> LibraryExercise {
        LibraryExercise(id: id, name: id.capitalized, details: "", muscleGroup: .chest, equipment: "", difficulty: "Beginner", pattern: pattern)
    }

    @Test func deleteImpactNamesEachDayOnceInWeekOrder() {
        func card(_ day: Int) -> StrengthExercise {
            let card = StrengthExercise(name: "Row", groupID: "group-row")
            card.weekdayIndex = day
            return card
        }
        let symbols = Calendar.current.shortWeekdaySymbols
        let message = MovementGroupDraft.deleteImpact(cards: [card(4), card(1), card(4)])
        #expect(message?.hasPrefix("It's planned on \(symbols[1]) and \(symbols[4]).") == true)
        #expect(message?.contains("up next") == true)
        let three = MovementGroupDraft.deleteImpact(cards: [card(5), card(0), card(3)])
        #expect(three?.hasPrefix("It's planned on \(symbols[0]), \(symbols[3]) and \(symbols[5]).") == true)
    }

    @Test func deleteImpactIsNilWhenNothingPlansTheGroup() {
        #expect(MovementGroupDraft.deleteImpact(cards: []) == nil)
    }

    @Test func saveNeedsANameAndAMember() {
        var group = MovementGroup(id: "g", name: " ", members: [])
        #expect(!MovementGroupDraft.canSave(group))
        group.name = "Press"
        #expect(!MovementGroupDraft.canSave(group))
        group.members = [GroupMember(entry("bench", .horizontalPush))]
        #expect(MovementGroupDraft.canSave(group))
    }

    @Test func candidatesPutTheSamePatternFirstAndSkipMembers() {
        let library = [entry("zebra-press", .horizontalPush), entry("curl", nil), entry("bench", .horizontalPush), entry("apple-row", .horizontalPull)]
        let group = MovementGroup(id: "g", name: "Press", pattern: .horizontalPush, members: [GroupMember(entry("bench", .horizontalPush))])
        #expect(MovementGroupDraft.candidates(library, for: group).map(\.id) == ["zebra-press", "apple-row", "curl"])
        #expect(MovementGroupDraft.candidates(library, for: group, searchText: "ROW").map(\.id) == ["apple-row"])
    }

    @Test func switchingToOnePerBlockAnchorsAndClearsTheOverride() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        var group = MovementGroup(id: "g", name: "G", members: [])
        group.heldLiftKey = "bench"
        group.heldBlockIndex = 3
        MovementGroupDraft.setRotation(.onePerBlock, on: &group, now: now)
        #expect(group.rotationMode == .onePerBlock)
        #expect(group.blockAnchor == now)
        #expect(group.heldLiftKey == nil)
        MovementGroupDraft.setRotation(.onePerBlock, on: &group, now: now.addingTimeInterval(99))
        #expect(group.blockAnchor == now, "re-choosing the same mode keeps the anchor")
        MovementGroupDraft.setRotation(.shuffleWithinBlock, on: &group)
        #expect(group.rotationMode == .shuffleWithinBlock)
    }

    @Test func togglePausedPausesAndResumes() {
        var group = MovementGroup(id: "g", name: "G", members: [])
        MovementGroupDraft.togglePaused("bench", in: &group)
        #expect(group.pausedLiftKeys == ["bench"])
        MovementGroupDraft.togglePaused("bench", in: &group)
        #expect(group.pausedLiftKeys.isEmpty)
    }

    @Test func seedUsesTheCardsLiftAndTheBuiltInNameForItsPattern() {
        let bench = MovementGroupCatalog.bundledLibrary.first { $0.id == "barbell-bench-press" }
        let slot = StrengthExercise(name: "Barbell Bench Press", libraryExerciseID: "barbell-bench-press", muscleGroup: .chest)
        let group = MovementGroupDraft.seed(from: slot, entry: bench)
        #expect(group.name == "Chest Press")
        #expect(group.pattern == .horizontalPush)
        #expect(group.members.map(\.liftKey) == [slot.liftKey], "the card's history carries into the group")
        #expect(group.id.hasPrefix(MovementGroup.userPrefix))

        let custom = StrengthExercise(name: "Landmine Press", muscleGroup: .shoulders)
        let seeded = MovementGroupDraft.seed(from: custom, entry: nil)
        #expect(seeded.name == "Landmine Press")
        #expect(seeded.members.first?.liftKey == custom.liftKey)
    }
}

// MARK: - StrengthSlotResolver Tests

struct StrengthSlotResolverTests {

    @Test func singleCardsTargetTheirOwnLift() {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let bench = StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press")
        context.insert(bench)
        let target = StrengthSlotResolver.target(for: bench, in: context, firstWeekday: 2)
        #expect(target == LiftTarget(slot: bench))
        #expect(target.liftKey == "barbell-bench-press")
    }

    @Test func groupCardsTargetTheirUpNextMember() {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let card = StrengthExercise(name: "Chest Press", weekdayIndex: 1, groupID: "group-chest-press")
        context.insert(card)
        // Bench was done, so the next never-done member comes up.
        context.insert(StrengthRecord(liftKey: "barbell-bench-press", date: Date(), value: 185))
        let target = StrengthSlotResolver.target(for: card, in: context, firstWeekday: 2)
        #expect(target.liftKey == "incline-barbell-bench-press")
        #expect(target.name == "Incline Barbell Bench Press")
    }

    @Test func anEditedBuiltInWins() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        var edited = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-chest-press" })
        edited.pausedLiftKeys = ["barbell-bench-press"]
        MovementGroupStore.save(edited, in: context)
        let card = StrengthExercise(name: "Chest Press", weekdayIndex: 1, groupID: "group-chest-press")
        context.insert(card)
        #expect(StrengthSlotResolver.target(for: card, in: context, firstWeekday: 2).liftKey == "incline-barbell-bench-press")
    }

    @Test func groupMembersGetTheirLibraryMetricWhenCreated() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let member = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-core" }?.members.first)
        #expect(member.libraryID == "plank")
        let lift = StrengthLiftRegistry.findOrCreate(for: LiftTarget(member: member), metric: member.primaryMetric, in: context)
        #expect(lift.primaryMetric == .time)
        #expect(StrengthPrefill.resolve(for: LiftTarget(member: member), in: context).metric == .time)
    }
}

// MARK: - MovementGroupStore Tests

struct MovementGroupStoreTests {

    @Test func savingABuiltInCopiesItOnceAndUpdatesInPlace() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        var group = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-row" })
        group.name = "Rows"
        MovementGroupStore.save(group, in: context)
        group.name = "My Rows"
        MovementGroupStore.save(group, in: context)
        let rows = try context.fetch(FetchDescriptor<UserMovementGroup>())
        #expect(rows.count == 1)
        #expect(rows[0].group.name == "My Rows")
        #expect(StrengthSlotResolver.groups(in: context)["group-row"]?.name == "My Rows")
    }

    @Test func savingRenamesTheGroupsCards() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let card = StrengthExercise(name: "Row", groupID: "group-row")
        context.insert(card)
        var group = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-row" })
        group.name = "Pulls"
        MovementGroupStore.save(group, in: context)
        #expect(card.name == "Pulls")
    }

    @Test func assignTurnsACardIntoAGroupCard() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let card = StrengthExercise(name: "Barbell Bench Press", libraryExerciseID: "barbell-bench-press", muscleGroup: .chest)
        context.insert(card)
        let group = MovementGroupDraft.seed(from: card, entry: MovementGroupCatalog.bundledLibrary.first { $0.id == "barbell-bench-press" })
        MovementGroupStore.assign(group, to: card, in: context)
        #expect(card.groupID == group.id)
        #expect(card.name == "Chest Press")
        #expect(card.libraryExerciseID == nil)
        #expect(try context.fetch(FetchDescriptor<UserMovementGroup>()).count == 1)
    }

    @Test func revertDeletesOnlyBuiltInCopies() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let builtIn = try #require(MovementGroupCatalog.bundled.first)
        MovementGroupStore.save(builtIn, in: context)
        let own = MovementGroup(id: MovementGroup.userPrefix + "x", name: "Mine", members: builtIn.members)
        MovementGroupStore.save(own, in: context)
        MovementGroupStore.revert(builtIn.id, in: context)
        MovementGroupStore.revert(own.id, in: context)
        let left = try context.fetch(FetchDescriptor<UserMovementGroup>()).map(\.groupID)
        #expect(left == [own.id])
    }

    // MARK: Delete (defaults are ordinary groups)

    @Test func deletingADefaultTombstonesIt() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        MovementGroupStore.delete("group-row", in: context, firstWeekday: 1)
        #expect(StrengthSlotResolver.groups(in: context)["group-row"] == nil)
        let rows = try context.fetch(FetchDescriptor<UserMovementGroup>())
        #expect(rows.map(\.groupID) == ["group-row"])
        #expect(rows[0].isTombstone)
        #expect(MovementGroupStore.hasDeletedDefaults(in: context))
    }

    @Test func deletingAnEditedDefaultTombstonesItsCopy() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        var group = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-row" })
        group.name = "My Rows"
        MovementGroupStore.save(group, in: context)
        MovementGroupStore.delete("group-row", in: context, firstWeekday: 1)
        let rows = try context.fetch(FetchDescriptor<UserMovementGroup>())
        #expect(rows.count == 1, "the copy becomes the tombstone, no second row")
        #expect(StrengthSlotResolver.groups(in: context)["group-row"] == nil)
    }

    @Test func deletingAnOwnGroupRemovesItsRow() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let builtIn = try #require(MovementGroupCatalog.bundled.first)
        let own = MovementGroup(id: MovementGroup.userPrefix + "x", name: "Mine", members: builtIn.members)
        MovementGroupStore.save(own, in: context)
        MovementGroupStore.delete(own.id, in: context, firstWeekday: 1)
        #expect(try context.fetch(FetchDescriptor<UserMovementGroup>()).isEmpty)
        #expect(StrengthSlotResolver.groups(in: context)[own.id] == nil)
        #expect(!MovementGroupStore.hasDeletedDefaults(in: context))
    }

    @Test func deletingTurnsCardsIntoTheirUpNextLift() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let group = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-row" })
        let card = StrengthExercise(name: "Row", groupID: "group-row")
        card.plannedSets = 3
        card.plannedReps = 8
        card.targetValue = 135
        let other = StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press", muscleGroup: .chest)
        context.insert(card)
        context.insert(other)
        // Everything but the last member has been done, so the last is up next.
        let upNext = try #require(group.members.last)
        for (index, member) in group.members.dropLast().enumerated() {
            context.insert(StrengthRecord(liftKey: member.liftKey, date: Date().addingTimeInterval(-Double(index + 1) * 86_400), value: 100))
        }

        let converted = MovementGroupStore.delete("group-row", in: context, firstWeekday: 1)

        #expect(converted == 1)
        #expect(card.groupID == nil)
        #expect(card.name == upNext.name)
        #expect(card.libraryExerciseID == upNext.libraryID)
        #expect(card.liftKey == upNext.liftKey)
        #expect(card.muscleGroup == upNext.muscleGroup)
        #expect(card.plannedSets == 3 && card.plannedReps == 8 && card.targetValue == 135, "the plan stays on the card")
        #expect(other.name == "Bench", "cards planning other things are untouched")
        #expect(try context.fetch(FetchDescriptor<StrengthRecord>()).count == group.members.count - 1, "records are never deleted")
        #expect(StrengthLiftRegistry.lift(forKey: upNext.liftKey, in: try context.fetch(FetchDescriptor<StrengthLift>())) != nil)
    }

    @Test func cardsPlanningFindsOnlyThatGroupsCards() {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let row = StrengthExercise(name: "Row", groupID: "group-row")
        let press = StrengthExercise(name: "Press", groupID: "group-chest-press")
        let plain = StrengthExercise(name: "Curl")
        [row, press, plain].forEach(context.insert)
        #expect(MovementGroupStore.cardsPlanning("group-row", in: context).map(\.id) == [row.id])
        #expect(MovementGroupStore.cardsPlanning("group-none", in: context).isEmpty)
    }

    @Test func savingADeletedDefaultBringsItBack() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let group = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-row" })
        MovementGroupStore.delete(group.id, in: context, firstWeekday: 1)
        MovementGroupStore.save(group, in: context)
        #expect(StrengthSlotResolver.groups(in: context)[group.id] != nil)
        #expect(!MovementGroupStore.hasDeletedDefaults(in: context))
    }

    @Test func restoreDefaultsBringsBackDeletedOnesAndKeepsEdits() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        MovementGroupStore.delete("group-row", in: context, firstWeekday: 1)
        var press = try #require(MovementGroupCatalog.bundled.first { $0.id == "group-chest-press" })
        press.name = "Pressing"
        MovementGroupStore.save(press, in: context)

        MovementGroupStore.restoreDefaults(in: context)

        let groups = StrengthSlotResolver.groups(in: context)
        #expect(groups["group-row"] != nil)
        #expect(groups["group-chest-press"]?.name == "Pressing")
        #expect(!MovementGroupStore.hasDeletedDefaults(in: context))
    }

    @Test func orderedGroupsSortByNameAndSkipTombstones() {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        MovementGroupStore.save(MovementGroup(id: MovementGroup.userPrefix + "a", name: "Arms", members: []), in: context)
        MovementGroupStore.delete("group-row", in: context, firstWeekday: 1)
        let names = StrengthSlotResolver.orderedGroups(in: context).map(\.name)
        #expect(names == names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending })
        #expect(names.contains("Arms"))
        #expect(!StrengthSlotResolver.orderedGroups(in: context).contains { $0.id == "group-row" })
    }
}

// MARK: - ChartBucketing Tests

struct ChartBucketingTests {

    private let calendar = Calendar.current

    /// Midnight on a date.
    private func day(_ year: Int, _ month: Int, _ dayOfMonth: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: dayOfMonth))!
    }

    /// Consecutive weekly points from a Monday, with the given values.
    private func weeks(from start: Date, _ values: [Double?]) -> [WeeklyMetricPoint] {
        values.enumerated().map { index, value in
            WeeklyMetricPoint(weekStart: calendar.date(byAdding: .day, value: index * 7, to: start)!, value: value)
        }
    }

    @Test func weeklyBucketsAreUnchanged() {
        let points = weeks(from: day(2026, 11, 2), [1, nil, 3])
        #expect(ChartBucketing.bucket(points, size: .week, firstWeekday: 2) == points)
    }

    @Test func twoWeekBucketsAverageTheirWeeks() {
        let points = weeks(from: day(2026, 1, 5), [10, 20, 30, 50, 6, 8])
        let buckets = ChartBucketing.bucket(points, size: .twoWeeks, firstWeekday: 2)
        let values = buckets.compactMap(\.value)
        #expect(values.reduce(0, +) > 0)
        // Every bucket holds one or two weeks, and the weekly total is kept
        // as an average: summing bucket × weeks gives the original total.
        let weeksPerBucket = buckets.indices.map { index -> Int in
            let start = buckets[index].weekStart
            let end = index + 1 < buckets.count ? buckets[index + 1].weekStart : .distantFuture
            return points.filter { $0.weekStart >= start && $0.weekStart < end }.count
        }
        #expect(weeksPerBucket.allSatisfy { $0 == 1 || $0 == 2 })
        #expect(weeksPerBucket.dropFirst().dropLast().allSatisfy { $0 == 2 }, "only the ends may be partial")
        let total = zip(buckets, weeksPerBucket).reduce(0.0) { $0 + ($1.0.value ?? 0) * Double($1.1) }
        #expect(total == 124)
    }

    @Test func twoWeekBucketsAreStableAsWeeksPass() {
        let points = weeks(from: day(2026, 1, 5), Array(repeating: 1, count: 10))
        let shifted = Array(points.dropFirst())
        let a = Set(ChartBucketing.bucket(points, size: .twoWeeks, firstWeekday: 2).map(\.weekStart))
        let b = Set(ChartBucketing.bucket(shifted, size: .twoWeeks, firstWeekday: 2).map(\.weekStart))
        // Dropping the oldest week only changes the first bucket's start.
        #expect(a.subtracting(b).count <= 1)
        #expect(b.subtracting(a).count <= 1)
    }

    @Test func monthBucketsHoldFourOrFiveWeeks() {
        // Mondays from Jun 1 2026: June has 5 Mondays (1, 8, 15, 22, 29),
        // July 4 (6, 13, 20, 27).
        let points = weeks(from: day(2026, 6, 1), [5, 5, 5, 5, 10, 4, 4, 4, 4])
        let buckets = ChartBucketing.bucket(points, size: .month, firstWeekday: 2)
        #expect(buckets.count == 2)
        #expect(buckets[0].weekStart == day(2026, 6, 1))
        #expect(buckets[0].value == 6, "(5×4 + 10) / 5 weeks")
        #expect(buckets[1].weekStart == day(2026, 7, 6))
        #expect(buckets[1].value == 4)
    }

    @Test func aRangeStartingMidMonthMakesAPartialFirstBucket() {
        let points = weeks(from: day(2026, 6, 22), [3, 9, 2, 2, 2, 2])
        let buckets = ChartBucketing.bucket(points, size: .month, firstWeekday: 2)
        #expect(buckets.first?.weekStart == day(2026, 6, 22))
        #expect(buckets.first?.value == 6, "June holds just its last two weeks")
    }

    @Test func emptyBucketsAreGapsNeverZero() {
        let points = weeks(from: day(2026, 6, 1), [nil, nil, nil, nil, nil, 4, nil, 2, nil])
        let buckets = ChartBucketing.bucket(points, size: .month, firstWeekday: 2)
        #expect(buckets[0].value == nil)
        #expect(buckets[1].value == 3, "nil weeks don't drag the average down")
    }

    @Test func emptyInputIsEmpty() {
        #expect(ChartBucketing.bucket([], size: .month, firstWeekday: 1).isEmpty)
        #expect(ChartBucketing.bucket([], size: .twoWeeks, firstWeekday: 1).isEmpty)
    }

    @Test func weekStartSettingMovesMonthMembership() {
        // The week of Sun May 31 2026: Sunday-start puts it in May,
        // Monday-start's week (Jun 1) in June.
        let sundayWeeks = weeks(from: day(2026, 5, 31), [7, 1])
        let mondayWeeks = weeks(from: day(2026, 6, 1), [7, 1])
        #expect(ChartBucketing.bucket(sundayWeeks, size: .month, firstWeekday: 1).count == 2)
        #expect(ChartBucketing.bucket(mondayWeeks, size: .month, firstWeekday: 2).count == 1)
    }
}

// MARK: - ChartAxis Tests

struct ChartAxisTests {

    private let calendar = Calendar.current

    private func weeklyDates(_ count: Int) -> [Date] {
        let start = calendar.date(from: DateComponents(year: 2026, month: 5, day: 25))!
        return (0..<count).map { calendar.date(byAdding: .day, value: $0 * 7, to: start)! }
    }

    @Test func monthlyLabelsNeverRepeatAMonth() {
        // The 6M bug: 26 weeks used to label every week of alternate months.
        let labels = ChartAxis.labelDates(weeklyDates(26), monthly: true)
        let months = labels.map { calendar.component(.month, from: $0) }
        #expect(Set(months).count == months.count)
        #expect(labels.count <= ChartAxis.maxLabels)
        #expect(labels.count >= 3)
    }

    @Test func dayLabelsAreEvenlyThinned() {
        let dates = weeklyDates(13)
        let labels = ChartAxis.labelDates(dates, monthly: false)
        #expect(labels.first == dates.first)
        #expect(labels.count <= ChartAxis.maxLabels)
        #expect(ChartAxis.labelDates(weeklyDates(4), monthly: false).count == 3, "the edge label is dropped")
        #expect(labels.last != dates.last)
        #expect(ChartAxis.labelDates(weeklyDates(2), monthly: false).count == 2, "two labels are always kept")
    }

    @Test func emptyAndZeroBudget() {
        #expect(ChartAxis.labelDates([], monthly: true).isEmpty)
        #expect(ChartAxis.labelDates(weeklyDates(4), monthly: false, maxLabels: 0).isEmpty)
    }
}

// MARK: - ChartGapStyle Tests

struct ChartGapStyleTests {

    private func points(_ values: [Double?]) -> [WeeklyMetricPoint] {
        values.enumerated().map { WeeklyMetricPoint(weekStart: Date(timeIntervalSince1970: Double($0.offset) * 604_800), value: $0.element) }
    }

    @Test func zeroFillsGapsInOneRun() {
        let runs = ChartSeriesBuilder.runs(points([1, nil, 3]), style: .zero)
        #expect(runs.count == 1)
        #expect(runs[0].points.map(\.value) == [1, 0, 3])
    }

    @Test func breakLineSplitsAtGaps() {
        let runs = ChartSeriesBuilder.runs(points([1, nil, 3, 4]), style: .breakLine)
        #expect(runs.map { $0.points.count } == [1, 2])
        #expect(runs.allSatisfy { !$0.isBridge })
        #expect(runs[0].isSingleton)
    }

    @Test func bridgeConnectsRunsWithoutInventingPoints() {
        let runs = ChartSeriesBuilder.runs(points([1, 2, nil, nil, 5]), style: .bridge)
        #expect(runs.map(\.isBridge) == [false, true, false])
        #expect(runs[1].points.map(\.value) == [2, 5], "the bridge spans the last and next real values")
        #expect(runs.flatMap(\.points).allSatisfy { $0.value != nil }, "no missing week is plotted")
        #expect(runs.map(\.id) == [0, 1, 2])
    }

    @Test func noDataNoRuns() {
        #expect(ChartSeriesBuilder.runs(points([nil, nil]), style: .bridge).isEmpty)
        #expect(ChartSeriesBuilder.runs([], style: .zero).isEmpty)
    }

    @Test func symbolPointsCoverDataRunsOnly() {
        let runs = ChartSeriesBuilder.runs(points([1, 2, nil, 4, nil, 6, 7]), style: .bridge)
        let marked = ChartSeriesBuilder.symbolPoints(runs, showsSymbols: true)
        #expect(marked.map(\.value) == [1, 2, 6, 7], "bridges and the singleton (4) get no symbol dot")
        #expect(Set(marked.map(\.id)).count == marked.count, "each dot is drawn once, so ForEach ids stay unique")
    }

    @Test func symbolPointsEmptyWhenSymbolsOff() {
        let runs = ChartSeriesBuilder.runs(points([1, 2, 3]), style: .zero)
        #expect(ChartSeriesBuilder.symbolPoints(runs, showsSymbols: false).isEmpty)
        #expect(ChartSeriesBuilder.symbolPoints([], showsSymbols: true).isEmpty)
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

// MARK: - StrengthProgress Tests

struct StrengthProgressTests {

    private func at(_ day: Int) -> Date { Date(timeIntervalSince1970: Double(day) * 86_400) }

    private func record(
        _ key: String,
        _ value: Double?,
        _ measurement: LiftMeasurement? = .average,
        day: Int,
        metric: LiftMetric = .weight
    ) -> StrengthRecord {
        StrengthRecord(liftKey: key, date: at(day), value: value, metric: metric, measurement: measurement)
    }

    /// A "bench" record.
    private func record(
        _ value: Double?,
        _ measurement: LiftMeasurement? = .average,
        day: Int,
        metric: LiftMetric = .weight
    ) -> StrengthRecord {
        record("bench", value, measurement, day: day, metric: metric)
    }

    @Test func summariesCoverEveryLiftWithHistoryNewestFirst() {
        let bench = StrengthLift(liftKey: "bench", name: "Bench", muscleGroup: .chest)
        let squat = StrengthLift(liftKey: "squat", name: "Squat", muscleGroup: .quads)
        let unused = StrengthLift(liftKey: "curl", name: "Curl")
        let records = [record("bench", 100, day: 1), record("squat", 200, day: 5), record("gone-lift", 50, day: 3)]
        let summaries = StrengthProgress.summaries(lifts: [bench, squat, unused], records: records)
        #expect(summaries.map(\.liftKey) == ["squat", "gone-lift", "bench"], "lifts without a row still show; lifts without records don't")
        #expect(summaries.first { $0.liftKey == "bench" }?.muscleGroup == .chest)
    }

    @Test func summaryUsesTheLiftsMeasurementForLatestBestAndSparkline() {
        let lift = StrengthLift(liftKey: "bench", name: "Bench")
        lift.defaultMeasurement = .max
        let records = [
            record(nil, nil, day: 9),
            record(150, .average, day: 8),
            record(205, .max, day: 7),
            record(215, .max, day: 4),
            record(195, .max, day: 2),
        ]
        let summary = StrengthProgress.summaries(lifts: [lift], records: records)[0]
        #expect(summary.measurement == .max)
        #expect(summary.latestValue == 205)
        #expect(summary.bestValue == 215)
        #expect(summary.sparkline == [195, 215, 205])
        #expect(summary.lastDone == at(9), "a done record still counts as done")
        #expect(summary.recordCount == 5)
    }

    @Test func timeLiftsHaveNoMeasurement() {
        let plank = StrengthLift(liftKey: "plank", name: "Plank", primaryMetric: .time)
        let summary = StrengthProgress.summaries(lifts: [plank], records: [record("plank", 60, nil, day: 1, metric: .time), record("plank", 90, nil, day: 2, metric: .time)])[0]
        #expect(summary.measurement == nil)
        #expect(summary.bestValue == 90)
    }

    @Test func displayNameFallsBackToTheKey() {
        #expect(StrengthProgress.displayName(forKey: "name:landmine press") == "Landmine Press")
        #expect(StrengthProgress.displayName(forKey: "barbell-bench-press") == "Barbell Bench Press")
        #expect(StrengthProgress.displayName(forKey: "unknown-id") == "unknown-id")
    }

    @Test func sectionsGroupFilterAndSearch() {
        let summaries = StrengthProgress.summaries(
            lifts: [
                StrengthLift(liftKey: "squat", name: "Squat", muscleGroup: .quads),
                StrengthLift(liftKey: "bench", name: "Bench", muscleGroup: .chest),
                StrengthLift(liftKey: "fly", name: "Fly", muscleGroup: .chest),
            ],
            records: [record("squat", 1, day: 1), record("bench", 1, day: 1), record("fly", 1, day: 1)]
        )
        let all = StrengthProgress.sections(summaries, searchText: "", muscleGroup: nil)
        #expect(all.map(\.group) == [.chest, .quads], "MuscleGroup order")
        #expect(all[0].lifts.map(\.name) == ["Bench", "Fly"])
        #expect(StrengthProgress.sections(summaries, searchText: "", muscleGroup: .quads).map(\.group) == [.quads])
        #expect(StrengthProgress.sections(summaries, searchText: "FL", muscleGroup: nil).flatMap(\.lifts).map(\.name) == ["Fly"])
        #expect(StrengthProgress.sections(summaries, searchText: "zzz", muscleGroup: nil).isEmpty)
    }

    @Test func personalBestsMatchTheSaveTimeRule() {
        let first = record(100, .max, day: 1)
        let higher = record(110, .max, day: 2)
        let tie = record(110, .max, day: 3)
        let otherMeasurement = record(90, .average, day: 4)
        let higherAverage = record(95, .average, day: 5)
        let done = record(nil, nil, day: 6)
        let bests = StrengthProgress.personalBests([done, higherAverage, otherMeasurement, tie, higher, first])
        #expect(bests == [higher.id, higherAverage.id], "a first value or a tie is never a best; measurements compete separately")
    }

    @Test func seriesSplitByMeasurementSkipDoneRecordsAndHonourSince() {
        let records = [
            record(100, .max, day: 1),
            record(nil, nil, day: 2),
            record(80, .average, day: 3),
            record(110, .max, day: 10),
            record(30, nil, day: 4, metric: .reps),
        ]
        let series = StrengthProgress.series(records, metric: .weight)
        #expect(series.map(\.measurement) == [.max, .average])
        #expect(series[0].points.map(\.value) == [100, 110])
        #expect(series[0].points[1].isPersonalBest)
        #expect(series.flatMap(\.points).count == 3, "done and other-metric records are not plotted")
        let recent = StrengthProgress.series(records, metric: .weight, since: at(5))
        #expect(recent.map(\.measurement) == [.max])
        #expect(StrengthProgress.series([], metric: .weight).isEmpty)
    }

    @Test func timeSeriesIsOneLine() {
        let series = StrengthProgress.series([record("plank", 60, nil, day: 1, metric: .time)], metric: .time)
        #expect(series.count == 1)
        #expect(series[0].label == "Value")
    }

    @Test func thisWeekCountsLiftsAndDistinctDays() {
        let thursday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 15))!
        func on(_ day: Int, _ hour: Int = 9) -> StrengthRecord {
            StrengthRecord(liftKey: "k", date: Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour))!)
        }
        let records = [on(23), on(23, 18), on(25), on(20), on(30)]
        let week = StrengthProgress.thisWeek(records, now: thursday, firstWeekday: 2)
        #expect(week.lifts == 3)
        #expect(week.days == 2)
    }

    @Test func rotationCountsCoverEveryMemberInOrder() {
        let now = at(100)
        let group = MovementGroup(id: "g", name: "Press", members: [
            GroupMember(libraryID: "bench", name: "Bench", muscleGroup: .chest, primaryMetric: .weight),
            GroupMember(libraryID: "incline", name: "Incline", muscleGroup: .chest, primaryMetric: .weight),
        ])
        let records = [record("bench", 1, day: 99), record("bench", 1, day: 90), record("bench", 1, day: 10), record("other", 1, day: 99)]
        let counts = StrengthProgress.rotationCounts(group, records: records, now: now)
        #expect(counts.map(\.member.libraryID) == ["bench", "incline"])
        #expect(counts.map(\.count) == [2, 0], "only the last 8 weeks count; a zero flags an unreached member")
    }

    @Test func groupsWithHistoryNeedAMemberRecord() {
        let groups = MovementGroupCatalog.bundled
        let shown = StrengthProgress.groupsWithHistory(groups, records: [record("back-squat", 1, day: 1)])
        #expect(shown.map(\.id) == ["group-squat"])
    }
}

// MARK: - StrengthRecordEditor Tests

struct StrengthRecordEditorTests {

    @Test func draftLoadsTheRecordsValues() {
        let record = StrengthRecord(liftKey: "bench", date: Date(timeIntervalSince1970: 0), value: 185, metric: .weight, measurement: .max, notes: "Felt good")
        let draft = StrengthRecordEditor.draft(for: record, useMetricUnits: false)
        #expect(draft.valueText == "185")
        #expect(draft.measurement == .max)
        #expect(draft.notes == "Felt good")
        #expect(draft.date == record.date)
    }

    @Test func applyWritesValuesAndKeepsTheLiftAndCard() {
        let slot = UUID()
        let record = StrengthRecord(liftKey: "bench", slotID: slot, value: 185, metric: .weight, measurement: .max)
        var draft = StrengthRecordEditor.draft(for: record, useMetricUnits: false)
        draft.valueText = "190"
        draft.measurement = .average
        draft.notes = "  new  "
        #expect(StrengthRecordEditor.apply(draft, to: record, useMetricUnits: false))
        #expect(record.value == 190)
        #expect(record.measurement == .average)
        #expect(record.notes == "new")
        #expect(record.liftKey == "bench")
        #expect(record.slotID == slot)
    }

    @Test func blankingTheValueMakesItDoneWithoutAMeasurement() {
        let record = StrengthRecord(liftKey: "bench", value: 185, metric: .weight, measurement: .max)
        var draft = StrengthRecordEditor.draft(for: record, useMetricUnits: false)
        draft.valueText = ""
        #expect(StrengthRecordEditor.apply(draft, to: record, useMetricUnits: false))
        #expect(record.value == nil)
        #expect(record.measurement == nil)
    }

    @Test func anInvalidValueChangesNothing() {
        let record = StrengthRecord(liftKey: "bench", value: 185, metric: .weight, measurement: .max)
        var draft = StrengthRecordEditor.draft(for: record, useMetricUnits: false)
        draft.valueText = "-5"
        #expect(!StrengthRecordEditor.apply(draft, to: record, useMetricUnits: false))
        #expect(record.value == 185)
    }

    @Test func metricValuesRoundTrip() {
        let record = StrengthRecord(liftKey: "bench", value: 220.462, metric: .weight, measurement: .max)
        let draft = StrengthRecordEditor.draft(for: record, useMetricUnits: true)
        #expect(draft.valueText == "100")
    }

    @Test func deleteRemovesTheRecord() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let record = StrengthRecord(liftKey: "bench", value: 100)
        context.insert(record)
        StrengthRecordEditor.delete(record, in: context)
        #expect(try context.fetch(FetchDescriptor<StrengthRecord>()).isEmpty)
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

// MARK: - TrainingScope Tests

struct TrainingScopeTests {

    private func exercise(_ type: ExerciseType) -> Exercise {
        Exercise(name: type.rawValue, type: type, durationSeconds: 1800, distanceMiles: 3, date: Date())
    }

    @Test func familiesGroupEveryRunVariant() {
        #expect(ExerciseFamily.running.types == [.run, .longRun, .tempoRun, .intervalRun, .easyRun, .recoveryRun, .race])
        #expect(ExerciseType.allCases.allSatisfy { $0.family.types.contains($0) })
    }

    @Test func scopesFilterExercises() {
        let all = [exercise(.tempoRun), exercise(.bike), exercise(.easyRun), exercise(.walk)]
        #expect(TrainingScope.all.filter(all).count == 4)
        #expect(TrainingScope.family(.running).filter(all).map(\.type) == [.tempoRun, .easyRun])
        #expect(TrainingScope.type(.tempoRun).filter(all).map(\.type) == [.tempoRun])
        #expect(TrainingScope.family(.swim).filter(all).isEmpty)
    }

    @Test func chipsOfferOnlyWhatIsPresent() {
        let all = [exercise(.walk), exercise(.tempoRun), exercise(.longRun), exercise(.bike)]
        #expect(TrainingScope.families(in: all) == [.running, .bike, .walk])
        #expect(TrainingScope.types(of: .running, in: all) == [.longRun, .tempoRun])
        #expect(TrainingScope.families(in: []).isEmpty)
    }

    @Test func rawValuesRoundTripForStickyStorage() {
        for scope in [TrainingScope.training, .all, .family(.bike), .type(.tempoRun)] {
            #expect(TrainingScope(rawValue: scope.rawValue) == scope)
        }
        #expect(TrainingScope(rawValue: "family:Teleport") == nil)
        #expect(TrainingScope(rawValue: "") == nil)
    }

    @Test func trainingKeepsOnlyCountedWorkoutsAndAllKeepsEverything() {
        let walk = Exercise(name: "Walk", type: .walk, durationSeconds: 1800, distanceMiles: 2, date: Date(), countsTowardTraining: false)
        let run = exercise(.easyRun)
        #expect(TrainingScope.training.filter([walk, run]).map(\.type) == [.easyRun])
        #expect(TrainingScope.all.filter([walk, run]).count == 2)
        #expect(TrainingScope.training.title == "Training")
        #expect(TrainingScope.all.title == "All")
    }

    @Test func familyAndTypePillsNarrowAllNotTraining() {
        let walk = Exercise(name: "Walk", type: .walk, durationSeconds: 1800, distanceMiles: 2, date: Date(), countsTowardTraining: false)
        #expect(TrainingScope.family(.walk).contains(walk), "a Walk pill shows walks that don't count toward training")
        #expect(TrainingScope.type(.walk).contains(walk))
    }

    @Test func aTypeScopeBelongsToItsFamily() {
        #expect(TrainingScope.type(.intervalRun).family == .running)
        #expect(TrainingScope.all.family == nil)
        #expect(TrainingScope.training.family == nil)
        #expect(TrainingScope.type(.tempoRun).title == "Tempo Run")
    }
}

// MARK: - ProgressPills Tests

struct ProgressPillsTests {

    private func exercise(_ type: ExerciseType) -> Exercise {
        Exercise(name: type.rawValue, type: type, durationSeconds: 1800, distanceMiles: 3, date: Date())
    }

    @Test func unsetFallsBackToTheFamiliesPresent() {
        let history = [exercise(.walk), exercise(.tempoRun), exercise(.bike)]
        #expect(ProgressPills.pinned(raw: "", exercises: history) == [.family(.running), .family(.bike), .family(.walk)])
        #expect(ProgressPills.defaultPills(in: []) == [])
    }

    @Test func encodedPillsRoundTripInOrder() {
        let pills: [TrainingScope] = [.type(.tempoRun), .family(.walk), .family(.running)]
        #expect(ProgressPills.pinned(raw: ProgressPills.encoded(pills), exercises: []) == pills)
    }

    @Test func anExplicitlyEmptyRowStaysEmpty() {
        let raw = ProgressPills.encoded([])
        #expect(raw == "[]")
        #expect(ProgressPills.pinned(raw: raw, exercises: [exercise(.easyRun)]).isEmpty)
    }

    @Test func unknownDuplicateAndFixedValuesAreDropped() {
        let raw = #"["family:Running","type:Teleport","family:Running","training","all","type:Tempo Run"]"#
        #expect(ProgressPills.pinned(raw: raw, exercises: []) == [.family(.running), .type(.tempoRun)])
    }

    @Test func unreadableStorageFallsBackToTheDefault() {
        #expect(ProgressPills.pinned(raw: "not json", exercises: [exercise(.swim)]) == [.family(.swim)])
    }

    @Test func trainingAndAllAreNeverStored() {
        #expect(ProgressPills.encoded([.training, .all, .family(.bike)]) == #"["family:Bike"]"#)
    }

    @Test func togglePinsAtTheEndAndUnpins() {
        var pills: [TrainingScope] = [.family(.running)]
        pills = ProgressPills.toggled(.type(.tempoRun), in: pills)
        #expect(pills == [.family(.running), .type(.tempoRun)])
        pills = ProgressPills.toggled(.family(.running), in: pills)
        #expect(pills == [.type(.tempoRun)])
        #expect(ProgressPills.toggled(.all, in: pills) == pills, "fixed pills can't be toggled")
    }

    @Test func moveFollowsListOnMoveSemantics() {
        let pills: [TrainingScope] = [.family(.running), .family(.bike), .family(.walk)]
        #expect(ProgressPills.moved(pills, from: [0], to: 3) == [.family(.bike), .family(.walk), .family(.running)])
        #expect(ProgressPills.moved(pills, from: [2], to: 0) == [.family(.walk), .family(.running), .family(.bike)])
        #expect(ProgressPills.moved(pills, from: [1], to: 1) == pills)
    }

    @Test func selectionSurvivesOnlyWhileItsPillIsShown() {
        let pills: [TrainingScope] = [.family(.running), .type(.walk)]
        #expect(ProgressPills.selection(keeping: .training, pinned: []) == .training)
        #expect(ProgressPills.selection(keeping: .all, pinned: []) == .all)
        #expect(ProgressPills.selection(keeping: .family(.running), pinned: pills) == .family(.running))
        #expect(ProgressPills.selection(keeping: .family(.bike), pinned: pills) == .training)
        #expect(ProgressPills.selection(keeping: .type(.walk), pinned: pills) == .type(.walk))
        #expect(ProgressPills.selection(keeping: .type(.tempoRun), pinned: pills) == .type(.tempoRun), "drilled in from a pinned family")
        #expect(ProgressPills.selection(keeping: .type(.bike), pinned: pills) == .training)
    }
}

// MARK: - CSV counts_toward_training Tests

struct WorkoutCSVTrainingColumnTests {

    @Test func exportWritesTheColumn() {
        let excluded = Exercise(name: "Walk", type: .walk, durationSeconds: 1800, distanceMiles: 2, date: Date(),
                                countsTowardTraining: false, workout: Workout(durationSeconds: 1800, distanceMiles: 2))
        #expect(WorkoutCSV.headerColumns.contains("counts_toward_training"))
        #expect(WorkoutCSV.encodeRow(exercise: excluded, unit: .miles)
            .hasSuffix(",false,false,Manual,\(excluded.id.uuidString)"), "not training, not key, then provenance")
    }

    @Test func roundTripKeepsTheFlag() throws {
        let excluded = Exercise(name: "Walk", type: .walk, durationSeconds: 1800, distanceMiles: 2, date: Date(),
                                countsTowardTraining: false, workout: Workout(durationSeconds: 1800, distanceMiles: 2))
        let counted = Exercise(name: "Run", type: .run, durationSeconds: 1800, distanceMiles: 3, date: Date(),
                               workout: Workout(durationSeconds: 1800, distanceMiles: 3))
        let csv = WorkoutCSV.encode(exercises: [excluded, counted], unit: .miles)
        let rows = try WorkoutCSV.parse(csv).rows
        let imported = rows.map { WorkoutCSV.toExercise($0, unit: .miles) }
        #expect(Set(imported.map(\.countsTowardTraining)) == [true, false])
        #expect(imported.first { $0.type == .walk }?.countsTowardTraining == false)
    }

    @Test func aMissingOrBlankColumnCounts() throws {
        let old = "date,name,type,duration,distance\n1/2/2026,Run,run,30m,3\n"
        #expect(try WorkoutCSV.parse(old).rows.first?.countsTowardTraining == true)
        let blank = "h\n1/2/2026,Run,run,30m,3,,,,\n"
        #expect(try WorkoutCSV.parse(blank).rows.first?.countsTowardTraining == true)
    }

    @Test func countsParsingIsLenient() {
        #expect(!WorkoutCSV.parseCounts("false"))
        #expect(!WorkoutCSV.parseCounts(" No "))
        #expect(!WorkoutCSV.parseCounts("0"))
        #expect(WorkoutCSV.parseCounts("TRUE"))
        #expect(WorkoutCSV.parseCounts("yes"))
        #expect(WorkoutCSV.parseCounts(""))
    }
}

// MARK: - Strength training opt-out Tests

struct StrengthTrainingOptOutTests {

    @Test func liftsCountByDefaultAndPersistTheOptOut() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let lift = StrengthLift(liftKey: "mobility", name: "Mobility")
        #expect(lift.countsTowardTraining)
        lift.countsTowardTraining = false
        context.insert(lift)
        try context.save()
        #expect(try ModelContext(container).fetch(FetchDescriptor<StrengthLift>()).first?.countsTowardTraining == false)
    }

    @Test func optedOutLiftsLeaveTheWeekAndShowInSummaries() {
        let now = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 12))!
        let records = [StrengthRecord(liftKey: "squat", date: now), StrengthRecord(liftKey: "mobility", date: now)]
        let week = StrengthProgress.thisWeek(records, now: now, firstWeekday: 2, excludedLiftKeys: ["mobility"])
        #expect(week.lifts == 1)
        let lift = StrengthLift(liftKey: "mobility", name: "Mobility")
        lift.countsTowardTraining = false
        let summary = StrengthProgress.summaries(lifts: [lift], records: records).first { $0.liftKey == "mobility" }
        #expect(summary?.countsTowardTraining == false)
    }
}

// MARK: - StrengthBoardCopier Tests

struct StrengthBoardCopierTests {

    private func card(_ name: String, day: Int, order: Int = 0, library: String? = nil, group: String? = nil, offloaded: Bool = false) -> StrengthExercise {
        StrengthExercise(name: name, libraryExerciseID: library, muscleGroup: .chest, weekdayIndex: day,
                         isOffloaded: offloaded, sortOrder: order, plannedSets: 3, plannedReps: 8, groupID: group)
    }

    @Test func aCopyKeepsTheLiftPlanAndGroup() {
        let original = card("Bench", day: 1, library: "barbell-bench-press")
        let copy = StrengthBoardCopier.copy(of: original, toDay: 4, sortOrder: 2)
        #expect(copy.id != original.id)
        #expect(copy.liftKey == original.liftKey, "copies share the lift's history")
        #expect(copy.weekdayIndex == 4)
        #expect(copy.sortOrder == 2)
        #expect(!copy.isOffloaded)
        #expect(copy.plannedSets == 3 && copy.plannedReps == 8)
        let grouped = StrengthBoardCopier.copy(of: card("Chest Press", day: 1, group: "group-chest-press"), toDay: 2, sortOrder: 0)
        #expect(grouped.groupID == "group-chest-press")
    }

    @Test func copyingADayAppendsAndSkipsWhatIsAlreadyPlanned() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let bench = card("Bench", day: 1, order: 0, library: "barbell-bench-press")
        let row = card("Row", day: 1, order: 1, library: "barbell-row")
        let press = card("Chest Press", day: 1, order: 2, group: "group-chest-press")
        let existing = card("Bench", day: 4, order: 0, library: "barbell-bench-press")
        let all = [bench, row, press, existing]
        all.forEach(context.insert)

        let outcome = StrengthBoardCopier.copy([bench, row, press], toDay: 4, all: all, in: context)
        #expect(outcome.copied == ["Row", "Chest Press"])
        #expect(outcome.skipped == ["Bench"])
        let thursday = StrengthBoardPlanner.lane(try context.fetch(FetchDescriptor<StrengthExercise>()), day: 4, offloaded: false)
        #expect(thursday.map(\.name) == ["Bench", "Row", "Chest Press"])
        #expect(thursday.map(\.sortOrder) == [0, 1, 2])
    }

    @Test func aGroupAndALiftAreDifferentPlans() {
        #expect(StrengthBoardCopier.planKey(card("Chest Press", day: 1, group: "g")) != StrengthBoardCopier.planKey(card("Chest Press", day: 1)))
    }

    @Test func messagesSayWhatHappened() {
        #expect(StrengthBoardCopier.message(.init(copied: ["A", "B"], skipped: []), dayName: "Thursday") == "Copied 2 lifts to Thursday")
        #expect(StrengthBoardCopier.message(.init(copied: ["A"], skipped: ["B", "C"]), dayName: "Friday") == "Copied 1 lift to Friday · 2 already there")
        #expect(StrengthBoardCopier.message(.init(copied: [], skipped: ["A"]), dayName: "Monday") == "Nothing new to copy to Monday")
    }
}

// MARK: - MuscleBalance Tests

struct MuscleBalanceTests {

    private let groups = StrengthSlotResolver.byID(MovementGroupCatalog.bundled)
    private let library = MuscleBalance.bundledLibraryByID

    private func card(_ name: String, muscle: MuscleGroup = .other, library id: String? = nil, group: String? = nil, offloaded: Bool = false) -> StrengthExercise {
        StrengthExercise(name: name, libraryExerciseID: id, muscleGroup: muscle, isOffloaded: offloaded, groupID: group)
    }

    @Test func patternsMapToRegions() {
        #expect(MuscleBalance.regions(for: .verticalPush) == [.push])
        #expect(MuscleBalance.regions(for: .hinge) == [.legsBack])
        #expect(MuscleBalance.regions(for: .singleLeg) == [.legsFront, .legsBack])
        #expect(MuscleBalance.regions(for: MovementPattern.core) == [.core])
    }

    @Test func aCardUsesItsGroupThenLibraryPatternThenMuscle() {
        #expect(MuscleBalance.regions(for: card("Squat", group: "group-squat"), groups: groups, library: library) == [.legsFront])
        // Romanian Deadlift is a Hamstrings entry with the hinge pattern.
        #expect(MuscleBalance.regions(for: card("RDL", muscle: .quads, library: "romanian-deadlift"), groups: groups, library: library) == [.legsBack])
        #expect(MuscleBalance.regions(for: card("Curl", muscle: .biceps), groups: groups, library: library) == [.pull])
        #expect(MuscleBalance.regions(for: card("Mystery"), groups: groups, library: library).isEmpty)
    }

    @Test func coverageIgnoresOffloadedCards() {
        let cards = [
            card("Bench", library: "barbell-bench-press"),
            card("Plank", library: "plank"),
            card("Row", library: "barbell-row", offloaded: true),
        ]
        #expect(MuscleBalance.covered(cards, groups: groups, library: library) == [.push, .core])
        #expect(MuscleBalance.covered([], groups: groups, library: library).isEmpty)
    }

    @Test func fullBodyCoversEveryLimbRegion() {
        #expect(MuscleBalance.regions(for: .fullBody) == [.push, .pull, .legsFront, .legsBack])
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

// MARK: - PlacementRules Tests

struct PlacementRulesTests {

    private let groups = StrengthSlotResolver.byID(MovementGroupCatalog.bundled)
    private let library = MuscleBalance.bundledLibraryByID

    /// A week of classes from a compact string, Sunday first: K key, E easy, - rest.
    private func cardio(_ pattern: String) -> [CardioDayClass] {
        pattern.map { $0 == "K" ? .key : $0 == "E" ? .easy : .rest }
    }

    /// Lane loads, Sunday first: L lower, U upper, - empty.
    private func loads(_ pattern: String) -> [LaneLoad] {
        pattern.map { $0 == "L" ? .lower : $0 == "U" ? .upper : .empty }
    }

    @Test func cardioClassesComeOnlyFromTheKeyFlag() {
        let thursday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 7))!
        let tuesday = Calendar.current.date(byAdding: .day, value: -2, to: thursday)!
        let lastWeek = Calendar.current.date(byAdding: .day, value: -7, to: thursday)!
        let intervals = Exercise(name: "Intervals", type: .intervalRun, durationSeconds: 3000, distanceMiles: 6, date: tuesday)
        let key = Exercise(name: "Long", type: .longRun, durationSeconds: 3000, distanceMiles: 12, date: thursday, isKeyWorkout: true)
        let easy = Exercise(name: "Easy", type: .easyRun, durationSeconds: 1800, distanceMiles: 3, date: thursday)
        let old = Exercise(name: "Old", type: .run, durationSeconds: 1800, distanceMiles: 3, date: lastWeek, isKeyWorkout: true)
        let classes = PlacementRules.cardioClasses([intervals, key, easy, old], weekContaining: thursday, firstWeekday: 2)
        #expect(classes[2] == .easy, "an unmarked interval run is not inferred as key")
        #expect(classes[4] == .key, "one key session makes the day key")
        #expect(classes.filter { $0 == .key }.count == 1, "other weeks don't count")
    }

    @Test func lowerBodyComesFromPatternThenMuscle() {
        #expect(PlacementRules.isLowerBody(StrengthExercise(name: "Squat", groupID: "group-squat"), groups: groups, library: library))
        #expect(PlacementRules.isLowerBody(StrengthExercise(name: "RDL", libraryExerciseID: "romanian-deadlift"), groups: groups, library: library))
        #expect(!PlacementRules.isLowerBody(StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press", muscleGroup: .quads), groups: groups, library: library), "pattern beats muscle")
        #expect(PlacementRules.isLowerBody(StrengthExercise(name: "Custom", muscleGroup: .glutes), groups: groups, library: library))
        #expect(!PlacementRules.isLowerBody(StrengthExercise(name: "Plank", libraryExerciseID: "plank"), groups: groups, library: library))
    }

    @Test func laneLoadsIgnoreOffloadedCards() {
        let cards = [
            StrengthExercise(name: "Squat", muscleGroup: .quads, weekdayIndex: 1),
            StrengthExercise(name: "Bench", muscleGroup: .chest, weekdayIndex: 3),
            StrengthExercise(name: "Lunge", muscleGroup: .quads, weekdayIndex: 3, isOffloaded: true),
        ]
        #expect(PlacementRules.laneLoads(cards, groups: groups, library: library) == loads("-L-U---"))
    }

    @Test func theVerdictTableMatchesTheDesign() {
        let week = cardio("-E-K-E-")   // Sun rest, Mon easy, Wed key, Fri easy
        #expect(PlacementRules.verdict(.lower, day: 3, cardio: week, strategy: .stack) == .stack)
        #expect(PlacementRules.verdict(.lower, day: 3, cardio: week, strategy: .liftFree) == .avoid(PlacementRules.keyDayLiftFree))
        #expect(PlacementRules.verdict(.lower, day: 2, cardio: week, strategy: .stack) == .avoid(PlacementRules.dayBeforeKey))
        #expect(PlacementRules.verdict(.lower, day: 5, cardio: week, strategy: .stack) == .good)
        #expect(PlacementRules.verdict(.lower, day: 0, cardio: week, strategy: .stack) == .neutral)
        #expect(PlacementRules.verdict(.upper, day: 2, cardio: week, strategy: .stack) == .good, "upper body is fine anywhere")
    }

    @Test func theDayBeforeWrapsAcrossTheWeek() {
        // A Sunday key session makes Saturday the day before.
        #expect(PlacementRules.verdict(.lower, day: 6, cardio: cardio("K------"), strategy: .stack) == .avoid(PlacementRules.dayBeforeKey))
    }

    @Test func conflictsAddTheSpacingWarning() {
        let result = PlacementRules.conflicts(loads("-LL----"), cardio: cardio("-EE----"), strategy: .stack)
        #expect(result == [2: PlacementRules.tooClose])
        #expect(PlacementRules.conflicts(loads("-L-L---"), cardio: cardio("-------"), strategy: .stack).isEmpty)
    }

    @Test func noKeyDaysMeansNoKeyConflicts() {
        #expect(PlacementRules.conflicts(loads("-L-L-L-"), cardio: cardio("EEEEEEE"), strategy: .stack).isEmpty)
    }

    @Test func theStackCueNeedsKeyLegsAndStack() {
        #expect(PlacementRules.showsStackCue(load: .lower, cardio: .key, strategy: .stack))
        #expect(!PlacementRules.showsStackCue(load: .lower, cardio: .key, strategy: .liftFree))
        #expect(!PlacementRules.showsStackCue(load: .upper, cardio: .key, strategy: .stack))
        #expect(!PlacementRules.showsStackCue(load: .lower, cardio: .easy, strategy: .stack))
    }

    @Test func cardioMarkers() {
        #expect(CardioDayClass.key.marker == "⚡")
        #expect(CardioDayClass.easy.marker == "•")
        #expect(CardioDayClass.rest.marker.isEmpty)
    }
}

// MARK: - WeekArranger Tests

struct WeekArrangerTests {

    private func cardio(_ pattern: String) -> [CardioDayClass] {
        pattern.map { $0 == "K" ? .key : $0 == "E" ? .easy : .rest }
    }

    private func loads(_ pattern: String) -> [LaneLoad] {
        pattern.map { $0 == "L" ? .lower : $0 == "U" ? .upper : .empty }
    }

    @Test func movesLegsOffTheDayBeforeAKeySession() throws {
        // Legs on Tuesday, key long run on Wednesday: one move fixes it.
        let proposal = try #require(WeekArranger.propose(
            loads: loads("--L----"), cardio: cardio("-E-K-E-"), pinned: [], strategy: .stack
        ))
        #expect(proposal.moves.count == 1)
        #expect(proposal.moves[0].from == 2)
        #expect([3, 1, 5].contains(proposal.moves[0].to), "stack on the key day or an easy day")
        #expect(proposal.costAfter < proposal.costBefore)
    }

    @Test func stackStrategyPrefersTheKeyDay() throws {
        let proposal = try #require(WeekArranger.propose(
            loads: loads("--L----"), cardio: cardio("---K---"), pinned: [], strategy: .stack
        ))
        #expect(proposal.moves == [.init(from: 2, to: 3)])
    }

    @Test func liftFreeKeepsLegsOffKeyDays() throws {
        let proposal = try #require(WeekArranger.propose(
            loads: loads("---L---"), cardio: cardio("-E-K-E-"), pinned: [], strategy: .liftFree
        ))
        #expect(proposal.moves.allSatisfy { $0.to != 3 && $0.to != 2 })
    }

    @Test func aWorkingWeekGetsNoProposal() {
        #expect(WeekArranger.propose(loads: loads("-L-U---"), cardio: cardio("-E-K---"), pinned: [], strategy: .stack) == nil)
        #expect(WeekArranger.propose(loads: loads("-------"), cardio: cardio("---K---"), pinned: [], strategy: .stack) == nil)
    }

    @Test func pinnedLanesNeverMove() {
        let proposal = WeekArranger.propose(loads: loads("--L----"), cardio: cardio("---K---"), pinned: [2], strategy: .stack)
        #expect(proposal == nil || proposal!.moves.allSatisfy { $0.from != 2 && $0.to != 2 })
    }

    @Test func applyMovesWholeLanesAndUndoRestoresThem() throws {
        let squat = StrengthExercise(name: "Squat", muscleGroup: .quads, weekdayIndex: 2)
        let parked = StrengthExercise(name: "Calf", muscleGroup: .calves, weekdayIndex: 2, isOffloaded: true)
        let bench = StrengthExercise(name: "Bench", muscleGroup: .chest, weekdayIndex: 5)
        let proposal = try #require(WeekArranger.propose(
            loads: loads("--L--U-"), cardio: cardio("---K-E-"), pinned: [], strategy: .stack
        ))
        let previous = WeekArranger.apply(proposal, to: [squat, parked, bench])
        #expect(squat.weekdayIndex == proposal.destination[2])
        #expect(parked.weekdayIndex == squat.weekdayIndex, "the lane moves intact")
        WeekArranger.undo(previous, cards: [squat, parked, bench])
        let days: [Int] = [squat.weekdayIndex, parked.weekdayIndex, bench.weekdayIndex]
        #expect(days == [2, 2, 5])
    }
}

// MARK: - PlacementDismissals Tests

struct PlacementDismissalsTests {

    private let thursday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 12))!

    @Test func aDismissalLastsTheWeek() {
        let raw = PlacementDismissals.dismiss(day: 2, in: "", now: thursday, firstWeekday: 2)
        #expect(PlacementDismissals.isDismissed(day: 2, in: raw, now: thursday, firstWeekday: 2))
        #expect(!PlacementDismissals.isDismissed(day: 3, in: raw, now: thursday, firstWeekday: 2))
        let nextWeek = Calendar.current.date(byAdding: .day, value: 7, to: thursday)!
        #expect(!PlacementDismissals.isDismissed(day: 2, in: raw, now: nextWeek, firstWeekday: 2))
    }

    @Test func oldWeeksAreDroppedAndRepeatsIgnored() {
        let lastWeek = Calendar.current.date(byAdding: .day, value: -7, to: thursday)!
        var raw = PlacementDismissals.dismiss(day: 1, in: "", now: lastWeek, firstWeekday: 2)
        raw = PlacementDismissals.dismiss(day: 2, in: raw, now: thursday, firstWeekday: 2)
        raw = PlacementDismissals.dismiss(day: 2, in: raw, now: thursday, firstWeekday: 2)
        #expect(raw.split(separator: ",").count == 1)
    }
}

// MARK: - HybridWeek Tests

struct HybridWeekTests {

    /// Thursday 2026-11-26; Monday-start week Nov 23–29.
    private let thursday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 12))!

    private func day(_ dayOfMonth: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: dayOfMonth, hour: 7))!
    }

    private func run(_ dayOfMonth: Int, miles: Double = 5, key: Bool = false, done: Bool = false) -> Exercise {
        Exercise(name: "Run", type: .run, durationSeconds: 1800, distanceMiles: miles, date: day(dayOfMonth),
                 isKeyWorkout: key, workout: done ? Workout(durationSeconds: 1800, distanceMiles: miles) : nil)
    }

    private func card(_ name: String, _ muscle: MuscleGroup, lane: Int) -> StrengthExercise {
        StrengthExercise(name: name, muscleGroup: muscle, weekdayIndex: lane)
    }

    private func strip(_ cardio: [Exercise], _ cards: [StrengthExercise], _ records: [StrengthRecord] = []) -> [HybridDay] {
        HybridWeek.days(cardio: cardio, cards: cards, records: records, groups: [:], now: thursday, firstWeekday: 2)
    }

    @Test func daysFollowTheWeekOrderAndFillBothTracks() {
        let squat = card("Squat", .quads, lane: 2)
        let days = strip([run(24, miles: 6, key: true), run(26, done: true)], [squat, card("Bench", .chest, lane: 4)],
                         [StrengthRecord(liftKey: squat.liftKey, slotID: squat.id, date: day(24))])
        #expect(days.map(\.weekday) == [1, 2, 3, 4, 5, 6, 0], "Monday first")
        let tuesday = days[1]
        #expect(tuesday.cardioCount == 1 && tuesday.hasKey && tuesday.miles == 6)
        #expect(tuesday.liftLoad == .lower && tuesday.liftDone == 1)
        #expect(days[3].cardioDone == 1 && days[3].liftLoad == .upper)
        #expect(HybridWeek.progress(days).done == 2)
        #expect(HybridWeek.progress(days).total == 4)
    }

    @Test func legsBeforeAKeyWorkoutIsHinted() {
        let days = strip([run(25, key: true)], [card("Squat", .quads, lane: 2), card("Row", .back, lane: 4)])
        let hint = HybridWeek.hints(days, records: [], lifts: [], now: thursday).first { $0.kind == .legsBeforeKey }
        #expect(hint?.weekday == 2)
    }

    @Test func unmarkedHardSessionsAreNeverKey() {
        let intervals = Exercise(name: "Intervals", type: .intervalRun, durationSeconds: 3000, distanceMiles: 6, date: day(25))
        let days = strip([intervals], [card("Squat", .quads, lane: 2), card("Row", .back, lane: 4)])
        #expect(!HybridWeek.hints(days, records: [], lifts: [], now: thursday).contains { $0.kind == .legsBeforeKey })
    }

    @Test func fewerThanTwoStrengthDaysIsHinted() {
        let one = strip([], [card("Squat", .quads, lane: 2)])
        #expect(HybridWeek.hints(one, records: [], lifts: [], now: thursday).contains { $0.kind == .strengthFloor })
        let two = strip([], [card("Squat", .quads, lane: 2), card("Bench", .chest, lane: 5)])
        #expect(!HybridWeek.hints(two, records: [], lifts: [], now: thursday).contains { $0.kind == .strengthFloor })
    }

    @Test func sevenTrainingDaysWithoutRestIsHinted() {
        let cardio = (23...29).map { run($0) }
        let days = strip(cardio, [card("Bench", .chest, lane: 1), card("Row", .back, lane: 3)])
        #expect(HybridWeek.hints(days, records: [], lifts: [], now: thursday).contains { $0.kind == .noRecoveryDay })
        let restful = strip(Array(cardio.dropLast()), [card("Bench", .chest, lane: 1), card("Row", .back, lane: 3)])
        #expect(!HybridWeek.hints(restful, records: [], lifts: [], now: thursday).contains { $0.kind == .noRecoveryDay })
    }

    @Test func regionGapsNeedHistoryAndLookBackTwoWeeks() {
        #expect(HybridWeek.untouchedRegions(records: [], lifts: [], now: thursday).isEmpty, "no history, no nagging")
        let recent = [
            StrengthRecord(liftKey: "barbell-bench-press", date: day(20)),
            StrengthRecord(liftKey: "barbell-row", date: day(20)),
            StrengthRecord(liftKey: "back-squat", date: day(20)),
            StrengthRecord(liftKey: "romanian-deadlift", date: day(20)),
            StrengthRecord(liftKey: "plank", date: Calendar.current.date(byAdding: .day, value: -20, to: thursday)!),
        ]
        #expect(HybridWeek.untouchedRegions(records: recent, lifts: [], now: thursday) == [.core])
    }

    @Test func aLiftsRegionsFallBackToItsMuscleGroup() {
        let custom = StrengthLift(liftKey: "name:landmine press", name: "Landmine Press", muscleGroup: .shoulders)
        #expect(HybridWeek.regions(forLiftKey: custom.liftKey, lifts: [custom]) == [.push])
    }

    @Test func aLightWeekRelaxesEverything() {
        let days = strip([], [])
        #expect(!HybridWeek.hints(days, records: [], lifts: [], now: thursday).isEmpty)
        #expect(HybridWeek.hints(days, records: [], lifts: [], now: thursday, isLightWeek: true).isEmpty)
    }

    @Test func hintDismissalsLastTheWeek() {
        let hint = HybridHint(kind: .strengthFloor, weekday: nil, message: "")
        let raw = HintDismissals.dismiss(hint, in: "", now: thursday, firstWeekday: 2)
        #expect(HintDismissals.visible([hint], in: raw, now: thursday, firstWeekday: 2).isEmpty)
        let nextWeek = Calendar.current.date(byAdding: .day, value: 7, to: thursday)!
        #expect(HintDismissals.visible([hint], in: raw, now: nextWeek, firstWeekday: 2) == [hint])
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
}

// MARK: - StrengthTargets Tests

struct StrengthTargetsTests {

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func record(_ value: Double?, daysAgo: Int, light: Bool = false) -> StrengthRecord {
        let record = StrengthRecord(liftKey: "bench", date: now.addingTimeInterval(Double(-daysAgo) * 86_400),
                                    value: value, metric: .weight, measurement: .average)
        record.isLight = light
        return record
    }

    @Test func stepsFollowTheDecidedDefaults() {
        #expect(StrengthTargets.step(metric: .weight, lowerBody: false, useMetricUnits: false) == 5)
        #expect(StrengthTargets.step(metric: .weight, lowerBody: true, useMetricUnits: false) == 10)
        let kg = StrengthTargets.step(metric: .weight, lowerBody: true, useMetricUnits: true)
        #expect(abs(LiftMetric.weight.displayValue(fromStored: kg, metric: true) - 5) < 0.001)
        #expect(StrengthTargets.step(metric: .reps, lowerBody: false, useMetricUnits: false) == 1)
        #expect(StrengthTargets.step(metric: .time, lowerBody: false, useMetricUnits: false) == 15)
    }

    @Test func twoMetSessionsNudgeUp() {
        let records = [record(185, daysAgo: 1), record(190, daysAgo: 4)]
        #expect(StrengthTargets.nudge(target: 185, records: records, since: nil, step: 5, snoozedUntil: nil, now: now) == .up(190))
        #expect(StrengthTargets.nudge(target: 185, records: [record(185, daysAgo: 1)], since: nil, step: 5, snoozedUntil: nil, now: now) == nil, "one is not enough")
        #expect(StrengthTargets.nudge(target: 185, records: [record(185, daysAgo: 1), record(180, daysAgo: 3)], since: nil, step: 5, snoozedUntil: nil, now: now) == nil)
    }

    @Test func threeMissesOfferAStepDown() {
        let records = [record(175, daysAgo: 1), record(180, daysAgo: 3), record(170, daysAgo: 5)]
        #expect(StrengthTargets.nudge(target: 185, records: records, since: nil, step: 5, snoozedUntil: nil, now: now) == .stall(180))
        #expect(StrengthTargets.nudge(target: 5, records: [record(1, daysAgo: 1), record(1, daysAgo: 2), record(1, daysAgo: 3)], since: nil, step: 5, snoozedUntil: nil, now: now) == .stall(5), "never below one step")
    }

    @Test func onlySessionsSinceTheTargetWasSetCount() {
        let records = [record(190, daysAgo: 10), record(190, daysAgo: 12)]
        let setFiveDaysAgo = now.addingTimeInterval(-5 * 86_400)
        #expect(StrengthTargets.nudge(target: 185, records: records, since: setFiveDaysAgo, step: 5, snoozedUntil: nil, now: now) == nil)
    }

    @Test func snoozesLightAndDoneSessionsAreIgnored() {
        let met = [record(190, daysAgo: 1), record(190, daysAgo: 2)]
        #expect(StrengthTargets.nudge(target: 185, records: met, since: nil, step: 5, snoozedUntil: now.addingTimeInterval(86_400), now: now) == nil)
        let mixed = [record(nil, daysAgo: 1), record(150, daysAgo: 2, light: true), record(190, daysAgo: 3), record(190, daysAgo: 4)]
        #expect(StrengthTargets.nudge(target: 185, records: mixed, since: nil, step: 5, snoozedUntil: nil, now: now) == .up(190))
    }

    @Test func lightTargetsScaleAndRoundDownToTheStepper() {
        #expect(StrengthTargets.lightTarget(185, metric: .weight, useMetricUnits: false) == 165, "166.5 → 165")
        #expect(StrengthTargets.lightTarget(10, metric: .reps, useMetricUnits: false) == 9)
        #expect(StrengthTargets.lightTarget(4, metric: .weight, useMetricUnits: false) == 5, "never below one increment")
    }

    @Test func aLightWeekLastsItsWeekOnly() {
        let thursday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 12))!
        let start = thursday.startOfWeek(firstWeekday: 2)
        #expect(StrengthTargets.isLightWeek(start: start, now: thursday, firstWeekday: 2))
        #expect(!StrengthTargets.isLightWeek(start: start, now: thursday.addingTimeInterval(7 * 86_400), firstWeekday: 2))
        #expect(!StrengthTargets.isLightWeek(start: nil, now: thursday, firstWeekday: 2))
    }

    @Test func cardTargetsShowLightValuesWithoutNudges() {
        let card = StrengthExercise(name: "Bench", libraryExerciseID: "bench")
        card.targetValue = 185
        let lift = StrengthLift(liftKey: "bench", name: "Bench")
        lift.defaultMeasurement = .average
        let met = [record(190, daysAgo: 1), record(190, daysAgo: 2)]
        let normal = StrengthTargets.cardTarget(card, lift: lift, records: met, changes: [], lowerBody: false, isLightWeek: false, useMetricUnits: false, now: now)
        #expect(normal == CardTarget(value: 185, metric: .weight, isLight: false, nudge: .up(190)))
        let light = StrengthTargets.cardTarget(card, lift: lift, records: met, changes: [], lowerBody: false, isLightWeek: true, useMetricUnits: false, now: now)
        #expect(light == CardTarget(value: 165, metric: .weight, isLight: true, nudge: nil))
        let group = StrengthExercise(name: "Press", groupID: "group-chest-press")
        group.targetValue = 100
        #expect(StrengthTargets.cardTarget(group, lift: nil, records: [], changes: [], lowerBody: false, isLightWeek: false, useMetricUnits: false, now: now) == nil)
    }

    @Test func weekTargetsFeedPrefill() {
        let card = StrengthExercise(name: "Bench")
        #expect(StrengthTargets.weekTarget(for: card, metric: .weight, isLightWeek: false, useMetricUnits: false) == nil)
        card.targetValue = 200
        #expect(StrengthTargets.weekTarget(for: card, metric: .weight, isLightWeek: true, useMetricUnits: false) == 180)
        let prefill = StrengthPrefill.make(metric: .weight, lift: nil, records: [record(150, daysAgo: 1)], target: 200)
        #expect(prefill.value == 200, "the target wins over the last session")
    }

    @Test func editingLogsChangesAndClearsTheSnooze() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let card = StrengthExercise(name: "Bench", libraryExerciseID: "bench")
        context.insert(card)
        StrengthTargetEditor.snooze(card, now: now)
        #expect(card.nudgeSnoozedUntil == now.addingTimeInterval(14 * 86_400))
        StrengthTargetEditor.setTarget(185, on: card, metric: .weight, in: context, now: now)
        StrengthTargetEditor.setTarget(185, on: card, metric: .weight, in: context, now: now)
        StrengthTargetEditor.setTarget(nil, on: card, metric: .weight, in: context, now: now.addingTimeInterval(60))
        #expect(card.targetValue == nil)
        #expect(card.nudgeSnoozedUntil == nil)
        let changes = try context.fetch(FetchDescriptor<StrengthTargetChange>())
        #expect(changes.count == 2, "an unchanged target isn't logged")
        #expect(StrengthTargets.lastSet(changes, slotID: card.id) == now.addingTimeInterval(60))
        let history = StrengthTargets.history(changes, liftKey: "bench", metric: .weight)
        #expect(history.map(\.value) == [185, nil])
    }

    @Test func newFieldsDefaultSafely() {
        #expect(StrengthExercise(name: "X").targetValue == nil)
        #expect(!StrengthRecord(liftKey: "k").isLight)
        #expect(AppConfiguration().lightWeekStart == nil)
    }

    @Test func plannedLoggingUsesTheTargetAndTagsLight() {
        let card = StrengthExercise(name: "Bench", libraryExerciseID: "bench", weekdayIndex: 4)
        card.targetValue = 200
        let made = PlannedDayLogger.records(for: [card], on: now, lifts: [], records: [record(150, daysAgo: 1)], isLightWeek: true)
        #expect(made.first?.value == 180)
        #expect(made.first?.isLight == true)
    }
}

// MARK: - StrengthLiftKey Tests

struct StrengthLiftKeyTests {

    @Test func libraryIDWins() {
        #expect(StrengthLiftKey.make(libraryID: "barbell-bench-press", name: "Bench") == "barbell-bench-press")
    }

    @Test func unlinkedLiftsKeyByNormalisedName() {
        #expect(StrengthLiftKey.make(libraryID: nil, name: "  Zercher   Squat ") == "name:zercher squat")
        #expect(StrengthLiftKey.make(libraryID: "", name: "Zercher Squat") == "name:zercher squat")
        #expect(StrengthLiftKey.make(libraryID: nil, name: "zercher squat")
            == StrengthLiftKey.make(libraryID: nil, name: "ZERCHER SQUAT"))
    }

    @Test func boardSlotExposesItsLiftKey() {
        #expect(StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press").liftKey == "barbell-bench-press")
        #expect(StrengthExercise(name: "Sled Drag").liftKey == "name:sled drag")
    }
}

// MARK: - StrengthLiftRegistry Tests

struct StrengthLiftRegistryTests {

    @Test func liftForKeyResolvesDuplicatesToTheOldest() {
        let newer = StrengthLift(liftKey: "k", name: "New", createdAt: Date(timeIntervalSince1970: 2_000))
        let older = StrengthLift(liftKey: "k", name: "Old", createdAt: Date(timeIntervalSince1970: 1_000))
        let other = StrengthLift(liftKey: "x", name: "Other", createdAt: Date(timeIntervalSince1970: 0))
        #expect(StrengthLiftRegistry.lift(forKey: "k", in: [newer, other, older])?.name == "Old")
        #expect(StrengthLiftRegistry.lift(forKey: "missing", in: [newer]) == nil)
    }

    @Test func metricFallsBackToWeightWithoutALift() {
        let slot = StrengthExercise(name: "Plank", libraryExerciseID: "plank")
        #expect(StrengthLiftRegistry.metric(for: slot, in: []) == .weight)
        let lift = StrengthLift(liftKey: "plank", name: "Plank", primaryMetric: .time)
        #expect(StrengthLiftRegistry.metric(for: slot, in: [lift]) == .time)
    }

    @Test func findOrCreateIsIdempotentAndKeepsTheExistingMetric() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let slot = StrengthExercise(name: "Plank", libraryExerciseID: "plank", muscleGroup: .core)
        context.insert(slot)
        let first = StrengthLiftRegistry.findOrCreate(for: slot, metric: .time, in: context)
        let second = StrengthLiftRegistry.findOrCreate(for: slot, metric: .reps, in: context)
        #expect(first === second)
        #expect(second.primaryMetric == .time, "metric only seeds a new lift")
        #expect(first.name == "Plank")
        #expect(first.muscleGroup == .core)
        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).count == 1)
        #expect(StrengthLiftRegistry.metric(for: slot, in: context) == .time)
    }

    @Test func contextMetricIsWeightWithoutALift() {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        #expect(StrengthLiftRegistry.metric(for: StrengthExercise(name: "Curl"), in: context) == .weight)
    }

    @Test func recordsAreFilteredByKeyOldestFirst() {
        let newer = StrengthRecord(liftKey: "k", date: Date(timeIntervalSince1970: 2_000), value: 110)
        let older = StrengthRecord(liftKey: "k", date: Date(timeIntervalSince1970: 1_000), value: 100)
        let other = StrengthRecord(liftKey: "x", value: 5)
        #expect(StrengthLiftRegistry.records(forKey: "k", in: [newer, other, older]).map(\.value) == [100, 110])
    }

    @Test func latestByLiftKeyPicksTheMostRecentPerLift() {
        let old = StrengthRecord(liftKey: "k", date: Date(timeIntervalSince1970: 1_000), value: 100)
        let new = StrengthRecord(liftKey: "k", date: Date(timeIntervalSince1970: 3_000), value: 120)
        let x = StrengthRecord(liftKey: "x", date: Date(timeIntervalSince1970: 2_000), value: 5)
        let latest = StrengthLiftRegistry.latestByLiftKey([new, x, old])
        #expect(latest["k"]?.value == 120)
        #expect(latest["x"]?.value == 5)
        #expect(StrengthLiftRegistry.latestByLiftKey([]).isEmpty)
    }

    @Test func twoCardsForTheSameLiftShareOneHistory() {
        let monday = StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press", weekdayIndex: 1)
        let thursday = StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press", weekdayIndex: 4)
        let record = StrengthRecord(liftKey: monday.liftKey, slotID: monday.id, value: 185)
        let latest = StrengthLiftRegistry.latestByLiftKey([record])
        #expect(latest[monday.liftKey] === record)
        #expect(latest[thursday.liftKey] === record)
    }

    @Test func deletingACardKeepsItsRecords() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let slot = StrengthExercise(name: "Deadlift", libraryExerciseID: "deadlift")
        context.insert(slot)
        StrengthLiftRegistry.findOrCreate(for: slot, metric: .weight, in: context)
        context.insert(StrengthRecord(liftKey: slot.liftKey, slotID: slot.id, value: 315))
        try context.save()

        context.delete(slot)
        try context.save()

        let fresh = ModelContext(container)
        #expect(try fresh.fetch(FetchDescriptor<StrengthExercise>()).isEmpty)
        #expect(try fresh.fetch(FetchDescriptor<StrengthLift>()).count == 1)
        let records = try fresh.fetch(FetchDescriptor<StrengthRecord>())
        #expect(records.map(\.value) == [315])

        // Re-adding the lift finds the same history.
        let readded = StrengthExercise(name: "Deadlift", libraryExerciseID: "deadlift", weekdayIndex: 3)
        #expect(StrengthLiftRegistry.records(forKey: readded.liftKey, in: records).count == 1)
    }
}

// MARK: - StrengthRecordDraft Tests

struct StrengthRecordDraftTests {

    @Test func blankValueIsDoneAndSavable() {
        for metric in LiftMetric.allCases {
            let draft = StrengthRecordDraft(metric: metric)
            #expect(draft.entry(useMetricUnits: false) == .done)
            #expect(draft.canSave(useMetricUnits: false))
        }
    }

    @Test func doneRecordHasNoValueOrMeasurement() throws {
        var draft = StrengthRecordDraft(metric: .weight)
        draft.measurement = .average
        let record = try #require(draft.makeRecord(liftKey: "k", slotID: nil, useMetricUnits: false))
        #expect(record.value == nil)
        #expect(record.measurement == nil)
    }

    @Test func recordCarriesLiftKeySlotDateMetricAndTrimmedNotes() throws {
        let slot = UUID()
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        var draft = StrengthRecordDraft(metric: .reps, date: date)
        draft.valueText = "12"
        draft.measurement = .firstSet
        draft.notes = "  strict  "
        let record = try #require(draft.makeRecord(liftKey: "push-up", slotID: slot, useMetricUnits: false))
        #expect(record.liftKey == "push-up")
        #expect(record.slotID == slot)
        #expect(record.date == date)
        #expect(record.metric == .reps)
        #expect(record.value == 12)
        #expect(record.measurement == .firstSet)
        #expect(record.notes == "strict")
    }

    @Test func weightConvertsFromKilogramsAndAcceptsCommaDecimals() {
        var draft = StrengthRecordDraft(metric: .weight)
        draft.valueText = "100"
        guard case .value(let pounds) = draft.entry(useMetricUnits: true) else { Issue.record("expected value"); return }
        #expect(abs(pounds - 220.462) < 0.001)
        draft.valueText = "62,5"
        #expect(draft.entry(useMetricUnits: false) == .value(62.5))
    }

    @Test func distanceConvertsYardsAndMetresToMiles() {
        var draft = StrengthRecordDraft(metric: .distance)
        draft.valueText = "1760"
        #expect(draft.entry(useMetricUnits: false) == .value(1))
        draft.valueText = "20"
        guard case .value(let miles) = draft.entry(useMetricUnits: true) else { Issue.record("expected value"); return }
        #expect(abs(miles - 20 / 1609.344) < 0.000001)
    }

    @Test func invalidTextBlocksSaving() {
        var weight = StrengthRecordDraft(metric: .weight)
        for text in ["abc", "0", "-5"] {
            weight.valueText = text
            #expect(weight.entry(useMetricUnits: false) == .invalid, "\(text)")
            #expect(!weight.canSave(useMetricUnits: false))
            #expect(weight.makeRecord(liftKey: "k", slotID: nil, useMetricUnits: false) == nil)
        }
        var reps = StrengthRecordDraft(metric: .reps)
        reps.valueText = "12.5"
        #expect(reps.entry(useMetricUnits: false) == .invalid, "reps are whole numbers")
    }

    @Test func timeCombinesMinutesAndSeconds() {
        var draft = StrengthRecordDraft(metric: .time)
        draft.minutesText = "1"
        draft.secondsText = "30"
        #expect(draft.entry(useMetricUnits: false) == .value(90))
        draft.minutesText = ""
        draft.secondsText = "90"
        #expect(draft.entry(useMetricUnits: false) == .value(90), "seconds alone may exceed 59")
        draft.minutesText = "2"
        draft.secondsText = ""
        #expect(draft.entry(useMetricUnits: false) == .value(120))
    }

    @Test func timeRejectsOverflowingSecondsZeroAndJunk() {
        var draft = StrengthRecordDraft(metric: .time)
        draft.minutesText = "1"
        draft.secondsText = "75"
        #expect(draft.entry(useMetricUnits: false) == .invalid)
        draft.minutesText = "0"
        draft.secondsText = "0"
        #expect(draft.entry(useMetricUnits: false) == .invalid)
        draft.minutesText = "x"
        draft.secondsText = ""
        #expect(draft.entry(useMetricUnits: false) == .invalid)
    }

    @Test func timeRecordsHaveNoMeasurement() throws {
        var draft = StrengthRecordDraft(metric: .time)
        draft.secondsText = "45"
        draft.measurement = .max
        let record = try #require(draft.makeRecord(liftKey: "plank", slotID: nil, useMetricUnits: false))
        #expect(record.measurement == nil)
    }
}

// MARK: - StrengthExercise Tests

struct StrengthExerciseTests {

    @Test func defaultValues() {
        let exercise = StrengthExercise(name: "Bench Press")
        #expect(exercise.name == "Bench Press")
        #expect(exercise.libraryExerciseID == nil)
        #expect(exercise.muscleGroup == .other)
        #expect(exercise.weekdayIndex == 0)
        #expect(exercise.isOffloaded == false)
        #expect(exercise.sortOrder == 0)
        #expect(exercise.notes == "")
        #expect(exercise.plannedSets == nil)
        #expect(exercise.plannedReps == nil)
        #expect(exercise.plannedSummary == nil)
    }

    @Test func plannedSummaryFormatsSetsByReps() {
        let exercise = StrengthExercise(name: "Bench Press", plannedSets: 3, plannedReps: 8)
        #expect(exercise.plannedSummary == "3×8")
    }

    @Test func plannedSummaryNilWhenEitherFieldMissing() {
        let setsOnly = StrengthExercise(name: "A", plannedSets: 3)
        #expect(setsOnly.plannedSummary == nil)
        let repsOnly = StrengthExercise(name: "B", plannedReps: 8)
        #expect(repsOnly.plannedSummary == nil)
    }

    @Test func plannedFieldsPersistInModelContainer() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        context.insert(StrengthExercise(name: "Front Squat", plannedSets: 5, plannedReps: 5))
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<StrengthExercise>())
        #expect(fetched.first?.plannedSets == 5)
        #expect(fetched.first?.plannedReps == 5)
        #expect(fetched.first?.plannedSummary == "5×5")
    }

    @Test func explicitInitPreservesValues() {
        let exercise = StrengthExercise(
            name: "Back Squat",
            libraryExerciseID: "back-squat",
            muscleGroup: .quads,
            weekdayIndex: 3,
            isOffloaded: true,
            sortOrder: 2,
            notes: "pause reps"
        )
        #expect(exercise.libraryExerciseID == "back-squat")
        #expect(exercise.muscleGroup == .quads)
        #expect(exercise.weekdayIndex == 3)
        #expect(exercise.isOffloaded == true)
        #expect(exercise.sortOrder == 2)
        #expect(exercise.notes == "pause reps")
    }

    @Test func persistsInModelContainer() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let exercise = StrengthExercise(
            name: "Barbell Row",
            libraryExerciseID: "barbell-row",
            muscleGroup: .back,
            weekdayIndex: 5,
            sortOrder: 1
        )
        context.insert(exercise)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<StrengthExercise>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.name == "Barbell Row")
        #expect(fetched.first?.weekdayIndex == 5)
        #expect(fetched.first?.liftKey == "barbell-row")
    }
}

// MARK: - Double+Weight Tests

struct DoubleWeightTests {

    @Test func imperialDisplayIsUnchanged() {
        #expect(185.0.toDisplayWeight(metric: false) == 185.0)
        #expect(185.0.fromDisplayWeight(metric: false) == 185.0)
    }

    @Test func metricConversionRoundTrips() {
        let pounds = 225.0
        let kg = pounds.toDisplayWeight(metric: true)
        #expect(abs(kg - 102.058) < 0.01)
        #expect(abs(kg.fromDisplayWeight(metric: true) - pounds) < 0.0001)
    }

    @Test func formattedWeightDropsDecimalForWholeNumbers() {
        #expect(185.0.formattedWeight(metric: false) == "185 lb")
    }

    @Test func formattedWeightShowsOneDecimalOtherwise() {
        #expect(185.0.formattedWeight(metric: true) == "83.9 kg")
    }
}

// MARK: - LibraryExercise Tests

struct LibraryExerciseTests {

    @Test func decodesFullEntry() throws {
        let json = """
        {
            "id": "test-press",
            "name": "Test Press",
            "description": "A test movement.",
            "muscleGroup": "Chest",
            "secondaryMuscleGroups": ["Triceps", "Shoulders"],
            "equipment": "Barbell",
            "difficulty": "Intermediate"
        }
        """
        let entry = try JSONDecoder().decode(LibraryExercise.self, from: Data(json.utf8))
        #expect(entry.id == "test-press")
        #expect(entry.name == "Test Press")
        #expect(entry.details == "A test movement.")
        #expect(entry.muscleGroup == .chest)
        #expect(entry.secondaryMuscleGroups == [.triceps, .shoulders])
        #expect(entry.equipment == "Barbell")
        #expect(entry.difficulty == "Building") // legacy label normalised
    }

    @Test func secondaryMuscleGroupsDefaultsToEmpty() throws {
        let json = """
        {
            "id": "test-curl",
            "name": "Test Curl",
            "description": "A test curl.",
            "muscleGroup": "Biceps",
            "equipment": "Dumbbells",
            "difficulty": "Beginner"
        }
        """
        let entry = try JSONDecoder().decode(LibraryExercise.self, from: Data(json.utf8))
        #expect(entry.secondaryMuscleGroups.isEmpty)
    }

    @Test func unknownMuscleGroupDecodesAsOther() throws {
        let json = """
        {
            "id": "future-move",
            "name": "Future Move",
            "description": "From a newer server catalog.",
            "muscleGroup": "Neck",
            "equipment": "Machine",
            "difficulty": "Beginner"
        }
        """
        let entry = try JSONDecoder().decode(LibraryExercise.self, from: Data(json.utf8))
        #expect(entry.muscleGroup == .other)
    }

    @Test func primaryMetricDefaultsToWeightWhenOmitted() throws {
        let json = """
        {"id": "a", "name": "A", "description": "", "muscleGroup": "Chest", "equipment": "Barbell", "difficulty": "Beginner"}
        """
        let entry = try JSONDecoder().decode(LibraryExercise.self, from: Data(json.utf8))
        #expect(entry.primaryMetric == .weight)
    }

    @Test func primaryMetricDecodesExplicitValues() throws {
        for metric in LiftMetric.allCases {
            let json = """
            {"id": "a", "name": "A", "description": "", "muscleGroup": "Core", "equipment": "Bodyweight", "difficulty": "Beginner", "primaryMetric": "\(metric.rawValue)"}
            """
            let entry = try JSONDecoder().decode(LibraryExercise.self, from: Data(json.utf8))
            #expect(entry.primaryMetric == metric)
        }
    }

    @Test func unknownPrimaryMetricDecodesAsWeight() throws {
        let json = """
        {"id": "a", "name": "A", "description": "", "muscleGroup": "Core", "equipment": "Bodyweight", "difficulty": "Beginner", "primaryMetric": "calories"}
        """
        let entry = try JSONDecoder().decode(LibraryExercise.self, from: Data(json.utf8))
        #expect(entry.primaryMetric == .weight)
    }

    @Test func bundledCatalogDeclaresNonWeightMetrics() async throws {
        let entries = try await BundledExerciseLibraryProvider().loadExercises()
        let byName = Dictionary(entries.map { ($0.name, $0.primaryMetric) }, uniquingKeysWith: { first, _ in first })
        #expect(byName["Barbell Bench Press"] == .weight)
        #expect(byName["Weighted Dip"] == .weight)
        #expect(byName["Push-Up"] == .reps)
        #expect(byName["Pull-Up"] == .reps)
        #expect(byName["Plank"] == .time)
        #expect(byName["Side Plank"] == .time)
        #expect(byName["Sled Push"] == .distance)
    }
}

// MARK: - Bundled Exercise Library Tests

/// Guards the bundled strength catalog as it grows: every entry decodes into
/// a real muscle group, level, pattern and metric, and no id or name repeats.
struct BundledExerciseLibraryTests {

    /// The raw JSON objects, for checking values the tolerant decoder would
    /// otherwise quietly drop.
    private func rawEntries() throws -> [[String: Any]] {
        let url = try #require(Bundle.main.url(forResource: "StrengthExerciseLibrary", withExtension: "json"))
        let data = try Data(contentsOf: url)
        return try #require(try JSONSerialization.jsonObject(with: data) as? [[String: Any]])
    }

    @Test func decodesEveryEntryAndOffersAWideChoice() throws {
        let library = MovementGroupCatalog.bundledLibrary
        #expect(library.count == (try rawEntries()).count, "every raw entry decodes")
        #expect(library.count >= 200)
    }

    @Test func idsAndNamesAreUnique() {
        let library = MovementGroupCatalog.bundledLibrary
        #expect(Set(library.map(\.id)).count == library.count)
        #expect(Set(library.map { $0.name.lowercased() }).count == library.count)
    }

    @Test func everyEntryHasARealMuscleGroup() {
        let library = MovementGroupCatalog.bundledLibrary
        #expect(library.allSatisfy { $0.muscleGroup != .other })
        #expect(library.allSatisfy { !$0.secondaryMuscleGroups.contains(.other) })
        #expect(Set(library.map(\.muscleGroup)) == Set(MuscleGroup.allCases.filter { $0 != .other }))
    }

    @Test func everyLevelIsACurrentLabel() throws {
        let labels = Set(ExerciseDifficulty.allCases.map(\.rawValue))
        for entry in try rawEntries() {
            let raw = try #require(entry["difficulty"] as? String)
            #expect(labels.contains(raw), "\(entry["id"] ?? "?") has level \(raw)")
        }
    }

    @Test func noPatternOrMetricIsSilentlyDropped() throws {
        for entry in try rawEntries() {
            let id = entry["id"] as? String ?? "?"
            if let pattern = entry["pattern"] as? String {
                #expect(MovementPattern(rawValue: pattern) != nil, "\(id) has unknown pattern \(pattern)")
            }
            if let metric = entry["primaryMetric"] as? String {
                #expect(LiftMetric(rawValue: metric) != nil, "\(id) has unknown metric \(metric)")
            }
        }
    }

    @Test func foundationalStaysTheLargestLevel() {
        let counts = Dictionary(grouping: MovementGroupCatalog.bundledLibrary, by: \.difficultyLevel).mapValues(\.count)
        let foundational = counts[.foundational] ?? 0
        #expect(foundational > (counts[.building] ?? 0))
        #expect(foundational > (counts[.challenging] ?? 0))
    }

    @Test func everyBundledGroupMemberStillResolves() throws {
        let url = try #require(Bundle.main.url(forResource: "StrengthMovementGroups", withExtension: "json"))
        let definitions = try JSONDecoder().decode([BundledMovementGroup].self, from: Data(contentsOf: url))
        let ids = Set(MovementGroupCatalog.bundledLibrary.map(\.id))
        for definition in definitions {
            for member in definition.memberIDs {
                #expect(ids.contains(member), "\(definition.id) member \(member) is missing")
            }
        }
    }
}

// MARK: - ExerciseDifficulty Tests

struct ExerciseDifficultyTests {

    @Test func currentLabelsReadAsThemselves() {
        for level in ExerciseDifficulty.allCases {
            #expect(ExerciseDifficulty(label: level.rawValue) == level)
        }
    }

    @Test func legacyLabelsMapOntoTheNewLevels() {
        #expect(ExerciseDifficulty(label: "Beginner") == .foundational)
        #expect(ExerciseDifficulty(label: "Intermediate") == .building)
        #expect(ExerciseDifficulty(label: "Advanced") == .challenging)
    }

    @Test func matchingIgnoresCaseAndWhitespace() {
        #expect(ExerciseDifficulty(label: " challenging ") == .challenging)
        #expect(ExerciseDifficulty(label: "ADVANCED") == .challenging)
    }

    @Test func unknownLabelsAreFoundational() {
        #expect(ExerciseDifficulty(label: "Expert") == .foundational)
        #expect(ExerciseDifficulty(label: "") == .foundational)
    }

    @Test func orderAndSummaries() {
        #expect(ExerciseDifficulty.allCases.map(\.rawValue) == ["Foundational", "Building", "Challenging"])
        for level in ExerciseDifficulty.allCases {
            #expect(!level.summary.isEmpty)
        }
    }

    @Test func libraryEntryInitNormalisesLegacyLabels() {
        let entry = LibraryExercise(id: "a", name: "A", details: "", muscleGroup: .chest, equipment: "", difficulty: "Advanced")
        #expect(entry.difficulty == "Challenging")
        #expect(entry.difficultyLevel == .challenging)
    }
}

// MARK: - UserLibraryExercise Tests

struct UserLibraryExerciseTests {

    @Test func defaultValues() {
        let exercise = UserLibraryExercise(name: "Weighted Dips")
        #expect(exercise.id.hasPrefix(UserLibraryExercise.idPrefix))
        #expect(exercise.name == "Weighted Dips")
        #expect(exercise.details == "")
        #expect(exercise.muscleGroup == .other)
        #expect(exercise.secondaryMuscleGroups.isEmpty)
        #expect(exercise.equipment == "")
        #expect(exercise.difficulty == "Foundational")
        #expect(exercise.primaryMetric == .weight)
    }

    @Test func primaryMetricIsSetAndMappedToTheLibraryEntry() {
        let exercise = UserLibraryExercise(name: "Farmer Carry", primaryMetric: .distance)
        #expect(exercise.primaryMetric == .distance)
        #expect(exercise.libraryEntry.primaryMetric == .distance)
        exercise.primaryMetric = .time
        #expect(exercise.libraryEntry.primaryMetric == .time)
    }

    @Test func primaryMetricPersists() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        context.insert(UserLibraryExercise(name: "L-Sit", primaryMetric: .time))
        try context.save()
        let fetched = try ModelContext(container).fetch(FetchDescriptor<UserLibraryExercise>())
        #expect(fetched.first?.primaryMetric == .time)
    }

    @Test func generatedIDsAreUnique() {
        let first = UserLibraryExercise(name: "A")
        let second = UserLibraryExercise(name: "A")
        #expect(first.id != second.id)
    }

    @Test func explicitInitPreservesValues() {
        let exercise = UserLibraryExercise(
            name: "Landmine Press",
            details: "Press the barbell end from the shoulder.",
            muscleGroup: .shoulders,
            secondaryMuscleGroups: [.triceps, .core],
            equipment: "Barbell",
            difficulty: "Intermediate"
        )
        #expect(exercise.name == "Landmine Press")
        #expect(exercise.details == "Press the barbell end from the shoulder.")
        #expect(exercise.muscleGroup == .shoulders)
        #expect(exercise.secondaryMuscleGroups == [.triceps, .core])
        #expect(exercise.equipment == "Barbell")
        #expect(exercise.difficulty == "Intermediate") // legacy rows keep their stored label…
        #expect(exercise.difficultyLevel == .building)  // …and read as the new level
    }

    @Test func secondaryMuscleGroupsRoundTripThroughBackingData() {
        let exercise = UserLibraryExercise(name: "Zercher Squat")
        exercise.secondaryMuscleGroups = [.core, .glutes]
        #expect(exercise.secondaryMuscleGroups == [.core, .glutes])
        exercise.secondaryMuscleGroups = []
        #expect(exercise.secondaryMuscleGroups.isEmpty)
    }

    @Test func libraryEntryMapsAllFields() {
        let exercise = UserLibraryExercise(
            name: "Landmine Press",
            details: "Press the barbell end from the shoulder.",
            muscleGroup: .shoulders,
            secondaryMuscleGroups: [.triceps],
            equipment: "Barbell",
            difficulty: "Advanced"
        )
        let entry = exercise.libraryEntry
        #expect(entry.id == exercise.id)
        #expect(entry.name == "Landmine Press")
        #expect(entry.details == "Press the barbell end from the shoulder.")
        #expect(entry.muscleGroup == .shoulders)
        #expect(entry.secondaryMuscleGroups == [.triceps])
        #expect(entry.equipment == "Barbell")
        #expect(entry.difficulty == "Challenging")
    }

    @Test func persistsInModelContainer() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let exercise = UserLibraryExercise(
            name: "Sled Push",
            details: "Drive the sled forward.",
            muscleGroup: .quads,
            secondaryMuscleGroups: [.glutes, .calves],
            equipment: "Sled",
            difficulty: "Intermediate"
        )
        context.insert(exercise)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<UserLibraryExercise>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.name == "Sled Push")
        #expect(fetched.first?.muscleGroup == .quads)
        #expect(fetched.first?.secondaryMuscleGroups == [.glutes, .calves])
        #expect(fetched.first?.equipment == "Sled")
    }

    @Test func isUserCreatedDetectsPrefix() {
        let user = UserLibraryExercise(name: "Custom Move")
        #expect(user.libraryEntry.isUserCreated)
        let bundled = LibraryExercise(
            id: "barbell-bench-press", name: "Barbell Bench Press", details: "d",
            muscleGroup: .chest, equipment: "Barbell", difficulty: "Intermediate"
        )
        #expect(!bundled.isUserCreated)
    }
}

// MARK: - Exercise Library Provider Tests

/// Test double returning a fixed list of entries, or throwing.
private struct FixedLibraryProvider: ExerciseLibraryProvider {
    let entries: [LibraryExercise]
    var shouldThrow = false

    func loadExercises() async throws -> [LibraryExercise] {
        if shouldThrow { throw ExerciseLibraryError.missingBundledCatalog }
        return entries
    }
}

struct ExerciseLibraryProviderTests {

    /// Helper building a minimal library entry.
    private func entry(id: String, name: String) -> LibraryExercise {
        LibraryExercise(
            id: id, name: name, details: "d",
            muscleGroup: .chest, equipment: "Barbell", difficulty: "Beginner"
        )
    }

    @Test func bundledCatalogLoadsAtLeastOneHundredUniqueExercises() async throws {
        let provider = BundledExerciseLibraryProvider()
        let exercises = try await provider.loadExercises()
        #expect(exercises.count >= 100)
        let ids = Set(exercises.map(\.id))
        #expect(ids.count == exercises.count, "library ids must be unique")
        for exercise in exercises {
            #expect(!exercise.name.isEmpty)
            #expect(!exercise.details.isEmpty)
            #expect(exercise.muscleGroup != .other, "bundled entries should have a known muscle group")
            #expect(!exercise.id.hasPrefix(UserLibraryExercise.idPrefix), "bundled ids must never collide with user entries")
        }
    }

    @Test func missingBundledCatalogThrows() async {
        let provider = BundledExerciseLibraryProvider(resourceName: "DoesNotExist")
        await #expect(throws: ExerciseLibraryError.missingBundledCatalog) {
            _ = try await provider.loadExercises()
        }
    }

    @Test func compositeMergesLaterProvidersOverEarlier() async throws {
        let bundled = FixedLibraryProvider(entries: [
            entry(id: "a", name: "Bundled A"),
            entry(id: "b", name: "Bundled B"),
        ])
        let server = FixedLibraryProvider(entries: [
            entry(id: "b", name: "Server B Override"),
            entry(id: "c", name: "Server C"),
        ])
        let composite = CompositeExerciseLibraryProvider(providers: [bundled, server])
        let merged = try await composite.loadExercises()
        #expect(merged.count == 3)
        #expect(merged.first(where: { $0.id == "b" })?.name == "Server B Override")
    }

    @Test func compositeSkipsFailingProviders() async throws {
        let good = FixedLibraryProvider(entries: [entry(id: "a", name: "A")])
        let bad = FixedLibraryProvider(entries: [], shouldThrow: true)
        let composite = CompositeExerciseLibraryProvider(providers: [good, bad])
        let merged = try await composite.loadExercises()
        #expect(merged.count == 1)
    }

    @Test func userLocalProviderReturnsEmptyForFreshStore() async throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let provider = UserLocalExerciseLibraryProvider(container: container)
        let exercises = try await provider.loadExercises()
        #expect(exercises.isEmpty)
    }

    @Test func userLocalProviderReturnsMappedEntries() async throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        context.insert(UserLibraryExercise(name: "Sled Push", muscleGroup: .quads, equipment: "Sled"))
        context.insert(UserLibraryExercise(name: "Landmine Press", muscleGroup: .shoulders))
        try context.save()

        let provider = UserLocalExerciseLibraryProvider(container: container)
        let exercises = try await provider.loadExercises()
        #expect(exercises.count == 2)
        let names = Set(exercises.map(\.name))
        #expect(names == ["Sled Push", "Landmine Press"])
        let allUserCreated = exercises.allSatisfy(\.isUserCreated)
        #expect(allUserCreated)
        let sledPush = exercises.first(where: { $0.name == "Sled Push" })
        #expect(sledPush?.muscleGroup == .quads)
        #expect(sledPush?.equipment == "Sled")
    }

    @Test func compositeMergesBundledAndUserEntries() async throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        context.insert(UserLibraryExercise(name: "Custom Carry", muscleGroup: .forearms))
        try context.save()

        let bundled = FixedLibraryProvider(entries: [entry(id: "a", name: "Bundled A")])
        let composite = CompositeExerciseLibraryProvider(providers: [
            bundled,
            UserLocalExerciseLibraryProvider(container: container),
        ])
        let merged = try await composite.loadExercises()
        let names = merged.map(\.name)
        #expect(names == ["Bundled A", "Custom Carry"], "merged entries sort by name")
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

// MARK: - StrengthBoardPlanner Tests

struct StrengthBoardPlannerTests {

    /// Builds a board exercise in a specific lane position.
    private func exercise(_ name: String, day: Int, offloaded: Bool = false, order: Int) -> StrengthExercise {
        StrengthExercise(name: name, weekdayIndex: day, isOffloaded: offloaded, sortOrder: order)
    }

    @Test func laneFiltersAndSortsByOrder() {
        let a = exercise("A", day: 1, order: 1)
        let b = exercise("B", day: 1, order: 0)
        let other = exercise("C", day: 2, order: 0)
        let offloaded = exercise("D", day: 1, offloaded: true, order: 0)
        let lane = StrengthBoardPlanner.lane([a, b, other, offloaded], day: 1, offloaded: false)
        #expect(lane.map(\.name) == ["B", "A"])
    }

    @Test func nextSortOrderAppendsAfterLast() {
        let a = exercise("A", day: 1, order: 0)
        let b = exercise("B", day: 1, order: 1)
        #expect(StrengthBoardPlanner.nextSortOrder([a, b], day: 1, offloaded: false) == 2)
        #expect(StrengthBoardPlanner.nextSortOrder([a, b], day: 4, offloaded: false) == 0)
    }

    @Test func reorderWithinLaneInsertsBeforeTarget() {
        let a = exercise("A", day: 1, order: 0)
        let b = exercise("B", day: 1, order: 1)
        let c = exercise("C", day: 1, order: 2)
        let all = [a, b, c]
        // Move C before A: expect C, A, B
        StrengthBoardPlanner.move(c, toDay: 1, offloaded: false, before: a, in: all)
        let lane = StrengthBoardPlanner.lane(all, day: 1, offloaded: false)
        #expect(lane.map(\.name) == ["C", "A", "B"])
        #expect(lane.map(\.sortOrder) == [0, 1, 2])
    }

    @Test func moveWithoutTargetAppendsAtEnd() {
        let a = exercise("A", day: 1, order: 0)
        let b = exercise("B", day: 1, order: 1)
        let all = [a, b]
        StrengthBoardPlanner.move(a, toDay: 1, offloaded: false, before: nil, in: all)
        let lane = StrengthBoardPlanner.lane(all, day: 1, offloaded: false)
        #expect(lane.map(\.name) == ["B", "A"])
    }

    @Test func moveAcrossDaysUpdatesWeekdayIndex() {
        let a = exercise("A", day: 1, order: 0)
        let b = exercise("B", day: 3, order: 0)
        let all = [a, b]
        StrengthBoardPlanner.move(a, toDay: 3, offloaded: false, before: b, in: all)
        #expect(a.weekdayIndex == 3)
        let lane = StrengthBoardPlanner.lane(all, day: 3, offloaded: false)
        #expect(lane.map(\.name) == ["A", "B"])
        #expect(StrengthBoardPlanner.lane(all, day: 1, offloaded: false).isEmpty)
    }

    @Test func moveToOffloadedSectionSetsFlag() {
        let a = exercise("A", day: 2, order: 0)
        let held = exercise("H", day: 2, offloaded: true, order: 0)
        let all = [a, held]
        StrengthBoardPlanner.move(a, toDay: 2, offloaded: true, before: nil, in: all)
        #expect(a.isOffloaded == true)
        let lane = StrengthBoardPlanner.lane(all, day: 2, offloaded: true)
        #expect(lane.map(\.name) == ["H", "A"])
        #expect(StrengthBoardPlanner.lane(all, day: 2, offloaded: false).isEmpty)
    }

    @Test func moveBackToActiveFromOffloaded() {
        let a = exercise("A", day: 2, offloaded: true, order: 0)
        let all = [a]
        StrengthBoardPlanner.move(a, toDay: 2, offloaded: false, before: nil, in: all)
        #expect(a.isOffloaded == false)
        #expect(StrengthBoardPlanner.lane(all, day: 2, offloaded: false).map(\.name) == ["A"])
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

    @Test func hatchFillCoversTheRectWithEvenlySpacedLines() {
        let path = HatchFill(spacing: 5).path(in: CGRect(x: 0, y: 0, width: 40, height: 10))
        #expect(!path.isEmpty)
        #expect(HatchFill(spacing: 0).path(in: CGRect(x: 0, y: 0, width: 40, height: 10)).isEmpty)
    }
}

// MARK: - ExerciseLibraryFilter Tests

struct ExerciseLibraryFilterTests {

    /// Builds a library entry with only the fields the filter reads.
    private func entry(
        _ name: String,
        group: MuscleGroup,
        equipment: String = "Barbell"
    ) -> LibraryExercise {
        LibraryExercise(
            id: name.lowercased().replacingOccurrences(of: " ", with: "-"),
            name: name,
            details: "A movement.",
            muscleGroup: group,
            equipment: equipment,
            difficulty: "Intermediate"
        )
    }

    private var catalog: [LibraryExercise] {
        [
            entry("Bench Press", group: .chest),
            entry("Cable Fly", group: .chest, equipment: "Cable"),
            entry("Barbell Row", group: .back),
            entry("Hammer Curl", group: .biceps, equipment: "Dumbbells"),
        ]
    }

    // MARK: matches

    @Test func emptySearchAndNoGroupMatchesEverything() {
        for candidate in catalog {
            #expect(ExerciseLibraryFilter.matches(candidate, searchText: "", group: nil))
        }
    }

    @Test func searchMatchesNameCaseInsensitively() {
        let bench = entry("Bench Press", group: .chest)
        #expect(ExerciseLibraryFilter.matches(bench, searchText: "bench", group: nil))
        #expect(ExerciseLibraryFilter.matches(bench, searchText: "PRESS", group: nil))
        #expect(ExerciseLibraryFilter.matches(bench, searchText: "squat", group: nil) == false)
    }

    @Test func searchMatchesMuscleGroupAndEquipment() {
        let curl = entry("Hammer Curl", group: .biceps, equipment: "Dumbbells")
        #expect(ExerciseLibraryFilter.matches(curl, searchText: "biceps", group: nil))
        #expect(ExerciseLibraryFilter.matches(curl, searchText: "dumbbell", group: nil))
    }

    @Test func groupFilterRestrictsToPrimaryMuscleGroup() {
        let bench = entry("Bench Press", group: .chest)
        #expect(ExerciseLibraryFilter.matches(bench, searchText: "", group: .chest))
        #expect(ExerciseLibraryFilter.matches(bench, searchText: "", group: .back) == false)
    }

    @Test func searchAndGroupFilterCombineAsAnd() {
        let bench = entry("Bench Press", group: .chest)
        #expect(ExerciseLibraryFilter.matches(bench, searchText: "bench", group: .chest))
        #expect(ExerciseLibraryFilter.matches(bench, searchText: "bench", group: .back) == false)
        #expect(ExerciseLibraryFilter.matches(bench, searchText: "row", group: .chest) == false)
    }

    // MARK: grouped

    @Test func groupedFollowsMuscleGroupCaseOrderAndSortsByName() {
        let sections = ExerciseLibraryFilter.grouped(catalog, searchText: "", group: nil)
        #expect(sections.map(\.group) == [.chest, .back, .biceps])
        #expect(sections[0].entries.map(\.name) == ["Bench Press", "Cable Fly"])
    }

    @Test func groupedDropsEmptyGroups() {
        let sections = ExerciseLibraryFilter.grouped(catalog, searchText: "", group: nil)
        #expect(sections.contains { $0.group == .quads } == false)
        #expect(sections.allSatisfy { !$0.entries.isEmpty })
    }

    @Test func groupedWithGroupFilterReturnsOnlyThatSection() {
        let sections = ExerciseLibraryFilter.grouped(catalog, searchText: "", group: .chest)
        #expect(sections.count == 1)
        #expect(sections[0].group == .chest)
        #expect(sections[0].entries.count == 2)
    }

    @Test func groupedAppliesSearchWithinGroupFilter() {
        let sections = ExerciseLibraryFilter.grouped(catalog, searchText: "fly", group: .chest)
        #expect(sections.count == 1)
        #expect(sections[0].entries.map(\.name) == ["Cable Fly"])
    }

    @Test func groupedReturnsNothingWhenFilterAndSearchDisagree() {
        #expect(ExerciseLibraryFilter.grouped(catalog, searchText: "row", group: .chest).isEmpty)
    }

    @Test func groupedOnEmptyCatalog() {
        #expect(ExerciseLibraryFilter.grouped([], searchText: "", group: nil).isEmpty)
    }

    // MARK: availableGroups

    @Test func availableGroupsAreDeduplicatedAndOrdered() {
        #expect(ExerciseLibraryFilter.availableGroups(catalog) == [.chest, .back, .biceps])
    }

    @Test func availableGroupsOnEmptyCatalog() {
        #expect(ExerciseLibraryFilter.availableGroups([]).isEmpty)
    }
}

// MARK: - StrengthPlanDraft Tests

struct StrengthPlanDraftTests {

    @Test func defaultDraftIsPlannedOnCommonStructure() {
        let draft = StrengthPlanDraft()
        #expect(draft.isPlanned)
        #expect(draft.sets == 3)
        #expect(draft.reps == 8)
        #expect(draft.plannedSets == 3)
        #expect(draft.plannedReps == 8)
        #expect(draft.summary == "3×8")
    }

    @Test func explicitValuesArePlanned() {
        let draft = StrengthPlanDraft(sets: 5, reps: 5)
        #expect(draft.isPlanned)
        #expect(draft.plannedSets == 5)
        #expect(draft.plannedReps == 5)
        #expect(draft.summary == "5×5")
    }

    @Test func seedingFromStoredPlan() {
        let draft = StrengthPlanDraft(plannedSets: 4, plannedReps: 12)
        #expect(draft.isPlanned)
        #expect(draft.sets == 4)
        #expect(draft.reps == 12)
    }

    @Test func seedingFromMissingPlanStartsSwitchedOffOnDefaults() {
        let draft = StrengthPlanDraft(plannedSets: nil, plannedReps: nil)
        #expect(draft.isPlanned == false)
        #expect(draft.sets == StrengthPlanDraft.defaultSets)
        #expect(draft.reps == StrengthPlanDraft.defaultReps)
        #expect(draft.plannedSets == nil)
        #expect(draft.plannedReps == nil)
        #expect(draft.summary == nil)
    }

    @Test func partialStoredPlanReadsAsNoPlan() {
        #expect(StrengthPlanDraft(plannedSets: 3, plannedReps: nil).isPlanned == false)
        #expect(StrengthPlanDraft(plannedSets: nil, plannedReps: 8).isPlanned == false)
    }

    @Test func switchingOffKeepsStepperValuesButClearsPlan() {
        var draft = StrengthPlanDraft(sets: 4, reps: 12)
        draft.isPlanned = false
        #expect(draft.sets == 4)
        #expect(draft.reps == 12)
        #expect(draft.plannedSets == nil)
        #expect(draft.plannedReps == nil)
    }

    @Test func applyWritesPlanOntoExercise() {
        let exercise = StrengthExercise(name: "Back Squat")
        StrengthPlanDraft(sets: 5, reps: 3).apply(to: exercise)
        #expect(exercise.plannedSets == 5)
        #expect(exercise.plannedReps == 3)
        #expect(exercise.plannedSummary == "5×3")
    }

    @Test func applyClearsPlanWhenSwitchedOff() {
        let exercise = StrengthExercise(name: "Back Squat", plannedSets: 3, plannedReps: 8)
        var draft = StrengthPlanDraft(plannedSets: 3, plannedReps: 8)
        draft.isPlanned = false
        draft.apply(to: exercise)
        #expect(exercise.plannedSets == nil)
        #expect(exercise.plannedReps == nil)
        #expect(exercise.plannedSummary == nil)
    }

    @Test func stepperRangesMatchTheEditor() {
        #expect(StrengthPlanDraft.setsRange == 1...20)
        #expect(StrengthPlanDraft.repsRange == 1...100)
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

// MARK: - Today Training Tests

struct TodayTrainingTests {

    private func makeDate(
        year: Int = 2026, month: Int = 4, day: Int, hour: Int = 7, minute: Int = 0
    ) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        return Calendar.current.date(from: components)!
    }

    private func makeExercise(
        on date: Date,
        name: String = "Run",
        recorded: Bool = false
    ) -> Exercise {
        Exercise(
            name: name,
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: date,
            workout: recorded
                ? Workout(durationSeconds: 1800, distanceMiles: 3.0)
                : nil
        )
    }

    private func makeStrength(
        name: String,
        weekdayIndex: Int,
        sortOrder: Int = 0,
        offloaded: Bool = false
    ) -> StrengthExercise {
        StrengthExercise(
            name: name,
            weekdayIndex: weekdayIndex,
            isOffloaded: offloaded,
            sortOrder: sortOrder
        )
    }

    // MARK: aerobic

    @Test func aerobicReturnsOnlyTheGivenDay() {
        let today = makeDate(day: 8)
        let all = [
            makeExercise(on: makeDate(day: 7), name: "Yesterday"),
            makeExercise(on: today, name: "Today"),
            makeExercise(on: makeDate(day: 9), name: "Tomorrow"),
        ]
        #expect(TodayTraining.aerobic(all, on: today).map(\.name) == ["Today"])
    }

    @Test func aerobicMatchesAcrossTheWholeCalendarDay() {
        // A session at 23:59 is still today; midnight tomorrow is not.
        let lateToday = makeDate(day: 8, hour: 23, minute: 59)
        let midnightTomorrow = makeDate(day: 9, hour: 0, minute: 0)
        let all = [
            makeExercise(on: makeDate(day: 8, hour: 0), name: "Midnight"),
            makeExercise(on: lateToday, name: "Late"),
            makeExercise(on: midnightTomorrow, name: "Tomorrow"),
        ]
        let names = TodayTraining.aerobic(all, on: makeDate(day: 8, hour: 12)).map(\.name)
        #expect(names == ["Midnight", "Late"])
    }

    @Test func aerobicPutsUnrecordedBeforeRecorded() {
        let morning = makeDate(day: 8, hour: 6)
        let evening = makeDate(day: 8, hour: 18)
        let all = [
            makeExercise(on: morning, name: "Recorded Morning", recorded: true),
            makeExercise(on: evening, name: "Planned Evening"),
        ]
        // The actionable one leads even though it is later in the day.
        #expect(TodayTraining.aerobic(all, on: morning).map(\.name)
            == ["Planned Evening", "Recorded Morning"])
    }

    @Test func aerobicOrdersWithinEachGroupByTimeOfDay() {
        let all = [
            makeExercise(on: makeDate(day: 8, hour: 18), name: "Planned Late"),
            makeExercise(on: makeDate(day: 8, hour: 6), name: "Planned Early"),
            makeExercise(on: makeDate(day: 8, hour: 20), name: "Recorded Late", recorded: true),
            makeExercise(on: makeDate(day: 8, hour: 8), name: "Recorded Early", recorded: true),
        ]
        #expect(TodayTraining.aerobic(all, on: makeDate(day: 8)).map(\.name) == [
            "Planned Early", "Planned Late", "Recorded Early", "Recorded Late",
        ])
    }

    @Test func aerobicIsEmptyForAnEmptyInput() {
        #expect(TodayTraining.aerobic([], on: makeDate(day: 8)).isEmpty)
    }

    @Test func aerobicIsEmptyWhenNothingFallsOnTheDay() {
        let all = [makeExercise(on: makeDate(day: 1))]
        #expect(TodayTraining.aerobic(all, on: makeDate(day: 8)).isEmpty)
    }

    // MARK: strength

    @Test func strengthReturnsTheDaysLaneInBoardOrder() {
        // 2026-04-08 is a Wednesday → weekdayIndex 3.
        let wednesday = makeDate(day: 8)
        #expect(wednesday.weekdayIndex == 3)
        let all = [
            makeStrength(name: "Second", weekdayIndex: 3, sortOrder: 1),
            makeStrength(name: "First", weekdayIndex: 3, sortOrder: 0),
            makeStrength(name: "Other Day", weekdayIndex: 4, sortOrder: 0),
        ]
        #expect(TodayTraining.strength(all, on: wednesday).map(\.name) == ["First", "Second"])
    }

    @Test func strengthExcludesOffloadedExercises() {
        let wednesday = makeDate(day: 8)
        let all = [
            makeStrength(name: "Active", weekdayIndex: 3, sortOrder: 0),
            makeStrength(name: "Offloaded", weekdayIndex: 3, sortOrder: 1, offloaded: true),
        ]
        #expect(TodayTraining.strength(all, on: wednesday).map(\.name) == ["Active"])
    }

    @Test func strengthIgnoresTimeOfDay() {
        let all = [makeStrength(name: "Bench", weekdayIndex: 3)]
        for hour in [0, 12, 23] {
            let day = makeDate(day: 8, hour: hour)
            #expect(TodayTraining.strength(all, on: day).map(\.name) == ["Bench"])
        }
    }

    @Test func strengthIsEmptyForAnEmptyInput() {
        #expect(TodayTraining.strength([], on: makeDate(day: 8)).isEmpty)
    }

    @Test func strengthIsEmptyWhenTheLaneIsAnotherDay() {
        let all = [makeStrength(name: "Monday Squat", weekdayIndex: 1)]
        #expect(TodayTraining.strength(all, on: makeDate(day: 8)).isEmpty)
    }

    // MARK: emptiness

    @Test func isEmptyOnlyWhenBothAreEmpty() {
        let exercise = makeExercise(on: makeDate(day: 8))
        let lift = makeStrength(name: "Bench", weekdayIndex: 3)
        #expect(TodayTraining.isEmpty(aerobic: [], strength: []))
        #expect(!TodayTraining.isEmpty(aerobic: [exercise], strength: []))
        #expect(!TodayTraining.isEmpty(aerobic: [], strength: [lift]))
        #expect(!TodayTraining.isEmpty(aerobic: [exercise], strength: [lift]))
        #expect(!TodayTraining.isEmpty(aerobic: [], strength: [], carryover: [lift]),
                "lifts still to do this week keep Today from looking empty")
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

// MARK: - Voice draft composition

struct VoiceDraftTests {

    @Test func emptyPrefixYieldsTheTranscript() {
        #expect(VoiceDraft.compose(prefix: "", transcript: "hello coach") == "hello coach")
    }

    @Test func blankTranscriptKeepsTheTypedTextUntouched() {
        // Not even trimmed: starting the mic must never rewrite typed text.
        #expect(VoiceDraft.compose(prefix: "typed draft ", transcript: "   ") == "typed draft ")
    }

    @Test func prefixAndTranscriptJoinWithExactlyOneSpace() {
        #expect(VoiceDraft.compose(prefix: "two questions", transcript: "first one") == "two questions first one")
    }

    @Test func trailingWhitespaceInPrefixCollapsesIntoTheJoin() {
        #expect(VoiceDraft.compose(prefix: "typed  ", transcript: "spoken") == "typed spoken")
    }

    @Test func emptyDraftStaysEmpty() {
        #expect(VoiceDraft.compose(prefix: "", transcript: "") == "")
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

// MARK: - FavoriteWorkout Tests

struct FavoriteWorkoutTests {

    @Test func defaultValues() {
        let favorite = FavoriteWorkout(name: "Easy Loop")
        #expect(favorite.name == "Easy Loop")
        #expect(favorite.type == .run)
        #expect(favorite.distanceMiles == 0)
        #expect(favorite.durationSeconds == 0)
        #expect(favorite.countsTowardTraining)
        #expect(favorite.sortOrder == 0)
    }

    @Test func generatedIDsAreUnique() {
        #expect(FavoriteWorkout(name: "A").id != FavoriteWorkout(name: "A").id)
    }

    @Test func explicitInitPreservesValues() {
        let favorite = FavoriteWorkout(
            name: "Trail Hike",
            type: .hike,
            distanceMiles: 6.5,
            durationSeconds: 7200,
            countsTowardTraining: false,
            sortOrder: 3
        )
        #expect(favorite.name == "Trail Hike")
        #expect(favorite.type == .hike)
        #expect(favorite.distanceMiles == 6.5)
        #expect(favorite.durationSeconds == 7200)
        #expect(!favorite.countsTowardTraining)
        #expect(favorite.sortOrder == 3)
    }

    @Test func persistsInModelContainer() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        context.insert(FavoriteWorkout(
            name: "Tempo Tuesday",
            type: .tempoRun,
            distanceMiles: 5,
            durationSeconds: 2400,
            countsTowardTraining: true,
            sortOrder: 1
        ))
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<FavoriteWorkout>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.name == "Tempo Tuesday")
        #expect(fetched.first?.type == .tempoRun)
        #expect(fetched.first?.distanceMiles == 5)
        #expect(fetched.first?.durationSeconds == 2400)
        #expect(fetched.first?.sortOrder == 1)
    }

    @Test func targetSummaryJoinsSetTargets() {
        let favorite = FavoriteWorkout(name: "Loop", distanceMiles: 5, durationSeconds: 2700)
        #expect(favorite.targetSummary(metric: false) == "5.0 mi · 45:00")
        #expect(favorite.targetSummary(metric: true) == "8.05 km · 45:00")
    }

    @Test func targetSummaryOmitsUnsetTargets() {
        #expect(FavoriteWorkout(name: "Swim", durationSeconds: 1800).targetSummary(metric: false) == "30:00")
        #expect(FavoriteWorkout(name: "Ride", distanceMiles: 20).targetSummary(metric: false) == "20.0 mi")
        #expect(FavoriteWorkout(name: "Blank").targetSummary(metric: false) == "")
    }
}

// MARK: - FavoriteFormValues Tests

struct FavoriteFormValuesTests {

    @Test func splitsDurationIntoWheelParts() {
        let values = FavoriteFormValues(durationSeconds: 3725)
        #expect(values.hours == 1)
        #expect(values.minutes == 2)
        #expect(values.seconds == 5)
    }

    @Test func durationSecondsCombinesWheelParts() {
        #expect(FavoriteFormValues.durationSeconds(hours: 1, minutes: 2, seconds: 5) == 3725)
    }

    @Test func zeroOrNegativeDistanceIsNil() {
        #expect(FavoriteFormValues(displayDistance: 0).displayDistance == nil)
        #expect(FavoriteFormValues(displayDistance: -1).displayDistance == nil)
        #expect(FavoriteFormValues(displayDistance: nil).distanceMiles(metric: false) == 0)
    }

    @Test func readsFavoriteInImperialUnits() {
        let favorite = FavoriteWorkout(
            name: "Loop", type: .easyRun, distanceMiles: 5, durationSeconds: 2700, countsTowardTraining: false
        )
        let values = FavoriteFormValues(favorite, metric: false)
        #expect(values.name == "Loop")
        #expect(values.type == .easyRun)
        #expect(values.displayDistance == 5)
        #expect(values.durationSeconds == 2700)
        #expect(!values.countsTowardTraining)
    }

    @Test func readsFavoriteInMetricUnitsAndRoundTrips() throws {
        let favorite = FavoriteWorkout(name: "Loop", distanceMiles: 5)
        let values = FavoriteFormValues(favorite, metric: true)
        let km = try #require(values.displayDistance)
        #expect(abs(km - 8.0467) < 0.001)
        #expect(abs(values.distanceMiles(metric: true) - 5) < 0.0001)
    }

    @Test func favoriteWithoutDistanceReadsAsNil() {
        let values = FavoriteFormValues(FavoriteWorkout(name: "Swim", type: .swim), metric: false)
        #expect(values.displayDistance == nil)
    }

    @Test func plannedFirstPrefersPlannedTargets() {
        let values = FavoriteFormValues.plannedFirst(
            name: "Tempo", type: .tempoRun,
            plannedDurationSeconds: 2400, plannedDisplayDistance: 5,
            actualDurationSeconds: 2500, actualDisplayDistance: 5.2,
            countsTowardTraining: true
        )
        #expect(values.durationSeconds == 2400)
        #expect(values.displayDistance == 5)
        #expect(values.name == "Tempo")
        #expect(values.type == .tempoRun)
    }

    @Test func plannedFirstFallsBackToActualsPerField() {
        let values = FavoriteFormValues.plannedFirst(
            name: "Ride", type: .bike,
            plannedDurationSeconds: 0, plannedDisplayDistance: 20,
            actualDurationSeconds: 3600, actualDisplayDistance: 21,
            countsTowardTraining: false
        )
        #expect(values.durationSeconds == 3600)
        #expect(values.displayDistance == 20)
        #expect(!values.countsTowardTraining)

        let noPlannedDistance = FavoriteFormValues.plannedFirst(
            name: "Ride", type: .bike,
            plannedDurationSeconds: 3000, plannedDisplayDistance: nil,
            actualDurationSeconds: 3600, actualDisplayDistance: 21,
            countsTowardTraining: true
        )
        #expect(noPlannedDistance.durationSeconds == 3000)
        #expect(noPlannedDistance.displayDistance == 21)
    }
}

// MARK: - FavoriteWorkoutEditor Tests

struct FavoriteWorkoutEditorTests {

    @Test func makeTrimsNameConvertsUnitsAndSaves() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let values = FavoriteFormValues(
            name: "  Track 6x800  ", type: .intervalRun, durationSeconds: 3000,
            displayDistance: 8.0467, countsTowardTraining: true
        )
        let favorite = try #require(try FavoriteWorkoutEditor.make(from: values, metric: true, in: context))
        #expect(favorite.name == "Track 6x800")
        #expect(favorite.type == .intervalRun)
        #expect(abs(favorite.distanceMiles - 5) < 0.001)
        #expect(favorite.durationSeconds == 3000)

        let fetched = try context.fetch(FetchDescriptor<FavoriteWorkout>())
        #expect(fetched.count == 1)
    }

    @Test func makeRejectsBlankName() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let favorite = try FavoriteWorkoutEditor.make(
            from: FavoriteFormValues(name: "  \n "), metric: false, in: context
        )
        #expect(favorite == nil)
        #expect(try context.fetch(FetchDescriptor<FavoriteWorkout>()).isEmpty)
    }

    @Test func makeAppendsAfterHighestSortOrder() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let first = try #require(try FavoriteWorkoutEditor.make(
            from: FavoriteFormValues(name: "A"), metric: false, in: context
        ))
        context.insert(FavoriteWorkout(name: "Gap", sortOrder: 7))
        let last = try #require(try FavoriteWorkoutEditor.make(
            from: FavoriteFormValues(name: "B"), metric: false, in: context
        ))
        #expect(first.sortOrder == 0)
        #expect(last.sortOrder == 8)
    }

    @Test func updateOverwritesFields() {
        let favorite = FavoriteWorkout(name: "Old", type: .run, distanceMiles: 3, durationSeconds: 1500)
        let updated = FavoriteWorkoutEditor.update(
            favorite,
            with: FavoriteFormValues(
                name: " New ", type: .hike, durationSeconds: 5400,
                displayDistance: nil, countsTowardTraining: false
            ),
            metric: false
        )
        #expect(updated)
        #expect(favorite.name == "New")
        #expect(favorite.type == .hike)
        #expect(favorite.distanceMiles == 0)
        #expect(favorite.durationSeconds == 5400)
        #expect(!favorite.countsTowardTraining)
    }

    @Test func updateRejectsBlankNameAndLeavesFavoriteUntouched() {
        let favorite = FavoriteWorkout(name: "Keep", distanceMiles: 3)
        let updated = FavoriteWorkoutEditor.update(
            favorite, with: FavoriteFormValues(name: " ", displayDistance: 9), metric: false
        )
        #expect(!updated)
        #expect(favorite.name == "Keep")
        #expect(favorite.distanceMiles == 3)
    }

    @Test func deleteRemovesOnlyThatFavorite() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let keep = FavoriteWorkout(name: "Keep")
        let remove = FavoriteWorkout(name: "Remove")
        context.insert(keep)
        context.insert(remove)
        try context.save()

        try FavoriteWorkoutEditor.delete(remove, in: context)

        let fetched = try context.fetch(FetchDescriptor<FavoriteWorkout>())
        #expect(fetched.map(\.name) == ["Keep"])
    }

    @Test func moveRenumbersSortOrderToNewPositions() {
        let a = FavoriteWorkout(name: "A", sortOrder: 0)
        let b = FavoriteWorkout(name: "B", sortOrder: 4)
        let c = FavoriteWorkout(name: "C", sortOrder: 4)
        FavoriteWorkoutEditor.move([a, b, c], fromOffsets: IndexSet(integer: 2), toOffset: 0)
        #expect(c.sortOrder == 0)
        #expect(a.sortOrder == 1)
        #expect(b.sortOrder == 2)
    }

    @Test func moveWithEmptyListIsNoOp() {
        FavoriteWorkoutEditor.move([], fromOffsets: IndexSet(), toOffset: 0)
    }
}

// MARK: - Coach launch route

struct CoachLaunchRouteTests {

    @Test func voiceURLOpensHandsFreeDictation() {
        // The widget extension spells this literal out; keep it in step.
        let url = URL(string: "com.bradlet.train://coach/voice")!
        #expect(CoachLaunchRoute.entry(from: url) == .voice(autoSend: true))
    }

    @Test func schemeAndHostMatchCaseInsensitively() {
        let url = URL(string: "Com.Bradlet.Train://Coach/Voice")!
        #expect(CoachLaunchRoute.entry(from: url) == .voice(autoSend: true))
    }

    @Test func messageURLDecodesPercentEncoding() {
        let url = URL(string: "com.bradlet.train://coach?message=I%20ran%205%20miles%20%26%20felt%20great")!
        #expect(CoachLaunchRoute.entry(from: url) == .message("I ran 5 miles & felt great"))
    }

    @Test func messageIsTrimmed() {
        let url = URL(string: "com.bradlet.train://coach/?message=%20%20hi%20coach%20")!
        #expect(CoachLaunchRoute.entry(from: url) == .message("hi coach"))
    }

    @Test func blankOrMissingMessageIsRejected() {
        #expect(CoachLaunchRoute.entry(from: URL(string: "com.bradlet.train://coach?message=%20%20")!) == nil)
        #expect(CoachLaunchRoute.entry(from: URL(string: "com.bradlet.train://coach")!) == nil)
    }

    @Test func unknownPathIsRejected() {
        #expect(CoachLaunchRoute.entry(from: URL(string: "com.bradlet.train://coach/history")!) == nil)
    }

    @Test func foreignSchemesAndHostsAreRejected() {
        // The Google sign-in redirect shares onOpenURL and must fall through.
        let oauth = URL(string: "com.googleusercontent.apps.123:/oauth2redirect?code=abc")!
        #expect(CoachLaunchRoute.entry(from: oauth) == nil)
        #expect(CoachLaunchRoute.entry(from: URL(string: "com.bradlet.train://history/voice")!) == nil)
        #expect(CoachLaunchRoute.entry(from: URL(string: "https://coach/voice")!) == nil)
    }

    @Test func urlRoundTripsExternalEntries() throws {
        let entries: [CoachChatEntry] = [.voice(autoSend: true), .message("Tempo run felt hard, 6/10?")]
        for entry in entries {
            let url = try #require(CoachLaunchRoute.url(for: entry))
            #expect(CoachLaunchRoute.entry(from: url) == entry)
        }
    }

    @Test func urlIsNilForInAppOnlyEntries() {
        #expect(CoachLaunchRoute.url(for: .standard) == nil)
        #expect(CoachLaunchRoute.url(for: .voice(autoSend: false)) == nil)
        #expect(CoachLaunchRoute.url(for: .message("   ")) == nil)
    }

    @Test func entryFlags() {
        #expect(!CoachChatEntry.standard.startsWithVoice)
        #expect(!CoachChatEntry.standard.sendsAutomatically)
        #expect(CoachChatEntry.voice(autoSend: false).startsWithVoice)
        #expect(!CoachChatEntry.voice(autoSend: false).sendsAutomatically)
        #expect(CoachChatEntry.voice(autoSend: true).sendsAutomatically)
        #expect(!CoachChatEntry.message("hi").startsWithVoice)
        #expect(CoachChatEntry.message("hi").sendsAutomatically)
    }
}

// MARK: - Coach launch router

@MainActor
struct CoachLaunchRouterTests {

    @Test func startsEmpty() {
        #expect(CoachLaunchRouter().pending == nil)
    }

    @Test func routeSetsPending() {
        let router = CoachLaunchRouter()
        router.route(.voice(autoSend: true))
        #expect(router.pending == .voice(autoSend: true))
    }

    @Test func consumeReturnsAndClears() {
        let router = CoachLaunchRouter()
        router.route(.message("hello"))
        #expect(router.consume() == .message("hello"))
        #expect(router.pending == nil)
        #expect(router.consume() == nil)
    }

    @Test func laterRouteReplacesUnconsumedOne() {
        let router = CoachLaunchRouter()
        router.route(.voice(autoSend: true))
        router.route(.message("newer"))
        #expect(router.consume() == .message("newer"))
    }
}

// MARK: - Hands-free voice auto-send

struct VoiceAutoSendTests {

    @Test func quietWindowIsShortOnceSpeechArrives() {
        #expect(VoiceAutoSend.quietWindow(for: "ran 5 miles") == VoiceAutoSend.silenceWindow)
        #expect(VoiceAutoSend.quietWindow(for: "  ") == VoiceAutoSend.noSpeechTimeout)
        #expect(VoiceAutoSend.silenceWindow < VoiceAutoSend.noSpeechTimeout)
    }

    @Test func speechThenPauseFinishes() {
        #expect(VoiceAutoSend.captureAction(transcript: "ran 5 miles", quietFor: .milliseconds(1500)) == .finish)
        #expect(VoiceAutoSend.captureAction(transcript: "ran 5 miles", quietFor: .seconds(3)) == .finish)
    }

    @Test func speechWithShortPauseKeepsListening() {
        #expect(VoiceAutoSend.captureAction(transcript: "ran 5", quietFor: .milliseconds(1499)) == .keepListening)
    }

    @Test func silenceGivesUpOnlyAfterTimeout() {
        #expect(VoiceAutoSend.captureAction(transcript: "", quietFor: .seconds(2)) == .keepListening)
        #expect(VoiceAutoSend.captureAction(transcript: " \n", quietFor: .seconds(7)) == .keepListening)
        #expect(VoiceAutoSend.captureAction(transcript: "", quietFor: .seconds(8)) == .giveUp)
    }

    @Test func sendsOnlyWhenArmedStoppedReadyAndNonBlank() {
        #expect(VoiceAutoSend.shouldSend(draft: "hi", isArmed: true, isRecording: false, canSend: true))
        #expect(!VoiceAutoSend.shouldSend(draft: "hi", isArmed: false, isRecording: false, canSend: true))
        #expect(!VoiceAutoSend.shouldSend(draft: "hi", isArmed: true, isRecording: true, canSend: true))
        #expect(!VoiceAutoSend.shouldSend(draft: "hi", isArmed: true, isRecording: false, canSend: false))
        #expect(!VoiceAutoSend.shouldSend(draft: "  ", isArmed: true, isRecording: false, canSend: true))
    }

    @Test func waitingForCoachOnlyWhenFinishedButModelNotReady() {
        #expect(VoiceAutoSend.isWaitingForCoach(draft: "hi", isArmed: true, isRecording: false, canSend: false))
        #expect(!VoiceAutoSend.isWaitingForCoach(draft: "hi", isArmed: true, isRecording: false, canSend: true))
        #expect(!VoiceAutoSend.isWaitingForCoach(draft: "hi", isArmed: true, isRecording: true, canSend: false))
        #expect(!VoiceAutoSend.isWaitingForCoach(draft: "hi", isArmed: false, isRecording: false, canSend: false))
        #expect(!VoiceAutoSend.isWaitingForCoach(draft: "", isArmed: true, isRecording: false, canSend: false))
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

// MARK: - Duration presets

/// The 30 / 45 / 60 minute pills above every cardio duration editor.
struct DurationPresetTests {

    @Test func commonPresetsAreThirtyFortyFiveSixtyInOrder() {
        #expect(DurationPreset.common.map(\.minutes) == [30, 45, 60])
    }

    @Test func labelsReadInMinutes() {
        #expect(DurationPreset.common.map(\.label) == ["30m", "45m", "60m"])
    }

    @Test func componentsSplitIntoWheelValues() {
        #expect(DurationPreset(minutes: 45).components == (0, 45, 0))
        #expect(DurationPreset(minutes: 60).components == (1, 0, 0))
        #expect(DurationPreset(minutes: 90).components == (1, 30, 0))
    }

    @Test func matchesOnlyTheExactTotal() {
        let hour = DurationPreset(minutes: 60)
        #expect(hour.matches(hours: 1, minutes: 0, seconds: 0))
        #expect(hour.matches(hours: 0, minutes: 60, seconds: 0))
        #expect(!hour.matches(hours: 1, minutes: 0, seconds: 1))
        #expect(!hour.matches(hours: 0, minutes: 0, seconds: 0))
    }

    @Test func idIsTheMinutes() {
        #expect(DurationPreset(minutes: 30).id == 30)
    }
}

// MARK: - CSVTable

struct CSVTableTests {

    @Test func headerFindsColumnsByNormalizedName() {
        let header = CSVTable.Header([" Date ", "Perceived Exertion", "NAME", "date"])
        #expect(header.contains("date"))
        #expect(header.contains("perceived_exertion"))
        #expect(header.index(of: ["missing", "name"]) == 2, "falls through to an alias")
        #expect(header.index(of: ["date"]) == 0, "the first occurrence wins")
        #expect(header.value(["name"], in: ["1/1/2026", "", "Run"]) == "Run")
        #expect(header.value(["name"], in: ["1/1/2026"]) == "", "short row reads blank")
        #expect(header.value(["nope"], in: ["x"]) == nil, "absent column reads nil")
    }

    @Test func tokenizeHandlesQuotesNewlinesAndBOM() {
        let records = CSVTable.tokenize("\u{FEFF}a,b\n\"x, y\",\"say \"\"hi\"\"\nthere\"\n")
        #expect(records.count == 2)
        #expect(records[0].fields == ["a", "b"])
        #expect(records[1].fields == ["x, y", "say \"hi\"\nthere"])
        #expect(records[1].startLine == 2)
    }

    @Test func escapeAndDocumentRoundTrip() {
        #expect(CSVTable.escape("plain") == "plain")
        #expect(CSVTable.escape("a,b") == "\"a,b\"")
        #expect(CSVTable.escape("q\"") == "\"q\"\"\"")
        let doc = CSVTable.document([["h1", "h2"], ["a,b", "c"]])
        #expect(doc == "h1,h2\n\"a,b\",c\n")
        #expect(CSVTable.tokenize(doc).map(\.fields) == [["h1", "h2"], ["a,b", "c"]])
    }

    @Test func blankRecordIsDetected() {
        #expect(CSVTable.Record(fields: [" "], startLine: 1).isBlank)
        #expect(!CSVTable.Record(fields: ["", ""], startLine: 1).isBlank)
    }

    @Test func lenientBoolAndNonEmpty() {
        #expect(CSVTable.bool("YES", default: false))
        #expect(!CSVTable.bool("0", default: true))
        #expect(CSVTable.bool(nil, default: true))
        #expect(CSVTable.bool("maybe", default: false) == false)
        #expect(CSVTable.nonEmpty("  x ") == "x")
        #expect(CSVTable.nonEmpty("  ") == nil)
        #expect(CSVTable.nonEmpty(nil) == nil)
    }
}

// MARK: - Cardio CSV by header name

struct WorkoutCSVHeaderNameTests {

    @Test func reorderedColumnsAreReadByName() throws {
        let csv = "distance,type,date,duration,name\n3.1,Run,2026-01-02,30m,Morning\n"
        let row = try #require(try WorkoutCSV.parse(csv).rows.first)
        #expect(row.name == "Morning")
        #expect(row.type == .run)
        #expect(row.durationSeconds == 1800)
        #expect(row.distance == 3.1)
    }

    @Test func missingOptionalColumnsTakeDefaultsAndUnknownOnesAreIgnored() throws {
        let csv = "date,type,shoe\n2026-01-02,Run,Pegasus\n"
        let row = try #require(try WorkoutCSV.parse(csv).rows.first)
        #expect(row.durationSeconds == 0)
        #expect(row.distance == 0)
        #expect(row.name == ExerciseType.run.rawValue, "a blank name takes the type's")
        #expect(row.countsTowardTraining)
        #expect(!row.isKeyWorkout)
        #expect(row.source == nil)
        #expect(row.id == nil)
    }

    @Test func legacyHeaderWithoutDateFallsBackToFixedOrder() throws {
        let csv = "when,what,kind,time,miles\n1/2/2026,Run,run,30m,3\n"
        let row = try #require(try WorkoutCSV.parse(csv).rows.first)
        #expect(row.name == "Run")
        #expect(row.distance == 3)
    }

    @Test func legacyFeltRatingAliasFeedsFeeling() throws {
        let csv = "date,name,type,duration,distance,felt_rating\n1/2/2026,Run,run,30m,3,9\n"
        #expect(try WorkoutCSV.parse(csv).rows.first?.feeling == 5, "clamped into 1–5")
    }

    @Test func sourceAndIDRoundTripThroughExport() throws {
        let exercise = Exercise(
            name: "Watch Run", type: .run, durationSeconds: 1800, distanceMiles: 3, date: Date(),
            workout: Workout(durationSeconds: 1800, distanceMiles: 3, source: WorkoutSource.appleHealth.rawValue, externalID: "HK-1")
        )
        let row = try #require(try WorkoutCSV.parse(WorkoutCSV.encode(exercises: [exercise], unit: .miles)).rows.first)
        #expect(row.source == WorkoutSource.appleHealth.rawValue)
        #expect(row.id == "HK-1")
        let record = WorkoutCSV.toRecord(row, unit: .miles)
        #expect(record.externalID == "HK-1")
        #expect(record.source == WorkoutSource.appleHealth.rawValue)
    }

    @Test func rowWithoutSourceImportsAsCSV() throws {
        let row = try #require(try WorkoutCSV.parse("date,type\n2026-01-02,Run\n").rows.first)
        #expect(WorkoutCSV.toRecord(row, unit: .miles).source == WorkoutSource.csv.rawValue)
        #expect(WorkoutCSV.toExercise(row, unit: .miles).workout?.source == WorkoutSource.csv.rawValue)
    }

    @Test func plannedOnlyExerciseEncodesNoRow() {
        let planned = Exercise(name: "Plan", type: .run, durationSeconds: 1800, distanceMiles: 3, date: Date())
        #expect(WorkoutCSV.encodeRow(exercise: planned, unit: .miles) == "")
    }
}

// MARK: - Strength CSV

struct StrengthCSVTests {

    private func session(
        value: Double? = 225, metric: LiftMetric = .weight, measurement: LiftMeasurement? = .max,
        date: Date = Date(timeIntervalSince1970: 1_767_000_000)
    ) -> TrainingRecord.Strength {
        TrainingRecord.Strength(
            externalID: "rec-1", date: date, liftKey: "name:back squat", liftName: "Back Squat",
            muscleGroup: .quads, metric: metric, value: value, measurement: measurement,
            isLight: true, notes: "felt, good", countsTowardTraining: false
        )
    }

    @Test func rowsCarryEveryColumnInOrder() {
        let rows = StrengthCSV.rows(strength: [session()], metric: false)
        #expect(rows[0] == StrengthCSV.headerColumns)
        #expect(rows[1][1] == "Back Squat")
        #expect(rows[1][2] == "Quads")
        #expect(rows[1][3] == "weight")
        #expect(rows[1][4] == "225")
        #expect(rows[1][5] == "lb")
        #expect(rows[1][6] == "max")
        #expect(rows[1][7] == "true")
        #expect(rows[1][9] == "false")
        #expect(rows[1][10] == "name:back squat")
        #expect(rows[1][11] == "rec-1")
    }

    @Test func metricWritesKilograms() {
        let rows = StrengthCSV.rows(strength: [session(value: 220.462)], metric: true)
        #expect(rows[1][5] == "kg")
        #expect(rows[1][4] == "100")
    }

    @Test func rowsAreOldestFirst() {
        let later = session(date: Date(timeIntervalSince1970: 1_768_000_000))
        var earlier = session()
        earlier.liftName = "Early"
        let rows = StrengthCSV.rows(strength: [later, earlier], metric: false)
        #expect(rows[1][1] == "Early")
    }

    @Test func roundTripsEveryField() throws {
        for metric in [false, true] {
            let original = session()
            let parsed = try StrengthCSV.parse(StrengthCSV.encode(strength: [original], metric: metric))
            let back = try #require(parsed.records.first)
            #expect(back.liftKey == original.liftKey)
            #expect(back.liftName == original.liftName)
            #expect(back.muscleGroup == .quads)
            #expect(back.metric == .weight)
            #expect(abs((back.value ?? 0) - 225) < 0.05, "metric: \(metric)")
            #expect(back.measurement == .max)
            #expect(back.isLight)
            #expect(back.notes == "felt, good")
            #expect(!back.countsTowardTraining)
            #expect(back.externalID == "rec-1")
            #expect(Calendar.current.isDate(back.date, inSameDayAs: original.date))
        }
    }

    @Test func doneSessionRoundTripsAsNoValue() throws {
        let parsed = try StrengthCSV.parse(StrengthCSV.encode(strength: [session(value: nil, measurement: nil)], metric: false))
        #expect(parsed.records.first?.value == nil)
    }

    @Test func timeAndDistanceUnits() throws {
        let csv = """
        date,lift,metric,value,unit
        2026-01-02,Plank,time,1:30,s
        2026-01-02,Sled Push,distance,100,m
        2026-01-02,Farmer Carry,,50,yd
        """
        let records = try StrengthCSV.parse(csv).records
        #expect(records[0].value == 90)
        #expect(records[0].measurement == nil, "time has no measurement")
        #expect(abs((records[1].value ?? 0) - 100 / LiftMetric.metersPerMile) < 0.0001)
        #expect(records[2].metric == .distance, "a blank metric follows the unit")
    }

    @Test func handMadeFileUsesDefaults() throws {
        let record = try #require(try StrengthCSV.parse("Date,Lift,Value\n1/2/2026,Deadlift,315\n").records.first)
        #expect(record.liftKey == StrengthLiftKey.make(libraryID: nil, name: "Deadlift"))
        #expect(record.metric == .weight)
        #expect(record.value == 315, "a missing unit reads as lb")
        #expect(record.muscleGroup == .other)
        #expect(record.countsTowardTraining)
        #expect(record.externalID == nil)
    }

    @Test func invalidRowsAreSkippedWithReasons() throws {
        let csv = "date,lift,value\nsoon,Squat,100\n1/2/2026,,100\n1/2/2026,Squat,heavy\n1/2/2026,Squat,100\n"
        let result = try StrengthCSV.parse(csv)
        #expect(result.records.count == 1)
        #expect(result.skipped.map(\.line) == [2, 3, 4])
        #expect(result.skipped[0].reason.contains("date"))
        #expect(result.skipped[1].reason.contains("lift"))
        #expect(result.skipped[2].reason.contains("value"))
    }

    @Test func wholeFileErrors() {
        #expect(throws: WorkoutCSVError.empty) { try StrengthCSV.parse("  \n") }
        #expect(throws: WorkoutCSVError.missingHeader) { try StrengthCSV.parse("date,name\n1/2/2026,Run\n") }
    }

    @Test func parsingHelpers() {
        #expect(StrengthCSV.parseMeasurement("Last Set") == .lastSet)
        #expect(StrengthCSV.parseMeasurement("AVERAGE") == .average)
        #expect(StrengthCSV.parseMeasurement("best") == nil)
        #expect(StrengthCSV.parseMuscleGroup("full body") == .fullBody)
        #expect(StrengthCSV.parseValue("1:02:03") == 3723)
        #expect(StrengthCSV.parseValue("x:1") == nil)
        #expect(StrengthCSV.parseUnit("kgs")?.isMetric == true)
        #expect(StrengthCSV.parseUnit("furlong") == nil)
        #expect(StrengthCSV.formatNumber(61.25) == "61.25")
        #expect(StrengthCSV.formatNumber(61.5) == "61.5")
        #expect(StrengthCSV.unit(for: .reps, metric: true) == "reps")
    }

    @Test func kindDetectionReadsTheHeader() {
        #expect(TrainingCSVKind.detect("date,lift,value\n") == .strength)
        #expect(TrainingCSVKind.detect("date,name,type\n") == .cardio)
        #expect(TrainingCSVKind.detect("when,what\n") == .cardio, "legacy files are cardio")
        #expect(TrainingCSVKind.detect("\n\n") == nil)
    }
}

// MARK: - TrainingRecord

struct TrainingRecordTests {

    @Test func cardioReadsRecordedActualsAndAnchors() throws {
        let exercise = Exercise(
            name: "Tempo", type: .tempoRun, durationSeconds: 2000, distanceMiles: 5, date: Date(),
            countsTowardTraining: false, isKeyWorkout: true,
            workout: Workout(durationSeconds: 1900, distanceMiles: 4.8, notes: "n", feeling: 4, perceivedExertion: 8)
        )
        let record = try #require(TrainingRecord.Cardio(exercise: exercise))
        #expect(record.externalID == exercise.id.uuidString, "the app's own ID when there's no source ID")
        #expect(record.durationSeconds == 1900)
        #expect(record.distanceMiles == 4.8)
        #expect(record.feeling == 4)
        #expect(record.perceivedExertion == 8)
        #expect(!record.countsTowardTraining)
        #expect(record.isKeyWorkout)
        #expect(TrainingRecord.cardio(record).externalID == exercise.id.uuidString)
        #expect(TrainingRecord.cardio(record).date == exercise.date)
    }

    @Test func plannedExerciseIsNoRecord() {
        #expect(TrainingRecord.Cardio(exercise: Exercise(name: "P", type: .run, durationSeconds: 0, distanceMiles: 1, date: Date())) == nil)
    }

    @Test func makeExerciseMirrorsActualsAndStampsTheBatch() {
        let batch = UUID()
        let record = TrainingRecord.Cardio(externalID: "X", source: "CSV", date: Date(), name: "Run", type: .run,
                                           durationSeconds: 600, distanceMiles: 1, feeling: 3)
        let exercise = record.makeExercise(importBatchID: batch)
        #expect(exercise.importBatchID == batch)
        #expect(exercise.durationSeconds == 600)
        #expect(exercise.workout?.externalID == "X")
        #expect(exercise.workout?.source == "CSV")
        #expect(exercise.workout?.feeling == 3)
    }

    @Test func strengthReadsTheLiftOrFallsBackToTheKey() {
        let record = StrengthRecord(liftKey: "name:row", value: 100, metric: .weight, measurement: .average, notes: "x")
        record.isLight = true
        let lift = StrengthLift(liftKey: "name:row", name: "Barbell Row", muscleGroup: .back, primaryMetric: .weight)
        lift.countsTowardTraining = false
        let read = TrainingRecord.Strength(record: record, lift: lift)
        #expect(read.liftName == "Barbell Row")
        #expect(read.muscleGroup == .back)
        #expect(read.externalID == record.id.uuidString)
        #expect(read.isLight)
        #expect(!read.countsTowardTraining)
        #expect(TrainingRecord.Strength(record: record, lift: nil).liftName == "row")

        record.externalID = "src-9"
        #expect(TrainingRecord.Strength(record: record, lift: lift).externalID == "src-9")
    }

    @Test func snapshotReadsCompletedCardioAndAllStrength() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        context.insert(AppConfiguration(useMetricUnits: true))
        context.insert(Exercise(name: "Done", type: .run, durationSeconds: 1, distanceMiles: 1, date: Date(), workout: Workout()))
        context.insert(Exercise(name: "Planned", type: .run, durationSeconds: 1, distanceMiles: 1, date: Date()))
        context.insert(StrengthLift(liftKey: "name:squat", name: "Squat", muscleGroup: .quads, primaryMetric: .weight))
        context.insert(StrengthRecord(liftKey: "name:squat", value: 200))
        try context.save()

        let snapshot = try TrainingSnapshot.load(from: context)
        #expect(snapshot.useMetricUnits)
        #expect(snapshot.cardio.map(\.name) == ["Done"])
        #expect(snapshot.strength.map(\.liftName) == ["Squat"])
    }
}

// MARK: - Import fields on the models

struct ImportFieldTests {

    @Test func defaultsAreNil() {
        #expect(Exercise(name: "R", type: .run, durationSeconds: 0, distanceMiles: 0, date: Date()).importBatchID == nil)
        let record = StrengthRecord(liftKey: "k")
        #expect(record.externalID == nil)
        #expect(record.importBatchID == nil)
    }

    @Test func fieldsPersist() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let batch = UUID()
        let exercise = Exercise(name: "R", type: .run, durationSeconds: 0, distanceMiles: 0, date: Date())
        exercise.importBatchID = batch
        let record = StrengthRecord(liftKey: "k")
        record.externalID = "ext"
        record.importBatchID = batch
        context.insert(exercise)
        context.insert(record)
        try context.save()

        let reread = ModelContext(container)
        #expect(try reread.fetch(FetchDescriptor<Exercise>()).first?.importBatchID == batch)
        let fetched = try reread.fetch(FetchDescriptor<StrengthRecord>()).first
        #expect(fetched?.externalID == "ext")
        #expect(fetched?.importBatchID == batch)
    }

    @Test func importBatchDefaultsSummaryAndPersistence() throws {
        let batch = ImportBatch(source: .appleHealth, cardioCount: 3, strengthCount: 0, duplicateCount: 1)
        #expect(batch.addedCount == 3)
        #expect(batch.summary == "3 cardio from Apple Health")
        #expect(ImportBatch(source: .csvFile, cardioCount: 1, strengthCount: 2).summary == "1 cardio, 2 strength from CSV")
        #expect(ImportBatch(source: .garmin).summary == "Nothing from Garmin")

        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        context.insert(batch)
        try context.save()
        let fetched = try ModelContext(container).fetch(FetchDescriptor<ImportBatch>()).first
        #expect(fetched?.source == .appleHealth)
        #expect(fetched?.duplicateCount == 1)
    }

    @Test func connectionIDsHaveNamesAndSymbols() {
        for id in ConnectionID.allCases {
            #expect(!id.displayName.isEmpty)
            #expect(!id.systemImage.isEmpty)
        }
    }
}

// MARK: - TrainingImporter

struct TrainingImporterTests {

    private func cardio(_ id: String?, name: String = "Run") -> TrainingRecord {
        .cardio(TrainingRecord.Cardio(externalID: id, source: "CSV", date: Date(), name: name, type: .run, durationSeconds: 60))
    }

    private func strength(_ id: String?, key: String = "name:squat", counts: Bool = true) -> TrainingRecord {
        .strength(TrainingRecord.Strength(externalID: id, date: Date(), liftKey: key, liftName: "Squat",
                                          muscleGroup: .quads, metric: .weight, value: 200, measurement: .max,
                                          isLight: true, countsTowardTraining: counts))
    }

    @Test func importsAndLogsABatch() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let outcome = try TrainingImporter.importRecords([cardio("a"), strength("b")], from: .csvFile, into: context)

        #expect(outcome.cardioAdded == 1)
        #expect(outcome.strengthAdded == 1)
        #expect(outcome.duplicates == 0)
        #expect(outcome.added == 2)
        let batch = try #require(TrainingImporter.batches(in: context).first)
        #expect(batch.id == outcome.batchID)
        #expect(batch.cardioCount == 1)
        #expect(batch.strengthCount == 1)
        #expect(try context.fetch(FetchDescriptor<Exercise>()).first?.importBatchID == batch.id)
        let record = try #require(try context.fetch(FetchDescriptor<StrengthRecord>()).first)
        #expect(record.importBatchID == batch.id)
        #expect(record.externalID == "b")
        #expect(record.isLight)
        #expect(record.measurement == .max)
    }

    @Test func createsAnUnknownLiftWithTheRecordsSettings() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        try TrainingImporter.importRecords([strength("b", counts: false)], from: .csvFile, into: context)
        let lift = try #require(try context.fetch(FetchDescriptor<StrengthLift>()).first)
        #expect(lift.name == "Squat")
        #expect(lift.muscleGroup == .quads)
        #expect(lift.libraryExerciseID == nil)
        #expect(!lift.countsTowardTraining)
        #expect(lift.defaultMeasurement == .max)
    }

    @Test func libraryKeyedLiftKeepsItsLibraryID() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        try TrainingImporter.importRecords([strength("b", key: "back-squat")], from: .csvFile, into: context)
        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).first?.libraryExerciseID == "back-squat")
    }

    @Test func existingLiftIsReusedUnchanged() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let lift = StrengthLift(liftKey: "name:squat", name: "My Squat", muscleGroup: .glutes, primaryMetric: .reps)
        context.insert(lift)
        try context.save()
        try TrainingImporter.importRecords([strength("b", counts: false)], from: .csvFile, into: context)
        let lifts = try context.fetch(FetchDescriptor<StrengthLift>())
        #expect(lifts.count == 1)
        #expect(lifts[0].name == "My Squat")
        #expect(lifts[0].primaryMetric == .reps)
        #expect(lifts[0].countsTowardTraining)
    }

    @Test func skipsRecordsAlreadyPresentOrRepeated() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let own = Exercise(name: "Mine", type: .run, durationSeconds: 1, distanceMiles: 1, date: Date(), workout: Workout())
        let health = Exercise(name: "HK", type: .run, durationSeconds: 1, distanceMiles: 1, date: Date(),
                              workout: Workout(externalID: "HK-1"))
        context.insert(own)
        context.insert(health)
        try context.save()

        let outcome = try TrainingImporter.importRecords(
            [cardio(own.id.uuidString), cardio("HK-1"), cardio("new"), cardio("new"), cardio(nil)],
            from: .csvFile, into: context
        )
        #expect(outcome.cardioAdded == 2, "one new anchor plus one with no anchor")
        #expect(outcome.duplicates == 3)
        #expect(TrainingImporter.batches(in: context).first?.duplicateCount == 3)
    }

    @Test func nothingNewLogsNoBatch() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        try TrainingImporter.importRecords([cardio("a")], from: .csvFile, into: context)
        let second = try TrainingImporter.importRecords([cardio("a")], from: .csvFile, into: context)
        #expect(second.batchID == nil)
        #expect(second.added == 0)
        #expect(TrainingImporter.batches(in: context).count == 1)
        #expect(try TrainingImporter.importRecords([], from: .csvFile, into: context).batchID == nil)
    }

    @Test func knownIDsCoverEveryAnchor() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let exercise = Exercise(name: "R", type: .run, durationSeconds: 1, distanceMiles: 1, date: Date(), workout: Workout(externalID: "HK"))
        let record = StrengthRecord(liftKey: "k")
        record.externalID = "EXT"
        context.insert(exercise)
        context.insert(record)
        try context.save()
        #expect(TrainingImporter.knownIDs(in: context) == [exercise.id.uuidString, "HK", record.id.uuidString, "EXT"])
        #expect(TrainingImporter.isNew(cardio(nil), known: ["x"]))
        #expect(!TrainingImporter.isNew(cardio("x"), known: ["x"]))
    }

    @Test func batchesAreNewestFirst() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        try TrainingImporter.importRecords([cardio("a")], from: .csvFile, into: context, now: Date(timeIntervalSince1970: 100))
        try TrainingImporter.importRecords([cardio("b")], from: .appleHealth, into: context, now: Date(timeIntervalSince1970: 200))
        #expect(TrainingImporter.batches(in: context).map(\.source) == [.appleHealth, .csvFile])
    }

    @Test func undoRemovesOnlyThatBatchAndItsNewLifts() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let mine = Exercise(name: "Mine", type: .run, durationSeconds: 1, distanceMiles: 1, date: Date(), workout: Workout())
        context.insert(mine)
        try context.save()
        try TrainingImporter.importRecords([cardio("a"), strength("b")], from: .csvFile, into: context)
        let batch = try #require(TrainingImporter.batches(in: context).first)

        let removed = try TrainingImporter.undo(batch, in: context)

        #expect(removed.cardio == 1)
        #expect(removed.strength == 1)
        #expect(try context.fetch(FetchDescriptor<Exercise>()).map(\.name) == ["Mine"])
        #expect(try context.fetch(FetchDescriptor<StrengthRecord>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).isEmpty, "the lift the import made goes too")
        #expect(TrainingImporter.batches(in: context).isEmpty)
    }

    @Test func undoKeepsALiftStillOnTheBoard() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        try TrainingImporter.importRecords([strength("b")], from: .csvFile, into: context)
        context.insert(StrengthExercise(name: "squat", muscleGroup: .quads))
        try context.save()
        let batch = try #require(TrainingImporter.batches(in: context).first)

        try TrainingImporter.undo(batch, in: context)

        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).count == 1)
    }

    @Test func undoKeepsALiftWithOtherRecords() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        try TrainingImporter.importRecords([strength("b")], from: .csvFile, into: context)
        context.insert(StrengthRecord(liftKey: "name:squat", value: 1))
        try context.save()
        let batch = try #require(TrainingImporter.batches(in: context).first)

        try TrainingImporter.undo(batch, in: context)

        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<StrengthRecord>()).count == 1)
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

// MARK: - Connection alert (Home banner)

struct ConnectionAlertTests {

    @Test func noAlertWhenNothingNeedsAttention() {
        #expect(ConnectionAlert.current([(.googleSheets, .connected(lastSync: nil)), (.csvFile, .syncing)], dismissedKey: "") == nil)
    }

    @Test func firstPausedTargetIsShown() {
        let alert = ConnectionAlert.current(
            [(.googleSheets, .needsAttention(reason: "Signed out", action: .signIn)),
             (.csvFile, .needsAttention(reason: "Gone", action: .chooseFolder))],
            dismissedKey: ""
        )
        #expect(alert?.id == .googleSheets)
        #expect(alert?.message == "Google Sheets sync paused: Signed out")
        #expect(alert?.actionTitle == "Sign In")
        #expect(alert?.key == "googleSheets|Signed out")
    }

    @Test func dismissedAlertGivesWayToTheNextUntilTheReasonChanges() {
        let statuses: [(id: ConnectionID, status: ConnectionStatus)] = [
            (.googleSheets, .needsAttention(reason: "Signed out", action: .signIn)),
            (.csvFile, .needsAttention(reason: "Gone", action: .chooseFolder))
        ]
        let next = ConnectionAlert.current(statuses, dismissedKey: "googleSheets|Signed out")
        #expect(next?.id == .csvFile)
        #expect(next?.actionTitle == "Choose Folder")
        let changed = ConnectionAlert.current(
            [(.googleSheets, .needsAttention(reason: "Quota", action: .retry))],
            dismissedKey: "googleSheets|Signed out"
        )
        #expect(changed?.actionTitle == "Retry", "a new reason shows again")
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
}

// MARK: - Training Plan Model Tests

struct TrainingPlanModelTests {

    private let start = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 9))!

    @Test func defaultsAreCloudKitSafeAndSensible() {
        let plan = TrainingPlan(name: "First Half", startDate: start, lengthWeeks: 12, disciplines: [.cardio])
        #expect(plan.startDate == start.startOfDay, "normalised to the start of the day")
        #expect(plan.status == .active)
        #expect(plan.shifts.isEmpty)
        #expect(plan.presetID == nil)
        #expect(plan.raceDate == nil)
        #expect(plan.parentPlanID == nil)
        #expect(!plan.isSteady)
        #expect(TrainingPlan(name: "Steady", startDate: start, lengthWeeks: 0, disciplines: [.strength]).isSteady)
    }

    @Test func disciplinesRoundTripSorted() {
        let plan = TrainingPlan(name: "Hybrid", startDate: start, lengthWeeks: 8, disciplines: [.strength, .cardio])
        #expect(plan.disciplines == [.cardio, .strength])
        plan.disciplines = [.strength]
        #expect(plan.disciplines == [.strength])
    }

    @Test func statusAndShiftsRoundTrip() {
        let plan = TrainingPlan(name: "P", startDate: start, lengthWeeks: 8, disciplines: [.cardio])
        plan.status = .paused
        plan.shifts = [PlanShift(fromWeek: 2, days: 7)]
        #expect(plan.status == .paused)
        #expect(plan.shifts == [PlanShift(fromWeek: 2, days: 7)])
        #expect(plan.calendar.shifts == plan.shifts)
        plan.shifts = []
        #expect(plan.shifts.isEmpty)
    }

    @Test func linkFieldsDefaultToNil() {
        let exercise = Exercise(name: "Run", type: .run, durationSeconds: 0, distanceMiles: 3, date: start)
        #expect(exercise.planID == nil && exercise.planWeekIndex == nil && exercise.planDayOffset == nil)
        let card = StrengthExercise(name: "Squat")
        #expect(card.planID == nil && card.planItemID == nil)
        let record = StrengthRecord(liftKey: "squat")
        #expect(record.planID == nil && record.planWeekIndex == nil)
    }

    @Test func plansOverridesAndLinksPersist() throws {
        let container = ModelContainerFactory.makePreviewContainer()
        let context = ModelContext(container)
        let plan = TrainingPlan(name: "Block", presetID: "strength-block", startDate: start, lengthWeeks: 6, disciplines: [.strength], specData: Data("{}".utf8))
        plan.shifts = [PlanShift(fromWeek: 1, days: 7)]
        context.insert(plan)
        context.insert(PlanWeekOverride(planID: plan.id, itemID: "sq", weekIndex: 2, sets: 2, reps: 5, target: 200, skipped: false))
        let exercise = Exercise(name: "Run", type: .run, durationSeconds: 0, distanceMiles: 3, date: start)
        exercise.planID = plan.id
        exercise.planWeekIndex = 1
        exercise.planDayOffset = 3
        context.insert(exercise)
        let card = StrengthExercise(name: "Squat")
        card.planID = plan.id
        card.planItemID = "sq"
        context.insert(card)
        let record = StrengthRecord(liftKey: "squat")
        record.planID = plan.id
        record.planWeekIndex = 4
        context.insert(record)
        try context.save()

        let fresh = ModelContext(container)
        let plans = try fresh.fetch(FetchDescriptor<TrainingPlan>())
        #expect(plans.count == 1)
        #expect(plans.first?.presetID == "strength-block")
        #expect(plans.first?.shifts == [PlanShift(fromWeek: 1, days: 7)])
        #expect(plans.first?.disciplines == [.strength])
        let override = try fresh.fetch(FetchDescriptor<PlanWeekOverride>()).first
        #expect(override?.itemID == "sq" && override?.weekIndex == 2 && override?.sets == 2 && override?.target == 200)
        let savedExercise = try fresh.fetch(FetchDescriptor<Exercise>()).first
        #expect(savedExercise?.planID == plan.id && savedExercise?.planWeekIndex == 1 && savedExercise?.planDayOffset == 3)
        #expect(try fresh.fetch(FetchDescriptor<StrengthExercise>()).first?.planItemID == "sq")
        #expect(try fresh.fetch(FetchDescriptor<StrengthRecord>()).first?.planWeekIndex == 4)
    }
}

// MARK: - PlanCalendar Tests

struct PlanCalendarTests {

    /// Monday 2026-11-30.
    private let monday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 30))!

    private func day(_ offset: Int) -> Date { PlanCalendar.adding(days: offset, to: monday) }

    @Test func weeksAndExpectedDatesWithoutShifts() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 4)
        #expect(calendar.weekStart(0) == monday)
        #expect(calendar.weekStart(2) == day(14))
        #expect(calendar.expectedDate(week: 1, dayOffset: 6) == day(13))
        #expect(calendar.endDate == day(27))
    }

    @Test func positionsCoverBeforeInsideAndAfter() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 2)
        #expect(calendar.position(of: day(-1)) == .before)
        #expect(calendar.position(of: day(0)) == .week(0))
        #expect(calendar.position(of: day(6).addingTimeInterval(3600 * 20)) == .week(0))
        #expect(calendar.position(of: day(7)) == .week(1))
        #expect(calendar.position(of: day(14)) == .after)
        #expect(calendar.weekIndex(containing: day(9)) == 1)
        #expect(calendar.weekIndex(containing: day(20)) == nil)
    }

    @Test func aNudgeMovesLaterWeeksAndOpensAGap() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 4).shifted(fromWeek: 2, byDays: 7)
        #expect(calendar.weekStart(1) == day(7), "earlier weeks stay")
        #expect(calendar.weekStart(2) == day(21))
        #expect(calendar.position(of: day(16)) == .gap)
        #expect(calendar.position(of: day(22)) == .week(2))
        #expect(calendar.endDate == day(34))
    }

    @Test func shiftsAccumulate() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 6, shifts: [PlanShift(fromWeek: 1, days: 7), PlanShift(fromWeek: 3, days: 7)])
        #expect(calendar.shiftDays(forWeek: 0) == 0)
        #expect(calendar.shiftDays(forWeek: 2) == 7)
        #expect(calendar.shiftDays(forWeek: 4) == 14)
        #expect(calendar.expectedDate(week: 3, dayOffset: 2) == day(21 + 14 + 2))
    }

    @Test func movedSessionsAreDetectedAndStayMovedAfterANudge() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 4)
        #expect(!calendar.isMoved(date: day(9).addingTimeInterval(3600), week: 1, dayOffset: 2))
        #expect(calendar.isMoved(date: day(10), week: 1, dayOffset: 2))
        let nudged = calendar.shifted(fromWeek: 1, byDays: 7)
        #expect(nudged.isMoved(date: day(17), week: 1, dayOffset: 2), "moved one day, nudged a week: still moved")
        #expect(!nudged.isMoved(date: day(16), week: 1, dayOffset: 2))
    }

    @Test func earlierNudgesNeverOverlapWeeks() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 4)
        #expect(calendar.canShift(fromWeek: 2, byDays: 7))
        #expect(!calendar.canShift(fromWeek: 2, byDays: -7), "week 2 would overlap week 1")
        #expect(calendar.canShift(fromWeek: 0, byDays: -7), "the whole plan can start earlier")
        #expect(!calendar.canShift(fromWeek: 1, byDays: 0))
        let later = calendar.shifted(fromWeek: 2, byDays: 7)
        #expect(later.canShift(fromWeek: 2, byDays: -7), "closing the gap again is fine")
    }

    @Test func steadyPlansRunForever() {
        let calendar = PlanCalendar(startDate: monday, lengthWeeks: 0)
        #expect(calendar.isSteady)
        #expect(calendar.endDate == nil)
        #expect(calendar.position(of: day(7 * 100 + 3)) == .week(100))
    }

    @Test func dayArithmeticIsByCalendarDay() {
        #expect(PlanCalendar.days(from: monday, to: day(10).addingTimeInterval(3600 * 5)) == 10)
        #expect(PlanCalendar.adding(days: 0, to: monday.addingTimeInterval(3600 * 7)) == monday)
    }
}

// MARK: - StrengthBoardInserter Tests

struct StrengthBoardInserterTests {

    @Test func appendsAtLaneEndsSkippingDuplicatesAndCreatingLifts() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let existing = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", weekdayIndex: 1, sortOrder: 0)
        context.insert(existing)
        let cards = [
            StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", weekdayIndex: 1),
            StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press", weekdayIndex: 1),
            StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press", weekdayIndex: 3),
            StrengthExercise(name: "Rows", weekdayIndex: 3, groupID: "group-row"),
        ]
        cards[2].isOffloaded = true
        let outcome = StrengthBoardInserter.append(cards, all: [existing], liftMetric: { _ in .weight }, in: context)
        #expect(outcome.skipped == ["Back Squat"])
        #expect(outcome.inserted.map(\.name) == ["Bench", "Bench", "Rows"])
        #expect(cards[1].sortOrder == 1)
        #expect(cards[2].sortOrder == 0 && cards[2].isOffloaded == false)
        #expect(cards[3].sortOrder == 1)
        let lifts = try context.fetch(FetchDescriptor<StrengthLift>())
        #expect(lifts.map(\.liftKey) == ["barbell-bench-press"], "group cards create no lift; duplicates share one")
    }

    @Test func leavesLiftsAloneByDefault() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        StrengthBoardInserter.append([StrengthExercise(name: "Curl", weekdayIndex: 2)], all: [], in: context)
        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).count == 1)
    }
}

// MARK: - Training Plan Fixtures

enum PlanFixtures {
    /// A 3-week race-anchored cardio plan: easy Tue, key Thu, long Sun, race on the last Sunday.
    static let raceJSON = """
    {"schemaVersion":1,"id":"fixture-race","version":1,"name":"Fixture 10K","persona":"Novice runners racing a first 10K.",
     "disciplines":["cardio"],"level":"novice","prerequisites":["Running 3 days a week"],
     "tagline":"t","summary":"s","goodFit":["a"],"notFor":["b"],"anchor":"race","lengthWeeks":3,"unit":"km",
     "phases":[{"name":"build","weeks":[1,2]},{"name":"taper","weeks":[3,3]}],"lightWeeks":[2],
     "cardio":{"weeks":[
       {"week":1,"sessions":[{"day":1,"type":"Easy Run","distance":5},{"day":3,"type":"Tempo Run","duration":30,"key":true,"notes":"20 min steady"},{"day":6,"type":"Long Run","distance":10,"key":true}]},
       {"week":2,"sessions":[{"day":1,"type":"Easy Run","distance":5},{"day":6,"type":"Long Run","distance":8}]},
       {"week":3,"sessions":[{"day":1,"type":"Easy Run","duration":20},{"day":6,"type":"Race","distance":10,"key":true}]}]}}
    """

    /// A steady hybrid plan: one cardio week repeated, two strength days.
    static let hybridJSON = """
    {"schemaVersion":1,"id":"fixture-hybrid","version":1,"name":"Fixture Hybrid","persona":"Runners who lift twice a week.",
     "disciplines":["cardio","strength"],"level":"intermediate","prerequisites":["Lifting twice a week"],
     "tagline":"t","summary":"s","goodFit":["a"],"notFor":["b"],"anchor":"start","lengthWeeks":0,
     "phases":[{"name":"steady","weeks":[1,1]}],
     "cardio":{"weeks":[{"week":1,"sessions":[{"day":2,"type":"Easy Run","distance":4},{"day":5,"type":"Long Run","distance":8,"key":true}]}]},
     "strength":{"base":[
       {"id":"sq","day":0,"lift":"back-squat","sets":3,"reps":5,"progression":{"kind":"stepEvery","weeks":1}},
       {"id":"row","day":0,"group":"group-row","sets":3,"reps":8},
       {"id":"rdl","day":3,"lift":"romanian-deadlift","sets":3,"reps":8,"primer":true}],
      "phaseRules":{"peak":"maintain"}}}
    """

    static var race: PlanPreset { try! PlanCatalog.decode(Data(raceJSON.utf8)) }
    static var hybrid: PlanPreset { try! PlanCatalog.decode(Data(hybridJSON.utf8)) }

    /// Monday 2026-11-30.
    static let monday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 30))!
    static func day(_ offset: Int) -> Date { PlanCalendar.adding(days: offset, to: monday) }

    static var libraryIDs: Set<String> { Set(MovementGroupCatalog.bundledLibrary.map(\.id)) }
    static var groupIDs: Set<String> { Set(MovementGroupCatalog.bundled.map(\.id)) }
    static var library: [String: LibraryExercise] { MuscleBalance.bundledLibraryByID }
    static var groups: [String: MovementGroup] { Dictionary(MovementGroupCatalog.bundled.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }) }
}

// MARK: - PlanPreset & Catalog Tests

struct PlanPresetTests {

    @Test func fixturesDecodeAndAnswerQuestions() {
        let race = PlanFixtures.race
        #expect(race.level == .novice && race.anchor == .race && !race.isSteady)
        #expect(race.phase(forWeek: 0)?.name == .build)
        #expect(race.phase(forWeek: 2)?.name == .taper)
        #expect(race.isLightWeek(1) && !race.isLightWeek(0))
        #expect(abs(race.cardioMiles(forWeek: 0) - 15 / 1.609344) < 0.0001, "km converted to miles")
        #expect(race.cardioMinutes(forWeek: 0) == 30, "only time-only sessions count as minutes")
        #expect(race.sessionsPerWeek.cardio == 3 && race.sessionsPerWeek.strengthDays == 0)
        let hybrid = PlanFixtures.hybrid
        #expect(hybrid.isSteady)
        #expect(hybrid.cardioSessions(forWeek: 7).count == 2, "steady weeks cycle")
        #expect(hybrid.phase(forWeek: 40)?.name == .steady)
        #expect(hybrid.strengthRule(for: .peak) == .maintain)
        #expect(hybrid.strengthRule(for: .base) == .full)
        #expect(hybrid.sessionsPerWeek.strengthDays == 2)
    }

    @Test func levelsOrder() {
        #expect(PlanLevel.novice < .intermediate && PlanLevel.intermediate < .advanced)
        #expect(PlanLevel.advanced.displayName == "Advanced")
    }

    @Test func catalogSortsAndFilters() {
        let presets = PlanCatalog.sorted([PlanFixtures.hybrid, PlanFixtures.race])
        #expect(presets.map(\.id) == ["fixture-race", "fixture-hybrid"], "endurance before hybrid")
        #expect(PlanCatalog.filter(presets, categories: [.hybrid], level: nil).map(\.id) == ["fixture-hybrid"])
        #expect(PlanCatalog.filter(presets, categories: [], level: .novice).map(\.id) == ["fixture-race"])
        #expect(PlanCatalog.categories(for: .cardio) == [.endurance, .hybrid])
        #expect(PlanCatalog.categories(for: .strength) == [.strength, .hybrid])
        #expect(PlanCatalog.preset(id: "fixture-hybrid", in: presets)?.name == "Fixture Hybrid")
    }

    @Test func fixturesAreValid() {
        #expect(PresetValidator.problems(PlanFixtures.race, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs).isEmpty)
        #expect(PresetValidator.problems(PlanFixtures.hybrid, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs).isEmpty)
    }

    @Test func categoryFollowsDisciplines() {
        #expect(PlanFixtures.race.category == .endurance)
        #expect(PlanFixtures.hybrid.category == .hybrid)
        var strength = PlanFixtures.hybrid
        strength.disciplines = [.strength]
        #expect(strength.category == .strength)
    }

    @Test func personaLineHidesBlankAndLegacyValues() {
        var preset = PlanFixtures.race
        #expect(preset.personaLine == "Novice runners racing a first 10K.")
        preset.persona = " "
        #expect(preset.personaLine == nil)
        // Snapshots applied before the persona line stored the category word.
        preset.persona = "endurance"
        #expect(preset.personaLine == nil)
    }

    @Test func everyBundledPresetHasAPersonaLine() {
        for preset in PlanCatalog.bundled {
            #expect(preset.personaLine != nil, "\(preset.id)")
        }
    }

    @Test func validatorCatchesStructuralMistakes() {
        var broken = PlanFixtures.race
        broken.prerequisites = []
        broken.phases = [PlanPhase(name: .build, weeks: [1, 1])]
        broken.lightWeeks = [9]
        broken.cardio?.weeks[0].sessions.append(PresetCardioSession(day: 7, type: "Jog"))
        broken.persona = "  "
        let problems = PresetValidator.problems(broken, libraryIDs: [], groupIDs: [])
        #expect(problems.contains("no prerequisites"))
        #expect(problems.contains("phases don't cover 3 weeks"))
        #expect(problems.contains("light week 9 is outside the plan"))
        #expect(problems.contains("week 1 day 7: day out of range"))
        #expect(problems.contains("week 1 day 7: unknown type Jog"))
        #expect(problems.contains("week 1 day 7: no distance or duration"))
        #expect(problems.contains("no persona line"))

        var strength = PlanFixtures.hybrid
        strength.strength?.base.append(PresetStrengthItem(id: "sq", day: 1, lift: "nope", sets: 3))
        let strengthProblems = PresetValidator.problems(strength, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs)
        #expect(strengthProblems.contains("duplicate strength item ids"))
        #expect(strengthProblems.contains("sq: unknown lift nope"))
        #expect(strengthProblems.contains("sq: sets and reps go together"))
    }

    @Test func everyBundledPresetIsValid() {
        for preset in PlanCatalog.bundled {
            let problems = PresetValidator.problems(preset, libraryIDs: PlanFixtures.libraryIDs, groupIDs: PlanFixtures.groupIDs)
            #expect(problems.isEmpty, "\(preset.id): \(problems)")
        }
    }
}

// MARK: - PlanMaterializer Tests

struct PlanMaterializerTests {

    private func params(start: Date = PlanFixtures.day(2), race: Date? = nil, longRun: Int? = nil, firstWeekday: Int = 2) -> PlanParameters {
        PlanParameters(startDate: start, raceDate: race, longRunWeekday: longRun, firstWeekday: firstWeekday)
    }

    @Test func raceAnchorCountsBackAndLandsTheRaceOnRaceDay() {
        // Race on Saturday 2026-12-19 (day 19), Monday weeks.
        let layout = PlanMaterializer.layout(PlanFixtures.race, parameters: params(race: PlanFixtures.day(19)), library: [:], groups: [:])
        #expect(layout.startDate == PlanFixtures.monday)
        #expect(layout.rotation == 6, "preset race is day 6 (Sunday); Saturday is day 5")
        let race = layout.sessions.last
        #expect(race?.type == .race)
        #expect(race?.date == PlanFixtures.day(19))
        #expect(layout.sessions.count == 7)
        #expect(layout.sessions.first?.week == 0)
    }

    @Test func startAnchorUsesTheWeekOfTheStartDate() {
        var preset = PlanFixtures.race
        preset.anchor = .start
        let layout = PlanMaterializer.layout(preset, parameters: params(start: PlanFixtures.day(10)), library: [:], groups: [:])
        #expect(layout.startDate == PlanFixtures.day(7))
        #expect(layout.rotation == 0)
        let first = layout.sessions.first
        #expect(first?.date == PlanFixtures.day(8) && first?.type == .easyRun)
        #expect(abs((first?.distanceMiles ?? 0) - 5 / 1.609344) < 0.0001)
        let tempo = layout.sessions.first { $0.type == .tempoRun }
        #expect(tempo?.durationSeconds == 1800 && tempo?.isKey == true && tempo?.notes == "20 min steady")
        #expect(tempo?.name == "Tempo Run", "name defaults to the type")
    }

    @Test func longRunDayRotatesTheWholeWeek() {
        var preset = PlanFixtures.race
        preset.anchor = .start
        // Long run is day 6 (Sunday in Monday weeks); ask for Saturday (weekday 6).
        let layout = PlanMaterializer.layout(preset, parameters: params(start: PlanFixtures.monday, longRun: 6), library: [:], groups: [:])
        #expect(layout.rotation == 6)
        let long = layout.sessions.first { $0.type == .longRun }
        #expect(long?.date == PlanFixtures.day(5))
        #expect(layout.sessions.first?.dayOffset == 0, "Tuesday easy run → Monday")
    }

    @Test func steadyPlansMaterialiseAHorizonAndCardsLandInLanes() {
        let layout = PlanMaterializer.layout(PlanFixtures.hybrid, parameters: params(start: PlanFixtures.monday), library: PlanFixtures.library, groups: PlanFixtures.groups)
        #expect(layout.sessions.count == 2 * PlanMaterializer.steadyHorizonWeeks)
        let squat = layout.cards.first { $0.id == "sq" }
        #expect(squat?.weekdayIndex == 1, "day 0 of a Monday week is Monday (lane 1)")
        #expect(squat?.name == PlanFixtures.library["back-squat"]?.name)
        #expect(squat?.sets == 3 && squat?.reps == 5)
        let row = layout.cards.first { $0.id == "row" }
        #expect(row?.groupID == "group-row" && row?.libraryExerciseID == nil)
        #expect(layout.cards.first { $0.id == "rdl" }?.weekdayIndex == 4)
    }

    @Test func weekdayIndexWrapsFromTheWeekStart() {
        #expect(PlanMaterializer.weekdayIndex(dayOffset: 0, firstWeekday: 1) == 0)
        #expect(PlanMaterializer.weekdayIndex(dayOffset: 6, firstWeekday: 2) == 0, "Monday weeks end on Sunday")
        #expect(PlanMaterializer.weekdayIndex(dayOffset: 2, firstWeekday: 7) == 1)
    }

    @Test func layoutIsDeterministic() {
        let a = PlanMaterializer.layout(PlanFixtures.hybrid, parameters: params(), library: PlanFixtures.library, groups: PlanFixtures.groups)
        let b = PlanMaterializer.layout(PlanFixtures.hybrid, parameters: params(), library: PlanFixtures.library, groups: PlanFixtures.groups)
        #expect(a == b, "preview and apply see the same layout")
    }
}

// MARK: - PlanApplier / Remover / Shifter Tests

struct PlanApplierTests {

    private func context() -> ModelContext { ModelContext(ModelContainerFactory.makePreviewContainer()) }
    private func raceParams() -> PlanParameters {
        PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2)
    }

    @Test func applyAddsLinkedSessionsAndCards() throws {
        let context = context()
        let existing = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", weekdayIndex: 1)
        context.insert(existing)
        let outcome = try PlanApplier.apply(PlanFixtures.hybrid, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2), in: context, now: PlanFixtures.monday)
        #expect(outcome.sessionsAdded == 2 * PlanMaterializer.steadyHorizonWeeks)
        #expect(outcome.cardsAdopted == ["Back Squat"], "the athlete's own card joins the plan instead of being doubled")
        #expect(existing.planID == outcome.plan.id && existing.planItemID == "sq" && existing.plannedSets == 3)
        #expect(outcome.cardsSkipped.isEmpty)
        #expect(outcome.cardsAdded.count == 2)
        let sessions = try context.fetch(FetchDescriptor<Exercise>())
        #expect(sessions.allSatisfy { $0.planID == outcome.plan.id && $0.planWeekIndex != nil && $0.planDayOffset != nil })
        #expect(sessions.filter(\.isKeyWorkout).count == PlanMaterializer.steadyHorizonWeeks)
        let cards = try context.fetch(FetchDescriptor<StrengthExercise>()).filter { $0.planID == outcome.plan.id }
        #expect(Set(cards.compactMap(\.planItemID)) == ["sq", "row", "rdl"])
        #expect(try context.fetch(FetchDescriptor<StrengthLift>()).contains { $0.liftKey == "romanian-deadlift" })
        #expect(outcome.plan.preset?.id == "fixture-hybrid", "the preset is snapshotted")
        #expect(outcome.plan.disciplines == [.cardio, .strength])
    }

    @Test func oneActivePlanPerTrackAndRaceNeedsADate() throws {
        let context = context()
        _ = try PlanApplier.apply(PlanFixtures.race, parameters: raceParams(), in: context)
        #expect(throws: PlanApplyError.trackBusy(.cardio, planName: "Fixture 10K")) {
            try PlanApplier.apply(PlanFixtures.hybrid, parameters: raceParams(), in: context)
        }
        var noDate = raceParams()
        noDate.raceDate = nil
        #expect(throws: PlanApplyError.missingRaceDate) {
            try PlanApplier.apply(PlanFixtures.race, parameters: noDate, in: ModelContext(ModelContainerFactory.makePreviewContainer()))
        }
    }

    @Test func trainingInclusionFollowsTheAthletesDefaults() throws {
        let context = context()
        var preset = PlanFixtures.race
        preset.cardio?.weeks[0].sessions.append(PresetCardioSession(day: 4, type: "Walk", duration: 30))
        _ = try PlanApplier.apply(preset, parameters: raceParams(), in: context)
        let walk = try context.fetch(FetchDescriptor<Exercise>()).first { $0.type == .walk }
        #expect(walk?.countsTowardTraining == false, "walks are excluded on a fresh install")
    }

    @Test func steadyTopUpAddsOnlyMissingWeeks() throws {
        let context = context()
        let params = PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2)
        let plan = try PlanApplier.apply(PlanFixtures.hybrid, parameters: params, in: context, now: PlanFixtures.monday).plan
        var sessions = try context.fetch(FetchDescriptor<Exercise>())
        #expect(PlanApplier.topUp(plan, sessions: sessions, in: context, now: PlanFixtures.monday) == 0)
        let threeWeeksOn = PlanFixtures.day(21)
        #expect(PlanApplier.topUp(plan, sessions: sessions, in: context, now: threeWeeksOn) == 6)
        sessions = try context.fetch(FetchDescriptor<Exercise>())
        #expect(sessions.compactMap(\.planWeekIndex).max() == 3 + PlanMaterializer.steadyHorizonWeeks - 1)
        #expect(PlanApplier.topUp(plan, sessions: sessions, in: context, now: threeWeeksOn) == 0, "idempotent")
    }

    @Test func undoRemovesUnrecordedWorkAndKeepsRecords() throws {
        let context = context()
        let outcome = try PlanApplier.apply(PlanFixtures.hybrid, parameters: raceParams(), in: context, now: PlanFixtures.monday)
        let sessions = try context.fetch(FetchDescriptor<Exercise>())
        sessions[0].workout = Workout(draftFrom: sessions[0])
        context.insert(StrengthRecord(liftKey: "romanian-deadlift", value: 135))
        PlanRemover.undoApply(outcome.plan, in: context)
        let left = try context.fetch(FetchDescriptor<Exercise>())
        #expect(left.count == 1 && left[0].planID == nil, "the recorded session stays, unlinked from the deleted plan")
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<StrengthRecord>()).count == 1)
        #expect(try context.fetch(FetchDescriptor<TrainingPlan>()).isEmpty)
    }

    @Test func stopKeepingAsOwnUnlinksEverything() throws {
        let context = context()
        let outcome = try PlanApplier.apply(PlanFixtures.hybrid, parameters: raceParams(), in: context, now: PlanFixtures.monday)
        PlanRemover.end(outcome.plan, sessions: .keepAsOwn, cards: .keepAsOwn, in: context)
        #expect(outcome.plan.status == .stopped)
        #expect(try context.fetch(FetchDescriptor<Exercise>()).allSatisfy { $0.planID == nil })
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).allSatisfy { $0.planID == nil && $0.planItemID == nil })
        #expect(PlanApplier.activePlan(for: .cardio, in: PlanApplier.livePlans(in: context)) == nil)
    }
}

struct PlanShifterTests {

    private func applied() throws -> (ModelContext, TrainingPlan, [Exercise]) {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let plan = try PlanApplier.apply(PlanFixtures.race, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2), in: context).plan
        let sessions = PlanShifter.sessions(of: plan, in: context).sorted { $0.date < $1.date }
        return (context, plan, sessions)
    }

    @Test func aMovedSessionKeepsItsMoveThroughANudge() throws {
        let (_, plan, sessions) = try applied()
        let moved = sessions[1] // week 0 tempo, Thursday (day 3)
        let original = moved.date
        moved.date = PlanCalendar.adding(days: 1, to: original) // athlete drags it to Friday
        let untouched = sessions[0]
        let untouchedDate = untouched.date
        #expect(PlanShifter.isMoved(moved, plan: plan))
        #expect(!PlanShifter.isMoved(untouched, plan: plan))

        #expect(PlanShifter.shift(plan, fromWeek: 0, byDays: 7, sessions: sessions))
        #expect(moved.date == PlanCalendar.adding(days: 8, to: original), "moved session shifts by the same week, keeping its +1 day")
        #expect(untouched.date == PlanCalendar.adding(days: 7, to: untouchedDate))
        #expect(PlanShifter.isMoved(moved, plan: plan), "still marked moved")
        #expect(!PlanShifter.isMoved(untouched, plan: plan), "still on plan")
        #expect(moved.planID == plan.id, "the link is never broken")
    }

    @Test func recordedSessionsAndEarlierWeeksNeverMove() throws {
        let (_, plan, sessions) = try applied()
        let recorded = sessions.last { $0.planWeekIndex == 1 }!
        recorded.workout = Workout(draftFrom: recorded)
        let recordedDate = recorded.date
        let weekZero = sessions.first!
        let weekZeroDate = weekZero.date
        let laterUnrecorded = sessions.first { $0.planWeekIndex == 1 && !$0.isCompleted }!
        let laterDate = laterUnrecorded.date
        PlanShifter.shift(plan, fromWeek: 1, byDays: 7, sessions: sessions)
        #expect(recorded.date == recordedDate)
        #expect(weekZero.date == weekZeroDate)
        #expect(laterUnrecorded.date == PlanCalendar.adding(days: 7, to: laterDate))
        #expect(plan.calendar.position(of: PlanCalendar.adding(days: 1, to: laterDate)) == .gap)
    }

    @Test func undoRestoresDatesAndOverlapsAreRefused() throws {
        let (_, plan, sessions) = try applied()
        let before = sessions.map(\.date)
        #expect(!PlanShifter.shift(plan, fromWeek: 1, byDays: -7, sessions: sessions), "would overlap week 0")
        #expect(PlanShifter.shift(plan, fromWeek: 1, byDays: 7, sessions: sessions))
        #expect(PlanShifter.undoLastShift(plan, sessions: sessions))
        #expect(sessions.map(\.date) == before)
        #expect(plan.shifts.isEmpty)
        #expect(!PlanShifter.undoLastShift(plan, sessions: sessions))
    }

    @Test func resetToPlanReturnsAMovedSession() throws {
        let (_, plan, sessions) = try applied()
        PlanShifter.shift(plan, fromWeek: 0, byDays: 7, sessions: sessions)
        let session = sessions[2]
        session.date = PlanCalendar.adding(days: -2, to: session.date)
        PlanShifter.resetToPlan(session, plan: plan)
        #expect(!PlanShifter.isMoved(session, plan: plan))
        #expect(session.date == plan.calendar.expectedDate(week: session.planWeekIndex!, dayOffset: session.planDayOffset!))
    }
}

// MARK: - PlanCardReplacer Tests

@MainActor
struct PlanCardReplacerTests {

    /// 8 weeks: base 1–3, build 4–6, peak 7, taper 8; light week 4.
    private var program: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.lengthWeeks = 8
        preset.phases = [
            PlanPhase(name: .base, weeks: [1, 3]), PlanPhase(name: .build, weeks: [4, 6]),
            PlanPhase(name: .peak, weeks: [7, 7]), PlanPhase(name: .taper, weeks: [8, 8]),
        ]
        preset.lightWeeks = [4]
        preset.cardio?.weeks = (1...8).map { PresetCardioWeek(week: $0, sessions: [PresetCardioSession(day: 2, type: "Easy Run", distance: 4)]) }
        return preset
    }

    private func entry(_ id: String) -> LibraryExercise { MuscleBalance.bundledLibraryByID[id]! }
    private func group(_ id: String) -> MovementGroup { MovementGroupCatalog.bundled.first { $0.id == id }! }

    /// A plan, its back-squat card (Monday, 3×5, base 200, a note) and a row group card the same day.
    private func setUp(week: Int = 2) -> (ModelContext, TrainingPlan, StrengthPlanWeek, StrengthExercise, [StrengthExercise]) {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let preset = program
        let plan = TrainingPlan(name: preset.name, presetID: preset.id, startDate: Date(), lengthWeeks: 8,
                                disciplines: [.cardio, .strength], specData: try? JSONEncoder().encode(preset))
        context.insert(plan)
        let squat = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", muscleGroup: MuscleBalance.bundledLibraryByID["back-squat"]!.muscleGroup, weekdayIndex: 1,
                                     sortOrder: 2, notes: "belt on", plannedSets: 3, plannedReps: 5)
        squat.planID = plan.id
        squat.planItemID = "sq"
        squat.targetValue = 200
        let row = StrengthExercise(name: "Row", weekdayIndex: 1, sortOrder: 3, groupID: "group-row")
        row.planID = plan.id
        row.planItemID = "row"
        context.insert(squat)
        context.insert(row)
        let planWeek = StrengthPlanWeek(planID: plan.id, preset: preset, week: week, lengthWeeks: 8)
        return (context, plan, planWeek, squat, [squat, row])
    }

    @Test func keepsTheSlotAndSwapsTheLift() {
        let (context, plan, planWeek, squat, board) = setUp()
        let planID = squat.planID
        let result = PlanCardReplacer.replace(squat, with: .lift(entry("front-squat")), plan: plan, planWeek: planWeek,
                                              board: board, useMetricUnits: false, in: context)
        #expect(result == .replaced)
        #expect(squat.name == entry("front-squat").name && squat.libraryExerciseID == "front-squat" && squat.groupID == nil)
        #expect(squat.planID == planID && squat.planItemID == "sq")
        #expect(squat.weekdayIndex == 1 && squat.sortOrder == 2 && squat.notes == "belt on")
        #expect(squat.plannedSets == 3 && squat.plannedReps == 5)
        #expect(planWeek.owns(squat), "still a plan card")
        let liftKey = squat.liftKey
        let lifts = (try? context.fetch(FetchDescriptor<StrengthLift>(predicate: #Predicate { $0.liftKey == liftKey }))) ?? []
        #expect(lifts.count == 1, "the new lift exists")
    }

    @Test func rebasesSoThisWeekAsksForTheLastValue() {
        let (context, plan, planWeek, squat, board) = setUp(week: 2)
        let key = StrengthLiftKey.make(libraryID: "front-squat", name: entry("front-squat").name)
        context.insert(StrengthRecord(liftKey: key, value: 185, metric: .weight, measurement: .average))
        PlanCardReplacer.replace(squat, with: .lift(entry("front-squat")), plan: plan, planWeek: planWeek,
                                 board: board, useMetricUnits: false, in: context)
        #expect(squat.targetValue == 165, "two steps of 10 lb earned before week 3")
        #expect(planWeek.prescription(for: squat, metric: .weight, useMetricUnits: false)?.target == 185)
        let changes = (try? context.fetch(FetchDescriptor<StrengthTargetChange>())) ?? []
        #expect(changes.contains { $0.liftKey == key && $0.value == 165 }, "logged under the new lift")
    }

    @Test func noHistoryMeansTrendOnly() {
        let (context, plan, planWeek, squat, board) = setUp()
        PlanCardReplacer.replace(squat, with: .lift(entry("goblet-squat")), plan: plan, planWeek: planWeek,
                                 board: board, useMetricUnits: false, in: context)
        #expect(squat.targetValue == nil)
        let changes = (try? context.fetch(FetchDescriptor<StrengthTargetChange>())) ?? []
        #expect(changes.contains { $0.liftKey == squat.liftKey && $0.value == nil })
    }

    @Test func aGroupCanReplaceALift() {
        let (context, plan, planWeek, squat, board) = setUp()
        let result = PlanCardReplacer.replace(squat, with: .group(group("group-squat")), plan: plan, planWeek: planWeek,
                                              board: board, useMetricUnits: false, in: context)
        #expect(result == .replaced)
        #expect(squat.groupID == "group-squat" && squat.libraryExerciseID == nil && squat.name == group("group-squat").name)
        #expect(squat.targetValue == nil, "group cards track the trend")
        #expect(plan.preset?.strength?.base.first { $0.id == "sq" }?.group == "group-squat")
        #expect(plan.preset?.strength?.base.first { $0.id == "sq" }?.lift == nil)
    }

    @Test func refusesTheSameLiftOrOneAlreadyInTheLane() {
        let (context, plan, planWeek, squat, board) = setUp()
        #expect(PlanCardReplacer.isCurrent(.lift(entry("back-squat")), for: squat))
        #expect(PlanCardReplacer.replace(squat, with: .lift(entry("back-squat")), plan: plan, planWeek: planWeek,
                                         board: board, useMetricUnits: false, in: context) == .unchanged)
        #expect(squat.targetValue == 200)
        let result = PlanCardReplacer.replace(squat, with: .group(group("group-row")), plan: plan, planWeek: planWeek,
                                              board: board, useMetricUnits: false, in: context)
        #expect(result == .alreadyInLane(day: 1, name: group("group-row").name))
        #expect(squat.libraryExerciseID == "back-squat", "nothing changed")

        board[1].isOffloaded = true
        #expect(PlanCardReplacer.replace(squat, with: .group(group("group-row")), plan: plan, planWeek: planWeek,
                                         board: board, useMetricUnits: false, in: context) == .replaced,
                "an offloaded card doesn't block")
    }

    @Test func dropsFutureOverrideTargetsOnly() {
        let (context, plan, planWeek, squat, board) = setUp(week: 2)
        let past = PlanWeekOverride(planID: plan.id, itemID: "sq", weekIndex: 1)
        past.target = 190
        let future = PlanWeekOverride(planID: plan.id, itemID: "sq", weekIndex: 4)
        future.target = 240
        future.sets = 4
        let other = PlanWeekOverride(planID: plan.id, itemID: "rdl", weekIndex: 4)
        other.target = 150
        [past, future, other].forEach(context.insert)
        PlanCardReplacer.replace(squat, with: .lift(entry("front-squat")), plan: plan, planWeek: planWeek,
                                 board: board, useMetricUnits: false, in: context)
        #expect(past.target == 190)
        #expect(future.target == nil && future.sets == 4)
        #expect(other.target == 150)
    }

    @Test func theSnapshotLearnsTheSwapForRunItAgain() throws {
        let (context, plan, planWeek, squat, board) = setUp()
        PlanCardReplacer.replace(squat, with: .lift(entry("front-squat")), plan: plan, planWeek: planWeek,
                                 board: board, useMetricUnits: false, in: context)
        #expect(plan.preset?.strength?.base.first { $0.id == "sq" }?.lift == "front-squat")
        let layout = PlanMaterializer.layout(try #require(plan.preset),
                                             parameters: PlanParameters(startDate: Date(), raceDate: nil, longRunWeekday: nil, firstWeekday: 1),
                                             library: MuscleBalance.bundledLibraryByID, groups: PlanApplier.bundledGroups)
        #expect(layout.cards.first { $0.id == "sq" }?.libraryExerciseID == "front-squat")
    }

    @Test func recordsAreUntouched() {
        let (context, plan, planWeek, squat, board) = setUp()
        let oldKey = squat.liftKey
        let record = StrengthRecord(liftKey: oldKey, slotID: squat.id, value: 205, metric: .weight, measurement: .average)
        record.planID = plan.id
        record.planWeekIndex = 1
        context.insert(record)
        PlanCardReplacer.replace(squat, with: .lift(entry("front-squat")), plan: plan, planWeek: planWeek,
                                 board: board, useMetricUnits: false, in: context)
        #expect(record.liftKey == oldKey && record.slotID == squat.id && record.planID == plan.id && record.planWeekIndex == 1)
    }

    @Test func replaceItemIgnoresUnknownItems() {
        let (_, plan, _, _, _) = setUp()
        let before = plan.specData
        plan.replaceItem(id: "nope", lift: "front-squat", group: nil)
        #expect(plan.specData == before)
    }
}

// MARK: - PlanWeekPrescription Tests

struct PlanWeekPrescriptionTests {

    /// 8 weeks: base 1–3, build 4–6, peak 7, taper 8; light week 4.
    private var program: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.lengthWeeks = 8
        preset.anchor = .start
        preset.phases = [
            PlanPhase(name: .base, weeks: [1, 3]), PlanPhase(name: .build, weeks: [4, 6]),
            PlanPhase(name: .peak, weeks: [7, 7]), PlanPhase(name: .taper, weeks: [8, 8]),
        ]
        preset.lightWeeks = [4]
        preset.strength?.phaseRules = ["peak": .maintain, "taper": .lightOnce]
        preset.cardio?.weeks = (1...8).map { PresetCardioWeek(week: $0, sessions: [PresetCardioSession(day: 2, type: "Easy Run", distance: 4)]) }
        return preset
    }

    private func item(_ id: String, in preset: PlanPreset) -> PresetStrengthItem { preset.strength!.base.first { $0.id == id }! }

    private func rx(_ id: String, week: Int, base: Double? = 200, preset: PlanPreset? = nil, override: PlanOverrideValues? = nil) -> PlanPrescription {
        let preset = preset ?? program
        let item = item(id, in: preset)
        return StrengthPlanWeek.prescription(item: item, preset: preset, week: week, base: base, sets: item.sets, reps: item.reps,
                                             step: 10, metric: .weight, useMetricUnits: false, override: override)
    }

    @Test func progressionCountsOnlyFullNonLightWeeks() {
        #expect(StrengthPlanWeek.progressedWeeks(before: 0, in: program) == 0)
        #expect(StrengthPlanWeek.progressedWeeks(before: 3, in: program) == 3)
        #expect(StrengthPlanWeek.progressedWeeks(before: 5, in: program) == 4, "light week 4 doesn't count")
        #expect(StrengthPlanWeek.progressedWeeks(before: 7, in: program) == 5, "peak (maintain) doesn't count")
    }

    @Test func stepEveryClimbsAndFreezesAtPeak() {
        #expect(rx("sq", week: 0).target == 200)
        #expect(rx("sq", week: 2).target == 220)
        let peak = rx("sq", week: 6)
        #expect(peak.target == 250 && peak.sets == 2, "maintenance: one fewer set, no new progression")
        #expect(rx("sq", week: 1, base: nil).target == nil, "trend-only lifts stay trend-only")
    }

    @Test func lightWeeksScaleTargets() {
        let light = rx("sq", week: 3)
        #expect(light.isLight)
        #expect(light.target == 205, "base 200 + 3 steps = 230, ×0.9 = 207 → rounds down to 205")
    }

    @Test func taperKeepsOneLightDay() {
        let first = rx("sq", week: 7)
        #expect(first.isLight && !first.skipped)
        #expect(rx("rdl", week: 7).skipped, "only the first strength day remains")
    }

    @Test func wavesRaiseRepsThenWeight() {
        var preset = program
        preset.strength!.base[0].progression = ProgressionRule(kind: .wave, weeks: nil, steps: 3)
        #expect(rx("sq", week: 0, preset: preset).reps == 5)
        #expect(rx("sq", week: 1, preset: preset).reps == 6)
        #expect(rx("sq", week: 2, preset: preset).reps == 7)
        let next = rx("sq", week: 4, preset: preset) // progressed 3 (week 3 is light)
        #expect(next.reps == 5 && next.target == 210)
    }

    @Test func progressionOffsetMatchesThePrescription() {
        var preset = program
        #expect(StrengthPlanWeek.progressionOffset(item: item("row", in: preset), preset: preset, week: 5, step: 10) == 0, "hold")
        #expect(StrengthPlanWeek.progressionOffset(item: item("sq", in: preset), preset: preset, week: 2, step: 10) == 20)
        #expect(StrengthPlanWeek.progressionOffset(item: item("sq", in: preset), preset: preset, week: 6, step: 10) == 50,
                "light week 4 and the maintain peak earn nothing")
        for week in 0..<8 where !rx("sq", week: week).isLight {
            #expect(rx("sq", week: week, base: 0).target == StrengthPlanWeek.progressionOffset(item: item("sq", in: preset), preset: preset, week: week, step: 10))
        }
        preset.strength!.base[0].progression = ProgressionRule(kind: .wave, weeks: nil, steps: 3)
        #expect(StrengthPlanWeek.progressionOffset(item: item("sq", in: preset), preset: preset, week: 4, step: 10) == 10)
        preset.lengthWeeks = 0
        #expect(StrengthPlanWeek.progressionOffset(item: item("sq", in: preset), preset: preset, week: 4, step: 10) == 0, "steady plans don't progress")
    }

    @Test func primerOnlyAndOffRules() {
        var preset = program
        preset.strength?.phaseRules = ["taper": .primerOnly, "peak": .off]
        #expect(rx("rdl", week: 7, preset: preset).isLight)
        #expect(rx("sq", week: 7, preset: preset).skipped)
        #expect(rx("sq", week: 6, preset: preset).skipped)
    }

    @Test func overridesWinFieldByField() {
        let changed = rx("sq", week: 1, override: PlanOverrideValues(sets: 5, reps: nil, target: 195, skipped: false))
        #expect(changed.sets == 5 && changed.reps == 5 && changed.target == 195)
        #expect(rx("sq", week: 1, override: PlanOverrideValues(skipped: true)).skipped)
    }

    @Test func steadyPlansNeverProgressOnTheirOwn() {
        let steady = rx("sq", week: 10, preset: PlanFixtures.hybrid)
        #expect(steady.target == 200 && steady.sets == 3 && !steady.isLight)
    }

    @Test func weekContextOwnsPlanCardsHeadlinesAndStamps() {
        let planID = UUID()
        let week = StrengthPlanWeek(planID: planID, preset: program, week: 2, lengthWeeks: 8, overrides: ["sq#2": PlanOverrideValues(reps: 3, skipped: false)])
        #expect(week.headline == "Week 3 of 8 · Base")
        #expect(week.isProgram && !week.isLightWeek)
        #expect(StrengthPlanWeek(planID: planID, preset: program, week: 3, lengthWeeks: 8).isLightWeek)
        let card = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", plannedSets: 3, plannedReps: 5)
        #expect(week.prescription(for: card, metric: .weight, useMetricUnits: false) == nil, "not a plan card")
        #expect(card.weekSummary(week) == "3×5")
        card.planID = planID
        card.planItemID = "sq"
        card.targetValue = 200
        let planned = week.prescription(for: card, metric: .weight, useMetricUnits: false)
        #expect(planned?.reps == 3 && planned?.target == 220, "lower body steps 10 lb")
        #expect(card.weekSummary(week) == "3×3")
        let record = StrengthRecord(liftKey: "back-squat")
        week.stamp(record, slot: card)
        #expect(record.planID == planID && record.planWeekIndex == 2)
        let other = StrengthRecord(liftKey: "x")
        week.stamp(other, slot: StrengthExercise(name: "Curl"))
        #expect(other.planID == nil)
    }

    @Test func weekTargetsAndCardTargetsFollowTheProgram() {
        let planID = UUID()
        let week = StrengthPlanWeek(planID: planID, preset: program, week: 2, lengthWeeks: 8)
        let card = StrengthExercise(name: "Back Squat", libraryExerciseID: "back-squat", plannedSets: 3, plannedReps: 5)
        card.planID = planID
        card.planItemID = "sq"
        card.targetValue = 200
        #expect(StrengthTargets.weekTarget(for: card, metric: .weight, isLightWeek: false, useMetricUnits: false, planWeek: week) == 220)
        #expect(StrengthTargets.weekTarget(for: card, metric: .weight, isLightWeek: true, useMetricUnits: false, planWeek: week) == 195, "a manual light week still scales")
        #expect(StrengthTargets.weekTarget(for: card, metric: .weight, isLightWeek: false, useMetricUnits: false) == 200, "without the plan: the base")
        let shown = StrengthTargets.cardTarget(card, lift: nil, records: [], changes: [], lowerBody: true, isLightWeek: false, useMetricUnits: false, now: Date(), planWeek: week)
        #expect(shown?.value == 220 && shown?.nudge == nil)
    }

    @Test func applySeedsTargetsFromTheAthletesRecords() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        context.insert(StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(-3), value: 185, metric: .weight, measurement: .average))
        let outcome = try PlanApplier.apply(PlanFixtures.hybrid, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2), in: context, now: PlanFixtures.monday)
        let cards = try context.fetch(FetchDescriptor<StrengthExercise>()).filter { $0.planID == outcome.plan.id }
        #expect(cards.first { $0.planItemID == "sq" }?.targetValue == 185)
        #expect(cards.first { $0.planItemID == "rdl" }?.targetValue == nil, "no history, no invented weight")
        #expect(try context.fetch(FetchDescriptor<StrengthTargetChange>()).count == 1, "logged through the editor")
    }
}

// MARK: - PlanProgress Tests

struct PlanHeaderStateTests {

    private let calendar = PlanCalendar(startDate: PlanFixtures.monday, lengthWeeks: 3)

    @Test func insideAWeekShowsWeekPhaseAndLight() {
        let state = PlanHeaderState(name: "Fixture 10K", preset: PlanFixtures.race, calendar: calendar, now: PlanFixtures.day(9))
        #expect(state.detail == "Week 2 of 3 · Build · Light week")
        #expect(state.currentWeek == 1 && state.nudgeFromWeek == 1)
        #expect(!state.canNudgeEarlier, "would overlap week 1")
        #expect(!state.canUndoNudge && !state.offersWhatNext)
        #expect(state.segments == [PlanTimelineSegment(phase: .build, weeks: 0..<2), PlanTimelineSegment(phase: .taper, weeks: 2..<3)])
    }

    @Test func beforeGapAfterAndTheLastWeek() {
        let before = PlanHeaderState(name: "P", preset: PlanFixtures.race, calendar: calendar, now: PlanFixtures.day(-3))
        #expect(before.detail.hasPrefix("Starts ") && before.nudgeFromWeek == 0 && before.canNudgeEarlier)
        let shifted = calendar.shifted(fromWeek: 1, byDays: 7)
        let gap = PlanHeaderState(name: "P", preset: PlanFixtures.race, calendar: shifted, now: PlanFixtures.day(9))
        #expect(gap.position == .gap && gap.nudgeFromWeek == 1 && gap.detail.hasPrefix("Resumes "))
        #expect(gap.canNudgeEarlier && gap.canUndoNudge)
        let last = PlanHeaderState(name: "P", preset: PlanFixtures.race, calendar: calendar, now: PlanFixtures.day(15))
        #expect(last.offersWhatNext && last.currentWeek == 2)
        let after = PlanHeaderState(name: "P", preset: PlanFixtures.race, calendar: calendar, now: PlanFixtures.day(30))
        #expect(after.detail == "Finished" && after.offersWhatNext && !after.canNudgeEarlier)
    }

    @Test func steadyPlansHaveNoTimelineOrEnd() {
        let steady = PlanHeaderState(name: "Base", preset: PlanFixtures.hybrid, calendar: PlanCalendar(startDate: PlanFixtures.monday, lengthWeeks: 0), now: PlanFixtures.day(40))
        #expect(steady.detail == "Steady plan" && steady.segments.isEmpty && !steady.offersWhatNext)
    }
}

struct MissedWeekDetectorTests {

    private func applied() throws -> (ModelContext, TrainingPlan) {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let plan = try PlanApplier.apply(PlanFixtures.race, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2), in: context).plan
        return (context, plan)
    }

    @Test func previousWeekOnlyDuringTheFollowingWeek() {
        let calendar = PlanCalendar(startDate: PlanFixtures.monday, lengthWeeks: 3)
        #expect(MissedWeekDetector.previousWeek(calendar: calendar, now: PlanFixtures.day(3)) == nil)
        #expect(MissedWeekDetector.previousWeek(calendar: calendar, now: PlanFixtures.day(8)) == 0)
        #expect(MissedWeekDetector.previousWeek(calendar: calendar, now: PlanFixtures.day(15)) == 1)
        #expect(MissedWeekDetector.previousWeek(calendar: calendar, now: PlanFixtures.day(40)) == nil)
    }

    @Test func aMostlyUndoneWeekIsReportedAndDismissible() throws {
        let (context, plan) = try applied()
        let sessions = PlanShifter.sessions(of: plan, in: context)
        let missed = try #require(MissedWeekDetector.check(planID: plan.id, calendar: plan.calendar, preset: plan.preset,
                                                            sessions: sessions, cards: [], records: [], now: PlanFixtures.day(8)))
        #expect(missed.week == 0 && missed.planned == 3 && missed.done == 0)
        let raw = MissedWeekDetector.dismiss(missed, in: "")
        #expect(MissedWeekDetector.isDismissed(missed, in: raw))
        for session in sessions where session.planWeekIndex == 0 { session.workout = Workout(draftFrom: session) }
        #expect(MissedWeekDetector.check(planID: plan.id, calendar: plan.calendar, preset: plan.preset,
                                         sessions: sessions, cards: [], records: [], now: PlanFixtures.day(8)) == nil)
    }

    @Test func strengthCountsLoggedPlanCards() {
        let planID = UUID()
        let preset = PlanFixtures.hybrid
        let card = StrengthExercise(name: "Squat", libraryExerciseID: "back-squat")
        card.planID = planID
        card.planItemID = "sq"
        let calendar = PlanCalendar(startDate: PlanFixtures.monday, lengthWeeks: 0)
        let missed = MissedWeekDetector.check(planID: planID, calendar: calendar, preset: preset, sessions: [], cards: [card], records: [], now: PlanFixtures.day(8))
        #expect(missed?.planned == 1 && missed?.done == 0)
        let record = StrengthRecord(liftKey: "back-squat", slotID: card.id)
        record.planID = planID
        record.planWeekIndex = 0
        #expect(MissedWeekDetector.check(planID: planID, calendar: calendar, preset: preset, sessions: [], cards: [card], records: [record], now: PlanFixtures.day(8)) == nil)
    }

    @Test func raceAnchoredPlansDefaultToCarryingOn() {
        #expect(MissedWeekDetector.choices(raceAnchored: true).first == .carryOn)
        #expect(MissedWeekDetector.choices(raceAnchored: false).first == .repeatWeek)
    }
}

struct PlanSessionEditorTests {

    @Test func scopeEditsReachTheSameSlotAndScale() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        var preset = PlanFixtures.race
        preset.cardio?.weeks[1].sessions[0].distance = 6
        let plan = try PlanApplier.apply(preset, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2), in: context).plan
        let sessions = PlanShifter.sessions(of: plan, in: context)
        let easy = sessions.filter { $0.type == .easyRun }.sorted { $0.date < $1.date }
        #expect(easy.count == 3)
        let first = easy[0]
        #expect(PlanSessionEditor.siblings(of: first, originalType: .easyRun, in: sessions, scope: .thisSession).isEmpty)
        let later = PlanSessionEditor.siblings(of: first, originalType: .easyRun, in: sessions, scope: .thisAndLater)
        #expect(Set(later.map(\.id)) == Set([easy[1].id, easy[2].id]), "same plan day, same type, later weeks")
        let before = PlanSessionFields(first)
        let oldSecond = easy[1].distanceMiles
        first.distanceMiles *= 2
        first.name = "Steady run"
        first.date = PlanCalendar.adding(days: 1, to: first.date)
        PlanSessionEditor.carry(from: before, to: PlanSessionFields(first), dayDelta: 1, siblings: later)
        #expect(abs(easy[1].distanceMiles - oldSecond * 2) < 0.0001, "scaled, not copied")
        #expect(easy[1].name == "Steady run")
        #expect(PlanShifter.isMoved(easy[1], plan: plan))
        #expect(easy[1].planID == plan.id)
    }

    @Test func wholePlanIncludesEarlierWeeksButNeverRecorded() {
        let planID = UUID()
        func session(_ week: Int, done: Bool = false) -> Exercise {
            let e = Exercise(name: "Run", type: .easyRun, durationSeconds: 1800, distanceMiles: 3, date: PlanFixtures.day(7 * week))
            e.planID = planID
            e.planWeekIndex = week
            e.planDayOffset = 0
            if done { e.workout = Workout(draftFrom: e) }
            return e
        }
        let edited = session(2)
        let all = [session(0), session(1, done: true), edited, session(3)]
        let whole = PlanSessionEditor.siblings(of: edited, originalType: .easyRun, in: all, scope: .wholePlan)
        #expect(whole.map(\.planWeekIndex) == [0, 3])
        let before = PlanSessionFields(edited)
        var after = before
        after.durationSeconds = 2700
        after.type = .tempoRun
        PlanSessionEditor.carry(from: before, to: after, dayDelta: 0, siblings: whole)
        #expect(whole.allSatisfy { $0.durationSeconds == 2700 && $0.type == .tempoRun })
        #expect(all[1].type == .easyRun)
    }
}

struct PlanTransitionsTests {

    private var program: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.lengthWeeks = 4
        preset.anchor = .start
        preset.phases = [PlanPhase(name: .build, weeks: [1, 3]), PlanPhase(name: .peak, weeks: [4, 4])]
        preset.strength?.phaseRules = ["peak": .maintain]
        preset.cardio?.weeks = (1...4).map { PresetCardioWeek(week: $0, sessions: [PresetCardioSession(day: 2, type: "Easy Run", distance: 4)]) }
        return preset
    }

    private func applied() throws -> (ModelContext, TrainingPlan) {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        context.insert(StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(-2), value: 200, metric: .weight, measurement: .average))
        let plan = try PlanApplier.apply(program, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2), in: context, now: PlanFixtures.monday).plan
        return (context, plan)
    }

    private func squat(_ context: ModelContext) throws -> StrengthExercise {
        try #require(try context.fetch(FetchDescriptor<StrengthExercise>()).first { $0.libraryExerciseID == "back-squat" })
    }

    @Test func stopKeepsTheCurrentWeeksTargetsAndCards() throws {
        let (context, plan) = try applied()
        PlanTransitions.stop(plan, keepSessions: false, now: PlanFixtures.day(15), useMetricUnits: false, in: context)
        let card = try squat(context)
        #expect(card.targetValue == 220, "week 3: two steps of 10 lb, so nothing jumps backwards")
        #expect(card.planID == nil, "the card stays as the athlete's own")
        #expect(plan.status == .stopped)
        #expect(try context.fetch(FetchDescriptor<Exercise>()).isEmpty, "unrecorded sessions removed")
    }

    @Test func freezingInAMaintenanceWeekUsesTheLastFullWeek() throws {
        let (context, plan) = try applied()
        PlanTransitions.settle(plan, useMetricUnits: false, in: context)
        let card = try squat(context)
        #expect(card.targetValue == 220 && card.plannedSets == 3, "week 3 (full), not the maintenance set count")
        #expect(plan.status == .finished)
    }

    @Test func runItAgainRebasesOnRecords() throws {
        let (context, plan) = try applied()
        context.insert(StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(26), value: 235, metric: .weight, measurement: .average))
        let again = try #require(try PlanTransitions.runAgain(plan, startDate: PlanFixtures.day(28), firstWeekday: 2, in: context))
        #expect(plan.status == .finished)
        #expect(again.plan.startDate == PlanFixtures.day(28))
        let card = try squat(context)
        #expect(card.planID == again.plan.id && card.targetValue == 235)
        #expect(try context.fetch(FetchDescriptor<StrengthRecord>()).count == 2, "records untouched")
    }
}

// MARK: - PlanPreview Tests

struct PlanPreviewTests {

    private func layout(_ preset: PlanPreset = PlanFixtures.hybrid) -> PlanLayout {
        PlanMaterializer.layout(preset, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2),
                                library: PlanFixtures.library, groups: PlanFixtures.groups)
    }

    @Test func weekStartsCoverThePlanOrTheSteadyHorizon() {
        #expect(PlanPreview.weekStarts(layout()).count == PlanMaterializer.steadyHorizonWeeks)
        let race = layout(PlanFixtures.race)
        #expect(PlanPreview.weekStarts(race) == [PlanFixtures.monday, PlanFixtures.day(7), PlanFixtures.day(14)])
    }

    @Test func daysMixTheAthletesItemsWithThePlansAndNoteOverlaps() {
        // Hybrid fixture: easy run Wed (day 2), long run Sat (day 5, key); squat + rows Mon, RDL Thu.
        let mine = Exercise(name: "Club run", type: .run, durationSeconds: 3600, distanceMiles: 6, date: PlanFixtures.day(2))
        let myLift = StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press", weekdayIndex: 1)
        let days = PlanPreview.week(starting: PlanFixtures.monday, layout: layout(), existing: [mine], board: [myLift],
                                    strategy: .stack, groups: PlanFixtures.groups, library: PlanFixtures.library)
        #expect(days.count == 7)
        let wednesday = days[2]
        #expect(wednesday.existing.count == 1 && wednesday.proposed.count == 1)
        #expect(wednesday.notes.contains(PlanPreview.alreadyBusy))
        let monday = days[0]
        #expect(monday.existingLifts.map(\.name) == ["Bench"])
        #expect(Set(monday.proposedLifts.map(\.id)) == ["sq", "row"])
        #expect(days[4].notes.isEmpty, "nothing planned on Friday, so nothing to note")
    }

    @Test func placementNotesFlagLegsBeforeAKeyDay() {
        var preset = PlanFixtures.hybrid
        preset.strength?.base[2].day = 4 // RDL on Friday, before Saturday's key long run
        let days = PlanPreview.week(starting: PlanFixtures.monday, layout: layout(preset), existing: [], board: [],
                                    strategy: .stack, groups: PlanFixtures.groups, library: PlanFixtures.library)
        #expect(days[4].notes == [PlacementRules.dayBeforeKey])
        #expect(days[0].notes.isEmpty)
    }

    @Test func busyDaysCountsOverlaps() {
        let mine = [
            Exercise(name: "A", type: .run, durationSeconds: 0, distanceMiles: 3, date: PlanFixtures.day(2)),
            Exercise(name: "B", type: .run, durationSeconds: 0, distanceMiles: 3, date: PlanFixtures.day(2)),
            Exercise(name: "C", type: .run, durationSeconds: 0, distanceMiles: 3, date: PlanFixtures.day(3)),
        ]
        #expect(PlanPreview.busyDays(layout(), existing: mine) == 1)
    }

    @Test func proposedSessionsDrawDashedDotsOnlyWhenAlone() {
        let ghost = layout().sessions[0]
        #expect(CalendarDayDot.style(for: [ghost]) == .proposed(ghost.type))
        let mine = Exercise(name: "A", type: .bike, durationSeconds: 0, distanceMiles: 3, date: ghost.date)
        #expect(CalendarDayDot.style(for: [ghost, mine]) == .solid(.bike))
        #expect(!mine.isProposed && ghost.isProposed)
    }

    @Test func libraryCopyAndRouting() async {
        #expect(PlanCopy.facts(PlanFixtures.race) == "3 weeks · 3 cardio a week")
        #expect(PlanCopy.facts(PlanFixtures.hybrid) == "Ongoing · 2 cardio + 2 lift days a week")
        await MainActor.run {
            let router = PlanRouter()
            router.openLibrary(for: .strength, presetID: "x")
            #expect(router.library?.categories == [.strength, .hybrid])
            #expect(router.library?.presetID == "x")
            router.openLibrary(for: nil)
            #expect(router.library?.categories.isEmpty == true)
        }
    }
}

// MARK: - HybridPlanCoupling Tests

struct HybridPlanCouplingTests {

    /// A strength-only steady preset: legs Friday (day 4 in Monday weeks).
    private var runnersStrength: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.id = "fixture-strength"
        preset.disciplines = [.strength]
        preset.cardio = nil
        preset.strength?.phaseRules = nil
        preset.strength?.base = [
            PresetStrengthItem(id: "sq", day: 4, lift: "back-squat", sets: 3, reps: 5),
            PresetStrengthItem(id: "row", day: 1, group: "group-row", sets: 3, reps: 8),
        ]
        return preset
    }

    /// The race fixture as a 3-week program with build/peak/taper.
    private var racePlan: PlanPreset {
        var preset = PlanFixtures.race
        preset.phases = [PlanPhase(name: .build, weeks: [1, 1]), PlanPhase(name: .peak, weeks: [2, 2]), PlanPhase(name: .taper, weeks: [3, 3])]
        return preset
    }

    @Test func hybridPlansFallBackOnTheCoupling() {
        var hybrid = PlanFixtures.hybrid
        hybrid.strength?.phaseRules = nil
        #expect(hybrid.strengthRule(for: .peak) == .maintain)
        #expect(hybrid.strengthRule(for: .taper) == .lightOnce)
        #expect(hybrid.strengthRule(for: .race) == .primerOnly)
        #expect(hybrid.strengthRule(for: .build) == .full)
        #expect(runnersStrength.strengthRule(for: .peak) == .full, "strength-only plans have no cardio to couple to")
    }

    @Test func attachingAdoptsTheCardioArc() {
        var strength = runnersStrength
        strength.strength?.phaseRules = ["taper": .off]
        let merged = HybridPlanCoupling.attach(strength: strength, to: racePlan)
        #expect(merged.lengthWeeks == 3 && merged.phases == racePlan.phases && merged.lightWeeks == [2])
        #expect(merged.strengthRule(for: .peak) == .maintain)
        #expect(merged.strengthRule(for: .taper) == .off, "the preset's own rule wins")
        #expect(merged.disciplines == [.strength])
    }

    @Test func representativeWeekIsTheFirstFullBuildWeek() {
        // Race fixture week 1 (build): easy Tue, key tempo Thu, key long Sun (Monday weeks, no rotation).
        let classes = HybridPlanCoupling.representativeClasses(racePlan, rotation: 0, firstWeekday: 2)
        #expect(classes[2] == .easy && classes[4] == .key && classes[0] == .key && classes[1] == .rest)
    }

    @Test func liftDaysMoveOffTheDayBeforeAKeySession() {
        // Squat on Friday sits before... Saturday is rest; make Saturday key to force a move.
        var cardio = Array(repeating: CardioDayClass.rest, count: 7)
        cardio[6] = .key
        let cards = PlanMaterializer.cards(runnersStrength, rotation: 0, firstWeekday: 2, library: PlanFixtures.library, groups: PlanFixtures.groups)
        #expect(cards.first { $0.id == "sq" }?.weekdayIndex == 5)
        let arranged = HybridPlanCoupling.arranged(cards, cardio: cardio, strategy: .stack, pinned: [], groups: PlanFixtures.groups, library: PlanFixtures.library)
        let squatDay = arranged.first { $0.id == "sq" }!.weekdayIndex
        #expect(PlacementRules.verdict(.lower, day: squatDay, cardio: cardio, strategy: .stack).conflict == nil)
        let pinned = HybridPlanCoupling.arranged(cards, cardio: cardio, strategy: .stack, pinned: Set(0..<7), groups: PlanFixtures.groups, library: PlanFixtures.library)
        #expect(pinned == cards, "pinned days never move")
    }

    @Test func attachSharesTheParentsWeeksAndNudges() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let parent = try PlanApplier.apply(racePlan, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2), in: context).plan
        PlanShifter.nudge(parent, fromWeek: 0, byDays: 7, in: context)
        let child = try PlanApplier.attach(runnersStrength, to: parent, firstWeekday: 2, strategy: .stack, pinned: [], in: context).plan
        #expect(child.parentPlanID == parent.id && child.startDate == parent.startDate && child.lengthWeeks == 3)
        #expect(child.shifts == parent.shifts, "starts on the parent's current dates")
        #expect(child.preset?.strengthRule(for: .peak) == .maintain)
        PlanShifter.nudge(parent, fromWeek: 1, byDays: 7, in: context)
        #expect(child.shifts.count == 2 && child.calendar.weekStart(1) == parent.calendar.weekStart(1))
        PlanShifter.undoNudge(parent, in: context)
        #expect(child.shifts == parent.shifts)
        #expect(throws: PlanApplyError.trackBusy(.strength, planName: child.name)) {
            try PlanApplier.attach(runnersStrength, to: parent, firstWeekday: 2, strategy: .stack, pinned: [], in: context)
        }
    }

    @Test func onlyStrengthPresetsAttachToCardioPlans() throws {
        let context = ModelContext(ModelContainerFactory.makePreviewContainer())
        let parent = try PlanApplier.apply(racePlan, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2), in: context).plan
        #expect(HybridPlanCoupling.attachedLayout(strength: PlanFixtures.hybrid, parent: parent, firstWeekday: 2, strategy: .stack, pinned: [], groups: [:], library: [:]) == nil)
        let layout = HybridPlanCoupling.attachedLayout(strength: runnersStrength, parent: parent, firstWeekday: 2, strategy: .stack, pinned: [], groups: PlanFixtures.groups, library: PlanFixtures.library)
        #expect(layout?.layout.sessions.isEmpty == true && layout?.layout.cards.count == 2)
    }
}

// MARK: - PresetHallmarks Tests

struct PresetHallmarksTests {

    /// A 6-week novice race plan: three runs a week, sound by construction.
    private func plan(weeks volumes: [Double], longShare: Double = 0.4, level: PlanLevel = .novice, keys: Int = 1) -> PlanPreset {
        var preset = PlanFixtures.race
        preset.level = level
        preset.unit = "mi"
        preset.lengthWeeks = volumes.count
        preset.phases = [PlanPhase(name: .build, weeks: [1, volumes.count - 1]), PlanPhase(name: .taper, weeks: [volumes.count, volumes.count])]
        preset.lightWeeks = [4]
        preset.cardio = PresetCardio(weeks: volumes.enumerated().map { index, volume in
            let long = volume * longShare
            var sessions = [
                PresetCardioSession(day: 1, type: "Easy Run", distance: (volume - long) / 2),
                PresetCardioSession(day: 3, type: "Tempo Run", distance: (volume - long) / 2, key: keys >= 2),
                PresetCardioSession(day: 6, type: index == volumes.count - 1 ? "Race" : "Long Run", distance: index == volumes.count - 1 ? 3.1 : long, key: true),
            ]
            if index == volumes.count - 1 { sessions[1].distance = (volume - long) / 2 }
            return PresetCardioWeek(week: index + 1, sessions: sessions)
        })
        return preset
    }

    private func rules(_ preset: PlanPreset) -> Set<String> {
        Set(PresetHallmarks.violations(preset, groups: PlanFixtures.groups, library: PlanFixtures.library).map(\.rule))
    }

    @Test func aSoundPlanPasses() {
        let preset = plan(weeks: [10, 11, 12, 10, 12, 7])
        #expect(PresetHallmarks.violations(preset, groups: PlanFixtures.groups, library: PlanFixtures.library).isEmpty)
    }

    @Test func h1CatchesBigJumpsButNotReturnsFromACutback() {
        #expect(rules(plan(weeks: [10, 13, 12, 10, 12, 7])).contains("H1"), "30% jump")
        #expect(!rules(plan(weeks: [10, 12, 9, 12, 12, 7])).contains("H1"), "back to 12 after a 9 is no jump")
        #expect(!rules(plan(weeks: [10, 12.4, 12, 10, 12, 7], level: .advanced)).contains("H1"), "24% is fine for advanced")
    }

    @Test func h2RequiresCutbacksAndH3LighterLightWeeks() {
        var preset = plan(weeks: [10, 11, 12, 12, 12, 7])
        preset.lightWeeks = []
        #expect(rules(preset).contains("H2"), "five building weeks for a novice")
        preset.lightWeeks = [4]
        #expect(rules(preset).contains("H3"), "a light week as big as the week before")
        preset.cardio?.weeks[3].sessions[0].distance = 2
        #expect(!rules(preset).contains("H2") && !rules(preset).contains("H3"))
    }

    @Test func h4ChecksTheTaper() {
        var noTaper = plan(weeks: [10, 11, 12, 10, 12, 7])
        noTaper.phases = [PlanPhase(name: .build, weeks: [1, 6])]
        #expect(rules(noTaper).contains("H4"))
        #expect(rules(plan(weeks: [10, 11, 12, 10, 12, 20])).contains("H4"), "barely cut")
        var marathon = plan(weeks: [10, 11, 12, 10, 12, 7])
        marathon.cardio?.weeks[5].sessions[2].distance = 26.2
        #expect(rules(marathon).contains("H4"), "a marathon needs two taper weeks")
    }

    @Test func h5LongRunShareIsPerLevel() {
        #expect(!rules(plan(weeks: [10, 11, 12, 10, 12, 7], longShare: 0.5)).contains("H5"))
        #expect(rules(plan(weeks: [10, 11, 12, 10, 12, 7], longShare: 0.5, level: .advanced)).contains("H5"))
    }

    @Test func h6LimitsKeySessions() {
        #expect(rules(plan(weeks: [10, 11, 12, 10, 12, 7], keys: 2)).isEmpty || !rules(plan(weeks: [10, 11, 12, 10, 12, 7], keys: 2)).contains("H6"))
        var allKey = plan(weeks: [10, 11, 12, 10, 12, 7], keys: 2)
        allKey.cardio?.weeks[0].sessions[0].key = true
        #expect(rules(allKey).contains("H6"), "three key sessions for a novice, and no easy run")
    }

    @Test func strengthHallmarks() {
        var hybrid = PlanFixtures.hybrid
        hybrid.lengthWeeks = 3
        hybrid.anchor = .start
        hybrid.phases = [PlanPhase(name: .build, weeks: [1, 2]), PlanPhase(name: .peak, weeks: [3, 3])]
        hybrid.cardio?.weeks = (1...3).map { PresetCardioWeek(week: $0, sessions: [PresetCardioSession(day: 2, type: "Easy Run", distance: 4), PresetCardioSession(day: 5, type: "Long Run", distance: 4, key: true)]) }
        hybrid.strength?.phaseRules = ["peak": .full]
        let found = rules(hybrid)
        #expect(found.contains("H7"), "full strength at peak")
        #expect(!found.contains("H8"), "RDL Thursday, key Saturday")
        hybrid.strength?.base[2].day = 4
        #expect(rules(hybrid).contains("H8"), "RDL Friday before Saturday's key run")
        hybrid.strength?.base = [PresetStrengthItem(id: "sq", day: 0, lift: "back-squat", sets: 3, reps: 30)]
        let lone = rules(hybrid)
        #expect(lone.contains("H9") && lone.contains("H10"))
    }

    @Test func everyBundledPresetPassesTheHallmarks() {
        for preset in PlanCatalog.bundled {
            let found = PresetHallmarks.violations(preset, groups: PlanFixtures.groups, library: PlanFixtures.library)
            #expect(found.isEmpty, "\(preset.id): \(found)")
        }
    }
}

// MARK: - Bundled Plan Catalog Tests

struct BundledPlanCatalogTests {

    @Test func everyCategoryShipsSeveralPlansAcrossLevels() {
        let presets = PlanCatalog.bundled
        #expect(presets.count >= 15)
        for category in PlanCategory.allCases {
            #expect(presets.filter { $0.category == category }.count >= 3, "\(category)")
        }
        #expect(Set(presets.map(\.level)) == Set(PlanLevel.allCases))
        #expect(Set(presets.map(\.id)).count == presets.count, "ids are unique")
    }

    @Test func everyPresetHasPromoCopyAndSources() {
        for preset in PlanCatalog.bundled {
            #expect(!preset.goodFit.isEmpty && !preset.notFor.isEmpty, "\(preset.id)")
            #expect(!(preset.sources ?? []).isEmpty, "\(preset.id) cites what it builds on")
            #expect((preset.research ?? []).allSatisfy { $0.hasPrefix("docs/research/") }, "\(preset.id)")
        }
    }

    @Test func everyPresetLaysOutAndAppliesCleanly() throws {
        for preset in PlanCatalog.bundled {
            let context = ModelContext(ModelContainerFactory.makePreviewContainer())
            let outcome = try PlanApplier.apply(preset, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(7 * 20 + 6), longRunWeekday: nil, firstWeekday: 2), in: context, now: PlanFixtures.monday)
            if let race = preset.cardio.map({ _ in preset }), race.anchor == .race {
                let last = try context.fetch(FetchDescriptor<Exercise>()).max { $0.date < $1.date }
                #expect(last?.type == .race && last?.date == PlanFixtures.day(7 * 20 + 6), "\(preset.id): the race lands on race day")
            }
            #expect(outcome.cardsAdded.count + outcome.cardsAdopted.count + outcome.cardsSkipped.count == (preset.strength?.base.count ?? 0), "\(preset.id)")
        }
    }
}
