//
//  PlanTargetSeedingTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Plan target seeding

struct PlanTargetSeedingTests {

    private func context() -> ModelContext { ModelContext(TrainSchema.makeInMemoryContainer()) }
    private let params = PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2)

    @Test func aLightSessionNeverSeedsAPlanTarget() throws {
        let context = context()
        context.insert(StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(-10), value: 225))
        let light = StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(-3), value: 185)
        light.isLight = true
        context.insert(light)
        _ = try PlanApplier.apply(PlanFixtures.hybrid, parameters: params, in: context, now: PlanFixtures.monday)
        let squat = try #require(try context.fetch(FetchDescriptor<StrengthExercise>()).first { $0.planItemID == "sq" })
        #expect(squat.targetValue == 225, "the last full session, not the light day")
    }

    @Test func onlyLightSessionsMeanNoTarget() throws {
        let context = context()
        let light = StrengthRecord(liftKey: "back-squat", date: PlanFixtures.day(-3), value: 185)
        light.isLight = true
        context.insert(light)
        _ = try PlanApplier.apply(PlanFixtures.hybrid, parameters: params, in: context, now: PlanFixtures.monday)
        #expect(try context.fetch(FetchDescriptor<StrengthExercise>()).first { $0.planItemID == "sq" }?.targetValue == nil)
    }
}
