//
//  SteadyMileageNudgeTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Steady mileage nudge (#49)

struct SteadyMileageNudgeTests {

    private func context() -> ModelContext { ModelContext(TrainSchema.makeInMemoryContainer()) }

    /// Applies the steady hybrid fixture (Easy 4 mi day 2, Long 8 mi day 5).
    private func apply(_ context: ModelContext) throws -> TrainingPlan {
        try PlanApplier.apply(PlanFixtures.hybrid, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2),
                              in: context, now: PlanFixtures.monday).plan
    }

    private func sessions(_ context: ModelContext) throws -> [Exercise] { try context.fetch(FetchDescriptor<Exercise>()) }

    /// Records every run of weeks `0..<weeks`, at `fraction` of plan.
    private func record(weeks: Int, fraction: Double = 1, in context: ModelContext) throws {
        for session in try sessions(context) where (session.planWeekIndex ?? 99) < weeks {
            session.workout = Workout(durationSeconds: 2400, distanceMiles: session.distanceMiles * fraction)
        }
    }

    @Test func offeredAfterThreeWeeksAtPlan() throws {
        let context = context()
        let plan = try apply(context)
        try record(weeks: 3, fraction: 1.05, in: context)
        #expect(SteadyMileageNudge.isOffered(plan, sessions: try sessions(context), now: PlanFixtures.day(21)))
        #expect(!SteadyMileageNudge.isOffered(plan, sessions: try sessions(context), now: PlanFixtures.day(14)), "needs three full weeks")
    }

    @Test func neverOfferedToAnAthleteFallingShort() throws {
        let context = context()
        let plan = try apply(context)
        try record(weeks: 3, fraction: 0.9, in: context)
        #expect(!SteadyMileageNudge.isOffered(plan, sessions: try sessions(context), now: PlanFixtures.day(21)))
    }

    @Test func aSkippedRunMeansNoOffer() throws {
        let context = context()
        let plan = try apply(context)
        try record(weeks: 3, in: context)
        try sessions(context).first { $0.planWeekIndex == 1 }?.workout = nil
        #expect(!SteadyMileageNudge.isOffered(plan, sessions: try sessions(context), now: PlanFixtures.day(21)))
    }

    @Test func snoozingQuietsItForThreeWeeks() throws {
        let context = context()
        let plan = try apply(context)
        try record(weeks: 6, in: context)
        SteadyMileageNudge.snooze(plan, now: PlanFixtures.day(21))
        #expect(!SteadyMileageNudge.isOffered(plan, sessions: try sessions(context), now: PlanFixtures.day(35)))
        #expect(SteadyMileageNudge.isOffered(plan, sessions: try sessions(context), now: PlanFixtures.day(42)))
    }

    @Test func aFixedPlanIsNeverOffered() throws {
        let context = context()
        let plan = try PlanApplier.apply(PlanFixtures.race, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: PlanFixtures.day(20), longRunWeekday: nil, firstWeekday: 2), in: context, now: PlanFixtures.monday).plan
        try record(weeks: 3, in: context)
        #expect(!SteadyMileageNudge.isOffered(plan, sessions: try sessions(context), now: PlanFixtures.day(20)))
    }

    @Test func stepsRoundToHalfUnitsWithAHalfUnitMinimum() {
        #expect(SteadyMileageNudge.step(forMiles: 8, percent: 10, metric: false) == 1)     // 0.8 → 1.0
        #expect(SteadyMileageNudge.step(forMiles: 8, percent: 5, metric: false) == 0.5)    // 0.4 → 0.5
        #expect(SteadyMileageNudge.step(forMiles: 4, percent: 5, metric: false) == 0.5)    // 0.2 → minimum
        #expect(SteadyMileageNudge.step(forMiles: 16, percent: 10, metric: false) == 1.5)  // 1.6 → 1.5
        let km = SteadyMileageNudge.step(forMiles: 10 / 1.609344, percent: 10, metric: true)
        #expect(abs(km * 1.609344 - 1) < 1e-9, "10 km grows by 1 km")
    }

    @Test func theProposalShowsEachRunAndTheWeekTotal() throws {
        let context = context()
        let plan = try apply(context)
        let all = SteadyMileageNudge.proposal(plan, percent: 10, excluded: [], now: PlanFixtures.day(21), metric: false)
        #expect(all.lines.map(\.afterMiles) == [4.5, 9])
        #expect(all.beforeMiles == 12 && all.afterMiles == 13.5)
        let longOnly = SteadyMileageNudge.proposal(plan, percent: 10, excluded: [MileageNudgeSlot(day: 2, type: "Easy Run")],
                                                   now: PlanFixtures.day(21), metric: false)
        #expect(longOnly.lines.map(\.afterMiles) == [4, 9] && longOnly.lines.map(\.isIncluded) == [false, true])
        let none = SteadyMileageNudge.proposal(plan, percent: 5, excluded: Set(all.lines.map(\.slot)), now: PlanFixtures.day(21), metric: false)
        #expect(!none.changesAnything)
    }

    @Test func acceptingGrowsTheSnapshotTheRunsAheadAndTopUps() throws {
        let context = context()
        let plan = try apply(context)
        try record(weeks: 3, in: context)
        let now = PlanFixtures.day(21)   // week 3
        _ = PlanApplier.topUp(plan, sessions: try sessions(context), in: context, now: now)
        SteadyMileageNudge.accept(plan, percent: 10, excluded: [MileageNudgeSlot(day: 2, type: "Easy Run")],
                                  sessions: try sessions(context), now: now, metric: false)

        #expect(plan.preset?.cardioSessions(forWeek: 0).map(\.distance) == [4, 9])
        let long = try sessions(context).filter { $0.type == .longRun }
        #expect(long.filter { ($0.planWeekIndex ?? 0) <= 3 }.allSatisfy { $0.distanceMiles == 8 }, "this week and recorded weeks keep theirs")
        #expect(long.filter { ($0.planWeekIndex ?? 0) > 3 }.allSatisfy { $0.distanceMiles == 9 })
        #expect(try sessions(context).filter { $0.type == .easyRun }.allSatisfy { $0.distanceMiles == 4 }, "a left-out run stays")
        #expect(!SteadyMileageNudge.isOffered(plan, sessions: try sessions(context), now: now), "quiet after accepting")

        _ = PlanApplier.topUp(plan, sessions: try sessions(context), in: context, now: PlanFixtures.day(56))
        let newest = try sessions(context).filter { $0.type == .longRun }.max { ($0.planWeekIndex ?? 0) < ($1.planWeekIndex ?? 0) }
        #expect(newest?.distanceMiles == 9, "topped-up weeks have the bigger run")
    }
}
