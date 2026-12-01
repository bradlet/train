//
//  WorkoutAggregationsTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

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
