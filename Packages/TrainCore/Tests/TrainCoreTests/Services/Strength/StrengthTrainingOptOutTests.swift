//
//  StrengthTrainingOptOutTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Strength training opt-out Tests

struct StrengthTrainingOptOutTests {

    @Test func liftsCountByDefaultAndPersistTheOptOut() throws {
        let container = TrainSchema.makeInMemoryContainer()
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
