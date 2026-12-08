//
//  TrainingPlanModelTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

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
        plan.status = .finished
        plan.shifts = [PlanShift(fromWeek: 2, days: 7)]
        #expect(plan.status == .finished)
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
        let container = TrainSchema.makeInMemoryContainer()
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

    @Test func joinedWeekDefaultsToZeroAndPersists() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let plan = TrainingPlan(name: "Marathon", startDate: start, lengthWeeks: 18, disciplines: [.cardio])
        #expect(plan.joinedWeek == 0)
        plan.joinedWeek = 7
        context.insert(plan)
        try context.save()
        let fetched = try #require(try context.fetch(FetchDescriptor<TrainingPlan>()).first)
        #expect(fetched.joinedWeek == 7)
    }
}
